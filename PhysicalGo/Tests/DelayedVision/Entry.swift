@testable import PhysicalGoTestRuntime
import Foundation

extension Replay {
    // Isolate outline-only entry independently of the eventual Vision verdict.
    // Use the real sampled pixels, before and after a withheld observation.
    static func edgeEntries(_ sets:[SetOfPhotos]) throws {
        let clear=HandMotionPose(hands:[])
        let source="cameraPresentation"
        for (name,references,expected) in [
            ("fulllab42694F8E",[30,164,173],[174:false,175:true,176:true]),
            ("fulllab96FE768D",[139],[148:false,149:true]),
            // Continuous playback used these earlier clear references.
            // While Vision is pending keep the unmasked crossing veto.
            ("fulllab96FE768D",[131],[148:false,149:true]),
            ("fulllab69B81321",[194],[234:false]),
            // A low-contrast hand has a thin core over the rim but
            // extends several intervals onto the board. The other clip
            // shows a broad shallow strip brightening after withdrawal.
            ("9C7C7B15",[291],[294:false,297:true]),
            ("fulllab9B3F15EE",[236],[237:false,245:false,253:false,260:false]),
            ("C18",[239],[31401:false,31411:false,31429:false,31434:false])] {
            let batch=sets.first{$0.name==name}!
            let photos=[batch.base]+batch.images.map{$0.row}
            for direct in [true,false] {
                var views=[Int:HandOutlineFrame]()
                for id in references+Array(expected.keys) {
                    let p=photos.first{$0.frameID==id}!
                    let image=try p.load()
                    let pixels:BoardPatchSource
                    if direct {pixels=StationaryPixels(image)!}
                    else {pixels=GrayFrame(image:image,includeColor:true,retainCameraSource:true)!}
                    views[id]=HandOutlineSampling.sample(pixels,calibration:p.calibration,boundary:measured)
                }
                for ref in references {
                    var base=Outline()
                    for j in 0...3 {
                        _=base.observe(views[ref]!,pose:clear,at:0.1*Double(j),source:source,requireResolvedPose:true)
                    }
                    precondition(!base.checkpoint.active && base.checkpoint.background != nil)
                    for id in expected.keys.sorted() {
                        let sample=views[id]!,want=expected[id]!
                        var cold=base
                        let crossing=base.assessStoneMasks(sample) != .unnecessary
                        let observed=cold.observe(sample,pose:clear,at:0.4,source:source,requireResolvedPose:true)
                        print("edge",name,ref,id,direct ? "direct":"gray","crossing",crossing,"track",observed.reason)
                        let shadow=(name=="fulllab96FE768D" && ref==131 && id==148) ||
                            (name=="fulllab69B81321" && id==234)
                        precondition(crossing==(want || shadow))
                        precondition(observed.obstructed==want && cold.checkpoint.active==want)
                        if shadow {
                            var pending=base
                            let unknown=pending.observe(sample,pose:nil,at:0.4,source:source,requireResolvedPose:true)
                            precondition(unknown.obstructed==nil && unknown.estimate==nil)
                            precondition(cold.checkpoint.temporal?.references.isEmpty==true)
                        }
                        var missing=base
                        let withheld=missing.interruptWithdrawal()
                        precondition(withheld.obstructed==nil && withheld.estimate==nil)
                    }
                    if expected[175] != nil {
                        precondition(base.observe(views[174]!,pose:clear,at:0.4,source:source).obstructed==false)
                        precondition(base.observe(views[175]!,pose:clear,at:0.433,source:source).obstructed==true)
                    }
                }
            }
        }
    }
}
