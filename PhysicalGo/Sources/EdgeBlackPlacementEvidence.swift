import Foundation

/// Independent current image evidence when a Black stone lies beside a corner.
/// A projected dome can lean into the corner's sampling window while the
/// corner itself and its other printed arm are still visible.
enum EdgeBlackPlacementEvidence {
    // Reference-backed confidence is a ratio of dark sample votes. A complete
    // independent rim can corroborate the reply when at least nine in ten
    // votes are dark, allowing a few specular or printed-rail sample outliers.
    static let minimumOccludedCornerConfidence=0.90

    static func supports(observation:BoardObservation,point:Int,verified:[String],
                         frame:GrayFrame,calibration:BoardCalibration)->Bool {
        let size=calibration.size
        guard size>2,observation.size==size,verified.count==size*size,verified.indices.contains(point),
              verified[point]=="empty",observation.readings.count==verified.count,observation.manualPoints.isEmpty,
              !observation.lightingBlocked,observation.handObstructed==false,
              !observation.coveredGridPoints.contains(point) else {return false}
        let row=point/size,col=point%size
        let aliases=Set(observation.trackedAssignments.keys).union(observation.trackedAssignments.values)
        let reading=observation.readings[point]
        guard reading.row==row,reading.col==col,reading.occupancy == .black,reading.confidence>=0.94,
              !aliases.contains(point) else {return false}
        let corners=[0,size-1,(size-1)*size,size*size-1]
        guard let corner=corners.first(where:{abs($0/size-row)+abs($0%size-col)==1}),verified[corner]=="empty",
              !aliases.contains(corner),!observation.coveredGridPoints.contains(corner) else {return false}
        let neighbor=observation.readings[corner]
        guard neighbor.row==corner/size,neighbor.col==corner%size,
              neighbor.occupancy == .uncertain || (neighbor.occupancy == .empty && neighbor.confidence<0.8) else {return false}

        let crossing=ImagePoint(x:Double(col),y:Double(row))
        let cornerCrossing=ImagePoint(x:Double(corner%size),y:Double(corner/size))
        let shapes=observation.footprints+observation.placementFits
        let own=shapes.filter{$0.row==row && $0.col==col}
        func separatesCrossings(_ shape:StoneFootprint)->Bool {
            shape.contains(crossing,padding:-0.08) && !shape.contains(cornerCrossing,padding:0.08)
        }
        guard let outline=own.max(by:{$0.quality<$1.quality}),outline.quality>=0.83,
              own.allSatisfy({
                  (0.36...0.60).contains($0.radiusCol) && (0.36...0.65).contains($0.radiusRow) &&
                  hypot($0.center.x-crossing.x,$0.center.y-crossing.y)<=0.36 &&
                  separatesCrossings($0)
              }),
              !shapes.contains(where:{$0.row==corner/size && $0.col==corner%size || $0.contains(cornerCrossing,padding:0.08)}),
              !observation.centeringEvidence.contains(where:{
                  $0.shape.row*size+$0.shape.col==point || $0.shape.row*size+$0.shape.col==corner ||
                      $0.shape.contains(cornerCrossing,padding:0.08)
              }),
              let surface=KnownPendingWhiteEvidence.surface(frame,calibration,at:point),surface.mean<=0.45*255,
              !KnownPendingWhiteEvidence.hasExposedRail(frame,calibration,at:point),
              let rim=OccupiedStoneOutline.fit(frame:frame,calibration:calibration,point:point,minimumContrast:0.018),
              rim.quality>=11.0/12,PhysicalBoardTransitionEvidence.supportsCenteredOutline(rim,at:crossing),
              separatesCrossings(rim),
              hypot(outline.center.x-rim.center.x,outline.center.y-rim.center.y)<=0.24 else {return false}
        return visibleCorner(frame,calibration,corner:cornerCrossing,toward:crossing)
    }

