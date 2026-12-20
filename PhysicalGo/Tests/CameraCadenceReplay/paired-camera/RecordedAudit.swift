import Foundation
import CoreGraphics
import ImageIO
import CryptoKit

struct CameraCase: Decodable {
    let session: String, frame: Int, image: String, reference: String
    let calibration: BoardCalibration, reference_calibration: BoardCalibration
    let capture_time: Double, threshold: Double
}
struct Manifest: Decodable { let cases: [CameraCase] }
struct Metadata: Decodable {
    struct Frame: Decodable { let frameID: Int, streamEpoch: String, capturedAtUptime: Double }
    let frame: Frame, handObstructed: Bool?, alignmentValid: Bool?
}
enum Problem: Error { case decode, mismatch }

@main enum RecordedAudit {
    static func read(_ url: URL, expected: String? = nil) throws -> (GrayFrame,String) {
        let data = try Data(contentsOf:url)
        let sha = SHA256.hash(data:data).map { String(format:"%02x",$0) }.joined()
        guard expected == nil || expected == sha else { throw Problem.mismatch }
        guard let src = CGImageSourceCreateWithData(data as CFData,nil),
              let image = CGImageSourceCreateImageAtIndex(src,0,nil),
              let frame = GrayFrame(image:image) else { throw Problem.decode }
        return (frame,sha)
    }
    static func compare(_ frame: GrayFrame, _ baseline: GrayFrame?) -> Double {
        guard let baseline else { return -1 }
        func plane(_ f: GrayFrame) -> CameraTileDifference.Plane {
            .init(pixels:f.pixels,width:f.width,height:f.height)
        }
        return CameraTileDifference.compare(current:plane(frame),previous:nil,
                                            reference:plane(baseline)).reference?.peakTileMean ?? -1
    }
    static func main() throws {
        let root=URL(fileURLWithPath:CommandLine.arguments[1])
        let decoder=JSONDecoder()
        let manifest=try decoder.decode(Manifest.self,from:Data(contentsOf:root.appendingPathComponent("manifest.json")))
        let sums=try decoder.decode([String:String].self,from:Data(contentsOf:root.appendingPathComponent("checksums.json")))
        var prior: GrayFrame?,session="", priorID = -1
        for test in manifest.cases.sorted(by:{($0.session,$0.capture_time)<($1.session,$1.capture_time)}) {
            try autoreleasepool {
                if session != test.session { prior=nil; priorID = -1; session=test.session }
                let (frame,sha)=try read(root.appendingPathComponent(test.image),expected:sums[test.image]!)
                let (ref,_)=try read(root.appendingPathComponent(test.reference),expected:sums[test.reference]!)
                let peak=compare(frame,prior)
                let start=ProcessInfo.processInfo.systemUptime
                guard let raw=BoardDetector.detect(frame:frame,reference:ref,calibration:test.calibration,
                    threshold:test.threshold,referenceCalibration:test.reference_calibration,capturedAt:test.capture_time)
                    else { throw Problem.decode }
                let duration=(ProcessInfo.processInfo.systemUptime-start)*1000
                var board=Array(repeating:"?",count:361)
                for r in raw.readings {board[r.row*19+r.col] = r.occupancy == .empty ? "." : r.occupancy == .black ? "B" : r.occupancy == .white ? "W" : "?"}
                print("board",session,test.frame,priorID,peak,duration,board.joined(),sha)
                prior=frame;priorID=test.frame
            }
        }
        guard CommandLine.arguments.count>2 else{return}
        for path in CommandLine.arguments.dropFirst(2) {
            let folder=URL(fileURLWithPath:path)
            let samples=try FileManager.default.contentsOfDirectory(at:folder,includingPropertiesForKeys:nil)
                .filter { Int($0.lastPathComponent) != nil }
                .sorted { Int($0.lastPathComponent)! < Int($1.lastPathComponent)! }
            var baseline: GrayFrame?,origin = -1,epoch=""
            for url in samples {
                try autoreleasepool {
                    let meta=try decoder.decode(Metadata.self,from:Data(contentsOf:url.appendingPathComponent("frame.json")))
                    let (frame,sha)=try read(url.appendingPathComponent("frame.png"))
                    if epoch != meta.frame.streamEpoch {baseline=nil;epoch=meta.frame.streamEpoch;origin = -1}
                    let peak=compare(frame,baseline)
                    let hand=meta.handObstructed.map{$0 ? 1 : 0} ?? -1
                    print("rim",folder.lastPathComponent,meta.frame.frameID,meta.frame.capturedAtUptime,origin,peak,
                          hand,meta.alignmentValid==true ? 1 : 0,sha)
                    // Retain one clear anchor per stream for a stress comparison.
                    // These archived clear labels cannot certify baseline promotion.
                    if baseline == nil && hand == 0 && meta.alignmentValid==true {baseline=frame;origin=meta.frame.frameID}
                }
            }
        }
    }
}
