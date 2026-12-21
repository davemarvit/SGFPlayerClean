import Foundation

/// Fixed observation of an already registered board. No occupancy labels,
/// rolling reference, permission lifetime or authority to steer a new target.
struct StationaryScene {
    struct Request {
        // A requested check with missing evidence must fail closed.
        let scene:StationaryScene?
    }
    struct Reading {
        let peak:Double
        let mean:Double
        let rim:StationaryRim.Measurement?
        let reason:String
        var stable:Bool {reason=="stationary_scene"}
    }
    let grid:BoardCalibration
    let epoch:UUID
    let frameID:UInt64
    let captured:Double
    let revision:Int
    let sequence:Int?
    private let image:GrayFrame
    private let rim:StationaryRim

    init?(image:GrayFrame,grid:BoardCalibration,epoch:UUID,frameID:UInt64,captured:Double,revision:Int,sequence:Int?) {
        guard captured.isFinite,captured>=0,let rim=StationaryRim(reference:image,grid:grid),
              let check=rim.measure(image),check.maximumPixels<=0.5,check.residualCells<=0.025 else {return nil}
        self.grid=grid;self.epoch=epoch;self.frameID=frameID;self.captured=captured
        self.revision=revision;self.sequence=sequence;self.image=image;self.rim=rim
    }

    func inspect(_ current:GrayFrame)->Reading? {
        guard let score=CameraTileDifference.compare(current:.init(pixels:current.pixels,width:current.width,height:current.height),
            previous:nil,reference:.init(pixels:image.pixels,width:image.width,height:image.height)).reference else {return nil}
        // Screen substantial appearance changes. A single 16px block is
        // noisy at stone edges, so measure every overlapping 32px region
        // as well as gross local changes and the whole image. No dot mask.
        let columns=(current.width+15)/16
        let sums=score.tileSums
        var changed=score.mean>6 || score.peakTileMean>32
        if !changed && score.peakTileMean>22 {
            for i in sums.indices where i%columns>0 && i>columns {
                let top=Int(sums[i-columns-1])+Int(sums[i-columns])
                let bottom=Int(sums[i-1])+Int(sums[i])
                if top+bottom>22*1024 {changed=true;break}
            }
        }
        let edge=rim.measure(current)
        let reason:String
        if let edge {
            if edge.residualCells>0.025 {reason="rim_disagreement"}
            else if edge.maximumPixels>0.5 {reason="rim_movement"}
            else {reason=changed ? "scene_change":"stationary_scene"}
        } else {reason="rim_missing"}
        return Reading(peak:score.peakTileMean,mean:score.mean,rim:edge,reason:reason)
    }
}
