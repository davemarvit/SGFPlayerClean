import Foundation

// A local appearance witness for a crossing the player reviewed under glare.
// This carries no occupancy label. The game controller owns its lifetime.
struct HistoryAppearancePatch: Codable, Equatable {
    private let samples: [UInt8]
    private static let side = 9

    static func sample(_ frame: GrayFrame, _ calibration: BoardCalibration, _ point: Int) -> Self? {
        let size = calibration.size
        guard (0..<(size * size)).contains(point) else { return nil }
        let row = Double(point / size)
        let col = Double(point % size)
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
    func hasCoherentChange(to current: Self, surroundingShift: Int = 0) -> Bool {
        guard samples.count == Self.side * Self.side, current.samples.count == samples.count else { return false }
        var brighter = 0
        var darker = 0
        for (before, after) in zip(samples, current.samples) {
            let difference = Int(after) - Int(before) - surroundingShift
            if difference > 7 { brighter += 1 }
            if difference < -7 { darker += 1 }
        }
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
