import Foundation

@MainActor enum PostHandOrderTests {
    private static let size = 9
    private static let empty = Array(repeating: Occupancy.empty, count: size * size)

    private struct Checks {
        var total = 0
        var failures: [String] = []

        mutating func expect(_ condition: Bool, _ message: String) {
            total += 1
            if !condition { failures.append(message) }
        }

        func finish() throws -> Int {
            if !failures.isEmpty {
                throw NSError(domain: "PostHandOrderTests", code: failures.count, userInfo: [
                    NSLocalizedDescriptionKey: failures.joined(separator: "\n"),
                ])
            }
            return total
        }
    }

    private static func observation(_ board: [Occupancy], capturedAt: Double, hand: Bool = false,
                                    confidence: [Int: Double] = [:], uncertain: Set<Int> = [],
                                    footprints: [StoneFootprint] = []) -> BoardObservation {
        let readings = board.enumerated().map { point, occupancy in
            IntersectionReading(row: point / size, col: point % size,
                                occupancy: uncertain.contains(point) ? .uncertain : occupancy,
                                confidence: confidence[point] ?? 1, delta: 0)
        }
        return BoardObservation(readings: readings, size: size, footprints: footprints,
                                capturedAt: capturedAt, handObstructed: hand)
    }

    private static func directStages(_ checks: inout Checks) {
        var game = SGFGame()
        game.boardSize = size
        let player = SGFPlayer()
        player.load(game: game)
        let base = player.board
        var first = empty
        first[10] = .black
        var second = first
        second[50] = .white

        func observe(_ board: [Occupancy], in history: inout MoveObservationHistory,
                     processedAt: Double, capturedAt: Double, confidence: Double = 1,
                     uncertain: Set<Int> = [], position: (SGFGame, BoardSnapshot)? = nil) {
            let view = observation(board, capturedAt: capturedAt, confidence: [50: confidence], uncertain: uncertain)
            let (observedGame, observedBase) = position ?? (game, base)
            precondition(history.noteFrame(now: processedAt), "Synthetic processing times must be distinct")
            _ = history.observe(readings: view.signature, game: observedGame, base: observedBase, now: processedAt,
                                recovering: false, unclearLimit: 4, observation: view)
        }

        var prefix = MoveObservationHistory()
        for time in [1.00, 1.21, 1.42, 1.63] {
            observe(first, in: &prefix, processedAt: time, capturedAt: time)
        }

        let finalTime = 1.84
        let cases: [(String, Double, Double, Set<Int>, Bool)] = [
            ("ordered stages", finalTime, 1, [], true),
            ("uncertainty over an unchanged stone", finalTime, 1, [10], true),
            ("uncertainty over an unchanged empty point", finalTime, 1, [20], false),
            ("move confidence 0.95", finalTime, 0.95, [], true),
            ("move confidence 0.949", finalTime, 0.949, [], false),
            ("duplicate timestamp", 1.00, 1, [], false),
            ("decreasing timestamp", 0.90, 1, [], false),
        ]
        for (name, captureTime, confidence, uncertain, expected) in cases {
            var history = prefix
            observe(second, in: &history, processedAt: finalTime, capturedAt: captureTime,
                    confidence: confidence, uncertain: uncertain)
            checks.expect(history.tentativeSequences.contains([10, 50]), "\(name): expected two-ply hypothesis")
            checks.expect(history.hasDirectOrderedStageEvidence(2, base: base) == expected,
                          "\(name): unexpected direct-stage result")
        }

        var retained = prefix
        observe(second, in: &retained, processedAt: finalTime, capturedAt: finalTime)
        guard let resumed = retained.retainedForResume() else {
            checks.expect(false, "Resume lost the two-ply premise")
            return
        }
        checks.expect(resumed.pendingCount == 2 && !resumed.hasDirectOrderedStageEvidence(2, base: base),
                      "Resume reused discarded direct-stage evidence")
        for offset in [-0.10, 0, 0.10] {
            var history = resumed
            observe(first, in: &history, processedAt: finalTime + 0.15, capturedAt: finalTime + offset)
            observe(second, in: &history, processedAt: finalTime + 0.36, capturedAt: finalTime + 0.36)
            checks.expect(history.pendingCount == 2, "Resume floor offset \(offset): two-ply premise was lost")
            checks.expect(history.hasDirectOrderedStageEvidence(2, base: base) == (offset > 0),
                          "Resume floor offset \(offset): only strictly newer captures can certify the stage")
        }

        var rebased = retained
        observe(second, in: &rebased, processedAt: 2.05, capturedAt: 2.05)
        var third = second
        third[70] = .black
        let rebaseFloor = 2.26
        observe(third, in: &rebased, processedAt: rebaseFloor, capturedAt: rebaseFloor)
        checks.expect(rebased.tentativeSequences == [[10, 50, 70]] && rebased.hasDirectOrderedStageEvidence(3, base: base),
                      "Rebase fixture did not establish three directly staged moves")
        precondition(player.tryPlayMove(color: .black, x: 1, y: 1) == nil)
        let accepted = player.board
        var recorded = game
        recorded.moves.append((.black, (1, 1)))
        rebased.rebase(after: 1, now: rebaseFloor)
        checks.expect(rebased.tentativeSequences == [[50, 70]] && !rebased.hasDirectOrderedStageEvidence(2, base: accepted),
                      "Rebase let a previously captured board certify a stage against the new accepted prefix")
        for offset in [-0.10, 0, 0.10] {
            var history = rebased
            observe(second, in: &history, processedAt: rebaseFloor + 0.15, capturedAt: rebaseFloor + offset,
                    position: (recorded, accepted))
            observe(third, in: &history, processedAt: rebaseFloor + 0.36, capturedAt: rebaseFloor + 0.36,
                    position: (recorded, accepted))
            checks.expect(history.tentativeSequences == [[50, 70]], "Rebase floor offset \(offset): suffix premise was lost")
            checks.expect(history.hasDirectOrderedStageEvidence(2, base: accepted) == (offset > 0),
                          "Rebase floor offset \(offset): only strictly newer captures can certify the stage")
        }
    }

