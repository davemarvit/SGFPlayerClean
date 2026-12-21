// Generated from Build 374 by make_samples.py
@testable import PhysicalGoTestRuntime
import Foundation

/// Relative movement of the physical wooden rim against a fixed registered view.
struct DirectRim {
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
        func luminance(_ pixels: BGRA, width: Int) -> Int {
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

    init?(reference: BGRA, grid: BoardCalibration) {
        // The commissioned rim support distribution is defined for 19 lines.
        guard grid.size == Self.intervals + 1, reference.width >= 4, reference.height >= 4,
              reference.width <= reference.count / reference.height else { return nil }
        let width = reference.width
        let height = reference.height
        let extent = Double(Self.intervals)
        let prepared = reference.read { pixels in
            var scratch = [Int](repeating: 0, count: Self.depthSamples)
            return (0..<4).map { side in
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
        }
        let supported = prepared.map { Self.distributed($0.map(\.position)) }
        guard supported[0] || supported[2], supported[1] || supported[3] else { return nil }
        self.width = width
        self.height = height
        self.grid = grid
        profiles = prepared
    }

    func measure(_ current: BGRA) -> Measurement? {
        guard current.width == width, current.height == height, current.count >= width * height else { return nil }
        return current.read { pixels in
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
    }

    private static func depth(at index: Int) -> Double {
        0.22 + Double(index) * 0.01
    }

    private static func peak(_ samples: [Sample], pixels: BGRA, width: Int,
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

enum DirectSampling {
    static func sample(_ frame:BGRA,calibration:BoardCalibration,observation:BoardObservation?=nil,boundary:HandBoardBoundary?=nil)->HandOutlineFrame {
        let n=Int((Double(calibration.size-1)+2*HandOutlineFrame.margin)*HandOutlineFrame.scale)+1
        var pixels=[HandOutlineFrame.Pixel]();pixels.reserveCapacity(n*n)
        let polygon=boundary?.vertices.map {vertex -> (Double,Double) in
            let p=calibration.point(col:vertex.x,row:vertex.y)
            return (p.x*Double(frame.width-1),p.y*Double(frame.height-1))
        }
        if let boundary,let polygon {
            // Extrapolated grid points can cross a projective horizon even
            // when all four grid corners are valid. An unavailable wood
            // projection supplies unknown pixels, never fabricated clearance.
            let axes=calibration.projectiveAxes,scale=Double(calibration.size-1)
            let denominators=boundary.vertices.map{1+axes[0].2*$0.x/scale+axes[1].2*$0.y/scale}
            let visible=boundary.size==calibration.size && denominators.allSatisfy{$0.isFinite && $0>1e-8} &&
                polygon.allSatisfy{$0.0.isFinite && $0.1.isFinite && (0...Double(frame.width-1)).contains($0.0) && (0...Double(frame.height-1)).contains($0.1)}
            guard visible else {return .init(width:n,cells:calibration.size,pixels:Array(repeating:.invalid,count:n*n),boundary:boundary)}
        }
        let edges=polygon.map {points in (0..<4).map {i -> (Double,Double,Double) in
            let a=points[i],b=points[(i+1)%4],dx=b.0-a.0,dy=b.1-a.1,length=hypot(dx,dy)
            return (-dy/length,dx/length,(dy*a.0-dx*a.1)/length)
        }}
        func footprintDepth(_ x:Int,_ y:Int)->Double {
            guard let edges else {return .infinity}
            var depth=Double.infinity
            for edge in edges {depth=min(depth,edge.0*Double(x)+edge.1*Double(y)+edge.2)}
            return depth
        }
        func containsPixel(_ x:Int,_ y:Int)->Bool {
            guard let polygon else {return true}
            for i in 0..<4 {
                let a=polygon[i],b=polygon[(i+1)%4]
                if (b.0-a.0)*(Double(y)-a.1)-(b.1-a.1)*(Double(x)-a.0)<0 {return false}
            }
            return true
        }
        for row in 0..<n {for col in 0..<n {
            let x=Double(col)/HandOutlineFrame.scale-HandOutlineFrame.margin
            let y=Double(row)/HandOutlineFrame.scale-HandOutlineFrame.margin
            let point=calibration.point(col:x,row:y)
            guard point.x.isFinite,point.y.isFinite,(0...1).contains(point.x),(0...1).contains(point.y) else {
                pixels.append(.invalid);continue
            }
            if let boundary {
                let interior=boundary.contains(x:x,y:y)
                // Exterior samples are connectivity context only. Partition
                // each actual patch so exterior pixels cannot contaminate an
                // interior foreground sample (or the reverse).
                let depth=footprintDepth(Int((point.x*Double(frame.width-1)).rounded()),Int((point.y*Double(frame.height-1)).rounded()))
                // Most footprints lie wholly on one side. Their furthest 3x3
                // pixel is sqrt(2) from the rounded center; only the narrow
                // boundary band needs per-pixel clipping.
                let wholePatch=(interior && depth>1.414213563) || (!interior && depth < -1.414213563)
                if wholePatch,let light=frame.patchMean(point),let color=frame.patchColor(point) {
                    pixels.append(.init(red:Float(color.red),green:Float(color.green),light:Float(light)))
                } else if !wholePatch,let patch=frame.boundedHandPatch(point,containsPixel:{containsPixel($0,$1)==interior}) {
                    pixels.append(.init(red:Float(patch.color.red),green:Float(patch.color.green),light:Float(patch.light)))
                } else {pixels.append(.invalid)}
            } else if let light=frame.patchMean(point),let color=frame.patchColor(point) {
                pixels.append(.init(red:Float(color.red),green:Float(color.green),light:Float(light)))
            } else {pixels.append(.invalid)}
        }}
        // Only this frame's independent, confident circular white-stone fits
        // can explain foreground changes. History never supplies these masks.
        let stones=(observation?.footprints ?? []).filter {shape in
            // Outer-line stones can have a less complete fitted outline near
            // the board edge. Require a centered fit and stronger current
            // occupancy evidence there; verifiedWhiteStones still checks the
            // radius and all nine bright, neutral core samples before masking.
            let outer=shape.row==0 || shape.col==0 || shape.row==calibration.size-1 || shape.col==calibration.size-1
            let centered=hypot(shape.center.x-Double(shape.col),shape.center.y-Double(shape.row))<=0.2
            let edgeFit=outer && centered && shape.quality>=0.90 && observation?.readings.contains(where:{
                $0.row==shape.row && $0.col==shape.col && $0.occupancy == .white && $0.confidence>=0.99
            }) == true
            return (shape.quality>=0.95 || edgeFit) && observation?.readings.contains(where:{
                $0.row==shape.row && $0.col==shape.col && $0.occupancy == .white && $0.confidence>=0.95
            }) == true
        }.map {HandOutlineFrame.WhiteStone(x:$0.center.x,y:$0.center.y,radiusX:$0.radiusCol,radiusY:$0.radiusRow)}
        return .init(width:n,cells:calibration.size,pixels:pixels,whiteStones:stones,boundary:boundary)
    }
}
