import Foundation

/// Refine an already identified lattice from exposed printed ink. Coordinates
/// are measured perpendicular to each rail, so stones never act as fit points.
enum PrintedGridPrecision {
    enum Assessment: Equatable {
        case aligned
        case correction(BoardCalibration)
    }

    private struct RailSample {
        let vertical: Bool
        let rail: Int
        let segment: Int
        let offset: Double
    }

    static func assess(calibration: BoardCalibration, expected: [Occupancy],
                       brightness: (ImagePoint) -> Double?) -> Assessment? {
        let size = calibration.size
        guard expected.count == size * size else { return nil }
        let span = Double(size - 1)
        let search = 20
        let resolution = 0.018
        let minimumContrast = 0.036
        var samples = [RailSample]()
        var eligible = 0
        for vertical in [true, false] {
            for rail in 0..<size {
                for segment in 0..<(size - 1) {
                    let first = vertical ? segment * size + rail : rail * size + segment
                    let second = first + (vertical ? size : 1)
                    guard expected[first] == .empty, expected[second] == .empty else { continue }
                    eligible += 1
                    var peaks = [Double]()
                    for along in [0.33, 0.50, 0.67] {
                        let position = Double(segment) + along
                        let start = -search - 7
                        let profile = (start...(search + 7)).map { index in
                            let across = Double(rail) + Double(index) * resolution
                            return brightness(calibration.point(col: vertical ? across : position,
                                                                row: vertical ? position : across))
                        }
                        let contrasts = (-search...search).map { index -> Double in
                            let center = index - start
                            guard let core = profile[center], let left = profile[center - 7],
                                  let right = profile[center + 7] else { return -.infinity }
                            return min(left, right) - core
                        }
                        guard let peak = contrasts.indices.max(by: { contrasts[$0] < contrasts[$1] }),
                              peak > 0, peak < contrasts.count - 1,
                              contrasts[peak] >= minimumContrast,
                              !contrasts.indices.contains(where: {
                                  abs($0 - peak) * 2 > search && contrasts[$0] >= contrasts[peak] * 0.88
                              }) else { continue }
                        let left = contrasts[peak - 1], center = contrasts[peak], right = contrasts[peak + 1]
                        let curvature = 2 * center - left - right
                        let substep = curvature.isFinite && curvature > 0 ? (right - left) / (2 * curvature) : 0
                        peaks.append((Double(peak - search) + substep) * resolution)
                    }
                    guard peaks.count == 3, let lo = peaks.min(), let hi = peaks.max(), hi - lo <= 0.060 else { continue }
                    samples.append(.init(vertical: vertical, rail: rail, segment: segment, offset: peaks.sorted()[1]))
                }
            }
        }

        // Full, independently visible borders constrain the integer-pitch
        // identity. Require distributed evidence along both axes, away from
        // a single wood feature or a small uncovered part of the board.
        guard samples.count >= size * 5, samples.count * 2 >= eligible else { return nil }
        for vertical in [true, false] {
            let axis = samples.filter { $0.vertical == vertical }
            guard Set(axis.map(\.rail)).count >= (size * 2 + 2) / 3 else { return nil }
            for border in [0, size - 1] {
                let segments = axis.filter { $0.rail == border }.map(\.segment)
                guard segments.count >= 3, let first = segments.first, let last = segments.last,
                      last - first >= (size - 1) / 3 else { return nil }
            }
            for across in [false, true] {
                for along in [false, true] {
                    let quadrant = axis.filter {
                        ($0.rail >= size / 2) == across && ($0.segment >= (size - 1) / 2) == along
                    }
                    guard quadrant.count >= max(4, size / 2) else { return nil }
                }
            }
        }
        let baseline = percentile90(samples.map { abs($0.offset) })
        if baseline <= 0.055 { return .aligned }
        guard baseline >= 0.075 else { return nil }

        // Fit on two groups of complete rails and require improvement on the
        // third, then rotate. A split point-by-point on one rail can hide warp.
        for fold in 0..<3 {
            let training = samples.filter { $0.rail % 3 != fold }
            let heldOut = samples.filter { $0.rail % 3 == fold }
            guard let h = fit(training, span: span) else { return nil }
            let before = percentile90(heldOut.map { abs($0.offset) })
            let after = percentile90(heldOut.map { abs(residual($0, h: h, span: span)) })
            guard after <= 0.055, after <= before * 0.72 else { return nil }
        }
        guard let h = fit(samples, span: span) else { return nil }

        // h maps measured points to ideal grid points. Invert at the four
        // corners and compose with the existing camera-space homography.
        var corners = [ImagePoint]()
        for (x, y) in [(-0.5, -0.5), (0.5, -0.5), (0.5, 0.5), (-0.5, 0.5)] {
            let a = h[0] - x * h[6], b = h[1] - x * h[7]
            let c = h[3] - y * h[6], d = h[4] - y * h[7]
            let determinant = a * d - b * c
            guard abs(determinant) > 0.9 else { return nil }
            let u = ((x - h[2]) * d - b * (y - h[5])) / determinant
            let v = (a * (y - h[5]) - (x - h[2]) * c) / determinant
            guard hypot(u - x, v - y) * span <= 0.35 else { return nil }
            corners.append(calibration.point(col: (u + 0.5) * span, row: (v + 0.5) * span))
        }
        guard let refined = BoardCalibration(size: size, corners: corners) else { return nil }
        return .correction(refined)
    }

