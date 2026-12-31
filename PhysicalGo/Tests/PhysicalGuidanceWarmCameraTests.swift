import Foundation

/// Drives the production coordinator via its normal synchronous events and
/// serializes the resulting host requests. No camera, process or broker runs.
@main struct PhysicalGuidanceWarmCameraTests {
    typealias C=PhysicalGuidanceCoordinator
    typealias R=C.Request

    final class Rig {
        let coordinator=C(producer:UUID(),streamEpoch:UUID(),automatic:false)
        let session:C.PlaySession
        let context="warm-camera"
        let setup="commissioned"
        let target:C.Target
        var now=100.0
        var wall:Double {1796338960.0+(now-100)}
        var status:C.DriverStatus?
        var frameID:UInt64=10
        var request:R!
        var tracing=false
        var stages=[[String:String]]()
        var liveFrames=false
        private(set) var effects=[C.Effect]()

        init(centering:Bool=false,capture:Bool=false,source:String="ai") throws {
            session = .init(source:source,session:UUID(),size:19)
            target = .init(source:session.source,session:session.session,moveNumber:6,size:19,
                           row:centering ? 0:2,col:centering ? 0:16,black:false,
                           decisionReceivedAtUnix:1796338957.703370,
                           purpose:centering ? "centering":capture ? "capture":nil,stoneCenter:centering ? .init(x:0.1,y:-0.0):nil)
            send(.playSession(session))
            send(.standby(true))
            send(.enabled(true))
            camera()
            try deliver("off")
            try deliver("off")
            try deliver("holding")
            send(.target(target))
            camera()
            try deliver("holding")
            verify(now)
            precondition(request.action=="point" && request.schemaVersion==2,"Fixture must first earn schema-2 point")
        }

        @discardableResult func send(_ event:C.Event,wake:String?=nil) -> R? {
            let result=coordinator.reduce(event,input:.init(now:now,wall:wall,driver:status,
                streamEpoch:coordinator.streamEpoch,frameAuthorityActive:liveFrames,statusBytes:nil,provenance:nil,tracing:tracing),wakeStage:wake)
            effects=result.effects
            for effect in effects {
                if case let .trace(name,fields,metrics)=effect,name=="guidance_recovery_stage" {
                    stages.append(fields)
                    if ProcessInfo.processInfo.environment["PHYSICAL_GO_PRINT_RECOVERY"]=="1" {
                        let entry:[String:Any]=["event":name,"fields":fields,"metrics":metrics]
                        print("RECOVERY",String(decoding:try! JSONSerialization.data(withJSONObject:entry,options:.sortedKeys),as:UTF8.self))
                    }
                }
            }
            for effect in effects {
                if case let .publish(value)=effect {request=value;return value}
            }
            return nil
        }

        func driver(_ state:String,reason:String?=nil,offSince:Double?=nil,
                    watermark:UInt64=1,setup:String?=nil,sequence:Int?=nil,statusAge:Double=0,litApproach:Bool=false) throws -> C.DriverStatus {
            let held=state=="holding",off=state=="off",lit=state=="adequate",transitioning=state=="transitioning"
            let mark=C.EvidenceAfter(streamEpoch:coordinator.streamEpoch,frameID:watermark,timestampSource:"cameraPresentation")
            let updatedAt=wall-statusAge
            let value=C.DriverStatus(schemaVersion:request.schemaVersion,producer:coordinator.producer,
                sequence:sequence ?? request.sequence,updatedAtUnix:updatedAt,mode:"hardware",state:state,
                laserOn:lit || litApproach || transitioning,offSinceUnix:off ? wall-1:nil,detail:"Offline host status",
                evidenceAfter:off ? mark:nil,setupId:setup ?? self.setup,reasonCode:reason,requiresNewRevision:false,
                illuminationConfirmed:lit || litApproach,capabilities:["darkMotorStandbyV1","stoneCenteringWiggle","capturedStoneIndication"],
                playSession:request.playSession,cameraContext:request.cameraContext,streamEpoch:request.streamEpoch,
                motorsHeld:held ? true:off ? false:nil,motorBusPowered:!off,
                beamOffSinceUnix:held ? offSince ?? wall-1:nil,darkEvidenceAfter:held ? mark:nil,
                thermal:.init(policy:"warm_hold",sampleSequence:1,receivedAtUnix:updatedAt,sampleAgeUpperMs:0,
                              baseC:23,tiltC:24,unavailableReason:off ? "power_off":nil,
                              controllerSession:"ABCDEF01",controllerGeneration:1,controllerEpoch:3))
            return try JSONDecoder().decode(C.DriverStatus.self,from:JSONEncoder().encode(value))
        }

        func deliver(_ state:String,reason:String?=nil,offSince:Double?=nil,watermark:UInt64=1,
                     setup:String?=nil,sequence:Int?=nil) throws {
            status=try driver(state,reason:reason,offSince:offSince,watermark:watermark,setup:setup,sequence:sequence)
            send(.tick)
        }

        @discardableResult func camera(hand:Bool?=false,valid:Bool=true,id:UInt64?=nil) -> Double {
            frameID+=1
            let capturedAt=now
            send(.frame(.init(streamEpoch:coordinator.streamEpoch,frameID:id ?? frameID,
                capturedAtUptime:capturedAt,arrivedAtUptime:now,capturedAtUnix:wall,
                timestampSource:"cameraPresentation",presentationSeconds:capturedAt)))
            send(.camera(hand:hand,valid:valid,capturedAt:capturedAt,now:now,context:context))
            return capturedAt
        }

        @discardableResult func exposure(_ id:UInt64,age:Double=0,hand:Bool?=false,valid:Bool=true,
            vision:CameraAnalysisPipeline.VisionRecovery = .unavailable)->Double {
            let stamp=now-age
            send(.cameraFrame(.init(streamEpoch:coordinator.streamEpoch,frameID:id,
                capturedAtUptime:stamp,arrivedAtUptime:now,capturedAtUnix:wall-age,
                timestampSource:"cameraPresentation",presentationSeconds:stamp),
                hand:hand,valid:valid,now:now,context:context,vision:vision))
            return stamp
        }

        func verifiedCue(bound:((inout C.DriverStatus)->Void)?=nil) throws {
            var lit=try driver("adequate")
            lit.opticalEvidence = .init(policy:"captured_optical_result_v1",producer:coordinator.producer,
                requestSequence:request.sequence,target:target,cameraContext:context,streamEpoch:coordinator.streamEpoch,
                frameID:frameID,capturedAtUptime:now,arrivedAtUptime:now,capturedAtUnix:wall,
                publishedAtUnix:wall,expiresAtUptime:now+1,expiresAtUnix:wall+1,
                controllerSession:"ABCDEF01",controllerGeneration:1)
            bound?(&lit)
            status=lit;send(.tick)
        }

        @discardableResult func verify(_ capture:Double,asOf:Double?=nil) -> R? {
            send(.verify(target.purpose=="centering" ? .centering:target.purpose=="capture" ? .capture:.move,capturedAt:capture,now:asOf ?? now))
        }

        func interrupt(_ entry:String) throws -> (point:R,standby:R,began:Double) {
            let point=request!
            now+=entry=="native" ? 0.71:0.61
            let state=entry=="native" ? "adequate":entry
            try deliver(state,reason:entry=="native" ? nil:"camera_frame_stale")
            return (point,request,now)
        }
    }

