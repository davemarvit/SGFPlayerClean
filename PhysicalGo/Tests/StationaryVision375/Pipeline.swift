@testable import PhysicalGoTestRuntime
import Foundation
import CoreGraphics

final class Work<T>: @unchecked Sendable {
    private var result:T?
    private var begin=0.0,end=0.0
    let start=now()
    private let group=DispatchGroup()
    init(_ f:@escaping ()->T?) {
        group.enter()
        DispatchQueue.global(qos:.userInitiated).async { [self] in
            begin=now();result=f();end=now();group.leave()
        }
    }
    func read(_ limit:Double)->T? {
        guard group.wait(timeout:.now()+max(0,limit-now())) == .success,end<limit else {return nil}
        return result
    }
    func drain()->Double {group.wait();return (end-begin)*1000}
}
final class TestLane {
    let ctx:Context,baseline:BGRA,dark:BGRA,grid:BoardCalibration
    let check:Registration,edge:DirectRim,dot:VerifiedDotMonitor.Patch
    let original:StationaryScene
    let empty:HandOutlineTracker.EmptyReference
    var outline=HandOutlineTracker()
    init(_ ctx:Context,_ lit:CGImage,_ unlit:CGImage) {
        self.ctx=ctx;grid=ctx.snapshot.calibration
        check=Registration(anchor:lit,grid:grid)
        baseline=BGRA(lit)!;dark=BGRA(unlit)!
        edge=DirectRim(reference:baseline,grid:grid)!
        original=StationaryScene(image:GrayFrame(image:lit)!,grid:grid,epoch:UUID(),frameID:1,captured:1,revision:1,sequence:1)!
        empty=HandOutlineSampling.emptyReference(GrayFrame(image:ctx.snapshot.image)!,grid:ctx.snapshot.referenceCalibration)
        dot=VerifiedDotMonitor.Patch(lit,calibration:grid,target:ctx.target)!
        precondition(dot.compare(VerifiedDotMonitor.Patch(unlit,calibration:grid,target:ctx.target)!)?.changed==true)
    }
    // Experimental decisions only. Never connect this path to live clearance.
    func inspect(_ cg:CGImage,_ route:String,_ stamp:Double,_ unix:Double,_ prior:Double?)->[String:Any] {
        let start=now()
        let pose=Work{[grid] in BoardHandDetector.pose(image:cg,calibration:grid)}
        let registration=route=="warp" ? Work{[check] in check.drift(cg,projective:true)}:nil
        let patch=VerifiedDotMonitor.Patch(cg,calibration:grid,target:ctx.target)
        let dotOK=patch.flatMap{dot.compare($0)}?.changed==false
        let sample:HandOutlineFrame
        var movement = -1.0,peak = -1.0,mean = -1.0,visible=false
        let boundary=ctx.perimeter.boundary!
        if route=="old" {
            let frame=GrayFrame(image:cg)!
            let read=original.inspect(frame)
            movement=read?.rim?.maximumPixels ?? -1
            visible=read?.stable==true && BoardDetector.stableReferenceLight(frame:frame,reference:reference,calibration:grid,referenceCalibration:ctx.snapshot.referenceCalibration)
            sample=HandOutlineSampling.sample(frame,calibration:grid,boundary:boundary)
        } else {
            let frame=BGRA(cg)!
            let diff=frame.difference(baseline)
            let unlit=frame.difference(dark)
            mean=diff.mean;peak=diff.peak
            visible=mean<=8 && !diff.changed && unlit.mean<=8
            if route=="rim" {
                let reading=edge.measure(frame)
                movement=reading?.maximumPixels ?? -1
                visible=visible && (reading?.residualCells ?? 1)<=0.025
            }
            sample=DirectSampling.sample(frame,calibration:grid,boundary:boundary)
        }
        let local=now()
        var cutoff=min(start+0.100,stamp+0.230)
        if let prior,prior+0.230>start {cutoff=min(cutoff,prior+0.230)}
        let hand=pose.read(cutoff)
        let clear=hand?.obstructed(size:19,boundary:boundary)==false
        let mask=outline.assessStoneMasks(sample)
        var noFit=true
        if case .required=mask {noFit=false}
        let tracked=hand==nil ? outline.interruptWithdrawal() : outline.observe(sample,pose:hand,at:stamp,source:"cameraPresentation",emptyReference:empty,requireResolvedPose:true)
        if let registration {movement=registration.read(min(stamp+0.230,start+0.100)) ?? -1}
        let t=now()
        let age=max(t-stamp,wall()-unix)
        let ok=age>=0 && age<0.240 && dotOK && visible && movement>=0 && movement<=1.5 && clear && noFit && tracked.obstructed==false
        // Drain any late worker before another fixture to bound work.
        let poseTime=pose.drain(),regTime=registration?.drain() ?? -1
        return ["route":route,"elapsed":(t-start)*1000,"age":age*1000,"local":(local-start)*1000,"handMS":poseTime,"registrationMS":regTime,"move":movement,"dot":dotOK,"visible":visible,"peak":peak,"mean":mean,"poseClear":clear,"outline":tracked.obstructed==false,"fit":noFit,"pass":ok,"timeout":hand==nil,"at":t]
    }
    lazy var reference=GrayFrame(image:ctx.snapshot.image)!
}
