import Foundation
import CoreVideo
import CoreGraphics
import CoreImage

@main struct CameraFrameImageTests {
 static func main() {
  var checks=0
  func check(_ value:Bool,_ message:String) {precondition(value,message);checks+=1}
  func buffer(_ width:Int,_ height:Int)->CVPixelBuffer {
   var result:CVPixelBuffer?
   check(CVPixelBufferCreate(nil,width,height,kCVPixelFormatType_32BGRA,
    [kCVPixelBufferBytesPerRowAlignmentKey:128] as CFDictionary,&result)==kCVReturnSuccess,"Create BGRA")
   return result!
  }
  func fill(_ b:CVPixelBuffer,_ value:UInt8?=nil,alpha:UInt8=255) {
   CVPixelBufferLockBaseAddress(b,[]);defer {CVPixelBufferUnlockBaseAddress(b,[])}
   let w=CVPixelBufferGetWidth(b),h=CVPixelBufferGetHeight(b),stride=CVPixelBufferGetBytesPerRow(b)
   let p=CVPixelBufferGetBaseAddress(b)!.assumingMemoryBound(to:UInt8.self)
   for y in 0..<h {for x in 0..<w {let o=y*stride+x*4
    p[o]=min(alpha,value ?? UInt8((x*3+y)%256));p[o+1]=min(alpha,value ?? UInt8((x+y*5)%256))
    p[o+2]=min(alpha,value ?? UInt8((x*7+y*3)%256));p[o+3]=alpha
   }}
  }
  for (w,h) in [(13,7),(1920,1080)] {
   let b=buffer(w,h);fill(b)
   let image=CameraFrameImage.copyBGRA(b)!
   check(image.width==w && image.height==h,"Image dimensions")
   check(image.bytesPerRow==w*4,"Padded source is packed without exporting padding")
   let original=Data(referencing:image.dataProvider!.data!)
   CVPixelBufferLockBaseAddress(b,.readOnly)
   var source=Data()
   for row in 0..<h {source.append(Data(bytes:CVPixelBufferGetBaseAddress(b)!+row*CVPixelBufferGetBytesPerRow(b),count:w*4))}
   CVPixelBufferUnlockBaseAddress(b,.readOnly)
   check(original==source,"Exact source bytes and channel order")
   fill(b,17)
   check(Data(referencing:image.dataProvider!.data!)==original,"Reused capture buffer cannot mutate published image")
  }
  let b=buffer(1920,1080);fill(b)
  let profiled=buffer(13,7);fill(profiled)
  CVBufferSetAttachment(profiled,kCVImageBufferCGColorSpaceKey,CGColorSpace(name:CGColorSpace.displayP3)!, .shouldPropagate)
  check(CameraFrameImage.copyBGRA(profiled)==nil,"Tagged color conversion must use the original CI fallback")
  var mono:CVPixelBuffer?
  check(CVPixelBufferCreate(nil,16,16,kCVPixelFormatType_OneComponent8,nil,&mono)==kCVReturnSuccess,"Create non-BGRA buffer")
  check(CameraFrameImage.copyBGRA(mono!)==nil,"Unsupported format must not be interpreted as BGRA")
  var detached:CGImage?
  autoreleasepool {let temporary=buffer(17,9);fill(temporary,29);detached=CameraFrameImage.copyBGRA(temporary)}
  check(Data(referencing:detached!.dataProvider!.data!)[0]==29,"Image provider must survive source-buffer destruction")
  let context=CIContext(options:[.cacheIntermediates:false])
  check(CameraFrameImage.copyForSafety(mono!,context:context)==nil,"Reject non-BGRA safety buffer")
  check(CameraFrameImage.copyForSafety(buffer(1921,7),context:context)==nil,"Reject wide safety buffer")
  check(CameraFrameImage.copyForSafety(buffer(13,1081),context:context)==nil,"Reject tall safety buffer")
  var planar:CVPixelBuffer?
  check(CVPixelBufferCreate(nil,16,16,kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,nil,&planar)==kCVReturnSuccess,
   "Create planar buffer")
  check(CameraFrameImage.copyForSafety(planar!,context:context)==nil,"Reject planar safety buffer")
  check(CameraFrameImage.copyForSafety(b,context:context)?.bytesPerRow==1920*4,"Accept 1080p direct copy")
  func pixels(_ image:CGImage)->Data {
   let raw=Data(referencing:image.dataProvider!.data!)
   var result=Data()
   for row in 0..<image.height {
    let start=row*image.bytesPerRow
    result.append(raw[start..<(start+image.width*4)])
   }
   return result
  }
  let device=CGColorSpaceCreateDeviceRGB()
  let sRGB=CGColorSpace(name:CGColorSpace.sRGB)!
  fill(profiled,alpha:129)
  CVBufferSetAttachment(profiled,kCVImageBufferCGColorSpaceKey,device,.shouldPropagate)
  let deviceDirect=CameraFrameImage.copyBGRA(profiled)!
  let deviceSafety=CameraFrameImage.copyForSafety(profiled,context:context)!
  check(pixels(deviceDirect)==pixels(deviceSafety),"DeviceRGB safety copy preserves all pixels and alpha")
  check(deviceSafety.bitmapInfo==deviceDirect.bitmapInfo && deviceSafety.alphaInfo==deviceDirect.alphaInfo &&
   CFEqual(deviceSafety.colorSpace!,deviceDirect.colorSpace!),"DeviceRGB safety copy preserves image layout")
  for profile in [sRGB,CGColorSpace(name:CGColorSpace.displayP3)!] {
   fill(profiled,alpha:129)
   CVBufferSetAttachment(profiled,kCVImageBufferCGColorSpaceKey,profile,.shouldPropagate)
   check(CameraFrameImage.copyBGRA(profiled)==nil,"Tagged input requires color conversion")
   let ci=CIImage(cvPixelBuffer:profiled)
   let primary=context.createCGImage(ci,from:ci.extent,format:.BGRA8,colorSpace:device,deferred:false)!
   let safety=CameraFrameImage.copyForSafety(profiled,context:context)!
   check(safety.width==primary.width && safety.height==primary.height,"Dimensions match primary")
   check(safety.bitsPerComponent==primary.bitsPerComponent && safety.bitsPerPixel==primary.bitsPerPixel &&
    safety.bytesPerRow==primary.bytesPerRow,"Pixel depth and row stride match primary")
   check(safety.bitmapInfo==primary.bitmapInfo && safety.alphaInfo==primary.alphaInfo &&
    CFEqual(safety.colorSpace!,primary.colorSpace!),"Bitmap layout, alpha and output color space match primary")
   check(safety.shouldInterpolate==primary.shouldInterpolate && safety.renderingIntent==primary.renderingIntent,
    "Image rendering properties match primary")
   let original=pixels(safety)
   check(original==pixels(primary),"All converted pixels match primary")
   check(stride(from:3,to:original.count,by:4).allSatisfy {original[$0]==129},"Conversion preserves alpha")
   fill(profiled,17)
   check(pixels(safety)==original,"Overwriting source pixels preserves converted image")
  }
  var pool:CVPixelBufferPool?
  check(CVPixelBufferPoolCreate(nil,nil,[
   kCVPixelBufferWidthKey:17,kCVPixelBufferHeightKey:9,kCVPixelBufferPixelFormatTypeKey:kCVPixelFormatType_32BGRA
  ] as CFDictionary,&pool)==kCVReturnSuccess,"Create reusable BGRA pool")
  func pooledBuffer()->CVPixelBuffer {
   var result:CVPixelBuffer?
   check(CVPixelBufferPoolCreatePixelBufferWithAuxAttributes(nil,pool!,
    [kCVPixelBufferPoolAllocationThresholdKey:1] as CFDictionary,&result)==kCVReturnSuccess,
    "Safety image releases the pool's only buffer")
   return result!
  }
  var pooledImage:CGImage?
  autoreleasepool {
   let temporary=pooledBuffer()
   fill(temporary,29)
   CVBufferSetAttachment(temporary,kCVImageBufferCGColorSpaceKey,sRGB,.shouldPropagate)
   pooledImage=CameraFrameImage.copyForSafety(temporary,context:context)
  }
  let pooledPixels=pixels(pooledImage!)
  fill(pooledBuffer(),255)
  check(pixels(pooledImage!)==pooledPixels,"Converted image survives pool reuse")
  // Compare the former path using the same opaque BGRA input and color space.
  let legacy=context.createCGImage(CIImage(cvPixelBuffer:b),from:CGRect(x:0,y:0,width:1920,height:1080),format:.BGRA8,colorSpace:CGColorSpaceCreateDeviceRGB(),deferred:false)!
  let direct=CameraFrameImage.copyBGRA(b)!
  func rendered(_ image:CGImage)->[UInt8] {
   var data=[UInt8](repeating:0,count:1920*1080*4)
   data.withUnsafeMutableBytes {raw in
    let c=CGContext(data:raw.baseAddress,width:1920,height:1080,bitsPerComponent:8,bytesPerRow:1920*4,
     space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.draw(image,in:CGRect(x:0,y:0,width:1920,height:1080))
   };return data
  }
  let a=rendered(legacy),c=rendered(direct)
  let maximum=zip(a,c).map {abs(Int($0)-Int($1))}.max()!
  print("Legacy/direct maximum rendered channel difference: \(maximum)")
  check(maximum<=1,"Color/orientation changed from former capture path")
  var old=[Double](),new=[Double]()
  for _ in 0..<30 {autoreleasepool {
   var t=ProcessInfo.processInfo.systemUptime
   _=context.createCGImage(CIImage(cvPixelBuffer:b),from:CGRect(x:0,y:0,width:1920,height:1080),format:.BGRA8,colorSpace:CGColorSpaceCreateDeviceRGB(),deferred:false)
   old.append(ProcessInfo.processInfo.systemUptime-t)
   t=ProcessInfo.processInfo.systemUptime;_=CameraFrameImage.copyBGRA(b);new.append(ProcessInfo.processInfo.systemUptime-t)
  }}
  print("1080p snapshot median ms: legacy=\(old.sorted()[15]*1000), direct=\(new.sorted()[15]*1000)")
  print("PASS \(checks) camera snapshot checks (no camera/controller)")
 }
}
