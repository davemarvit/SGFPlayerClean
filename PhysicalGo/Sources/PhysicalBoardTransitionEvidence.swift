import Foundation

/// Reconciles one admitted observation with the controller's existing accepted
/// physical labels. No game state, temporal witnesses, pixel baselines or leases
/// live here. The caller owns context resets and the returned challenge set.
enum PhysicalBoardTransitionEvidence {
    struct RetainedEmptyEvidence {
        enum Source:String {case explicitUserReview,appearanceMatchedHistory,appearanceMatchedOrExposedBoard,knownPendingWhiteHistory,revalidatedSavedHistory}
        let points:Set<Int>
        let source:Source
    }
    struct AppearanceComparison {
        var changedTargets=Set<Int>()
        var stoneChanges=Set<Int>()
        var supportedEmpty=Set<Int>()
        var matchedEmpty=Set<Int>()
        var matchedWhiteSurface=Set<Int>()
        var possibleChanges=Set<Int>()
        var emptyRestorationCandidates=Set<Int>()
        var exposedEmptyCrossings=Set<Int>()
    }
    struct Result {
        var valid=false
        var shiftedStone:ShiftedStoneEvidence?
        var placementSupport:PlacementSupport?
        var values:[String?]
        var freshPoints=Set<Int>()
        var freshOpticalTargetPoints=Set<Int>()
        var freshCapturedEdgeEmptyPoints=Set<Int>()
        var retainedPoints=Set<Int>()
        var candidatePoints=Set<Int>()
        var earlyReplyPoints=Set<Int>()
        var changedPoints=Set<Int>()
        var uniquelyLocatedPoints=Set<Int>()
        var ambiguousPoints=Set<Int>()
        var assignmentOffsets=[Int:Double]()
        /// Quarantine for the NEXT observation, not an automatic rejection:
        /// fresh positive values remain usable; weak fallback at these points
        /// is forbidden until positive restoration or an accepted transition.
        var challengePoints=Set<Int>()
        var weakWhiteChallengePoints=Set<Int>()
        var retainedWhiteNoisePoints=Set<Int>()
        var retainedOffTurnNoisePoints=Set<Int>()
        var retainedWhiteSurfacePoints=Set<Int>()
        var retainedMoveHistory=Set<Int>()
        var retainedCaptureNeighborPoints=Set<Int>()
        var emptyRestorationCandidates=Set<Int>()
        var restoredEmptyPoints=Set<Int>()
        var retiredWeakWhiteChallenges=Set<Int>()
        var unresolvedPoints=Set<Int>()
        var unresolvedPlacementNeighbors=[Int:[Int]]()
        var freshEmptyPlacementNeighbors=[Int:[Int]]()
        var edgeProfiles=[Int:EdgeProfile]()
        var projectedEmptyNeighbors=Set<Int>()
        var reusedPlacementNeighbors=[Int:[Int]]()
    }

    // A fit can fail where adjacent stones hide part of the rim. Sample the
    // current frame in board units instead of promoting a rejected fit. The
    // score ranks support for the sole observed addition, never rival stones.
    struct PlacementSupport {
        let point:Int,changed:Bool
        var inner=0,extent=0,boundaries=0,oppositePairs=0
        var change:HistoryAppearancePatch.LocalChange?
        var dominantChange:Bool {changed && change?.dominant==true}
        // Each family contributes at most 16. Opposite edges help distinguish
        // a disk from a shadow boundary. A signed change since the verified
        // position can make up for four hidden samples. This is not a probability.
        var score:Int {inner + extent + boundaries + 2*oppositePairs + (changed ? 4:0)}
        var sufficient:Bool {
            // A clear local change in the right direction plus a broad
            // matching center can identify a stone even with its rim hidden.
            guard inner>=12,extent>=8 else {return false}
            if let change,change.strongestOther>=0.15 && !change.dominant {return false}
            return dominantChange || (boundaries>=8 && oppositePairs>=2 && score>=40)
        }
    }

    private static func placementSupport(_ frame:GrayFrame,grid:BoardCalibration,point:Int,
                                         color:Occupancy,changed:Bool,
                                         offset:ImagePoint = .init(x:0,y:0))->PlacementSupport? {
        let x=Double(point%grid.size)+offset.x,y=Double(point/grid.size)+offset.y
        var result=PlacementSupport(point:point,changed:changed)
        var edges=Set<Int>()
        for i in 0..<16 {
            let angle=Double(i)*Double.pi/8,dx=cos(angle),dy=sin(angle)
            func sample(_ radius:Double)->Double? {
                frame.patchMean(grid.point(col:x+dx*radius,row:y+dy*radius))
            }
            // Halfway to the nominal rim, just inside it, and beyond it.
            guard let inside=sample(0.22),let rim=sample(0.44),let outside=sample(0.68) else {return nil}
            guard supportsStoneLevel(inside,color:color) else {continue}
            result.inner+=1
            if supportsStoneLevel(rim,color:color) {result.extent+=1}
            let contrast=color == .black ? outside-inside : inside-outside
            if !supportsStoneLevel(outside,color:color),contrast>=0.15 {
                edges.insert(i)
                if edges.contains(i-8) {result.oppositePairs+=1}
            }
        }
        result.boundaries=edges.count
        return result
    }

    private static func supportsStoneLevel(_ level:Double,color:Occupancy)->Bool {
        color == .black ? level<0.35 : level>0.80
    }

    private static func supportsRetainedCaptureNeighbor(
        _ p:Int, color:Occupancy, previous:(frame:GrayFrame,grid:BoardCalibration),
        current:(frame:GrayFrame,grid:BoardCalibration)
    )->Bool {
        let size=current.grid.size,row=p/size,col=p%size
        let onVerticalEdge=col==0 || col==size-1,onHorizontalEdge=row==0 || row==size-1
        if onVerticalEdge && onHorizontalEdge {
            guard !KnownPendingWhiteEvidence.showsExposedCorner(current.frame,current.grid,at:p) else {return false}
        } else if onVerticalEdge || onHorizontalEdge {
            guard !KnownPendingWhiteEvidence.showsExposedEdgeCrossing(current.frame,current.grid,at:p) else {return false}
        } else {
            guard !KnownPendingWhiteEvidence.showsExposedCrossing(current.frame,current.grid,at:p) else {return false}
        }
        // Require the same crossing and a bounded, contrasting body in both
        // images. A slightly off-center dome can still cover the crossing
        // when the capture changes the light or the visible rim on one side.
        let center=ImagePoint(x:Double(col),y:Double(row))
        guard let before=previous.frame.patchMean(previous.grid.point(col:center.x,row:center.y)),
              let after=current.frame.patchMean(current.grid.point(col:center.x,row:center.y)),
              supportsStoneLevel(before,color:color),supportsStoneLevel(after,color:color) else {return false}
        let offsets=[0.0,-0.12,0.12,-0.24,0.24]
        for dx in offsets {
            for dy in offsets where hypot(dx,dy)<=0.28 {
                let offset=ImagePoint(x:dx,y:dy)
                if placementSupport(current.frame,grid:current.grid,point:p,color:color,changed:false,offset:offset)?.sufficient==true,
                   placementSupport(previous.frame,grid:previous.grid,point:p,color:color,changed:false,offset:offset)?.sufficient==true {return true}
            }
        }
        return false
    }

    static func supportsCenteredOutline(_ shape:StoneFootprint,at crossing:ImagePoint)->Bool {
        // The fitter searches in 0.04-cell steps. Include the 0.24 step
        // even when subtracting the grid coordinate rounds it upward.
        shape.quality.isFinite && shape.quality>=0.78 &&
            shape.center.x.isFinite && shape.center.y.isFinite &&
            (0.36...0.65).contains(shape.radiusCol) && (0.36...0.65).contains(shape.radiusRow) &&
            max(abs(shape.center.x-crossing.x),abs(shape.center.y-crossing.y))<=0.24+1e-9 &&
            shape.contains(crossing,padding:-0.08)
    }