    static func main() throws {
        var checks=0
        let encoder=JSONEncoder()
        func check(_ ok:Bool,_ message:String) {precondition(ok,message);checks+=1}
        // A late classification during lit approach is followed quickly by
        // a clear camera frame. Only the matched controller can finish OFF.
        do {
            let rig=try Rig()
            let moving=try rig.driver("approaching",litApproach:true)
            rig.status=moving
            rig.send(.tick)
            rig.now+=0.054
            rig.exposure(190,hand:nil)
            let cancellation=rig.request!
            check(cancellation.action=="off" && cancellation.reason=="camera_unverified","Aiming camera cancellation")
            rig.now+=0.076
            rig.status=try rig.driver("transitioning",reason:"camera_frame_stale")
            rig.exposure(191)
            check(rig.request.action=="off" && rig.request.sequence==cancellation.sequence &&
                  rig.request.reason==cancellation.reason,"Pending OFF cannot be replaced by clear view")
            rig.now+=0.020
            try rig.deliver("off")
            rig.exposure(192)
            rig.verify(rig.now)
            check(rig.request.action=="standby" && rig.request.sequence>cancellation.sequence,
                  "New standby only after matched OFF and vacancy")
        }
        // Alarm and counterevidence travel on one frame. Assert the actual
        // published action and command identity, not just a classifier label.
        for mode in ["primary","supplemental","hand","invalid","persistent","reach","near","differentFrame","missing","displaced","expired","manual","fault","loss","remote","remoteLate","remoteMissing","remoteForeign","remoteWrong","remoteHand","remoteInvalid"] {
            let rig=try Rig(),point=rig.request!,c=rig.coordinator
            rig.tracing=true
            try rig.verifiedCue { d in
                d.capabilities?.append("lightExpiryV1")
                d.lightWindow = .init(publishedAtUptime:rig.now,expiresAtUptime:rig.now+0.240,
                                      expiresAtUnix:rig.wall+0.240)
            }
            let proof=c.dotProof
            rig.now+=["expired","remoteLate"].contains(mode) ? 0.241:0.020
            let f=PhysicalLaserFrameBroker.Frame(streamEpoch:c.streamEpoch,frameID:1001,
                capturedAtUptime:rig.now,arrivedAtUptime:rig.now,capturedAtUnix:rig.wall,
                timestampSource:"cameraPresentation",presentationSeconds:rig.now)
            let reach=["reach","near","differentFrame","missing","displaced"].contains(mode)
            var dot:C.StationaryDot?
            let remote=mode.hasPrefix("remote")
            if remote,mode != "remoteMissing",let proof {
                dot = .init(sequence:point.sequence,referenceFrame:mode=="remoteForeign" ? 0:proof.id,referenceUptime:proof.capturedAt)
            }
            if reach,let proof {
                dot = .init(sequence:point.sequence,referenceFrame:proof.id,referenceUptime:proof.capturedAt)
                if mode != "missing" {
                    dot?.measurement = .init(frameID:mode=="differentFrame" ? 999:f.frameID,
                        capturedAtUptime:f.capturedAtUptime,offsetCells:0.03,
                        shiftCells:mode=="displaced" ? 0.04:0.01,clearanceCells:mode=="near" ? 1.9:3)
                }
            }
            let proposal=CameraAnalysisPipeline.DarkProposal(sequence:point.sequence,frame:f,
                cause:remote || mode=="loss" ? "loss":"contour",
                finding:remote ? .remoteStructureIntact:reach ? .measuredReachRequired:["persistent","loss"].contains(mode) ? .unresolved:.noStructuralChange,
                target:mode=="remoteWrong" ? nil:rig.target)
            if mode=="manual" {rig.send(.enabled(false))}
            else {
                if mode=="fault" {rig.status=try rig.driver("fault",reason:"controller_fault")}
                rig.send(.cameraFrame(f,hand:reach || ["hand","remoteHand"].contains(mode),valid:!["invalid","remoteInvalid","loss"].contains(mode),now:rig.now,
                    context:rig.context,stationaryDot:dot,primary:mode != "supplemental",proposal:proposal))
            }
            let decisions=rig.effects.compactMap { effect -> [String:String]? in
                if case let .trace(name,fields,_)=effect,name=="dark_command_review" {return fields}
                return nil
            }
            check(decisions.count==1,"Require exactly one decision for "+mode)
            if mode != "manual" {
                check(decisions.first?["stage"]=="before_recovery" && decisions.first?["sequence"]==String(point.sequence),"Review original command "+mode)
                let trace=rig.effects.compactMap { effect -> String? in
                    if case let .trace(name,_,_)=effect {return name}
                    return nil
                }
                if let recovery=trace.firstIndex(of:"camera_recovery_admission") {
                    check(trace.firstIndex(of:"dark_command_review")!<recovery,"Review before recovery "+mode)
                }
            }
            if ["primary","supplemental","reach","remote"].contains(mode) {
                check(decisions.first?["decision"]=="rejected_unsupported" &&
                      decisions.first?["requested"]=="standby","Trace veto "+mode)
                check(c.localCueEligible && rig.request.action=="point" && rig.request.target==point.target &&
                      rig.request.sequence==point.sequence && c.dotProof==proof,"Preserve only the current point "+mode)
                let off=C.DarkReview(proposed:.waitingForOFF("scene_change"),authorized:.aiming(rig.target),proposal:proposal)
                check(off.resolve{true}.phase.action=="point" && off.resolve{false}.phase.action=="off","Review full OFF")
            } else {
                check(!c.localCueEligible && rig.request.action != "point" && rig.request.sequence>point.sequence,
                      "Independent stop required "+mode)
                check(decisions.first?["decision"] != "rejected_unsupported","Never veto "+mode)
            }
        }
        do {
            let rig=try Rig()
            try rig.verifiedCue { d in
                d.capabilities?.append("lightExpiryV1")
                d.lightWindow = .init(publishedAtUptime:rig.now,expiresAtUptime:rig.now+0.240,
                                      expiresAtUnix:rig.wall+0.240)
            }
            let c=rig.coordinator,proof=c.dotProof!,seq=c.sequence
            let dot=C.StationaryDot(sequence:seq,referenceFrame:proof.id,referenceUptime:proof.capturedAt)
            func sample(_ id:UInt64)->PhysicalLaserFrameBroker.Frame {
                .init(streamEpoch:c.streamEpoch,frameID:id,capturedAtUptime:rig.now,arrivedAtUptime:rig.now,
                      capturedAtUnix:rig.wall,timestampSource:"cameraPresentation",presentationSeconds:rig.now)
            }
            rig.now+=0.020
            let first=sample(1001)
            rig.exposure(1001)
            rig.now+=0.070
            let next=sample(1002)
            func wait(_ ref:C.StationaryDot)->Bool {
                c.admitVisionWait(first,frame:next,dot:ref,now:rig.now,wall:rig.wall)
            }
            check(!wait(.init(sequence:seq,referenceFrame:0,referenceUptime:proof.capturedAt)),"Foreign dot")
            check(c.acceptsSurfaceHold(next,dot:dot,now:rig.now,wall:rig.wall),"Lost surface and dot")
            check(!c.acceptsSurfaceHold(first,dot:dot,now:rig.now,wall:rig.wall),"Duplicate frame")
            check(!c.acceptsSurfaceHold(next,dot:dot,now:rig.now+0.3,wall:rig.wall+0.3),"Expired grant")
            check(!c.acceptsSurfaceHold(next,dot:.init(sequence:seq+1,referenceFrame:proof.id,
                  referenceUptime:proof.capturedAt),now:rig.now,wall:rig.wall),"Wrong sequence")
            check(wait(dot),"Established hold could not await fresh Vision")
            check(!wait(dot) && c.sequence==seq && c.dotProof==proof,"Repeated wait or changed optical authority")
            rig.now+=0.020
            rig.exposure(1003,hand:nil)
            check(!c.localCueEligible && !wait(dot),"Repeated unknown must stop")
            check(!c.acceptsSurfaceHold(sample(1004),dot:dot,now:rig.now,wall:rig.wall),"Dark renewal")
        }
        // 430c crossed the positive-report cutoff during the camera event.
        // Exercise both that crossing and later arrivals after a status tick.
        for mode in ["cross","late","last","past","legacy","retired","thermal","controller","covered","oversized",
                     "wall","monotonic","hand","unknown","geometry","wrong frame","foreign","dark","fault"] {
            let rig=try Rig()
            let start=rig.now,unix=rig.wall
            try rig.verifiedCue { status in
                status.capabilities?.append("lightExpiryV1")
                status.lightWindow = .init(publishedAtUptime:start,expiresAtUptime:start+0.240,expiresAtUnix:unix+0.240)
                if mode != "legacy" {
                    status.stationaryEvidenceUntil = .init(uptime:start+(mode=="oversized" ? 0.36:0.332),unix:unix+0.339)
                }
            }
            let c=rig.coordinator,seq=c.sequence,epoch=c.streamEpoch
            let source=c.dotProof,original=rig.status!
            check(c.localCueEligible && source != nil,"Missing original proof")
            check((c.poseSchedulingCutoff != nil)==(mode != "legacy" && mode != "oversized"),
                  "Stationary scheduling needs a valid paired cutoff " + mode)
            rig.now=start+(mode=="past" ? 0.333:mode=="last" ? 0.331:0.24060670821927488)
            let capture=start+0.1860004166373983
            let frame=PhysicalLaserFrameBroker.Frame(streamEpoch:epoch,frameID:10285,
                capturedAtUptime:capture,arrivedAtUptime:capture+0.010,capturedAtUnix:unix+(capture-start),
                timestampSource:"cameraPresentation",presentationSeconds:capture)
            if mode != "cross" {
                var pending=try rig.driver("adequate")
                pending.capabilities?.append("lightExpiryV1")
                pending.illuminationConfirmed=false
                if mode=="thermal" {pending.thermal?.baseC=60}
                if mode=="controller" {pending.thermal?.controllerGeneration=2}
                if mode=="fault" {pending.reasonCode="laser_transport_fault"}
                if mode=="retired" {pending.requiresNewRevision=true}
                rig.status=mode=="dark" ? try rig.driver("holding"):pending
                rig.send(.tick)
            }
            func accepts(_ applied:Bool)->Bool {
                c.acceptsRenewalSample(frame,sequence:mode=="foreign" ? seq+1:seq,
                    context:rig.context,now:mode=="monotonic" ? start+0.34:rig.now,
                    wall:mode=="wall" ? unix+0.34:rig.wall,applied:applied)
            }
            let eligible=["cross","late","last"].contains(mode)
            if eligible {check(accepts(false),"Expected comparison before application: "+mode)}
            if mode=="covered" {
                rig.send(.dotChanged(.init(scope:c.dotScope!,proof:source!,frame:frame,
                    scores:.init(local:84,broad:4,noise:3))))
                check(rig.request.action != "point","Independent optical veto during the gap")
            } else if mode != "wrong frame" {
                rig.send(.cameraFrame(frame,hand:mode=="unknown" ? nil:mode=="hand",
                    valid:mode != "geometry",now:rig.now,context:rig.context,primary:false))
            }
            check(!c.localCueEligible && c.dotProof==nil,"Gap created an indication: "+mode)
            check(accepts(true)==eligible,"Wrong evidence decision: "+mode)
            if eligible {
                check(c.comparisonProof==source && c.sequence==seq,"Reference replaced")
                check(!accepts(false),"Duplicate observation")
                let reference=PhysicalLaserFrameBroker.StationaryDot(sequence:seq,
                    referenceFrame:source!.id,referenceUptime:source!.capturedAt)
                let packet=PhysicalLaserFrameBroker.SafetyManifest(schemaVersion:2,kind:"cameraSafety",
                    frame:frame,publishedAtUnix:rig.wall,width:100,height:100,cameraID:"simulated-camera",
                    cameraContext:rig.context,referenceCalibration:nil,currentCalibration:nil,
                    handObstructed:false,alignmentValid:true,producer:c.producer,
                    stationaryCueSequence:seq,renewalReference:reference)
                let raw=try encoder.encode(packet)
                let decoded=try JSONDecoder().decode(PhysicalLaserFrameBroker.SafetyManifest.self,from:raw)
                check(decoded.renewalReference==reference && decoded.stationaryDot==nil,"Distinct reference")
                if mode=="cross",ProcessInfo.processInfo.environment["PHYSICAL_GO_PRINT_RECOVERY"]=="1" {
                    print("SAMPLE",String(decoding:raw,as:UTF8.self))
                }
                rig.now+=0.001
                var renewed=try rig.driver("adequate")
                renewed.opticalEvidence=original.opticalEvidence
                renewed.capabilities?.append("lightExpiryV1")
                renewed.lightWindow = .init(publishedAtUptime:rig.now,expiresAtUptime:capture+0.240,
                    expiresAtUnix:frame.capturedAtUnix+0.240)
                renewed.stationaryEvidenceUntil = .init(uptime:capture+0.332,unix:frame.capturedAtUnix+0.339)
                rig.status=try JSONDecoder().decode(C.DriverStatus.self,from:encoder.encode(renewed))
                rig.send(.tick)
                check(c.localCueEligible && c.sequence==seq && c.dotProof==source,
                    "New confirmed status did not restore the original cue")
            }
        }
        func json(_ r:R) throws -> [String:Any] {
            try JSONSerialization.jsonObject(with:encoder.encode(r)) as! [String:Any]
        }
        do {
            let grid=BoardCalibration(size:19,corners:[.init(x:0.25,y:0.15),.init(x:0.75,y:0.15),
                .init(x:0.75,y:0.80),.init(x:0.25,y:0.80)])!
            var result=CameraAnalysisPipeline.CameraSafety(aligned:grid,handObstructed:nil,
                exposureFailure:false,lightingBlocked:false,lightweightHeartbeat:true,
                heartbeatDetail:"stationary_scene",poseUnavailable:.poseTimeout,usedDirectSamples:true)
            check(result.visionRecovery == .timeout,"Typed delay on a verified stationary scene")
            result.poseUnavailable = .poseSlotBusy
            check(result.visionRecovery == .timeout,"Busy pose slot")
            result.poseUnavailable = .poseFailed
            check(result.visionRecovery == .unavailable,"Failed pose is not a delay")
            result.poseUnavailable = .poseTimeout;result.possibleBoardShift=true
            check(result.visionRecovery == .unavailable,"Movement excludes the timeout path")
            result.possibleBoardShift=false;result.poseUnavailable=nil
            result.detectedHands=0;result.poseReliable=true;result.buildingReference=true
            check(result.visionRecovery == .buildingReference,"An incomplete outline cannot clear")
            var clear=CameraAnalysisPipeline.CameraSafety(aligned:grid,handObstructed:false,
                exposureFailure:false,lightingBlocked:false,detectedHands:0,poseReliable:true)
            check(clear.visionRecovery == .clear,"Reliable pose and clear outline")
            clear.detectedHands=1
            check(clear.visionRecovery == .unavailable,"A detected hand excludes fast return")
            clear.detectedHands=0;clear.poseReliable=false
            check(clear.visionRecovery == .unavailable,"An unreliable pose is insufficient")
        }
        // A sparse appearance dispute with independent clear hand evidence
        // still goes dark. Reacquire only on the same retained placement.
        for mode in ["paired","generic","missingPose","lateVeto","hand","wrongSetup",
                     "old","uncertain","duplicate","missingReceipt","invalid","reset"] {
            let rig=try Rig(),point=rig.request!,c=rig.coordinator
            rig.tracing=true
            rig.exposure(90)
            try rig.verifiedCue()
            rig.now+=0.09
            rig.exposure(91,hand:nil,valid:false,vision:mode=="generic" ? .unavailable:.appearance)
            let dark=rig.wall,begin=rig.now,standby=rig.request!
            check(standby.action=="standby" && !c.localCueEligible,"Dispute must revoke light")
            rig.now=begin+0.41
            func hold() throws {
                var held=try rig.driver("holding",offSince:dark,watermark:91)
                if mode=="missingReceipt" {held.darkEvidenceAfter=nil}
                if mode=="wrongSetup" {held.setupId="changed"}
                rig.status=held;rig.send(.tick)
            }
            try hold()
            let first=rig.exposure(92,hand:mode=="hand",valid:mode != "invalid",
                                   vision:mode=="missingPose" ? .unavailable:.clear)
            rig.send(.verify(.empty,capturedAt:first,now:rig.now))
            check(rig.request.action != "point","One exposure cannot resolve an appearance dispute")
            rig.now+=mode=="old" ? 0.27:0.09
            try hold()
            if mode=="lateVeto" {c.withholdTimedRecovery(point:point.sequence,epoch:c.streamEpoch,context:rig.context)}
            if mode=="reset" {rig.send(.resetHandEvidence)}
            let next=mode=="duplicate" ? first:rig.exposure(93,vision:.clear)
            rig.send(.verify(mode=="uncertain" ? .move:.empty,capturedAt:next,now:rig.now))
            check((rig.request.action=="point")==((mode=="paired")),"Paired retained return: "+mode)
            if mode=="paired" {
                check(rig.request.target==point.target && rig.request.sequence>standby.sequence &&
                      !c.localCueEligible,"Fresh optical confirmation still required")
                print("Paired retained return eligible after",rig.now-begin,"s in virtual time")
            }
        }
        // C18 trace 145592–145606. Recreate the missing positive vacancy
        // explicitly. No image or vacancy is inferred from a pose result.
        for scenario in ["first","overtaken","noVision","generic","hand","lateHand","badView","rebuilding",
                         "uncertain","early","stale","noReceipt","wrongSetup","wrongFrame","veto","expired","invalidated","reset"] {
            let rig=try Rig(),point=rig.request!,c=rig.coordinator
            rig.tracing=true
            rig.exposure(145591)
            try rig.verifiedCue()
            rig.now+=0.17
            let start=rig.now
            rig.exposure(145592,age:0.163,hand:nil,vision:scenario=="generic" ? .unavailable:.timeout)
            let standby=rig.request!
            check(standby.action=="standby" && standby.sequence>point.sequence && !c.localCueEligible,
                  "Timeout must first go dark")
            let dark=rig.wall+0.283
            for id in 145593...145602 {
                rig.now=start+Double(id-145592)*0.09
                if id>=145596 {
                    var held=try rig.driver("holding",offSince:dark,watermark:145592)
                    if scenario=="noReceipt" {held.darkEvidenceAfter=nil}
                    if scenario=="wrongSetup" {held.setupId="changed"}
                    rig.status=held;rig.send(.tick)
                }
                let hand:Bool?=scenario=="hand" && id==145600 ? true:nil
                rig.exposure(UInt64(id),hand:hand,valid:!(scenario=="badView" && id==145601),
                             vision:id<145600 ? .timeout:.buildingReference)
                check(rig.request.action != "point","A busy pose or baseline must stay dark")
            }
            rig.now=start+(scenario=="expired" ? 3.5:0.953)
            if scenario != "noReceipt" && scenario != "wrongSetup" {
                try rig.deliver("holding",offSince:dark,watermark:scenario=="early" ? 145603:145592)
            }
            if scenario=="invalidated" {rig.send(.invalidateCamera("lost camera"))}
            if scenario=="veto" {c.withholdTimedRecovery(point:point.sequence,epoch:c.streamEpoch,context:rig.context)}
            let stamp=rig.exposure(145603,hand:scenario=="rebuilding" ? nil:false,
                vision:scenario=="noVision" ? .unavailable:scenario=="rebuilding" ? .buildingReference:.clear)
            check(rig.request.action != "point","Clearance without board evidence cannot resume")
            rig.now+=0.064
            if scenario=="overtaken" {rig.exposure(145604,vision:.clear)}
            if scenario=="lateHand" {rig.exposure(145602,age:0.12,hand:true)}
            if scenario=="stale" {rig.now+=0.75}
            if scenario=="reset" {rig.send(.resetHandEvidence)}
            rig.send(.verify(scenario=="uncertain" ? .move:.empty,
                             capturedAt:stamp+(scenario=="wrongFrame" ? 0.002:0),now:rig.now))
            if ["first","overtaken"].contains(scenario) {
                check(rig.request.action=="point" && rig.request.target==point.target &&
                      rig.request.sequence>standby.sequence && !c.localCueEligible,
                      "One paired post-dark clearance and vacancy should return to the same point: \(scenario)")
                check(rig.stages.contains{$0["route"]=="vision_timeout"},"Identify the timeout route")
            } else {check(rig.request.action != "point","No single-frame return for \(scenario)")}
        }
        // A wake schedules one ordinary tick per qualified revision. It
        // cannot act on light, foreign receipts or superseded standby.
        for timed in [true,false] {
            let rig=try Rig(),point=rig.request!,c=rig.coordinator
            rig.tracing=true
            func wake(_ d:C.DriverStatus,invalid:Bool=false)->String? {
                c.acceptRecoveryWake(.init(now:rig.now,wall:rig.wall,driver:d,streamEpoch:c.streamEpoch,
                    frameAuthorityActive:true,statusBytes:nil,provenance:nil,liveStatusInvalidated:invalid))
            }
            rig.exposure(90)
            try rig.verifiedCue { d in
                d.capabilities?.append("lightExpiryV1")
                d.lightWindow = .init(publishedAtUptime:rig.now,expiresAtUptime:rig.now+0.15,expiresAtUnix:rig.wall+0.15)
            }
            rig.now+=0.04
            var stop=try rig.driver("transitioning",reason:"camera_frame_stale")
            stop.capabilities?.append("lightExpiryV1")
            stop.expiredLightSequence=point.sequence
            check(wake(stop,invalid:true)==nil,"Invalidated status")
            for wrong in [try rig.driver("transitioning"),try rig.driver("adequate"),
                          try rig.driver("fault",reason:"controller_fault"),
                          try rig.driver("transitioning",reason:"camera_frame_stale",setup:"other"),
                          try rig.driver("transitioning",reason:"camera_frame_stale",sequence:point.sequence+1),
                          try rig.driver("transitioning",reason:"camera_frame_stale",statusAge:1)] {
                check(wake(wrong)==nil,"Ineligible status cannot schedule a tick")
            }
            if timed {
                let hint=wake(stop)
                check(hint=="transition" && wake(stop)==nil && rig.request.sequence==point.sequence,
                      "Transition hint alone grants no revision")
                rig.status=stop;rig.send(.tick,wake:hint)
            } else {
                rig.exposure(91,hand:nil)
            }
            let standby=rig.request!,dark=rig.wall,barrier=rig.now
            check(standby.action=="standby" && standby.sequence>point.sequence &&
                  c.awaitingTimedDark==timed && !c.localCueEligible,"Unknown hand never inherits timed recovery")
            rig.now+=0.03
            var held=try rig.driver("holding",offSince:dark,watermark:91)
            if timed {held.darkEvidenceAfter?.confirmedDarkUptime=barrier}
            check(wake(stop)==nil,"Obsolete transition cannot wake a standby")
            var bad=held
            bad.darkEvidenceAfter=nil
            check(wake(bad)==nil,"No dark watermark")
            let hint=wake(held)
            check(hint=="hold" && wake(held)==nil,"One wake for retained hold")
            rig.status=held;rig.send(.tick,wake:hint)
            check(rig.request.action=="standby" && !c.localCueEligible,"Receipt alone cannot resume")
            rig.now+=0.01
            let early=rig.exposure(92)
            if timed {
                let f=PhysicalLaserFrameBroker.Frame(streamEpoch:c.streamEpoch,frameID:92,
                    capturedAtUptime:early,arrivedAtUptime:early,capturedAtUnix:rig.wall,
                    timestampSource:"cameraPresentation",presentationSeconds:early)
                rig.send(.verify(.timedVacancy(rig.target,f),capturedAt:early,now:rig.now))
            } else {
                rig.send(.verify(.empty,capturedAt:early,now:rig.now))
                check(rig.request.action=="standby","Ordinary unknown still enforces the dark barrier")
                for (index,t) in [0.41,0.66,0.91].enumerated() {
                    rig.now=barrier+t
                    try rig.deliver("holding",offSince:dark,watermark:91)
                    let stamp=rig.exposure(UInt64(index+93))
                    if index<2 {check(rig.request.action=="standby","Missing ordinary witnesses")}
                    else {rig.send(.verify(.empty,capturedAt:stamp,now:rig.now))}
                }
            }
            check(rig.request.action=="point" && rig.request.sequence>standby.sequence &&
                  rig.request.target==point.target && !c.localCueEligible,"Return requires independent optical proof")
            rig.now+=0.01
            rig.frameID=99
            try rig.verifiedCue()
            let result=rig.stages.compactMap{$0["outcome"]}
            check(result.contains("confirmed") && result.contains("verified") && result.suffix(2)==["point","indicating"],
                  "Trace distinguishes retained darkness, vacancy and actual return")
            check(rig.stages.allSatisfy{$0["pointSequence"]==String(point.sequence) &&
                  $0["setup"]==rig.setup && $0["route"]==(timed ? "timed":"ordinary")} &&
                  rig.stages.last?["frameID"]=="99","Every stage retains original placement identity")
            check(!c.mayWakeRecovery || wake(held)==nil,"No late standby replay")
        }
        // Early recovery may request the same point, never qualify a move.
        for mode in ["first","lag","before","equal","wall","mono","future","callback","unknown",
                     "watermark","replacement","mismatch","noHold","stale","hand","invalid","other","noCause",
                     "vetoThenClear","lateVeto","vetoDuringVerification","foreignVeto"] {
            let rig=try Rig(),point=rig.request!
            rig.exposure(90)
            try rig.verifiedCue { d in
                d.capabilities?.append("lightExpiryV1")
                d.lightWindow = .init(publishedAtUptime:rig.now,expiresAtUptime:rig.now+0.1,expiresAtUnix:rig.wall+0.1)
            }
            rig.now+=0.12
            var stop=try rig.driver("transitioning",reason:"camera_frame_stale")
            stop.capabilities?.append("lightExpiryV1")
            if mode != "noCause" {stop.expiredLightSequence=point.sequence}
            let c=rig.coordinator
            func withhold() {
                c.withholdTimedRecovery(point:point.sequence,epoch:c.streamEpoch,context:rig.context)
            }
            if mode=="vetoThenClear" {
                withhold()
                rig.exposure(91,age:0.02)
                check(c.sequence==point.sequence,"Clear exposure precedes host interruption")
            }
            rig.status=stop;rig.send(.tick)
            let dark=rig.wall,barrier=rig.now
            check(rig.request.action=="standby","Timed standby "+mode)
            if mode=="lateVeto" {withhold()}
            if mode=="foreignVeto" {
                c.withholdTimedRecovery(point:point.sequence,epoch:UUID(),context:rig.context)
                c.withholdTimedRecovery(point:point.sequence,epoch:c.streamEpoch,context:"other")
                c.withholdTimedRecovery(point:point.sequence+1,epoch:c.streamEpoch,context:rig.context)
            }
            if mode=="vetoThenClear" || mode=="lateVeto" {
                check(!c.awaitingTimedDark,"Withheld point must use ordinary recovery")
            }
            if mode=="hand" || mode=="invalid" {
                rig.now+=0.004;rig.exposure(91,hand:mode=="hand",valid:mode != "invalid")
            }
            rig.now=barrier+0.04
            var held=try rig.driver("holding",offSince:dark,watermark:mode=="watermark" ? 92:90)
            if mode != "unknown" {held.darkEvidenceAfter?.confirmedDarkUptime=barrier}
            if mode != "noHold" {rig.status=held;rig.send(.tick)}
            let delta=["before": -0.001,"equal":0.0,"mono":0.0,"first":0.001][mode] ?? 0.02
            let stamp=barrier+delta
            let f=PhysicalLaserFrameBroker.Frame(streamEpoch:rig.coordinator.streamEpoch,frameID:92,
                capturedAtUptime:stamp,arrivedAtUptime:mode=="future" ? rig.now+1:rig.now,
                capturedAtUnix:mode=="wall" ? dark:dark+(mode=="mono" ? 0.02:delta),
                timestampSource:mode=="callback" ? "callback":"cameraPresentation",presentationSeconds:stamp)
            rig.send(.cameraFrame(f,hand:false,valid:true,now:rig.now,context:rig.context))
            check(!rig.coordinator.acceptsObservation(capturedAt:stamp,now:rig.now),"No early move authority "+mode)
            if mode=="lag" {rig.now+=0.01;rig.exposure(93)}
            if mode=="stale" {rig.now+=0.25}
            if mode=="replacement" {held.darkEvidenceAfter?.confirmedDarkUptime=rig.now;rig.status=held;rig.send(.tick)}
            if mode=="vetoDuringVerification" {withhold()}
            let offered=mode=="other" ? try Rig().target:rig.target
            rig.send(.verify(.timedVacancy(offered,f),capturedAt:mode=="mismatch" ? stamp+0.0001:stamp,now:rig.now))
            check((rig.request.action=="point") == (mode=="first" || mode=="lag" || mode=="foreignVeto"),"After dark "+mode)
            check(!rig.coordinator.localCueEligible,"Never synthesize optical proof")
        }
        // The driver's typed cause belongs only to a previously verified
        // stationary revision. One eligible dark exposure may carry vacancy.
        for mode in ["timed","lag","before","after","unknown","other","hand","invalid","tooEarly","missing","stale","uncertain","noProof","watermark","unpaired"] {
            let rig=try Rig(),point=rig.request!
            rig.exposure(90)
            if mode != "noProof" {
                try rig.verifiedCue { d in
                    d.capabilities?.append("lightExpiryV1")
                    d.lightWindow = .init(publishedAtUptime:rig.now,expiresAtUptime:rig.now+0.1,expiresAtUnix:rig.wall+0.1)
                }
            }
            rig.now+=0.12
            var stop=try rig.driver("transitioning",reason:"camera_frame_stale")
            stop.capabilities?.append("lightExpiryV1")
            if mode != "unknown" {stop.expiredLightSequence=point.sequence+(mode=="other" ? 1:0)}
            rig.status=try JSONDecoder().decode(C.DriverStatus.self,from:encoder.encode(stop))
            rig.send(.tick)
            let dark=rig.wall,began=rig.now
            check(rig.request.action=="standby","Timing recovery must first remain dark: "+mode)
            if mode=="hand" || mode=="invalid" {
                rig.now+=0.04
                rig.exposure(91,hand:mode=="hand",valid:mode != "invalid")
            }
            let delay=["tooEarly":0.28,"before":0.299,"after":0.301][mode] ?? 0.35
            rig.now=began+delay
            if mode != "missing" {try rig.deliver("holding",offSince:dark,watermark:mode=="watermark" ? 92:90)}
            let stamp = mode=="unpaired" ? rig.camera():rig.exposure(92)
            if mode=="lag" {rig.now+=0.025;rig.exposure(93)}
            if mode=="stale" {rig.now+=0.26}
            rig.send(.verify(mode=="uncertain" ? .move:.empty,capturedAt:stamp,now:rig.now))
            let resumed=rig.request.action=="point"
            check(resumed==(mode=="timed" || mode=="lag" || mode=="after"),"Single vacant exposure: "+mode)
            if resumed {
                check(rig.request.target==point.target && rig.request.sequence>point.sequence &&
                      !rig.coordinator.localCueEligible,"Recovery must still earn a newly verified cue")
            }
        }
        for mode in ["current","missing","mono","wall","overlong","overlong wall","future"] {
            let rig=try Rig()
            try rig.verifiedCue { driver in
                driver.capabilities?.append("lightExpiryV1")
                if mode != "missing" {
                    driver.lightWindow = .init(publishedAtUptime:rig.now+(mode=="future" ? 0.01:0),
                        expiresAtUptime:rig.now+(mode=="mono" ? 0:mode=="overlong" ? 0.250:0.249),
                        expiresAtUnix:rig.wall+(mode=="wall" ? 0:mode=="overlong wall" ? 0.250:0.249))
                }
            }
            let lit=try JSONDecoder().decode(C.DriverStatus.self,from:encoder.encode(rig.status!))
            check(lit.lightWindowCurrent(now:rig.now,wall:rig.wall)==(mode=="current"),"bound "+mode)
            check(rig.coordinator.localCueEligible==(mode=="current"),"cue "+mode)
            check(!lit.lightWindowCurrent(now:rig.now+0.249,wall:rig.wall+0.249),"retained cue "+mode)
        }
        // Black 177. Either the native veto or the host can initiate a
        // stationary interruption. A delayed clear or a general move check
        // cannot authorize a restart at a possibly occupied intersection.
        for mode in ["unknown","transitioning","holding","fault"] {
            let rig=try Rig(),point=rig.request!
            try rig.verifiedCue { driver in
                driver.capabilities?.append("lightExpiryV1")
                driver.lightWindow = .init(publishedAtUptime:rig.now,expiresAtUptime:rig.now+0.10,
                                           expiresAtUnix:rig.wall+0.10)
            }
            rig.now+=0.11
            if mode=="unknown" {rig.exposure(1046,age:0.06038,hand:nil,valid:false)}
            else {try rig.deliver(mode,reason:"camera_frame_stale",watermark:342)}
            let hold=rig.request!,began=rig.now,dark=rig.wall
            check(!rig.coordinator.localCueEligible,"Lost clearance retires the cue")
            if mode=="fault" {
                check(hold.action=="off" && hold.cameraRecovery==nil,"A fault is not a supervised standby")
                continue
            }
            check(hold.action=="standby" && hold.cameraRecoveryTarget==point.target?.cameraRecoveryIdentity &&
                  hold.retainOnly==true && hold.cameraRecovery==true,"Retain only the interrupted point")
            for (id,offset) in [0.04,0.35,0.60,0.85].enumerated() {
                rig.now=began+offset
                try rig.deliver("holding",offSince:dark,watermark:1046)
                let stamp=rig.exposure(1047+UInt64(id))
                rig.verify(stamp)
                check(rig.request.sequence==hold.sequence,"Uncertain occupancy may not relight")
            }
            rig.send(.verify(.empty,capturedAt:rig.now,now:rig.now))
            check(rig.request.action=="point" && rig.request.target==point.target &&
                  rig.request.sequence>hold.sequence && !rig.coordinator.localCueEligible,
                  "Fresh positive vacancy restarts guidance, still awaiting optical proof")
        }
        // D17. The hand can interrupt an approach before the controller has
        // established a stationary hold. That transition cannot retain power.
        for mode in ["holding","transitioning","off"] {
            let rig=try Rig()
            rig.now+=0.25
            try rig.deliver("approaching")
            _=rig.exposure(309,age:0.196,hand:true)
            let hand=rig.request!
            check(hand.action=="standby" && hand.retainOnly==true && hand.cameraRecovery==nil,
                  "A hand requests immediate darkness during the approach")
            rig.now+=0.126
            rig.status=try rig.driver(mode,offSince:rig.wall,watermark:309)
            let missing=rig.exposure(310,hand:nil,valid:false)
            check(rig.request.action==(mode=="holding" ? "standby":"off"),
                  "Only verified stationary darkness can retain the hold after clearance is lost: \(mode)")
            check(!rig.coordinator.acceptsObservation(capturedAt:missing,now:rig.now),
                  "An unavailable view cannot authorize recognition")
        }
        // D16. The ordinary game can wait through repeated renewals without
        // publishing a point, granting vacancy or timing out the placement.
        do {
            let rig=try Rig()
            _=try rig.interrupt("native")
            let standby=rig.request!,dark=rig.wall,watermark=rig.frameID
            for i in 0..<180 {
                rig.now+=0.2
                try rig.deliver("holding",offSince:dark,watermark:watermark)
                _=rig.exposure(UInt64(2500+i),age:0.09,hand:true,valid:true)
                check(rig.request.sequence==standby.sequence && rig.request.action=="standby" &&
                      rig.request.reason=="placement_hand_wait" && rig.request.cameraRecovery==true,
                      "A verified dark hold and fresh hand must identify a placement wait")
            }
            rig.now+=2.22
            try rig.deliver("holding",offSince:dark,watermark:watermark)
            check(rig.request.action=="off" && rig.coordinator.target==rig.target,
                  "An orderly motor release keeps the pending target")
        }
        // O14. Fresh positive hand samples keep the beam dark through a
        // placement reach. Unknown or duplicate frames cannot renew that hold.
        for proof in ["positive","unknown","duplicate","expired","unconfirmed"] {
            let rig=try Rig()
            _=try rig.interrupt("native")
            let standby=rig.request!,began=rig.now,dark=rig.wall,watermark=rig.frameID
            for (index,offset) in [0.6,1.2,1.8,2.4,2.6].enumerated() {
                rig.now=began+offset
                try rig.deliver(proof=="unconfirmed" ? "transitioning":"holding",offSince:dark,watermark:watermark)
                let id=UInt64(proof=="duplicate" ? 100:100+index)
                let stamp=rig.exposure(id,age:proof=="expired" ? 0.2501:0.095,
                                       hand:proof=="unknown" ? nil:true,valid:false)
                check(!rig.coordinator.acceptsObservation(capturedAt:stamp,now:rig.now),
                      "An obstructed view cannot authorize recognition")
            }
            if proof=="positive" {
                check(rig.request.action=="standby" && rig.request.sequence==standby.sequence &&
                      rig.request.cameraRecovery==true && rig.coordinator.target==rig.target,
                      "Current hand observations retain the same O14 darkness and pending decision")
                rig.now=began+5.3
                try rig.deliver("holding",offSince:dark,watermark:watermark)
                check(rig.request.action=="off","Unknown camera still expires after the last fresh hand")
            } else if proof=="duplicate" {
                check(rig.request.sequence==standby.sequence,"The first positive hand can spend one bounded gap")
                rig.now=began+3.3
                try rig.deliver("holding",offSince:dark,watermark:watermark)
                _=rig.exposure(100,age:0.095,hand:true,valid:false)
                check(rig.request.action=="off","Duplicate evidence cannot renew the first hand's budget")
            } else {
                check(rig.request.action=="off","Unconfirmed hold and unqualified hand evidence keep the original budget: \(proof)")
            }
        }
        // S9. The stone can be recognized while a hand is still crossing
        // the camera, or after a clear frame has restored ordinary standby.
        for covered in [true,false] {
            let rig=try Rig()
            rig.send(.prepareAlignment(session:rig.session.session,moveNumber:rig.target.moveNumber,size:19))
            let preparation=try require(rig.request.alignmentPreparation)
            check(rig.request.action=="point","Aiming keeps the prepared position")
            try rig.deliver("adequate")
            rig.now+=0.01
            rig.send(.suppress("verified_dot_changed"))
            if covered {rig.camera(hand:true)}
            let before=rig.request!
            check(before.action=="standby" && before.retainOnly==covered,"Stop the beam on placement")
            rig.now+=0.05
            try rig.deliver("holding")
            if covered {rig.camera(hand:nil,valid:false)}
            rig.send(.suppress("stone_seen_at_target"))
            let after=rig.request!
            check(before.reason=="verified_dot_changed" && after.reason != before.reason,
                  "Change the placement reason while stopped")
            check(after.sequence==before.sequence,"Seeing the stone updates the existing standby")
            func command(_ request:R) throws -> NSDictionary {
                var fields=try json(request)
                for key in ["sentAtUnix","expiresAtUnix","reason"] {fields.removeValue(forKey:key)}
                return fields as NSDictionary
            }
            let first=try command(before),last=try command(after)
            check(first==last,"A change of reason cannot mutate a standby command")
            check(after.alignmentPreparation==(covered ? nil:preparation) && after.target==nil,
                  "Retain-only never requests alignment work")
            check(rig.coordinator.alignmentPreparation==preparation,"Keep the original turn for a possible withdrawal")
        }
        // A2. An empty withdrawal resumes pointing. A positive sighting
        // must instead preserve the same bounded dark hold until saved.
        for accept in [true,false] {
            let rig=try Rig()
            let (point,hold,began)=try rig.interrupt("native")
            let dark=rig.wall,watermark=rig.frameID
            rig.liveFrames=true
            for offset in [0.4,0.7,1.1,1.68] {
                rig.now=began+offset
                try rig.deliver("holding",offSince:dark,watermark:watermark)
                rig.frameID+=1
                let stamp=rig.now
                rig.send(.cameraFrame(.init(streamEpoch:rig.coordinator.streamEpoch,frameID:rig.frameID,
                    capturedAtUptime:stamp,arrivedAtUptime:stamp,capturedAtUnix:rig.wall,
                    timestampSource:"cameraPresentation",presentationSeconds:stamp),
                    hand:false,valid:true,now:stamp,context:rig.context,stationaryDot:nil))
                check(rig.coordinator.acceptsObservation(capturedAt:stamp,now:stamp,requireDarkEvidence:true),
                      "A matching, post-dark observation must reach recognition")
                rig.send(.suppress("stone_seen_at_target"))
                rig.verify(stamp)
                check(rig.request.sequence==hold.sequence && rig.request.cameraRecovery==true &&
                    rig.request.retainOnly==true && rig.request.cameraRecoveryTarget==point.target?.cameraRecoveryIdentity &&
                    rig.request.target==nil && rig.request.action=="standby","A sighting cannot relight or drop the target binding")
            }
            if accept {
                rig.send(.acceptedPoint(rig.target))
                check(rig.request.action=="standby" && rig.request.retainOnly==false && rig.request.sequence>hold.sequence &&
                    rig.request.streamEpoch==hold.streamEpoch && rig.request.completedTarget==hold.cameraRecoveryTarget &&
                    rig.request.cameraRecovery==nil && rig.request.reason=="point_accepted" &&
                    rig.request.target==nil,"The saved move completes the same dark hold")
            } else {
                rig.now=began+2.501
                try rig.deliver("holding",offSince:dark,watermark:watermark)
                check(rig.request.action=="off" && rig.request.completedTarget==nil,"No extension of the dark recovery deadline")
            }
        }
        var wire=[[String:[String:Any]]]()
        for entry in ["native","transitioning","holding"] {
            let rig=try Rig(centering:entry=="holding")
            let (point,standby,began)=try rig.interrupt(entry)
            let fields=try json(standby)
            let suffix=entry=="holding" ? "|0|0|0|centering|0.10000000000000001|0|1796338957.7033701"
                :"|2|16|0|-|-|-|1796338957.7033701"
            check(standby.action=="standby" && standby.sequence>point.sequence &&
                  fields["retainOnly"] as? Bool==true && fields["cameraRecovery"] as? Bool==true && fields["target"]==nil,
                  "\(entry) must emit a newer recovery standby with no ordinary target")
            check(fields["cameraRecoveryTarget"] as? String=="ai|\(rig.session.session.uuidString)|6|19"+suffix,
                  "The wire identity must match Python formatting for the original target")
            rig.now=began+0.10
            let dark=rig.wall
            let watermark=rig.frameID
            try rig.deliver("transitioning")
            let duringTransition=rig.camera()
            check(!rig.coordinator.acceptsObservation(capturedAt:duringTransition,now:rig.now,requireDarkEvidence:true),
                  "Transitional host status provides no darkness proof")
            rig.now=began+0.17
            try rig.deliver("holding",offSince:dark,watermark:watermark,sequence:point.sequence)
            let oldRevision=rig.camera()
            check(!rig.coordinator.acceptsObservation(capturedAt:oldRevision,now:rig.now,requireDarkEvidence:true),
                  "The old point revision cannot supply the retained receipt after adoption")
            rig.now=began+0.25
            try rig.deliver("holding",offSince:dark,watermark:watermark)
            let unflushed=rig.camera()
            check(rig.verify(unflushed)==nil && rig.request.sequence==standby.sequence,
                  "A current held receipt without a flushed observation cannot resume")
            var stamp=0.0
            for offset in [0.45,0.69,0.93] {
                rig.now=began+offset
                try rig.deliver("holding",offSince:dark,watermark:watermark)
                stamp=rig.camera()
                check(rig.request.action=="standby" && rig.request.sequence==standby.sequence &&
                      rig.request.cameraRecoveryTarget==standby.cameraRecoveryTarget,
                      "Fresh evidence must preserve the recovery revision until verified")
            }
            if entry=="native" {
                rig.status=try rig.driver("holding",offSince:dark,watermark:watermark+1)
                check(rig.verify(stamp)==nil,"A replaced receipt cannot consume witnesses from its predecessor")
                rig.status=try rig.driver("holding",offSince:dark,watermark:watermark)
            }
            let resumed=try require(rig.verify(stamp))
            let resumeFields=try json(resumed)
            check(resumed.action=="point" && resumed.sequence>standby.sequence && resumed.target==point.target &&
                  resumed.playSession==point.playSession && resumed.streamEpoch==point.streamEpoch &&
                  resumed.cameraContext==point.cameraContext && resumeFields["cameraRecovery"]==nil &&
                  resumeFields["cameraRecoveryTarget"]==nil && resumeFields["retainOnly"]==nil,
                  "The exact verified target must resume in the same scope on a newer point revision")
            wire.append(["point":try json(point),"standby":fields,"resume":resumeFields])
        }
        // E3 delivered four full comparisons spanning only 391 ms. A late
        // qualifying verdict must still name a fresh, post-barrier frame.
        do {
            let rig=try Rig()
            let (point,standby,began)=try rig.interrupt("transitioning")
            let dark=rig.wall+0.1,mark=rig.frameID
            for t in [0.65,0.836,0.929,1.041] {
                rig.now=began+t
                try rig.deliver("holding",offSince:dark,watermark:mark)
                let frame=rig.camera()
                check(rig.verify(frame)==nil,"Short streak cannot authorize recovery")
            }
            rig.now=began+1.226
            try rig.deliver("holding",offSince:dark,watermark:mark)
            let frame=rig.camera()
            rig.now=began+1.61
            try rig.deliver("holding",offSince:dark,watermark:mark)
            check(rig.request.sequence==standby.sequence,"Remain dark while the verdict is pending")
            let recovered=try require(rig.verify(frame))
            check(recovered.action=="point" && recovered.target==point.target,"Same-target recovery with delayed verdict")
        }
        for obstruction in ["hand","geometry","old-frame","wrong-setup","deadline","retarget"] {
            let rig=try Rig()
            let (_,standby,began)=try rig.interrupt("transitioning")
            let dark=rig.wall
            let watermark=rig.frameID
            let offsets=obstruction=="deadline" ? [1.70,1.95,2.20]:[0.40,0.66,0.92]
            for offset in offsets {
                rig.now=began+offset
                try rig.deliver("holding",offSince:dark,watermark:watermark,setup:obstruction=="wrong-setup" ? "foreign":nil)
                let stamp=rig.camera(hand:obstruction=="hand",valid:obstruction != "geometry",
                                     id:obstruction=="old-frame" ? watermark:nil)
                if obstruction != "deadline" && obstruction != "retarget" {
                    check(rig.verify(stamp)==nil,"\(obstruction) must never produce a point")
                }
            }
            if obstruction=="retarget" {
                let old=rig.target
                rig.send(.target(.init(source:old.source,session:old.session,moveNumber:old.moveNumber,
                    size:old.size,row:old.row,col:old.col-1,black:old.black,decisionReceivedAtUnix:old.decisionReceivedAtUnix)))
            } else {
                let stamp=rig.now
                rig.now=began+2.5
                rig.status=try rig.driver("holding",offSince:dark,watermark:watermark)
                check(rig.verify(stamp,asOf:stamp)==nil,"Elapsed recovery deadline cannot use a stale verifier clock")
                rig.send(.tick)
            }
            check(rig.request.action=="off" && rig.request.sequence>standby.sequence && rig.request.target==nil &&
                  rig.request.cameraRecovery==nil,"\(obstruction) must reach full OFF with no retained authority")
        }
        let expired=(PhysicalGuidanceContract.driverStatusMaxAgeSeconds-0.5)*1000+1
        let thermalCases:[(tracing:Bool,sampleAge:Double?,action:String)]=[
            (true,240,"standby"),(true,expired,"off"),(false,expired,"off"),(true,nil,"off"),
        ]
        for trigger in ["native","host"] {
            for (tracing,sampleAge,action) in thermalCases {
                let rig=try Rig()
                rig.tracing=tracing
                rig.now+=trigger=="native" ? 0.71:0.61
                var consumed=try rig.driver(trigger=="native" ? "adequate":"transitioning",
                    reason:trigger=="native" ? nil:"camera_frame_stale",statusAge:0.5)
                if let sampleAge {
                    let receivedAt=consumed.updatedAtUnix-0.17
                    consumed.thermal?.sampleSequence=1055
                    consumed.thermal?.receivedAtUnix=receivedAt
                    consumed.thermal?.sampleAgeUpperMs=sampleAge
                } else {consumed.thermal=nil}
                rig.status=consumed
                let request=try require(rig.send(.tick))
                check(request.action==action && request.sequence>consumed.sequence,
                      "The same thermal limit selects recovery with tracing enabled or disabled")
                let admission=rig.effects.compactMap {effect -> ([String:String],[String:Double])? in
                    guard case let .trace(name,fields,metrics)=effect,name=="camera_recovery_admission" else {return nil}
                    return (fields,metrics)
                }
                check(admission.count==(tracing ? 1:0),"The recovery admission trace is opt-in")
                if let (fields,metrics)=admission.first {
                    let sampleSequence=sampleAge.map {_ in "1055"}
                    check(fields["statusSequence"]==String(consumed.sequence) && fields["thermalSampleSequence"]==sampleSequence &&
                          fields["trigger"]==trigger && metrics["statusUpdatedAtUnix"]==consumed.updatedAtUnix &&
                          metrics["thermalReceivedAtUnix"]==consumed.thermal?.receivedAtUnix,
                          "The trace identifies the status and thermal sample consumed by the decision")
                    let rejection=sampleAge==nil ? "standby_precondition":action=="standby" ? "none":"expiredCausalAge"
                    check(metrics["statusAgeMs"]==500 && metrics["thermalSampleAgeUpperMs"]==sampleAge &&
                          metrics["thermalCausalAgeUpperMs"]==sampleAge.map {$0+500} && fields["warmRejection"]==rejection &&
                          fields["retainWarm"]==String(action=="standby"),
                          "The trace reports the same thermal age bound and rejection that selected the wire action")
                }
            }
        }
        do {
            let rig=try Rig()
            let scope=try require(rig.coordinator.dotScope)
            check(rig.coordinator.dotProof==nil,"Aiming alone cannot nominate a reference")
            var lit=try rig.driver("adequate")
            lit.opticalEvidence = .init(policy:"captured_optical_result_v1",producer:rig.coordinator.producer,
                requestSequence:rig.request.sequence,target:rig.target,cameraContext:rig.context,streamEpoch:scope.epoch,
                frameID:rig.frameID,capturedAtUptime:rig.now,arrivedAtUptime:rig.now,capturedAtUnix:rig.wall,
                publishedAtUnix:rig.wall,expiresAtUptime:rig.now+1,expiresAtUnix:rig.wall+1,
                controllerSession:"ABCDEF01",controllerGeneration:1)
            rig.status=lit;rig.send(.tick)
            let proof=try require(rig.coordinator.dotProof)
            check(proof.id==rig.frameID && proof.capturedAt==rig.now,"Use the driver's verified source")
            let scoped=PhysicalLaserFrameBroker.Frame(streamEpoch:scope.epoch,frameID:proof.id+1,
                capturedAtUptime:rig.now,arrivedAtUptime:rig.now,capturedAtUnix:rig.wall,
                timestampSource:"cameraPresentation",presentationSeconds:rig.now)
            let other=VerifiedDotMonitor.Scope(target:scope.target,sequence:scope.sequence+1,
                epoch:scope.epoch,context:scope.context)
            func admitted(_ held:VerifiedDotMonitor.Scope,_ delay:Double=0,_ skew:Double=0)->Bool {
                rig.coordinator.acceptsScene(scoped,scope:held,now:scoped.capturedAtUptime+delay,
                    wall:rig.wall+skew)
            }
            check(admitted(scope,0.249,0.249) && !admitted(other) && !admitted(scope,0.250) && !admitted(scope,0,0.250),
                "Stationary clearance must still match the current cue and both clocks")
            func rejection(_ held:VerifiedDotMonitor.Scope,_ delay:Double,_ skew:Double)->C.SceneRefusal? {
                rig.coordinator.sceneRefusal(scoped,scope:held,now:scoped.capturedAtUptime+delay,wall:rig.wall+skew)
            }
            check(rejection(other,0,0) == .scope,"Wrong cue scope recorded")
            for delay in [-0.001,0,0.249,0.250,0.251] {
                for skew in [-0.001,0,0.249,0.250,0.251] {
                    let expected=(0..<0.250).contains(delay) && (0..<0.250).contains(skew)
                    check(rejection(scope,delay,skew) == (expected ? nil : C.SceneRefusal.presentation),
                          "Both original clock bounds apply to scene diagnostics")
                }
            }
            let began=rig.now,watermark=rig.frameID
            rig.now+=0.3
            func changed(_ stamp:Double,_ proof:VerifiedDotMonitor.Proof)->C.Event {
                .dotChanged(.init(scope:scope,proof:proof,
                    frame:.init(streamEpoch:scope.epoch,frameID:watermark+1,capturedAtUptime:stamp,
                        arrivedAtUptime:stamp,capturedAtUnix:rig.wall,timestampSource:"cameraPresentation",
                        presentationSeconds:stamp),scores:.init(local:84,broad:4,noise:3)))
            }
            rig.send(changed(began+0.01,proof))
            rig.send(changed(rig.now,.init(id:watermark-1,capturedAt:began)))
            check(rig.request.action=="point","Old capture and superseded reference cannot blank")
            rig.tracing=true
            let stop=try require(rig.send(changed(rig.now,proof)))
            check(!admitted(scope),"A retired cue cannot accept its previous stationary result")
            check(rejection(scope,0,0) == .cue,"Retirement precedes scene checks")
            check(stop.action=="standby" && stop.reason=="verified_dot_changed" && stop.target==nil &&
                  rig.coordinator.target==rig.target && rig.coordinator.dotScope==nil,
                  "A change requests darkness while retaining the pending move")
            check(rig.effects.contains {if case .trace("verified_dot_changed",_,_)=$0 {return true};return false},
                  "Keep the two frame identities and measured change")
            let dark=rig.wall,stopped=rig.now
            for offset in [0.10,0.35,0.60,0.85,1.10] {
                rig.now=stopped+offset
                try rig.deliver("holding",offSince:dark,watermark:watermark)
                let stamp=rig.camera()
                rig.send(.verify(offset==0.35 ? .move:.empty,capturedAt:stamp,now:stamp))
                if offset<1.10 {check(rig.request.action=="standby","Unflushed, ambiguous or insufficient clear views")}
            }
            check(rig.request.action=="point" && rig.request.target==rig.target &&
                  rig.request.reason=="empty_after_dot_change","Three dark vacancy checks restore only the same move")
            rig.send(changed(rig.now,proof))
            check(rig.request.action=="point","Prior episode cannot inhibit the restart")
            rig.camera(hand:true)
            check(rig.request.action != "point","Hand still stops independently")
        }
        for mode in ["unknown","wrong revision","expired","hand"] {
            let rig=try Rig(capture:true),initial=rig.request!
            var lit=try rig.driver("adequate")
            lit.opticalEvidence = .init(policy:"captured_optical_result_v1",producer:rig.coordinator.producer,
                requestSequence:initial.sequence+(mode=="wrong revision" ? 1:0),target:rig.target,
                cameraContext:rig.context,streamEpoch:rig.coordinator.streamEpoch,frameID:rig.frameID,
                capturedAtUptime:rig.now,arrivedAtUptime:rig.now,capturedAtUnix:rig.wall,
                publishedAtUnix:rig.wall,expiresAtUptime:rig.now+1,expiresAtUnix:rig.wall+1,
                controllerSession:"ABCDEF01",controllerGeneration:1)
            rig.status=lit
            rig.send(.tick)
            check(!rig.coordinator.localCueEligible,"Prisoner cues never earn the distant-hand exception")
            rig.now+=mode=="expired" ? 1.05:0.15
            rig.camera(hand:mode=="hand" ? true:nil,valid:mode=="hand")
            let dark=rig.request!
            if mode=="hand" {
                check(dark.action=="standby" && dark.retainOnly==true && dark.cameraRecovery != true,
                      "A hand blanks the prisoner cue into stationary standby")
            } else if mode=="unknown" {
                check(dark.action=="standby" && dark.retainOnly==true && dark.cameraRecovery==true &&
                      dark.target==nil && dark.cameraRecoveryTarget==rig.target.cameraRecoveryIdentity,
                      "Only the verified prisoner can enter dark camera recovery")
            } else {
                check(dark.action=="off","Expired or mismatched prisoner proof cannot authorize powered recovery")
            }
        }
        // M11 -> N11. The capture can lose clearance before a point status
        // replaces the parked receipt, or after the host begins dark checks.
        for mode in ["parked","approaching","host hand","wrong controller","old revision","thermal","pause"] {
            let rig=try Rig(capture:true),point=rig.request!
            rig.now+=0.207
            if mode=="host hand" {
                try rig.deliver("transitioning",reason:"hand_obstructed")
            } else if mode != "parked" {
                var status=try rig.driver(mode=="old revision" || mode=="thermal" ? "holding":"approaching",
                    sequence:mode=="old revision" ? point.sequence-4 : mode=="thermal" ? rig.status?.sequence : nil)
                if mode=="wrong controller" {status.thermal?.controllerSession="FEDCBA10"}
                if mode=="thermal" {status.thermal?.sampleAgeUpperMs=5001}
                rig.status=status
            }
            if mode=="pause" {rig.send(.enabled(false))}
            else if mode != "host hand" {rig.camera(hand:nil,valid:false)}
            if ["parked","approaching","host hand"].contains(mode) {
                let standby=rig.request!
                check(standby.action=="standby" && standby.retainOnly==true && standby.cameraRecovery==true &&
                    standby.target==nil && standby.cameraRecoveryTarget==point.target?.cameraRecoveryIdentity,
                    "A capture gap must interrupt only its exact verified warm handoff: \(mode)")
                let dark=rig.wall,watermark=rig.frameID
                for offset in [0.31,0.55,0.79] {
                    rig.now=100.207+offset
                    try rig.deliver("holding",offSince:dark,watermark:watermark)
                    let stamp=rig.camera()
                    if offset<0.79 {rig.verify(stamp)}
                    check(rig.request.sequence==standby.sequence,"Keep the capture parked until the fresh prisoner streak")
                }
                rig.verify(rig.now)
                check(rig.request.action=="point" && rig.request.target==point.target,
                    "Resume only the same verified prisoner after the blackout")
            } else {
                check(rig.request.action=="off","No powered capture recovery with \(mode)")
            }
        }
        for mode in ["confirmed","unflushed","wrong point","deadline"] {
            let rig=try Rig(),point=rig.request!
            _=try rig.interrupt("native")
            let standby=rig.request!,dark=rig.wall,watermark=rig.frameID
            let next=C.Target(source:rig.target.source,session:rig.target.session,moveNumber:rig.target.moveNumber,
                size:rig.target.size,row:rig.target.row+1,col:rig.target.col,black:rig.target.black,
                decisionReceivedAtUnix:rig.target.decisionReceivedAtUnix)
            let began=rig.now
            for offset in mode=="unflushed" ? [0.03,0.06,0.09] : [0.31,0.55,0.79] {
                rig.now=began+offset
                try rig.deliver("holding",offSince:dark,watermark:watermark)
                rig.camera()
            }
            let stamp=rig.now
            if mode=="deadline" {rig.now=began+2.501;try rig.deliver("holding",offSince:dark,watermark:watermark)}
            rig.send(.capturePlacementConfirmed(mode=="wrong point" ? next : rig.target,capturedAt:stamp,now:rig.now))
            if mode=="confirmed" {
                check(rig.request.action=="standby" && rig.request.retainOnly==false &&
                    rig.request.reason=="point_accepted" && rig.request.completedTarget==point.target?.cameraRecoveryIdentity &&
                    rig.request.cameraRecovery==nil && rig.request.target==nil &&
                    rig.coordinator.target==nil,
                    "Confirmed placement completes its recovery and starts targetless capture cleanup")
            } else {
                check(rig.request.completedTarget==nil && rig.coordinator.target==rig.target &&
                    (mode=="deadline" ? rig.request.action=="off" : rig.request.sequence==standby.sequence),
                    "A \(mode) observation cannot complete the interrupted placement")
            }
        }
        for mode in ["reach","bad anchor","empty reach","window lost","bad generation","measurement expired","steady","changed","expired","wrong point","wrong proof","misaligned",
                     "unknown","unknown-invalid","unknown-unverified","unknown-expired","unknown-thermal",
                     "no crop","clear without exemption","stale","manual"] {
            let rig=try Rig(),initial=rig.request!
            let began=rig.now,reference=rig.frameID
            let scope=try require(rig.coordinator.dotScope)
            var lit=try rig.driver("adequate")
            lit.opticalEvidence = .init(policy:"captured_optical_result_v1",producer:rig.coordinator.producer,
                requestSequence:initial.sequence,target:rig.target,cameraContext:rig.context,streamEpoch:scope.epoch,
                frameID:reference,capturedAtUptime:began,arrivedAtUptime:began,capturedAtUnix:rig.wall,
                publishedAtUnix:rig.wall,expiresAtUptime:began+1,expiresAtUnix:rig.wall+1,
                controllerSession:"ABCDEF01",controllerGeneration:1)
            rig.status=lit
            if mode != "unknown-unverified" {
                rig.send(.tick)
            }
            let proof=rig.coordinator.dotProof
            check((proof != nil)==(mode != "unknown-unverified"),"Establish only a completed optical proof")
            let matching=C.StationaryDot(sequence:initial.sequence+(mode=="wrong point" ? 1:0),
                referenceFrame:reference,referenceUptime:began+(mode=="wrong proof" ? 0.01:0))
            func frame(_ id:UInt64)->PhysicalLaserFrameBroker.Frame {
                let stamp=rig.now-(mode=="stale" ? 0.21:0)
                return .init(streamEpoch:scope.epoch,frameID:id,capturedAtUptime:stamp,arrivedAtUptime:stamp,
                    capturedAtUnix:rig.wall,timestampSource:"cameraPresentation",presentationSeconds:stamp)
            }
            rig.now+=mode=="unknown-expired" ? 1.05:0.25
            if mode=="unknown-thermal" {rig.status?.thermal?.sampleAgeUpperMs=5001}
            if mode=="clear without exemption" {
                rig.send(.cameraFrame(frame(reference+1),hand:false,valid:true,now:rig.now,
                                      context:rig.context,stationaryDot:nil))
                check(rig.request.action=="point" && rig.request.sequence==initial.sequence,
                      "Clear hand verdict needs no hand exemption")
                rig.now+=0.04
                rig.send(.cameraFrame(frame(reference+2),hand:true,valid:true,now:rig.now,
                                      context:rig.context,stationaryDot:nil))
                check(rig.request.action != "point","A hand and unresolved local change stop together")
                continue
            }
            if mode=="manual" {rig.camera(hand:true)}
            else {
                rig.send(.cameraFrame(frame(reference+1),hand:mode.hasPrefix("unknown") ? nil:true,
                    valid:mode != "misaligned" && mode != "unknown-invalid",
                    now:rig.now,context:rig.context,stationaryDot:mode=="no crop" ? nil:matching))
            }
            if ["reach","bad anchor","empty reach","window lost","bad generation","measurement expired"].contains(mode) {
                for i in 2...1201 {
                    rig.now+=0.1
                    var report=try rig.driver("adequate")
                    report.opticalEvidence=lit.opticalEvidence
                    report.capabilities?.append("lightExpiryV1")
                    if mode != "window lost" || i<12 {
                        report.lightWindow = .init(publishedAtUptime:rig.now,expiresAtUptime:rig.now+0.16,expiresAtUnix:rig.wall+0.16)
                    }
                    let stamp=rig.now-0.1,wall=rig.wall-0.1
                    report.handOpticalEvidence = .init(referenceFrame:reference+(mode=="bad anchor" ? 1:0),
                        referenceUptime:began,measurement:.init(policy:"captured_optical_result_v1",
                        producer:rig.coordinator.producer,requestSequence:initial.sequence,target:rig.target,
                        cameraContext:rig.context,streamEpoch:scope.epoch,frameID:reference+UInt64(i-1),
                        capturedAtUptime:stamp,arrivedAtUptime:stamp,capturedAtUnix:wall,publishedAtUnix:wall,
                        expiresAtUptime:stamp+5,expiresAtUnix:wall+(mode=="measurement expired" ? 0.05:5),
                        controllerSession:"ABCDEF01",controllerGeneration:mode=="bad generation" ? 2:1))
                    rig.status=try JSONDecoder().decode(C.DriverStatus.self,from:JSONEncoder().encode(report))
                    rig.send(.cameraFrame(frame(reference+UInt64(i)),hand:true,valid:true,now:rig.now,
                                          context:rig.context,stationaryDot:matching))
                    if (["bad anchor","bad generation","measurement expired"].contains(mode) && rig.now>began+1) ||
                        (mode=="window lost" && i==12) {
                        check(rig.request.action != "point","Refuse hand renewal for "+mode)
                        break
                    }
                    check(rig.request.action=="point" && rig.request.sequence==initial.sequence &&
                          rig.coordinator.dotProof==proof,"Distant hand holds original verified target at frame "+String(i))
                    check(!rig.coordinator.acceptsObservation(capturedAt:rig.now,now:rig.now,requireDarkEvidence:true),
                          "Hand measurements cannot accept a stone")
                }
                if mode=="empty reach" {
                    rig.now+=0.04
                    rig.send(.cameraFrame(frame(reference+1202),hand:false,valid:true,now:rig.now,context:rig.context))
                    check(rig.request.action=="point" && rig.request.sequence==initial.sequence &&
                          rig.coordinator.handComparisonUntil==nil && rig.coordinator.dotProof==nil,
                          "Return to full measurement after an empty reach, no stale hand indication")
                    let fresh=rig.now
                    rig.now+=0.04
                    var full=try rig.driver("adequate")
                    full.opticalEvidence = .init(policy:"captured_optical_result_v1",producer:rig.coordinator.producer,
                        requestSequence:initial.sequence,target:rig.target,cameraContext:rig.context,streamEpoch:scope.epoch,
                        frameID:reference+1202,capturedAtUptime:fresh,arrivedAtUptime:fresh,capturedAtUnix:rig.wall-0.04,
                        publishedAtUnix:rig.wall,expiresAtUptime:fresh+4,expiresAtUnix:rig.wall+4,
                        controllerSession:"ABCDEF01",controllerGeneration:1)
                    rig.status=full
                    rig.send(.tick)
                    check(rig.request.sequence==initial.sequence && rig.coordinator.dotProof?.id==reference+1202,
                          "New clear full measurement takes over the original target")
                }
                if mode=="reach" {
                    rig.now+=0.1
                    rig.send(.dotChanged(.init(scope:scope,proof:try require(proof),frame:frame(reference+1202),
                         scores:.init(local:84,broad:4,noise:3))))
                    check(rig.request.action=="standby","A local change still wins after two minutes")
                }
                continue
            }
            if ["steady","changed","expired"].contains(mode) {
                check(rig.request.action=="point" && rig.request.sequence==initial.sequence,"Maintain exact verified point")
                check(!rig.coordinator.acceptsObservation(capturedAt:rig.now,now:rig.now,requireDarkEvidence:true),
                      "An unchanged dot cannot admit recognition")
                rig.now+=0.15
                rig.send(.cameraFrame(frame(reference+2),hand:true,valid:true,now:rig.now,
                                      context:rig.context,stationaryDot:matching))
                check(rig.request.sequence==initial.sequence && rig.request.action=="point","Repeated distant hand")
                if mode=="changed" {
                    rig.now+=0.05
                    rig.send(.dotChanged(.init(scope:scope,proof:try require(proof),frame:frame(reference+3),
                               scores:.init(local:84,broad:4,noise:3))))
                    check(rig.request.action=="standby" && rig.request.reason=="verified_dot_changed","Local change wins")
                } else if mode=="expired" {
                    rig.now=began+1.01;rig.send(.tick)
                    check(rig.request.action != "point","The same camera check cannot extend source lifetime")
                } else {
                    rig.now+=0.1
                    rig.send(.cameraFrame(frame(reference+3),hand:false,valid:true,now:rig.now,context:rig.context))
                    check(rig.request.action=="point" && rig.request.sequence==initial.sequence,"Empty withdrawal, no new point")
                }
            } else if ["unknown","unknown-invalid"].contains(mode) {
                let recovery=rig.request!
                check(recovery.action=="standby" && recovery.retainOnly==true && recovery.cameraRecovery==true &&
                      recovery.cameraRecoveryTarget==initial.target?.cameraRecoveryIdentity && recovery.target==nil &&
                      recovery.sequence>initial.sequence && recovery.streamEpoch==initial.streamEpoch,
                      "Unknown verdict sends an immediate dark-only recovery for the exact verified point")
                check(!rig.coordinator.acceptsObservation(capturedAt:rig.now,now:rig.now,requireDarkEvidence:true),
                      "Unknown cue verdict supplies no clear evidence")
                rig.now+=0.09
                rig.send(.cameraFrame(frame(reference+2),hand:nil,valid:false,now:rig.now,context:rig.context))
                check(rig.request.sequence==recovery.sequence,"Repeated unknown evidence cannot create a new recovery")
                rig.now+=0.12
                rig.send(.cameraFrame(frame(reference+3),hand:false,valid:true,now:rig.now,context:rig.context))
                rig.verify(rig.now)
                check(rig.request.sequence==recovery.sequence,"Fresh pixels alone cannot relight before the verified dark receipt")
            } else if mode.hasPrefix("unknown") {
                check(rig.request.action=="off" && rig.request.cameraRecovery==nil,"No warm recovery with \(mode)")
            } else {check(rig.request.action != "point","No hold exception for "+mode)}
        }
        for hostFirst in [false,true] {
            let rig=try Rig(source:"online")
            rig.now+=0.1
            rig.status=try rig.driver(hostFirst ? "transitioning":"adequate",
                                      reason:hostFirst ? "camera_frame_stale":nil)
            rig.camera(hand:nil,valid:false)
            check(rig.request.action=="off" && rig.request.cameraRecovery==nil && rig.coordinator.target==rig.target,
                  "Online camera uncertainty emits full OFF and retains the pending move")
        }
        // O11 and N10. Known hands on invalid combined evidence interrupted a
        // verified cue before the board could show whether a stone was placed.
        for (frame,age) in [(UInt64(334),0.07530),(371,0.09023)] {
            let rig=try Rig(),point=rig.request!
            try rig.verifiedCue()
            check(rig.coordinator.dotProof != nil,"Start on a verified stationary point")
            rig.now+=0.2
            let stamp=rig.exposure(frame,age:age,hand:true,valid:false)
            let hold=rig.request!
            check(hold.action=="standby" && hold.retainOnly==true && hold.cameraRecovery==true &&
                  hold.cameraRecoveryTarget==point.target?.cameraRecoveryIdentity && hold.target==nil &&
                  hold.streamEpoch==point.streamEpoch,"Invalid reach immediately withdraws point authority into dark-only recovery")
            rig.send(.verify(.empty,capturedAt:stamp,now:rig.now))
            check(rig.request.sequence==hold.sequence,"Hand verdict cannot supply vacancy")
            let dark=rig.wall,start=rig.now
            for (offset,id) in [(0.40,frame+1),(0.65,frame+2),(0.90,frame+3)] {
                rig.now=start+offset
                try rig.deliver("holding",offSince:dark,watermark:frame)
                rig.verify(rig.exposure(id))
            }
            check(rig.request.sequence==hold.sequence,"Ordinary move inference cannot substitute for fresh post-hand vacancy")
            rig.send(.verify(.empty,capturedAt:rig.now,now:rig.now))
            check(rig.request.action=="point" && rig.request.target==point.target,"Verified empty withdrawal recovers the same target")
        }
        // O12 and N13. The same invalid-positive verdict can arrive while the
        // dark standby has no pending laser target.
        for (frame,age) in [(UInt64(365),0.12981),(434,0.11312)] {
            let rig=try Rig()
            rig.send(.target(nil,allowTargetlessStandby:true))
            try rig.deliver("holding")
            let parked=rig.request!
            rig.now+=0.2
            rig.exposure(frame,age:age,hand:true,valid:false)
            let hold=rig.request!
            check(hold.action=="standby" && hold.retainOnly==true && hold.cameraRecovery != true &&
                  hold.target==nil && hold.streamEpoch==parked.streamEpoch,"Existing human-turn hold stays dark without granting a target")
            let began=rig.now
            rig.now=began+0.2
            try rig.deliver("holding")
            rig.exposure(frame+1,hand:true,valid:false)
            check(rig.request.sequence==hold.sequence,"A new positive hand maintains the same dark request")
            rig.now=began+2.69
            try rig.deliver("holding")
            check(rig.request.sequence==hold.sequence,"The last positive hand permits one bounded gap")
            rig.now=began+2.71
            if frame==365 {
                rig.status=try rig.driver("holding")
                _=rig.exposure(frame+2,hand:true,valid:false)
            } else {try rig.deliver("holding")}
            check(rig.request.action=="off","The gap expires from the last positive capture and cannot revive on a late result")
        }
        // N10. Healthy standby is already acknowledged, but the most recent
        // clear exposure predates its 300 ms dark-scene floor.
        do {
            let rig=try Rig()
            rig.send(.target(nil,allowTargetlessStandby:true))
            rig.now+=0.105
            try rig.deliver("holding",offSince:rig.wall-0.10)
            rig.liveFrames=true;rig.tracing=true
            let prior=rig.exposure(514,age:0.09)
            check(!rig.coordinator.acceptsObservation(capturedAt:prior,now:rig.now,requireDarkEvidence:true),
                  "The turn starts without usable prior board proof")
            let old=rig.request!,previous=rig.target
            let next=C.Target(source:"ai",session:rig.session.session,moveNumber:117,size:19,
                row:9,col:11,black:true,decisionReceivedAtUnix:rig.wall)
            rig.send(.target(next))
            check(rig.request.action=="standby" && rig.request.streamEpoch==old.streamEpoch &&
                  rig.coordinator.target==next && rig.coordinator.target != previous,
                  "Retargeting preserves the authenticated dark hold and camera epoch")
            check(rig.effects.contains {
                if case let .trace("ordinary_turn_standby_retained",fields,_) = $0 {
                    return fields["priorDarkObservationUsable"]=="false"
                }
                return false
            },"Trace the board-proof predicate separately from the retained motor receipt")
            rig.verify(prior)
            check(rig.request.action=="standby","Pre-turn exposure must not authorize the new point")
            rig.now+=0.31
            try rig.deliver("holding")
            rig.verify(rig.exposure(515))
            check(rig.request.action=="point" && rig.request.target==next,"Only a fresh post-turn observation can authorize the point")
        }

        // A fresh hand can overtake a warm return before the dot comes on.
        // It may request a new dark receipt but never revive the earlier one.
        for mode in ["handoff","linger","prior receipt","timeout","stale","foreign","overheated","fault"] {
            let rig=try Rig()
            try rig.verifiedCue()
            rig.now+=0.1
            rig.exposure(100,age:0.07,hand:nil,valid:false)
            let first=rig.request!,dark=rig.wall,start=rig.now
            check(first.cameraRecovery==true,"Start with a retained camera interruption")
            for (dt,id) in [(0.4,UInt64(101)),(0.7,102),(1.0,103)] {
                rig.now=start+dt
                try rig.deliver("holding",offSince:dark,watermark:100)
                let stamp=rig.exposure(id)
                rig.send(.verify(.empty,capturedAt:stamp,now:rig.now))
            }
            let point=rig.request!
            check(point.action=="point" && point.target==rig.target,"Start a return to the same move")
            rig.now+=0.2
            var status=try rig.driver("approaching")
            if mode=="foreign" {status.thermal?.controllerSession="ABCDEF02"}
            if mode=="overheated" {status.thermal?.sampleAgeUpperMs=5001}
            if mode != "prior receipt" {rig.status=status}
            rig.send(.tick)
            rig.now+=0.1
            let hand=rig.exposure(104,age:mode=="stale" ? 0.251:0.076,hand:true)
            let hold=rig.request!
            let retained=hold.action=="standby" && hold.retainOnly==true && hold.cameraRecovery==true &&
                hold.cameraRecoveryTarget==first.cameraRecoveryTarget && hold.target==nil && hold.sequence>point.sequence
            if ["foreign","overheated","stale","prior receipt"].contains(mode) {
                check(!retained && hold.action != "point","Never inherit from unverified approach")
                continue
            }
            check(retained,"Keep the exact recovery identity while withdrawing an unlit return")
            rig.send(.verify(.empty,capturedAt:hand,now:rig.now))
            check(rig.request.sequence==hold.sequence,"A hand cannot establish vacancy")
            if mode=="fault" {
                var fault=try rig.driver("fault",reason:"controller_fault",sequence:point.sequence)
                fault.requiresNewRevision=true;rig.status=fault;rig.send(.tick)
                check(rig.request.action=="off" && rig.coordinator.controllerResetRequired,"Racing controller fault")
                continue
            }
            let heldAt=rig.wall
            if mode=="timeout" {
                rig.now+=2.51
                try rig.deliver("holding",offSince:heldAt,watermark:104)
                check(rig.request.action=="off","No evidence cannot renew a dark hold")
                continue
            }
            var id:UInt64=104
            if mode=="linger" {
                for _ in 0..<36 {
                    id+=1;rig.now+=0.45
                    try rig.deliver("holding",offSince:heldAt,watermark:104)
                    rig.exposure(id,age:0.08,hand:true)
                    check(rig.request.sequence==hold.sequence && rig.request.cameraRecovery==true,"Fresh hand keeps only darkness")
                }
            }
            for _ in 0..<3 {
                id+=1;rig.now+=0.35
                try rig.deliver("holding",offSince:heldAt,watermark:104)
                rig.verify(rig.exposure(id))
                check(rig.request.sequence==hold.sequence,"Recheck vacancy after withdrawal")
            }
            rig.send(.verify(.empty,capturedAt:rig.now,now:rig.now))
            check(rig.request.action=="point" && rig.request.target==point.target && rig.request.sequence>hold.sequence,
                  "Resume only after independent vacancy on the new dark hold")
        }
        // M11. A late 611 result, a busy 612 and fresh 613 followed RS while
        // POSE was in flight. A warm origin can request SB, never grant it.
        for control in ["warm","RS successor","cold","controller generation","controller session","illumination","thermal","fault"] {
            let rig=try Rig(),point=rig.request!
            var approaching=try rig.driver("approaching")
            if control=="cold" {
                rig.send(.prepareAlignment(session:rig.session.session,moveNumber:rig.target.moveNumber,size:19))
                approaching=try rig.driver("approaching")
            }
            if control=="RS successor" {approaching.thermal?.controllerGeneration=2}
            if control=="controller generation" {approaching.thermal?.controllerGeneration=3}
            if control=="controller session" {approaching.thermal?.controllerSession="ABCDEF02"}
            if control=="illumination" {approaching.illuminationConfirmed=true}
            if control=="thermal" {approaching.thermal?.sampleAgeUpperMs=5001}
            rig.status=approaching;rig.send(.tick)
            rig.now+=0.40
            let late=rig.exposure(611,age:0.251018,hand:nil,valid:false)
            if ["cold","controller generation","controller session","illumination","thermal"].contains(control) {
                check(rig.request.action=="off" && rig.request.cameraRecovery != true,
                      "M11 deadline loss cannot retain from \(control)")
                continue
            }
            let recovery=rig.request!
            check(recovery.action=="standby" && recovery.retainOnly==true && recovery.cameraRecovery==true &&
                  recovery.cameraRecoveryTarget==point.target?.cameraRecoveryIdentity && recovery.target==nil,
                  "A warm dark handoff can request bounded same-target standby on deadline loss")
            rig.verify(late)
            check(rig.request.sequence==recovery.sequence,"Late frame grants no point authority")
            if control=="fault" {
                var fault=try rig.driver("fault",reason:"controller_fault",sequence:point.sequence)
                fault.requiresNewRevision=true;rig.status=fault;rig.send(.tick)
                check(rig.request.action=="off" && rig.coordinator.controllerResetRequired,
                      "An authentic racing controller fault ends retained recovery")
                continue
            }
            let start=rig.now
            rig.now=start+0.000371
            rig.exposure(612,age:0.10833,hand:nil,valid:false)
            rig.now=start+0.17487
            rig.verify(rig.exposure(613,age:0.18939))
            check(rig.request.sequence==recovery.sequence,"Busy and then clear safety cannot revive a point without a dark receipt")
            let dark=rig.wall
            for (offset,id) in [(0.35,UInt64(614)),(0.60,615),(0.85,616)] {
                rig.now=start+0.17487+offset
                try rig.deliver("holding",offSince:dark,watermark:613)
                rig.verify(rig.exposure(id))
            }
            check(rig.request.action=="point" && rig.request.target==point.target,"Fresh post-receipt evidence suffices for the exact interrupted point")
        }
        // D8 #39. An adequate source advanced while capture 1773 was
        // in flight. Only an exact new comparison may bridge that update.
        for mode in ["renewed","old receipt","missing","expired","changed generation","other epoch","moved","late"] {
            let rig=try Rig(),initial=rig.request!,start=rig.now
            let epoch=rig.coordinator.streamEpoch
            func source(_ id:UInt64,_ stamp:Double) throws -> C.DriverStatus {
                var lit=try rig.driver("adequate")
                let unix=rig.wall+(stamp-rig.now)
                let expires = mode=="expired" && id==1767 ? 0.1:5.0
                lit.opticalEvidence = .init(policy:"captured_optical_result_v1",producer:rig.coordinator.producer,
                    requestSequence:initial.sequence,target:rig.target,cameraContext:rig.context,
                    streamEpoch:mode=="other epoch" && id==1767 ? UUID():epoch,
                    frameID:id,capturedAtUptime:stamp,arrivedAtUptime:stamp,capturedAtUnix:unix,
                    publishedAtUnix:unix,expiresAtUptime:stamp+expires,expiresAtUnix:unix+expires,
                    controllerSession:"ABCDEF01",controllerGeneration:mode=="changed generation" && id==1767 ? 2:1)
                return lit
            }
            rig.status=try source(1752,start)
            rig.send(.tick)
            check(rig.coordinator.dotProof?.id==1752,"Establish D8 reference")
            rig.now+=0.35
            let stamp=rig.now-(mode=="late" ? 0.226045:0.150690)
            let frame=PhysicalLaserFrameBroker.Frame(streamEpoch:epoch,frameID:1773,
                capturedAtUptime:stamp,arrivedAtUptime:stamp,capturedAtUnix:rig.wall+(stamp-rig.now),
                timestampSource:"cameraPresentation",presentationSeconds:stamp)
            rig.status=try source(1767,start+0.1)
            let old=mode=="old receipt"
            let receipt=C.StationaryDot(sequence:initial.sequence,referenceFrame:old ? 1752:1767,
                referenceUptime:old ? start:start+0.1)
            rig.send(.cameraFrame(frame,hand:true,valid:mode != "moved",now:rig.now,
                context:rig.context,stationaryDot:mode=="missing" ? nil:receipt))
            check((rig.request.action=="point" && rig.request.sequence==initial.sequence)==(mode=="renewed"),
                  "Same-frame proof rollover "+mode)
        }
        if CommandLine.arguments.contains("--wire-json") {
            print(String(decoding:try JSONSerialization.data(withJSONObject:wire,options:.sortedKeys),as:UTF8.self))
        }
        print("PASS \(checks) native coordinator and wire-contract checks")
    }

    static func require<T>(_ value:T?) throws -> T {
        guard let value else {throw Validation.missingRequest}
        return value
    }
    enum Validation:Error {case missingRequest}
}
