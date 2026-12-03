import Foundation
import CoreGraphics

/// Offline synthetic pipeline only. No app, camera, audio or controller startup.
@main struct CameraStageTimingPipelineTests {
    static func main()throws {
        let enabled = !CommandLine.arguments.contains("--disabled")
        let originalCapture = !CommandLine.arguments.contains("--without-capture")
        let progress = CommandLine.arguments.contains("--progress")
        let folder=FileManager.default.temporaryDirectory.appendingPathComponent("CameraStages-"+UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:folder)}
        setenv("PHYSICAL_GO_CAMERA_STAGE_TRACE",enabled ? "1":"0",1)
        setenv("PHYSICAL_GO_CAMERA_PROGRESS_TRACE",progress ? "1":"0",1)
        setenv("PHYSICAL_GO_LATENCY_TRACE_DIRECTORY",folder.path,1)
        var checks=0
        func check(_ ok:Bool,_ message:String) {checks+=1;precondition(ok,message)}
        let context=CGContext(data:nil,width:160,height:160,bitsPerComponent:8,bytesPerRow:640,
            space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
        context.setFillColor(CGColor(red:0.6,green:0.5,blue:0.35,alpha:1));context.fill(CGRect(x:0,y:0,width:160,height:160))
        let calibration=BoardCalibration(size:19,corners:[.init(x:0.1,y:0.1),.init(x:0.9,y:0.1),.init(x:0.9,y:0.9),.init(x:0.1,y:0.9)])!
        let capture=ProcessInfo.processInfo.systemUptime
        let input=CameraAnalysisPipeline.Input(target:context.makeImage()!,calibration:calibration,threshold:0.2,
            reference:nil,referenceCalibration:calibration,straighten:true,longAxisRows:false,checkStoneAspect:false,
            previousStoneCount:0,pendingAxis:nil,trackingAnchor:nil,alignmentExpected:[],checkAlignment:false,
            trackingState:EstablishedStoneTracker(),trackingExpected:[],trackingContext:"test",trackingManualPoints:[],
            trackingFresh:true,trackingTime:capture,checkHands:false,originalCaptureUptime:originalCapture ? capture:nil,
            traceFields:["frameID":"fixture","streamEpoch":"offline"])
        var early:CameraAnalysisPipeline.CameraSafety?,completed=false
        let pipeline=CameraAnalysisPipeline()
        pipeline.submit(input,safety:{early=$0}) {output in
            check(early != nil,"Completion overtook same-frame safety")
            check(early?.handObstructed==output.handObstructed && early?.lightingBlocked==output.result?.lightingBlocked,
                "Instrumentation changed safety/full-result agreement")
            check(early?.exposureFailure==output.exposureFailure && (early?.aligned != nil)==(output.aligned != nil),
                "Instrumentation changed exposure/alignment agreement")
            check(output.corrected != nil,"Post-safety presentation was skipped")
            completed=true
        }
        let deadline=Date().addingTimeInterval(10)
        while !completed && Date()<deadline {RunLoop.main.run(until:Date().addingTimeInterval(0.01))}
        check(completed,"Pipeline completion timed out")
        if enabled && progress {
            // Block the consumer before it processes pixels, then replace a
            // waiting payload. The started breadcrumb must name the replacement
            // frame, not the frame whose callback was originally scheduled.
            let entered=DispatchSemaphore(value:0),release=DispatchSemaphore(value:0)
            var first=input;first.traceFields=["frameID":"blocked","streamEpoch":"offline"]
            pipeline.submitPendingSafety(first,scope:"offline",current:{
                entered.signal();_ = release.wait(timeout:.now()+2);return false
            },publish:{_ in fatalError("Revoked job published")})
            check(entered.wait(timeout:.now()+1) == .success,"Pending consumer did not start")
            var waiting=input;waiting.traceFields=["frameID":"replaced","streamEpoch":"offline"]
            pipeline.submitPendingSafety(waiting,scope:"offline",current:{false},publish:{_ in fatalError("Replaced job published")})
            var latest=input;latest.traceFields=["frameID":"latest","streamEpoch":"offline"]
            pipeline.submitPendingSafety(latest,scope:"offline",current:{false},publish:{_ in fatalError("Revoked latest job published")})
            release.signal()
            _=pipeline.rawDetectorCacheSnapshotForTesting() // queue barrier, tests only
        }
        check(PhysicalLatencyTrace.shared!.waitForTesting(),"Stage trace did not drain")
        let lines=try String(contentsOf:folder.appendingPathComponent("native-latency.jsonl"),encoding:.utf8).split(separator:"\n")
        let rows=try lines.map {try JSONSerialization.jsonObject(with:Data($0.utf8)) as! [String:Any]}
        let stages=rows.filter {($0["event"] as? String)?.hasSuffix("stages") == true}
        check(stages.count == (enabled ? 2:0),"Opt-in stage count incorrect")
        let breadcrumbs=rows.filter {$0["event"] as? String == "camera_stage_progress"}
        check(breadcrumbs.count == (enabled && progress ? 13:0),"Progress must require separate opt-in and both stage sequences")
        let jobs=rows.filter {$0["event"] as? String == "camera_analysis_job"}
        let fullJobs=jobs.filter {($0["fields"] as? [String:String])?["route"]=="full"}
        check(fullJobs.count == (enabled && progress ? 2:0),"Full job queue/start trace missing or unexpectedly enabled")
        if enabled && progress {
            let fields=jobs.compactMap {$0["fields"] as? [String:String]}
            check(fields.contains {$0["frameID"]=="latest" && $0["outcome"]=="coalesced_or_generation_changed"},"Replacement was mislabeled as rejected")
            check(fields.contains {$0["frameID"]=="latest" && $0["outcome"]=="started"},"Replacement job lost its own frame identity")
            check(!fields.contains {$0["frameID"]=="replaced" && $0["outcome"]=="started"},"Superseded payload was reported as analyzed")
            check(fields.contains {$0["frameID"]=="latest" && $0["outcome"]=="revoked_or_missing_capture"},"Revocation reason missing")
        }
        if enabled {
            for row in stages {
                let metrics=row["metrics"] as! [String:Double],fields=row["fields"] as! [String:String]
                check(fields["frameID"]=="fixture" && fields["streamEpoch"]=="offline","Stage provenance lost")
                check(metrics["captureUptime"] == (originalCapture ? capture:nil),"Original capture timestamp changed or fallback invented")
                check(metrics.count<=24 && metrics.values.allSatisfy {$0.isFinite && $0>=0},"Stage event invalid or unbounded")
                check(metrics["totalThreadCPUSeconds"] != nil,"Stage CPU clock omitted")
            }
            let worker=stages.first {$0["event"] as? String == "camera_analysis_stages"}!["metrics"] as! [String:Double]
            for stage in ["gray","exposure","alignment","detect","pose","outline","lighting","safetyDispatch"] {
                check(worker[stage+"WallSeconds"] != nil && worker[stage+"ThreadCPUSeconds"] != nil,"Worker stage missing: "+stage)
            }
            let delivery=rows.first {$0["event"] as? String == "camera_completion_delivery"}
            check(delivery != nil,"Completion dispatch gap missing")
            check((delivery?["metrics"] as? [String:Double])?["captureUptime"] == (originalCapture ? capture:nil),"Completion event invented original capture time")
            check(rows.contains {$0["event"] as? String == "camera_completion_apply"},"Completion application duration missing")
        }
        print("PASS \(checks) pipeline stage timing checks; enabled=\(enabled), originalCapture=\(originalCapture)")
    }
}
