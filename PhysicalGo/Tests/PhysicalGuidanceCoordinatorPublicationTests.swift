import Foundation

/// Tests delayed file-worker acknowledgements at the pure coordinator boundary.
/// This complements facade reentry tests; no filesystem or hardware worker runs.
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
        print("PASS \(checks) coordinator publication completion checks; no IO or devices")
    }
}
