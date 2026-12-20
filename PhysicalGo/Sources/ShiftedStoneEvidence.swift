import Foundation

/// A current image can explain two neighboring readings with one previously
/// accepted stone. Neither point supplies fresh vacancy or a placement witness.
struct ShiftedStoneEvidence: Equatable {
    let origin: Int
    let neighbor: Int

    /// The caller supplies the last verified physical position, before any
    /// pending move. The detector's raw readings and masks remain unchanged.
    static func find(in observation: BoardObservation, accepted: [String], excluding: Set<Int>,
                     frame: GrayFrame, grid: BoardCalibration) -> ShiftedStoneEvidence? {
        let size = grid.size
        guard size == observation.size, accepted.count == size*size,
              observation.readings.count == accepted.count, observation.handObstructed == false,
              !observation.lightingBlocked, observation.manualPoints.isEmpty,
              observation.evidenceFrameID == frame.patchIdentity else { return nil }
        var match: ShiftedStoneEvidence?
        for (q, reading) in observation.readings.enumerated() {
            guard accepted[q] == "empty", !excluding.contains(q),
                  (reading.occupancy == .black && reading.confidence >= 0.8) ||
                  reading.occupancy == .uncertain else { continue }
            let row = q/size, col = q%size
            guard reading.row == row, reading.col == col,
                  row > 0, col > 0, row < size-1, col < size-1 else { continue }
            let origins = [q-size, q+size, q-1, q+1].filter { p in
                accepted[p] == "black" && observation.readings[p].occupancy == .uncertain
            }
            guard origins.count == 1, let p = origins.first, !excluding.contains(p),
                  observation.readings[p].row == p/size, observation.readings[p].col == p%size,
                  p/size > 0, p%size > 0, p/size < size-1, p%size < size-1 else { continue }
            let pair: Set<Int> = [p,q]
            guard pair.isDisjoint(with: observation.trackedAssignments.keys),
                  pair.isDisjoint(with: observation.trackedAssignments.values),
                  !pair.isSubset(of: observation.coveredGridPoints),
                  !observation.centeringEvidence.contains(where: { pair.contains($0.shape.row*size+$0.shape.col) })
            else { continue }
            let candidate = Self(origin:p, neighbor:q)
            guard candidate.singleBody(frame, grid, observation.footprints + observation.placementFits)
            else { continue }
            // Competing explanations for the same stone need another view.
            guard match == nil else { return nil }
            match = candidate
        }
        return match
    }

    private func singleBody(_ frame: GrayFrame, _ grid: BoardCalibration,
                            _ shapes: [StoneFootprint]) -> Bool {
        let size = grid.size
        let x = Double(origin%size), y = Double(origin/size)
        let dx = Double(neighbor%size)-x, dy = Double(neighbor/size)-y
        func sample(_ along: Double, _ across: Double) -> Double? {
            frame.patchMean(grid.point(col:x+along*dx-across*dy, row:y+along*dy+across*dx))
        }

        // Scan parallel to the displacement, off the printed grid line.
        // A second disk extends the dark span or covers one of the outside
        // wood samples. A centered replacement leaves the midpoint too far
        // from the original intersection. Measure everything in grid cells.
        var centers = [Double]()
        for across in [-0.20, -0.10, 0.10, 0.20] {
            guard let left = sample(-0.34, across), let right = sample(1.34, across),
                  (0.40...0.84).contains(left), (0.40...0.84).contains(right) else { return false }
            let threshold = min(0.46, min(left,right)-0.14)
            var body = [Int]()
            for i in -5...25 {
                guard let level = sample(Double(i)/20, across) else { return false }
                if level < threshold { body.append(i) }
            }
            guard let first = body.first, let last = body.last,
                  (13...22).contains(last-first), body.count >= last-first-1,
                  body.contains(10) else { return false }
            let center = Double(first+last)/40
            guard (0.275...0.75).contains(center) else { return false }
            centers.append(center)
        }
        guard let low = centers.min(), let high = centers.max(), high-low <= 0.15 else { return false }
        let middle = centers.reduce(0,+)/Double(centers.count)
        // Require width across the disk too. Do not explain a narrow rail,
        // an unbounded shadow, or a separate fitted stone as a displaced disk.
        for sign in [-1.0, 1.0] {
            guard let rim = sample(middle, sign*0.26), rim < 0.46,
                  let outside = sample(middle, sign*0.64), outside > rim+0.12 else { return false }
        }
        let center = ImagePoint(x:x+middle*dx,y:y+middle*dy)
        let a = ImagePoint(x:x,y:y), b = ImagePoint(x:x+dx,y:y+dy)
        let matching = shapes.filter { disk in
            let p = disk.row*size+disk.col
            return disk.quality >= 0.78 && (p == origin || p == neighbor || disk.contains(a) || disk.contains(b))
        }
        for disk in matching {
            guard (0.36...0.65).contains(disk.radiusCol), (0.36...0.65).contains(disk.radiusRow) else { return false }
            if hypot(disk.center.x-center.x, disk.center.y-center.y) >= 0.18 {
                // The nudge need not be exactly on the line joining the intersections.
                // Only a single outline may use a second, perpendicular measurement.
                guard matching.count == 1 else { return false }
                var offsets = [Double]()
                for delta in [-0.15, -0.075, 0.0, 0.075, 0.15] {
                    var lo = 0, hi = 0
                    guard let core = sample(middle+delta, 0), core < 0.46 else { return false }
                    for sign in [-1, 1] {
                        var end = 0
                        for n in 1...28 {
                            guard let level=sample(middle+delta, Double(sign*n)/40) else { return false }
                            if level >= 0.46 { break }
                            end = n
                        }
                        guard end < 28 else { return false }
                        if sign < 0 { lo = -end } else { hi = end }
                    }
                    guard (26...44).contains(hi-lo) else { return false }
                    offsets.append(Double(lo+hi)/80)
                }
                offsets.sort()
                let side=offsets[2]
                guard abs(side) <= 0.15, offsets[4]-offsets[0] <= 0.15,
                      hypot(disk.center.x-center.x+side*dy, disk.center.y-center.y-side*dx) < 0.18
                else { return false }
            }
        }
        return true
    }
}
