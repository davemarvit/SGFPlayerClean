import Foundation

@MainActor enum PreReviewClockExportTests {
    private static let unknownMove = 173
    private static let clockProperties = ["BL", "WL", "OB", "OW"]
    private static let metadataNames = ["game.sgf", "game.clock.json", "game.pending.json", "game.reviews.json"]

    static func run() throws -> Int {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("pre-review-export-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        var passed = false
        defer { if passed { try? FileManager.default.removeItem(at: root) } }
        var checks = 0
        func check(_ condition: Bool, _ message: String) throws {
            checks += 1
            guard condition else {
                throw NSError(domain: "PreReviewClockExportTests", code: checks, userInfo: [
                    NSLocalizedDescriptionKey: message + " Retained metadata: " + root.path,
                ])
            }
        }

        let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("Fixtures/ResumeVerification")
        for name in metadataNames {
            try FileManager.default.copyItem(at: fixtures.appendingPathComponent(name),
                                             to: root.appendingPathComponent(name))
        }
        let recording = root.appendingPathComponent("game.sgf")
        func moveProperties(_ data: String) throws -> [[String: [String]]] {
            try SGFParser.parse(text: data).mainLineNodes.map(\.props)
                .filter { $0["B"] != nil || $0["W"] != nil }
        }
        let prefix = try moveProperties(String(contentsOf: recording, encoding: .utf8))
        try check(prefix.count == 172 && prefix.last?["WL"] != nil,
                  "The original timed 172-move prefix was not loaded")
        let original = GameRecorder(storage: root, deferredLocations: false)
        original.clock.audible = false
        try original.restoreSavedGame(from: recording)
        try check(original.moveCount == 172 && original.pendingMoveCount == 1 &&
                  original.tentativeHistory.tentativeSequences == [[88]],
                  "The fixture's exact pending move was not restored")
        let beforeReviewHistory = original.reviewHistory.sections.map { ($0.id, $0.recoverySource) }
        try check(beforeReviewHistory.contains { $0.1 != nil }, "The source recovery provenance was not loaded")

        struct FixtureObservation: Decodable { let position: String }
        let source = try JSONDecoder().decode(FixtureObservation.self,
            from: Data(contentsOf: fixtures.appendingPathComponent("observation.json")))
        try check(source.position.count == 361 && source.position.allSatisfy { ".?BW".contains($0) },
                  "Invalid retained board metadata")
        let readings = source.position.enumerated().map { offset, symbol -> IntersectionReading in
            let occupancy: Occupancy
            switch symbol {
            case "B": occupancy = .black
            case "W": occupancy = .white
            case "?": occupancy = .uncertain
            default: occupancy = .empty
            }
            return IntersectionReading(row: offset / 19, col: offset % 19, occupancy: occupancy,
                                       confidence: 1, delta: 0)
        }
        // Replay board labels from the tracked fixture. Its historical capture
        // timestamp is deliberately not substituted with the processing clock.
        let observation = BoardObservation(readings: readings, size: 19)
        let now = ProcessInfo.processInfo.systemUptime
        for index in 0..<10 {
            original.consume(observation, now: now + Double(index) * 0.21)
        }
        original.clock.requestResume()
        try check(original.resume() == .checking, "The fixture did not enter clear-board verification")
        for index in 0..<12 {
            original.consume(observation, now: now + 3 + Double(index) * 0.21)
            if original.moveCount == unknownMove { break }
        }

        let black = original.clock.engine.black, white = original.clock.engine.white
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let evidence = try encoder.encode(original.clock.pressEvidence)
        let clocks = try encoder.encode(original.clock.moves)
        let timingNote = original.clock.timingNote
        let expectedPoint = SGFCoordinates.toSGF(x: 88 % 19, y: 88 / 19)
        func checkExport(_ nodes: [[String: [String]]]) throws {
            try check(nodes.count == unknownMove && Array(nodes.prefix(prefix.count)) == prefix,
                      "Export changed an accepted prefix node or failed to retain move 173")
            try check(nodes.last?["B"] == [expectedPoint] && nodes.last?["W"] == nil &&
                      clockProperties.allSatisfy { nodes.last?[$0] == nil },
                      "Move 173 was misplaced or exported an unverified balance as measured")
        }
        func checkTiming(_ recorder: GameRecorder) throws {
            try check(recorder.moveCount == unknownMove && recorder.pendingMoveCount == 0 &&
                      recorder.nextPlayer == .white && !recorder.clock.engine.blackToPlay &&
                      !recorder.clock.running && recorder.clock.needsCorrection && recorder.clock.requiresReview &&
                      recorder.clock.saveError == nil,
                      "A saved board location started the clock, reopened as pending or cleared timing review")
            try check(recorder.clock.engine.black == black && recorder.clock.engine.white == white &&
                      recorder.clock.timingNote == timingNote && timingNote != nil,
                      "Round-trip changed the held balances or missing-timing explanation")
            let press = recorder.clock.pressEvidence.filter { $0.number == unknownMove }
            try check(press.allSatisfy { $0.estimate == nil && !$0.applied } &&
                      (recorder.clock.moves + recorder.clock.provisionalMoves)
                        .allSatisfy { $0.number != unknownMove || $0.estimate == nil },
                      "An unobserved press was estimated or applied")
            let actualEvidence = try encoder.encode(recorder.clock.pressEvidence)
            let actualClocks = try encoder.encode(recorder.clock.moves)
            try check(actualEvidence == evidence && actualClocks == clocks,
                      "Round-trip changed the existing measured or unknown press provenance")
            let reviewHistory = recorder.reviewHistory.sections.map { ($0.id, $0.recoverySource) }
            try check(reviewHistory.count == beforeReviewHistory.count &&
                      zip(reviewHistory, beforeReviewHistory).allSatisfy { $0.0 == $1.0 && $0.1 == $1.1 },
                      "Round-trip changed saved recovery sections or provenance")
        }

        try checkTiming(original)
        try checkExport(moveProperties(original.sgf()))
        try check(original.flushForExit(), "The unreviewed clocks did not save at exit")
        try checkExport(moveProperties(String(contentsOf: recording, encoding: .utf8)))

        for _ in 0..<2 {
            let reopened = GameRecorder(storage: root, deferredLocations: false)
            reopened.clock.audible = false
            try reopened.restoreSavedGame(from: recording)
            try checkTiming(reopened)
            try check(reopened.resume() == .clockReview && !reopened.clock.running,
                      "Ordinary Resume bypassed the unresolved clock review")
            try checkExport(moveProperties(reopened.sgf()))
            try check(reopened.flushForExit(), "A reopened unreviewed game did not save at exit")
            try checkExport(moveProperties(String(contentsOf: recording, encoding: .utf8)))
        }
        passed = true
        return checks
    }
}
