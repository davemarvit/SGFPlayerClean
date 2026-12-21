@testable import PhysicalGoTestRuntime
import CoreGraphics
import Foundation
// Exercise production full recognition on changed images. Never publish authority.
// A new tracker for each case avoids learning from a synthetic movement.
final class Audit {
    let ctx:Context
    let reference:GrayFrame
    let anchor:AutoGridDetector.TrackingAnchor
    let epoch=UUID()
    var id:UInt64=0
    var comparisons=[[String:String]]()
    lazy var shadow=Shadow(record:{ [weak self] event,fields,_ in
        if event=="comparison"{self?.comparisons.append(fields)}
        return true
    })
    init(_ ctx:Context){
        self.ctx=ctx
        reference=GrayFrame(image:ctx.snapshot.image)!
        anchor=AutoGridDetector.trackingAnchor(frame:reference,calibration:ctx.snapshot.referenceCalibration)!
    }
    func check(_ cg:CGImage,_ at:Double,_ measured:[String:Any])->[String:Any] {
        id+=1
        let expected=ctx.game.verifiedPosition.cells
        let grid=ctx.snapshot.calibration
        let state=Shadow.State(game:ctx.game.id,move:176,lastPoint:ctx.game.moves[175].point,phase:"placing",setup:ctx.context,reference:reference.patchIdentity,expected:expected,settled:true,standby:true)
        let key=Shadow.Key(epoch:epoch,id:id,capture:at)
        let visible=measured["visible"] as! Bool
        let m=measured["move"] as! Double
        let good=visible && (0...1.5).contains(m)
        let hand:Bool?=(measured["outline"] as! Bool) && (measured["poseClear"] as! Bool) ? false:nil
        // A refusal is observational only. No converted direct image or permission.
        let evidence=Pipe.CameraSafety(aligned:good ? grid:nil,handObstructed:hand,exposureFailure:!visible,lightingBlocked:!visible)
        shadow.direct(key,state:state,image:nil,safety:evidence,validInput:true)
        shadow.dispatch(key,state:state,at:now())
        let input=Pipe.Input(target:cg,calibration:grid,threshold:0.13,reference:reference,referenceCalibration:ctx.snapshot.referenceCalibration,straighten:true,longAxisRows:true,checkStoneAspect:false,previousStoneCount:176,pendingAxis:nil,trackingAnchor:anchor,alignmentExpected:expected,checkAlignment:true,trackingState:EstablishedStoneTracker(),trackingExpected:expected,trackingContext:ctx.context,trackingManualPoints:[],trackingFresh:true,trackingTime:at,checkHands:true,printedGridCheck:.disabled,handTracking:HandOutlineTracker(),handTimestampSource:"cameraPresentation",emptyLighting:KnownEmptyLighting(),lightingContext:ctx.context,perimeter:ctx.perimeter,originalCaptureUptime:at)
        let result=Pipe.process(input)
        let end=now()
        let ok=result.aligned != nil && !result.safetyMovementDetected && !result.exposureFailure
        let n=result.rawResult?.readings.count ?? 0
        let tracked=result.trackedObservation?.readings.count ?? 0
        shadow.full(key,state:state,result:.init(raw:result.rawResult,hand:result.handObstructed,alignmentOK:ok,delivered:ok && tracked==361,press:false,black:1081.6057922059576,white:13405.427660168458),at:end)
        shadow.drainForTesting()
        let pair=comparisons.last
        return ["raw":n,"tracked":tracked,"same":result.rawResult?.capturedAt==at,"aligned":ok,"duration":(end-at)*1000,"paired":pair?["id"]==String(id) && pair?["matched"]=="true","audit":pair?["audit"] ?? "-"]
    }
}
