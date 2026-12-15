import Foundation

@main struct PhysicalGuidanceSafetyJoinTests {
    typealias Coordinator=PhysicalGuidanceCoordinator
    typealias Frame=PhysicalLaserFrameBroker.Frame
    typealias Recovery=PhysicalGuidanceRecovery<String,String,Int>

    final class Fixture {
        let control=Coordinator(producer:UUID(),streamEpoch:UUID(),automatic:true)
        let session=Coordinator.PlaySession(source:"ai",session:UUID(),size:19)
        var now=100.0
        var wall:Double {now+900}
        var driver:Coordinator.DriverStatus?
        var hasFrameAuthority=false

        @discardableResult func send(_ event:Coordinator.Event)->Coordinator.Transition {
            control.reduce(event,input:.init(now:now,wall:wall,driver:driver,streamEpoch:control.streamEpoch,
                frameAuthorityActive:hasFrameAuthority,statusBytes:nil,provenance:nil))
        }
        func target(_ move:Int)->Coordinator.Target {
            .init(source:"ai",session:session.session,moveNumber:move,size:19,row:3,col:4,black:false,decisionReceivedAtUnix:wall)
        }
        func frame(_ id:UInt64,at stamp:Double,epoch:UUID?=nil)->Frame {
            .init(streamEpoch:epoch ?? control.streamEpoch,frameID:id,capturedAtUptime:stamp,
                arrivedAtUptime:stamp,capturedAtUnix:stamp+900,timestampSource:"cameraPresentation",presentationSeconds:stamp)
        }
        func safety(_ frame:Frame,hand:Bool?=false,valid:Bool=true) {
            send(.cameraFrame(frame,hand:hand,valid:valid,now:now,context:"camera/board"))
        }
        func receipt(watermark:UInt64) {
            driver = .init(schemaVersion:1,producer:control.producer,sequence:control.sequence,updatedAtUnix:wall-0.01,
                mode:"hardware",state:"off",laserOn:false,offSinceUnix:999.9,detail:"off",
                evidenceAfter:.init(streamEpoch:control.streamEpoch,frameID:watermark,timestampSource:"cameraPresentation"))
            send(.tick)
        }
        func accepts(_ frame:Frame,diagnosing:Bool=false)->Bool {
            control.acceptsObservation(capturedAt:frame.capturedAtUptime,now:now,requireDarkEvidence:true,
                wall:wall,allowCurrentInvalidFrame:diagnosing)
        }
    }

