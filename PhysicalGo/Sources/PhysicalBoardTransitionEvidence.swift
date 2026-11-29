import Foundation

/// Reconciles one admitted observation with the controller's existing accepted
/// physical labels. No game state, temporal witnesses, pixel baselines or leases
/// live here. The caller owns context resets and the returned challenge set.
enum PhysicalBoardTransitionEvidence {
    struct Result {
        var valid=false
        var values:[String?]
        var freshPoints=Set<Int>()
        var retainedPoints=Set<Int>()
        var candidatePoints=Set<Int>()
        var changedPoints=Set<Int>()
        var uniquelyLocatedPoints=Set<Int>()
        var ambiguousPoints=Set<Int>()
        var assignmentOffsets=[Int:Double]()
        /// Quarantine for the NEXT observation, not an automatic rejection:
        /// fresh positive values remain usable; weak fallback at these points
        /// is forbidden until positive restoration or an accepted transition.
        var challengePoints=Set<Int>()
        var unresolvedPoints=Set<Int>()
        var unresolvedPlacementNeighbors=[Int:[Int]]()
        var freshEmptyPlacementNeighbors=[Int:[Int]]()
        var reusedPlacementNeighbors=[Int:[Int]]()
    }

    static func reconcile(observation:BoardObservation,expected:[String],accepted:[String]?,
                          pendingPoint:Int?,expectedPlacementColor:Occupancy?,
                          quarantined:Set<Int>=[])->Result {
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
        func positive(_ p:Int)->Bool {
            guard let r=byPoint[p] else {return false}
            return r.confidence>=0.8 && r.occupancy != .uncertain && !manual.contains(p)
        }
        // Every positive addition survives. Selection/legality belongs to the
        // ordinary Go controller; reference-relative delta is never motion rank.
        for p in expected.indices where positive(p) {
            let r=byPoint[p]!
            if r.occupancy.rawValue != expected[p] {result.changedPoints.insert(p)}
            if r.occupancy.stone != nil,r.occupancy==expectedPlacementColor,
               expected[p]=="empty" || p==pendingPoint {result.candidatePoints.insert(p)}
        }
        for p in result.candidatePoints where !manual.contains(p) && !aliases.contains(p) {
            guard byPoint[p]!.confidence>=0.94,offsets[p]==0,
                  shapes.contains(where:{$0.row*size+$0.col==p && $0.quality>=0.94 &&
                    (0.36...0.65).contains($0.radiusCol) && (0.36...0.65).contains($0.radiusRow)}) else {continue}
            result.uniquelyLocatedPoints.insert(p)
        }
        var geometricChallenges=Set<Int>()
        for p in expected.indices {
            let r=byPoint[p]!,crossing=ImagePoint(x:Double(p%size),y:Double(p/size))
            if (r.occupancy == .empty || (!positive(p) && accepted?[p]=="empty")),
               (observation.coveredGridPoints.contains(p) ||
                contradictionShapes.contains(where:{$0.quality>=0.78 && $0.contains(crossing)})) {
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
        for p in expected.indices {
            if let accepted,positive(p),!result.ambiguousPoints.contains(p),!aliases.contains(p),!geometricChallenges.contains(p),
               byPoint[p]!.occupancy.rawValue==accepted[p] {
                result.challengePoints.remove(p)
            } else if let accepted,positive(p),byPoint[p]!.occupancy.rawValue != accepted[p] {
                result.challengePoints.insert(p)
            }
            // A separately visible but unclassified object cannot vanish into
            // accepted-empty history merely because its color score is weak.
            if accepted?[p]=="empty",!positive(p),
               observation.coveredGridPoints.contains(p) || contradictionShapes.contains(where:{$0.row*size+$0.col==p && $0.quality>=0.78}) {
                result.challengePoints.insert(p)
            }
        }
        result.challengePoints.formUnion(geometricChallenges)
        // Keep the original neighbor rule for every new stone, including wrong
        // colors. Only CURRENT unique geometry plus unchallenged accepted empty
        // neighbors permits retention; a missing fit/offset is never unique.
        for p in expected.indices where positive(p) && byPoint[p]!.occupancy.stone != nil &&
            (byPoint[p]!.occupancy.rawValue != expected[p] || p==pendingPoint) {
            let row=p/size,col=p%size
            for r in max(0,row-1)...min(size-1,row+1) {
                for c in max(0,col-1)...min(size-1,col+1) {
                    let q=r*size+c
                    guard q != p,expected[q]=="empty",let neighbor=byPoint[q],
                          neighbor.occupancy == .uncertain || neighbor.confidence<0.8 else {continue}
                    if neighbor.occupancy == .empty,observation.hasFreshEmptyCrossingEvidence(at:q),!manual.contains(q),!aliases.contains(q) {
                        result.freshEmptyPlacementNeighbors[p,default:[]].append(q)
                    } else if result.uniquelyLocatedPoints.contains(p),accepted?[q]=="empty",
                              !result.challengePoints.contains(q),!manual.contains(q),!aliases.contains(q),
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
        // trackedAssignments describes the existing tracker's current geometric
        // association, not a newly detected extra object. Its fresh established
        // labels and unchallenged weak aliases retain their ordinary meaning.
        // Aliases never resolve a NEW placement's competing neighbor above;
        // actual crossing coverage/positive changes still quarantine them here.
        for p in expected.indices {
            let r=byPoint[p]!
            let fresh=positive(p) && !result.ambiguousPoints.contains(p) && !geometricChallenges.contains(p)
            if fresh {
                result.values[p]=r.occupancy.rawValue;result.freshPoints.insert(p)
            } else if !manual.contains(p),p != pendingPoint,accepted?[p]==expected[p],
                      !result.challengePoints.contains(p),
                      !(result.ambiguousPoints.contains(p) && positive(p) &&
                        (r.occupancy.rawValue != expected[p] || result.unresolvedPlacementNeighbors[p] != nil)) {
                result.values[p]=expected[p];result.retainedPoints.insert(p)
            }
            if result.values[p] != nil {result.unresolvedPoints.remove(p)}
        }
        return result
    }
}
