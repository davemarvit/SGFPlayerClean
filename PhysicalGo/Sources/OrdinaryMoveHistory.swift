import Foundation

/// One previously verified physical position and one admitted detector image.
/// The caller owns freshness, the turn, conflicts and repeated observations.
/// This evidence can only retain other points. It never supplies the move.
struct OrdinaryMoveHistory {
    typealias View = (frame: GrayFrame, grid: BoardCalibration)
    let move: Int
    let locatedByOutline: Bool
    let cells: [String]
    let previous: View
    let current: View

    private static func body(_ view: View, point: Int, color: Occupancy) -> Bool {
        let n = view.grid.size
        var hits = 0
        for dx in [-0.2, 0, 0.2] {
            for dy in [-0.2, 0, 0.2] {
                let center = view.grid.point(col: Double(point%n)+dx, row: Double(point/n)+dy)
                guard let v = view.frame.patchMean(center) else { return false }
                if color == .black ? v < 0.35 : v > 0.80 { hits += 1 }
            }
        }
        return hits >= 8
    }

    init?(move: Int, color: Occupancy, cells: [String], previous: View, current: View, locatedByOutline: Bool) {
        let n = current.grid.size
        guard previous.grid.size == n, cells.indices.contains(move), cells[move] == "empty",
              let predicted = PhysicalMoveInference.position(after: move, board: cells,
                                                             size: n, color: color.rawValue),
              cells.indices.allSatisfy({ $0 == move || predicted[$0] == cells[$0] }),
              locatedByOutline || Self.body(current, point: move, color: color),
              let before = HistoryAppearancePatch.sample(previous.frame, previous.grid, move),
              let after = HistoryAppearancePatch.sample(current.frame, current.grid, move) else { return nil }
        let shift = HistoryAppearancePatch.surroundingBrightnessShift(previous: previous.frame,
            previousGrid: previous.grid, current: current.frame, currentGrid: current.grid, point: move)
        guard before.hasCoherentChange(to: after, surroundingShift: shift, toward: color) else { return nil }
        self.cells = cells
        self.move = move
        self.locatedByOutline = locatedByOutline
        self.previous = previous
        self.current = current
    }

    /// A shifted established stone must still cover its original center.
    /// Compare the same disk, allowing at most one eighth of a grid interval.
    /// Never translate a vacancy to find a better match.
    func sameStone(_ p: Int, color: Occupancy) -> Bool {
        guard color.stone != nil, Self.body(previous, point: p, color: color),
              Self.body(current, point: p, color: color),
              let before = HistoryAppearancePatch.sample(previous.frame, previous.grid, p)
        else { return false }
        for i in -2...2 {
            for j in -2...2 where i*i+j*j <= 4 {
                if let test = HistoryAppearancePatch.sample(current.frame, current.grid, p,
                    offset: .init(x: Double(i)/16, y: Double(j)/16)), before.matches(test) { return true }
            }
        }
        return false
    }

    /// Compare a fixed grid patch. Where an established stone hides an arm
    /// of the crossing, inspect the visible arm and wood beyond each edge.
    func sameVacancy(_ p: Int, readings: [IntersectionReading], bright: Bool = false) -> Bool {
        guard !bright || locatedByOutline else {return false}
        return Self.sameVacancy(p, cells: cells, readings: readings, previous: previous, current: current, bright: bright)
    }

    static func sameVacancy(_ p: Int, cells: [String], readings: [IntersectionReading],
                            previous: View, current: View, bright: Bool = false) -> Bool {
        guard previous.grid.size == current.grid.size, cells.count == current.grid.size * current.grid.size,
              readings.count == cells.count, cells.indices.contains(p), cells[p] == "empty",
              let before = HistoryAppearancePatch.sample(previous.frame, previous.grid, p),
              let after = HistoryAppearancePatch.sample(current.frame, current.grid, p),
              bright ? before.matchesBrightGrid(after) : before.matches(after) else { return false }
        let n = current.grid.size, row = p/n, col = p%n
        let directions = [(1,0),(-1,0),(0,1),(0,-1)]
        func outside(_ dx: Int, _ dy: Int) -> Bool {
            !(0..<n).contains(col+dx) || !(0..<n).contains(row+dy)
        }
        var arms = 0, established = false, edges = 0
        for (dx,dy) in directions {
            func level(_ view: View, _ along: Double, _ across: Double) -> Double? {
                let x = Double(col)+Double(dx)*along-Double(dy)*across
                let y = Double(row)+Double(dy)*along+Double(dx)*across
                let pt = view.grid.point(col: x, row: y)
                guard min(pt.x,1-pt.x)*Double(view.frame.width-1) >= 1,
                      min(pt.y,1-pt.y)*Double(view.frame.height-1) >= 1 else { return nil }
                return view.frame.patchMean(pt)
            }
            if outside(dx,dy) {
                edges += 1
                // At a corner only sample toward the other outward normal.
                let offsets: [Double] = outside(-dy,dx) ? [0,0.1,0.2] :
                    outside(dy,-dx) ? [0,-0.1,-0.2] : [-0.2,-0.1,0,0.1,0.2]
                for d in [0.18,0.26,0.34] {
                    for u in offsets {
                        guard let a = level(previous,d,u), let b = level(current,d,u),
                              (bright ? 0.65...0.94 : 0.45...0.80).contains(a),
                              (bright ? 0.65...0.94 : 0.45...0.80).contains(b),
                              abs(a-b) <= 0.065 else { return false }
                    }
                }
                continue
            }
            let q = p+dy*n+dx
            if cells[q] != "empty", let color = Occupancy(rawValue: cells[q]),
               readings[q].occupancy == color, readings[q].confidence >= 0.8,
               Self.body(previous, point: q, color: color), Self.body(current, point: q, color: color) {
                established = true
            }
            var hits = 0
            for d in [0.18,0.26,0.33] {
                if [-0.05,0,0.05].contains(where: { u in
                    guard let line = level(current,d,u), let left = level(current,d,u-0.12),
                          let right = level(current,d,u+0.12) else { return false }
                    return min(left,right)-line >= 0.045
                }) { hits += 1 }
            }
            if hits >= 2 { arms += 1 }
        }
        // Bright wood can overlap the level of a white stone. Require
        // every printed arm on this edge, including the inward arm.
        if bright {return edges == 1 && arms == 3}
        return arms >= 2 || (arms == 1 && established)
    }
}
