import Foundation

@main struct PhysicalMotorAdmissionTests {
    typealias Admission=PhysicalMotorAdmission
    // Frozen pre-extraction assignments from installed1f6fb91. The facade's
    // authentication and ordering stay covered by the real guidance suites.
    struct Baseline {
        var possible=false,arming:Double?,transition:Double?
        mutating func apply(_ event:Admission.Event) {
            switch event {
            case let .motorRequest(now):if !possible {arming=now};possible=true
            case let .authenticatedArming(now):if arming==nil {arming=now}
            case .authenticatedActive:arming=nil
            case let .authenticatedTransition(now):if transition==nil {transition=now}
            case .authenticatedNonTransition,.playSessionChanged:transition=nil
            case .confirmedFullOFF:possible=false;arming=nil;transition=nil
            case .releasePossibleSession:possible=false
            }
        }
    }
    static func main() {
        var checks=0
        func check(_ condition:Bool,_ why:String) {precondition(condition,why);checks+=1}
        func event(_ value:Int,_ time:Double)->Admission.Event {
            switch value {
            case 0:return .motorRequest(at:time)
            case 1:return .authenticatedArming(at:time)
            case 2:return .authenticatedActive
            case 3:return .authenticatedTransition(at:time)
            case 4:return .authenticatedNonTransition
            case 5:return .confirmedFullOFF
            case 6:return .playSessionChanged
            default:return .releasePossibleSession
            }
        }
        // Exhaust all four-event orderings, including late arming, handoff,
        // explicit suspension, repeated requests and OFF/release distinctions.
        for sequence in 0..<4096 {
            var legacy=Baseline(),candidate=Admission(),digits=sequence
            for now in [100.0,103.0,112.0,124.0] {
                let e=event(digits%8,now);digits/=8;legacy.apply(e);candidate.reduce(e)
                check(candidate.mayHaveMotorSession==legacy.possible && candidate.armingStartedAt==legacy.arming && candidate.transitionStartedAt==legacy.transition,"Episode parity at sequence \(sequence)")
                for age in [0.0,2.999,3,11.999,12,30] {
                    for transient in [false,true] {
                        let timedOut = !transient && legacy.possible && legacy.arming.map {now+age-$0>=12}==true
                        check(candidate.armingTimedOut(now:now+age,transientRecovery:transient)==timedOut,"Cold deadline parity")
                    }
                    check(candidate.transitionTimedOut(now:now+age)==(legacy.transition.map {now+age-$0>=3}==true),"Handoff deadline parity")
                }
            }
        }
        // Exact conjunction parity for every combination of the ten original
        // admission gates. Explanations must never turn denial into permission.
        for bits in 0..<1024 {
            func bit(_ n:Int)->Bool {bits & (1<<n) != 0}
            let i=Admission.Inputs(requested:bit(0),transientRecovery:bit(1),gameRecheck:bit(2),controllerReset:bit(3),closing:bit(4),ready:bit(5),available:bit(6),fault:bit(7) ? "driver_link_lost":nil,cameraFresh:bit(8),matchedTarget:bit(9))
            let admitted=i.requested && !i.transientRecovery && !i.gameRecheck && !i.controllerReset && !i.closing && i.ready && i.available && i.fault==nil && i.cameraFresh && i.matchedTarget
            check((Admission.blocker(i)==nil)==admitted,"Blocker preserves original admission conjunction")
        }
        let clear=Admission.Inputs(requested:true,transientRecovery:false,gameRecheck:false,controllerReset:false,closing:false,ready:true,available:true,fault:nil,cameraFresh:true,matchedTarget:true)
        check(Admission.blocker(clear)==nil,"Healthy admission has no blocker")
        var r=Admission();r.reduce(.motorRequest(at:100));r.reduce(.authenticatedTransition(at:101))
        r.reduce(.playSessionChanged)
        check(r.armingStartedAt==100 && r.transitionStartedAt==nil && r.mayHaveMotorSession,"Pause/session change does not manufacture motor release or restart cold deadline")
        check(r.armingTimedOut(now:112,transientRecovery:false),"Existing timeout-before-OFF order remains observable")
        r.reduce(.confirmedFullOFF)
        check(!r.mayHaveMotorSession && !r.armingTimedOut(now:200,transientRecovery:false),"Consumed actual OFF resets the old episode")
        r.reduce(.motorRequest(at:200));r.reduce(.authenticatedActive)
        check(r.mayHaveMotorSession && !r.armingTimedOut(now:1000,transientRecovery:false),"Healthy active session no longer carries a cold-admission timer")
        r.reduce(.authenticatedArming(at:1000))
        check(!r.armingTimedOut(now:1011.999,transientRecovery:false) && r.armingTimedOut(now:1012,transientRecovery:false),"Later cold rearming receives exactly its own12s bound")
        func monitor(_ sequence:Int,_ acquired:Double,session:String="ABCDEF01",generation:Int=1,epoch:Int=1)->Admission.Monitor {
            .init(session:session,generation:generation,epoch:epoch,sequence:sequence,acquiredAfter:acquired)
        }
        func progressing()->Admission {
            var a=Admission();a.reduce(.motorRequest(at:100))
            a.observeMonitor(monitor(2,111.2),now:111.3)
            a.observeMonitor(monitor(3,111.7),now:111.8)
            return a
        }
        var grace=progressing()
        check(!grace.armingTimedOut(now:112,transientRecovery:false,currentMonitor:monitor(3,111.7)),"Fresh advancing causal monitor grants bounded dark grace")
        check(grace.armingTimedOut(now:112,transientRecovery:false),"No current matched monitor keeps original12s bound")
        grace.observeMonitor(monitor(4,115.8),now:115.9)
        check(!grace.armingTimedOut(now:115.99,transientRecovery:false,currentMonitor:monitor(4,115.8)),"Live monitor may use remaining fixed16s envelope")
        check(grace.armingTimedOut(now:116,transientRecovery:false,currentMonitor:monitor(4,115.8)),"16s terminates despite fresh monitor progress")
        for event in [Admission.Event.motorRequest(at:115.9),.authenticatedArming(at:115.9),.playSessionChanged] {
            grace.reduce(event)
            check(grace.armingStartedAt==100 && grace.armingTimedOut(now:116,transientRecovery:false,currentMonitor:monitor(4,115.8)),"Requests/revisions/arming ticks never restart envelope")
        }
        for bad in [monitor(3,111.7,session:"ABCDEF02"),monitor(3,111.7,generation:2),monitor(2,111.8),monitor(4,111.6)] {
            var a=progressing();a.observeMonitor(bad,now:111.9)
            a.observeMonitor(monitor(5,111.95),now:112)
            check(a.armingTimedOut(now:112,transientRecovery:false,currentMonitor:monitor(5,111.95)),"Controller replacement/regression cannot rebuild grace in same episode")
        }
        for samples in [[monitor(2,111.7),monitor(2,111.7)],[monitor(2,99.9),monitor(3,111.7)],[monitor(2,111.7),monitor(3,111.7)]] {
            var a=Admission();a.reduce(.motorRequest(at:100))
            for sample in samples {a.observeMonitor(sample,now:111.8)}
            check(a.armingTimedOut(now:112,transientRecovery:false,currentMonitor:samples.last),"Replay, pre-episode or unchanged causal bound cannot earn grace")
        }
        var phases=Admission();phases.reduce(.motorRequest(at:100))
        phases.observeMonitor(monitor(2,110.1,epoch:2),now:110.2)
        phases.observeMonitor(monitor(3,110.6,epoch:3),now:110.7)
        phases.observeMonitor(monitor(4,111.1,epoch:4),now:111.2)
        check(phases.armingTimedOut(now:112,transientRecovery:false,currentMonitor:monitor(4,111.1,epoch:4)),"Epoch changes reseed liveness without manufacturing a second same-state sample")
        phases.observeMonitor(monitor(5,111.6,epoch:4),now:111.7)
        check(!phases.armingTimedOut(now:112,transientRecovery:false,currentMonitor:monitor(5,111.6,epoch:4)),"Ordinary B torque-enable epochs2→3→4 permit grace after two fresh same-state samples")
        check(phases.armingStartedAt==100,"State-epoch progress never restarts cold episode")
        phases.observeMonitor(monitor(6,111.8,epoch:3),now:111.9)
        phases.observeMonitor(monitor(7,111.9,epoch:4),now:112)
        check(phases.armingTimedOut(now:112,transientRecovery:false,currentMonitor:monitor(7,111.9,epoch:4)),"Regressing state epoch permanently denies same-episode grace")
        let limit=PhysicalGuidanceContract.driverStatusMaxAgeSeconds
        var stale=Admission()
        stale.reduce(.motorRequest(at:100))
        stale.observeMonitor(monitor(2,112-limit-0.3),now:112-limit-0.2)
        stale.observeMonitor(monitor(3,112-limit),now:112-limit+0.1)
        check(!stale.armingTimedOut(now:112,transientRecovery:false,currentMonitor:monitor(3,112-limit)),"Causal age is inclusive at the configured boundary")
        check(stale.armingTimedOut(now:112.6,transientRecovery:false,currentMonitor:monitor(3,112-limit)),"Stale sample/progress never extends grace")
        var resetGrace=progressing();resetGrace.reduce(.confirmedFullOFF);resetGrace.reduce(.motorRequest(at:112))
        resetGrace.observeMonitor(monitor(4,111.9),now:112.1)
        check(resetGrace.armingTimedOut(now:124,transientRecovery:false,currentMonitor:monitor(4,111.9)),"Previous episode cannot seed new grace")
        let producer=UUID(),session=UUID(),epoch=UUID()
        func operation(_ revision:Int=13,producer owner:UUID?=nil,session game:UUID?=nil,
                       source:String="ai",size:Int=19,context:String="camera/grid",streamEpoch:UUID?=nil,setup:String="setup-1")->Admission.Operation {
            .init(producer:owner ?? producer,requestSequence:revision,session:game ?? session,source:source,size:size,
                  context:context,streamEpoch:streamEpoch ?? epoch,setup:setup)
        }
        func successor(version:Int=1,nonce:String="ABCDEF01",from:Int=1,fromEpoch:Int=4,fromSequence:Int=69,
                       ga:Int=5,to:Int=2,toEpoch:Int=7,toSequence:Int=70,sb:Int=7,state:String="HN10",
                       verified:Double=1000.1)->Admission.Successor {
            .init(version:version,controllerSession:nonce,fromGeneration:from,fromThermalEpoch:fromEpoch,fromSampleSequence:fromSequence,
                  gaReceiptEpoch:ga,successorGeneration:to,successorThermalEpoch:toEpoch,successorSampleSequence:toSequence,
                  sbReceiptEpoch:sb,sbReceiptState:state,stateVerifiedAtUnix:verified)
        }
        func scopedProgress(advance:Bool=true,sameOperation:Bool=true,offset:Double=0)->Admission {
            var a=Admission();a.reduce(.motorRequest(at:100))
            a.observeMonitor(monitor(68,111.9-offset,epoch:4),now:112-offset,operation:operation(sameOperation ? 13:12))
            if advance {a.observeMonitor(monitor(69,112.1-offset,epoch:4),now:112.2-offset,operation:operation())}
            return a
        }
        let next=monitor(70,112.4,generation:2,epoch:7)
        var carried=scopedProgress(offset:limit-0.75)
        carried.observeMonitor(next,now:112.496,operation:operation(),successor:successor())
        check(!carried.armingTimedOut(now:112.496,transientRecovery:false,currentMonitor:next),"Only a scoped verified GA-to-SB successor carries fresh progress past 12s")
        carried.observeMonitor(next,now:112.8,operation:operation(),successor:successor())
        check(carried.armingTimedOut(now:112.851,transientRecovery:false,currentMonitor:next),"An identical successor receipt cannot renew the predecessor's causal freshness")
        check(carried.armingStartedAt==100,"A verified successor does not restart cold arming")
        let afterIntermediate=monitor(71,112.4,generation:2,epoch:7)
        var skippedPublication=scopedProgress()
        skippedPublication.observeMonitor(afterIntermediate,now:112.496,operation:operation(),
            successor:successor(fromEpoch:5,fromSequence:70,toSequence:71))
        check(!skippedPublication.armingTimedOut(now:112.496,transientRecovery:false,currentMonitor:afterIntermediate),
              "Native can miss the last GA sample when the verified predecessor advances both epoch and sequence")
        for proof in [successor(fromEpoch:3,fromSequence:70,toSequence:71),
                      successor(fromEpoch:5,fromSequence:69,toSequence:71),
                      successor(fromEpoch:6,fromSequence:70,toSequence:71)] {
            var a=scopedProgress()
            a.observeMonitor(afterIntermediate,now:112.496,operation:operation(),successor:proof)
            check(a.armingTimedOut(now:112.496,transientRecovery:false,currentMonitor:afterIntermediate),
                  "A missed predecessor claim must advance causally without going beyond the acknowledged GA epoch")
        }
        let advances=monitor(71,112.75,generation:2,epoch:7)
        carried.observeMonitor(advances,now:112.8,operation:operation())
        check(!carried.armingTimedOut(now:113.1,transientRecovery:false,currentMonitor:advances),"A genuinely advancing successor-generation sample can renew ordinary liveness")
        var second=carried
        let third=monitor(72,113,generation:3,epoch:9)
        second.observeMonitor(third,now:113.2,operation:operation(),successor:successor(from:2,fromEpoch:7,fromSequence:71,ga:8,to:3,toEpoch:9,toSequence:72,sb:9))
        check(second.armingTimedOut(now:113.2,transientRecovery:false,currentMonitor:third),"The same arming episode cannot adopt a second generation")
        var anyStep=Admission();anyStep.reduce(.motorRequest(at:100))
        anyStep.observeMonitor(monitor(68,111.9,generation:5,epoch:4),now:112,operation:operation())
        anyStep.observeMonitor(monitor(69,112.1,generation:5,epoch:4),now:112.2,operation:operation())
        let sixth=monitor(70,112.4,generation:6,epoch:7)
        anyStep.observeMonitor(sixth,now:112.496,operation:operation(),successor:successor(from:5,to:6))
        check(anyStep.armingTimedOut(now:112.496,transientRecovery:false,currentMonitor:sixth),"Typed successor cannot authorize a generic positive generation increment")
        let boundary=monitor(72,115.9,generation:2,epoch:7)
        carried.observeMonitor(boundary,now:115.95,operation:operation())
        check(!carried.armingTimedOut(now:115.999,transientRecovery:false,currentMonitor:boundary) &&
              carried.armingTimedOut(now:116,transientRecovery:false,currentMonitor:boundary),"The original sixteen-second boundary remains absolute")

        let invalid:[Admission.Successor?] = [nil,successor(version:2),successor(nonce:"ABCDEF02"),successor(from:2),
            successor(fromEpoch:3),successor(fromSequence:68),successor(fromSequence:70),successor(ga:3),successor(ga:7),
            successor(to:3),successor(toEpoch:6),successor(toSequence:71),successor(sb:8),successor(state:"RN10")]
        for proof in invalid {
            var a=scopedProgress();a.observeMonitor(next,now:112.496,operation:operation(),successor:proof)
            a.observeMonitor(next,now:112.5,operation:operation(),successor:successor())
            check(a.armingTimedOut(now:112.5,transientRecovery:false,currentMonitor:next),"Unproved generation changes still permanently deny grace")
        }
        for start in [scopedProgress(advance:false),scopedProgress(sameOperation:false)] {
            var a=start;a.observeMonitor(next,now:112.496,operation:operation(),successor:successor())
            check(a.armingTimedOut(now:112.496,transientRecovery:false,currentMonitor:next),"The same operation must already have advancing native evidence")
        }
        let foreignScopes:[Admission.Operation?] = [nil,operation(14),operation(producer:UUID()),operation(session:UUID()),
            operation(source:"online"),operation(size:13),operation(context:"camera/other"),operation(streamEpoch:UUID()),operation(setup:"setup-2")]
        for scope in foreignScopes {
            var a=scopedProgress();a.observeMonitor(next,now:112.496,operation:scope,successor:successor())
            check(a.armingTimedOut(now:112.496,transientRecovery:false,currentMonitor:next),"A successor cannot cross native-operation scope")
        }
        var expiredPrior=scopedProgress(offset:limit-0.75)
        let lateNext=monitor(70,112.9,generation:2,epoch:7)
        expiredPrior.observeMonitor(lateNext,now:112.9,operation:operation(),successor:successor())
        check(expiredPrior.armingTimedOut(now:112.9,transientRecovery:false,currentMonitor:lateNext),"A fresh successor cannot revive stale predecessor evidence")
        for time in [Double.nan,0,1000.1-limit,1000.3] {
            check(!successor(verified:time).current(statusAt:1000.2,wall:1000.2,episodeAge:12.496),"Invalid, stale or post-publication state proof is unavailable")
        }
        check(!successor().current(statusAt:1000.2,wall:1000.2,episodeAge:0.05),"Proof observed before the cold episode is unavailable")
        check(successor().current(statusAt:1000.2,wall:1000.2,episodeAge:12.496),"Fresh receipt time qualifies inside the original operation")
        print("PASS:4096 episode sequences,1024 gate combinations and scoped deadline/reset cases (\(checks) assertions)")
    }
}