    private static func percentile90(_ values: [Double]) -> Double {
        guard !values.isEmpty else { return .infinity }
        return values.sorted()[Int(Double(values.count - 1) * 0.90)]
    }

    private static func coordinates(_ sample: RailSample, span: Double) -> (Double, Double, Double) {
        let measured = (Double(sample.rail) + sample.offset) / span - 0.5
        let along = (Double(sample.segment) + 0.5) / span - 0.5
        let ideal = Double(sample.rail) / span - 0.5
        return sample.vertical ? (measured, along, ideal) : (along, measured, ideal)
    }

    private static func residual(_ sample: RailSample, h: [Double], span: Double) -> Double {
        let (x, y, ideal) = coordinates(sample, span: span)
        let index = sample.vertical ? 0 : 3
        return ((h[index] * x + h[index + 1] * y + h[index + 2]) / (1 + h[6] * x + h[7] * y) - ideal) * span
    }

    private static func fit(_ samples: [RailSample], span: Double) -> [Double]? {
        var h = [1.0, 0, 0, 0, 1, 0, 0, 0]
        // Three robust, fixed-budget least-squares passes. Centering and
        // scaling coordinates keeps the small linear systems well conditioned.
        for _ in 0..<3 {
            var normal = Array(repeating: Array(repeating: 0.0, count: 9), count: 8)
            for sample in samples {
                let (x, y, ideal) = coordinates(sample, span: span)
                let row = sample.vertical ? [x, y, 1, 0, 0, 0, -ideal * x, -ideal * y]
                                          : [0, 0, 0, x, y, 1, -ideal * x, -ideal * y]
                let weight = min(1, 0.035 / max(1e-9, abs(residual(sample, h: h, span: span))))
                for i in 0..<8 {
                    for j in i..<8 { normal[i][j] += weight * row[i] * row[j] }
                    normal[i][8] += weight * row[i] * ideal
                }
            }
            guard let solution = solve(normal) else { return nil }
            h = solution
        }
        return h
    }

    /// Solve the symmetric eight-parameter homography normal equations.
    static func solve(_ upperTriangle: [[Double]]) -> [Double]? {
        var normal = upperTriangle
        for i in 0..<8 {
            for j in 0..<i { normal[i][j] = normal[j][i] }
        }
        for column in 0..<8 {
            let pivot = (column..<8).max { abs(normal[$0][column]) < abs(normal[$1][column]) }!
            let divisor = normal[pivot][column]
            guard abs(divisor) > 1e-8 else { return nil }
            normal.swapAt(column, pivot)
            for j in column...8 { normal[column][j] /= divisor }
            for i in 0..<8 where i != column {
                let factor = normal[i][column]
                for j in column...8 { normal[i][j] -= factor * normal[column][j] }
            }
        }
        return normal.map { $0[8] }
    }
}