    @MainActor private struct RecorderFixture {
        let recorder: GameRecorder
        var now = ProcessInfo.processInfo.systemUptime

        init(storage: URL, settings: LocalClockSettings) {
            self.init(recorder: GameRecorder(storage: storage, deferredLocations: false))
            recorder.start(size: size, now: now, clockSettings: settings)
        }

        init(recorder: GameRecorder) {
            self.recorder = recorder
            recorder.clock.audible = false
        }

        mutating func feed(_ board: [Occupancy], count: Int = 1, hand: Bool = false,
                           capturedAt: Double? = nil, confidence: [Int: Double] = [:],
                           uncertain: Set<Int> = [], footprints: [StoneFootprint] = []) {
            for _ in 0..<count {
                now += 0.21
                recorder.consume(observation(board, capturedAt: capturedAt ?? now, hand: hand,
                                             confidence: confidence, uncertain: uncertain, footprints: footprints), now: now)
            }
        }
    }

    private static let clockSettings = LocalClockSettings(kind: .fischer, mainSeconds: 100,
                                                         incrementSeconds: 5, maximumSeconds: 200)

    private static func captureAge(_ checks: inout Checks) {
        let recorder = GameRecorder(storage: nil, deferredLocations: false)
        let anchor = ProcessInfo.processInfo.systemUptime
        recorder.consume(observation(empty, capturedAt: anchor, hand: true), now: anchor)
        let oldCapture = anchor + 0.125
        let processedAt = oldCapture + 1.5
        recorder.consume(observation(empty, capturedAt: oldCapture, hand: true), now: processedAt)
        checks.expect(recorder.observationEvidence.observations.map(\.capturedAt) == [anchor],
                      "A strictly newer capture entered intake at the 1.5-second expiry boundary")
        let recentCapture = oldCapture + 0.125
        recorder.consume(observation(empty, capturedAt: recentCapture, hand: true), now: processedAt)
        checks.expect(recorder.observationEvidence.observations.map(\.capturedAt) == [anchor, recentCapture],
                      "A strictly newer capture inside the age boundary did not enter intake")
    }

