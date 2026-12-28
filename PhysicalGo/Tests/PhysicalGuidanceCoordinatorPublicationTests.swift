import Foundation

/// Tests delayed file-worker acknowledgements at the pure coordinator boundary.
/// A gated in-memory writer exercises the production publication path without devices.
@main struct PhysicalGuidanceCoordinatorPublicationTests {
    static func main()throws {
        typealias C=PhysicalGuidanceCoordinator
        typealias R=PhysicalGuidanceContract.Request
        var checks=0
        func check(_ condition:Bool,_ why:String) {precondition(condition,why);checks+=1}
        func published(_ transition:C.Transition)->[R] {
            transition.effects.compactMap {effect in if case let .published(request)=effect {return request};return nil}
        }
        func request(_ transition:C.Transition)->R {
            let requests=transition.effects.compactMap {effect -> R? in if case let .publish(request)=effect {return request};return nil}
            precondition(requests.count==1,"Fixture transition must produce exactly one request")
            return requests[0]
        }
        // Model the 659 ms file stall from 428e with a blocked writer and
        // deterministic decision clocks. No sleeping or hardware is needed.
        do {
            typealias P=LaserRequestPublication
            let producer=UUID(),epoch=UUID(),session=UUID()
            let target=C.Target(source:"ai",session:session,moveNumber:183,size:19,row:2,col:17,
                black:true,decisionReceivedAtUnix:999)
            func packet(_ t:Double,off:Bool=false)->P {
                P(R(schemaVersion:2,producer:producer,sequence:off ? 86:85,sentAtUnix:t,expiresAtUnix:t+0.6,
                    action:off ? "off":"point",reason:off ? "cancel":"move_received",
                    target:off ? nil:target,cameraContext:"fixed",streamEpoch:epoch))
            }
            let entered=DispatchSemaphore(value:0),release=DispatchSemaphore(value:0)
            let done=DispatchSemaphore(value:0)
            var mirrored=[Data](),completed=[String](),live=[Data]()
            let mirror=LatestFileExchange<P>(read:{nil},write:{ p in
                let bytes=try p.payload.get()
                if mirrored.isEmpty {entered.signal();release.wait()}
                mirrored.append(bytes)
            },completed:{ p,error in
                completed.append(error == nil ? p.request.action:"error")
                done.signal()
            })
            defer {release.signal();mirror.close()}
            func dispatch(_ p:P,accepted:Bool=true) {
                p.submit(to:mirror) { bytes in live.append(bytes);return accepted }
            }
            dispatch(packet(1000))
            check(entered.wait(timeout:.now()+2) == .success,"First file publication is blocked")
            for time in [1000.2,1000.4,1000.59] {dispatch(packet(time))}
            check(live.count==4,"Same-revision renewals reach the live transport during a stalled write")
            mirror.discardPendingWrite()
            dispatch(packet(1000.65,off:true))
            check(live.count==5 && done.wait(timeout:.now()) == .timedOut,
                "OFF reaches the live transport before any file completion")
            let wire=try live.map {try JSONDecoder().decode(R.self,from:$0)}
            check(wire.map(\.sentAtUnix)==[1000,1000.2,1000.4,1000.59,1000.65] &&
                  wire.allSatisfy{$0.expiresAtUnix==$0.sentAtUnix+0.6 && $0.producer==producer && $0.streamEpoch==epoch},
                  "Original decisions, identity and expiry on every renewal")
            check(wire.dropLast().allSatisfy{$0.sequence==85 && $0.action=="point" && $0.target==target} &&
                  wire.last?.action=="off" && wire.last?.sequence==86 && wire.last?.target==nil,
                  "No reordering, target carryover or retiming across cancellation")
            release.signal()
            for _ in 0..<2 {check(done.wait(timeout:.now()+2) == .success,"Mirror drained")}
            check(mirrored==[live[0],live[4]] && completed==["point","off"] && live.count==5,
                  "Only the in-flight request and newest OFF complete, with identical bytes and no live replay")
            dispatch(packet(1000.8,off:true),accepted:false)
            check(done.wait(timeout:.now()+2) == .success && live.count==6 &&
                  mirrored.last==live.last && completed.last=="off",
                  "A refused datagram still mirrors, with no delayed live retry")
            dispatch(packet(.nan))
            check(done.wait(timeout:.now()+2) == .success && completed.last=="error" &&
                  live.count==6 && mirrored.count==3,"Encoding failure follows normal completion without sending")
        }
        // Race the first worker after invalidation against session activation.
        // A missing second epoch event on its own is never proof of a join.
        for tracing in [false,true] {
            for issued in [false,true] {
                let owner=UUID(),c=C(producer:owner,streamEpoch:UUID(),automatic:true)
                let session=C.PlaySession(source:"ai",session:UUID(),size:19)
                var now=0.0
                func send(_ event:C.Event,_ frames:Bool=false)->C.Transition {
                    now+=0.01
                    return c.reduce(event,input:.init(now:now,wall:1000+now,driver:nil,
                        streamEpoch:c.streamEpoch,frameAuthorityActive:frames,statusBytes:nil,
                        provenance:nil,tracing:tracing))
                }
                func receipts(_ t:C.Transition,_ name:String)->[[String:String]] {
                    t.effects.compactMap {
                        if case let .trace(n,fields,_)=$0,n==name { return fields }
                        return nil
                    }
                }
                let tag="camera_session_joined_without_frames"
                let initial=request(send(.enabled(true)))
                let invalid=send(.invalidateCamera("cancel"),true)
                let first=request(invalid)
                check(first.streamEpoch != initial.streamEpoch && first.sequence==initial.sequence+1,"Invalidation")
                let join=send(.playSession(session),issued)
                let final=request(join)
                check((first.streamEpoch != final.streamEpoch)==issued,"Only issued frames force retirement")
                check(final.sequence==first.sequence+(issued ? 2:1),"Exact session revision")
                check(final.action=="off" && final.target==nil && final.reason=="camera_unverified","Join stays dark")
                check(receipts(join,"camera_authority_epoch_changed").count==(tracing && issued ? 1:0),"Epoch trace")
                if tracing && !issued {
                    let expect=["producer":owner.uuidString,"streamEpoch":c.streamEpoch.uuidString,
                        "session":session.session.uuidString,"source":"ai","size":"19",
                        "previousSequence":String(first.sequence),"sequence":String(final.sequence)]
                    check(receipts(join,tag)==[expect],"Single-epoch session receipt")
                    if case let .trace(name,_,_)=join.effects.first {check(name==tag,"Precedes publication")}
                    else {preconditionFailure("Session proof precedes IO")}
                    print("SESSION_RECEIPT "+String(decoding:try JSONEncoder().encode(expect),as:UTF8.self))
                } else {check(receipts(join,tag).isEmpty,"No speculative join")}
                check(receipts(send(.playSession(session)),tag).isEmpty,"Duplicate session")
                check(receipts(send(.playSession(nil)),tag).isEmpty,"Pause")
                _=send(.enabled(false))
                check(receipts(send(.playSession(session)),tag).isEmpty,"Disabled")
            }
        }
        for cancellation in ["disable","retarget","pause","stream"] {
            let c=C(producer:UUID(),streamEpoch:UUID(),automatic:true)
            var now=100.0,wall=1000.0
            func send(_ event:C.Event)->C.Transition {
                now+=0.01;wall+=0.01
                return c.reduce(event,input:.init(now:now,wall:wall,driver:nil,streamEpoch:c.streamEpoch,
                    frameAuthorityActive:false,statusBytes:nil,provenance:nil))
            }
            let session=C.PlaySession(source:"ai",session:UUID(),size:19)
            _ = send(.playSession(session))
            let old=request(send(.enabled(true)))
            let completion=send(.publicationCompleted(old,error:nil))
            check(published(completion).count==1,"Current publication completion is observable")
            let mutation:C.Event
            switch cancellation {
            case "disable":mutation = .enabled(false)
            case "retarget":mutation = .target(.init(source:"ai",session:session.session,moveNumber:2,size:19,row:9,col:9,black:false,decisionReceivedAtUnix:wall))
            case "pause":mutation = .playSession(nil)
            default:mutation = .streamChanged
            }
            let current=request(send(mutation)),sequence=c.sequence,message=c.message
            check(current.action=="off" && current.sequence>old.sequence,"Cancellation emits a newer OFF request: \(cancellation)")
            for error in [nil,"late cancelled write failure"] as [String?] {
                let late=send(.publicationCompleted(old,error:error))
                check(late.effects.isEmpty,"Old successful/failed worker completion cannot emit effects: \(cancellation)")
                check(c.sequence==sequence && c.message==message,"Old completion cannot mutate new operation state: \(cancellation)")
            }
            let currentCompletion=send(.publicationCompleted(current,error:nil))
            check(published(currentCompletion).first?.sequence==current.sequence,"Stale-result fencing does not discard required current OFF completion: \(cancellation)")
        }
        do {
            let c=C(producer:UUID(),streamEpoch:UUID(),automatic:false)
            func send(_ event:C.Event)->C.Transition {
                c.reduce(event,input:.init(now:100,wall:1000,driver:nil,streamEpoch:c.streamEpoch,
                    frameAuthorityActive:false,statusBytes:nil,provenance:nil))
            }
            let current=request(send(.enabled(true)))
            var json=try JSONSerialization.jsonObject(with:JSONEncoder().encode(current)) as! [String:Any]
            for (field,value) in [("producer",UUID().uuidString),("streamEpoch",UUID().uuidString),("action","point")] {
                var foreign=json;foreign[field]=value
                let request=try JSONDecoder().decode(R.self,from:JSONSerialization.data(withJSONObject:foreign))
                check(send(.publicationCompleted(request,error:nil)).effects.isEmpty,"Current numeric revision cannot borrow foreign \(field)")
            }
            json["sequence"]=current.sequence+1
            let future=try JSONDecoder().decode(R.self,from:JSONSerialization.data(withJSONObject:json))
            check(send(.publicationCompleted(future,error:nil)).effects.isEmpty,"Future revision cannot advance coordinator")
            check(published(send(.publicationCompleted(current,error:nil))).count==1,"Genuine completion remains admitted after foreign results")
        }
        do {
            let c=C(producer:UUID(),streamEpoch:UUID(),automatic:false)
            func send(_ event:C.Event)->C.Transition {
                c.reduce(event,input:.init(now:100,wall:1000,driver:nil,streamEpoch:c.streamEpoch,
                    frameAuthorityActive:false,statusBytes:nil,provenance:nil))
            }
            check(!c.requiresDriverObservation,"Never-enabled coordinator does not acquire driver status")
            let old=request(send(.enabled(true)))
            let off=request(send(.enabled(false)))
            check(off.action=="off" && c.phase == .disabled && c.requiresDriverObservation,
                  "Cancellation before first publication retains its pending OFF obligation")
            _ = send(.publicationCompleted(old,error:nil))
            check(c.requiresDriverObservation,"Old success cannot clear a newer pending OFF")
            _ = send(.publicationCompleted(off,error:"write failed"))
            check(c.requiresDriverObservation,"Write failure cannot discard pending revocation")
            let target=C.Target(source:"ai",session:UUID(),moveNumber:1,size:19,row:9,col:9,black:false,decisionReceivedAtUnix:1000)
            let newer=request(send(.target(target)))
            check(newer.action=="off" && newer.sequence>off.sequence,"Disabled retarget still supersedes an unpublished revocation")
            _ = send(.publicationCompleted(off,error:nil))
            check(c.requiresDriverObservation,"Late OFF success cannot clear its successor")
            _ = send(.publicationCompleted(newer,error:nil))
            check(!c.requiresDriverObservation,"Successful current dark publication releases idle acquisition")
            check(send(.target(nil)).effects.isEmpty && c.phase == .disabled,
                  "A settled disabled target change creates no IO while committing idle phase")
            check(send(.tick).effects.isEmpty,"Settled disabled heartbeat produces no effects")
        }
        do {
            let c=C(producer:UUID(),streamEpoch:UUID(),automatic:false)
            func send(_ event:C.Event,active:Bool=true,tracing:Bool=true)->C.Transition {
                c.reduce(event,input:.init(now:100,wall:1000,driver:nil,streamEpoch:c.streamEpoch,
                    frameAuthorityActive:active,statusBytes:nil,provenance:nil,tracing:tracing))
            }
            func epochs(_ t:C.Transition)->[[String:String]] {
                t.effects.compactMap {if case let .trace(name,fields,_ )=$0,name=="camera_authority_epoch_changed" {return fields};return nil}
            }
            let old=c.streamEpoch
            let transition=send(.invalidateCamera("alignmentNeedsRecovery"))
            let event=epochs(transition)
            check(event.count==1 && event[0]["cause"]=="alignmentNeedsRecovery" &&
                  event[0]["oldEpoch"]==old.uuidString && event[0]["newEpoch"]==c.streamEpoch.uuidString,
                  "Actual revocation retains its caller and exact epoch boundary")
            check(c.phase == .disabled && !c.enabled && c.target==nil,
                  "Diagnostic revocation must not grant actuator or game authority")
            check(epochs(send(.invalidateCamera("idle"),active:false)).isEmpty,
                  "No epoch event is invented when no broker authority exists")
            check(epochs(send(.invalidateCamera("disabled trace"),tracing:false)).isEmpty,
                  "Disabled tracing produces no diagnostic effect")
            let bounded=epochs(send(.invalidateCamera("a"+String(repeating:"\u{301}",count:1000))))
            check(bounded.count==1 && bounded[0].values.allSatisfy{$0.utf8.count<=512},
                  "Caller diagnostics must remain within bounded trace payload limits")
        }
        do {
            let c=C(producer:UUID(),streamEpoch:UUID(),automatic:false)
            func send(_ event:C.Event)->C.Transition {
                c.reduce(event,input:.init(now:100,wall:1000,driver:nil,streamEpoch:c.streamEpoch,
                    frameAuthorityActive:false,statusBytes:nil,provenance:nil))
            }
            let session=C.PlaySession(source:"ai",session:UUID(),size:19)
            let target=C.Target(source:"ai",session:session.session,moveNumber:7,size:19,row:8,col:9,
                black:true,decisionReceivedAtUnix:999)
            _=send(.playSession(session));_=send(.enabled(true));_=send(.target(target))
            let accepted=send(.acceptedPoint(target))
            let acceptedRequest=accepted.effects.compactMap {effect -> R? in
                if case let .publish(value)=effect{return value};return nil
            }.first
            check(acceptedRequest?.action=="off" && acceptedRequest?.reason != "point_accepted" && acceptedRequest?.completedTarget==nil && c.target==nil,
                  "An OFF request never claims a completed standby transition")

            let next=C.Target(source:"ai",session:session.session,moveNumber:8,size:19,row:8,col:10,
                black:false,decisionReceivedAtUnix:1000)
            _=send(.target(next))
            _=send(.acceptedPoint(target))
            check(c.target==next,"A stale completion cannot retire a successor")
            let cleared=send(.target(nil)).effects.compactMap {effect -> R? in
                if case let .publish(value)=effect{return value};return nil
            }.first
            check(cleared?.reason != "point_accepted" && cleared?.completedTarget==nil,"A mismatched acceptance cannot mark a later point complete")
        }
        print("PASS \(checks) coordinator publication completion checks; no IO or devices")
    }
}
