import Foundation

/// Independent current image evidence when a Black stone lies beside a corner.
/// A projected dome can lean into the corner's sampling window while the
/// corner itself and its other printed arm are still visible.
enum EdgeBlackPlacementEvidence {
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
