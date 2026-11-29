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
  func fill(_ b:CVPixelBuffer,_ value:UInt8?=nil) {
   CVPixelBufferLockBaseAddress(b,[]);defer {CVPixelBufferUnlockBaseAddress(b,[])}
   let w=CVPixelBufferGetWidth(b),h=CVPixelBufferGetHeight(b),stride=CVPixelBufferGetBytesPerRow(b)
   let p=CVPixelBufferGetBaseAddress(b)!.assumingMemoryBound(to:UInt8.self)
   for y in 0..<h {for x in 0..<w {let o=y*stride+x*4
    p[o]=value ?? UInt8((x*3+y)%256);p[o+1]=value ?? UInt8((x+y*5)%256)
    p[o+2]=value ?? UInt8((x*7+y*3)%256);p[o+3]=255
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
