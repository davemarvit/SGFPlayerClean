import Foundation

protocol RimPixels {
    subscript(index:Int)->Int {get}
}
private struct GrayRimPixels:RimPixels {
    let samples:UnsafeBufferPointer<UInt8>
    subscript(index:Int)->Int {Int(samples[index])}
}

/// Relative movement of the physical wooden rim against a fixed registered view.
struct StationaryRim {
    struct Measurement {
        let maximumPixels: Double
        let residualCells: Double
        let sides: Int
    }

    private struct Sample {
        let offset: Int
        let xFraction: Int
        let yFraction: Int

        // Match the host's 1/32-pixel bilinear remap on the gray plane.
        @inline(__always)
        func luminance<P:RimPixels>(_ pixels: P, width: Int) -> Int {
            let top = Int(pixels[offset])
            let bottom = Int(pixels[offset + width])
            let upper = top * 32 + (Int(pixels[offset + 1]) - top) * xFraction
            let lower = bottom * 32 + (Int(pixels[offset + width + 1]) - bottom) * xFraction
            return (upper * 32 + (lower - upper) * yFraction + 512) >> 10
        }
    }

    private struct Profile {
        let position: Double
        let samples: [Sample]
        let referenceDepth: Double
    }

    private struct Offset {
        let axis: Int
        let turn: Double
        let distance: Double
    }

    private static let intervals = 18
    private static let depthSamples = 85
    private static let along = [0.39, 0.45, 0.50, 0.55, 0.61]
    private let width: Int
    private let height: Int
    private let grid: BoardCalibration
    private let profiles: [[Profile]]

    init?(reference: GrayFrame, grid: BoardCalibration) {
        // The commissioned rim support distribution is defined for 19 lines.
        guard grid.size == Self.intervals + 1, reference.width >= 4, reference.height >= 4,
              reference.width <= reference.pixels.count / reference.height else { return nil }
        guard let built=reference.pixels.withUnsafeBufferPointer({ buffer in
            Self(width:reference.width,height:reference.height,grid:grid,pixels:GrayRimPixels(samples:buffer))
        }) else {return nil}
        self=built
    }

    init?(reference:StationaryPixels,grid:BoardCalibration) {
        guard grid.size==Self.intervals+1 else {return nil}
        self.init(width:reference.width,height:reference.height,grid:grid,pixels:reference)
    }

    private init?<P:RimPixels>(width:Int,height:Int,grid:BoardCalibration,pixels:P) {
        let extent = Double(Self.intervals)
        var scratch = [Int](repeating: 0, count: Self.depthSamples)
        let prepared = (0..<4).map { side in
            (0..<Self.intervals).compactMap { interval -> Profile? in
                var samples: [Sample] = []
                samples.reserveCapacity(Self.depthSamples * Self.along.count)
                for depthIndex in 0..<Self.depthSamples {
                    let depth = Self.depth(at: depthIndex)
                    for offset in Self.along {
                        let along = Double(interval) + offset
                        let point: ImagePoint
                        switch side {
                        case 0: point = grid.point(col: along, row: -depth)
                        case 1: point = grid.point(col: extent + depth, row: along)
                        case 2: point = grid.point(col: extent - along, row: extent + depth)
                        default: point = grid.point(col: -depth, row: extent - along)
                        }
                        let x = point.x * Double(width - 1)
                        let y = point.y * Double(height - 1)
                        guard x >= 1, x < Double(width - 2), y >= 1, y < Double(height - 2) else { return nil }
                        let scaledX = Int((x * 32).rounded(.toNearestOrEven))
                        let scaledY = Int((y * 32).rounded(.toNearestOrEven))
                        samples.append(Sample(offset: (scaledY >> 5) * width + (scaledX >> 5),
                                              xFraction: scaledX & 31, yFraction: scaledY & 31))
                    }
                }
                guard let peak = Self.peak(samples, pixels: pixels, width: width, scratch: &scratch) else { return nil }
                return Profile(position: Double(interval) + 0.5, samples: samples, referenceDepth: peak)
            }
        }
        let supported = prepared.map { Self.distributed($0.map(\.position)) }
        guard supported[0] || supported[2], supported[1] || supported[3] else { return nil }
        self.width = width
        self.height = height
        self.grid = grid
        profiles = prepared
    }

    func measure(_ current: GrayFrame) -> Measurement? {
        guard current.width == width, current.height == height, current.pixels.count >= width * height else { return nil }
        return current.pixels.withUnsafeBufferPointer { buffer in
            measurePixels(GrayRimPixels(samples:buffer))
        }
    }

    func measure(_ current:StationaryPixels)->Measurement? {
        guard current.width==width,current.height==height else {return nil}
        return measurePixels(current)
    }

