import Foundation

@main struct LatestCameraDeliveryTests {
    struct Frame:Equatable {
        let id:Int
        let captured:Double
        let arrived:Double
    }
    // Source-equivalent control for CameraCapture at 4cbe814: while the one
    // main callback is pending, captureOutput returns before accepting newer input.
    final class OldestPending {
        var pending:Frame?
        func offer(_ value:Frame) {if pending == nil {pending=value}}
    }
    static func main() {
        var checks=0
        func check(_ condition:@autoclosure ()->Bool,_ message:String) {
            checks += 1
            guard condition() else {print("FAIL: \(message)");exit(1)}
        }
        let slot=LatestCameraDelivery<Frame>(), legacy=OldestPending()
        let generation=slot.generation
        var callbacks=0,delivered:Frame?,oldDelivered:Frame?
        let producerDone=DispatchSemaphore(value:0)
        // This main thread cannot execute either queued main callback until the
        // producer has replaced all four newer inputs. No camera or UI is opened.
        DispatchQueue.global().async {
            for id in 0...4 {
                let frame=Frame(id:id,captured:100+Double(id)*0.1,arrived:100.01+Double(id)*0.1)
                legacy.offer(frame)
                if slot.offer(frame,generation:generation) {
                    DispatchQueue.main.async {
                        callbacks += 1
                        delivered=slot.take(generation:generation)
                    }
                }
            }
            DispatchQueue.main.async {oldDelivered=legacy.pending}
            producerDone.signal()
        }
        check(producerDone.wait(timeout:.now()+2) == .success,"producer must progress while main is blocked")
        check(delivered == nil && oldDelivered == nil,"main callbacks truly remained blocked")
        let deadline=Date().addingTimeInterval(2)
        while (delivered == nil || oldDelivered == nil) && Date()<deadline {RunLoop.main.run(until:Date().addingTimeInterval(0.001))}
        check(callbacks==1,"replacement must schedule exactly one main callback")
        check(oldDelivered?.id==0,"exact old gate control must retain first input")
        check(delivered?.id==4,"blocked main must resume with latest input")
        check(delivered?.captured==100+Double(4)*0.1 && delivered?.arrived==100.01+Double(4)*0.1,"replacement preserves original capture and arrival clocks")
        let replayRelease=100.45
        print(String(format:"blocked-main control: old capture age %.3fms; latest capture age %.3fms",(replayRelease-oldDelivered!.captured)*1000,(replayRelease-delivered!.captured)*1000))
        if CommandLine.arguments.contains("--require-latest-baseline") {
            check(oldDelivered?.id==4,"baseline retains oldest queued camera input (expected negative control)")
        }
        check(slot.take(generation:generation)==nil,"duplicate callback cannot redeliver input")
        let next=Frame(id:5,captured:100.5,arrived:100.51)
        check(slot.offer(next,generation:generation),"offer racing executing callback schedules successor")
        check(!slot.offer(.init(id:6,captured:100.6,arrived:100.61),generation:generation),"successor replacement does not add callback")
        check(slot.take(generation:generation)?.id==6,"successor newest input survives callback race")

        // Stop/restart and camera recovery each revoke an exact generation. An
        // old scheduled callback must not consume or clear a new stream payload.
        for transition in ["stop/restart","camera recovery"] {
            let old=slot.generation
            check(slot.offer(next,generation:old),"\(transition): old offer schedules")
            slot.invalidate()
            let fresh=slot.generation
            check(fresh != old,"\(transition): generation changes")
            check(slot.offer(.init(id:9,captured:101,arrived:101.01),generation:fresh),"\(transition): fresh callback schedules")
            check(!slot.offer(next,generation:old),"\(transition): in-flight obsolete producer rejected")
            check(slot.take(generation:old)==nil,"\(transition): old callback rejected")
            check(slot.take(generation:fresh)?.id==9,"\(transition): successor payload preserved")
        }
        // Coalescing never fabricates freshness. If input itself stops, the
        // unchanged downstream 600ms deadline still rejects the original clock.
        let fresh=slot.generation
        check(slot.offer(next,generation:fresh),"stale control schedules")
        let stale=slot.take(generation:fresh)!
        check(101.2-stale.captured>0.600,"long main/input stall remains stale, no timestamp renewal")

        // Exact retained payload count stays one even through a large burst.
        final class Lifetime {
            let onRelease:()->Void
            init(_ onRelease:@escaping ()->Void) {self.onRelease=onRelease}
            deinit {onRelease()}
        }
        let bounded=LatestCameraDelivery<Lifetime>()
        let boundedGeneration=bounded.generation
        var released=0,scheduled=0
        for _ in 0..<1000 {
            if bounded.offer(Lifetime({released += 1;_ = bounded.generation}),generation:boundedGeneration) {scheduled += 1}
        }
        check(scheduled==1 && released==999,"one retained pending value, release callbacks outside lock")
        bounded.invalidate()
        check(released==1000,"invalidation releases retained value outside lock")
        check(bounded.take(generation:boundedGeneration)==nil,"invalidated callback has no payload")
        print("Latest camera delivery: \(checks) checks passed")
    }
}
