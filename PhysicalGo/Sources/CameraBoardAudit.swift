/// Verifies a baseline candidate using the detector's readings from one exposure.
/// Supply the raw observation and the alignment and hand verdict for that same
/// exposure. The caller owns the image, game position and publication binding.
enum CameraBoardAudit {
    enum Rejection: Equatable {
        case invalidSetup
        case missingObservation
        case invalidCaptureTime
        case stale
        case unaligned
        case obstruction
        case lightingBlocked
        case lightingAdjusted
        case manualCorrection
        case trackedAssignments
        case incompleteBoard
        case invalidCoordinate(row: Int, col: Int)
        case duplicatePoint(Int)
        case uncertainPoint(Int)
        case differentPoint(Int)
    }

    enum Result: Equatable {
        case verified
        case cancelled
        case rejected(Rejection)
    }

    static func evaluate(_ observation: BoardObservation?, expected: [Occupancy], size: Int,
                         aligned: Bool, handObstructed: Bool?, capturedAt: Double?,
                         now: Double, maximumAge: Double, isCurrent: () -> Bool) -> Result {
        guard isCurrent() else { return .cancelled }
        guard [9, 13, 19].contains(size), expected.count == size * size,
              !expected.contains(.uncertain) else { return .rejected(.invalidSetup) }
        guard let observation else { return .rejected(.missingObservation) }
        guard observation.size == size else { return .rejected(.invalidSetup) }
        guard let capturedAt, capturedAt.isFinite, capturedAt >= 0, now.isFinite, now >= capturedAt,
              observation.capturedAt == nil || observation.capturedAt == capturedAt,
              maximumAge.isFinite, maximumAge > 0 else { return .rejected(.invalidCaptureTime) }
        guard now - capturedAt < maximumAge else { return .rejected(.stale) }
        guard aligned else { return .rejected(.unaligned) }
        guard handObstructed == false, observation.handObstructed != true else { return .rejected(.obstruction) }
        guard !observation.lightingBlocked else { return .rejected(.lightingBlocked) }
        // Lighting recovery can choose a corrected result despite a few
        // disagreements with the uncorrected appearance. Keep the prior baseline.
        guard !observation.lightingAdjusted else { return .rejected(.lightingAdjusted) }
        guard observation.manualPoints.isEmpty else { return .rejected(.manualCorrection) }
        guard observation.trackedAssignments.isEmpty else { return .rejected(.trackedAssignments) }
        guard observation.readings.count == expected.count else { return .rejected(.incompleteBoard) }

        var seen = Array(repeating: false, count: expected.count)
        for reading in observation.readings {
            guard isCurrent() else { return .cancelled }
            guard (0..<size).contains(reading.row), (0..<size).contains(reading.col) else {
                return .rejected(.invalidCoordinate(row: reading.row, col: reading.col))
            }
            let point = reading.row * size + reading.col
            guard !seen[point] else { return .rejected(.duplicatePoint(point)) }
            seen[point] = true
            guard reading.occupancy != .uncertain, (0...1).contains(reading.confidence),
                  reading.confidence > 0, reading.delta.isFinite,
                  reading.occupancy != .empty || !observation.coveredGridPoints.contains(point) else {
                return .rejected(.uncertainPoint(point))
            }
            guard reading.occupancy == expected[point] else { return .rejected(.differentPoint(point)) }
        }

        // The owner rechecks cancellation and freshness when it commits the image.
        return isCurrent() ? .verified : .cancelled
    }
}
