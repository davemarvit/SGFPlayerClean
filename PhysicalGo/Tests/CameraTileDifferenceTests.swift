import Foundation

func runCameraTileDifferenceTests() {
    typealias Difference = CameraTileDifference
    typealias Plane = Difference.Plane

    func makePlane(width: Int, height: Int, stride: Int, padding: UInt8,
                   pixel: (Int, Int) -> UInt8) -> Plane {
        var bytes = [UInt8](repeating: padding, count: (height - 1) * stride + width)
        for y in 0..<height {
            for x in 0..<width {
                bytes[y * stride + x] = pixel(x, y)
            }
        }
        return Plane(pixels: bytes, width: width, height: height, stride: stride)
    }

    // Compare every tile and summary against independent scalar arithmetic.
    for (width, height) in [(1, 3), (15, 17), (16, 16), (17, 15), (33, 35), (640, 640)] {
        let current = makePlane(width: width, height: height, stride: width + 5, padding: 255) {
            UInt8(truncatingIfNeeded: 19 * $0 + 83 * $1 + 11 * ($0 ^ $1))
        }
        let other = makePlane(width: width, height: height, stride: width + 3, padding: 1) {
            UInt8(truncatingIfNeeded: 211 * $0 - 97 * $1 + 13)
        }
        let result = Difference.compare(current: current, previous: other, reference: current)
        let tileColumns = (width + 15) / 16
        let tileRows = (height + 15) / 16
        var sums = [UInt16](repeating: 0, count: tileColumns * tileRows)
        var counts = [Int](repeating: 0, count: sums.count)
        var peak = 0
        for y in 0..<height {
            for x in 0..<width {
                let tile = y / 16 * tileColumns + x / 16
                let delta = abs(Int(current.pixels[y * current.stride + x]) -
                                Int(other.pixels[y * other.stride + x]))
                sums[tile] += UInt16(delta)
                counts[tile] += 1
                peak = max(peak, delta)
            }
        }
        guard let actual = result.previous, let fixed = result.reference else {
            preconditionFailure("Comparable planes should return both measurements")
        }
        precondition(actual.tileSums == sums, "SIMD and scalar tile sums differ")
        precondition(actual.peakPixelDifference == UInt8(peak))
        precondition(actual.peakTileMean == zip(sums, counts).map { Double($0) / Double($1) }.max())
        precondition(actual.mean == sums.reduce(0.0) { $0 + Double($1) } / Double(width * height))
        precondition(fixed.tileSums == Array(repeating: 0, count: sums.count))
    }

    let white = Plane(pixels: [UInt8](repeating: 255, count: 256), width: 16, height: 16)
    let black = Plane(pixels: [UInt8](repeating: 0, count: 256), width: 16, height: 16)
    let contrast = Difference.compare(current: white, previous: black, reference: nil)
    precondition(contrast.previous?.tileSums == [65_280], "Full-contrast accumulation wrapped")
    precondition(contrast.reference == nil)

    let clear = makePlane(width: 64, height: 64, stride: 64, padding: 0) { _, _ in 100 }
    let held = makePlane(width: 64, height: 64, stride: 64, padding: 0) { x, y in
        (15...16).contains(x) && (15...16).contains(y) ? 228 : 100
    }
    let local = Difference.compare(current: held, previous: held, reference: clear)
    precondition(local.previous?.peakTileMean == 0)
    precondition(local.reference?.mean == 0.125)
    precondition(local.reference?.peakTileMean == 0.5)
    precondition(local.reference?.peakPixelDifference == 128)
    precondition(local.reference?.tileSums.filter { $0 > 0 }.count == 4,
                 "Local change at a four-tile boundary was lost")
    let withdrawn = Difference.compare(current: clear, previous: held, reference: clear)
    precondition(withdrawn.previous?.peakPixelDifference == 128)
    precondition(withdrawn.reference?.peakPixelDifference == 0)

    // Subpixel translation of a synthetic vertical edge. The fixed reference
    // retains the accumulated difference even when each incremental step is small.
    func translatedEdge(step: Int) -> Plane {
        makePlane(width: 64, height: 64, stride: 64, padding: 0) { x, _ in
            UInt8(20 + 16 * min(8, max(0, 8 * (x - 24) - step)))
        }
    }
    let drift = Difference.compare(current: translatedEdge(step: 16),
                                   previous: translatedEdge(step: 15), reference: translatedEdge(step: 0))
    precondition(drift.previous?.peakTileMean == 1)
    precondition(drift.reference?.peakTileMean == 16)
    let brightened = makePlane(width: 64, height: 64, stride: 64, padding: 0) { _, _ in 103 }
    let exposure = Difference.compare(current: brightened, previous: clear, reference: clear)
    precondition(exposure.previous?.peakTileMean == 3)
    precondition(exposure.previous?.mean == 3, "Uniform exposure change did not remain visible")

    let pixels: [UInt8] = [10, 20, 7, 30, 40]
    let padded = Plane(pixels: pixels, width: 2, height: 2, stride: 3,
                       coverage: [1, 2, 0, 0, 3, 4], coverageStride: 4)
    let packed = Plane(pixels: [10, 20, 30, 40], width: 2, height: 2)
    precondition(Difference.compare(current: padded, previous: packed, reference: nil).previous?.mean == 0)
    let invalid: [Plane] = [
        Plane(pixels: pixels, width: 0, height: 2),
        Plane(pixels: pixels, width: 2, height: -1),
        Plane(pixels: pixels, width: 2, height: 2, stride: 1),
        Plane(pixels: pixels, width: 2, height: 2, stride: 4),
        Plane(pixels: pixels, width: 2, height: .max, stride: .max),
        Plane(pixels: pixels, width: 2, height: 2, coverage: []),
        Plane(pixels: pixels, width: 2, height: 2, coverage: [1, 1, 1, 1], coverageStride: 1),
        Plane(pixels: pixels, width: 2, height: 2, coverage: [1, 1, 1, 1], coverageStride: .max),
        Plane(pixels: pixels, width: 2, height: 2, coverage: [1, 1, 1, 0]),
        Plane(pixels: pixels, width: 2, height: 2, coverageStride: 2),
    ]
    for plane in invalid {
        let invalidCurrent = Difference.compare(current: plane, previous: packed, reference: packed)
        precondition(invalidCurrent.previous == nil)
        precondition(invalidCurrent.reference == nil)
        let invalidPrevious = Difference.compare(current: packed, previous: plane, reference: packed)
        precondition(invalidPrevious.previous == nil)
        precondition(invalidPrevious.reference?.mean == 0)
        let invalidReference = Difference.compare(current: packed, previous: packed, reference: plane)
        precondition(invalidReference.previous?.mean == 0)
        precondition(invalidReference.reference == nil)
    }
    let mismatch = Plane(pixels: [10, 20, 30, 40], width: 1, height: 4)
    precondition(Difference.compare(current: packed, previous: mismatch, reference: nil).previous == nil)
    print("PASS: camera tile difference, scalar agreement, edges, local change, drift and invalid coverage")
}