    private static func timedAssignment(_ root: URL, checks: inout Checks) throws {
        var fixture = RecorderFixture(storage: root, settings: clockSettings)
        let recorder = fixture.recorder
        fixture.feed(empty, count: 7)
        let beforeHand = fixture.now
        fixture.feed(empty, hand: true)
        checks.expect(recorder.handOverBoard && recorder.state == .recording,
                      "Timed fixture did not enter the hand interruption")

        var board = empty
        let moves = [10, 50, 70]
        let offsetOutline = StoneFootprint(row: 1, col: 1, center: .init(x: 1.49, y: 1),
                                          radiusCol: 0.46, radiusRow: 0.46, quality: 0.99)
        for (offset, point) in moves.enumerated() {
            board[point] = offset.isMultiple(of: 2) ? .black : .white
            fixture.feed(board, count: 8, footprints: [offsetOutline])
        }
        let pending = recorder.clock.provisionalMoves
        let stamps = pending.compactMap { $0.estimate?.time }
        checks.expect(recorder.tentativeHistory.tentativeSequences.contains(moves) && !recorder.hasDeferredMoves,
                      "Clear staged order did not remain available for location assignment: \(recorder.status)")
        checks.expect(recorder.moveCount == 0 && recorder.clock.moves.isEmpty && !recorder.clock.requiresReview,
                      "Position assignment or clock review was applied before approval")
        checks.expect(pending.map(\.number) == [1, 2, 3] && pending.map(\.black) == [true, false, true],
                      "Expected exactly one provisional press per timed move")
        checks.expect(stamps.count == 3 && stamps.allSatisfy { $0 > beforeHand } &&
                      zip(stamps, stamps.dropFirst()).allSatisfy { $0 < $1 },
                      "Timed stages lost their ordered post-hand boundary timestamps")

        var reordered = MoveRecoveryDraft(recorder: recorder, observation: nil)
        reordered.clear()
        for point in moves.reversed() {
            checks.expect(reordered.add(.init(point / size, point % size), checkCameraColor: false) == nil,
                          "Reordered fixture should be legal from its final position alone")
        }
        let beforeReview = recorder.clock.engine
        checks.expect(recorder.approveRecovery(reordered) != nil && recorder.clock.engine == beforeReview &&
                      recorder.moveCount == 0 && samePresses(recorder.clock.provisionalMoves, pending),
                      "A legal reorder displaced the directly observed order or changed the pending clocks")

        var draft = MoveRecoveryDraft(recorder: recorder, observation: nil)
        draft.clear()
        for point in moves {
            checks.expect(draft.add(.init(point / size, point % size), checkCameraColor: false) == nil,
                          "Legal staged point \(point) could not be assigned")
        }
        checks.expect(recorder.approveRecovery(draft) == nil && recorder.moveCount == moves.count,
                      "Approving staged moves failed")
        checks.expect(recorder.clock.provisionalMoves.isEmpty && !recorder.clock.requiresReview &&
                      !recorder.clock.running && samePresses(recorder.clock.moves, pending),
                      "Assignment changed retained press boundaries or balances")
        let clock = recorder.clock.engine
        checks.expect(recorder.approveRecovery(draft) != nil && recorder.clock.engine == clock,
                      "Repeating an approval affected the clock")

        let export = recorder.sgf()
        let game = try SGFParser.parse(text: export)
        let nodes = Array(game.mainLineNodes.dropFirst())
        checks.expect(nodes.map { $0.props["B"]?.first ?? $0.props["W"]?.first } ==
                      moves.map { SGFCoordinates.toSGF(x: $0 % size, y: $0 / size) },
                      "Export lost the staged move order")
        checks.expect(nodes.count == 3 && nodes[0].props["BL"] != nil && nodes[1].props["WL"] != nil &&
                      nodes[2].props["BL"] != nil, "Export lost verified SGF clock properties")
        let provenance = recorder.clock.pressEvidence.map { ($0.number, $0.estimate, $0.applied) }
        let reopened = try reopen(recorder, storage: root, checks: &checks)
        checks.expect(reopened.sgf() == export && reopened.clock.engine == clock &&
                      !reopened.clock.requiresReview && samePresses(reopened.clock.moves, pending),
                      "Shutdown and reopen changed approved SGF, recorded press provenance, or balances")
        checks.expect(provenance.count == 3 && reopened.clock.pressEvidence.count == 3 &&
                      zip(reopened.clock.pressEvidence, provenance).allSatisfy { evidence, saved in
                          evidence.number == saved.0 && evidence.estimate == saved.1 && evidence.applied == saved.2
                      }, "Shutdown and reopen changed the applied clock evidence")
    }

