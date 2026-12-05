import Foundation

/// Deterministic state-machine schedules exercise the actual production
/// coordinator. They deliberately reorder independent inputs, not pixels.
/// Reproduce one case with: executable --seed <integer>.
@main struct PhysicalGuidanceCoordinatorScheduleTests {
    typealias C=PhysicalGuidanceCoordinator
    typealias R=PhysicalGuidanceContract.Request
    struct Random {
        var state:UInt64
        mutating func next(_ upper:Int)->Int {
            state=state &* 6364136223846793005 &+ 1442695040888963407
            return Int((state>>32)%UInt64(upper))
        }
        mutating func shuffle(_ values:inout [Int]) {
            for i in stride(from:values.count-1,through:1,by:-1) {values.swapAt(i,next(i+1))}
        }
    }
    final class Run {
        let seed:UInt64
        let c:C
        let session:C.PlaySession
        var now=100.0,wall=1000.0,frameID:UInt64=10
        var driver:C.DriverStatus?
        var last:R?,requests=[R]()
        var log=[[String:Any]](),checks=0,steps=0,actions=[String:Int](),eventCounts=[String:Int]()
        var pointFinales=0
        init(seed:UInt64) {
            self.seed=seed
            // Stable identities keep a failing generated case reproducible.
            let producer=UUID(uuidString:String(format:"00000000-0000-4000-8000-%012llX",seed))!
            let epoch=UUID(uuidString:String(format:"00000000-0000-4000-9000-%012llX",seed))!
            session = .init(source:"ai",session:UUID(uuidString:String(format:"00000000-0000-4000-A000-%012llX",seed))!,size:19)
            c=C(producer:producer,streamEpoch:epoch,automatic:false)
        }
        func target(_ move:Int)->C.Target {
            .init(source:"ai",session:session.session,moveNumber:move,size:19,row:(move*3)%19,col:(move*7)%19,
                  black:move%2==1,decisionReceivedAtUnix:wall)
        }
        func check(_ condition:Bool,_ message:String)throws {
            checks+=1
            if !condition {
                let report:[String:Any] = ["seed":seed,"checks":checks,"steps":steps,"failure":message,"events":log]
                let data=try JSONSerialization.data(withJSONObject:report,options:[.prettyPrinted,.sortedKeys])
                FileHandle.standardError.write(data);FileHandle.standardError.write(Data("\n".utf8))
                if let path=ProcessInfo.processInfo.environment["PHYSICAL_GO_COORDINATOR_GENERATED_REPORT"] {
                    try data.write(to:URL(fileURLWithPath:path),options:.atomic)
                }
                throw NSError(domain:"CoordinatorSchedule",code:1,userInfo:[NSLocalizedDescriptionKey:"seed \(seed), step \(steps): \(message)"])
            }
        }
        @discardableResult func send(_ event:C.Event,_ label:String)throws->C.Transition {
            let before=c.sequence,serial=c.transitionSerial
            let t=c.reduce(event,input:.init(now:now,wall:wall,driver:driver,streamEpoch:c.streamEpoch,
                frameAuthorityActive:false,statusBytes:nil,provenance:nil))
            steps+=1;eventCounts[label,default:0]+=1
            log.append(["step":steps,"event":label,"now":now,"driverSequence":driver?.sequence ?? -1,
                        "driverState":driver?.state ?? "none","before":before,"after":c.sequence,
                        "phase":String(describing:c.phase),"enabled":c.enabled,"target":c.target?.id ?? "none"])
            try check(c.sequence>=before,"Request revision regressed")
            try check(t.serial==serial+1 && t.serial==c.transitionSerial,"Each input must commit exactly one transition serial")
            try check(t.sequence==c.sequence,"Transition result exposes committed sequence")
            try check(c.enabled || c.phase.action != "point","Disabled state retained point authority")
            if c.gameFaultNeedsRecheck || c.controllerResetRequired {
                try check(c.phase.action=="off","Latched hard fault must select OFF")
            }
            var writes=0
            for effect in t.effects {
                switch effect {
                case let .publish(r):
                    writes+=1;last=r;requests.append(r);actions[r.action,default:0]+=1
                    try check(r.producer==c.producer && r.sequence==c.sequence,"Published request has wrong operation identity")
                    try check(r.action==c.phase.action,"Published action disagrees with committed phase")
                    try check(r.streamEpoch==c.streamEpoch,"Published request uses a retired camera epoch")
                    try check(r.sentAtUnix==wall && r.expiresAtUnix==wall+0.6,"Publication must preserve the decision clock and lease")
                    if r.action=="point" {
                        try check(c.enabled && !c.suppressed && r.target != nil && r.target==c.target,"Point requires enabled current unsuppressed target")
                        if r.schemaVersion==2 {
                            try check(r.playSession==session && c.playSession==session,"Hardware point requires current game scope")
                        }
                    }
                    if r.schemaVersion==2 && r.action=="off" {try check(r.target==nil,"Full OFF request cannot retain an actionable target")}
                    if r.action=="standby" {
                        try check(c.enabled && c.standbyEnabled && c.playSession != nil && r.target==nil,"Standby requires explicit active motor intent and no target payload")
                        if case let .cameraRecovery(target)=c.phase {
                            try check(c.recoveringCamera && c.target==target && r.retainOnly==true &&
                                r.cameraRecovery==true && r.cameraRecoveryTarget==target.cameraRecoveryIdentity,
                                "Recovery standby must retain only the existing monitored pose for the same pending target")
                        } else {
                            try check(!c.recoveringCamera && r.cameraRecovery != true && r.cameraRecoveryTarget==nil,
                                "Targetful recovery cannot insert ordinary targetless standby")
                        }
                    }
                case let .indicated(target):
                    try check(c.phase.action=="point" && target==c.target && c.enabled,"Cue effect must belong to committed active target")
                case let .published(r):
                    try check(r.producer==c.producer && r.sequence==c.sequence && r.streamEpoch==c.streamEpoch,"Completion effect resurrected retired request")
                case .hardFault:
                    try check(c.gameFaultNeedsRecheck && c.phase.action=="off","Hard-fault notification must follow committed OFF latch")
                default:break
                }
            }
            try check(writes<=1,"One transition emitted multiple competing requests")
            return t
        }
        func advance(_ seconds:Double) {now+=seconds;wall+=seconds}
        func frame(hand:Bool?=false,valid:Bool=true,age:Double=0)throws {
            frameID+=1
            let f=PhysicalLaserFrameBroker.Frame(streamEpoch:c.streamEpoch,frameID:frameID,capturedAtUptime:now-age,
                arrivedAtUptime:now,capturedAtUnix:wall-age,timestampSource:"cameraPresentation",presentationSeconds:now-age)
            try send(.frame(f),"frame")
            try send(.camera(hand:hand,valid:valid,capturedAt:now-age,now:now,context:"generated-board"),
                     hand==true ? "hand":age>0 ? "stale-camera":valid ? "clear-camera":"invalid-camera")
        }
        func receipt(state:String?=nil,old:Bool=false,age:Double=0,reason:String?=nil,requiresRevision:Bool?=nil,offSince:Double?=nil)throws {
            guard let r=last else {try send(.tick,"tick-no-request");return}
            let state=state ?? (r.action=="point" ? "adequate":r.action=="standby" ? "holding":"off")
            let off=state=="off",holding=state=="holding",lit=state=="adequate"
            let mark=C.EvidenceAfter(streamEpoch:c.streamEpoch,frameID:0,timestampSource:"cameraPresentation")
            var d=C.DriverStatus(schemaVersion:r.schemaVersion,producer:r.producer,sequence:old ? max(0,r.sequence-1):r.sequence,
                updatedAtUnix:wall-age,mode:"hardware",state:state,laserOn:lit,offSinceUnix:off ? (offSince ?? wall-1):nil,detail:state,
                evidenceAfter:off ? mark:nil,setupId:"generated-setup",reasonCode:reason,requiresNewRevision:requiresRevision ?? (state=="fault"),
                illuminationConfirmed:lit,capabilities:["darkMotorStandbyV1"],playSession:r.playSession,
                cameraContext:r.cameraContext,streamEpoch:r.streamEpoch,motorsHeld:holding,motorBusPowered:holding || lit,
                beamOffSinceUnix:holding ? wall-1:nil,darkEvidenceAfter:holding ? mark:nil,
                thermal:.init(policy:"warm_hold",sampleSequence:1,receivedAtUnix:wall-age,sampleAgeUpperMs:50,
                              baseC:20,tiltC:21,unavailableReason:off ? "power_off":nil))
            d.thermal?.controllerSession="ABCDEF01";d.thermal?.controllerGeneration=1
            if lit,let target=r.target,let context=r.cameraContext,let epoch=r.streamEpoch {
                d.opticalEvidence = .init(policy:"captured_optical_result_v1",producer:r.producer,requestSequence:d.sequence,
                    target:target,cameraContext:context,streamEpoch:epoch,frameID:frameID,capturedAtUptime:now-age,
                    arrivedAtUptime:now-age,capturedAtUnix:wall-age,publishedAtUnix:wall-age,expiresAtUptime:now-age+0.6,
                    expiresAtUnix:wall-age+0.6,controllerSession:"ABCDEF01",controllerGeneration:1)
            }
            driver=d;try send(.tick,old ? "old-status":age>0 ? "stale-status":reason ?? "current-status")
        }
        /// The finale explicitly cancels old intent, earns current full OFF,
        /// performs an explicit retry, then provides new witnesses. It must
        /// eventually admit a target even after arbitrary preceding schedules.
        func validFinale(move:Int)throws {
            try send(.enabled(false),"finale-disable")
            try send(.target(nil),"finale-clear-target")
            try send(.playSession(nil),"finale-pause")
            for _ in 0..<3 {try receipt(state:"off")}
            try send(.playSession(session),"finale-session")
            try send(.standby(true),"finale-standby")
            try send(.enabled(true),"finale-enable")
            advance(0.1);try frame();try receipt(state:"off")
            try send(.showAgain,"finale-explicit-retry")
            for _ in 0..<4 {advance(0.1);try frame();try receipt(state:"off")}
            let desired=target(move)
            try send(.target(desired),"finale-target")
            advance(0.1);try frame();try receipt(state:"holding")
            try send(.verify(.move,capturedAt:now,now:now),"finale-verify")
            try check(last?.action=="point" && last?.target==desired,"Valid complete finale failed to make progress to requested target")
            pointFinales+=1
            try receipt(state:"adequate")
            try check(c.phase == .indicating(desired),"Current optical confirmation failed to reach indicating phase")
        }
        /// Product-level progress while Retry has cleared a saved fault but
        /// Resume has not restored any target/play session. OFF+requiresRevision
        /// is a real host receipt, not only the generator's old fault state.
        func pausedRetrySchedule()throws {
            try send(.restoreFault("laser_optical_fault"),"restore-paused-fault")
            try send(.enabled(true),"paused-enable")
            try frame();try receipt(state:"off")
            try send(.showAgain,"paused-explicit-retry");try receipt(state:"off")
            try check(!c.gameFaultNeedsRecheck && c.playSession==nil && c.target==nil,
                      "Retry must preserve targetless paused lifecycle")
            let rejected=c.sequence
            advance(1.0932419300079346)
            let causes=["request_lease_expired","camera_frame_stale","hand_obstructed","camera_evidence_unavailable"]
            try receipt(state:"off",reason:causes[Int(seed%4)],requiresRevision:true)
            try check(c.recoveringCamera && c.sequence>rejected && last?.action=="off",
                      "Rejected OFF after paused Retry must make progress into recovery")
            let barrier=wall,revision=c.sequence
            try send(.tick,"duplicate-paused-expiry")
            try check(c.sequence==revision,"Duplicate expired receipt must not advance revision again")
            for i in 0..<6 {
                advance(0.25)
                if seed%2==0 {try receipt(state:"off",offSince:barrier);try frame()}
                else {try frame();try receipt(state:"off",offSince:barrier)}
                let ready=c.readyToResumeFaultPausedGame(session:session.session,now:now,wall:wall)
                if i<3 {try check(!ready,"Resume requires all fresh post-OFF witnesses")}
                try check(last?.action=="off" && c.playSession==nil && c.target==nil,
                          "Paused recovery cannot create motor or target authority")
            }
            try check(!c.recoveringCamera && c.readyToResumeFaultPausedGame(session:session.session,now:now,wall:wall),
                      "Healthy complete paused recovery must make Resume eligible")
            try send(.playSession(session),"explicit-resume-session")
            let desired=C.Target(source:"ai",session:session.session,moveNumber:14,size:19,row:5,col:4,
                                 black:false,decisionReceivedAtUnix:wall-30)
            try send(.target(desired),"resume-preserved-O15")
            advance(0.1);try frame();try receipt(state:"off")
            try send(.verify(.move,capturedAt:now,now:now),"verify-resumed-O15")
            try check(last?.action=="point" && last?.target==desired,"Explicit Resume and new evidence must restore O15")
            pointFinales+=1
        }
        func randomSchedule()throws {
            var random=Random(state:seed)
            try validFinale(move:1)
            for block in 0..<4 {
                var kinds=Array(0..<16);random.shuffle(&kinds)
                for kind in kinds {
                    advance([0.01,0.05,0.1,0.2,0.8][random.next(5)])
                    switch kind {
                    case 0:try send(.tick,"tick")
                    case 1:try send(.enabled(false),"disable")
                    case 2:try send(.enabled(true),"enable")
                    case 3:try send(.target(target(block*100+random.next(30)+2)),"retarget")
                    case 4:try send(.target(nil),"clear-target")
                    case 5:try frame(hand:true)
                    case 6:try frame()
                    case 7:try frame(age:0.8)
                    case 8:try receipt()
                    case 9:try receipt(old:true)
                    case 10:try receipt(age:0.8)
                    case 11:try send(.streamChanged,"new-stream")
                    case 12:
                        let old=requests[random.next(requests.count)],before=c.sequence
                        let t=try send(.publicationCompleted(old,error:random.next(2)==0 ? nil:"delayed writer failure"),"completion")
                        if old.sequence != before || old.streamEpoch != c.streamEpoch {
                            try check(!t.effects.contains {if case .published=$0{return true};return false},"Retired completion emitted observable success")
                            try check(c.sequence==before,"Retired completion changed current revision")
                        }
                    case 13:try receipt(state:"fault",reason:random.next(2)==0 ? "camera_frame_stale":"controller_fault")
                    case 14:try send(.playSession(random.next(2)==0 ? nil:session),"session-change")
                    default:try send(.verify(.move,capturedAt:now,now:now),"verify")
                    }
                }
                try validFinale(move:1000+block)
            }
        }
    }
    static func main()throws {
        let args=Array(CommandLine.arguments.dropFirst())
        let seeds:[UInt64]
        if args.count==2,args[0]=="--seed",let seed=UInt64(args[1]),seed>0 {seeds=[seed]}
        else {precondition(args.isEmpty,"Usage: executable [--seed positive-integer]");seeds=Array(1...256)}
        var checks=0,steps=0,finales=0,actions=[String:Int](),events=[String:Int]()
        for seed in seeds {
            let run=Run(seed:seed);try run.randomSchedule()
            let paused=Run(seed:seed);try paused.pausedRetrySchedule()
            for result in [run,paused] {
                checks+=result.checks;steps+=result.steps;finales+=result.pointFinales
                for (key,value) in result.actions {actions[key,default:0]+=value}
                for (key,value) in result.eventCounts {events[key,default:0]+=value}
            }
        }
        let report:[String:Any] = ["status":"pass","seedFirst":seeds.first!,"seedLast":seeds.last!,"scheduleCount":seeds.count,
            "pausedRetrySchedules":seeds.count,"steps":steps,"checks":checks,"validPointFinales":finales,"publishedActions":actions,"events":events,
            "scope":"actual production coordinator with synthetic deterministic events; no hardware or pixels"]
        if let path=ProcessInfo.processInfo.environment["PHYSICAL_GO_COORDINATOR_GENERATED_REPORT"] {
            try JSONSerialization.data(withJSONObject:report,options:[.prettyPrinted,.sortedKeys]).write(to:URL(fileURLWithPath:path),options:.atomic)
        }
        print("PASS \(checks) coordinator invariants across \(steps) events / \(seeds.count) deterministic schedules / \(finales) valid point finales")
    }
}
