import Foundation

/// Standalone Foundation-only review; no application, camera, or hardware use.
@main struct PhysicalLatencyTraceTests {
    static var checks=0
    static func check(_ condition:Bool,_ message:String) {
        checks+=1
        if !condition {fatalError(message)}
    }
    static func rows(_ data:[Data])->[[String:Any]] {
        data.map {try! JSONSerialization.jsonObject(with:$0) as! [String:Any]}
    }
    static func main() throws {
        let entered=DispatchSemaphore(value:0),release=DispatchSemaphore(value:0)
        let blocked=PhysicalLatencyTrace(capacity:2) { _ in
            entered.signal();_ = release.wait(timeout:.now()+2)
        }
        check(blocked.record("first"),"First event should fit")
        check(entered.wait(timeout:.now()+1) == .success,"Writer did not start")
        let began=ProcessInfo.processInfo.systemUptime
        check(blocked.record("second"),"One pending event should fit")
        check(!blocked.record("third"),"Bounded sink must reject excess event")
        check(ProcessInfo.processInfo.systemUptime-began<0.1,"Producer waited for blocked writer")
        check(!blocked.waitForTesting(seconds:0.01),"Blocked writer unexpectedly drained")
        release.signal();release.signal()
        check(blocked.waitForTesting(),"Released writer did not finish")

        var output=[Data]()
        let snapshot=PhysicalLatencyTrace {output.append($0)}
        var fields=["revision":"before"],metrics=["latency":0.25]
        check(snapshot.record("sample",fields:fields,metrics:metrics),"Snapshot rejected")
        fields["revision"]="after";metrics["latency"]=999
        check(snapshot.waitForTesting(),"Snapshot drain failed")
        let row=rows(output)[0]
        check((row["fields"] as? [String:String])?["revision"] == "before","Queued field mutated")
        check((row["metrics"] as? [String:Double])?["latency"] == 0.25,"Queued metric mutated")
        check(row["clockDomain"] as? String == "swift-systemUptime/"+(row["runID"] as! String),"Run/domain provenance missing")

        enum Failure:Error {case injected}
        var attempts=0,persisted=[Data]()
        let failing=PhysicalLatencyTrace {data in
            attempts+=1
            if attempts==1 {throw Failure.injected}
            persisted.append(data)
        }
        check(failing.record("lost"),"First failure offer rejected")
        check(failing.record("survivor"),"Second failure offer rejected")
        check(failing.waitForTesting(),"Failure drain failed")
        check(rows(persisted)[0]["writerFailures"] as? Int == 1,"Writer failure was hidden")

        var valid=[Data]()
        let validating=PhysicalLatencyTrace {valid.append($0)}
        check(!validating.record("bad",metrics:["duration":.infinity]),"Nonfinite metric accepted")
        check(!validating.record("bad",fields:["value":String(repeating:"x",count:513)]),"Oversize field accepted")
        check(validating.record("good"),"Valid event rejected")
        check(validating.waitForTesting(),"Validation drain failed")
        check(rows(valid)[0]["droppedEvents"] as? Int == 2,"Rejected events not accounted")

        // Stage clocks stay on one synchronous thread. Fake readings verify
        // elapsed versus CPU accounting without timing-sensitive assertions.
        setenv("PHYSICAL_GO_CAMERA_STAGE_TRACE","0",1)
        check(CameraStageTiming.start("disabled",capturedAt:1)==nil,"Stage profiling enabled without explicit opt-in")
        var stageRows=[Data]()
        let stageSink=PhysicalLatencyTrace {stageRows.append($0)}
        var ticks=0
        let stage=CameraStageTiming(event:"stages",capturedAt:9,fields:["frameID":"1866"],trace:stageSink,clock:{
            defer {ticks+=1}
            return .init(wall:10+Double(ticks)*2,threadCPU:1+Double(ticks)*0.25)
        })
        stage.mark("convert");stage.mark("detect");stage.finish();stage.finish()
        check(stageSink.waitForTesting(),"Stage sink did not drain")
        check(stageRows.count==1 && ticks==4,"Stage finished twice or read extra clocks")
        let stageRow=rows(stageRows)[0],stageMetrics=rows(stageRows)[0]["metrics"] as! [String:Double]
        check((stageRow["fields"] as? [String:String])?["frameID"]=="1866","Stage frame identity lost")
        check(stageMetrics["captureUptime"]==9 && stageMetrics["stageStartUptime"]==10,"Stage replaced original capture time")
        check(stageMetrics["convertWallSeconds"]==2 && stageMetrics["convertThreadCPUSeconds"]==0.25,"Stage CPU/wall separation failed")
        check(stageMetrics["detectWallSeconds"]==2 && stageMetrics["totalWallSeconds"]==6 && stageMetrics["totalThreadCPUSeconds"]==0.75,"Total stage accounting failed")
        let bounded=CameraStageTiming(event:"bounded_stages",capturedAt:9,trace:stageSink,clock:{.init(wall:10,threadCPU:1)})
        for n in 0..<30 {bounded.mark("stage"+String(n))}
        bounded.finish()
        let unavailable=CameraStageTiming(event:"cpu_unavailable",capturedAt:nil,trace:stageSink,clock:{.init(wall:10,threadCPU:nil)})
        unavailable.mark("work");unavailable.finish()
        check(stageSink.waitForTesting(),"Bounded stages did not drain")
        let allStages=rows(stageRows)
        check(allStages.count==3,"Stage bound caused entire event rejection")
        check((allStages[1]["metrics"] as! [String:Double]).count==24,"Stage event exceeded its metric budget")
        check((allStages[2]["metrics"] as! [String:Double])["totalThreadCPUSeconds"]==nil,"Unavailable CPU clock invented a duration")
        let clock=CameraStageTiming.Sample.read()
        check(clock.wall.isFinite && clock.threadCPU.map {$0.isFinite && $0>=0} == true,"macOS thread CPU clock unavailable")

        // An unfinished analysis must leave evidence of where it stopped.
        // No finish(), timeout, camera, or filesystem is needed to see progress.
        var progressRows=[Data]()
        let progressSink=PhysicalLatencyTrace {progressRows.append($0)}
        var progressTicks=0
        let unfinished=CameraStageTiming(event:"camera_analysis_stages",capturedAt:8,
            fields:["frameID":"3136"],trace:progressSink,progress:true,clock:{
                defer {progressTicks+=1}
                return .init(wall:10+Double(progressTicks),threadCPU:nil)
            })
        unfinished.mark("gray");unfinished.mark("alignment")
        check(progressSink.waitForTesting(),"Unfinished progress did not drain")
        let breadcrumbs=rows(progressRows)
        check(breadcrumbs.count==3,"Unfinished operation lost its progress")
        check(breadcrumbs.map {($0["fields"] as! [String:String])["completedStage"]!} == ["started","gray","alignment"],"Stage ordering lost")
        check(breadcrumbs.allSatisfy {($0["fields"] as! [String:String])["frameID"]=="3136" && ($0["metrics"] as! [String:Double])["captureUptime"]==8},"Progress changed frame provenance")
        for n in 0..<30 {unfinished.mark("extra"+String(n))}
        check(progressSink.waitForTesting(),"Bounded progress did not drain")
        check(progressRows.count==11,"Progress exceeded start plus ten stage bound")

        // Real rotating-writer path remains confined to a temporary directory.
        // Control characters expand during JSON encoding despite fitting the
        // bounded field input, so oversized encoding must report a failure.
        let directory=FileManager.default.temporaryDirectory.appendingPathComponent("latency-review-"+UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:directory)}
        setenv("PHYSICAL_GO_LATENCY_TRACE_DIRECTORY",directory.path,1)
        guard let configured=PhysicalLatencyTrace.shared else {fatalError("Explicit opt-in failed")}
        let escaped=Dictionary(uniqueKeysWithValues:(0..<24).map {(String($0),String(repeating:"\u{1}",count:512))})
        check(configured.record("oversize_encoded",fields:escaped),"Bounded input should reach encoding guard")
        check(configured.record("after_oversize"),"Following event rejected")
        check(configured.waitForTesting(),"Configured drain failed")
        let text=try String(contentsOf:directory.appendingPathComponent("native-latency.jsonl"),encoding:.utf8)
        let lines=text.split(separator:"\n").map {Data($0.utf8)}
        check(lines.count==1,"Oversize encoded row was written")
        check(rows(lines)[0]["writerFailures"] as? Int == 1,"Oversize encoded row was silently lost")
        let disk=FileManager.default.temporaryDirectory.appendingPathComponent("trace-writer-"+UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:disk)}
        var diskWriter:PhysicalLatencyTrace.RotatingWriter? = .init(directory:disk,limit:12)
        try diskWriter!.write(Data("first\n".utf8));try diskWriter!.write(Data("next\n".utf8))
        let current=disk.appendingPathComponent("native-latency.jsonl")
        check(try String(contentsOf:current,encoding:.utf8)=="first\nnext\n","Open descriptor must expose complete appended records")
        let competitor=PhysicalLatencyTrace.RotatingWriter(directory:disk)
        do {try competitor.write(Data("bad\n".utf8));check(false,"Competing writer bypassed exclusive ownership")} catch {}
        try diskWriter!.write(Data("last\n".utf8))
        check(try String(contentsOf:current,encoding:.utf8)=="last\n","Rotation must switch the open descriptor")
        check(try String(contentsOf:disk.appendingPathComponent("native-latency.previous.jsonl"),encoding:.utf8)=="first\nnext\n","Rotation must preserve previous complete log")
        diskWriter=nil
        let restarted=PhysicalLatencyTrace.RotatingWriter(directory:disk,limit:12)
        try restarted.write(Data("again\n".utf8));try restarted.write(Data("end\n".utf8))
        check(try String(contentsOf:current,encoding:.utf8)=="end\n","Restart must count existing bytes before rotating")
        check(try String(contentsOf:disk.appendingPathComponent("native-latency.previous.jsonl"),encoding:.utf8)=="last\nagain\n","Restart lost existing records")
        print("PhysicalLatencyTraceTests: \(checks) checks passed")
    }
}
