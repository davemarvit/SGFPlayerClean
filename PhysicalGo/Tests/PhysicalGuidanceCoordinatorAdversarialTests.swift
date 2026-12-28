import Foundation
import Combine

/// Event-order and callback adversaries against the real facade/wire boundary.
/// Every fixture owns temporary files and fake clocks; no app, camera or controller.
/// These assert behavioral invariants, not equivalence to the old implementation.
@main struct PhysicalGuidanceCoordinatorAdversarialTests {
    @MainActor final class Fixture {
        typealias L=PhysicalLaserGuidance
        let directory=FileManager.default.temporaryDirectory.appendingPathComponent("guidance-adversary-"+UUID().uuidString)
        let session=L.PlaySession(source:"ai",session:UUID(),size:19)
        var now=100.0,wall=1000.0,frameID:UInt64=100
        var publications=[L.Request](),cues=[L.Target](),faults=[L.HardFault]()
        var onPublish:((L.Request)->Void)?,onCue:((L.Target)->Void)?,onFault:((L.HardFault)->Void)?
        lazy var laser:L = {
            let l=L(directory:directory,automatic:false,wallTime:{[unowned self] in self.wall},uptime:{[unowned self] in self.now})
            l.onRequestPublished={[unowned self] r in self.publications.append(r);self.onPublish?(r)}
            l.onTargetIndicated={[unowned self] t in self.cues.append(t);self.onCue?(t)}
            l.onHardFault={[unowned self] e in self.faults.append(e);self.onFault?(e)}
            return l
        }()
        func close() {
            onPublish=nil;onCue=nil;onFault=nil
            laser.onRequestPublished=nil;laser.onTargetIndicated=nil;laser.onHardFault=nil
            try? FileManager.default.removeItem(at:directory)
        }
        func target(_ move:Int=14)->L.Target {
            .init(source:"ai",session:session.session,moveNumber:move,size:19,row:move==14 ? 5:6,col:4,black:false,decisionReceivedAtUnix:wall)
        }
        func request()throws->L.Request {
            try JSONDecoder().decode(L.Request.self,from:Data(contentsOf:directory.appendingPathComponent("request.json")))
        }
        func advance(_ dt:Double) {now+=dt;wall+=dt}
        func frame(_ dt:Double=0.1,hand:Bool?=false,valid:Bool=true) {
            advance(dt);frameID+=1
            laser.noteFrame(.init(streamEpoch:laser.frames.streamEpoch,frameID:frameID,capturedAtUptime:now,arrivedAtUptime:now,
                capturedAtUnix:wall,timestampSource:"cameraPresentation",presentationSeconds:now))
            laser.observeCamera(hand:hand,valid:valid,capturedAt:now,now:now,context:"synthetic-board")
        }
        func status(_ state:String="off",sequence:Int?=nil,reason:String?=nil,proofTarget:L.Target?=nil,
                    offSince:Double?=nil,watermark:UInt64=1,tick:Bool=true,thermalAvailable:Bool=true)throws {
            let r=try request(),off=state=="off",holding=state=="holding",lit=["adequate","approaching","refining"].contains(state)
            let epoch=laser.frames.streamEpoch
            let mark=L.EvidenceAfter(streamEpoch:epoch,frameID:watermark,timestampSource:"cameraPresentation")
            var s=L.DriverStatus(schemaVersion:r.schemaVersion,producer:laser.producer,sequence:sequence ?? r.sequence,clockOriginUS:PhysicalBridgeClock.origin,
                updatedAtUnix:wall,mode:"hardware",state:state,laserOn:lit,offSinceUnix:off ? offSince ?? wall-1:nil,
                detail:state,evidenceAfter:off ? mark:nil,setupId:"adversarial-setup",reasonCode:reason,
                requiresNewRevision:state=="fault",illuminationConfirmed:lit,capabilities:["darkMotorStandbyV1","stoneCenteringWiggle","capturedStoneIndication"],
                playSession:r.playSession,cameraContext:r.cameraContext,streamEpoch:r.streamEpoch,
                motorsHeld:holding,motorBusPowered:holding || lit,beamOffSinceUnix:holding ? wall-1:nil,
                darkEvidenceAfter:holding ? mark:nil,
                thermal:.init(policy:"warm_hold",sampleSequence:1,receivedAtUnix:wall,sampleAgeUpperMs:50,
                    baseC:20,tiltC:21,unavailableReason:off ? "power_off":nil))
            if !thermalAvailable {s.thermal=nil}
            s.thermal?.controllerSession="ABCDEF01";s.thermal?.controllerGeneration=1
            if lit,let t=proofTarget ?? r.target,let context=r.cameraContext,let stream=r.streamEpoch {
                s.opticalEvidence = .init(policy:"captured_optical_result_v1",producer:laser.producer,
                    requestSequence:sequence ?? r.sequence,target:t,cameraContext:context,streamEpoch:stream,
                    frameID:frameID,capturedAtUptime:now,arrivedAtUptime:now,capturedAtUnix:wall,publishedAtUnix:wall,
                    expiresAtUptime:now+0.6,expiresAtUnix:wall+0.6,controllerSession:"ABCDEF01",controllerGeneration:1)
            }
            try JSONEncoder().encode(s).write(to:directory.appendingPathComponent("status.json"),options:.atomic)
            if tick {laser.tick()}
        }
        func admit()throws->L.Target {
            laser.setPlaySession(session);laser.setStandbyEnabled(true);laser.setEnabled(true);frame()
            try status();try status();try status("holding")
            let t=target();laser.setTarget(t);frame();try status("holding")
            laser.verifyMoveTarget(capturedAt:now,now:now)
            let r=try request()
            precondition(r.schemaVersion==2 && r.action=="point" && r.target==t,"Adversarial fixture never admitted its starting point")
            return t
        }
        func beginRecovery(nativeFirst:Bool,cold:Bool=false)throws->Int {
            let old=laser.sequence
            if nativeFirst {advance(0.71);try status("adequate",thermalAvailable:!cold)}
            else {try status("fault",reason:"camera_frame_stale")}
            return old
        }
        func recover(_ check:(Bool,String)->Void)throws {
            let boundary=wall-1,mark=frameID
            try status(offSince:boundary,watermark:mark)
            for index in 0..<8 {
                // Heartbeat changes only arrival time: OFF boundary stays fixed.
                advance(0.1);try status(offSince:boundary,watermark:mark,tick:false);frame(0)
                if index<2 {laser.verifyMoveTarget(capturedAt:now,now:now)}
                check(try request().action=="off","Recovery waits for fresh target proof without inserting standby")
            }
            laser.verifyMoveTarget(capturedAt:now,now:now)
        }
    }
    @MainActor static func main()throws {
        var checks=0,failures=[String](),scenarios=0
        func check(_ condition:Bool,_ why:String) {
            checks+=1;if !condition {failures.append(why)}
        }
        let only=CommandLine.arguments.dropFirst().first
        func run(_ group:String,_ body:()throws->Void)throws {
            if only==nil || only==group {scenarios+=1;try body()}
        }

        // Replay the observed O15 ordering from retained trace facts. The
        // compact trace omits full receipt fields, so those and the stale age
        // are deliberately constructed inputs, not claimed historical pixels.
        try run("o15-recorded-order") {
            struct Replay:Decodable {
                struct Event:Decodable {let kind:String;let offsetSeconds:Double}
                struct Target:Decodable {let row:Int,col:Int,size:Int,moveNumber:Int;let black:Bool}
                struct Continuation:Decodable {let freshWitnessCount:Int;let witnessIntervalSeconds:Double}
                let schemaVersion:Int;let events:[Event];let target:Target;let syntheticContinuation:Continuation
            }
            let file=URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
                .appendingPathComponent("Experiments/GuidanceCoordinator/o15-ordering.json")
            let replay=try JSONDecoder().decode(Replay.self,from:Data(contentsOf:file))
            let f=Fixture();defer {f.close()};let target=try f.admit(),old=f.laser.sequence
            check(replay.schemaVersion==1 && target.row==replay.target.row && target.col==replay.target.col && target.size==replay.target.size && target.moveNumber==replay.target.moveNumber && target.black==replay.target.black,"Retained O15 case identifies the same canonical pending move")
            var previousOffset=0.0,revision:Int?,inputCount=0
            for event in replay.events {
                // Observed old standby/arming outputs are counterexamples;
                // never inject those outputs into the new coordinator.
                guard !event.kind.hasPrefix("baseline_") else {continue}
                f.advance(event.offsetSeconds-previousOffset);previousOffset=event.offsetSeconds
                switch event.kind {
                case "native_camera_expiry":
                    // The trace recorded full OFF, with no thermal sample
                    // establishing eligibility to retain the warm hold.
                    f.advance(0.71);try f.status("adequate",thermalAvailable:false);revision=f.laser.sequence
                case "late_host_camera_fault":
                    try f.status("fault",sequence:old,reason:"camera_frame_stale")
                    check(f.laser.sequence==revision,"Recorded old host fault leaves current recovery identity intact")
                case "matching_off_observed":try f.status()
                default:throw NSError(domain:"UnknownO15ReplayEvent",code:1)
                }
                inputCount+=1
                check(try f.request().action=="off" && f.laser.recoveringCamera,"Retained O15 ordering stays in shared targetful recovery")
            }
            check(inputCount==3,"Replay consumed all three observed external causes")
            let boundary=f.wall-1,mark=f.frameID
            for _ in 0..<replay.syntheticContinuation.freshWitnessCount {
                f.advance(replay.syntheticContinuation.witnessIntervalSeconds)
                try f.status(offSince:boundary,watermark:mark,tick:false);f.frame(0)
                check(try f.request().action=="off","Synthetic post-trace witnesses cannot insert standby")
            }
            f.laser.verifyMoveTarget(capturedAt:f.now,now:f.now)
            check(try f.request().action=="point" && f.laser.target==target,"Recorded prefix plus explicit synthetic witnesses resumes O15 directly")
        }

        // A camera expiry without a qualified thermal sample must converge on
        // full OFF, fresh witnesses, and the original target in either ordering.
        // Dedicated warm-camera tests supply the separate retained-hold proof.
        for nativeFirst in [false,true] {
            for duplicateAfterOFF in [false,true] {
                try run("ordering") {
                    let f=Fixture();defer {f.close()};let t=try f.admit()
                    let old=try f.beginRecovery(nativeFirst:nativeFirst,cold:true),revision=f.laser.sequence
                    check(try f.laser.recoveringCamera && f.request().action=="off","Both timeout reporters classify recovery")
                    if duplicateAfterOFF {try f.status()}
                    for _ in 0..<3 {try f.status("fault",sequence:old,reason:"camera_frame_stale")}
                    check(f.laser.sequence==revision,"Duplicate old faults cannot churn the recovery revision")
                    f.frame();f.laser.verifyMoveTarget(capturedAt:f.now,now:f.now)
                    check(try f.request().action=="off","Fresh pixels plus stale receipt cannot rearm")
                    try f.recover(check)
                    check(try f.request().action=="point" && f.laser.target==t && !f.laser.recoveringCamera,"Valid fresh evidence eventually resumes exact pending target")
                    check(f.faults.isEmpty,"Recoverable timing fault must not become game hard fault")
                }
            }
        }

        // Cancellation is an intent change, not another transient observation.
        // Deliver the old successful point result after each cancellation.
        for cancellation in ["disable","pause","clear-target","replace-target","new-stream"] {
            try run("cancellation") {
                let f=Fixture();defer {f.close()};let oldTarget=try f.admit()
                let oldRevision=try f.beginRecovery(nativeFirst:true),newTarget=f.target(15)
                switch cancellation {
                case "disable":f.laser.setEnabled(false)
                case "pause":f.laser.setTarget(nil);f.laser.setPlaySession(nil)
                case "clear-target":f.laser.setTarget(nil)
                case "replace-target":f.laser.setTarget(newTarget)
                default:f.laser.cameraStreamChanged()
                }
                let cancelRevision=f.laser.sequence
                try f.status("adequate",sequence:oldRevision,proofTarget:oldTarget)
                check(try f.request().action != "point","Late old adequate cannot resurrect cancelled operation: \(cancellation)")
                check(f.cues.isEmpty,"Cancelled operation cannot announce a late cue: \(cancellation)")
                check(f.laser.sequence>=cancelRevision,"Late receipts never rewind request identity")
                if cancellation=="replace-target" {
                    try f.recover(check)
                    check(try f.request().action=="point" && f.request().target==newTarget,"Replacement needs its own recovery proof and eventually proceeds")
                } else {
                    for _ in 0..<4 {f.frame();try f.status();f.laser.verifyMoveTarget(capturedAt:f.now,now:f.now)}
                    check(try f.request().action != "point","Unrelated fresh evidence cannot undo cancellation: \(cancellation)")
                }
            }
        }

        // New architectural guarantee: callbacks run after committed state and
        // enqueue follow-up transitions. A callback cannot recursively publish
        // requests or let the interrupted outer tick overwrite its successor.
        for operation in ["disable","pause","retarget"] {
            try run("cue-reentry") {
                let f=Fixture();defer {f.close()};let first=try f.admit(),next=f.target(15)
                let start=f.publications.count
                var committedDuringCallback=false
                f.onCue={_ in
                    let before=f.laser.sequence
                    switch operation {
                    case "disable":f.laser.setEnabled(false)
                    case "pause":f.laser.setTarget(nil);f.laser.setPlaySession(nil)
                    default:f.laser.setTarget(next)
                    }
                    committedDuringCallback = f.laser.sequence==before
                }
                try f.status("adequate")
                f.onCue=nil
                check(committedDuringCallback,"Callback queues \(operation) without mutating the committed transition")
                check(f.cues.map(\.id)==[first.id],"Optical confirmation emits exactly one cue before \(operation)")
                check(try f.request().action != "point","Callback \(operation) is drained before returning, without target permission")
                let tail=Array(f.publications.dropFirst(start))
                if let off=tail.firstIndex(where:{$0.action != "point"}) {
                    check(!tail.dropFirst(off+1).contains(where:{$0.action=="point"}),"No old point publication after callback revocation: \(operation)")
                } else {check(false,"Callback must publish its revocation effect: \(operation)")}
                check(f.laser.target==(operation=="retarget" ? next:operation=="pause" ? nil:first),"Callback preserves desired target identity")
            }
        }
        try run("publication-reentry") {
            let f=Fixture();defer {f.close()};_ = try f.admit()
            var depth=0,maxDepth=0,fired=false
            f.onPublish={r in
                depth+=1;maxDepth=max(maxDepth,depth);defer {depth-=1}
                if !fired && r.action=="point" {
                    fired=true;f.laser.setEnabled(false);f.laser.tick()
                }
            }
            f.laser.tick();f.onPublish=nil
            check(fired,"Reentrant publication scenario actually reached the callback")
            check(maxDepth==1,"Request effects never recursively enter another publication callback")
            check(try f.request().action=="off" && !f.laser.enabled,"Queued disable drains to OFF before outer tick returns")
        }
        try run("fault-reentry") {
            let f=Fixture();defer {f.close()};_ = try f.admit()
            f.onFault={_ in f.laser.setTarget(f.target(15));f.laser.setEnabled(false)}
            let firstFaultPublication=f.publications.count
            try f.status("fault",reason:"controller_fault");f.onFault=nil
            check(!f.publications.dropFirst(firstFaultPublication).contains(where:{$0.action=="point"}),"Hard-fault callback cannot leak a point effect after fault revocation")
            for _ in 0..<4 {f.frame();try f.status()}
            check(f.faults.count==1,"Hard-fault callback remains once-only through nested intent changes")
            check(try f.request().action=="off" && f.laser.gameFaultNeedsRecheck && f.laser.controllerResetRequired,"Fresh evidence and callback retarget cannot erase hard fault")
        }
        try run("ui-publication-reentry") {
            let f=Fixture();defer {f.close()}
            var fired=false
            let subscription=f.laser.$enabled.dropFirst().sink {value in
                if value && !fired {fired=true;f.laser.setEnabled(false)}
            }
            defer {subscription.cancel()}
            f.laser.setEnabled(true)
            check(fired,"Published enabled state really invoked the reentrant UI observer")
            check(try !f.laser.enabled && f.request().action=="off","UI publication cannot overwrite its queued disable intent")
        }
        try run("interrupted-cue-delivery") {
            let f=Fixture();defer {f.close()};let first=try f.admit()
            var interrupted=false
            let subscription=f.laser.$message.dropFirst().sink {message in
                if message.contains("adequate") && !interrupted {
                    interrupted=true;f.laser.suppress("hand_entered_board")
                }
            }
            try f.status("adequate");subscription.cancel()
            check(interrupted,"UI observer actually interrupted before pending accepted-cue delivery")
            check(f.cues.isEmpty,"An authority change queued by UI publication cancels the undelivered cue")
            f.laser.setTarget(nil);_ = try f.admit();try f.status("adequate")
            check(f.cues.map(\.id)==[first.id],"Cancelled cue is not marked delivered; same move gets one cue after valid retry")
            try f.status("adequate")
            check(f.cues.map(\.id)==[first.id],"Delivered retry cue is then deduplicated")
        }
        try run("shutdown-optical-flush") {
            let f=Fixture();defer {f.close()};_ = try f.admit()
            f.laser.setEnabled(false)
            let boundary=f.wall,mark=f.frameID
            try f.status(offSince:boundary,watermark:mark)
            try f.status(offSince:boundary,watermark:mark) // current legacy OFF after schema2 close
            check(!f.laser.acceptsObservation(capturedAt:f.now,now:f.now),"Full OFF does not erase optical contamination of the current frame")
            f.frame(0.1)
            check(!f.laser.acceptsObservation(capturedAt:f.now,now:f.now),"New frame before optical flush remains inadmissible after shutdown")
            f.frame(0.21)
            check(f.laser.acceptsObservation(capturedAt:f.now,now:f.now),"Fresh matching frame after actual OFF flush admits recognition")
            check(!f.laser.mayHaveMotorSession,"Verified shutdown and flushed observation release possible motor session")
        }
        try run("settled-disabled-no-io") {
            let f=Fixture();defer {f.close()}
            f.laser.prepareAlignment(session:f.session.session,moveNumber:1,size:19)
            f.laser.setEnabled(true);f.frame();f.laser.clearAlignmentPreparation()
            check(try f.request().action=="off","Thinking-only setup has never authorized light")
            try FileManager.default.removeItem(at:f.directory)
            f.laser.setEnabled(false);f.laser.setTarget(f.target());f.laser.tick()
            check(!FileManager.default.fileExists(atPath:f.directory.path),"Previously published dark-only bridge stays idle after disabling")
            check(f.laser.lifecyclePhase == .disabled,"Idle cancellation commits disabled phase even without IO")
        }
        try run("explicit-enable-status-acquisition") {
            let f=Fixture();defer {f.close()}
            let status=Fixture.L.DriverStatus(schemaVersion:1,producer:f.laser.producer,sequence:1,clockOriginUS:PhysicalBridgeClock.origin,
                updatedAtUnix:f.wall,mode:"simulation",state:"off",laserOn:false,offSinceUnix:f.wall-1,
                detail:"PRE-ENABLE-STATUS")
            try FileManager.default.createDirectory(at:f.directory,withIntermediateDirectories:true)
            try JSONEncoder().encode(status).write(to:f.directory.appendingPathComponent("status.json"))
            f.laser.setEnabled(true)
            check(f.laser.message.contains("PRE-ENABLE-STATUS"),"Explicit enable acquires status despite prior disabled state")
            check(try f.request().action=="off","Status acquisition alone never authorizes light")
        }
        try run("manual-off-epoch") {
            let f=Fixture();defer {f.close()}
            f.laser.restoreGameFaultRequirement("controller_fault");f.frame()
            check(f.laser.confirmPhysicalLaserOff(session:f.session),"Disabled manual-off fixture records explicit user confirmation")
            f.frame(0.1)
            check(!f.laser.acceptsObservation(capturedAt:f.now,now:f.now),"Manual confirmation still requires post-switch optical flush")
            f.frame(0.21)
            check(f.laser.acceptsObservation(capturedAt:f.now,now:f.now),"Fresh flushed manual-off frame can support camera-only play")
            f.laser.cameraStreamChanged();f.frame(0.1)
            check(!f.laser.acceptsObservation(capturedAt:f.now,now:f.now),"New stream cannot borrow previous epoch's manual darkness proof")
            f.frame(0.21)
            check(f.laser.acceptsObservation(capturedAt:f.now,now:f.now),"Disabled confirmation earns a fresh new-stream proof without driver")
            check(f.laser.gameFaultNeedsRecheck && f.laser.controllerResetRequired,"Camera-only manual proof does not reset hardware fault latches")
        }
        try run("cue-identity") {
            let f=Fixture();defer {f.close()};let first=try f.admit()
            try f.status("approaching");try f.status("refining")
            check(f.cues.isEmpty,"Acquisition and refinement do not announce settled target")
            try f.status("adequate");try f.status("adequate")
            check(f.cues.map(\.id)==[first.id],"Repeated confirmation announces once")
            _ = try f.beginRecovery(nativeFirst:false);try f.recover(check);try f.status("adequate")
            check(f.cues.map(\.id)==[first.id],"Recovery of same move never repeats its accepted cue")
        }
        if !failures.isEmpty {
            for failure in failures {FileHandle.standardError.write(Data("FAIL: \(failure)\n".utf8))}
            throw NSError(domain:"GuidanceCoordinatorAdversarialTests",code:1,userInfo:[NSLocalizedDescriptionKey:"\(failures.count) failures / \(checks) checks in \(scenarios) scenarios"])
        }
        print("PASS \(checks) guidance coordinator adversarial checks in \(scenarios) scenarios; no devices")
    }
}
