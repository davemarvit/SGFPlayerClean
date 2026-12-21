import Foundation

/// Recognition demand only. No safety, control, game or shadow authority.
/// The comparison worker supplies grayscale pixels after safety publication.
/// Comparison runs on the full recognition worker, outside the handoff lock.
final class PlacementRecognition: @unchecked Sendable {
    typealias Broker = PhysicalLaserFrameBroker
    typealias Frame = Broker.Frame
    struct Context:Equatable {
        let game:UUID
        let setup:String
        let revision:Int
        let reference:UUID
        let cells:[Occupancy]
    }
    private struct Sample {
        let frame:Frame
        let context:Context
        let image:CameraTileDifference.Plane
        let grid:BoardCalibration
        let stationary:Bool
    }
    private struct Pair {
        let scope:VerifiedDotMonitor.Scope
        let dark:Sample
        let lit:Sample
    }
    private let lock=NSLock()
    private var recent=[Sample]()
    private var generation:UInt64=0
    // The following fields only belong to the serial full worker.
    private var version:UInt64=0
    private var dark:Sample?
    private var pair:Pair?
    private var last:Frame?

    func invalidate() {
        lock.lock();defer {lock.unlock()}
        generation &+= 1;recent.removeAll()
    }
    func observe(_ frame:Frame,context:Context,image:GrayFrame?,safety:CameraAnalysisPipeline.CameraSafety) {
        // A missing hand result on an otherwise verified stationary view
        // cannot provide a sample. Keep both original images for comparison
        // with the next independently checked view of this same cue.
        if image != nil,safety.handObstructed==nil,safety.handExit==nil,
           safety.poseUnavailable == .poseTimeout || safety.poseUnavailable == .poseSlotBusy,
           safety.lightweightHeartbeat,safety.heartbeatDetail=="stationary_scene",
           safety.brokerCalibration?.size==19,safety.alignmentRejection==nil,
           safety.analysisUnavailable==nil,safety.lightingBlocked==false,
           !safety.exposureFailure,!safety.possibleBoardShift {
            lock.lock();recent.removeAll();lock.unlock()
            return
        }
        guard let image,let grid=safety.brokerCalibration,grid.size==19,
              safety.handObstructed==false,safety.handExit==nil,safety.lightingBlocked==false,
              !safety.exposureFailure,!safety.possibleBoardShift,safety.analysisUnavailable==nil,
              safety.poseUnavailable==nil,safety.alignmentRejection==nil else {invalidate();return}
        let sample=Sample(frame:frame,context:context,
            image:.init(pixels:image.pixels,width:image.width,height:image.height),
            grid:grid,stationary:safety.lightweightHeartbeat && safety.heartbeatDetail=="stationary_scene")
        lock.lock();defer {lock.unlock()}
        recent.append(sample)
        if recent.count>8 {recent.removeFirst()}
    }

    /// Only a small, local change at the nominated intersection may
    /// distinguish the two originals. Every subsequent view must also
    /// match the lit image everywhere, including the dot and target.
    private static func agreesWithDark(_ delta:CameraTileDifference.Result,_ dark:Sample,point:Int)->Bool {
        let width=dark.image.width,height=dark.image.height
        let columns=(width+15)/16
        let target=dark.grid.point(col:Double(point%19),row:Double(point/19))
        let cx=target.x*Double(width-1),cy=target.y*Double(height-1)
        guard cx.isFinite,cy.isFinite else {return false}
        if delta.peakTileMean<=12 {return true}
        for (i,total) in delta.tileSums.enumerated() {
            let x=(i%columns)*16,y=(i/columns)*16
            let count=min(16,width-x)*min(16,height-y)
            guard count>0 else {return false}
            if Int(total)>12*count && (abs(Double(x+8)-cx)>18 || abs(Double(y+8)-cy)>18) {return false}
        }
        return true
    }

    func quiet(_ ticket:Broker.WorkerTicket,context:Context,point:Int?,now:Double,wall:Double)->Bool {
        let f=ticket.frame
        lock.lock()
        let samples=recent,epoch=generation
        lock.unlock()
        if version != epoch || last?.streamEpoch != f.streamEpoch {
            dark=nil;pair=nil;last=nil;version=epoch
        }
        defer {last=f}
        guard !ticket.alignmentNeedsRecovery,context.cells.count==361,!context.cells.contains(.uncertain),
              f.freshPresentation(now:now,wall:wall),f.arrivedAtUptime<=now else {
            pair=nil;return false
        }
        // The full worker may arrive before publication, or the hand check
        // may time out. Neither can skip recognition or create a baseline.
        guard let current=samples.last(where:{$0.frame==f && $0.context==context}) else {
            if pair?.scope != ticket.placementScope || pair?.lit.context != context ||
                ticket.placementProof==nil || ticket.darkStandby {pair=nil}
            return false
        }
        if ticket.darkStandby && ticket.placementScope==nil && ticket.placementProof==nil {
            dark=current;pair=nil;return false
        }
        guard let point,context.cells.indices.contains(point),context.cells[point] == .empty,
              let scope=ticket.placementScope,scope.sequence==ticket.stationaryCueSequence,
              scope.context==ticket.context,scope.epoch==f.streamEpoch,scope.target.session==context.game,
              scope.target.size==19,scope.target.row==point/19,scope.target.col==point%19,
              let proof=ticket.placementProof,proof.id<f.frameID,proof.capturedAt<f.capturedAtUptime,
              let last,last.frameID<f.frameID,last.capturedAtUptime<f.capturedAtUptime,
              last.capturedAtUnix<f.capturedAtUnix else {pair=nil;return false}
        if pair?.scope != scope {
            pair=nil
            guard let dark,dark.context==context,dark.frame.streamEpoch==scope.epoch,
                  dark.frame.frameID<proof.id,let lit=samples.last(where:{
                    $0.context==context && $0.frame.streamEpoch==scope.epoch &&
                    $0.frame.frameID==proof.id && $0.frame.capturedAtUptime==proof.capturedAt
                  }),lit.frame.capturedAtUnix>dark.frame.capturedAtUnix,
                  (0..<10).contains(proof.capturedAt-dark.frame.capturedAtUptime),
                  (0..<10).contains(lit.frame.capturedAtUnix-dark.frame.capturedAtUnix),
                  let initial=CameraTileDifference.compare(current:lit.image,previous:nil,reference:dark.image).reference,
                  Self.agreesWithDark(initial,dark,point:point) else {return false}
            pair=Pair(scope:scope,dark:dark,lit:lit)
            self.dark=nil
        }
        guard let pair,current.stationary,pair.lit.context==context,proof.id>=pair.lit.frame.frameID,
              proof.capturedAt>=pair.lit.frame.capturedAtUptime,
              f.capturedAtUptime<last.capturedAtUptime+CameraFrameTimestamp.safetyMaximumAge,
              f.capturedAtUnix<last.capturedAtUnix+CameraFrameTimestamp.safetyMaximumAge else {return false}
        let comparison=CameraTileDifference.compare(current:current.image,previous:pair.lit.image,reference:pair.dark.image)
        guard let lit=comparison.previous,lit.peakTileMean<=12,let initial=comparison.reference,
              Self.agreesWithDark(initial,pair.dark,point:point) else {return false}
        lock.lock();defer {lock.unlock()}
        return generation==epoch
    }
}