    private func measurePixels<P:RimPixels>(_ pixels:P)->Measurement? {
        var scratch = [Int](repeating: 0, count: Self.depthSamples)
        var offsets: [Offset] = []
        offsets.reserveCapacity(4 * Self.intervals)
        var axes = Set<Int>()
        var sides = 0
        for (side, profiles) in profiles.enumerated() {
            guard Self.distributed(profiles.map(\.position)) else { continue }
            let matches = profiles.compactMap { profile -> EdgeMatch? in
                guard let peak = Self.peak(profile.samples, pixels: pixels, width: width, scratch: &scratch) else { return nil }
                return EdgeMatch(position: profile.position, reference: profile.referenceDepth, current: peak)
            }
            // Fit both edge lines. The second fit sees only the samples
            // that are still consistent with the first line.
            let referenceInliers = Self.lineInliers(matches, using: \.reference)
            let inliers = Self.lineInliers(referenceInliers, using: \.current)
            guard Self.distributed(inliers.map(\.position)) else { continue }
            let axis = side.isMultiple(of: 2) ? 1 : 0
            let sign = side == 0 || side == 3 ? -1.0 : 1.0
            axes.insert(axis)
            sides += 1
            for match in inliers {
                offsets.append(Offset(axis: axis, turn: sign * (9 - match.position),
                                      distance: sign * (match.current - match.reference)))
            }
        }
        guard axes.count == 2 else { return nil }
        return fitMotion(offsets, sides: sides)
    }

    private static func depth(at index: Int) -> Double {
        0.22 + Double(index) * 0.01
    }

    private static func peak<P:RimPixels>(_ samples: [Sample], pixels: P, width: Int,
                             scratch: inout [Int]) -> Double? {
        samples.withUnsafeBufferPointer { buffer in
            var start = 0
            for index in scratch.indices {
                var total = 0
                for sample in 0..<along.count {
                    total += buffer[start + sample].luminance(pixels, width: width)
                }
                scratch[index] = total
                start += along.count
            }
        }
        // Profiles store sums of five luma samples to avoid per-sample division.
        let end = depthSamples - 6
        var strength = Int.min
        var best = 0
        for index in 0..<end {
            let contrast = scratch[index] - scratch[index + 6]
            if contrast > strength {
                strength = contrast
                best = index
            }
        }
        guard strength >= 24 * along.count else { return nil }
        var weight = 0
        var weightedDepth = 0.0
        for index in max(0, best - 4)...min(end - 1, best + 4) {
            let contribution = max(0, 2 * (scratch[index] - scratch[index + 6]) - strength)
            weight += contribution
            weightedDepth += Double(contribution) * depth(at: index + 3)
        }
        let peak = weightedDepth / Double(weight)
        return (0.34...0.94).contains(peak) ? peak : nil
    }

    private struct EdgeMatch {
        let position: Double
        let reference: Double
        let current: Double
    }

    private static func distributed(_ positions: [Double]) -> Bool {
        guard positions.count >= 9 else { return false }
        return positions[1] < 8 && positions[positions.count - 2] >= 10
    }

    private static func lineInliers(_ matches: [EdgeMatch], using depth: KeyPath<EdgeMatch, Double>) -> [EdgeMatch] {
        guard distributed(matches.map(\.position)) else { return [] }
        let count = Double(matches.count)
        let center = matches.reduce(0) { $0 + $1.position } / count
        let mean = matches.reduce(0) { $0 + $1[keyPath: depth] } / count
        var covariance = 0.0
        var variance = 0.0
        for match in matches {
            let position = match.position - center
            covariance += position * (match[keyPath: depth] - mean)
            variance += position * position
        }
        let slope = covariance / variance
        return matches.filter { abs($0[keyPath: depth] - (mean + slope * ($0.position - center))) < 0.07 }
    }

    private func fitMotion(_ offsets: [Offset], sides: Int) -> Measurement? {
        // Each outward normal measures just one translation axis. Eliminating
        // these two intercepts by centering leaves a one-variable rotation fit.
        var count = [0.0, 0.0]
        var turns = [0.0, 0.0]
        var distances = [0.0, 0.0]
        for offset in offsets {
            count[offset.axis] += 1
            turns[offset.axis] += offset.turn
            distances[offset.axis] += offset.distance
        }
        for axis in 0..<2 {
            turns[axis] /= count[axis]
            distances[axis] /= count[axis]
        }
        var covariance = 0.0
        var variance = 0.0
        for offset in offsets {
            let turn = offset.turn - turns[offset.axis]
            covariance += turn * (offset.distance - distances[offset.axis])
            variance += turn * turn
        }
        guard variance > 0 else { return nil }
        let angle = covariance / variance
        let tx = distances[0] - angle * turns[0]
        let ty = distances[1] - angle * turns[1]
        let residuals = offsets.map { offset in
            abs((offset.axis == 0 ? tx : ty) + angle * offset.turn - offset.distance)
        }.sorted()
        let rank = Double(residuals.count - 1) * 0.9
        let lower = Int(rank)
        let upper = min(lower + 1, residuals.count - 1)
        let residual = residuals[lower] + (residuals[upper] - residuals[lower]) * (rank - Double(lower))

        let c = cos(angle)
        let s = sin(angle)
        var maximum = 0.0
        for y in [0.0, 18.0] {
            for x in [0.0, 18.0] {
                let movedX = 9 + tx + c * (x - 9) - s * (y - 9)
                let movedY = 9 + ty + s * (x - 9) + c * (y - 9)
                let previous = grid.point(col: x, row: y)
                let moved = grid.point(col: movedX, row: movedY)
                let shift = hypot((moved.x - previous.x) * Double(width - 1),
                                  (moved.y - previous.y) * Double(height - 1))
                guard shift.isFinite else { return nil }
                maximum = max(maximum, shift)
            }
        }
        return Measurement(maximumPixels: maximum, residualCells: residual, sides: sides)
    }
}