    static func testOrdinaryTurn(cameraDelay:Bool=false) {
        let f=Fixture()
        f.send(.playSession(f.session))
        f.send(.standby(true))
        f.send(.enabled(true))
        f.safety(f.frame(10,at:f.now))
        var darkSince:Double?
        func status(_ schema:Int,_ state:String) {
            let held=state=="holding", off=state=="off"
            let mark=Coordinator.EvidenceAfter(streamEpoch:f.control.streamEpoch,frameID:1,timestampSource:"cameraPresentation")
            f.driver = .init(schemaVersion:schema,producer:f.control.producer,sequence:f.control.sequence,
                updatedAtUnix:f.wall,mode:"hardware",state:state,laserOn:false,offSinceUnix:off ? f.wall-1:nil,
                detail:state,evidenceAfter:off ? mark:nil,setupId:"setup",capabilities:["darkMotorStandbyV1"],
                playSession:schema==2 ? f.session:nil,cameraContext:"camera/board",streamEpoch:f.control.streamEpoch,
                motorsHeld:held,motorBusPowered:held,beamOffSinceUnix:held ? (darkSince ?? f.wall-1):nil,darkEvidenceAfter:held ? mark:nil,
                thermal:.init(policy:"warm_hold",sampleSequence:1,receivedAtUnix:f.wall,sampleAgeUpperMs:100,
                    baseC:20,tiltC:21,maxBaseC:22,maxTiltC:23,baseTrendCPerMinute:0,tiltTrendCPerMinute:0,
                    unavailableReason:held ? nil:"power_off"))
            f.send(.tick)
        }
        func clear(_ id:UInt64)->Frame {
            f.now+=0.1
            let frame=f.frame(id,at:f.now)
            f.safety(frame)
            return frame
        }
        status(1,"off")
        status(2,"off")
        precondition(f.control.phase.action=="off","No motor startup on human turn")
        f.hasFrameAuthority=true
        f.send(.target(f.target(19)))
        let occupied=clear(11)
        status(2,"off")
        f.send(.suppress("stone_seen_at_target"))
        precondition(f.control.phase.action=="off" && f.accepts(occupied),"Already placed stone needs only dark camera evidence")
        f.send(.target(nil))
        f.send(.target(f.target(21)))
        _=clear(12)
        status(2,"off")
        f.send(.verify(.move,capturedAt:f.now,now:f.now))
        precondition(f.control.phase.action=="standby","Cold start begins only after fresh target check")
        f.send(.suppress("stone_seen_at_target"))
        precondition(f.control.phase.action=="off","Placement cancels unfinished motor preparation")
        status(2,"off")
        f.send(.target(nil))
        f.send(.target(f.target(22)))
        _=clear(12)
        status(2,"off")
        f.send(.verify(.move,capturedAt:f.now,now:f.now))
        precondition(f.control.phase.action=="standby")
        f.now+=0.1
        f.safety(f.frame(13,at:f.now),hand:true)
        precondition(f.control.phase.action=="off")
        _=clear(14)
        precondition(f.control.phase.action=="off","Wait for confirmed OFF even after the hand clears")
        status(2,"off")
        f.send(.target(nil))
        f.send(.target(f.target(23)))
        _=clear(13)
        status(2,"off")
        f.send(.verify(.move,capturedAt:f.now,now:f.now))
        status(2,"holding")
        let prev=clear(14)
        let epoch=f.control.streamEpoch
        f.now+=0.05
        f.send(.target(nil))
        precondition(f.control.streamEpoch==epoch && f.control.phase.action=="standby","Retain dark motors after placement")
        precondition(!f.accepts(prev),"Prior placement frame must expire")
        let human=clear(15)
        precondition(f.accepts(human))
        f.now+=0.05
        f.send(.target(f.target(25)))
        precondition(!f.control.belongsToCurrentTarget(human.capturedAtUptime))
        f.safety(human)
        f.send(.verify(.move,capturedAt:human.capturedAtUptime,now:f.now))
        precondition(f.control.streamEpoch==epoch && f.control.phase.action=="standby" && !f.accepts(human))
        _=clear(16)
        f.send(.verify(.move,capturedAt:f.now,now:f.now))
        precondition(f.control.phase.action=="point","New target needs new evidence")
        let pending=f.control.target
        let oldClear=f.frame(16,at:f.now)
        if cameraDelay {
            f.now+=0.75
            status(2,"holding")
            precondition(f.control.phase == .cameraRecovery(pending!),"Local camera delay should request dark recovery")
        }
        f.now+=0.1
        f.safety(f.frame(17,at:f.now),hand:true)
        let darkPhase:Coordinator.Phase=cameraDelay ? .cameraRecovery(pending!):.standby(retainOnly:true)
        precondition(f.control.phase==darkPhase,"Hand must cut the point or preserve an existing dark camera recovery")
        // Keep the same dark receipt through the clear streak.
        darkSince=f.wall
        status(2,"holding")
        f.send(.verify(.empty,capturedAt:oldClear.capturedAtUptime,now:f.now))
        precondition(f.control.phase.action=="standby","Pre-hand vacancy must not revive guidance")
        for id in 18...20 {
            _=clear(UInt64(id))
            status(2,"holding")
            f.send(.verify(.move,capturedAt:f.now,now:f.now))
            precondition(f.control.phase.action=="standby","Clear hand alone cannot restore the point")
        }
        for id in 21...23 {
            f.now+=0.25
            let empty=f.frame(UInt64(id),at:f.now)
            f.safety(empty)
            status(2,"holding")
            f.send(.verify(.empty,capturedAt:f.now,now:f.now))
            // Retained camera recovery qualifies clear frames separately.
            // Both paths need an exact empty observation to issue the point.
            let firstReturn=cameraDelay ? 22:23
            precondition(f.control.phase.action==(id>=firstReturn ? "point":"standby"),"Post-dark vacancy timing")
        }
        precondition(f.control.target==pending && f.control.streamEpoch==epoch,"Return uses the same pending point and stream")
        f.send(.target(nil))
        precondition(f.control.streamEpoch != epoch,"An active point is never a dark handoff")
    }

