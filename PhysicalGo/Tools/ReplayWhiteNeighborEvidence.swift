// Offline exact-frame producer replay and synthetic counterexamples. No camera,
// game storage, controller, audio or hardware. Pixel controls are not live tests.
import Foundation
import CoreGraphics
import ImageIO

@main struct ReplayWhiteNeighborEvidence {
    struct Frame:Decodable {let image,referenceImage:String;let captureUptime:Double;let threshold:Double;let referenceCalibration:BoardCalibration;let frameID:Int}
    struct Operation:Decodable {let calibration:BoardCalibration;let readings:[IntersectionReading]}
    struct Case:Decodable {let frame:Frame;let operation:Operation}
    struct Result:Encodable {let frameID:Int;let readings:[IntersectionReading];let footprints:[StoneFootprint];let evidence:[Int:EmptyCrossingEvidence]}
    static func main() throws {
        setbuf(stdout,nil)
        let args=CommandLine.arguments,record=URL(fileURLWithPath:args[2]),output=URL(fileURLWithPath:args[3])
        let cases=try JSONDecoder().decode([Case].self,from:Data(contentsOf:URL(fileURLWithPath:args[1])))
        func image(_ path:URL)->CGImage {CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(path as CFURL,nil)!,0,nil)!}
        var checks=0,failures=[String]()
        func check(_ value:Bool,_ message:String) {checks+=1;if !value {failures.append(message);print("FAIL",message)}}
        for item in cases {
            let original=image(record.appendingPathComponent(item.frame.image)),frame=GrayFrame(image:original)!
            let reference=GrayFrame(image:image(record.appendingPathComponent(item.frame.referenceImage)))!,cal=item.operation.calibration
            func detect(_ f:GrayFrame)->BoardObservation {
                var o=BoardDetector.detect(frame:f,reference:reference,calibration:cal,threshold:item.frame.threshold,referenceCalibration:item.frame.referenceCalibration,capturedAt:item.frame.captureUptime)!
                o.handObstructed=false;return o
            }
            let o=detect(frame)
            check(o.readings[98].occupancy == .white && o.readings[98].confidence==1,"Located White98 changed")
            if o.hasFreshEmptyCrossingEvidence(at:78) {
                check(o.readings[78].occupancy == .empty,"Proof cannot relabel a nonempty reading")
                check(o.emptyCrossingEvidence[78]?.whiteOccluders?.map{$0.reading.row*19+$0.reading.col}==[97],"Proof must name the actual White97 pixel contributor only")
            } else {
                check(o.readings==item.operation.readings,"Insufficient body/wood support must preserve the original readings")
                print("ABSTAIN",item.frame.frameID,"fresh proof absent; original uncertainty retained")
            }
            if item.frame.frameID==1862 {check(o.hasFreshEmptyCrossingEvidence(at:78),"Exact last frame must gain current-pixel empty proof")}
            check(o.readings[78].confidence<0.8,"Repair must preserve weak scalar confidence")
            print("FRAME",item.frame.frameID,"CHANGED",zip(item.operation.readings,o.readings).filter{$0 != $1}.map{$0.0.row*19+$0.0.col},"PROOF",String(describing:o.emptyCrossingEvidence[78]))
            try JSONEncoder().encode(Result(frameID:item.frame.frameID,readings:o.readings,footprints:o.footprints,evidence:o.emptyCrossingEvidence)).write(to:output.appendingPathComponent("candidate-\(item.frame.frameID).json"))
            if item.frame.frameID != cases[0].frame.frameID {continue}
            var rgba=[UInt8](repeating:0,count:frame.width*frame.height*4)
            rgba.withUnsafeMutableBytes {raw in
                let context=CGContext(data:raw.baseAddress,width:frame.width,height:frame.height,bitsPerComponent:8,bytesPerRow:frame.width*4,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGBitmapInfo.byteOrder32Big.rawValue|CGImageAlphaInfo.premultipliedLast.rawValue)!
                context.draw(original,in:CGRect(x:0,y:0,width:frame.width,height:frame.height))
            }
            struct Cover {let name:String;let x,y,radius:Double;let color:[UInt8]}
            let covers=[
                Cover(name:"extra-black",x:2,y:4,radius:0.46,color:[20,20,20]),
                Cover(name:"extra-white",x:2,y:4,radius:0.46,color:[250,250,250]),
                Cover(name:"partial-black",x:2,y:4,radius:0.22,color:[20,20,20]),
                Cover(name:"neutral-cover",x:2,y:4,radius:0.46,color:[140,140,140]),
                Cover(name:"wood-cover",x:2,y:4,radius:0.46,color:[190,188,177]),
                Cover(name:"occlusion",x:2,y:4,radius:0.40,color:[160,110,90]),
                Cover(name:"halfway-black",x:2.5,y:4,radius:0.43,color:[20,20,20]),
                Cover(name:"halfway-white",x:2.5,y:4,radius:0.43,color:[250,250,250]),
                Cover(name:"vertical-halfway-black",x:2,y:4.5,radius:0.43,color:[20,20,20]),
                Cover(name:"vertical-halfway-white",x:2,y:4.5,radius:0.43,color:[250,250,250])]
            for cover in covers {
                var pixels=frame.pixels,colors=rgba
                let center=cal.point(col:cover.x,row:cover.y),cx=Int(center.x*Double(frame.width-1)),cy=Int(center.y*Double(frame.height-1))
                for y in max(0,cy-40)...min(frame.height-1,cy+40) {for x in max(0,cx-40)...min(frame.width-1,cx+40) {
                    let grid=cal.gridPoint(for:.init(x:Double(x)/Double(frame.width-1),y:Double(y)/Double(frame.height-1)))!
                    guard hypot(grid.x-cover.x,grid.y-cover.y)<=cover.radius else {continue}
                    let i=y*frame.width+x;pixels[i]=UInt8(cover.color.map(Int.init).reduce(0,+)/3)
                    for k in 0..<3 {colors[i*4+k]=cover.color[k]}
                }}
                let altered=detect(GrayFrame(width:frame.width,height:frame.height,pixels:pixels,colorBytes:colors))
                check(!altered.hasFreshEmptyCrossingEvidence(at:78),"\(cover.name) must not certify competing P17 empty")
                print("CONTROL",cover.name,"P17",altered.readings[78],"proof",altered.hasFreshEmptyCrossingEvidence(at:78))
            }
        }
        print("RESULT",checks,"checks",failures.count,"failures")
        if !failures.isEmpty {throw NSError(domain:"WhiteNeighborEvidence",code:1,userInfo:[NSLocalizedDescriptionKey:failures.joined(separator:"; ")])}
    }
}
