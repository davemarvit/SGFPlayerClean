@testable import PhysicalGoTestRuntime
import Foundation
import ImageIO
import CoreGraphics
@main struct Trial {
 struct Edge:Decodable {let boundary:HandBoardBoundary}
 struct Row:Decodable {let frameID:Int,calibration:BoardCalibration,referenceCalibration:BoardCalibration,captureUptime:Double,threshold:Double,image:String,referenceImage:String}
 static func load(_ file:String)->CGImage {
  let img=CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(URL(fileURLWithPath:file) as CFURL,nil)!,0,nil)!
  precondition(img.width==1920 && img.height==1080)
  let ctx=CGContext(data:nil,width:1920,height:1080,bitsPerComponent:8,bytesPerRow:7680,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
  ctx.draw(img,in:CGRect(x:0,y:0,width:1920,height:1080))
  return ctx.makeImage()!
 }
 static func main()throws{
  setbuf(stdout,nil)
  let dir=URL(fileURLWithPath:NSHomeDirectory()+"/Library/Application Support/Physical Go")
  let b=try JSONDecoder().decode(Edge.self,from:Data(contentsOf:dir.appendingPathComponent("wooden-board-perimeter.json"))).boundary
  struct Pair:Decodable {let name:String,i:Int,j:Int,tag:String,a:String,b:String,grid:BoardCalibration}
  let pairs=try JSONDecoder().decode([Pair].self,from:Data(contentsOf:URL(fileURLWithPath:"cases.json")))
  func marks(_ g:BoardCalibration)->[Int] {
    (0..<8040).filter { k in
      let pt=ImagePoint(x:Double(k%120*16+8)/1919,y:Double(k/120*16+8)/1079)
      guard let q=g.gridPoint(for:pt) else {return false}
      return (-1.25...19.25).contains(q.x) && (-1.25...19.25).contains(q.y)
    }
  }
  var prev="",base:StationaryPixels!,area=[Int]()
  for p in pairs where CommandLine.arguments.count==1 {autoreleasepool {
    if p.a != prev {prev=p.a;base=StationaryPixels(load(p.a))!;area=marks(p.grid)}
    let current=StationaryPixels(load(p.b))!
    let per=StationaryPixels.Perimeter(grid:p.grid,boundary:b)
    let t=ProcessInfo.processInfo.systemUptime
    let e=current.boardEdges(from:base,perimeter:per,review:[])
    let elapsed=(ProcessInfo.processInfo.systemUptime-t)*1000
    let d=current.difference(base,centers:area,footprint:StationaryPixels.Footprint(centers:area),perimeter:per)
    print(p.name,p.i,p.j,p.tag,e.reason,e.reference,e.lost,e.added,e.maxLoss,e.maxAddition,elapsed,d.changed,d.edges?.reason ?? "-")
  }}
  for p in pairs where p.tag=="trial" && p.j==11622 {
    let g=p.grid
    let source=load(p.a)
    let scene=StationaryScene(image:GrayFrame(image:source,retainCameraSource:true)!,grid:g,epoch:UUID(),frameID:UInt64(p.i),captured:1,revision:1,sequence:14)!
    for name in ["front","frontNeighbor","soft","softDim","shade","topLight","fadedGrid","chroma","solid","clipping","compact","global","frontCover","frontShift","frontHue","frontThin","frontBlack","frontWhite"] {
      let ctx=CGContext(data:nil,width:1920,height:1080,bitsPerComponent:8,bytesPerRow:7680,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
      ctx.draw(name=="frontNeighbor" ? load(p.b):source,in:CGRect(x:0,y:0,width:1920,height:1080))
      let pixels=ctx.data!.assumingMemoryBound(to:UInt8.self)
      func modify(_ x0:Int,_ y0:Int,_ w:Int,_ h:Int,_ transform:(Int,Int,Int,Int)->Int) {
        for y in y0..<y0+h {for x in x0..<x0+w {for c in 0...2 {
            let i=(y*1920+x)*4+c
            pixels[i]=UInt8(clamping:transform(x,y,c,Int(pixels[i])))
        }}}
      }
      if name.hasPrefix("front") {
        modify(600,916,124,70){_,_,_,v in v-(name=="frontNeighbor" ? 8:23)}
      }
      switch name {
      case "softDim":modify(700,350,200,200){x,y,_,v in max(3,v-min(22,min(x-700,899-x,y-350,549-y)))}
      case "topLight":modify(700,350,160,160){_,_,_,v in min(250,v+21)}
      case "fadedGrid":modify(700,350,160,160){_,_,_,v in min(250,v+28)}
      case "soft":modify(700,350,200,200){x,y,_,v in v+min(21,min(x-700,899-x,y-350,549-y))}
      case "shade":modify(700,350,160,160){_,_,_,v in v-20}
      case "chroma":modify(700,350,80,80){_,_,c,v in v+(c==0 ? 21:0)}
      case "solid":modify(700,350,80,80){_,_,_,_ in 128}
      case "clipping":modify(700,350,80,80){_,_,_,_ in 255}
      case "compact":modify(704,352,32,32){_,_,_,v in v+49}
      case "global":modify(0,0,1920,1080){_,_,_,v in v-12}
      case "frontCover":modify(864,688,80,80){_,_,_,_ in 120}
      case "frontShift":modify(1024,400,160,160){x,y,c,_ in Int(pixels[4*(y*1920+x+4)+c])}
      case "frontHue":modify(816,496,64,64){_,_,c,v in v+(c==0 ? 24:0)}
      case "frontThin":modify(874,420,12,150){_,_,_,_ in 154}
      case "frontBlack":modify(1088,464,48,48){_,_,_,_ in 12}
      case "frontWhite":modify(1136,512,48,48){_,_,_,_ in 244}
      default:break
      }
      let now=StationaryPixels(ctx.makeImage()!)!
      let t=ProcessInfo.processInfo.systemUptime
      let value=scene.inspect(now,boundary:b)!
      let cost=(ProcessInfo.processInfo.systemUptime-t)*1000
      let d=value.directScore!
      if name=="solid" && p.i==319 {
        let raw=StationaryScene.Incident(format:"BGRA8-1920x1080",referenceID:scene.frameID,referenceTime:1,sequence:14,
           current:.init(streamEpoch:scene.epoch,frameID:11624,capturedAtUptime:2,arrivedAtUptime:2.01,capturedAtUnix:3,timestampSource:"cameraPresentation",presentationSeconds:2),
           grid:g,boundary:b,reason:value.reason,metrics:value.traceMetrics,referencePixels:StationaryPixels(source)!.diagnosticBytes(),currentPixels:now.diagnosticBytes())
        let encoder=PropertyListEncoder()
        encoder.outputFormat = .binary
        let restored=try PropertyListDecoder().decode(StationaryScene.Incident.self,from:encoder.encode(raw))
        precondition(restored.referencePixels==raw.referencePixels && restored.currentPixels==raw.currentPixels &&
          restored.referencePixels.count==1920*1080*4 && restored.current==raw.current)
      }
      print("test",p.i,name,value.reason,d.edges?.reason ?? "-",d.reviewed?.mean ?? -1,d.veto?.mean ?? -1,d.edges?.maxLoss ?? -1,d.edges?.maxAddition ?? -1,cost)
    }
  }
 }
}