    static func main() {
        testOrdinaryTurn()
        testOrdinaryTurn(cameraDelay:true)
        // Processing may take seconds while independent hand/controller checks remain live.
        let producer=UUID(),epoch=UUID()
        let target=PhysicalGuidanceContract.Target(source:"ai",session:UUID(),moveNumber:10,size:19,row:13,col:16,black:false,decisionReceivedAtUnix:999)
        let proof=PhysicalGuidanceContract.OpticalEvidence(policy:"captured_optical_result_v1",producer:producer,requestSequence:7,target:target,
            cameraContext:"camera/board",streamEpoch:epoch,frameID:42,capturedAtUptime:100,arrivedAtUptime:100.1,capturedAtUnix:1000,publishedAtUnix:1000.2,
            expiresAtUptime:105,expiresAtUnix:1005,controllerSession:"ABCDEF01",controllerGeneration:1)
        for age in [1.3,4.999,5.0] {
            precondition(proof.current(now:100+age,wall:1000+age,producer:producer,sequence:7,target:target,context:"camera/board",epoch:epoch,thermal:nil,schema:1))
        }
        for age in [-0.1,5.001] {
            precondition(!proof.current(now:100+age,wall:1000+age,producer:producer,sequence:7,target:target,context:"camera/board",epoch:epoch,thermal:nil,schema:1))
        }
        precondition(!proof.current(now:101.3,wall:1001.3,producer:producer,sequence:8,target:target,context:"camera/board",epoch:epoch,thermal:nil,schema:1))
        precondition(!proof.current(now:101.3,wall:1001.3,producer:producer,sequence:7,target:target,context:"camera/board",epoch:UUID(),thermal:nil,schema:1))
        precondition(!proof.current(now:101.3,wall:1001.3,producer:producer,sequence:7,target:target,context:"camera/board",epoch:epoch,thermal:nil,schema:2))
        // Full recognition inhibits a visible target before asking whether the
        // same clear frame is dark enough to accept placement/capture cleanup.
        for reason in ["stone_seen_at_target", "capture_evidence_changed"] {
            let placement=Fixture()
            placement.send(.target(placement.target(8)))
            for id:UInt64 in [10,11] {
                placement.now=100.5+Double(id-10)*0.1
                let frame=placement.frame(id,at:placement.now-0.05)
                placement.safety(frame)
                placement.send(.suppress(reason))
                placement.receipt(watermark:9)
                guard placement.control.suppressed && placement.accepts(frame) else {
                    print("FAIL: \(reason) erased clear camera evidence needed for dark recognition")
                    exit(1)
                }
                placement.receipt(watermark:id)
                precondition(!placement.accepts(frame),"Suppression must not bypass the OFF watermark")
            }
            placement.now=100.7
            let hand=placement.frame(12,at:100.65)
            placement.safety(hand,hand:true)
            placement.receipt(watermark:9)
            precondition(!placement.accepts(hand) && !placement.accepts(placement.frame(11,at:100.55)),
                "A hand still invalidates current and earlier clear camera evidence")
        }
        let joined=Fixture()
        let a=joined.frame(10,at:100.4),b=joined.frame(11,at:100.5)
        joined.now=100.55
        // A's pending safety check was superseded. Full A supplies its exact
        // clear verdict after B without assigning A as the latest native frame.
        joined.safety(b)
        joined.safety(a)
        joined.receipt(watermark:9)
        precondition(joined.accepts(a) && joined.accepts(b),"Full A must join its own clear verdict behind B")
        precondition(joined.control.diagnosticFrame(capturedAt:a.capturedAtUptime)==a,"Appearance metadata must stay exact")
        joined.receipt(watermark:a.frameID)
        precondition(!joined.accepts(a) && joined.accepts(b),"A must never borrow B's post-dark watermark")

        let invalid=joined.frame(12,at:100.6)
        joined.now=100.65
        joined.safety(invalid,valid:false)
        joined.receipt(watermark:9)
        precondition(joined.accepts(invalid,diagnosing:true),"A current dark frame can diagnose invalid geometry")
        precondition(!joined.accepts(invalid),"The same current frame cannot authorize a game observation")
        precondition(!joined.accepts(a,diagnosing:true),"Historical clear proof cannot cross newer invalidity")
        let hand=joined.frame(13,at:100.7)
        joined.now=100.75
        joined.safety(hand,hand:true)
        joined.receipt(watermark:9)
        precondition(!joined.accepts(hand,diagnosing:true),"Observed hand must fence even a current dark diagnostic frame")

        let hazard=Fixture()
        hazard.send(.target(hazard.target(8)))
        let older=hazard.frame(21,at:100.4),newer=hazard.frame(22,at:100.5)
        hazard.now=100.55
        hazard.safety(newer)
        hazard.safety(older,hand:true)
        precondition(hazard.control.suppressed && !hazard.control.physicalOffCameraReady(now:hazard.now),
            "Late positive hand must inhibit with no rollback to its older frame")
        hazard.safety(newer)
        precondition(!hazard.control.physicalOffCameraReady(now:hazard.now),"Duplicate clear cannot reverse a newly discovered hazard")

        let escalation=Fixture()
        escalation.send(.target(escalation.target(8)))
        let uncertain=escalation.frame(21,at:100.4)
        escalation.now=100.45
        escalation.safety(uncertain,hand:nil,valid:false)
        precondition(!escalation.control.suppressed,"Unknown must not claim a positive hand")
        escalation.safety(uncertain,hand:true)
        precondition(escalation.control.suppressed,"Same-frame positive hand must escalate a prior unknown verdict")

        let scoped=Fixture()
        scoped.send(.enabled(true))
        scoped.safety(scoped.frame(1,at:100))
        scoped.hasFrameAuthority=true
        let oldEpoch=scoped.control.streamEpoch
        scoped.now=100.5
        scoped.send(.target(scoped.target(8)))
        precondition(scoped.control.streamEpoch != oldEpoch,"Target replacement must revoke old capture authority")
        scoped.now=100.7
        scoped.safety(scoped.frame(2,at:100.6,epoch:oldEpoch))
        scoped.safety(scoped.frame(3,at:100.4))
        precondition(!scoped.control.physicalOffCameraReady(now:scoped.now),"Old epoch or pre-scope pixels must not qualify")
        scoped.safety(scoped.frame(4,at:100.6))
        precondition(scoped.control.physicalOffCameraReady(now:scoped.now),"Current frame can requalify after scope change")
        let neededEpoch=scoped.control.streamEpoch
        scoped.send(.playSession(scoped.session))
        precondition(scoped.control.streamEpoch != neededEpoch,"Game replacement must revoke frame authority")

        let manual=Fixture()
        manual.safety(manual.frame(1,at:100))
        precondition(manual.send(.confirmPhysicalOFF(manual.session)).confirmedPhysicalOFF)
        manual.now=100.55
        let review=manual.frame(2,at:100.4)
        manual.safety(review)
        manual.safety(manual.frame(3,at:100.5))
        precondition(manual.control.manualPlacementAuthority(session:manual.session,now:manual.now,
            capturedAt:review.capturedAtUptime)?.frameID==review.frameID,"A manual review must retain its original capture")
        manual.hasFrameAuthority=true
        let manualEpoch=manual.control.streamEpoch
        manual.now=100.6
        manual.send(.target(manual.target(8)))
        precondition(manual.control.streamEpoch==manualEpoch,"A disabled camera-only cue has no publication scope to revoke")
        precondition(manual.control.manualPlacementAuthority(session:manual.session,now:manual.now,
            capturedAt:review.capturedAtUptime)==nil,"The earlier joined review belongs to the prior target")
        manual.now=100.75
        let postTarget=manual.frame(4,at:100.7)
        manual.safety(postTarget)
        precondition(manual.control.manualPlacementAuthority(session:manual.session,now:manual.now,
            capturedAt:postTarget.capturedAtUptime)?.frameID==postTarget.frameID,"A camera-only cue leaves the physical-OFF barrier in force")

        let scope=Recovery.Scope(schema:1,session:"game",context:"camera",epoch:UUID())
        let receipt=Recovery.Receipt(scope:scope,setup:nil,offSince:0.8,watermark:2)
        var recovery=Recovery()
        recovery.reduce(.begin(scope,.init(target:"Q17",owner:"game"),setup:nil,cause:.camera,at:1))
        for stamp in [1.1,1.35,1.6,1.7] {
            recovery.reduce(.observe(.init(scope:scope,target:"Q17",enabled:true,cause:.camera,receipt:receipt,
                clearAt:stamp,frameAdmissible:true,now:stamp+0.01)))
        }
        func verify(_ stamp:Double)->Recovery.Verification {
            .init(enabled:true,hasTarget:true,capturedAt:stamp,clearAt:stamp,healthyOFF:true,
                frameAdmissible:true,now:1.72,allowEarlierQualifiedFrame:true)
        }
        precondition(recovery.reduce(.verify(verify(1.35))) == .none,"A frame before qualification cannot be rescued by a later streak")
        precondition(recovery.reduce(.verify(verify(1.6))) == .recovered(at:1.6,cause:.camera),
            "The exact earlier frame may recover once it completed the same witness streak")
        print("Physical guidance safety join passed")
    }
}
