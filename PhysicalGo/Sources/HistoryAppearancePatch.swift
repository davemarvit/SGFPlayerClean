import Foundation

// A local appearance witness for a crossing the player reviewed under glare.
// This carries no occupancy label. The game controller owns its lifetime.
struct HistoryAppearancePatch: Codable, Equatable {
    private let samples: [UInt8]
    private static let side = 9

    static func sample(_ frame: GrayFrame, _ calibration: BoardCalibration, _ point: Int,
                       offset: ImagePoint = .init(x: 0, y: 0)) -> Self? {
        let size = calibration.size
        guard (0..<(size * size)).contains(point) else { return nil }
        let row = Double(point / size) + offset.y
        let col = Double(point % size) + offset.x
        var samples = [UInt8]()
        samples.reserveCapacity(side * side)
        // Cover the center and rim of a normal stone, in board coordinates.
        for dy in -4...4 {
            for dx in -4...4 {
                let location = calibration.point(col: col + Double(dx) * 0.09375,
                                                 row: row + Double(dy) * 0.09375)
                guard let light = frame.patchMean(location), (0...1).contains(light) else { return nil }
                samples.append(UInt8((light * 255).rounded()))
            }
        }
        return Self(samples: samples)
    }

    /// A lost stone changes the level across its body. Small displacements of
    /// highlights or printed lines can change individual pixels in both directions.
    func hasCoherentChange(to current: Self, surroundingShift: Int = 0, toward color: Occupancy? = nil) -> Bool {
        guard samples.count == Self.side * Self.side, current.samples.count == samples.count else { return false }
        var brighter = 0
        var darker = 0
        for (before, after) in zip(samples, current.samples) {
            let difference = Int(after) - Int(before) - surroundingShift
            if difference > 7 { brighter += 1 }
            if difference < -7 { darker += 1 }
        }
        // A new stone must change a formerly empty patch in the direction
        // of its observed color. Other callers also detect removals.
        if color == .black { return darker * 2 > samples.count }
        if color == .white { return brighter * 2 > samples.count }
        return max(brighter, darker) * 2 > samples.count
    }

    /// Compare a ring outside the stone body in both calibrated images. A
    /// passing change in illumination usually affects the center and rim alike.
    static func surroundingBrightnessShift(previous: GrayFrame, previousGrid: BoardCalibration,
                                           current: GrayFrame, currentGrid: BoardCalibration, point: Int) -> Int {
        let row = Double(point / currentGrid.size), col = Double(point % currentGrid.size)
        var shifts = [Int]()
        for sample in 0..<16 {
            let angle = Double(sample) * .pi / 8
            let x = col + 0.72 * cos(angle), y = row + 0.72 * sin(angle)
            guard let before = previous.patchMean(previousGrid.point(col: x, row: y)),
                  let after = current.patchMean(currentGrid.point(col: x, row: y)) else { continue }
            shifts.append(Int(((after - before) * 255).rounded()))
        }
        guard shifts.count >= 8 else { return 0 }
        shifts.sort()
        return shifts[shifts.count / 2]
    }

    struct LocalChange {
        let signedTarget:Double, strongestOther:Double
        // A clear lead of half the minimum stone contrast, in addition to
        // the signed surface change. Never use rank to discard another move.
        var dominant:Bool {signedTarget>=0.15 && signedTarget-strongestOther>=0.075}
    }

    // Compare each crossing to itself, then subtract the median shift of
    // its neighbors. Median sampling limits the effect of moving grid lines,
    // highlights and the edges of adjacent stones. Only run on a doubtful
    // assignment with a matching, verified image of the previous position.
    static func localChange(previous:GrayFrame,previousGrid:BoardCalibration,
                            current:GrayFrame,currentGrid:BoardCalibration,
                            point:Int,color:Occupancy)->LocalChange? {
        let n=currentGrid.size
        guard n>=3,previousGrid.size==n,(0..<n*n).contains(point),color.stone != nil else {return nil}
        var shifts=[Double]()
        for p in 0..<(n*n) {
            var samples=[Double]()
            for dy in [-0.20,0,0.20] {
                for dx in [-0.20,0,0.20] {
                    let x=Double(p%n)+dx,y=Double(p/n)+dy
                    guard let before=previous.patchMean(previousGrid.point(col:x,row:y)),
                          let after=current.patchMean(currentGrid.point(col:x,row:y)) else {return nil}
                    samples.append(after-before)
                }
            }
            shifts.append(samples.sorted()[4])
        }
        var target=0.0,other=0.0
        for p in shifts.indices {
            let x=p%n,y=p/n
            var neighbors=[Double]()
            for row in max(0,y-1)...min(n-1,y+1) {
                for col in max(0,x-1)...min(n-1,x+1) where row*n+col != p {
                    neighbors.append(shifts[row*n+col])
                }
            }
            let residual=shifts[p]-neighbors.sorted()[neighbors.count/2]
            if p==point {target=color == .black ? -residual:residual}
            else {other=max(other,abs(residual))}
        }
        return LocalChange(signedTarget:target,strongestOther:other)
    }

    /// On a bright perimeter require a stable pattern after a small uniform
    /// lighting change. The caller separately verifies the exterior and ink.
    func matchesBrightGrid(_ current: Self) -> Bool {
        guard samples.count == Self.side * Self.side, current.samples.count == samples.count else {return false}
        let differences = zip(samples, current.samples).map { Int($1) - Int($0) }
        let shift = differences.reduce(0,+) / differences.count
        guard abs(shift) <= 16 else {return false}
        return differences.reduce(0) { $0 + abs($1-shift) } <= 7 * differences.count
    }

    /// Conservative agreement with the fixed, user-reviewed appearance.
    /// Missing samples or a change in brightness require fresh evidence.
    func matches(_ current: Self) -> Bool {
        guard samples.count == Self.side * Self.side, current.samples.count == samples.count else { return false }
        var total = 0
        for (previous, observed) in zip(samples, current.samples) {
            total += abs(Int(previous) - Int(observed))
        }
        return total <= 7 * samples.count
    }
}
