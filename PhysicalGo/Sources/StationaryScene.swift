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
    private let centers:[Int]
    // Fixed 1080p installation. This tolerance applies only to a held cue.
    // Reacquisition and the next point use the normal alignment checks.
    private static let holdLimitPixels=1.5

    init?(image:GrayFrame,grid:BoardCalibration,epoch:UUID,frameID:UInt64,captured:Double,revision:Int,sequence:Int?) {
        guard captured.isFinite,captured>=0,let rim=StationaryRim(reference:image,grid:grid),
              let check=rim.measure(image),check.maximumPixels<=0.5,check.residualCells<=0.025 else {return nil}
        // Keep all the wood, plus a margin beyond the physical perimeter.
        // A change in the room outside this region has no placement meaning.
        let cols=(image.width+15)/16
        var inside=[Int]()
        for y in 0..<(image.height/16) {
            for x in 0..<(image.width/16) {
                let center=ImagePoint(x:Double(x*16+8)/Double(image.width-1),
                                      y:Double(y*16+8)/Double(image.height-1))
                guard let spot=grid.gridPoint(for:center) else {return nil}
                if (-1.25...19.25).contains(spot.x),(-1.25...19.25).contains(spot.y) {
                    inside.append(y*cols+x)
                }
            }
        }
        guard !inside.isEmpty else {return nil}
        centers=inside
        self.grid=grid;self.epoch=epoch;self.frameID=frameID;self.captured=captured
        self.revision=revision;self.sequence=sequence;self.image=image;self.rim=rim
    }

    func inspect(_ current:GrayFrame)->Reading? {
        guard let score=CameraTileDifference.compare(current:.init(pixels:current.pixels,width:current.width,height:current.height),
            previous:nil,reference:.init(pixels:image.pixels,width:image.width,height:image.height)).reference else {return nil}
        // One edge can fluctuate strongly. Require spatial support in
        // board coordinates. Hand, lighting and dot checks stay independent.
        let columns=(current.width+15)/16
        let sums=score.tileSums
        var changed=false,total=0
        for i in centers {
            total+=Int(sums[i])
            guard i%columns>0,i>columns else {continue}
            if score.peakTileMean>36 {
                let top=Int(sums[i-columns-1])+Int(sums[i-columns])
                let bottom=Int(sums[i-1])+Int(sums[i])
                if top+bottom>36*1024 {changed=true;break}
            }
            if score.peakTileMean>18,i%columns>=3,i>=columns*3+3 {
                var area=0
                for row in 0..<4 {
                    let end=i-row*columns
                    area+=Int(sums[end])+Int(sums[end-1])+Int(sums[end-2])+Int(sums[end-3])
                }
                if area>18*4096 {changed=true;break}
            }
        }
        if total>8*256*centers.count {changed=true}
        let edge=rim.measure(current)
        let reason:String
        if let edge {
            if edge.residualCells>0.025 {reason="rim_disagreement"}
            else if edge.maximumPixels>Self.holdLimitPixels {reason="rim_movement"}
            else {reason=changed ? "scene_change":"stationary_scene"}
        } else {reason="rim_missing"}
        return Reading(peak:score.peakTileMean,mean:score.mean,rim:edge,reason:reason)
    }
}
