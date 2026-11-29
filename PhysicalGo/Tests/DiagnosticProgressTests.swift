import Foundation
import CoreGraphics

/// Synthetic pixels and temporary files only. Injected writer stalls exercise
/// actual producer/queue/lifecycle behavior, not simulated timing thresholds.
@main struct DiagnosticProgressTests {
    @MainActor static func main()throws {
        setbuf(stdout,nil)
        let fm=FileManager.default,root=fm.temporaryDirectory.appendingPathComponent("diagnostic-progress-"+UUID().uuidString)
        try fm.createDirectory(at:root,withIntermediateDirectories:true)
        defer {try? fm.removeItem(at:root)}
        var checks=0
        func check(_ value:Bool,_ message:String) {checks+=1;precondition(value,message)}
        func wait(_ predicate:()->Bool) {
            let until=Date().addingTimeInterval(5)
            while !predicate() && Date()<until {RunLoop.main.run(until:Date().addingTimeInterval(0.005))}
            check(predicate(),"Timed out waiting for synthetic writer")
        }
        func object(_ folder:URL,_ file:String)throws->[String:Any] {
            try JSONSerialization.jsonObject(with:Data(contentsOf:folder.appendingPathComponent(file))) as! [String:Any]
        }
        func events(_ folder:URL)throws->[[String:Any]] {
            try String(contentsOf:folder.appendingPathComponent("events.jsonl")).split(separator:"\n").map {
                try JSONSerialization.jsonObject(with:Data($0.utf8)) as! [String:Any]
            }
        }
        let pixels=CGContext(data:nil,width:16,height:16,bitsPerComponent:8,bytesPerRow:64,
            space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        pixels.setFillColor(CGColor(gray:0.5,alpha:1));pixels.fill(CGRect(x:0,y:0,width:16,height:16))
        let image=pixels.makeImage()!
        let checkpoint:[String:Any]=["largeImmutableCheckpoint":String(repeating:"checkpoint",count:12_000)]
        func capture(_ recorder:DiagnosticRecorder,_ stamp:Double) {
            _=recorder.capture(image,at:stamp,context:[:],reference:nil,anchor:nil,anchorRevision:0)
        }
        let manifestEntered=DispatchSemaphore(value:0),manifestRelease=DispatchSemaphore(value:0)
        var fullWrites=0,fullBytes=0,progressWrites=0,progressBytes=0
        let recorder=DiagnosticRecorder(root:root.appendingPathComponent("normal"),maximumPendingFrames:32,writeFile:{data,url in
            if url.lastPathComponent=="session.json" {
                fullWrites+=1;fullBytes+=data.count
                if fullWrites==2 {manifestEntered.signal();precondition(manifestRelease.wait(timeout:.now()+5) == .success)}
            }
            if url.lastPathComponent=="progress.json" {progressWrites+=1;progressBytes+=data.count}
            try data.write(to:url,options:.atomic)
        })
        try recorder.start(context:checkpoint,reserveBytes:0)
        for i in 0..<25 {capture(recorder,Double(i))}
        wait {recorder.savedFrames==25}
        let folder=recorder.folder!,initial=try Data(contentsOf:folder.appendingPathComponent("session.json"))
        let progress25=try object(folder,"progress.json")
        check(progress25["framesSaved"] as? Int==25 && progress25["status"] as? String=="recording","Missing live progress")
        check(progress25["recordingID"] as? String == (try object(folder,"session.json"))["recordingID"] as? String,"Progress not bound to session")
        check(try Data(contentsOf:folder.appendingPathComponent("progress.json")).count<1024,"Progress contains heavyweight context")
        for i in 25..<50 {capture(recorder,Double(i))}
        wait {recorder.savedFrames==50}
        check(fullWrites==1 && progressWrites==3,"Periodic frame boundaries rewrote full manifest or lost progress")
        check(try Data(contentsOf:folder.appendingPathComponent("session.json"))==initial,"Immutable initial checkpoint changed")
        recorder.stop(reason:"slow final manifest")
        check(manifestEntered.wait(timeout:.now()+2) == .success,"Final manifest was not blocked")
        let finishing=try object(folder,"progress.json")
        check(finishing["status"] as? String=="finishing" && finishing["framesSaved"] as? Int==50,"Slow full manifest delayed small final counters")
        check(try object(folder,"session.json")["status"] as? String=="recording","Close claimed completion before manifest replacement")
        // Actual independent control/safety producers continue while the recorder
        // is blocked inside its full-manifest filesystem sink.
        let sent=DispatchSemaphore(value:0),control=root.appendingPathComponent("request.json")
        let exchange=LatestFileExchange<Data>(read:{nil},write:{try EphemeralAtomicFile.write($0,to:control)},completed:{_,error in precondition(error==nil);sent.signal()})
        exchange.submit(Data("original-request-timestamp".utf8))
        check(sent.wait(timeout:.now()+2) == .success,"Recording manifest blocked control writer")
        let broker=PhysicalLaserFrameBroker(directory:root.appendingPathComponent("safety"))
        let now=ProcessInfo.processInfo.systemUptime
        let frame=broker.frame(capturedAt:now,timestamp:nil,now:now,wall:Date().timeIntervalSince1970)
        broker.offer(image,frame:frame,cameraID:"synthetic",context:"same",reference:nil,current:nil,hand:nil,aligned:false)
        broker.flushSafetyForTesting()
        let safety=try JSONDecoder().decode(PhysicalLaserFrameBroker.SafetyManifest.self,from:Data(contentsOf:broker.directory.appendingPathComponent("safety.json")))
        check(safety.frame==frame && safety.handObstructed==nil && !safety.alignmentValid,"Blocked recording changed safety timestamp/unknown verdict")
        manifestRelease.signal();wait {recorder.canStart};broker.flushForTesting()
        let final=try object(folder,"session.json"),finalProgress=try object(folder,"progress.json")
        check(final["status"] as? String=="complete" && final["framesSaved"] as? Int==50,"Final full manifest missing exact counts")
        check(final["largeImmutableCheckpoint"] as? String==checkpoint["largeImmutableCheckpoint"] as? String,"Final immutable checkpoint changed")
        check(finalProgress["status"] as? String=="complete" && finalProgress["framesSaved"] as? Int==50,"Final progress mismatch")
        check(fullWrites==2 && progressBytes<fullBytes/10,"Full checkpoint rewrite elimination failed")
        check(try events(folder).filter{$0["event"] as? String=="frame"}.count==50,"Journal lost retained frame metadata")

        // Slow image IO retains only the configured bounded raw-image backlog;
        // every omitted image still gets exact capture-range gap accounting.
        let imageEntered=DispatchSemaphore(value:0),imageRelease=DispatchSemaphore(value:0)
        var imageWrites=0
        let slow=DiagnosticRecorder(root:root.appendingPathComponent("slow-image"),maximumPendingFrames:3,writeFile:{data,url in
            if url.pathExtension=="png" {
                imageWrites+=1
                if imageWrites==1 {imageEntered.signal();precondition(imageRelease.wait(timeout:.now()+5) == .success)}
            }
            try data.write(to:url,options:.atomic)
        })
        try slow.start(context:checkpoint,reserveBytes:0);capture(slow,100)
        check(imageEntered.wait(timeout:.now()+2) == .success,"Image IO barrier absent")
        for i in 101..<200 {capture(slow,Double(i))}
        check(slow.omittedImages==97,"Image work grew beyond three admitted frames")
        exchange.submit(Data("next-original-request-timestamp".utf8))
        check(sent.wait(timeout:.now()+2) == .success,"Slow image sink blocked control producer")
        let nextNow=ProcessInfo.processInfo.systemUptime
        let next=broker.frame(capturedAt:nextNow,timestamp:nil,now:nextNow,wall:Date().timeIntervalSince1970)
        broker.offer(image,frame:next,cameraID:"synthetic",context:"same",reference:nil,current:nil,hand:true,aligned:false)
        broker.flushSafetyForTesting()
        check(try JSONDecoder().decode(PhysicalLaserFrameBroker.SafetyManifest.self,from:Data(contentsOf:broker.directory.appendingPathComponent("safety.json"))).frame==next,"Slow image sink stalled newer safety evidence")
        imageRelease.signal();slow.stop();wait {slow.canStart}
        let gaps=try events(slow.folder!).filter{$0["event"] as? String=="image writing gap"}
        check(imageWrites==3 && slow.savedFrames==3 && gaps.count==1,"Unbounded image work or missing gap")
        check(gaps[0]["omittedImages"] as? Int==97 && gaps[0]["firstCaptureUptime"] as? Double==103 && gaps[0]["lastCaptureUptime"] as? Double==199,"Gap count/timestamps changed")
        broker.flushForTesting()

        // Each publication failure remains visible and retains immutable replay
        // context. Even a terminal sidecar failure after a successful full close
        // must converge on FAILED, rather than leave contradictory clean status.
        for stage in ["periodic-progress","final-manifest","final-progress"] {
            let failing=DiagnosticRecorder(root:root.appendingPathComponent(stage),maximumPendingFrames:32,writeFile:{data,url in
                if ["session.json","progress.json"].contains(url.lastPathComponent) {
                    let value=try JSONSerialization.jsonObject(with:data) as! [String:Any]
                    let status=value["status"] as? String,frames=value["framesSaved"] as? Int
                    if stage=="periodic-progress" && url.lastPathComponent=="progress.json" && status=="recording" && frames==25 ||
                       stage=="final-manifest" && url.lastPathComponent=="session.json" && status=="complete" ||
                       stage=="final-progress" && url.lastPathComponent=="progress.json" && status=="complete" {throw CocoaError(.fileWriteOutOfSpace)}
                }
                try data.write(to:url,options:.atomic)
            })
            try failing.start(context:checkpoint,reserveBytes:0)
            let count=stage=="periodic-progress" ? 25:1
            for i in 0..<count {capture(failing,Double(i))}
            if stage != "periodic-progress" {wait {failing.savedFrames==count};failing.stop()}
            wait {failing.state == .failed}
            let failed=try object(failing.folder!,"session.json"),failedProgress=try object(failing.folder!,"progress.json")
            check(failed["status"] as? String=="failed" && failed["framesSaved"] as? Int==count,"Failure lifecycle/count mismatch: "+stage)
            check(failedProgress["status"] as? String=="failed","Progress falsely claims clean close: "+stage)
            check(failed["largeImmutableCheckpoint"] as? String==checkpoint["largeImmutableCheckpoint"] as? String,"Failure lost replay checkpoint")
        }

        for stage in ["abort-manifest","abort-sync"] {
            let failing=DiagnosticRecorder(root:root.appendingPathComponent(stage),writeFile:{data,url in
                if url.pathExtension=="png" {throw NSError(domain:"SyntheticWriter",code:1,userInfo:[NSLocalizedDescriptionKey:"original PNG failure"])}
                if stage=="abort-manifest",url.lastPathComponent=="session.json",
                   (try JSONSerialization.jsonObject(with:data) as! [String:Any])["status"] as? String=="failed" {
                    throw CocoaError(.fileWriteOutOfSpace)
                }
                try data.write(to:url,options:.atomic)
            },synchronizeJournal:{handle in
                if stage=="abort-sync" {throw NSError(domain:"SyntheticWriter",code:2,userInfo:[NSLocalizedDescriptionKey:"secondary sync failure"])}
                try handle.synchronize()
            })
            try failing.start(context:checkpoint,reserveBytes:0);capture(failing,0)
            wait {failing.state == .failed}
            let m=try object(failing.folder!,"session.json"),p=try object(failing.folder!,"progress.json")
            check(p["status"] as? String=="finishing","Incomplete persistence advertised terminal progress: "+stage)
            check(p["reason"] as? String=="original PNG failure" && failing.status.contains("original PNG failure"),"Secondary failure replaced original reason")
            check(m["status"] as? String == (stage=="abort-manifest" ? "recording":"failed"),"Unexpected checkpoint state after failed persistence")
            check(m["largeImmutableCheckpoint"] as? String==checkpoint["largeImmutableCheckpoint"] as? String,"Abort persistence failure lost original checkpoint")
        }

        // Snapshot the on-disk state of an interrupted writer: initial manifest
        // still has zero counters, progress has25, journal has26. Existing replay
        // semantics enumerate the journal, never invent a clean final count from
        // either stale session counters or the advisory progress file.
        let liveRoot=root.appendingPathComponent("live"),crashRoot=root.appendingPathComponent("interrupted")
        let live=DiagnosticRecorder(root:liveRoot,maximumPendingFrames:32)
        try live.start(context:checkpoint,byteLimit:1_000_000,reserveBytes:0)
        for i in 0..<26 {capture(live,Double(i))};wait {live.savedFrames==26}
        let active=try DiagnosticArchiveStorage.clearInactive(roots:[liveRoot])
        check(active.active==1 && active.removed==0,"Stale initial manifest exposed active archive to cleanup")
        try fm.createDirectory(at:crashRoot,withIntermediateDirectories:true)
        let interrupted=crashRoot.appendingPathComponent("Diagnostic interrupted")
        try fm.copyItem(at:live.folder!,to:interrupted)
        let initialCrash=try object(interrupted,"session.json"),progressCrash=try object(interrupted,"progress.json")
        let frameRows=try events(interrupted).filter{$0["event"] as? String=="frame"}
        check(initialCrash["status"] as? String=="recording" && initialCrash["framesSaved"] as? Int==0,"Interruption fixture incorrectly clean")
        check(progressCrash["framesSaved"] as? Int==25 && frameRows.count==26,"Journal/progress reconciliation lost latest frame")
        check(frameRows.allSatisfy{fm.fileExists(atPath:interrupted.appendingPathComponent($0["image"] as! String).path)},"Recovered frame lacks original image")
        do {
            let lease=try DiagnosticArchiveLock(interrupted.appendingPathComponent(".writer.lock"))
            withExtendedLifetime(lease) {}
        }
        live.stop();wait {live.canStart}
        try Data().write(to:interrupted.appendingPathComponent("KEEP"))
        func diskBytes(_ url:URL)throws->Int64 {
            let info=try url.resourceValues(forKeys:[.isDirectoryKey,.fileSizeKey])
            return info.isDirectory==true ? try fm.contentsOfDirectory(at:url,includingPropertiesForKeys:nil).reduce(0){try $0+diskBytes($1)}:Int64(info.fileSize ?? 0)
        }
        let actual=try diskBytes(interrupted)
        let store=DiagnosticArchiveStorage(roots:[crashRoot],limit:actual+DiagnosticArchiveStorage.metadataAllowance+1000-1)
        do {_=try store.allocate(payload:1000){_,_ in true};check(false,"Retention omitted sidecar bytes from actual disk accounting")}
        catch {check(true,"Pinned archive including progress remains protected")}
        let kept=try DiagnosticArchiveStorage.clearInactive(roots:[crashRoot])
        check(kept.kept==1 && kept.removed==0 && fm.fileExists(atPath:interrupted.appendingPathComponent("progress.json").path),"KEEP failed to protect interrupted progress/evidence")
        print("PASS \(checks) recording progress, bounded IO and interruption checks; fullWrites=\(fullWrites), fullBytes=\(fullBytes), progressBytes=\(progressBytes)")
    }
}
