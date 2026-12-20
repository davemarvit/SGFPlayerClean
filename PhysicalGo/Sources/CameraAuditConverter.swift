import Accelerate
import CoreGraphics
import Foundation

/// Opt-in shadow conversion for opaque DeviceRGB BGRA snapshots.
final class CameraAuditConverter {
    struct Output {
        let width: Int
        let height: Int
        let pixels: [UInt8]
        let colorBytes: [UInt8]?
    }

    private static let bgra = CGBitmapInfo.byteOrder32Little.union(
        CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue)
    )

    private let deviceRGB: CGColorSpace
    private let grayConverter: vImageConverter

    init?() {
        let deviceRGB = CGColorSpaceCreateDeviceRGB()
        guard var source = vImage_CGImageFormat(
            bitsPerComponent: 8, bitsPerPixel: 32, colorSpace: deviceRGB, bitmapInfo: Self.bgra
        ), var destination = vImage_CGImageFormat(
            bitsPerComponent: 8, bitsPerPixel: 8, colorSpace: CGColorSpaceCreateDeviceGray(),
            bitmapInfo: CGBitmapInfo(rawValue: 0)
        ) else { return nil }

        var error: vImage_Error = kvImageNoError
        let converter = vImageConverter_CreateWithCGImageFormat(&source, &destination, nil, 0, &error)
        guard let grayConverter = converter?.takeRetainedValue(), error == kvImageNoError else { return nil }
        self.deviceRGB = deviceRGB
        self.grayConverter = grayConverter
    }

    /// Returns nil when the snapshot is outside the validated format or vImage reports an error.
    func convert(_ image: CGImage, includeColor: Bool = true) -> Output? {
        let width = image.width
        let height = image.height
        let rowBytes = image.bytesPerRow
        guard !image.isMask, image.bitsPerComponent == 8, image.bitsPerPixel == 32,
              image.bitmapInfo == Self.bgra, image.decode == nil, image.renderingIntent == .defaultIntent,
              let colorSpace = image.colorSpace, CFEqual(colorSpace, deviceRGB),
              width > 0, height > 0, width <= Int.max / 4,
              rowBytes >= width * 4, rowBytes.isMultiple(of: 4), height <= Int.max / rowBytes,
              let data = image.dataProvider?.data, CFDataGetLength(data) >= rowBytes * height,
              let base = CFDataGetBytePtr(data) else { return nil }

        return withExtendedLifetime(data) {
            let packedRowBytes = width * 4
            // Each little-endian word covers two BGRA pixels. Skip row padding.
            let alphaMask: UInt64 = 0xFF00_0000_FF00_0000
            let pairedBytes = (width / 2) * 8
            for row in 0..<height {
                let rowStart = UnsafeRawPointer(base.advanced(by: row * rowBytes))
                for offset in stride(from: 0, to: pairedBytes, by: 8) {
                    let pair = UInt64(littleEndian: rowStart.loadUnaligned(fromByteOffset: offset, as: UInt64.self))
                    guard pair & alphaMask == alphaMask else { return nil }
                }
                if pairedBytes < packedRowBytes {
                    guard rowStart.load(fromByteOffset: packedRowBytes - 1, as: UInt8.self) == 255 else { return nil }
                }
            }

            var source = vImage_Buffer(data: UnsafeMutableRawPointer(mutating: base),
                                       height: UInt(height), width: UInt(width), rowBytes: rowBytes)
            let pixelCount = width * height
            let pixels = [UInt8](unsafeUninitializedCapacity: pixelCount) { bytes, initializedCount in
                var destination = vImage_Buffer(data: bytes.baseAddress, height: UInt(height),
                                                width: UInt(width), rowBytes: width)
                let status = vImageConvert_AnyToAny(grayConverter, &source, &destination, nil, 0)
                initializedCount = status == kvImageNoError ? pixelCount : 0
            }
            guard pixels.count == pixelCount else { return nil }

            var colorBytes: [UInt8]?
            if includeColor {
                let colorCount = packedRowBytes * height
                let rgba = [UInt8](unsafeUninitializedCapacity: colorCount) { bytes, initializedCount in
                    var destination = vImage_Buffer(data: bytes.baseAddress, height: UInt(height),
                                                    width: UInt(width), rowBytes: packedRowBytes)
                    let status = vImagePermuteChannels_ARGB8888(&source, &destination, [2, 1, 0, 3], 0)
                    initializedCount = status == kvImageNoError ? colorCount : 0
                }
                guard rgba.count == colorCount else { return nil }
                colorBytes = rgba
            }

            return Output(width: width, height: height, pixels: pixels, colorBytes: colorBytes)
        }
    }
}
