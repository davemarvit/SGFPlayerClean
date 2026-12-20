import Foundation

/// Exact intensity differences on grayscale planes in the same registered coordinates.
/// The caller owns alignment, reference provenance and all scheduling and safety decisions.
enum CameraTileDifference {
    static let tileSize = 16

    struct Plane: Sendable {
        let pixels: [UInt8]
        let width: Int
        let height: Int
        let stride: Int
        /// An omitted mask declares the whole plane valid. With a mask, every
        /// compared pixel must be covered (nonzero), including partial edge tiles.
        let coverage: [UInt8]?
        let coverageStride: Int?

        init(pixels: [UInt8], width: Int, height: Int, stride: Int? = nil,
             coverage: [UInt8]? = nil, coverageStride: Int? = nil) {
            self.pixels = pixels
            self.width = width
            self.height = height
            self.stride = stride ?? width
            self.coverage = coverage
            self.coverageStride = coverageStride
        }

        fileprivate var isUsable: Bool {
            guard containsImage(count: pixels.count, stride: stride) else { return false }
            guard let coverage else { return coverageStride == nil }
            let maskStride = coverageStride ?? width
            guard containsImage(count: coverage.count, stride: maskStride) else { return false }
            for row in 0..<height {
                let start = row * maskStride
                if coverage[start..<(start + width)].contains(0) { return false }
            }
            return true
        }

        private func containsImage(count: Int, stride: Int) -> Bool {
            guard width > 0, height > 0, stride >= width, count >= width else { return false }
            // The final row only needs its visible bytes. This check also
            // bounds all row-offset arithmetic before the SIMD loads.
            return height - 1 <= (count - width) / stride
        }
    }

    struct Result: Equatable, Sendable {
        let mean: Double
        let peakTileMean: Double
        let peakPixelDifference: UInt8
        /// Row-major sums. A full tile fits in UInt16 (16 × 16 × 255).
        let tileSums: [UInt16]
    }

    struct Comparison: Sendable {
        let previous: Result?
        let reference: Result?
    }

    static func compare(current: Plane, previous: Plane?, reference: Plane?) -> Comparison {
        guard current.isUsable else { return Comparison(previous: nil, reference: nil) }
        return Comparison(previous: comparePair(current, previous),
                          reference: comparePair(current, reference))
    }

    private static func comparePair(_ current: Plane, _ other: Plane?) -> Result? {
        guard let other, other.width == current.width, other.height == current.height,
              other.isUsable else { return nil }

        let width = current.width
        let height = current.height
        let tileColumns = (width - 1) / tileSize + 1
        let tileRows = (height - 1) / tileSize + 1
        var tileSums: [UInt16] = []
        tileSums.reserveCapacity(tileColumns * tileRows)
        var total = 0.0
        var peakTileMean = 0.0
        var peakPixels = SIMD16<UInt8>(repeating: 0)
        var peakEdgePixel: UInt8 = 0

        current.pixels.withUnsafeBytes { currentPixels in
            other.pixels.withUnsafeBytes { otherPixels in
                for tileRow in 0..<tileRows {
                    let y = tileRow * tileSize
                    let rows = min(height - y, tileSize)
                    for tileColumn in 0..<tileColumns {
                        let x = tileColumn * tileSize
                        let columns = min(width - x, tileSize)
                        var sum: UInt16 = 0
                        if columns == tileSize {
                            var lanes = SIMD16<UInt16>(repeating: 0)
                            for row in y..<(y + rows) {
                                let lhs = currentPixels.loadUnaligned(
                                    fromByteOffset: row * current.stride + x, as: SIMD16<UInt8>.self)
                                let rhs = otherPixels.loadUnaligned(
                                    fromByteOffset: row * other.stride + x, as: SIMD16<UInt8>.self)
                                let differences = pointwiseMax(lhs, rhs) &- pointwiseMin(lhs, rhs)
                                lanes &+= SIMD16<UInt16>(truncatingIfNeeded: differences)
                                peakPixels = pointwiseMax(peakPixels, differences)
                            }
                            sum = lanes.wrappedSum()
                        } else {
                            for row in y..<(y + rows) {
                                let currentOffset = row * current.stride + x
                                let otherOffset = row * other.stride + x
                                for column in 0..<columns {
                                    let lhs = currentPixels[currentOffset + column]
                                    let rhs = otherPixels[otherOffset + column]
                                    let difference = max(lhs, rhs) - min(lhs, rhs)
                                    sum += UInt16(difference)
                                    peakEdgePixel = max(peakEdgePixel, difference)
                                }
                            }
                        }
                        tileSums.append(sum)
                        total += Double(sum)
                        peakTileMean = max(peakTileMean, Double(sum) / Double(columns * rows))
                    }
                }
            }
        }
        return Result(mean: total / (Double(width) * Double(height)),
                      peakTileMean: peakTileMean,
                      peakPixelDifference: max(peakPixels.max(), peakEdgePixel),
                      tileSums: tileSums)
    }
}
