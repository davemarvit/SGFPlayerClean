import Foundation

/// Subpixel localization of exposed printed junctions near a retained grid.
/// The search is local to an intersection and never establishes a new lattice.
enum PrintedGridJunctions {
    struct Result {
        let calibration: BoardCalibration
        let matched: Int
        let heldOutError: Double
    }

    private struct Junction {
        let row: Int
        let col: Int
        let pixel: SIMD2<Double>
    }

    private static let radius = 6
    private static let window = (-radius...radius).flatMap { dy in
        (-radius...radius).map { dx in (dx, dy, exp(-Double(dx * dx + dy * dy) / 30)) }
    }

    static func refine(frame: GrayFrame, prior: BoardCalibration, expected: [Occupancy],
                       report: ((String) -> Void)? = nil) -> Result? {
        let size = prior.size
        guard expected.isEmpty || expected.count == size * size else { return nil }
        let scale = SIMD2(Double(frame.width - 1), Double(frame.height - 1))
        var points = [Junction]()
        var localized = 0, withinPitch = 0
        for row in 0..<size {
            for col in 0..<size {
                if !expected.isEmpty && expected[row * size + col] != .empty { continue }
                let p = prior.point(col: Double(col), row: Double(row))
                let seed = SIMD2(p.x, p.y) * scale
                guard let pixel = locate(in: frame, seed: seed) else { continue }
                localized += 1
                guard let measured = prior.gridPoint(for: .init(x: pixel.x / scale.x, y: pixel.y / scale.y)),
                      hypot(measured.x - Double(col), measured.y - Double(row)) <= 0.30 else { continue }
                withinPitch += 1
                guard hasPrintedArms(frame: frame, grid: prior, measured: measured, row: row, col: col) else { continue }
                points.append(Junction(row: row, col: col, pixel: pixel))
            }
        }
        report?("localized \(localized), same pitch \(withinPitch), signed arms \(points.count)")
        guard points.count * 3 >= size * size * 2 else { return nil }

        // Fit disjoint junctions, then validate the other half independently.
        var heldOutError = 0.0
        for phase in 0...1 {
            let training = points.filter { ($0.col + $0.row) % 2 == phase }
            let heldOut = points.filter { ($0.col + $0.row) % 2 != phase }
            guard let grid = fit(training, size: size, scale: scale),
                  let error = verify(heldOut, grid: grid, scale: scale, report: report) else { return nil }
            heldOutError = max(heldOutError, error)
        }
        guard let grid = fit(points, size: size, scale: scale),
              verify(points, grid: grid, scale: scale) != nil,
              verifyOuterRails(frame: frame, grid: grid, expected: expected, scale: scale, report: report) else { return nil }
        let last = Double(size - 1)
        for (corner, ideal) in zip(grid.corners, [SIMD2(0.0, 0), SIMD2(last, 0), SIMD2(last, last), SIMD2(0, last)]) {
            guard let uv = prior.gridPoint(for: corner),
                  hypot(uv.x - ideal.x, uv.y - ideal.y) <= 0.35 else { return nil }
        }
        let change = zip(prior.corners, grid.corners).map { a, b in
            hypot((a.x - b.x) * scale.x, (a.y - b.y) * scale.y)
        }.max() ?? .infinity
        return .init(calibration: change < 0.8 ? prior : grid, matched: points.count, heldOutError: heldOutError)
    }

    private static func locate(in frame: GrayFrame, seed: SIMD2<Double>) -> SIMD2<Double>? {
        var point = seed
        let stride = frame.width
        for _ in 0..<5 {
            // Rounded neighborhoods keep the inner loop on integer pixels.
            let x = Int(point.x.rounded()), y = Int(point.y.rounded())
            guard x > radius, x < stride - radius - 1,
                  y > radius, y < frame.height - radius - 1 else { return nil }
            var xx = 0.0, xy = 0.0, yy = 0.0, bx = 0.0, by = 0.0
            for (dx, dy, weight) in window {
                let i = (y + dy) * stride + x + dx
                let gx = Double(frame.pixels[i + 1]) - Double(frame.pixels[i - 1])
                let gy = Double(frame.pixels[i + stride]) - Double(frame.pixels[i - stride])
                let gx2 = weight * gx * gx, gy2 = weight * gy * gy, cross = weight * gx * gy
                xx += gx2
                xy += cross
                yy += gy2
                bx += gx2 * Double(dx) + cross * Double(dy)
                by += cross * Double(dx) + gy2 * Double(dy)
            }
            let trace = xx + yy, determinant = xx * yy - xy * xy
            guard trace > 500, determinant > 0.02 * trace * trace else { return nil }
            let next = SIMD2(Double(x) + (bx * yy - xy * by) / determinant,
                             Double(y) + (xx * by - bx * xy) / determinant)
            guard hypot(next.x - seed.x, next.y - seed.y) <= 9 else { return nil }
            if hypot(next.x - point.x, next.y - point.y) < 0.06 { return next }
            point = next
        }
        return point
    }

    private static func hasPrintedArms(frame: GrayFrame, grid: BoardCalibration, measured: ImagePoint,
                                       row: Int, col: Int) -> Bool {
        func sample(_ x: Double, _ y: Double) -> Double? {
            AutoGridDetector.sample(frame, grid.point(col: measured.x + x, row: measured.y + y))
        }
        func line(vertical: Bool, along: Double) -> Bool {
            let center = vertical ? sample(0, along) : sample(along, 0)
            let left = vertical ? sample(-0.14, along) : sample(along, -0.14)
            let right = vertical ? sample(0.14, along) : sample(along, 0.14)
            guard let center, let left, let right else { return false }
            return min(left, right) - center >= 0.035
        }
        let last = grid.size - 1
        let vertical = (row > 0 && line(vertical: true, along: -0.19)) ||
                       (row < last && line(vertical: true, along: 0.19))
        let horizontal = (col > 0 && line(vertical: false, along: -0.19)) ||
                         (col < last && line(vertical: false, along: 0.19))
        return vertical && horizontal
    }

