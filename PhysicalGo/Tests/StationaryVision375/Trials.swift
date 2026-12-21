@testable import PhysicalGoTestRuntime
import CoreGraphics
import AVFoundation
import Foundation
struct Trials {
    let ctx:Context
    let frames:[CVPixelBuffer]
    let lit,dark:CGImage
    init(_ ctx:Context,_ frames:[CVPixelBuffer]){
        self.ctx=ctx;self.frames=frames
        lit=CameraFrameImage.copyBGRA(frames[0])!
        dark=CameraFrameImage.copyBGRA(loadFrames(maximum:1)[0])!
    }
    func setup(_ route:String)->TestLane {
        let lane=TestLane(ctx,lit,dark)
        for _ in 0..<8 {
            _=lane.inspect(lit,route,now()-0.035,wall()-0.035,nil)
        }
        return lane
    }
    func controls(_ cases:[(String,Int,CGImage)],audit:Bool=false) {
        let full=Audit(ctx)
        for route in (audit ? ["rim","warp"] : ["old","warp","rim"]) {
            let lane=setup(route)
            var state=lane.outline
            var checked=now()
            for (kind,id,cg) in cases {autoreleasepool {
                lane.outline=state
                // Each perturbation branches from a recent independently
                // checked reference. Never reuse an expired tracker snapshot.
                if now()-checked>0.24 {
                    for _ in 0..<6 {_=lane.inspect(lit,route,now()-0.035,wall()-0.035,nil)}
                    state=lane.outline
                    checked=now()
                }
                let stamp=now()-0.035
                var r=lane.inspect(cg,route,stamp,wall()-0.035,nil)
                if audit && !(r["pass"] as! Bool) {r["full"]=full.check(cg,stamp,r)}
                r["kind"]=kind;r["id"]=id;output(r)
            }}
        }
    }
    // Count nominal 30 Hz periods from original deadlines. Never assign
    // a future period or process a backlog. Each check owns its whole turn.
    func paced(_ route:String,_ duration:Double){
        let lane=setup(route)
        var history=[[String:Any]]();history.reserveCapacity(4000)
        let start=now(),unixStart=wall()
        var last = -1, previous:Double?, previousWall:Double?
        while now()<start+duration {
            let due=start+Double(last+1)/30
            if due-now()>0 {Thread.sleep(until:Date(timeIntervalSinceNow:max(0,due-now())))}
            let entry=now()
            let n=Int(floor((entry-start)*30))
            if n<=last {continue}
            if Double(n)/30>=duration {break}
            let t=start+Double(n)/30-0.035,w=unixStart+Double(n)/30-0.035
            autoreleasepool {
                let cg=CameraFrameImage.copyBGRA(frames[n%frames.count])!
                var r=lane.inspect(cg,route,t,w,previous)
                let finish=now(),u=wall()
                let age=max(finish-t,u-w)
                let good=(r["pass"] as! Bool) && age<0.24
                r["eligible"]=good;r["receiptAge"]=age*1000
                r["prior"]=previous.map{max(finish-$0,u-previousWall!)*1000} ?? -1
                r["capture"]=t;r["wall"]=w;r["finish"]=finish;r["endWall"]=u
                r["kind"]="paced";r["index"]=n;r["skipped"]=n-last-1
                r["service"]=(finish-entry)*1000
                previous=good ? t:nil;previousWall=good ? w:nil
                history.append(r)
            }
            last=n
        }
        history.forEach(output)
    }
}
