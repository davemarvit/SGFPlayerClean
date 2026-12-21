import AppKit

@MainActor private final class SilentWorkerTestVoice:RecoverySpeechOutput {
    var hasStartedSpeech=false
    var onSpeechFinished:(()->Void)?
    var onSpeechEvent:SpeechEventHandler?
    func say(_ text:String,settings:LocalClockSounds,announcement:Bool) {preconditionFailure("Unexpected audio")}
    func stop(reason:String) {}
}

/// Synthetic input and temporary IPC only: no camera, window, engine or controller.
@main struct WorkerSafetyPublicationTests {
    @MainActor static func main()throws {
        NSApplication.shared.setActivationPolicy(.accessory);setbuf(stdout,nil)
        let root=FileManager.default.temporaryDirectory.appendingPathComponent("WorkerSafety-"+UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer {try? FileManager.default.removeItem(at:root)}
        var checks=0
        func check(_ ok:Bool,_ message:String) {checks+=1;if !ok {print("FAIL \(checks): \(message)")};precondition(ok,message)}
        let bitmap=CGContext(data:nil,width:160,height:160,bitsPerComponent:8,bytesPerRow:640,
            space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
        bitmap.setFillColor(CGColor(red:0.6,green:0.5,blue:0.35,alpha:1));bitmap.fill(CGRect(x:0,y:0,width:160,height:160))
        let image=bitmap.makeImage()!
        let calibration=BoardCalibration(size:19,corners:[.init(x:0.1,y:0.1),.init(x:0.9,y:0.1),.init(x:0.9,y:0.9),.init(x:0.1,y:0.9)])!
        let clear=CameraAnalysisPipeline.CameraSafety(aligned:calibration,handObstructed:false,exposureFailure:false,lightingBlocked:false)
        func frame(_ broker:PhysicalLaserFrameBroker)->PhysicalLaserFrameBroker.Frame {
            let now=ProcessInfo.processInfo.systemUptime
            return broker.frame(capturedAt:now,timestamp:.init(capturedAt:now,arrivedAt:now,source:"cameraPresentation",presentationSeconds:now),now:now,wall:Date().timeIntervalSince1970)
        }
        func ticket(_ broker:PhysicalLaserFrameBroker,_ f:PhysicalLaserFrameBroker.Frame)->PhysicalLaserFrameBroker.WorkerTicket {
            broker.workerTicket(frame:f,cameraID:"synthetic",context:"same-reference",reference:calibration,alignmentNeedsRecovery:false)!
        }
        func readSafety(_ broker:PhysicalLaserFrameBroker)throws->PhysicalLaserFrameBroker.SafetyManifest {
            try JSONDecoder().decode(PhysicalLaserFrameBroker.SafetyManifest.self,from:Data(contentsOf:broker.directory.appendingPathComponent("safety.json")))
        }
        func input(_ f:PhysicalLaserFrameBroker.Frame,trackingFresh:Bool=true)->CameraAnalysisPipeline.Input {
            .init(target:image,calibration:calibration,threshold:0.2,reference:nil,referenceCalibration:calibration,
                straighten:false,longAxisRows:false,checkStoneAspect:false,previousStoneCount:0,pendingAxis:nil,
                trackingAnchor:nil,alignmentExpected:[],checkAlignment:false,trackingState:EstablishedStoneTracker(),
                trackingExpected:[],trackingContext:"test",trackingManualPoints:[],trackingFresh:trackingFresh,
                trackingTime:f.capturedAtUptime,checkHands:false,originalCaptureUptime:f.capturedAtUptime)
        }
        func export(_ name:String,_ broker:PhysicalLaserFrameBroker,epoch:UUID)throws {
            guard let path=ProcessInfo.processInfo.environment["PHYSICAL_GO_WORKER_FIXTURES"] else {return}
            let directory=URL(fileURLWithPath:path).appendingPathComponent(name)
            try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
            try Data(contentsOf:broker.directory.appendingPathComponent("safety.json")).write(to:directory.appendingPathComponent("safety.json"))
            let m=try readSafety(broker)
            let request:[String:Any] = ["epoch":epoch.uuidString,"context":m.cameraContext,"cameraID":m.cameraID,
                "width":m.width,"height":m.height,"wall":m.publishedAtUnix+0.001,
                "monotonic":m.frame.capturedAtUptime+(m.publishedAtUnix-m.frame.capturedAtUnix)+0.001]
            try JSONSerialization.data(withJSONObject:request,options:[.sortedKeys]).write(to:directory.appendingPathComponent("consumer.json"))
        }
        // A preflight can distinguish a missed analysis from optical rejection.
        // Neither PNG metadata nor the live safety channel may claim a clear hand.
        do {
            let tagged=PhysicalLaserFrameBroker(directory:root.appendingPathComponent("unavailable"))
            func verifyReason(_ e:CameraAnalysisPipeline.CameraSafety,_ expected:String?,
                              recovery:Bool=false,caller:String="capture.directSafety",
                              timestampSource:String="cameraPresentation",age:Double=0,
                              alignment:Bool=false)throws {
                let now=ProcessInfo.processInfo.systemUptime,captured=now-age
                let f=tagged.frame(capturedAt:captured,timestamp:.init(capturedAt:captured,arrivedAt:now,
                    source:timestampSource,presentationSeconds:captured),now:now,wall:Date().timeIntervalSince1970)
                let t=tagged.workerTicket(frame:f,cameraID:"synthetic",context:"same-reference",
                    reference:calibration,alignmentNeedsRecovery:recovery)!
                tagged.offerWorker(image,ticket:t,evidence:e,caller:caller)
                tagged.flushForTesting()
                let latest=try Data(contentsOf:tagged.directory.appendingPathComponent("latest.json"))
                let json=try JSONSerialization.jsonObject(with:latest) as! [String:Any]
                let optical=try JSONDecoder().decode(PhysicalLaserFrameBroker.Manifest.self,from:latest)
                let safety=try readSafety(tagged)
                check((json["cameraUnavailableReason"] as? String)==expected,"Wrong OFF-only analysis tag")
                check(optical.frame==f && safety.frame==f,"Tagged worker changed the original frame")
                check(optical.alignmentValid==alignment && safety.alignmentValid==alignment &&
                      optical.handObstructed==e.handObstructed && safety.handObstructed==e.handObstructed,
                      "A missing camera check supplied clearance")
                if expected != nil {
                    check(optical.currentCalibration==nil && safety.currentCalibration==nil &&
                          optical.stationaryDot==nil && safety.stationaryDot==nil,
                          "Unavailable camera report retained calibration or a dot")
                }
                let live=try Data(contentsOf:tagged.directory.appendingPathComponent("safety.json"))
                check(!String(decoding:live,as:UTF8.self).contains("cameraUnavailableReason"),"Startup tag escaped into live control")
            }
            var missed=CameraAnalysisPipeline.CameraSafety(aligned:nil,handObstructed:nil,
                exposureFailure:false,lightingBlocked:nil)
            try verifyReason(missed,nil)
            missed.analysisUnavailable = .timeout
            try verifyReason(missed,"analysis_timeout")
            missed.analysisUnavailable = .busy
            try verifyReason(missed,"analysis_busy")
            try verifyReason(missed,nil,recovery:true)
            try verifyReason(missed,nil,caller:"full")
            let obstruction=CameraAnalysisPipeline.CameraSafety(aligned:nil,handObstructed:true,
                exposureFailure:false,lightingBlocked:nil,analysisUnavailable:.busy)
            try verifyReason(obstruction,nil)
            missed.alignmentRejection="grid lost"
            try verifyReason(missed,nil)
            let poseOnly=CameraAnalysisPipeline.CameraSafety(aligned:calibration,handObstructed:nil,
                exposureFailure:false,lightingBlocked:false,poseUnavailable:.poseFailed,quietOutlineForPoseWait:true)
            for cause in [CameraAnalysisPipeline.AnalysisUnavailable.poseSlotBusy,.poseTimeout,.poseFailed] {
                var unavailable=poseOnly
                unavailable.poseUnavailable=cause
                try verifyReason(unavailable,cause.rawValue)
            }
            try verifyReason(poseOnly,nil,recovery:true)
            try verifyReason(poseOnly,nil,caller:"analyze.workerSafety",alignment:true)
            try verifyReason(poseOnly,nil,timestampSource:"callback",alignment:true)
            try verifyReason(poseOnly,nil,age:0.250,alignment:true)
            var uncertain=poseOnly
            uncertain.quietOutlineForPoseWait=false
            try verifyReason(uncertain,nil,alignment:true)
            var movement=poseOnly
            movement.possibleBoardShift=true
            try verifyReason(movement,nil)
            var blockedGrid=poseOnly
            blockedGrid.requiresPrintedGrid=true
            try verifyReason(blockedGrid,nil)
            try verifyReason(.init(aligned:calibration,handObstructed:true,exposureFailure:false,
                lightingBlocked:false,poseUnavailable:.poseFailed,quietOutlineForPoseWait:true),nil,alignment:true)
            try verifyReason(.init(aligned:calibration,handObstructed:nil,exposureFailure:false,
                lightingBlocked:true,poseUnavailable:.poseFailed,quietOutlineForPoseWait:true),nil)
            try verifyReason(.init(aligned:calibration,handObstructed:nil,exposureFailure:true,
                lightingBlocked:false,poseUnavailable:.poseFailed,quietOutlineForPoseWait:true),nil)
            try verifyReason(.init(aligned:nil,handObstructed:nil,exposureFailure:false,
                lightingBlocked:nil,analysisUnavailable:.poseTimeout),nil)
        }
        // The main thread is deliberately blocked on a semaphore. The actual
        // pipeline's worker callback can publish before either main callback runs.
        let pipeline=CameraAnalysisPipeline(),broker=PhysicalLaserFrameBroker(directory:root.appendingPathComponent("blocked-main"))
        let first=frame(broker),firstTicket=ticket(broker,first),published=DispatchSemaphore(value:0)
        var completed=false,mainSafety=false
        pipeline.submit(input(first),workerSafety:{evidence in
            precondition(!Thread.isMainThread)
            broker.offerWorker(image,ticket:firstTicket,evidence:evidence)
            broker.flushSafetyForTesting();published.signal()
        },safety:{_ in mainSafety=true}) {_ in completed=true}
        check(published.wait(timeout:.now()+5) == .success,"Worker safety was blocked by main")
        check(!completed && !mainSafety,"Test did not block main delivery")
        let observed=try readSafety(broker)
        check(observed.frame==first,"Worker changed original capture/arrival identity")
        check(observed.publishedAtUnix-first.capturedAtUnix<0.6,"Synthetic worker missed unchanged consumer deadline")
        // Unknown stays unknown: this fixture has no hand checks. A worker path
        // must never turn absent clearance into false/clear.
        check(observed.handObstructed==nil,"Worker invented clear hand evidence")
        broker.flushForTesting()
        let optical=try JSONDecoder().decode(PhysicalLaserFrameBroker.Manifest.self,from:Data(contentsOf:broker.directory.appendingPathComponent("latest.json")))
        check(optical.frame==observed.frame && optical.handObstructed==observed.handObstructed && optical.alignmentValid==observed.alignmentValid,"Optical/safety pairing changed")
        let bytes=try Data(contentsOf:broker.directory.appendingPathComponent("safety.json"))
        broker.offerWorker(image,ticket:firstTicket,evidence:clear);broker.flushForTesting()
        check(try Data(contentsOf:broker.directory.appendingPathComponent("safety.json"))==bytes,"Duplicate result changed immutable safety")
        try export("blocked-main-unknown",broker,epoch:broker.streamEpoch)
        // No new capture while main remains blocked: publishing earlier does NOT
        // renew capture time or remove the host's 600 ms failure control.
        Thread.sleep(forTimeInterval:0.65)
        check(ProcessInfo.processInfo.systemUptime-observed.frame.capturedAtUptime>0.6,"Missing capture-deadline control")
        check(try readSafety(broker).frame==first,"Stalled source received a synthetic timestamp renewal")
        // BEGIN_PENDING_PIPELINE_API_TESTS
        // Pending safety uses real pixel analysis but can never make old,
        // future, revoked or invalid-perimeter evidence clear. It has no main
        // completion and cannot change the model's recognition history.
        let pendingPipeline=CameraAnalysisPipeline()
        let invalidBroker=PhysicalLaserFrameBroker(directory:root.appendingPathComponent("pending-invalid"))
        let invalidFrame=frame(invalidBroker),invalidTicket=ticket(invalidBroker,invalidFrame)
        var invalidInput=input(invalidFrame);invalidInput.checkHands=true
        invalidInput.perimeter = .invalid("Required perimeter is missing")
        let invalidDone=DispatchSemaphore(value:0)
        pendingPipeline.submitPendingSafety(invalidInput,scope:"test-invalid",
            current:{invalidBroker.workerTicketIsCurrent(invalidTicket)},publish:{evidence in
                invalidBroker.offerWorker(image,ticket:invalidTicket,evidence:evidence)
                invalidBroker.flushSafetyForTesting();invalidDone.signal()
            })
        check(invalidDone.wait(timeout:.now()+5) == .success,"Pending safety did not execute independently")
        check(try readSafety(invalidBroker).handObstructed != false,"Pending analysis invented missing-perimeter hand clearance")
        let revokedPending=PhysicalLaserFrameBroker(directory:root.appendingPathComponent("pending-revoked"))
        let rf=frame(revokedPending),rt=ticket(revokedPending,rf)
        revokedPending.resetStream()
        let noPublish=DispatchSemaphore(value:0)
        pendingPipeline.submitPendingSafety(input(rf),scope:"old-scope",
            current:{revokedPending.workerTicketIsCurrent(rt)},publish:{_ in noPublish.signal()})
        check(noPublish.wait(timeout:.now()+0.1) == .timedOut,"Revoked pending job published")
        var staleInput=input(frame(invalidBroker));staleInput.originalCaptureUptime=ProcessInfo.processInfo.systemUptime-0.26
        pendingPipeline.submitPendingSafety(staleInput,scope:"stale",current:{true},publish:{_ in noPublish.signal()})
        check(noPublish.wait(timeout:.now()+0.1) == .timedOut,"Stale pending input bypassed the 250 ms admission limit")
        var futureInput=input(frame(invalidBroker));futureInput.originalCaptureUptime=ProcessInfo.processInfo.systemUptime+1
        pendingPipeline.submitPendingSafety(futureInput,scope:"future",current:{true},publish:{_ in noPublish.signal()})
        check(noPublish.wait(timeout:.now()+0.1) == .timedOut,"Future pending input gained authority")
        // D4 and B3. Hold an older full recognition inside pixel work.
        // Four direct observations must complete and earn independent clearance
        // before the old worker can resume. A late hazard must still be delivered.
        let fullImage=bitmap.makeImage()!
        let fullEntered=DispatchSemaphore(value:0),allowFull=DispatchSemaphore(value:0)
        let lateHazard=DispatchSemaphore(value:0),directDone=DispatchSemaphore(value:0)
        let concurrent=CameraAnalysisPipeline(handPose:{ photo,_ in
            if photo === fullImage {
                fullEntered.signal()
                precondition(allowFull.wait(timeout:.now()+20) == .success)
                return .init(hands:[[.init(id:"finger",x:3,y:3,confidence:1)]])
            }
            return .init(hands:[])
        })
        let parallelBroker=PhysicalLaserFrameBroker(directory:root.appendingPathComponent("parallel"))
        var older=input(frame(parallelBroker),trackingFresh:false)
        older.target=fullImage;older.checkHands=true
        concurrent.submit(older,safetyScope:"d4",safetyCurrent:{true},workerSafety:{ evidence in
            precondition(evidence.handObstructed==true)
            lateHazard.signal()
        }) {_ in}
        check(fullEntered.wait(timeout:.now()+10) == .success,"Full recognition did not enter pixel work")
        func direct(_ index:Int) {
            var next=input(frame(parallelBroker));next.checkHands=true
            concurrent.submitPendingSafety(next,scope:"d4",current:{true},publish:{evidence in
                precondition(index<4 ? evidence.handObstructed==nil:evidence.handObstructed==false,
                             "Direct history restarted or was overwritten by an earlier full observation")
                directDone.signal()
            })
            check(directDone.wait(timeout:.now()+5) == .success,"Full recognition blocked direct safety")
        }
        for index in 1...4 {direct(index)}
        allowFull.signal()
        check(lateHazard.wait(timeout:.now()+5) == .success,"Late full-frame hazard disappeared")
        direct(5)
        // The direct lane continues the completed full frame's hand
        // history while main still holds its completion. Every template starts
        // empty, so silently restarting history cannot pass the fourth frame.
        let history=CameraAnalysisPipeline(),historyBroker=PhysicalLaserFrameBroker(directory:root.appendingPathComponent("pending-history"))
        let hf=frame(historyBroker),ht=ticket(historyBroker,hf),historyDone=DispatchSemaphore(value:0)
        var hi=input(hf);hi.checkHands=true
        let historyScope=hf.streamEpoch.uuidString
        history.submit(hi,safetyScope:historyScope,safetyCurrent:{historyBroker.workerTicketIsCurrent(ht)},workerSafety:{e in
            historyBroker.offerWorker(image,ticket:ht,evidence:e);historyBroker.flushSafetyForTesting();historyDone.signal()
        }) {_ in}
        check(historyDone.wait(timeout:.now()+5) == .success,"Initial history frame did not complete")
        for index in 2...4 {
            let f=frame(historyBroker),t=ticket(historyBroker,f)
            var i=input(f);i.checkHands=true
            i.printedGridCheck = .required
            history.submitPendingSafety(i,scope:historyScope,current:{historyBroker.workerTicketIsCurrent(t)},publish:{e in
                historyBroker.offerWorker(image,ticket:t,evidence:e);historyBroker.flushSafetyForTesting();historyDone.signal()
            })
            check(historyDone.wait(timeout:.now()+5) == .success,"Pending history stopped")
            let hand=try readSafety(historyBroker).handObstructed
            check(index==4 ? hand==false:hand==nil,"Pending frame restarted or skipped hand evidence history")
            let required = try readSafety(historyBroker)
            check(!required.alignmentValid && required.currentCalibration == nil,
                  "Pending safety published nominal geometry without required printed evidence")
        }
        let newest=try readSafety(historyBroker)
        history.submitPendingSafety(hi,scope:historyScope,current:{historyBroker.workerTicketIsCurrent(ht)},publish:{_ in noPublish.signal()})
        check(noPublish.wait(timeout:.now()+0.1) == .timedOut,"Reversed pending frame entered hand history")
        check(try readSafety(historyBroker).frame==newest.frame,"Old prefetched result overwrote newest frame")
        historyBroker.resetStream()
        let resetFrame=frame(historyBroker),resetTicket=ticket(historyBroker,resetFrame)
        var resetInput=input(resetFrame);resetInput.checkHands=true
        history.submitPendingSafety(resetInput,scope:resetFrame.streamEpoch.uuidString,current:{historyBroker.workerTicketIsCurrent(resetTicket)},publish:{e in
            historyBroker.offerWorker(image,ticket:resetTicket,evidence:e);historyBroker.flushSafetyForTesting();historyDone.signal()
        })
        check(historyDone.wait(timeout:.now()+5) == .success,"New epoch pending frame did not execute")
        check(try readSafety(historyBroker).handObstructed==nil,"Revocation carried old clear hand history into new epoch")
        // Revocation during pixel processing also prevents the result becoming
        // the next frame's hand-history seed, even under a deliberately reused
        // test scope. Three subsequent samples must still be initialization.
        let revokedHistory=CameraAnalysisPipeline(),revokedHistoryDone=DispatchSemaphore(value:0)
        var permissionChecks=0
        let rhi=input(frame(invalidBroker))
        var revokedInput=rhi;revokedInput.checkHands=true
        revokedHistory.submitPendingSafety(revokedInput,scope:"reused-test-scope",current:{
            permissionChecks+=1;return permissionChecks==1
        },publish:{_ in noPublish.signal()})
        check(noPublish.wait(timeout:.now()+0.1) == .timedOut,"Mid-analysis revocation published")
        for _ in 0..<3 {
            var next=input(frame(invalidBroker));next.checkHands=true
            revokedHistory.submitPendingSafety(next,scope:"reused-test-scope",current:{true},publish:{e in
                precondition(e.handObstructed==nil,"Revoked worker result seeded hand history")
                revokedHistoryDone.signal()
            })
            check(revokedHistoryDone.wait(timeout:.now()+5) == .success,"Revocation history control did not execute")
        }
        bitmap.setFillColor(CGColor(red:0,green:0,blue:0,alpha:1));bitmap.fill(CGRect(x:0,y:0,width:160,height:160))
        var darkInput=input(frame(invalidBroker));darkInput.target=bitmap.makeImage()!
        pendingPipeline.submitPendingSafety(darkInput,scope:"dark",current:{true},publish:{e in
            precondition(e.exposureFailure && e.aligned==nil,"Pending analysis cleared unusable lighting")
            invalidDone.signal()
        })
        check(invalidDone.wait(timeout:.now()+5) == .success,"Pending lighting control did not execute")
        // END_PENDING_PIPELINE_API_TESTS
        let end=Date().addingTimeInterval(2)
        while !completed && Date()<end {RunLoop.main.run(until:Date().addingTimeInterval(0.01))}
        check(completed && mainSafety,"Main callbacks never resumed")

        // Revoke while a completed worker is waiting to offer, not just before
        // submit. Its same-camera ticket cannot enter either publication queue.
        let queued=PhysicalLaserFrameBroker(directory:root.appendingPathComponent("revoked-before-offer"))
        let qf=frame(queued),qt=ticket(queued,qf),ready=DispatchSemaphore(value:0),release=DispatchSemaphore(value:0),done=DispatchSemaphore(value:0)
        DispatchQueue.global().async {
            ready.signal();precondition(release.wait(timeout:.now()+5) == .success)
            queued.offerWorker(image,ticket:qt,evidence:clear);queued.flushForTesting();done.signal()
        }
        check(ready.wait(timeout:.now()+5) == .success,"Worker barrier absent")
        check(queued.revokeWorkerPublication(),"Authority was not revoked")
        release.signal();check(done.wait(timeout:.now()+5) == .success,"Worker did not finish")
        check(!FileManager.default.fileExists(atPath:queued.directory.appendingPathComponent("safety.json").path),"Obsolete ticket reached disk")
        check(queued.workerTicket(frame:qf,cameraID:"synthetic",context:"same-reference",reference:calibration,alignmentNeedsRecovery:false)==nil,"Old frame got new authority")

        // A write ALREADY in filesystem code can finish last after revocation.
        // Do not pretend local queue checks cancel it: export it for the actual
        // host consumer to reject against the new epoch, with unchanged context.
        let ioEntered=DispatchSemaphore(value:0),ioRelease=DispatchSemaphore(value:0)
        let late=PhysicalLaserFrameBroker(directory:root.appendingPathComponent("late-write"),writeFile:{data,url in
            if url.lastPathComponent=="safety.json" {ioEntered.signal();precondition(ioRelease.wait(timeout:.now()+5) == .success)}
            try EphemeralAtomicFile.write(data,to:url)
        })
        let lateGuidance=PhysicalLaserGuidance(directory:root.appendingPathComponent("late-guidance"),automatic:false,frameBroker:late)
        lateGuidance.setEnabled(true)
        let lateFrame=frame(late)
        lateGuidance.noteFrame(lateFrame)
        lateGuidance.observeCamera(hand:false,valid:true,capturedAt:lateFrame.capturedAtUptime,now:ProcessInfo.processInfo.systemUptime,context:"same-reference")
        let lateTicket=lateGuidance.workerPublicationTicket(frame:lateFrame,cameraID:"synthetic",context:"same-reference",reference:calibration,alignmentNeedsRecovery:false)!
        late.offerWorker(image,ticket:lateTicket,evidence:clear)
        check(ioEntered.wait(timeout:.now()+5) == .success,"Did not enter safety filesystem write")
        lateGuidance.invalidateCamera()
        let requestData=try Data(contentsOf:lateGuidance.directory.appendingPathComponent("request.json"))
        let currentRequest=try JSONDecoder().decode(PhysicalLaserGuidance.Request.self,from:requestData)
        let currentEpoch=currentRequest.streamEpoch!
        check(currentEpoch==late.streamEpoch && currentEpoch != lateFrame.streamEpoch,"In-flight revocation did not reach request")
        ioRelease.signal();late.flushForTesting()
        let old=try readSafety(late)
        check(old.frame==lateFrame && old.frame.streamEpoch != currentEpoch,"Did not reproduce finishing old write")
        check(old.cameraContext=="same-reference","Revocation test changed context instead of authority")
        try export("revoked-last-write",late,epoch:currentEpoch)
        if let path=ProcessInfo.processInfo.environment["PHYSICAL_GO_WORKER_FIXTURES"] {
            try requestData.write(to:URL(fileURLWithPath:path).appendingPathComponent("revoked-last-write/request.json"))
        }
        lateGuidance.setEnabled(false)
        let fresh=PhysicalLaserFrameBroker(directory:root.appendingPathComponent("fresh-clear"))
        let freshFrame=frame(fresh);fresh.offerWorker(image,ticket:ticket(fresh,freshFrame),evidence:clear);fresh.flushForTesting()
        try export("fresh-clear",fresh,epoch:fresh.streamEpoch)

        let opticalEntered=DispatchSemaphore(value:0),opticalRelease=DispatchSemaphore(value:0)
        let opticalWritten=DispatchSemaphore(value:0),opticalInspected=DispatchSemaphore(value:0)
        let lateOptical=PhysicalLaserFrameBroker(directory:root.appendingPathComponent("late-optical"),writeFile:{data,url in
            if url.lastPathComponent=="latest.json" {
                opticalEntered.signal();precondition(opticalRelease.wait(timeout:.now()+5) == .success)
                try EphemeralAtomicFile.write(data,to:url)
                opticalWritten.signal();precondition(opticalInspected.wait(timeout:.now()+5) == .success)
            } else {try EphemeralAtomicFile.write(data,to:url)}
        })
        let opticalGuidance=PhysicalLaserGuidance(directory:root.appendingPathComponent("optical-guidance"),automatic:false,frameBroker:lateOptical)
        opticalGuidance.setEnabled(true)
        let of=frame(lateOptical)
        opticalGuidance.noteFrame(of)
        opticalGuidance.observeCamera(hand:false,valid:true,capturedAt:of.capturedAtUptime,now:ProcessInfo.processInfo.systemUptime,context:"same-reference")
        let ot=opticalGuidance.workerPublicationTicket(frame:of,cameraID:"synthetic",context:"same-reference",reference:calibration,alignmentNeedsRecovery:false)!
        lateOptical.offerWorker(image,ticket:ot,evidence:clear)
        check(opticalEntered.wait(timeout:.now()+5) == .success,"Optical filesystem barrier absent")
        opticalGuidance.invalidateCamera()
        opticalRelease.signal();check(opticalWritten.wait(timeout:.now()+5) == .success,"Old optical write did not finish")
        lateOptical.flushSafetyForTesting()
        try export("revoked-optical-write",lateOptical,epoch:lateOptical.streamEpoch)
        if let path=ProcessInfo.processInfo.environment["PHYSICAL_GO_WORKER_FIXTURES"] {
            let destination=URL(fileURLWithPath:path).appendingPathComponent("revoked-optical-write")
            let data=try Data(contentsOf:lateOptical.directory.appendingPathComponent("latest.json"))
            let manifest=try JSONDecoder().decode(PhysicalLaserFrameBroker.Manifest.self,from:data)
            try data.write(to:destination.appendingPathComponent("latest.json"))
            try Data(contentsOf:lateOptical.directory.appendingPathComponent(manifest.imageFile)).write(to:destination.appendingPathComponent(manifest.imageFile))
            try Data(contentsOf:opticalGuidance.directory.appendingPathComponent("request.json")).write(to:destination.appendingPathComponent("request.json"))
        }
        opticalInspected.signal();lateOptical.flushForTesting();opticalGuidance.setEnabled(false)

        // Real model setters and guidance session/enable transitions fence both
        // worker publication AND delayed main application. All state is temporary.
        let laser=PhysicalLaserGuidance(directory:root.appendingPathComponent("model-bridge"),automatic:false)
        let ai=PhysicalAI(directory:root.appendingPathComponent("ai"),generate:{_,_ in "pass"},laser:laser)
        let model=ExperimentModel(discoverCameras:false,automaticGridDetection:false,restoreViewSettings:false,
            referenceArchive:nil,recordingStorage:nil,diagnosticRoot:root.appendingPathComponent("diagnostics"),
            moveEvidenceRoot:root.appendingPathComponent("moves"),recoveryAudio:SilentWorkerTestVoice(),
            stoneSetLibraryURL:root.appendingPathComponent("stones.json"),ai:ai,woodenBoardPerimeterURL:nil,
            stoneCalibrationArchiveRoot:root.appendingPathComponent("stone-calibration"))
        model.recoverySpeechEnabled=false;model.playMode = .ai;model.cameraID="synthetic"
        model.running=true;model.cameraState = .live;model.calibration=calibration;model.image=image
        laser.setEnabled(true)
        func authority()->PhysicalLaserFrameBroker.WorkerTicket {
            laser.workerPublicationTicket(frame:frame(laser.frames),cameraID:"synthetic",context:"same-reference",reference:calibration,alignmentNeedsRecovery:false)!
        }
        for (label,change) in [("frozen",{model.frozen.toggle()}),("running",{model.running.toggle()}),
                              ("state",{model.cameraState = model.cameraState == .live ? .recovering:.live}),
                              ("camera",{model.cameraID += "x"}),("revision",{model.thresholdChanged()}),
                              ("enabled",{laser.setEnabled(!laser.enabled)}),
                              ("session",{laser.setPlaySession(.init(source:"ai",session:UUID(),size:19))})] {
            let old=authority();change()
            check(laser.frames.streamEpoch != old.frame.streamEpoch,"Missing revocation: "+label)
            laser.setEnabled(true)
        }
        model.running=true;model.cameraState = .live;model.frozen=false
        var held=authority()
        model.calibration=BoardCalibration(size:19,corners:[.init(x:0.11,y:0.1),.init(x:0.91,y:0.1),.init(x:0.91,y:0.9),.init(x:0.11,y:0.9)])!
        check(laser.frames.streamEpoch==held.frame.streamEpoch,"Ordinary tracking churned authority")
        model.captureReference()
        check(laser.frames.streamEpoch != held.frame.streamEpoch,"Reference replacement did not revoke")
        held=authority()
        laser.observeCamera(hand:true,valid:false,capturedAt:held.frame.capturedAtUptime,now:ProcessInfo.processInfo.systemUptime,context:"same-reference")
        laser.setStandbyEnabled(true)
        check(laser.frames.streamEpoch==held.frame.streamEpoch,"Hand/holding preference churned authority")
        let session=PhysicalLaserGuidance.PlaySession(source:"ai",session:UUID(),size:19)
        laser.setPlaySession(session);held=authority()
        laser.setTarget(.init(source:"ai",session:session.session,moveNumber:1,size:19,row:3,col:4,black:false,decisionReceivedAtUnix:Date().timeIntervalSince1970))
        check(laser.frames.streamEpoch != held.frame.streamEpoch,"Target without verified dark standby retained camera authority")
        laser.setTarget(nil)
        // Wait for earlier redraw work before the controlled actual-model test.
        RunLoop.main.run(until:Date().addingTimeInterval(0.3))
        model.calibration=calibration
        try model.diagnostics.start(context:["test":"specific revoked completion"],byteLimit:1_000_000,reserveBytes:0)
        let mf=frame(laser.frames)
        model.analyze(image,captureUptime:mf.capturedAtUptime,laserFrame:mf)
        let safetyURL=laser.frames.directory.appendingPathComponent("safety.json")
        let waitUntil=Date().addingTimeInterval(5)
        while Date()<waitUntil {
            if let data=try? Data(contentsOf:safetyURL),let m=try? JSONDecoder().decode(PhysicalLaserFrameBroker.SafetyManifest.self,from:data),m.frame==mf {break}
            Thread.sleep(forTimeInterval:0.005)
        }
        check(try readSafety(laser.frames).frame==mf,"Actual model did not publish while main blocked")
        // Reproduce frame907: a newer input reaches the model while the prior
        // pixel worker finished but its main completion is deliberately held.
        // Enter through capture delivery. Calling analyze directly would only
        // queue full recognition and bypass the independent safety submission.
        let pendingCapture=ProcessInfo.processInfo.systemUptime
        model.receiveCameraFrame(image,capturedAt:pendingCapture,frameTimestamp:.init(
            capturedAt:pendingCapture,arrivedAt:pendingCapture,source:"cameraPresentation",presentationSeconds:pendingCapture))
        let pendingDeadline=Date().addingTimeInterval(5)
        while Date()<pendingDeadline {
            if let data=try? Data(contentsOf:safetyURL),let m=try? JSONDecoder().decode(PhysicalLaserFrameBroker.SafetyManifest.self,from:data),m.frame.capturedAtUptime==pendingCapture {break}
            Thread.sleep(forTimeInterval:0.005)
        }
        let pendingSafety=try readSafety(laser.frames)
        check(pendingSafety.frame.streamEpoch==mf.streamEpoch && pendingSafety.frame.frameID>mf.frameID,"Pending latest frame safety waited for old main completion")
        check(pendingSafety.frame.capturedAtUptime==pendingCapture,"Pending safety renewed original capture time")
        laser.frames.flushForTesting()
        let pendingOptical=try JSONDecoder().decode(PhysicalLaserFrameBroker.Manifest.self,
            from:Data(contentsOf:laser.frames.directory.appendingPathComponent("latest.json")))
        check(pendingOptical.frame==pendingSafety.frame && pendingOptical.handObstructed==pendingSafety.handObstructed,
              "Pending safety verdict was attached to different pixels")
        try export("pending-main-latest",laser.frames,epoch:laser.frames.streamEpoch)
        if let path=ProcessInfo.processInfo.environment["PHYSICAL_GO_WORKER_FIXTURES"] {
            let destination=URL(fileURLWithPath:path).appendingPathComponent("pending-main-latest")
            try Data(contentsOf:laser.frames.directory.appendingPathComponent("latest.json"))
                .write(to:destination.appendingPathComponent("latest.json"))
            try Data(contentsOf:laser.frames.directory.appendingPathComponent(pendingOptical.imageFile))
                .write(to:destination.appendingPathComponent(pendingOptical.imageFile))
        }
        laser.setPlaySession(.init(source:"ai",session:UUID(),size:19))
        let requestURL=laser.directory.appendingPathComponent("request.json")
        let before=try JSONDecoder().decode(PhysicalLaserGuidance.Request.self,from:Data(contentsOf:requestURL))
        var sawDiscardedCompletion=false
        let completionDeadline=Date().addingTimeInterval(5)
        while !sawDiscardedCompletion && Date()<completionDeadline {
            RunLoop.main.run(until:Date().addingTimeInterval(0.01))
            if let folder=model.diagnostics.folder,let journal=try? String(contentsOf:folder.appendingPathComponent("events.jsonl")) {
                sawDiscardedCompletion=journal.contains("discarded revoked camera analysis")
            }
        }
        check(sawDiscardedCompletion,"Specific revoked main completion never executed/discarded")
        model.diagnostics.stop(reason:"Synthetic completion test finished")
        while !model.diagnostics.canStart && Date()<completionDeadline {RunLoop.main.run(until:Date().addingTimeInterval(0.01))}
        check(model.diagnostics.canStart,"Synthetic diagnostic writer did not close")
        laser.tick()
        let after=try JSONDecoder().decode(PhysicalLaserGuidance.Request.self,from:Data(contentsOf:requestURL))
        check(after.streamEpoch != mf.streamEpoch && before.streamEpoch==after.streamEpoch,"Late completion restored old epoch")
        check(after.reason=="camera_unverified","Late main completion restored camera clearance")
        laser.setEnabled(false)
        print("PASS \(checks) worker safety publication checks")
    }
}
