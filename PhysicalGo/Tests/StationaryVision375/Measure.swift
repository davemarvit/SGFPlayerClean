@testable import PhysicalGoTestRuntime
import Foundation
import AVFoundation
import CoreGraphics
func variant(_ image:CGImage,_ dx:Double=0,_ dy:Double=0,_ degrees:Double=0,_ shade:Double=0,_ clip:[ImagePoint]=[])->CGImage {
    let w=image.width,h=image.height
    let c=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGBitmapInfo.byteOrder32Little.rawValue|CGImageAlphaInfo.premultipliedFirst.rawValue)!
    let r=CGRect(x:0,y:0,width:w,height:h)
    c.draw(image,in:r)
    c.saveGState()
    if !clip.isEmpty {
        let path=clip.map {CGPoint(x:$0.x*Double(w-1),y:(1-$0.y)*Double(h-1))}
        c.beginPath();c.addLines(between:path);c.closePath();c.clip()
    }
    c.translateBy(x:Double(w)/2+dx,y:Double(h)/2+dy)
    c.rotate(by:degrees*Double.pi/180)
    c.translateBy(x: -Double(w)/2,y: -Double(h)/2)
    c.draw(image,in:r)
    c.restoreGState()
    if shade>0 {c.setFillColor(gray:0,alpha:shade);c.fill(r)}
    return c.makeImage()!
}
@main struct Experiment {
 static func main() throws {
    let ctx=try Context()
    let grid=ctx.snapshot.calibration
    let point=grid.point(col:10,row:12)
    let buffers=loadFrames(point:point)
    let mode=CommandLine.arguments[2],duration=Double(CommandLine.arguments[3])!
    let trials=Trials(ctx,buffers)
    if duration>0 {
        precondition(["old","warp","rim"].contains(mode))
        trials.paced(mode,duration)
        return
    }
    let images=buffers.map{CameraFrameImage.copyBGRA($0)!}
    let lit=images[0]
    let base=Registration(anchor:lit,grid:grid)
    let old=StationaryScene(image:GrayFrame(image:lit)!,grid:grid,epoch:UUID(),frameID:1,captured:1,revision:1,sequence:1)!
    var cases=images.enumerated().map{("quiet",$0.offset,$0.element)}
    for j in [0,7,14] {
        let wood=ctx.perimeter.boundary!.vertices.map{grid.point(col:$0.x,row:$0.y)}
        for dx in [-3,3] {cases.append(("wood",j,variant(images[j],Double(dx),0,0,0,wood)))}
        for angle in [-0.4,0.4] {cases.append(("woodTurn",j,variant(images[j],0,0,angle,0,wood)))}
        for d in [1,2,4] {
            for (x,y) in [(d,0),(-d,0),(0,d),(0,-d)] {
                cases.append(("shift"+String(d),j,variant(images[j],Double(x),Double(y))))
            }
        }
        for r in [-0.5,0.5] {cases.append(("rotate",j,variant(images[j],0,0,r)))}
        for s in [0.1,0.4] {cases.append(("shade",j,variant(images[j],0,0,0,s)))}
    }
    for (name,v) in [("hand",loadFrames(challenge:true)),("stone",loadFrames(point:point,change:true,maximum:3)),("lost",loadFrames(maximum:3))] {
        for (i,f) in v.enumerated(){cases.append((name,i,CameraFrameImage.copyBGRA(f)!))}
    }
    if mode=="audit" {
        trials.controls(cases.filter{["quiet","shade","hand","stone","lost"].contains($0.0)},audit:true)
        return
    }
    if mode=="controls" {trials.controls(cases);return}
    for (kind,i,cg) in cases {autoreleasepool {
        let a=now()
        let reading=old.inspect(GrayFrame(image:cg)!)
        let b=now()
        let shift=base.drift(cg,projective:false)
        let c=now()
        let warp=base.drift(cg,projective:true)
        let d=now()
        output(["kind":kind,"id":i,"prior":reading?.reason ?? "nil","rim":reading?.rim?.maximumPixels ?? -1,
                "shift":shift ?? -1,"warp":warp ?? -1,"priorMS":1000*(b-a),"shiftMS":1000*(c-b),"warpMS":1000*(d-c)])
    }}
 }
}
