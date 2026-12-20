import CoreGraphics
import Foundation

@main
struct CameraAuditConverterTests {
    private static let deviceRGB = CGColorSpaceCreateDeviceRGB()
    private static let bgra = CGBitmapInfo.byteOrder32Little.union(
        CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue)
    )
    private static let rgba = CGBitmapInfo.byteOrder32Big.union(
        CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
    )

    private static func image(
        width: Int, height: Int, rowBytes: Int,
        colorSpace: CGColorSpace = deviceRGB, bitmapInfo: CGBitmapInfo = bgra,
        alpha: UInt8 = 255, alphaIndex: Int? = nil, intent: CGColorRenderingIntent = .defaultIntent,
        decode: [CGFloat]? = nil
    ) -> CGImage {
        // Only active pixels are opaque. Padding deliberately contains zeros.
        var bytes = [UInt8](repeating: 0, count: rowBytes * height)
        for row in 0..<height {
            for column in 0..<width {
                let index = row * width + column
                let offset = row * rowBytes + column * 4
                bytes[offset] = UInt8(truncatingIfNeeded: index)
                bytes[offset + 1] = UInt8(truncatingIfNeeded: index >> 8)
                bytes[offset + 2] = UInt8(truncatingIfNeeded: index >> 16)
                bytes[offset + 3] = index == (alphaIndex ?? width * height - 1) ? alpha : 255
            }
        }
        let provider = CGDataProvider(data: Data(bytes) as CFData)!
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                       bytesPerRow: rowBytes, space: colorSpace, bitmapInfo: bitmapInfo,
                       provider: provider, decode: decode, shouldInterpolate: false, intent: intent)!
    }

    private static func referenceColor(_ image: CGImage) -> [UInt8] {
        let rowBytes = image.width * 4
        var pixels = [UInt8](repeating: 0, count: rowBytes * image.height)
        pixels.withUnsafeMutableBytes { bytes in
            let context = CGContext(data: bytes.baseAddress, width: image.width, height: image.height,
                                    bitsPerComponent: 8, bytesPerRow: rowBytes,
                                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: rgba.rawValue)!
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        return pixels
    }

    static func main() {
        let converter = CameraAuditConverter()!
        for (width, height, padding) in [(1, 1, 0), (13, 7, 12), (257, 3, 0), (1920, 1080, 0), (4096, 4096, 0)] {
            let fixture = image(width: width, height: height, rowBytes: width * 4 + padding)
            let reference = GrayFrame(image: fixture, includeColor: false)!
            let converted = converter.convert(fixture)!
            precondition(converted.width == width && converted.height == height, "Frame dimensions")
            precondition(converted.pixels == reference.pixels, "Exact GrayFrame luminance for \(width)x\(height)")
            precondition(converted.colorBytes == referenceColor(fixture), "Exact GrayFrame RGBA for \(width)x\(height)")
        }

        let padded = image(width: 13, height: 7, rowBytes: 64)
        let grayOnly = converter.convert(padded, includeColor: false)!
        precondition(grayOnly.pixels == GrayFrame(image: padded, includeColor: false)!.pixels)
        precondition(grayOnly.colorBytes == nil)

        let profile = CGColorSpace(name: CGColorSpace.sRGB)!
        precondition(converter.convert(image(width: 3, height: 2, rowBytes: 12, colorSpace: profile)) == nil)
        precondition(converter.convert(image(width: 3, height: 2, rowBytes: 12, bitmapInfo: rgba)) == nil)
        precondition(converter.convert(image(width: 4, height: 2, rowBytes: 16, alpha: 254)) == nil)
        precondition(converter.convert(image(width: 4, height: 2, rowBytes: 16, alpha: 254, alphaIndex: 0)) == nil)
        precondition(converter.convert(image(width: 3, height: 2, rowBytes: 12, alpha: 0), includeColor: false) == nil)
        precondition(converter.convert(image(width: 3, height: 2, rowBytes: 13)) == nil)
        precondition(converter.convert(image(width: 3, height: 2, rowBytes: 12, intent: .absoluteColorimetric)) == nil)
        precondition(converter.convert(image(width: 3, height: 2, rowBytes: 12, decode: [1, 0, 0, 1, 0, 1])) == nil)
        precondition(converter.convert(padded)?.pixels == grayOnly.pixels, "Reuse after unsupported input")
        print("CameraAuditConverter passed 5 exact comparisons, including all RGB triples, gray-only conversion, and 8 refusal controls.")
    }
}
