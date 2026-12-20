import Foundation
import ImageIO

@main struct CameraRecognitionShadowTests {
    typealias Shadow = CameraRecognitionShadow
    typealias Safety = CameraAnalysisPipeline.CameraSafety
    typealias Row = (String,[String:String],[String:Double])

    static let grid = BoardCalibration(size:19,corners:[.init(x:0.1,y:0.1),.init(x:0.9,y:0.1),
                                                        .init(x:0.9,y:0.9),.init(x:0.1,y:0.9)])!
    static let cells = Array(repeating:Occupancy.empty,count:361)
    static let game = UUID(), reference = UUID()
    static func state(_ phase:String = "human",move:Int = 172,standby:Bool = true,
                      settled:Bool = true,setup:String = "scope") -> Shadow.State {
        .init(game:game,move:move,lastPoint:34,phase:phase,setup:setup,reference:reference,
              expected:cells,settled:settled,standby:standby)
    }
    static func safety(hand:Bool? = false) -> Safety {
        .init(aligned:grid,handObstructed:hand,exposureFailure:false,lightingBlocked:false,lightweightHeartbeat:true)
    }
    static func runDeterministic() throws {
        var time = 1.0
        var rows = [Row]()
        var epoch = UUID()
        var serial:UInt64 = 0
        let scratch = ProcessInfo.processInfo.environment["PHYSICAL_GO_SHADOW_TEST_ROOT"]
            ?? FileManager.default.temporaryDirectory.path
        guard let canonical = realpath(scratch,nil) else { throw CocoaError(.fileNoSuchFile) }
        defer { free(canonical) }
        let folder = URL(fileURLWithPath:String(cString:canonical))
            .appendingPathComponent("paired-" + UUID().uuidString)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:false)
        let io = DispatchQueue(label:"shadow-test")
        let log = RecognitionShadowLog.testing(directory:folder.path,writer:io)!
        var preserved = [String]()
        let owner = Shadow(now:{time},record:{ event,f,m in
            rows.append((event,f,m))
            return log.record(event,fields:f,metrics:m)
        },preserve:{ f,b,c in
            preserved.append(f["id"]!)
            precondition(log.preserve(f,baseline:b.pixels,current:c.pixels,width:c.width,height:c.height))
        })
        let image = GrayFrame(width:64,height:64,pixels:Array(repeating:128,count:4096))
        func step(_ expected:String, phase:Shadow.State = state(), after:Shadow.State? = nil,
                  change:Bool = false, wrong:Bool = false, hand:Bool? = false, late:Bool = false,
                  age:Double = 0.02, press:Bool = false, reverse:Bool = false) {
            serial += 1
            let capture = 1.0 + Double(serial)/8
            time = capture + age
            let key = Shadow.Key(epoch:epoch,id:serial,capture:capture)
            let raw = BoardObservation(readings:(0..<361).map { i in
                .init(row:i/19,col:i%19,occupancy:i == 3 && wrong ? .black:.empty,confidence:1,delta:0)
            },size:19,capturedAt:capture)
            let value = Shadow.Result(raw:raw,hand:hand,alignmentOK:true,delivered:true,press:press,black:17,white:42)
            let pixels = change ? GrayFrame(width:64,height:64,pixels:Array(repeating:150,count:4096)) : image
            owner.dispatch(key,state:phase,at:capture + (late || reverse ? 0.001:0.03))
            if reverse { owner.full(key,state:after ?? phase,result:value,at:capture+0.01) }
            owner.direct(key,state:phase,image:pixels,safety:safety(hand:hand),validInput:true)
            owner.drainForTesting()
            time = max(time,capture+0.05)
            if !reverse { owner.full(key,state:after ?? phase,result:value,at:capture+0.05) }
            owner.drainForTesting()
            io.sync {}
            let r = rows.last!
            if r.1["verdict"] != expected {print("Unexpected verdict",serial,r.1)}
            precondition(r.0 == "comparison" && r.1["verdict"] == expected,"\(serial) \(r.1)")
            if late || reverse {precondition(r.1["timing"] == "late")}
        }
        step("required")
        step("agree")
        step("contradiction",wrong:true,reverse:true)
        step("required")
        step("contradiction",press:true)
        step("agree",late:true)
        step("required",change:true)
        step("required")
        step("required",hand:true)
        step("required")
        step("required",hand:nil)
        step("required")
        step("required",age:0.2)
        precondition(rows.last?.1["reason"] == "stale")
        step("required")
        step("contradiction",after:state("placing",move:173))
        step("required",phase:state("placing",move:173))
        step("required",phase:state(standby:false))
        step("required",phase:state(settled:false))
        step("required",phase:state("thinking"))
        step("agree",phase:state("thinking"))
        epoch = UUID()
        step("required",phase:state("thinking"))
        step("required",phase:state(setup:"new"))
        step("required")
        for _ in 0..<105 {
            let n = rows.count
            serial += 1
            let stamp = 1 + Double(serial)/8
            time = stamp + 0.01
            let key = Shadow.Key(epoch:epoch,id:serial,capture:stamp)
            let raw = BoardObservation(readings:(0..<361).map {
                .init(row:$0/19,col:$0%19,occupancy:.empty,confidence:1,delta:0)
            },size:19,capturedAt:stamp)
            owner.direct(key,state:state(),image:image,safety:safety(),validInput:true)
            owner.dispatch(key,state:state(),at:stamp+0.03)
            owner.drainForTesting()
            time = stamp + 0.05
            owner.full(key,state:state(),result:.init(raw:raw,hand:false,alignmentOK:true,
                delivered:true,press:false,black:17,white:42),at:stamp+0.05)
            owner.drainForTesting()
            io.sync {}
            precondition(rows.count == n + 4)
        }
        precondition(rows.contains { $0.0=="prediction" && $0.1["reason"]=="audit" })
        precondition(rows.contains { $0.0=="prediction" && $0.1["reason"]=="consumerDeadline" })
        precondition(preserved == ["3"])
        precondition(FileManager.default.fileExists(atPath:folder.appendingPathComponent("first-discrepancy/metadata.json").path))
        // Colliding frame IDs from another stream or another capture never pair.
        for i in 1...8 {
            owner.dispatch(.init(epoch:epoch,id:200+UInt64(i),capture:15+Double(i)),state:state(),at:15+Double(i))
            owner.drainForTesting()
        }
        precondition(rows.contains { $0.0 == "unpaired" && $0.1["reason"] == "missingCallback" })
        io.sync {}
        print("Replay log",folder.path)
        print("PASS deterministic joins, reversed callbacks, stale boundary, clocks, event gates, first disagreement and ten-second review")
    }

    static func overload() {
        let gate = DispatchSemaphore(value:0), started = DispatchSemaphore(value:0)
        var totals = [Double]()
        let observer = Shadow(capacity:1,record:{ _,_,m in
            if totals.isEmpty { started.signal();gate.wait() }
            totals.append(m["observerDropped"]!)
            return true
        })
        let key = Shadow.Key(epoch:UUID(),id:1,capture:1)
        observer.dispatch(key,state:state(),at:1)
        precondition(started.wait(timeout:.now()+2) == .success)
        for i in 0..<100 { observer.dispatch(key,state:state(),at:Double(i)) }
        gate.signal()
        observer.drainForTesting()
        observer.dispatch(.init(epoch:key.epoch,id:2,capture:2),state:state(),at:2)
        observer.drainForTesting()
        precondition(totals == [0,100])
        print("PASS blocked observer sheds all 100 excess offers without delaying producers")
    }

    @MainActor static func main() async throws {
        setbuf(stdout,nil)
        try runDeterministic()
        overload()
        try await comparePipeline()
    }
    // Same saved image and same two production submissions in both arms.
    @MainActor static func comparePipeline() async throws {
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

        var referenceAnswers = [[Occupancy]]()
        for enabled in [false,true] {
            let pipeline = CameraAnalysisPipeline(handPose:{_,_ in .init(hands:[])})
            var entries = [Row]()
            let shadow: Shadow? = enabled ? Shadow(record:{ e,f,m in entries.append((e,f,m));return true }):nil
            let epoch = UUID()
            var hand = HandOutlineTracker()
            var ages = [Double]()
            var answers = [[Occupancy]]()
            let session = state()
            for id in 1...24 {
                let image = id == 24 ? stones:empty
                let stamp = ProcessInfo.processInfo.systemUptime
                let key = Shadow.Key(epoch:epoch,id:UInt64(id),capture:stamp)
            let input = CameraAnalysisPipeline.Input(target:image,calibration:grid,threshold:meta.threshold,
                reference:reference,referenceCalibration:grid,straighten:false,longAxisRows:false,
                checkStoneAspect:false,previousStoneCount:0,pendingAxis:nil,trackingAnchor:anchor,
                alignmentExpected:cells,checkAlignment:true,trackingState:EstablishedStoneTracker(),
                trackingExpected:cells,trackingContext:"paired",trackingManualPoints:[],trackingFresh:true,
                trackingTime:stamp,checkHands:true,handTracking:hand,handTimestampSource:"cameraPresentation",
                perimeter:.verified(boundary),originalCaptureUptime:stamp)

                let published = DispatchSemaphore(value:0)
                let observed = DispatchSemaphore(value:0)
                let comparison: ((GrayFrame?,Safety)->Void)? = shadow.map { monitor in
                    { pixels,verdict in
                        precondition(published.wait(timeout:.now()) == .success)
                        monitor.direct(key,state:session,image:pixels,safety:verdict,validInput:true)
                        observed.signal()
                    }
                }
                pipeline.submitPendingSafety(input,scope:"paired",current:{true},comparison:comparison,
                    publish:{_ in published.signal()})
                shadow?.dispatch(key,state:session,at:ProcessInfo.processInfo.systemUptime)
                let output:CameraAnalysisPipeline.Output = await withCheckedContinuation { continuation in
                    pipeline.submit(input,safetyScope:"paired",safetyCurrent:{true}) { value in
                        continuation.resume(returning:value)
                    }
                }
                let completed = ProcessInfo.processInfo.systemUptime
                shadow?.full(key,state:session,result:.init(raw:output.rawResult,hand:output.handObstructed,
                    alignmentOK:output.aligned != nil,delivered:true,press:false,black:17,white:42),at:completed)
                hand = output.handTracking
                precondition((enabled ? observed:published).wait(timeout:.now()+1) == .success)
                shadow?.drainForTesting()
                answers.append(output.rawResult!.signature)
                ages.append((completed-stamp)*1000)
                let delay = 0.10-(ProcessInfo.processInfo.systemUptime-stamp)
                if delay>0 {try await Task.sleep(nanoseconds:UInt64(delay*1e9))}
            }
            let deferred = entries.filter { $0.0=="prediction" && $0.1["decision"]=="defer" }
            let joined = entries.filter { $0.0=="comparison" }
            let ordered = ages.sorted()
            print("enabled",enabled,"full",answers.count,"median ms",ordered[12],"max ms",ordered.last!,
                  "predicted",deferred.count,"joined",joined.count)
            if !enabled {referenceAnswers=answers;continue}
            precondition(answers==referenceAnswers && answers.last![285] == .white && answers.last![347] == .black)
            precondition(deferred.count>0 && joined.count==24 && joined.last!.1["decision"]=="full")
            precondition(!joined.contains {$0.1["verdict"]=="contradiction"})
            precondition(deferred.allSatisfy { $0.2["age"]!<0.2 })
        }
        print("PASS observer on/off, all direct publications before observation and identical board results")
    }
}