    private static func verify(_ points: [Junction], grid: BoardCalibration, scale: SIMD2<Double>,
                               report: ((String) -> Void)? = nil) -> Double? {
        var errors = [Double]()
        var quadrants = Array(repeating: 0, count: 4)
        for point in points {
            let projected = grid.point(col: Double(point.col), row: Double(point.row))
            let delta = SIMD2(projected.x, projected.y) * scale - point.pixel
            let error = hypot(delta.x, delta.y)
            errors.append(error)
            guard error <= 1.8 else { continue }
            quadrants[(point.row < grid.size / 2 ? 0 : 2) + (point.col < grid.size / 2 ? 0 : 1)] += 1
        }
        errors.sort()
        let p90 = errors.isEmpty ? .infinity : errors[(errors.count - 1) * 9 / 10]
        report?("held out p90 \(p90) px, quadrants \(quadrants)")
        guard errors.count >= grid.size * 2, quadrants.allSatisfy({ $0 >= grid.size / 2 }) else { return nil }
        return p90 <= 1.8 ? p90 : nil
    }

    /// Corroborate the integer pitch on line segments between the junctions.
    /// A junction can be biased along its stroke near a faint outer line.
    /// These samples peer across the outer lines, on pixels excluded from the fit.
    private static func verifyOuterRails(frame: GrayFrame, grid: BoardCalibration, expected: [Occupancy],
                                         scale: SIMD2<Double>, report: ((String) -> Void)?) -> Bool {
        let last = grid.size - 1
        var counts = [Int]()
        for vertical in [true, false] {
            for rail in [0, last] {
                let matches = (0..<last).filter { segment in
                    let first = vertical ? segment * grid.size + rail : rail * grid.size + segment
                    let second = first + (vertical ? grid.size : 1)
                    guard expected.isEmpty || (expected[first] == .empty && expected[second] == .empty) else { return false }
                    func point(_ across: Double, _ along: Double) -> ImagePoint {
                        grid.point(col: vertical ? Double(rail) + across : Double(segment) + along,
                                   row: vertical ? Double(segment) + along : Double(rail) + across)
                    }
                    let p = point(0, 0.5), q = point(1, 0.5)
                    let spacing = hypot((p.x - q.x) * scale.x, (p.y - q.y) * scale.y)
                    guard spacing.isFinite && spacing > 0 else { return false }
                    let search = min(0.08, 2 / spacing)
                    var supported = 0
                    for along in [0.30, 0.50, 0.70] {
                        if [-search, -search / 2, 0, search / 2, search].contains(where: { shift in
                            guard let center = AutoGridDetector.sample(frame, point(shift, along)),
                                  let left = AutoGridDetector.sample(frame, point(shift - 0.14, along)),
                                  let right = AutoGridDetector.sample(frame, point(shift + 0.14, along)) else { return false }
                            return min(left, right) - center >= 0.035
                        }) { supported += 1 }
                    }
                    return supported >= 2
                }
                counts.append(matches.count)
                guard let lo = matches.first, let hi = matches.last,
                      matches.count >= max(3, grid.size / 3), hi - lo >= last / 2 else {
                    report?("outer rail support \(counts)")
                    return false
                }
            }
        }
        report?("outer rail support \(counts)")
        return true
    }

    private static func fit(_ points: [Junction], size: Int, scale: SIMD2<Double>) -> BoardCalibration? {
        let last = Double(size - 1)
        var h: [Double]?
        for _ in 0..<3 {
            var normal = Array(repeating: Array(repeating: 0.0, count: 9), count: 8)
            for point in points {
                let u = Double(point.col) / last - 0.5, v = Double(point.row) / last - 0.5
                let value = point.pixel / scale - SIMD2(0.5, 0.5)
                var weight = 1.0
                if let h {
                    let d = 1 + h[6] * u + h[7] * v
                    let predicted = SIMD2(h[0] * u + h[1] * v + h[2], h[3] * u + h[4] * v + h[5]) / d
                    let error = (predicted - value) * scale
                    weight = min(1, 1.2 / max(1e-8, hypot(error.x, error.y)))
                }
                if point.row == 0 || point.row == size - 1 || point.col == 0 || point.col == size - 1 {
                    weight *= 2
                }
                let rows = [[u, v, 1, 0, 0, 0, -value.x * u, -value.x * v],
                            [0, 0, 0, u, v, 1, -value.y * u, -value.y * v]]
                for (row, target) in zip(rows, [value.x, value.y]) {
                    for i in 0..<8 {
                        for j in i..<8 { normal[i][j] += weight * row[i] * row[j] }
                        normal[i][8] += weight * row[i] * target
                    }
                }
            }
            h = PrintedGridPrecision.solve(normal)
            if h == nil { return nil }
        }
        guard let h else { return nil }
        let corners = [(-0.5, -0.5), (0.5, -0.5), (0.5, 0.5), (-0.5, 0.5)].map { u, v in
            let d = 1 + h[6] * u + h[7] * v
            return ImagePoint(x: (h[0] * u + h[1] * v + h[2]) / d + 0.5,
                              y: (h[3] * u + h[4] * v + h[5]) / d + 0.5)
        }
        return BoardCalibration(size: size, corners: corners)
    }
}