    static func exposedBesideBlack(_ frame:GrayFrame,grid:BoardCalibration,empty:Int,stone:Int,
                                   requireCompleteEdge:Bool=false)->Bool {
        exposedBesideStone(frame,grid:grid,empty:empty,stone:stone,color:.black,
                           requireCompleteEdge:requireCompleteEdge)
    }

    // The stone and the weak crossing need separate witnesses. On the edge
    // sample perpendicular to the perimeter even when the move is diagonal.
    // In the interior a diagonal move leaves both axes available for inspection.
    private static func exposedBesideStone(_ frame:GrayFrame,grid:BoardCalibration,empty:Int,stone:Int,
                                           color:Occupancy,requireCompleteEdge:Bool)->Bool {
        let size=grid.size
        guard size>2,(0..<size*size).contains(empty),(0..<size*size).contains(stone) else {return false}
        let x=Double(empty%size),y=Double(empty/size)
        let sx=Double(stone%size),sy=Double(stone/size)
        let last=Double(size-1)
        guard max(abs(sx-x),abs(sy-y))==1 else {return false}
        let diagonal=sx != x && sy != y
        let edge=x==0 || y==0 || x==last || y==last
        guard edge || !requireCompleteEdge else {return false}
        var dx=sx-x,dy=sy-y
        if edge {
            guard sx>0,sy>0,sx<last,sy<last,(x==0 || x==last) != (y==0 || y==last) else {return false}
            if x==0 || x==last {dy=0} else {dx=0}
        } else if diagonal {dx=0}
        func level(_ u:Double,_ v:Double)->Double? {
            frame.sample(grid.point(col:x+u*dy+v*dx,row:y-u*dx+v*dy))
        }
        // A target center of the observed color and visible board at the other center must
        // coexist. A label or the saved move alone never supplies either.
        for u in [-0.05,0,0.05] {
            for v in [-0.05,0,0.05] {
                guard let center=level(u,v),(0.36...0.80).contains(center),
                      let body=frame.sample(grid.point(col:sx+u,row:sy+v)),
                      color == .black ? body<0.35 : color == .white && body>0.80 else {return false}
            }
        }
        if edge {
            // There is no outward arm. Require a visible strip of wood beyond
            // the line, including directly opposite the stone. A clipped view
            // cannot establish this. Keep the inner flank close to the line
            // because the projected stone can obscure wood farther inward.
            let distances=[0.12,0.18,0.24]
            for d in distances {
                guard let wood=level(0,-d),(0.45...0.80).contains(wood) else {return false}
                for u in [-d,d] {
                    guard let side=level(u,-d),(0.45...0.80).contains(side),
                          abs(side-wood)<=0.10 else {return false}
                }
            }
            // One shared alignment must explain the center and both halves
            // of the perimeter line. A shadow boundary has only one light flank.
            return [-0.05,-0.025,0,0.025,0.05].contains { offset in
                guard let center=level(0,offset),let outside=level(0,-0.12),
                      outside-center>=0.025 else {return false}
                func visible(_ u:Double)->Bool {
                    guard let ink=level(u,offset),ink>=0.36,
                          let outer=level(u,-0.12),let inner=level(u,0.075),
                          (0.45...0.80).contains(outer),(0.45...0.80).contains(inner) else {return false}
                    return min(outer,inner)-ink>=0.025
                }
                let required=requireCompleteEdge ? distances.count:2
                return distances.filter{visible(-$0)}.count>=required &&
                    distances.filter{visible($0)}.count>=required
            }
        }
        // Require wood on the far side of each arm. Search across a narrow
        // band for the ink to tolerate the subpixel registration error.
        var left=0,right=0,away=0,toward=0
        for d in [0.12,0.18,0.24] {
            guard let a=level(-d,-d),let b=level(d,-d),
                  (0.45...0.80).contains(a),(0.45...0.80).contains(b) else {return false}
            let band=[-0.05,-0.025,0,0.025,0.05]
            if let ink=band.compactMap({level(-d,$0)}).min(),ink>=0.36,a-ink>=0.025 {left+=1}
            if let ink=band.compactMap({level(d,$0)}).min(),ink>=0.36,b-ink>=0.025 {right+=1}
            if let ink=band.compactMap({level($0,-d)}).min(),ink>=0.36,min(a,b)-ink>=0.025 {away+=1}
            if diagonal {
                guard let c=level(-d,d),let e=level(d,d),
                      (0.45...0.80).contains(c),(0.45...0.80).contains(e) else {return false}
                if let ink=band.compactMap({level($0,d)}).min(),ink>=0.36,min(c,e)-ink>=0.025 {toward+=1}
            }
        }
        return min(left,right,away)>=2 && (!diagonal || toward>=2)
    }

    // A thick stone can project over the perimeter. Compare the predicted
    // exterior of an edge stone with the full silhouette of an inward stone.
    // This classifies the pixels only. It cannot create a placement.
    enum EdgeProfile:String {case darkExterior,brightExterior,inconclusive,wood,inwardBlack}
    static func edgeProfile(_ frame:GrayFrame,grid:BoardCalibration,edge:Int,stone:Int)->EdgeProfile? {
        let size=grid.size,last=size-1
        guard size>2,(0..<size*size).contains(edge),(0..<size*size).contains(stone) else {return nil}
        let x=edge%size,y=edge/size,dx=stone%size-x,dy=stone/size-y
        guard x==0 || y==0 || x==last || y==last,abs(dx)+abs(dy)==1,
              x+dx>0,y+dy>0,x+dx<last,y+dy<last else {return nil}
        func strip(_ v:Double,_ half:Int)->[Double] {
            (-half...half).compactMap { i in
                let u=Double(i)/10
                let pt=grid.point(col:Double(x)+u*Double(dy)+v*Double(dx),
                                  row:Double(y)-u*Double(dx)+v*Double(dy))
                guard pt.x*Double(frame.width-1)>=1,(1-pt.x)*Double(frame.width-1)>=1,
                      pt.y*Double(frame.height-1)>=1,(1-pt.y)*Double(frame.height-1)>=1 else {return nil}
                return frame.patchMean(pt)
            }
        }
        let exterior=[-0.18,-0.26,-0.34].flatMap{strip($0,2)}
        guard exterior.count==15,let low=exterior.min(),let high=exterior.max() else {return .inconclusive}
        if exterior.filter({$0<0.45}).count>=10 {return .darkExterior}
        if exterior.filter({$0>0.80}).count>=10 {return .brightExterior}
        guard low>=0.48,high<=0.78,high-low<=0.12 else {return .inconclusive}

        // The body must widen from the line, remain continuous across
        // the gap and extend past the inner crossing. Reject a flat shadow,
        // a halfway disk ending at the target and a dark line on its own.
        func width(_ v:Double)->Int {
            let row=strip(v,4)
            return row.count==9 ? row.filter{$0<0.43}.count : -1
        }
        let core=strip(1,1)
        guard core.count==3,core.allSatisfy({$0<0.35}),
              (0...4).contains(width(0)),width(0.10)>=3,
              [0.22,0.36,0.5,0.64,0.78,0.92].allSatisfy({
                  width($0)>=6 && strip($0,2).filter{$0<0.43}.count>=3
              }),
              width(1)>=5,width(1.10)>=3 else {return .wood}
        return .inwardBlack
    }

    // Wood outside the line excludes a second disk on the edge. Require
    // visible ink through the crossing as well, since wood alone cannot
    // distinguish an empty point from a stone displaced into the board.
    private static func exposedPerimeter(_ frame:GrayFrame,grid:BoardCalibration,edge:Int,inward:Int)->Bool {
        guard let profile=edgeProfile(frame,grid:grid,edge:edge,stone:inward),
              profile == .wood || profile == .inwardBlack else {return false}
        let x=edge%grid.size,y=edge/grid.size
        let dx=Double(inward%grid.size-x),dy=Double(inward/grid.size-y)
        func light(_ along:Double,_ depth:Double)->Double? {
            frame.patchMean(grid.point(col:Double(x)+along*dy+depth*dx,row:Double(y)-along*dx+depth*dy))
        }
        return [-0.05,-0.025,0,0.025,0.05].contains { depth in
            [-0.16,0,0.16].allSatisfy { along in
                guard let ink=light(along,depth),let wood=light(along,-0.20) else {return false}
                return ink>=0.45 && wood-ink>=0.025
            }
        }
    }

