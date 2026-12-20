@main struct CameraBoardAuditTests {
    static func main() {
        let size = 19
        var expected = Array(repeating: Occupancy.empty, count: size * size)
        expected[0] = .white
        expected[180] = .black
        expected[360] = .white

        func reading(at point: Int, as occupancy: Occupancy, confidence: Double = 0.9,
                     delta: Double = 0) -> IntersectionReading {
            .init(row: point / size, col: point % size, occupancy: occupancy,
                  confidence: confidence, delta: delta)
        }
        let full = BoardObservation(readings: expected.indices.map { reading(at: $0, as: expected[$0]) },
                                    size: size, capturedAt: 100)
        func evaluate(_ observation: BoardObservation?, target: [Occupancy]? = nil, boardSize: Int = 19,
                      aligned: Bool = true, hand: Bool? = false, capturedAt: Double? = 100,
                      now: Double = 100.0625, maximumAge: Double = 0.125,
                      isCurrent: () -> Bool = { true }) -> CameraBoardAudit.Result {
            CameraBoardAudit.evaluate(observation, expected: target ?? expected, size: boardSize,
                                      aligned: aligned, handObstructed: hand, capturedAt: capturedAt,
                                      now: now, maximumAge: maximumAge, isCurrent: isCurrent)
        }

        precondition(evaluate(full) == .verified)
        var changed = full
        changed.readings.reverse()
        precondition(evaluate(changed) == .verified, "Each cell maps by its coordinates")
        for boardSize in [9, 13] {
            let count = boardSize * boardSize
            let target = Array(repeating: Occupancy.empty, count: count)
            let observation = BoardObservation(readings: (0..<count).map {
                .init(row: $0 / boardSize, col: $0 % boardSize, occupancy: .empty, confidence: 0.9, delta: 0)
            }, size: boardSize)
            precondition(evaluate(observation, target: target, boardSize: boardSize) == .verified)
        }

        changed = full
        changed.readings[360] = reading(at: 360, as: .uncertain, confidence: 0.95)
        precondition(evaluate(changed) == .rejected(.uncertainPoint(360)))
        for different in [Occupancy.empty, .black] {
            changed.readings[360] = reading(at: 360, as: different)
            precondition(evaluate(changed) == .rejected(.differentPoint(360)))
        }
        changed = full
        changed.readings[2] = reading(at: 2, as: .black)
        precondition(evaluate(changed) == .rejected(.differentPoint(2)))
        changed = full
        changed.readings.removeLast()
        precondition(evaluate(changed) == .rejected(.incompleteBoard))
        changed.readings.append(changed.readings[0])
        precondition(evaluate(changed) == .rejected(.duplicatePoint(0)))
        changed = full
        changed.readings[360] = .init(row: 19, col: -1, occupancy: .white, confidence: 1, delta: 0)
        precondition(evaluate(changed) == .rejected(.invalidCoordinate(row: 19, col: -1)))
        for confidence in [0, -0.1, 1.1, Double.nan, .infinity] {
            changed.readings[360] = reading(at: 360, as: .white, confidence: confidence)
            precondition(evaluate(changed) == .rejected(.uncertainPoint(360)))
        }
        changed.readings[360] = reading(at: 360, as: .white, delta: .nan)
        precondition(evaluate(changed) == .rejected(.uncertainPoint(360)))
        changed = full
        changed.coveredGridPoints = [1]
        precondition(evaluate(changed) == .rejected(.uncertainPoint(1)))
        changed.coveredGridPoints = [0]
        precondition(evaluate(changed) == .verified, "A stone can account for the missing rails")

        changed = full
        changed.manualPoints = [180]
        precondition(evaluate(changed) == .rejected(.manualCorrection))
        changed = full
        changed.trackedAssignments = [180: 179]
        precondition(evaluate(changed) == .rejected(.trackedAssignments))
        changed = full
        changed.lightingBlocked = true
        precondition(evaluate(changed) == .rejected(.lightingBlocked))
        changed = full
        changed.lightingAdjusted = true
        precondition(evaluate(changed) == .rejected(.lightingAdjusted))
        changed = full
        changed.handObstructed = true
        precondition(evaluate(changed) == .rejected(.obstruction))
        precondition(evaluate(full, hand: true) == .rejected(.obstruction))
        precondition(evaluate(full, hand: nil) == .rejected(.obstruction))
        precondition(evaluate(full, aligned: false) == .rejected(.unaligned))
        precondition(evaluate(nil) == .rejected(.missingObservation))
        precondition(evaluate(full, boardSize: .max) == .rejected(.invalidSetup))
        precondition(evaluate(full, target: []) == .rejected(.invalidSetup))
        var invalidTarget = expected
        invalidTarget[360] = .uncertain
        precondition(evaluate(full, target: invalidTarget) == .rejected(.invalidSetup))
        precondition(evaluate(BoardObservation(readings: full.readings, size: 9)) == .rejected(.invalidSetup))

        precondition(evaluate(full, now: 100.125.nextDown) == .verified)
        precondition(evaluate(full, now: 100.125) == .rejected(.stale))
        precondition(evaluate(full, now: 100.125.nextUp) == .rejected(.stale))
        for timestamp in [nil, -1, 100.01, Double.nan, .infinity] {
            precondition(evaluate(full, capturedAt: timestamp) == .rejected(.invalidCaptureTime))
        }
        for time in [99.99, Double.nan, .infinity] {
            precondition(evaluate(full, now: time) == .rejected(.invalidCaptureTime))
        }
        for maximumAge in [0, -1, Double.nan, .infinity] {
            precondition(evaluate(full, maximumAge: maximumAge) == .rejected(.invalidCaptureTime))
        }

        for cancelAt in [1, 2, 170, 362, 363] {
            var checks = 0
            let result = evaluate(full, isCurrent: {
                checks += 1
                return checks < cancelAt
            })
            precondition(result == .cancelled && checks == cancelAt, "Stop at the first cancelled check")
        }
        print("Camera board audit tests passed")
    }
}