    enum OccludedCornerDecision: String {
        case confirmed, invalidObservation, unverifiedReply, awayFromCorner, unverifiedCorner
        case weakBlackBody, establishedBlackUnclear, cornerNotWeak, trackedAlias, coveredCrossing
        case competingCenteringShape, darkSurfaceMissing, exposedRail, rimMissing, rimIncomplete
        case rimOffCenter, rimReachesNeighbor, competingOutline, cornerWoodMissing
        case cornerWoodChanged, priorReplyUnchanged
    }

    /// At a corner bordered by an established Black stone, its shadow can
    /// hide the printed arm. Check the unoccluded exterior wood beside that
    /// arm and require a complete, independently centered rim at the reply.
    static func occludedCornerReply(observation:BoardObservation,point:Int,verified:[String],
                                    frame:GrayFrame,calibration:BoardCalibration,
                                    prior:(GrayFrame,BoardCalibration)?)->OccludedCornerDecision {
        let size=calibration.size
        guard size>2,observation.size==size,verified.count==size*size,verified.indices.contains(point),
              observation.readings.count==verified.count,observation.manualPoints.isEmpty,
              observation.handObstructed==false,!observation.lightingBlocked else {return .invalidObservation}
        guard verified[point]=="empty" else {return .unverifiedReply}
        let row=point/size,col=point%size
        let corners=[0,size-1,(size-1)*size,size*size-1]
        guard let corner=corners.first(where:{abs($0/size-row)+abs($0%size-col)==1}) else {return .awayFromCorner}
        guard verified[corner]=="empty" else {return .unverifiedCorner}
        let crossing=ImagePoint(x:Double(col),y:Double(row))
        let cornerCrossing=ImagePoint(x:Double(corner%size),y:Double(corner/size))
        let dx=col-corner%size,dy=row-corner/size
        let inwardX=dy==0 ? 0:(corner%size==0 ? 1:-1)
        let inwardY=dx==0 ? 0:(corner/size==0 ? 1:-1)
        let established=corner+inwardX+size*inwardY
        let reading=observation.readings[point],other=observation.readings[established]
        let cornerReading=observation.readings[corner]
        let aliases=Set(observation.trackedAssignments.keys).union(observation.trackedAssignments.values)
        guard reading.row==row,reading.col==col,reading.occupancy == .black,
              reading.confidence>=minimumOccludedCornerConfidence else {return .weakBlackBody}
        guard other.row==established/size,other.col==established%size,other.occupancy == .black,
              other.confidence>=0.8,verified[established]=="black" else {return .establishedBlackUnclear}
        guard cornerReading.row==corner/size,cornerReading.col==corner%size,
              cornerReading.occupancy == .uncertain || cornerReading.occupancy == .empty && cornerReading.confidence<0.8
              else {return .cornerNotWeak}
        guard aliases.isDisjoint(with:[point,corner,established]) else {return .trackedAlias}
        guard observation.coveredGridPoints.isDisjoint(with:[point,corner]) else {return .coveredCrossing}
        guard !observation.centeringEvidence.contains(where:{
            let q=$0.shape.row*size+$0.shape.col
            return q==point || q==corner || $0.shape.contains(crossing) || $0.shape.contains(cornerCrossing)
        }) else {return .competingCenteringShape}
        guard let surface=KnownPendingWhiteEvidence.surface(frame,calibration,at:point),
              surface.mean<=0.45*255 else {return .darkSurfaceMissing}
        guard !KnownPendingWhiteEvidence.hasExposedRail(frame,calibration,at:point) else {return .exposedRail}
        guard let rim=OccupiedStoneOutline.fit(frame:frame,calibration:calibration,point:point,minimumContrast:0.018)
              else {return .rimMissing}
        guard rim.quality==1 else {return .rimIncomplete}
        // Apply the same per-axis displacement and inner-ellipse containment
        // as ordinary centered evidence. An oblique camera can offset a stone
        // in both axes while the nominal crossing remains clearly inside.
        guard PhysicalBoardTransitionEvidence.supportsCenteredOutline(rim,at:crossing) else {return .rimOffCenter}
        for neighborRow in max(0,row-1)...min(size-1,row+1) {
            for neighborCol in max(0,col-1)...min(size-1,col+1) where neighborRow != row || neighborCol != col {
                let neighbor=ImagePoint(x:Double(neighborCol),y:Double(neighborRow))
                if rim.contains(neighbor,padding:0.08) {return .rimReachesNeighbor}
            }
        }
        let shapes=observation.footprints+observation.placementFits
        guard !shapes.contains(where:{shape in
            let q=shape.row*size+shape.col
            if q==point {return !PhysicalBoardTransitionEvidence.supportsCenteredOutline(shape,at:crossing)}
            if q==established {return shape.contains(crossing,padding:0.08)}
            return q==corner || shape.contains(crossing,padding:0.08) || shape.contains(cornerCrossing,padding:0.08)
        }) else {return .competingOutline}

        func exteriorWood(_ image:GrayFrame,_ grid:BoardCalibration)->[Double] {
            [-0.12,-0.20].flatMap {outside in
                [0.0,0.12,0.24].compactMap {along in
                    image.patchMean(grid.point(col:cornerCrossing.x+along*Double(dx)+outside*Double(inwardX),
                                               row:cornerCrossing.y+along*Double(dy)+outside*Double(inwardY)))
                }
            }
        }
        let wood=exteriorWood(frame,calibration)
        guard wood.count==6,let light=wood.min(),let bright=wood.max(),light>=0.50,bright<=0.85,
              bright-light<=0.12,light-surface.mean/255>=0.20 else {return .cornerWoodMissing}
        if let (before,previousGrid)=prior {
            let previousWood=exteriorWood(before,previousGrid)
            guard previousGrid.size==size,previousWood.count==wood.count,
                  zip(previousWood,wood).allSatisfy({abs($0-$1)<=0.12}) else {return .cornerWoodChanged}
            guard let old=HistoryAppearancePatch.sample(before,previousGrid,point),
                  let current=HistoryAppearancePatch.sample(frame,calibration,point),
                  old.hasCoherentChange(to:current) else {return .priorReplyUnchanged}
        }
        return .confirmed
    }