    static func reconcile(observation:BoardObservation,expected:[String],accepted:[String]?,
                          pendingPoint:Int?,expectedPlacementColor:Occupancy?,
                          quarantined:Set<Int>=[],weakWhiteChallenges:Set<Int>=[],
                          retainedEmpty:RetainedEmptyEvidence?=nil,
                          independentlyVerifiedPendingWhite:Bool=false,independentlyOccupied:Set<Int>=[],
                          appearance:AppearanceComparison?=nil,
                          opticalWhiteTarget:KnownPendingWhiteEvidence.OpticalTargetWitness?=nil,
                          placementImage:(frame:GrayFrame,grid:BoardCalibration)?=nil,
                          displacementImage:(frame:GrayFrame,grid:BoardCalibration)?=nil,
                          placementReference:(frame:GrayFrame,grid:BoardCalibration)?=nil,
                          ordinaryPosition:(cells:[String],frame:GrayFrame)?=nil,
                          prisonerPoints:Set<Int>=[],capturedEdgeEmptyProof:Set<Int>=[],
                          stabilizedEmptyRestorations:Set<Int>=[],
                          markedWhiteFits:Set<Int>=[],earlyReplyColor:Occupancy?=nil,
                          opticallyCorroboratedBlack:Int?=nil,opticallyCorroboratedEdgeBlack:Int?=nil)->Result {
        let size=observation.size,count=expected.count
        var result=Result(values:Array(repeating:nil,count:count))
        result.unresolvedPoints=Set(expected.indices)
        let labels:Set<String>=["empty","black","white"]
        guard size>0,count==size*size,expected.allSatisfy({labels.contains($0)}),
              observation.readings.count==count,
              accepted == nil || (accepted!.count==count && accepted!.allSatisfy({labels.contains($0)})) else {return result}
        var byPoint=[Int:IntersectionReading]()
        for r in observation.readings {
            guard (0..<size).contains(r.row),(0..<size).contains(r.col),r.confidence.isFinite,
                  byPoint.updateValue(r,forKey:r.row*size+r.col)==nil else {return result}
        }
        result.valid=true
        var ordered=observation
        ordered.readings=expected.indices.map{byPoint[$0]!}
        let offsets=ordered.assignmentOffsets(confirmedBoard:expected.map{Occupancy(rawValue:$0)!})
        result.assignmentOffsets=offsets
        result.ambiguousPoints=Set(offsets.filter{$0.value>=0.30}.map(\.key))
        let shapes=(observation.footprints+observation.placementFits).filter {
            (0..<size).contains($0.row) && (0..<size).contains($0.col) &&
            $0.quality.isFinite && $0.center.x.isFinite && $0.center.y.isFinite &&
            $0.radiusCol.isFinite && $0.radiusRow.isFinite && $0.radiusCol>0 && $0.radiusRow>0
        }
        // Centering evidence is an explicitly unresolved current object. It
        // can contradict accepted labels, but never supplies a unique candidate
        // or fresh occupancy. A halfway disk may cover neither printed crossing.
        var contradictionShapes=shapes
        for evidence in observation.centeringEvidence {
            let shape=evidence.shape
            guard evidence.color.stone != nil,(0..<size).contains(shape.row),(0..<size).contains(shape.col),
                  shape.quality.isFinite,shape.quality>=0.94,shape.center.x.isFinite,shape.center.y.isFinite,
                  (0.30...0.65).contains(shape.radiusCol),(0.30...0.65).contains(shape.radiusRow) else {continue}
            contradictionShapes.append(shape)
        }
        let aliases=Set(observation.trackedAssignments.keys).union(observation.trackedAssignments.values)
        let manual=observation.manualPoints
        let opticalTarget:Int? = opticalWhiteTarget.flatMap {proof in
            guard independentlyVerifiedPendingWhite,proof.point==pendingPoint,proof.size==size,
                  proof.capturedAt==observation.capturedAt,expected.indices.contains(proof.point),
                  expected[proof.point]=="white",
                  proof.resolvesAssignment ? (byPoint[proof.point]?.occupancy == .white ||
                      proof.permitsUncertainClassification && byPoint[proof.point]?.occupancy == .uncertain):
                    byPoint[proof.point]?.occupancy == .uncertain,
                  !manual.contains(proof.point),!aliases.contains(proof.point) else {return nil}
            return proof.point
        }
        // Current object evidence always wins over an expected empty label.
        // The opt-in caller supplies scope/appearance proof; it never edits raw readings.
        let objectShapes=shapes+observation.centeringEvidence.filter {$0.color.stone != nil}.map(\.shape)
        func hasObjectGeometry(_ p:Int)->Bool {
            let crossing=ImagePoint(x:Double(p%size),y:Double(p/size))
            return observation.coveredGridPoints.contains(p) || objectShapes.contains {
                $0.quality.isFinite && $0.quality>0 && $0.center.x.isFinite && $0.center.y.isFinite &&
                $0.radiusCol.isFinite && $0.radiusRow.isFinite && $0.radiusCol>0 && $0.radiusRow>0 &&
                ($0.row*size+$0.col==p || $0.contains(crossing))
            }
        }
        let directOpticalObjects=independentlyOccupied.subtracting(markedWhiteFits)
        let capturedEdgeEmpty=Set(capturedEdgeEmptyProof.intersection(prisonerPoints).filter {p in
            guard expected.indices.contains(p),p != pendingPoint,expected[p]=="empty",
                  let previous=accepted?[p],previous=="black" || previous=="white",
                  observation.handObstructed==false,!observation.lightingBlocked,manual.isEmpty,
                  !aliases.contains(p),!result.ambiguousPoints.contains(p),!hasObjectGeometry(p),
                  !independentlyOccupied.contains(p),let reading=byPoint[p] else {return false}
            return reading.occupancy == .uncertain || (reading.occupancy == .empty && reading.confidence<0.8)
        })
        func effectiveColor(_ p:Int)->Occupancy {
            if p==opticalTarget {return .white}
            if capturedEdgeEmpty.contains(p) {return .empty}
            return byPoint[p]!.occupancy
        }
        let exposedCrossings=appearance?.exposedEmptyCrossings ?? []
        let restorationProposals=(appearance?.emptyRestorationCandidates ?? []).intersection(quarantined).union(exposedCrossings)
        let restorationCandidates=Set(restorationProposals.filter {p in
            guard expected.indices.contains(p),observation.handObstructed==false,!observation.lightingBlocked,
                  expected[p]=="empty",accepted?[p]=="empty",p != pendingPoint,!prisonerPoints.contains(p),
                  manual.isEmpty,!aliases.contains(p),!result.ambiguousPoints.contains(p),!hasObjectGeometry(p),
                  !directOpticalObjects.contains(p),
                  let reading=byPoint[p] else {return false}
            return reading.occupancy == .uncertain || (reading.occupancy == .empty && reading.confidence<0.8) ||
                (exposedCrossings.contains(p) && reading.occupancy == .white && reading.confidence<0.94)
        })
        result.emptyRestorationCandidates=restorationCandidates
        let restored=stabilizedEmptyRestorations.intersection(restorationCandidates)
        let awaitingRestoration=restorationCandidates.subtracting(restored)
        // Matching pixels and the printed rail can disambiguate an optical
        // fit from a neighboring stone only after the restoration window.
        let occupied=independentlyOccupied.subtracting(restored.intersection(markedWhiteFits))
        func hasObject(_ p:Int)->Bool {
            occupied.contains(p) || hasObjectGeometry(p)
        }
        let weakWhite=Set(expected.indices.filter {p in
            expected[p]=="empty" && accepted?[p]=="empty" && p != pendingPoint && !prisonerPoints.contains(p) &&
            byPoint[p]?.occupancy == .white && (byPoint[p]?.confidence ?? 0)>=0.8 &&
            !manual.contains(p) && !hasObject(p)
        })
        let permitted=retainedEmpty?.points ?? []
        let retainedWhite=weakWhite.intersection(permitted.union(restored.intersection(exposedCrossings)))
        result.retainedWhiteNoisePoints=retainedWhite
        // The turn establishes which color can add a stone. Preserve a verified
        // empty when only the off-turn color label changed and the actual pixels
        // still match. A wrong-color disk or a previously challenged point must
        // remain visible to the controller as a discrepancy.
        if let color=expectedPlacementColor, color.stone != nil, let appearance {
            result.retainedOffTurnNoisePoints=Set(appearance.matchedEmpty.filter {p in
                guard expected.indices.contains(p),let reading=byPoint[p] else {return false}
                return expected[p]=="empty" && accepted?[p]=="empty" && p != pendingPoint && !prisonerPoints.contains(p) &&
                    reading.occupancy.stone != nil && reading.occupancy != color &&
                    !quarantined.contains(p) && !manual.contains(p) && !aliases.contains(p) &&
                    !appearance.possibleChanges.contains(p) && !hasObject(p)
            })
        }
        // A matching verified White surface can resolve a false empty label.
        // A required removal or exposed crossing still wins.
        result.retainedWhiteSurfacePoints=Set((appearance?.matchedWhiteSurface ?? []).filter {p in
            guard expected.indices.contains(p),let reading=byPoint[p] else {return false}
            guard expected[p]=="white",accepted?[p]=="white",p != pendingPoint,
                  !manual.contains(p),!aliases.contains(p),
                  appearance?.possibleChanges.contains(p) != true,
                  !observation.hasFreshEmptyCrossingEvidence(at:p) else {return false}
            if reading.occupancy == .empty || reading.occupancy == .uncertain {
                return !result.ambiguousPoints.contains(p) && !hasObject(p)
            }
            // A matched, unchanged established White surface may remain trusted
            // through assignment ambiguity only when the current strong White
            // reading has its own well-fitted outline at that crossing. This
            // does not forgive a displaced disk or a footprint assigned to a
            // neighboring crossing.
            guard reading.occupancy == .white,reading.confidence>=0.95,
                  quarantined.contains(p),result.ambiguousPoints.contains(p),!prisonerPoints.contains(p),
                  !occupied.contains(p) else {return false}
            let row=p/size,col=p%size,crossing=ImagePoint(x:Double(col),y:Double(row))
            let own=contradictionShapes.filter{$0.row==row && $0.col==col && $0.quality>=0.78}
            guard shapes.contains(where:{$0.row==row && $0.col==col && $0.quality>=0.90}),
                  own.allSatisfy({shape in
                guard (0.36...0.65).contains(shape.radiusCol),(0.36...0.65).contains(shape.radiusRow),
                      shape.contains(crossing) else {return false}
                let ownDistance=hypot(shape.center.x-crossing.x,shape.center.y-crossing.y)
                for r in max(0,row-1)...min(size-1,row+1) {
                    for c in max(0,col-1)...min(size-1,col+1) where r != row || c != col {
                        let other=ImagePoint(x:Double(c),y:Double(r))
                        guard !shape.contains(other),
                              hypot(shape.center.x-other.x,shape.center.y-other.y)-ownDistance>=0.10 else {return false}
                    }
                }
                return true
            }) else {return false}
            return !contradictionShapes.contains { shape in
                (shape.row != row || shape.col != col) && shape.quality>=0.78 && shape.contains(crossing)
            }
        })
        // A previously occupied point and its apparent addition are one
        // observation. Do not let either become a placement or a fresh empty.
        var shifted=Set<Int>()
        if let accepted,let image=displacementImage,prisonerPoints.isEmpty,
           expected.indices.allSatisfy({$0==pendingPoint || accepted[$0]==expected[$0]}) {
            var excluded=independentlyOccupied
            if let pendingPoint {excluded.insert(pendingPoint)}
            if let pair=ShiftedStoneEvidence.find(in:ordered,accepted:accepted,excluding:excluded,
                                                frame:image.frame,grid:image.grid) {
                result.shiftedStone=pair
                shifted=[pair.origin,pair.neighbor]
                result.ambiguousPoints.subtract(shifted)
            }
        }
        let retainedNoise=retainedWhite.union(result.retainedOffTurnNoisePoints).union(result.retainedWhiteSurfacePoints)
        func positive(_ p:Int)->Bool {
            guard !shifted.contains(p),let r=byPoint[p] else {return false}
            return (p==opticalTarget || capturedEdgeEmpty.contains(p) || r.confidence>=0.8 && r.occupancy != .uncertain) &&
                !manual.contains(p) && !retainedNoise.contains(p)
        }
        // Every supported positive addition survives. Selection/legality belongs to the
        // ordinary Go controller; reference-relative delta is never motion rank.
        for p in expected.indices where positive(p) {
            if effectiveColor(p).rawValue != expected[p] {result.changedPoints.insert(p)}
            if effectiveColor(p).stone != nil,effectiveColor(p)==expectedPlacementColor,
               expected[p]=="empty" || p==pendingPoint {result.candidatePoints.insert(p)}
            if pendingPoint != nil,effectiveColor(p).stone != nil,effectiveColor(p)==earlyReplyColor,
               expected[p]=="empty",accepted==nil || accepted?[p]=="empty",!prisonerPoints.contains(p) {
                let center=ImagePoint(x:Double(p%size),y:Double(p/size))
                let own=shapes.filter {$0.row*size+$0.col==p && $0.quality>=0.78}
                if aliases.contains(p) || pendingPoint.map(aliases.contains)==true ||
                   own.contains(where:{!supportsCenteredOutline($0,at:center)}) {
                    result.ambiguousPoints.insert(p)
                } else {
                    result.earlyReplyPoints.insert(p)
                    result.candidatePoints.insert(p)
                }
            }
        }
        for p in result.candidatePoints where !manual.contains(p) && !aliases.contains(p) {
            guard byPoint[p]!.confidence>=0.94,offsets[p]==0,
                  shapes.contains(where:{$0.row*size+$0.col==p && $0.quality>=0.94 &&
                    (0.36...0.65).contains($0.radiusCol) && (0.36...0.65).contains($0.radiusRow)}) else {continue}
            result.uniquelyLocatedPoints.insert(p)
        }
        func separatedOutline(_ disk:StoneFootprint,at p:Int,minimumQuality:Double=0.86)->Bool {
            let row=p/size,col=p%size,center=ImagePoint(x:Double(col),y:Double(row))
            guard disk.quality>=minimumQuality,(0.36...0.65).contains(disk.radiusCol),
                  (0.36...0.65).contains(disk.radiusRow),disk.contains(center,padding:-0.08) else {return false}
            let distance=hypot(disk.center.x-center.x,disk.center.y-center.y)
            for r in max(0,row-1)...min(size-1,row+1) {
                for c in max(0,col-1)...min(size-1,col+1) where r != row || c != col {
                    let other=ImagePoint(x:Double(c),y:Double(r))
                    guard !disk.contains(other,padding:0.08),
                          hypot(disk.center.x-other.x,disk.center.y-other.y)-distance>=0.10 else {return false}
                }
            }
            return true
        }
        // A disk can cover exactly one crossing even if the raw offset is
        // large. A weak neighbor can also require this proof just below the
        // offset cutoff. Neither check should depend on crossing that cutoff.
        for p in result.candidatePoints.subtracting(result.uniquelyLocatedPoints) {
            guard accepted?[p]=="empty",result.candidatePoints.count==1,
                  let color=expectedPlacementColor, color.stone != nil, let reading=byPoint[p],reading.occupancy==color,
                  reading.confidence>=0.8,!manual.contains(p),!aliases.contains(p),
                  !observation.coveredGridPoints.contains(p),!prisonerPoints.contains(p),
                  appearance?.possibleChanges.contains(p) != true,
                  observation.handObstructed == false,!observation.lightingBlocked,
                  observation.centeringEvidence.isEmpty else {continue}
            let row=p/size,col=p%size
            let own=shapes.filter { $0.row==row && $0.col==col }
            guard own.count==1,let disk=own.first,separatedOutline(disk,at:p) else {continue}
            // Preserve the strong-label path for displaced placements.
            // For a human addition only, a high-quality outline and signed
            // contrast against the empty reference can corroborate the normal
            // positive reading. Contrast alone never selects a move.
            let contrast = color == .white ? reading.delta : -reading.delta
            let corroborated = pendingPoint==nil && expected[p]=="empty" &&
                disk.quality>=0.97 && contrast.isFinite && contrast>=0.15
            guard (result.ambiguousPoints.contains(p) && reading.confidence>=0.95) || corroborated else {continue}
            guard !shapes.contains(where:{ other in
                (other.row != row || other.col != col) && other.contains(.init(x:Double(col),y:Double(row)))
            }) else {continue}
            result.ambiguousPoints.remove(p)
            result.uniquelyLocatedPoints.insert(p)
        }
        // A new object on a previously verified empty point has two independent
        // location witnesses: a changed target patch and its current disk outline.
        // This applies to either color and to pending as well as human placements.
        for p in result.candidatePoints.intersection(appearance?.changedTargets ?? []) {
            guard accepted?[p]=="empty",!manual.contains(p),!aliases.contains(p),
                  !result.ambiguousPoints.contains(p),byPoint[p]!.confidence>=0.94 else {continue}
            let center=ImagePoint(x:Double(p%size),y:Double(p/size))
            let own=shapes.filter{$0.row*size+$0.col==p && $0.quality>=0.78}
            guard !own.isEmpty,own.allSatisfy({supportsCenteredOutline($0,at:center)}) else {continue}
            result.uniquelyLocatedPoints.insert(p)
        }
        // The camera-only caller verifies a current Black body and either two
        // agreeing outlines or a dark rim with exposed weak-neighbor crossings.
        if let p=opticallyCorroboratedBlack,result.candidatePoints.contains(p),accepted?[p]=="empty",
           effectiveColor(p) == .black,!aliases.contains(p),!manual.contains(p),!prisonerPoints.contains(p),
           !result.ambiguousPoints.contains(p),!observation.coveredGridPoints.contains(p),
           byPoint[p]!.confidence>=0.94 {
            result.uniquelyLocatedPoints.insert(p)
        }
        let locatedPendingWhite=pendingPoint.map {
            expected.indices.contains($0) && expected[$0]=="white" && effectiveColor($0) == .white &&
                byPoint[$0]!.confidence>=0.94 && result.uniquelyLocatedPoints.contains($0) &&
                !result.ambiguousPoints.contains($0) && !observation.coveredGridPoints.contains($0)
        } == true
        if let p=opticallyCorroboratedEdgeBlack,
           pendingPoint==nil || (locatedPendingWhite && result.earlyReplyPoints.contains(p)),
           result.candidatePoints.contains(p),accepted?[p]=="empty",
           effectiveColor(p) == .black,byPoint[p]!.confidence>=(pendingPoint==nil ? 0.94:EdgeBlackPlacementEvidence.minimumOccludedCornerConfidence),
           !manual.contains(p),!aliases.contains(p),
           !prisonerPoints.contains(p),!observation.coveredGridPoints.contains(p) {
            result.uniquelyLocatedPoints.insert(p)
            result.ambiguousPoints.remove(p)
        }
        var geometricChallenges=occupied.filter {p in
            guard expected.indices.contains(p),expected[p]=="empty" else {return false}
            // An independently seen object still challenges empty history.
            // A uniquely located current placement can explain that object.
            guard pendingPoint==nil,accepted?[p]=="empty",directOpticalObjects.contains(p),
                  result.candidatePoints.contains(p),result.uniquelyLocatedPoints.contains(p),
                  !result.ambiguousPoints.contains(p),!manual.contains(p),!aliases.contains(p),
                  !observation.coveredGridPoints.contains(p),!prisonerPoints.contains(p),
                  appearance?.possibleChanges.contains(p) != true else {return true}
            let crossing=ImagePoint(x:Double(p%size),y:Double(p/size))
            return contradictionShapes.contains {shape in
                guard shape.quality>=0.78 else {return false}
                if shape.row*size+shape.col==p {return !supportsCenteredOutline(shape,at:crossing)}
                return shape.contains(crossing)
            }
        }
        for p in expected.indices {
            let r=byPoint[p]!,crossing=ImagePoint(x:Double(p%size),y:Double(p/size))
            if (r.occupancy == .empty || (!positive(p) && accepted?[p]=="empty")),
               (observation.coveredGridPoints.contains(p) ||
                contradictionShapes.contains(where:{$0.quality>=0.78 && $0.contains(crossing)})) {
                geometricChallenges.insert(p)
            }
            if prisonerPoints.contains(p),r.occupancy == .empty,
               aliases.contains(p) || hasObject(p) {
                geometricChallenges.insert(p)
            }
            if let accepted,accepted[p] != "empty",offsets[p] != 0,contradictionShapes.contains(where:{shape in
                guard shape.row*size+shape.col==p,shape.quality>=0.94 else {return false}
                if !shape.contains(crossing) {return true}
                // Current outline ownership is independent of a weak color
                // label; UNKNOWN cannot hide a disk spanning two crossings.
                for row in max(0,p/size-1)...min(size-1,p/size+1) {
                    for col in max(0,p%size-1)...min(size-1,p%size+1) where row*size+col != p {
                        if shape.contains(ImagePoint(x:Double(col),y:Double(row))) {return true}
                    }
                }
                return false
            }) {geometricChallenges.insert(p)}
        }
        // Positive contradictions quarantine history even if the next frame
        // fades to UNKNOWN. Fresh restoration alone can release that point.
        result.challengePoints=quarantined.intersection(expected.indices)
        result.weakWhiteChallengePoints=weakWhiteChallenges.intersection(result.challengePoints)
        result.challengePoints.subtract(restored)
        result.weakWhiteChallengePoints.subtract(restored)
        result.restoredEmptyPoints=restored
        // Only a recorded weak reason can retire without positive restoration.
        // A corroborated object that fades to UNKNOWN remains quarantined.
        for p in result.weakWhiteChallengePoints where !awaitingRestoration.contains(p) && permitted.contains(p) && expected[p]=="empty" &&
            accepted?[p]=="empty" && p != pendingPoint && !manual.contains(p) && !hasObject(p) &&
            (weakWhite.contains(p) || byPoint[p]!.occupancy == .uncertain || byPoint[p]!.confidence<0.8) {
            result.challengePoints.remove(p);result.retiredWeakWhiteChallenges.insert(p)
        }
        for p in expected.indices {
            if result.retainedWhiteSurfacePoints.contains(p) ||
                (positive(p) && !result.ambiguousPoints.contains(p) && !aliases.contains(p) &&
                 !geometricChallenges.contains(p) && effectiveColor(p).rawValue==accepted?[p]) {
                result.challengePoints.remove(p);result.weakWhiteChallengePoints.remove(p)
            } else if let accepted,positive(p),effectiveColor(p).rawValue != accepted[p] {
                result.challengePoints.insert(p)
                if weakWhite.contains(p),!quarantined.contains(p) || weakWhiteChallenges.contains(p) {
                    result.weakWhiteChallengePoints.insert(p)
                } else {result.weakWhiteChallengePoints.remove(p)}
            }
            // A separately visible but unclassified object cannot vanish into
            // accepted-empty history merely because its color score is weak.
            if accepted?[p]=="empty",!positive(p),
               observation.coveredGridPoints.contains(p) || contradictionShapes.contains(where:{$0.row*size+$0.col==p && $0.quality>=0.78}) {
                result.challengePoints.insert(p)
            }
        }
        result.challengePoints.formUnion(geometricChallenges)
        result.challengePoints.subtract(shifted)
        result.weakWhiteChallengePoints=result.weakWhiteChallengePoints.intersection(result.challengePoints)
            .subtracting(Set(expected.indices.filter {hasObject($0)})).subtracting(geometricChallenges)
        // Locate the stone independently of the visible neighboring grid.
        // Defer assignment until ALL weak neighbors pass.
        // The older hidden-edge proof stays limited to an inward Black move.
        var locatedPlacement:Int?
        func exposedNeighbor(_ q:Int,beside p:Int,profile:EdgeProfile?)->Bool {
            guard pendingPoint==nil || pendingPoint==p,let image=placementImage,image.grid.size==size,
                  pendingPoint==nil ? expected[p]=="empty" : expected[p]==expectedPlacementColor?.rawValue,
                  accepted?[p]=="empty",accepted?[q]=="empty",prisonerPoints.isEmpty,
                  result.candidatePoints==[p],profile==nil || !observation.coveredGridPoints.contains(p),
                  !result.ambiguousPoints.contains(q),!result.challengePoints.contains(q),
                  !hasObject(q),!aliases.contains(p),!aliases.contains(q),manual.isEmpty,
                  observation.handObstructed==false,!observation.lightingBlocked,
                  observation.centeringEvidence.isEmpty,
                  appearance?.possibleChanges.contains(q) != true,
                  appearance?.possibleChanges.contains(p) != true,
                  let target=byPoint[p],target.occupancy==expectedPlacementColor,target.occupancy.stone != nil,
                  target.delta.isFinite,(target.occupancy == .white ? target.delta : -target.delta)>=0.15,
                  let neighbor=byPoint[q],neighbor.occupancy == .uncertain || neighbor.occupancy == .empty,
                  neighbor.delta.isFinite else {return false}
            let crossing=ImagePoint(x:Double(p%size),y:Double(p/size))
            let other=ImagePoint(x:Double(q%size),y:Double(q/size))
            let own=shapes.filter{$0.row*size+$0.col==p}
            guard own.count<=1,!shapes.contains(where:{
                $0.row*size+$0.col != p && $0.contains(crossing,padding:0.08)
            }) else {return false}
            let orthogonal=abs(crossing.x-other.x)+abs(crossing.y-other.y)==1
            // Two consecutive crossings on the perimeter. The established
            // inward stone can darken the neighbor's sample without covering
            // its printed line. Check the exposed edge in the current frame.
            let end=size-1
            let horizontal=p/size==q/size && (q/size==0 || q/size==end)
            let vertical=p%size==q%size && (q%size==0 || q%size==end)
            if orthogonal && (horizontal || vertical) {
                let inward=horizontal ? (q/size==0 ? size:-size):(q%size==0 ? 1:-1)
                let inner=q+inward
                guard pendingPoint==p,target.occupancy == .black,target.confidence>=0.90,
                      own.count==1,let disk=own.first,separatedOutline(disk,at:p),
                      !observation.coveredGridPoints.contains(p),!geometricChallenges.contains(q),
                      result.changedPoints.isSubset(of:[p]),
                      accepted?[inner]=="black",expected[inner]=="black",positive(inner),
                      byPoint[inner]?.occupancy == .black,!result.ambiguousPoints.contains(inner),
                      !result.challengePoints.contains(inner),!aliases.contains(inner),
                      let body=image.frame.patchMean(image.grid.point(col:crossing.x,row:crossing.y)),body<0.35,
                      exposedPerimeter(image.frame,grid:image.grid,edge:q,inward:inner) else {return false}
                locatedPlacement=p
                return true
            }
            // Preserve the direct dark-center proof for strong pending Black
            // moves, including cases with no fitted rim. For either color or
            // turn an independent body measurement can replace a missing fit.
            let directBlack=pendingPoint==p && target.occupancy == .black && orthogonal &&
                target.confidence>=0.95
            guard appearance?.matchedEmpty.contains(p) != true else {return false}
            if !directBlack {
                guard !observation.coveredGridPoints.contains(p),
                      result.changedPoints.isSubset(of:[p]),!geometricChallenges.contains(q) else {return false}
                if !(target.confidence>=0.90 && own.first.map({separatedOutline($0,at:p)})==true) {
                    // An existing shape must still unambiguously own this
                    // crossing. Never overrule a split assignment with pixels.
                    guard !result.ambiguousPoints.contains(p),
                          own.allSatisfy({separatedOutline($0,at:p,minimumQuality:0.78)}),
                          result.edgeProfiles[q] != .inwardBlack else {return false}
                    if result.placementSupport==nil {
                        result.placementSupport=placementSupport(image.frame,grid:image.grid,point:p,
                            color:target.occupancy,changed:appearance?.stoneChanges.contains(p)==true)
                        if result.placementSupport?.changed==true,let prior=placementReference {
                            result.placementSupport?.change=HistoryAppearancePatch.localChange(
                                previous:prior.frame,previousGrid:prior.grid,current:image.frame,
                                currentGrid:image.grid,point:p,color:target.occupancy)
                        }
                    }
                    guard result.placementSupport?.sufficient==true else {return false}
                }
            }
            if let disk=own.first {
                let distance=hypot(disk.center.x-crossing.x,disk.center.y-crossing.y)
                guard disk.contains(crossing),!disk.contains(other),
                      hypot(disk.center.x-other.x,disk.center.y-other.y)-distance>=0.10 else {return false}
                // With the printed line hidden require a separate, strong
                // inward outline, closer to the target than every alternative.
                if directBlack,profile == .inwardBlack,neighbor.occupancy == .uncertain,neighbor.delta <= -0.15,
                   disk.quality>=0.86,(0.36...0.65).contains(disk.radiusCol),
                   (0.36...0.65).contains(disk.radiusRow) {
                    for row in p/size-1...p/size+1 {
                        for col in p%size-1...p%size+1 where row*size+col != p && row*size+col != q {
                            let rival=ImagePoint(x:Double(col),y:Double(row))
                            guard !disk.contains(rival,padding:0.08),
                                  hypot(disk.center.x-rival.x,disk.center.y-rival.y)-distance>=0.10 else {return false}
                        }
                    }
                    result.projectedEmptyNeighbors.insert(q)
                    return true
                }
                guard !disk.contains(other,padding:0.08) else {return false}
            }
            guard !directBlack || !result.ambiguousPoints.contains(p),abs(neighbor.delta)<=0.065 else {return false}
            // Reference votes include wood hidden by the adjacent disk. When
            // fewer than half agree, require a nearly unchanged median and
            // all six perimeter samples. Never reuse this exception inside.
            let weak=neighbor.confidence<0.5
            if weak {
                guard neighbor.occupancy == .uncertain,neighbor.confidence>=0.40,
                      abs(neighbor.delta)<=0.025 else {return false}
            }
            guard exposedBesideStone(image.frame,grid:image.grid,empty:q,stone:p,
                                     color:target.occupancy,requireCompleteEdge:weak) else {return false}
            if !directBlack {locatedPlacement=p}
            return true
        }
        // A capture can arrive with a reply before an intermediate board
        // was seen. Check an unchanged interior vacancy directly in this
        // image. This proof can neither locate a stone nor clear a prisoner.
        func visibleCaptureNeighbor(_ neighbor:IntersectionReading,beside p:Int)->Bool {
            let q=neighbor.row*size+neighbor.col
            guard p==pendingPoint,!prisonerPoints.isEmpty,!prisonerPoints.contains(q),
                  accepted?[p]=="empty",accepted?[q]=="empty",expected[p]==expectedPlacementColor?.rawValue,
                  let stone=byPoint[p],stone.occupancy==expectedPlacementColor,stone.confidence>=0.94,
                  neighbor.occupancy == .empty,neighbor.confidence>=0.75,abs(neighbor.delta)<=0.065,
                  neighbor.row>0,neighbor.row<size-1,neighbor.col>0,neighbor.col<size-1,
                  !result.ambiguousPoints.contains(p),!result.ambiguousPoints.contains(q),
                  !result.challengePoints.contains(q),appearance?.possibleChanges.contains(q) != true,
                  !hasObject(q),!aliases.contains(q),!aliases.contains(p),manual.isEmpty,
                  !observation.coveredGridPoints.contains(p),observation.centeringEvidence.isEmpty,
                  observation.handObstructed==false,!observation.lightingBlocked,
                  let image=placementImage,image.grid.size==size,
                  observation.evidenceFrameID==image.frame.patchIdentity else {return false}
            let own=shapes.filter {$0.row*size+$0.col==p}
            guard own.count==1,let disk=own.first,separatedOutline(disk,at:p),
                  supportsCenteredOutline(disk,at:.init(x:Double(stone.col),y:Double(stone.row))) else {return false}
            // Check both halves of both lines as well as local wood color,
            // inner and outer brightness, and contrast on each axis.
            return KnownPendingWhiteEvidence.showsExposedCrossing(image.frame,image.grid,at:q) &&
                BoardAppearanceDetector.exposedWoodConfidence(frame:image.frame,calibration:image.grid,
                    col:neighbor.col,row:neighbor.row) != nil
        }
        // Require one *observed* addition relative to the physical board,
        // even when the AI has already put its decision in the game record.
        // Captures (including prisoners still on the board) follow the normal
        // rules and removal paths below. Never promote a retained point to fresh.
        let ordinary: OrdinaryMoveHistory? = {
            guard let prior = ordinaryPosition, let reference = placementReference,
                  let grid = placementImage?.grid, grid.size == size, let appearance,
                  observation.evidenceFrameID == prior.frame.patchIdentity,
                  observation.handObstructed == false, !observation.lightingBlocked,
                  manual.isEmpty, observation.centeringEvidence.isEmpty, prisonerPoints.isEmpty,
                  prior.cells.count == count, result.candidatePoints.count == 1,
                  shapes.count == observation.footprints.count + observation.placementFits.count,
                  let p = result.candidatePoints.first, pendingPoint == nil || p == pendingPoint,
                  let color = expectedPlacementColor, color.stone != nil,
                  expected[p] == (pendingPoint == nil ? "empty" : color.rawValue),
                  let target = byPoint[p], target.occupancy == color, target.confidence >= 0.8,
                  !result.ambiguousPoints.contains(p), !aliases.contains(p),
                  !observation.coveredGridPoints.contains(p), !appearance.possibleChanges.contains(p),
                  !appearance.matchedEmpty.contains(p), result.changedPoints.isSubset(of: [p]),
                  expected.indices.allSatisfy({ $0 == pendingPoint || prior.cells[$0] == expected[$0] }),
                  shapes.allSatisfy({ shape in
                      if shape.row*size+shape.col == p {
                          return separatedOutline(shape,at:p,minimumQuality:0.78)
                      }
                      return !shape.contains(.init(x:Double(p%size),y:Double(p/size)))
                  }),
                  let support = placementSupport(prior.frame,grid:grid,point:p,color:color,changed:true)
                  else { return nil }
            // A well-located disk can reflect enough light to lose some
            // central samples. Retain the direct signed change requirement.
            let fitted = result.uniquelyLocatedPoints.contains(p) && appearance.changedTargets.contains(p)
                && target.confidence >= 0.94 && support.inner >= 8
                && shapes.contains { $0.row*size+$0.col == p && supportsCenteredOutline($0,
                    at:.init(x:Double(p%size),y:Double(p/size))) }
            guard fitted || (support.inner >= 12 && support.extent >= 8) else {return nil}
            return OrdinaryMoveHistory(move:p,color:color,cells:prior.cells,previous:reference,
                                       current:(prior.frame,grid),locatedByOutline:fitted)
        }()
        func historyEligible(_ q: Int) -> Bool {
            guard let r=byPoint[q] else {return false}
            return accepted?[q]==expected[q] && q != pendingPoint && !shifted.contains(q) &&
                !aliases.contains(q) && !result.challengePoints.contains(q) &&
                !result.ambiguousPoints.contains(q) && !observation.coveredGridPoints.contains(q) &&
                (r.occupancy == .uncertain || r.occupancy.rawValue == expected[q] && r.confidence < 0.8)
        }
        if let ordinary, let appearance {
            for q in appearance.possibleChanges where expected.indices.contains(q) && historyEligible(q) {
                guard let color=Occupancy(rawValue:expected[q]),color.stone != nil,
                      !observation.hasFreshEmptyCrossingEvidence(at:q),
                      !contradictionShapes.contains(where:{ shape in
                          if shape.row*size+shape.col==q {return !separatedOutline(shape,at:q,minimumQuality:0.78)}
                          return shape.contains(.init(x:Double(q%size),y:Double(q/size)))
                      }),ordinary.sameStone(q,color:color) else {continue}
                result.retainedMoveHistory.insert(q)
            }
        }
        // Fresh crossing evidence has priority. Only a corroborated ordinary
        // move can use the matched patch without a fitted target outline.
        for p in expected.indices where positive(p) && effectiveColor(p).stone != nil &&
            (effectiveColor(p).rawValue != expected[p] || p==pendingPoint) {
            let row=p/size,col=p%size
            for r in max(0,row-1)...min(size-1,row+1) {
                for c in max(0,col-1)...min(size-1,col+1) {
                    let q=r*size+c
                    guard q != p,!shifted.contains(q),expected[q]=="empty",let neighbor=byPoint[q],
                          neighbor.occupancy == .uncertain || neighbor.confidence<0.8 || retainedNoise.contains(q) else {continue}
                    // Exterior evidence of another stone (or a clipped or
                    // mixed strip) must also block fallback to empty history.
                    // Use the edge normal for the exterior strip. A silhouette
                    // under a diagonal neighbor cannot locate the new stone.
                    let normal = r==0 || r==size-1 ? row*size+c : r*size+col
                    if (p==pendingPoint || pendingPoint==nil),effectiveColor(p)==expectedPlacementColor,
                       accepted?[q]=="empty",prisonerPoints.isEmpty,
                       let image=placementImage,image.grid.size==size,
                       let profile=edgeProfile(image.frame,grid:image.grid,edge:q,stone:normal) {
                        result.edgeProfiles[q]=profile
                        if profile == .brightExterior, let ordinary, ordinary.move==p,
                           historyEligible(q), !hasObject(q), appearance?.possibleChanges.contains(q) != true,
                           ordinary.sameVacancy(q,readings:ordered.readings,bright:true) {
                            result.retainedMoveHistory.insert(q)
                            result.reusedPlacementNeighbors[p,default:[]].append(q)
                            continue
                        }
                        if profile != .wood && profile != .inwardBlack {
                            result.unresolvedPlacementNeighbors[p,default:[]].append(q)
                            result.ambiguousPoints.insert(p)
                            continue
                        }
                    }
                    if capturedEdgeEmpty.contains(q) && !geometricChallenges.contains(q) ||
                        neighbor.occupancy == .empty && observation.hasFreshEmptyCrossingEvidence(at:q) &&
                        !manual.contains(q) && !aliases.contains(q) ||
                        visibleCaptureNeighbor(neighbor,beside:p) || exposedNeighbor(q,beside:p,profile:result.edgeProfiles[q]) {
                        result.freshEmptyPlacementNeighbors[p,default:[]].append(q)
                    } else if let ordinary, ordinary.move==p, historyEligible(q), accepted?[q]=="empty",
                       !hasObject(q), appearance?.possibleChanges.contains(q) != true,
                       ordinary.sameVacancy(q,readings:ordered.readings) {
                        result.retainedMoveHistory.insert(q)
                        result.reusedPlacementNeighbors[p,default:[]].append(q)
                        locatedPlacement=p
                    } else if (result.uniquelyLocatedPoints.contains(p) || (independentlyVerifiedPendingWhite && p==pendingPoint)),accepted?[q]=="empty",
                              !prisonerPoints.contains(q),
                              // A large change at the edge needs a current
                              // explanation even if the target fit is unique.
                              result.edgeProfiles[q]==nil || abs(neighbor.delta)<0.15,
                              appearance?.possibleChanges.contains(q) != true,!result.challengePoints.contains(q),!manual.contains(q),!aliases.contains(q),
                              !observation.coveredGridPoints.contains(q),
                              !contradictionShapes.contains(where:{$0.row*size+$0.col==q && $0.quality>=0.78}) {
                        result.reusedPlacementNeighbors[p,default:[]].append(q)
                    } else {
                        result.unresolvedPlacementNeighbors[p,default:[]].append(q)
                        result.ambiguousPoints.insert(p)
                    }
                }
            }
        }
        if let p=locatedPlacement,result.unresolvedPlacementNeighbors[p]==nil {
            result.ambiguousPoints.remove(p)
            result.uniquelyLocatedPoints.insert(p)
            // The new White stone itself can trigger the optical object check
            // at the formerly empty target. Never release another crossing.
            if pendingPoint==nil,byPoint[p]?.occupancy == .white,directOpticalObjects.contains(p) {
                geometricChallenges.remove(p)
            }
        }
        if let p=pendingPoint,!result.projectedEmptyNeighbors.isEmpty,
           result.unresolvedPlacementNeighbors[p]==nil {
            result.ambiguousPoints.remove(p)
            result.uniquelyLocatedPoints.insert(p)
        }
        // An opt-in exact-target pixel witness can resolve the pending White's
        // unknown-neighbor ambiguity, but never aliases, physical displacement,
        // covered crossings or any independently supported competing object.
        if independentlyVerifiedPendingWhite,let p=pendingPoint,expected.indices.contains(p),expected[p]=="white",positive(p),
           effectiveColor(p) == .white,!aliases.contains(p),!geometricChallenges.contains(p),
           (offsets[p] ?? 0)<0.30 || (p==opticalTarget && opticalWhiteTarget?.resolvesAssignment==true),
           result.unresolvedPlacementNeighbors[p]==nil {
            result.ambiguousPoints.remove(p)
            if p==opticalTarget,opticalWhiteTarget?.resolvesAssignment==true {result.uniquelyLocatedPoints.insert(p)}
        }
        // Historical noise remains raw diagnostic data, not an effective new
        // stone whose assignment can block the controller's transition loop.
        result.ambiguousPoints.subtract(retainedNoise)
        // trackedAssignments describes the existing tracker's current geometric
        // association, not a newly detected extra object. Its fresh established
        // labels and unchallenged weak aliases retain their ordinary meaning.
        // Aliases never resolve a NEW placement's competing neighbor above;
        // actual crossing coverage/positive changes still quarantine them here.
        for p in expected.indices {
            let r=byPoint[p]!
            if shifted.contains(p) || result.retainedMoveHistory.contains(p) {
                result.values[p]=expected[p]
                result.retainedPoints.insert(p)
                result.unresolvedPoints.remove(p)
                continue
            }
            // A discrepant surface blocks borrowing the prior until the
            // discrepancy resolves. Fresh opposing labels remain visible.
            if appearance?.possibleChanges.contains(p)==true &&
                (!positive(p) || effectiveColor(p).rawValue==accepted?[p]) {continue}
            let fresh=positive(p) && !result.ambiguousPoints.contains(p) && !geometricChallenges.contains(p)
            if fresh {
                result.values[p]=effectiveColor(p).rawValue;result.freshPoints.insert(p)
                if p==opticalTarget {result.freshOpticalTargetPoints.insert(p)}
                if capturedEdgeEmpty.contains(p) {result.freshCapturedEdgeEmptyPoints.insert(p)}
            } else if !manual.contains(p),p != pendingPoint,!prisonerPoints.contains(p),accepted?[p]==expected[p],
                      !result.challengePoints.contains(p),
                      !(result.ambiguousPoints.contains(p) && positive(p) &&
                        (r.occupancy.rawValue != expected[p] || result.unresolvedPlacementNeighbors[p] != nil)) {
                result.values[p]=expected[p];result.retainedPoints.insert(p)
            }
            if result.values[p] != nil {result.unresolvedPoints.remove(p)}
        }
        // Evaluate a completely observed capture before an appearance change
        // beside it can prevent the Go rules from seeing the transition.
        // The caller still owns history-dependent legality and stable witnesses.
        guard !result.unresolvedPoints.isEmpty,pendingPoint==nil,prisonerPoints.isEmpty,
              accepted==expected,observation.handObstructed==false,!observation.lightingBlocked,
              manual.isEmpty,observation.centeringEvidence.isEmpty,
              let appearance,let placementReference,let placementImage,
              placementReference.grid.size==size,placementImage.grid.size==size,
              let color=expectedPlacementColor,color.stone != nil,
              result.candidatePoints.count==1,let move=result.candidatePoints.first,
              result.uniquelyLocatedPoints.contains(move),result.freshPoints.contains(move),
              appearance.changedTargets.contains(move),!aliases.contains(move),
              let predicted=PhysicalMoveInference.position(after:move,board:expected,size:size,color:color.rawValue)
              else {return result}
        let changed=Set(expected.indices.filter {expected[$0] != predicted[$0]})
        let prisoners=changed.subtracting([move])
        guard !prisoners.isEmpty,result.changedPoints==changed,
              result.challengePoints.isSubset(of:changed.union(result.unresolvedPoints)),
              appearance.possibleChanges.isSubset(of:changed.union(result.unresolvedPoints)),
              prisoners.allSatisfy({p in
                  guard result.freshPoints.contains(p),result.values[p]=="empty",!hasObject(p),!aliases.contains(p),
                        let before=HistoryAppearancePatch.sample(placementReference.frame,placementReference.grid,p),
                        let after=HistoryAppearancePatch.sample(placementImage.frame,placementImage.grid,p)
                        else {return false}
                  let shift=HistoryAppearancePatch.surroundingBrightnessShift(previous:placementReference.frame,
                      previousGrid:placementReference.grid,current:placementImage.frame,currentGrid:placementImage.grid,point:p)
                  // Removing a Black stone brightens the crossing. Removing
                  // White darkens it after allowing for surrounding light.
                  return before.hasCoherentChange(to:after,surroundingShift:shift,toward:color)
              }) else {return result}
        let neighbors=result.unresolvedPoints
        guard neighbors.allSatisfy({p in
            guard appearance.possibleChanges.contains(p),let prior=Occupancy(rawValue:expected[p]),prior.stone != nil,
                  !changed.contains(p),!aliases.contains(p),!result.ambiguousPoints.contains(p),
                  !geometricChallenges.contains(p),!observation.hasFreshEmptyCrossingEvidence(at:p),
                  byPoint[p]!.occupancy==prior || byPoint[p]!.occupancy == .uncertain,
                  changed.contains(where:{max(abs($0/size-p/size),abs($0%size-p%size))==1}) else {return false}
            let center=ImagePoint(x:Double(p%size),y:Double(p/size))
            guard !contradictionShapes.contains(where:{shape in
                guard shape.quality>=0.78 else {return false}
                if shape.row*size+shape.col==p {return !separatedOutline(shape,at:p,minimumQuality:0.78)}
                return shape.contains(center,padding:0.08)
            }) else {return false}
            return supportsRetainedCaptureNeighbor(p,color:prior,previous:placementReference,current:placementImage)
        }) else {return result}
        for p in neighbors {result.values[p]=predicted[p]}
        result.retainedCaptureNeighborPoints=neighbors
        result.retainedPoints.formUnion(neighbors)
        result.challengePoints.subtract(neighbors)
        result.weakWhiteChallengePoints.subtract(neighbors)
        result.unresolvedPoints.removeAll()
        return result
    }
}
