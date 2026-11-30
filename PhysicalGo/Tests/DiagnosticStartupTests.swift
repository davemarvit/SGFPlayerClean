import Foundation
import CoreGraphics

/// Large immutable hand history must not consume the MainActor heartbeat lease
/// while a recording starts. No camera, game, bridge or live defaults are opened.
@main struct DiagnosticStartupTests {
    @MainActor static func main() throws {
        setbuf(stdout,nil)
        var checks=0
        func check(_ ok:Bool,_ message:String) {checks+=1;precondition(ok,message)}
        func wait(_ predicate:()->Bool) {
            let deadline=Date().addingTimeInterval(20)
            while !predicate() && Date()<deadline {RunLoop.main.run(until:Date().addingTimeInterval(0.01))}
            check(predicate(),"Diagnostic startup did not finish")
        }
        let root=FileManager.default.temporaryDirectory.appendingPathComponent("diagnostic-startup-"+UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:root)}
        var checkpoint:HandOutlineTracker.Checkpoint
        if CommandLine.arguments.count>1 {
            let manifest=try JSONSerialization.jsonObject(with:Data(contentsOf:URL(fileURLWithPath:CommandLine.arguments[1]))) as! [String:Any]
            checkpoint=try JSONDecoder().decode(HandOutlineTracker.Checkpoint.self,
                from:JSONSerialization.data(withJSONObject:manifest["handOutlineCheckpoint"]!))
        } else {
            // Same dimensions/history depth as the retained 2026-11-29 O15 run.
            let pixels=(0..<48_841).map {i in HandOutlineFrame.Pixel(red:Float(i%31)/50,green:Float(i%17)/40,light:Float(i%47)/48)}
            let frame=HandOutlineFrame(width:221,cells:19,pixels:pixels)
            checkpoint = .init(background:frame,active:true,edge:1,center:[3,7],direction:[0,1,2],appearance:[0.2,0.3],
                temporal:.init(references:(0..<6).map {.init(time:Double($0),frame:frame)},lastTime:6,source:"synthetic",
                    clearTimes:[1,2],timing:.init(),initialization:4,clearPoseSince:5,clearPoseSamples:2,stallReported:false))
        }
        // Negative control: the exact production conversion previously called
        // synchronously by ExperimentModel.startDiagnostics(). Snapshot loading
        // and expected-data construction are outside the candidate timing window.
        var baselineHeartbeat=false
        DispatchQueue.main.async {baselineHeartbeat=true}
        let baselineBegan=ProcessInfo.processInfo.systemUptime
        let converted=DiagnosticRecorder.value(checkpoint)
        let baselineSeconds=ProcessInfo.processInfo.systemUptime-baselineBegan
        let expected=try JSONSerialization.data(withJSONObject:converted,options:.sortedKeys)
        check(!baselineHeartbeat,"Negative control did not occupy the main executor")
        RunLoop.main.run(until:Date().addingTimeInterval(0.01))
        check(baselineHeartbeat,"Negative control heartbeat never recovered")

        let store=DiagnosticArchiveStorage(roots:[root],limit:300_000_000)
        let entered=DispatchSemaphore(value:0),release=DispatchSemaphore(value:0)
        DispatchQueue.global(qos:.utility).async {
            _=try! store.allocate(payload:150_000_000) {_,_ in entered.signal();release.wait();return true}
        }
        check(entered.wait(timeout:.now()+2) == .success,"Allocation blocker missing")
        let recorder=DiagnosticRecorder(root:root,maximumPendingFrames:2,archiveStorage:store,
            writeFile:{data,url in
                precondition(!Thread.isMainThread,"Diagnostic file write returned to the main thread")
                try data.write(to:url,options:.atomic)
            })
        var beats=0,lastBeat=ProcessInfo.processInfo.systemUptime,maxGap=0.0
        let timer=Timer.scheduledTimer(withTimeInterval:0.02,repeats:true) {_ in
            let now=ProcessInfo.processInfo.systemUptime
            maxGap=max(maxGap,now-lastBeat);lastBeat=now;beats+=1
        }
        let started=Date().timeIntervalSince1970,began=ProcessInfo.processInfo.systemUptime
        try recorder.start(context:["initialSGF":"(;SZ[19])","test":"immutable startup"],
            handOutlineCheckpoint:checkpoint,recordStartEvent:true,byteLimit:150_000_000,reserveBytes:0)
        let startSeconds=ProcessInfo.processInfo.systemUptime-began
        check(startSeconds<0.1,"Large checkpoint conversion blocked recording startup")
        // Value snapshot is independent of later tracker/checkpoint mutations.
        checkpoint.active.toggle();checkpoint.center=[99,99];checkpoint.background=nil;checkpoint.temporal=nil
        let pixels=CGContext(data:nil,width:8,height:8,bitsPerComponent:8,bytesPerRow:32,
            space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        let image=pixels.makeImage()!
        for i in 0..<12 {_=recorder.capture(image,at:Double(i),context:[:],reference:nil,anchor:nil,anchorRevision:0)}
        check(recorder.omittedImages==10,"Startup backlog stopped being bounded")
        recorder.event("after startup")
        recorder.stop()
        RunLoop.main.run(until:Date().addingTimeInterval(0.15))
        check(beats>=3 && recorder.state == .finishing,"Blocked archive allocation stalled main or lost stop ordering")
        release.signal();wait {recorder.canStart}
        timer.invalidate()
        check(recorder.state == .stopped && recorder.savedFrames==2,"Queued startup frames or close were lost")
        check(maxGap<0.3,"Checkpoint encoding starved the main heartbeat")
        let final=try JSONSerialization.jsonObject(with:Data(contentsOf:recorder.folder!.appendingPathComponent("session.json"))) as! [String:Any]
        check(try JSONSerialization.data(withJSONObject:final["handOutlineCheckpoint"]!,options:.sortedKeys) == expected,"Manifest changed the original full checkpoint")
        let events=try String(contentsOf:recorder.folder!.appendingPathComponent("events.jsonl")).split(separator:"\n").map {
            try JSONSerialization.jsonObject(with:Data($0.utf8)) as! [String:Any]
        }
        check(events.first?["event"] as? String == "capture started","Deferred start event no longer precedes frames")
        check(try JSONSerialization.data(withJSONObject:events.first!["handOutlineCheckpoint"]!,options:.sortedKeys) == expected,"Start event lost its complete original checkpoint")
        check(events.first?["initialSGF"] as? String == "(;SZ[19])","Initial game context changed")
        let time=events.first!["time"] as! Double
        check(time>=started && time<started+0.1,"Start timestamp was moved to disk completion")
        check(events.last?["event"] as? String == "capture ended","Stop overtook deferred startup")

        // Startup I/O failure must still finish asynchronously and expose failure.
        let failed=DiagnosticRecorder(root:root.appendingPathComponent("failure"),writeFile:{_,_ in
            throw NSError(domain:"StartupFixture",code:1)
        })
        try failed.start(context:[:],handOutlineCheckpoint:checkpoint,recordStartEvent:true,reserveBytes:0)
        wait {failed.state == .failed}
        check(failed.canStart,"Deferred startup failure left recorder stuck")
        print("PASS \(checks) checkpoint startup checks; legacyMainSeconds=\(baselineSeconds), startSeconds=\(startSeconds), mainBeats=\(beats), maximumMainGap=\(maxGap)")
    }
}
