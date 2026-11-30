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