    private static func missingStage(_ root: URL, checks: inout Checks) throws {
        var fixture = RecorderFixture(storage: root, settings: clockSettings)
        let recorder = fixture.recorder
        fixture.feed(empty, count: 7)
        let lastReliable = fixture.now
        let initialClock = recorder.clock.engine
        let export = recorder.sgf()
        fixture.feed(empty, hand: true)
        let handStamp = fixture.now

        var intermediate = empty
        intermediate[10] = .black
        var processed = 0
        recorder.onObservationProcessed = { _, _ in processed += 1 }
        fixture.feed(intermediate, capturedAt: handStamp + 1)
        fixture.feed(intermediate, capturedAt: handStamp)
        fixture.feed(intermediate, capturedAt: handStamp - 0.1)
        checks.expect(processed == 0 && recorder.handOverBoard,
                      "Future, duplicate, or out-of-order capture entered the recorder")

        var final = intermediate
        final[50] = .white
        fixture.feed(final)
        checks.expect(recorder.tentativeHistory.pendingCount == 2 && recorder.retainingTentativeMoves &&
                      recorder.status.contains("hand hid intermediate board states"),
                      "The final-only pair did not reach the multi-move order guard: \(recorder.status)")
        fixture.feed(final, count: 13)
        checks.expect(recorder.hasDeferredMoves && recorder.clock.requiresReview && !recorder.clock.running,
                      "Missing stages failed to retain order review and pause unresolved timing: \(recorder.status)")
        checks.expect(recorder.sgf() == export && recorder.clock.moves.isEmpty && recorder.clock.provisionalMoves.isEmpty,
                      "A final board invented SGF moves or clock presses")
        if let start = initialClock.anchor {
            checks.expect(abs(recorder.clock.engine.black.remaining -
                              (initialClock.black.remaining - (lastReliable - start))) < 0.001 &&
                          recorder.clock.engine.white == initialClock.white,
                          "Missing timing charged the unseen interval or awarded a Fischer increment")
        } else {
            checks.expect(false, "Missing-stage fixture never established the initial clock")
        }
        let stopped = recorder.clock.engine
        let timingNote = recorder.clock.timingNote
        let timingHold = recorder.clock.automaticPause
        let reopened = try reopen(recorder, storage: root, checks: &checks)
        checks.expect(reopened.sgf() == export && reopened.hasDeferredMoves && reopened.clock.requiresReview &&
                      reopened.clock.engine == stopped && reopened.clock.moves.isEmpty &&
                      reopened.clock.provisionalMoves.isEmpty,
                      "Shutdown and reopen changed the missing-order review, exported move list, or timing hold")
        checks.expect(timingHold?.reason.contains("no missing presses or increments were invented") == true &&
                      reopened.clock.automaticPause == timingHold && reopened.clock.timingNote == timingNote &&
                      reopened.clock.pressEvidence.isEmpty,
                      "Shutdown and reopen changed missing timing provenance")
    }

