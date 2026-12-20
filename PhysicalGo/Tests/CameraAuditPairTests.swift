import Foundation
import ImageIO

/// Exercise the ordinary dual-lane pipeline on saved camera photos only.
@main struct CameraAuditPairTests {
    @MainActor static func main() async throws {
        setbuf(stdout,nil)
        let dir = URL(fileURLWithPath:"PhysicalGo/Tests/Fixtures/EdgeStones")
        struct Meta: Decodable { let calibration:BoardCalibration; let threshold:Double }
        let meta = try JSONDecoder().decode(Meta.self,from:Data(contentsOf:dir.appendingPathComponent("sample.json")))
        let grid = meta.calibration
        func read(_ name:String) -> CGImage {
            let url=dir.appendingPathComponent(name)
            return CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(url as CFURL,nil)!,0,nil)!
        }
        let empty = read("empty-reference.png"),stones = read("frame.png")
        let reference = GrayFrame(image:empty)!
        let anchor = AutoGridDetector.trackingAnchor(frame:reference,calibration:grid)!
        let boundary = HandBoardBoundary(size:19,vertices:[.init(x:-0.3,y:-0.3),.init(x:18.3,y:-0.3),
                                                        .init(x:18.3,y:18.3),.init(x:-0.3,y:18.3)])!
        let cells = Array(repeating:Occupancy.empty,count:361)
        let context = CameraAuditSchedule.Context(game:UUID(),revision:0,camera:UUID(),setup:UUID(),
                                                 turn:.aiThinking,expected:cells)
        let pipeline = CameraAnalysisPipeline(handPose:{_,_ in .init(hands:[])})
        var blindControl = false
        let owner = CameraAuditPair(pipeline:pipeline,reference:reference,grid:grid,
                                    threshold:meta.threshold,changed:{!blindControl && $0.peakTileMean > 12})
        var id: UInt64 = 0
        var delivered = 0
        var hand = HandOutlineTracker()
        var lastStamp = 0.0
        let safety = DispatchSemaphore(value:0)
        func exposure(_ image:CGImage, resolved:Bool=true, dark:Bool=true) async -> BoardObservation? {
            let delta = ProcessInfo.processInfo.systemUptime-lastStamp
            if delta < 0.10 {try! await Task.sleep(nanoseconds:UInt64((0.10-delta)*1e9))}
            id += 1
            let stamp = ProcessInfo.processInfo.systemUptime
            lastStamp = stamp
            let input = CameraAnalysisPipeline.Input(target:image,calibration:grid,threshold:meta.threshold,
                reference:reference,referenceCalibration:grid,straighten:false,longAxisRows:false,
                checkStoneAspect:false,previousStoneCount:0,pendingAxis:nil,trackingAnchor:anchor,
                alignmentExpected:cells,checkAlignment:true,trackingState:EstablishedStoneTracker(),
                trackingExpected:cells,trackingContext:"paired",trackingManualPoints:[],trackingFresh:true,
                trackingTime:stamp,checkHands:true,handTracking:hand,handTimestampSource:"cameraPresentation",
                perimeter:.verified(boundary),originalCaptureUptime:stamp)
            let receipt = CameraAuditPair.Receipt(context:context,id:id,darkAndStationary:dark,
                                                  foregroundResolved:resolved,fullCoverage:true)
            let value:CameraAnalysisPipeline.Output = await withCheckedContinuation { continuation in
                owner.submit(input,receipt:receipt,scope:"paired",current:{true},
                    publish:{_ in safety.signal()},deliver:{ output in
                        delivered += 1
                        continuation.resume(returning:output)
                    })
            }
            hand = value.handTracking
            for _ in 0..<1000 {
                if owner.observed == Int(id) { break }
                try! await Task.sleep(nanoseconds:1_000_000)
            }
            precondition(owner.observed == Int(id) && safety.wait(timeout:.now()) == .success)
            return value.rawResult
        }
        var possible = 0
        // Optional sustained replay measures actual callback and audit timing.
        // The required scheduler suite covers the ten-second boundary deterministically.
        let sustained = ProcessInfo.processInfo.environment["PG_AUDIT_SUSTAINED"] == "1"
        for _ in 0..<(sustained ? 120 : 12) {
            let raw = await exposure(empty)
            precondition(raw?.readings.count == 361)
            if owner.lastDecision == .mayDefer { possible += 1 }
        }
        print("Paired clear views",id,"possible deferrals",possible,"baseline",owner.baselineID as Any)
        precondition(possible > 0 && owner.baselineID != nil)
        precondition(owner.verified == possible && owner.contradicted == 0 && owner.unresolved == 0)
        if sustained {
            print("Due",owner.due,"completed from the same full exposure",owner.refreshCount)
            precondition(owner.due > 0 && owner.refreshCount == owner.due)
        }
        let baseline = owner.baselineID
        let added = await exposure(stones)
        precondition(added?.signature[285] == .white && added?.signature[347] == .black)
        precondition(owner.lastDecision == .foreground && owner.baselineID == baseline)
        _ = await exposure(empty,resolved:false)
        precondition(owner.lastDecision == .foreground && owner.baselineID == baseline)
        _ = await exposure(empty,dark:false)
        precondition(owner.lastDecision == .foreground && owner.baselineID == baseline)
        owner.interrupt(.aiDecision)
        precondition(owner.lastDecision == .foreground && owner.baselineID == baseline)
        precondition(owner.proposed == possible && owner.verified == possible && owner.unresolved == 0)
        precondition(delivered == Int(id) && owner.observed == delivered)
        // An intentionally blind predicate must not erase its own error when
        // the full result arrives. First re-establish foreground verification.
        for _ in 0..<6 { _ = await exposure(empty) }
        blindControl = true
        let preceding = owner.proposed
        let control = await exposure(stones)
        precondition(control?.signature[285] == .white && control?.signature[347] == .black)
        print("Blind control proposed",owner.proposed - preceding,"contradictions",owner.contradicted,
              "unresolved",owner.unresolved)
        precondition(owner.lastDecision == .foreground)
        precondition(owner.proposed - preceding == owner.contradicted && owner.unresolved == 0)
        precondition(delivered == Int(id) && owner.observed == delivered)
        print("PASS: all",delivered,"full results and direct verdicts delivered. Placement, unresolved foreground, guidance and AI reply protected.")
    }
}
