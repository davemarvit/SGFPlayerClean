import CoreGraphics
import CoreImage
import CoreVideo
import Foundation

/// Snapshot the requested BGRA capture format without a GPU render/readback.
/// The provider owns a copy, never a retained camera-pool buffer. No timestamps
/// or admission decisions are created here. Other formats/color profiles keep the CI fallback.
enum CameraFrameImage {
    static func copyForSafety(_ buffer: CVPixelBuffer, context: CIContext) -> CGImage? {
        guard CVPixelBufferGetPixelFormatType(buffer) == kCVPixelFormatType_32BGRA,
              !CVPixelBufferIsPlanar(buffer),
              (1...1920).contains(CVPixelBufferGetWidth(buffer)),
              (1...1080).contains(CVPixelBufferGetHeight(buffer)) else { return nil }
        return copyBGRA(buffer) ?? renderBGRA(buffer, context: context)
    }

    static func renderBGRA(_ buffer: CVPixelBuffer, context: CIContext) -> CGImage? {
        let image = CIImage(cvPixelBuffer: buffer)
        return context.createCGImage(image, from: image.extent, format: .BGRA8,
            colorSpace: CGColorSpaceCreateDeviceRGB(), deferred: false)
    }

    static func copyBGRA(_ buffer:CVPixelBuffer)->CGImage? {
        guard CVPixelBufferGetPixelFormatType(buffer)==kCVPixelFormatType_32BGRA,
              !CVPixelBufferIsPlanar(buffer),
              CVPixelBufferLockBaseAddress(buffer,.readOnly)==kCVReturnSuccess else {return nil}
        defer {CVPixelBufferUnlockBaseAddress(buffer,.readOnly)}
        let width=CVPixelBufferGetWidth(buffer),height=CVPixelBufferGetHeight(buffer)
        let stride=CVPixelBufferGetBytesPerRow(buffer)
        guard width>0,height>0,width<=Int.max/4,stride>=width*4,
              height<=Int.max/stride,let base=CVPixelBufferGetBaseAddress(buffer) else {return nil}
        let color=CGColorSpaceCreateDeviceRGB()
        if let source=CVImageBufferGetColorSpace(buffer)?.takeUnretainedValue(),!CFEqual(source,color) {return nil}
        // Exclude capture-pool padding from fingerprints and exported pixels.
        let rowBytes=width*4
        var bytes=Data(count:rowBytes*height)
        bytes.withUnsafeMutableBytes {destination in
            for row in 0..<height {memcpy(destination.baseAddress!+row*rowBytes,base+row*stride,rowBytes)}
        }
        guard let provider=CGDataProvider(data:bytes as CFData) else {return nil}
        return CGImage(width:width,height:height,bitsPerComponent:8,bitsPerPixel:32,
            bytesPerRow:rowBytes,space:color,
            bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.premultipliedFirst.rawValue).union(.byteOrder32Little),
            provider:provider,decode:nil,shouldInterpolate:false,intent:.defaultIntent)
    }
}