    private static func captureAcrossHand(_ root: URL, handBeforeFirstStage: Bool,
                                          removalConfidence: Double, suspectedShadow: Bool = false,
                                          checks: inout Checks) throws {
        let description = suspectedShadow ? "Capture after a suspected shadow" :
            "Capture with hand \(handBeforeFirstStage ? "before" : "between") stages at \(removalConfidence) confidence"
        let url = root.appendingPathComponent("capture-prefix-\(UUID().uuidString).sgf")
        // A previously recorded legal prefix surrounds three sides of cc. B[cc]
        // is legal and must be witnessed, because W[dc] then removes it.
        let prefix = "(;GM[1]FF[4]SZ[9]RU[Japanese]AP[PhysicalGo:0.134]C[False detection removed: verified correction.]" +
                     ";B[gg]BL[28.125]OB[4]C[Reviewed placement.];W[cb]WL[24.875]OW[3];B[hg];W[bc];B[gh];W[cd])"
        try prefix.write(to: url, atomically: true, encoding: .utf8)
        let recorder = GameRecorder(storage: root, deferredLocations: false)
        var fixture = RecorderFixture(recorder: recorder)
        try recorder.restoreSavedGame(from: url)
        recorder.attachClock(clockSettings)
        checks.expect(recorder.resume() == .checking, "\(description): fixture did not request board verification")
        let baseline = DeferredMoveHistory.states(recorder.positions.last!)
        fixture.feed(baseline, count: 7)
        checks.expect(recorder.moveCount == 6 && recorder.synchronized && recorder.clock.running,
                      "\(description): the prefix and clock never synchronized")
        let initial = try SGFParser.parse(text: recorder.sgf()).mainLineNodes
        let stone = 2 * size + 2
        let capture = stone + 1
        var stage = baseline
        stage[stone] = .black
        if handBeforeFirstStage { fixture.feed(baseline, hand: true) }
        // 0.96 qualifies as a direct stone reading but can be discounted at
        // hand entry if two other points were uncertain in the same frame.
        let unknownOccupied: Set<Int> = suspectedShadow ? [60, 61] : []
        fixture.feed(stage, count: 2, confidence: [stone: 0.96], uncertain: unknownOccupied)
        checks.expect(recorder.moveCount == 6 && recorder.tentativeHistory.tentativeSequences == [[stone]],
                      "\(description): the short first stage must stay tentative")
        if !handBeforeFirstStage {
            let firstStage = Array(recorder.observationEvidence.observations.suffix(2))
            fixture.feed(baseline, hand: true)
            let evidence = recorder.observationEvidence
            let interpreted: Occupancy = suspectedShadow ? .uncertain : .black
            checks.expect(firstStage.count == 2 && firstStage.allSatisfy { fact in
                guard let retained = evidence.observations.first(where: { $0.id == fact.id }) else { return false }
                return fact.raw.signature[stone] == .black && retained.raw.signature == fact.raw.signature &&
                    evidence.interpreted(retained).signature[stone] == interpreted
            }, "\(description): hand entry did not preserve the raw stage and apply the expected discount")
        }

        var accepted: [(Int, Stone, Int)] = []
        recorder.onMoveAccepted = { [weak recorder] number, color in
            if let recorder { accepted.append((number, color, recorder.moveCount)) }
        }
        var final = baseline
        final[capture] = .white
        fixture.feed(final, count: 10, confidence: [stone: removalConfidence])
        if suspectedShadow {
            checks.expect(accepted.isEmpty && recorder.moveCount == 6,
                          "\(description): a discounted first stage certified the two-ply capture: \(recorder.status)")
        } else if removalConfidence >= 0.95 {
            checks.expect(accepted.map { $0.0 } == [7, 8] && accepted.map { $0.1 } == [.black, .white] &&
                          accepted.allSatisfy { $0.2 == 8 } && !recorder.hasDeferredMoves,
                          "\(description): expected one automatic, ordered two-ply commit, got \(accepted), \(recorder.status)")
            let saved = recorder.positions
            checks.expect(saved.count == 9 && DeferredMoveHistory.states(saved[7]) == stage &&
                          DeferredMoveHistory.states(saved[8]) == final,
                          "\(description): the captured intermediate board was lost")
        } else {
            checks.expect(accepted.isEmpty && recorder.moveCount == 6 && recorder.hasDeferredMoves,
                          "\(description): weak removal evidence certified a capture: \(recorder.status)")
        }

        let export = recorder.sgf()
        let nodes = try SGFParser.parse(text: export).mainLineNodes
        checks.expect(nodes.dropFirst().prefix(6).map(\.props) == initial.dropFirst().map(\.props),
                      "\(description): accepted prefix move, BL/WL, OB/OW, or review comment changed")
        let comments = nodes.first?.props["C"] ?? []
        checks.expect(comments.contains("False detection removed: verified correction.") &&
                      comments.contains(where: { $0.contains("Earlier times are not inferred.") }),
                      "\(description): root correction or clock provenance was lost")
        let reopened = try reopen(recorder, storage: root, checks: &checks)
        checks.expect(reopened.sgf() == export && reopened.positions == recorder.positions &&
                      reopened.clock.engine == recorder.clock.engine &&
                      reopened.clock.requiresReview == recorder.clock.requiresReview &&
                      reopened.clock.timingNote == recorder.clock.timingNote,
                      "\(description): SGF, clock balances, or timing provenance changed after reopen")
    }

    private static func samePresses(_ confirmed: [LocalGameClock.Move], _ expected: [LocalGameClock.Move]) -> Bool {
        confirmed.count == expected.count && zip(confirmed, expected).allSatisfy { move, prior in
            move.number == prior.number && move.black == prior.black && move.before == prior.before &&
            move.after == prior.after && move.estimate == prior.estimate
        }
    }

    private static func reopen(_ recorder: GameRecorder, storage: URL, checks: inout Checks) throws -> GameRecorder {
        checks.expect(recorder.flushForExit(), "Recorder shutdown failed to save the fixture")
        let reopened = GameRecorder(storage: storage, deferredLocations: false)
        reopened.clock.audible = false
        try reopened.restoreSavedGame(from: recorder.autosaveURL!)
        return reopened
    }

    static func run() throws -> Int {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("post-hand-order-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        var checks = Checks()
        directStages(&checks)
        captureAge(&checks)
        try timedAssignment(root, checks: &checks)
        try missingStage(root, checks: &checks)
        try captureAcrossHand(root, handBeforeFirstStage: true, removalConfidence: 0.95, checks: &checks)
        try captureAcrossHand(root, handBeforeFirstStage: false, removalConfidence: 1, checks: &checks)
        try captureAcrossHand(root, handBeforeFirstStage: true, removalConfidence: 0.949, checks: &checks)
        try captureAcrossHand(root, handBeforeFirstStage: false, removalConfidence: 1, suspectedShadow: true, checks: &checks)
        return try checks.finish()
    }
}