    private static func visibleCorner(_ frame:GrayFrame,_ grid:BoardCalibration,
                                      corner:ImagePoint,toward:ImagePoint)->Bool {
        let dx=toward.x-corner.x,dy=toward.y-corner.y
        // Use the current printed arm perpendicular to the stone. The other
        // arm can be partly obscured by the stone's near edge or shadow.
        let perpendicularX=dy==0 ? 0.0:(corner.x==0 ? 1.0:-1.0)
        let perpendicularY=dx==0 ? 0.0:(corner.y==0 ? 1.0:-1.0)
        func light(along:Double,across:Double)->Double? {
            frame.patchMean(grid.point(col:corner.x+along*perpendicularX+across*dx,
                                       row:corner.y+along*perpendicularY+across*dy))
        }
        let wood=[-0.10,0,0.10].compactMap{light(along:$0,across:-0.13)}
        guard wood.count==3,let minimum=wood.min(),let maximum=wood.max(),minimum>=0.35,maximum-minimum<=0.10,
              let knot=light(along:0,across:0),knot>=minimum*0.72,knot<=maximum-0.025 else {return false}
        // Require the line to continue from the corner at a consistent offset.
        return [-0.04,0,0.04].contains {offset in
            [0.25,0.33,0.41].allSatisfy {along in
                guard let ink=light(along:along,across:offset),
                      let outer=light(along:along,across:offset-0.12),
                      let inner=light(along:along,across:offset+0.12) else {return false}
                return min(outer,inner)-ink>=0.045 && abs(ink-knot)<=0.10
            }
        }
    }
}
