import Foundation
import ImageIO

@main struct KnownPendingWhiteEvidenceTests {
    struct Case: Decodable { let image:String; let calibration:BoardCalibration }
    struct Calibration: Decodable { let calibration:BoardCalibration }
    static func main() throws {
        let fixtures = URL(fileURLWithPath:"PhysicalGo/Tests/Fixtures")
        func frame(_ url:URL) -> GrayFrame {
            let src=CGImageSourceCreateWithURL(url as CFURL,nil)!
            return GrayFrame(image:CGImageSourceCreateImageAtIndex(src,0,nil)!,includeColor:false)!
        }
        func observation(_ cal:BoardCalibration,_ point:Int) -> BoardObservation {
            let readings=(0..<(cal.size*cal.size)).map { i in
                IntersectionReading(row:i/cal.size,col:i%cal.size,occupancy:i==point ? .white:.empty,
                                    confidence:1,delta:0)
            }
            return BoardObservation(readings:readings,size:cal.size,capturedAt:50,handObstructed:false)
        }
        let folder=fixtures.appendingPathComponent("KnownPositionGlare")
        let cases=try JSONDecoder().decode([Case].self,from:Data(contentsOf:folder.appendingPathComponent("cases.json")))
        for sample in cases {
            let image=frame(folder.appendingPathComponent(sample.image)),cal=sample.calibration
            // Same recorded game, same crossing. Inject the strongest possible
            // White reading into each frame to isolate the optical cross-check.
            let target=185
            var expected=Array(repeating:"empty",count:cal.size*cal.size)
            expected[target]="white"
            var obs=observation(cal,target)
            func decision() -> Set<Int>? {
                KnownPendingWhiteEvidence.assess(observation:obs,expected:expected,point:target,frame:image,calibration:cal)
            }
            precondition((decision() != nil) == (sample.image == "white.png"))
            obs.handObstructed=true
            precondition(decision() == nil)
            obs.handObstructed=false
            obs.manualPoints=[target]
            precondition(decision() == nil)
            obs.manualPoints=[]
            obs.readings[target] = .init(row:target/cal.size,col:target%cal.size,occupancy:.uncertain,confidence:1,delta:0)
            precondition(decision() == nil)
        }
        let grain=fixtures.appendingPathComponent("GrainedWhite")
        let cal=try JSONDecoder().decode(Calibration.self,from:Data(contentsOf:grain.appendingPathComponent("sample.json"))).calibration
        let point=16*19+7
        let marked=KnownPendingWhiteEvidence.unsupportedWhitePoints(observation:observation(cal,point),
                    expected:Array(repeating:"empty",count:361),frame:frame(grain.appendingPathComponent("frame.png")),calibration:cal)
        precondition(!marked.contains(point),"A grained White stone cannot be retained as historical empty")
        print("PASS: known White placement on actual before, placed, removed and grained-stone images")
    }
}
