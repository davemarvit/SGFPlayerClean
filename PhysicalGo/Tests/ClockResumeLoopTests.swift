import Foundation

@MainActor enum ClockResumeLoopTests {
    private static let metadataNames = ["game.sgf", "game.clock.json", "game.pending.json", "game.reviews.json"]

    private static func copyMetadata(from source: URL, to destination: URL) throws {
        try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
        for name in metadataNames {
            try FileManager.default.copyItem(at: source.appendingPathComponent(name),
                                             to: destination.appendingPathComponent(name))
        }
    }

    static func run() throws -> Int {
        var checks = 0
        func check(_ value: Bool, _ message: String) {
            checks += 1
            precondition(value, message)
        }

        let root = FileManager.default.temporaryDirectory.appendingPathComponent("clock-resume-loop-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        // Real 86-move game: both pending turns reappeared on every resume,
        // immediately reopening the review the players had just confirmed.
        let incidentRoot = root.appendingPathComponent("incident")
        let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("Fixtures/ClockResumeLoop")
        try copyMetadata(from: fixtures, to: incidentRoot)
        let incident=GameRecorder(storage:incidentRoot);incident.clock.audible=false
        try incident.restoreSavedGame(from:incidentRoot.appendingPathComponent("game.sgf"))
        check(incident.moveCount==86 && incident.pendingMoveCount==2 && incident.clock.requiresReview,"Resume-loop fixture lost its pending turns")
        let beforeSGF=incident.sgf(),agreedBlack=incident.clock.engine.black,agreedWhite=incident.clock.engine.white
        let target=DeferredMoveHistory.states(incident.tentativeHistory.candidates.max(by:{$0.moves.count<$1.moves.count})!.boards.last!)
        check(incident.confirmClockReview(black:agreedBlack,white:agreedWhite,resume:true),"Pending clock review was rejected")
        check(incident.clock.provisionalMoves.count==2 && incident.clock.provisionalMoves.allSatisfy{$0.reviewed == true && $0.estimate==nil},"Agreed boundary was lost or manufactured press timestamps")
        check(incident.clock.engine.black==agreedBlack && incident.clock.engine.white==agreedWhite && !incident.clock.running,"Review changed agreed balances or skipped verification")
        check(incident.sgf()==beforeSGF,"Clock review accepted unverified SGF moves")
        var stamp=ProcessInfo.processInfo.systemUptime
        for _ in 0..<8 {
            stamp+=0.21
            incident.consume(.init(readings:target.enumerated().map{.init(row:$0.offset/19,col:$0.offset%19,occupancy:$0.element,confidence:1,delta:0)},size:19,capturedAt:stamp,handObstructed:false),now:stamp)
        }
        check(!incident.clock.requiresReview && incident.clock.running,"Same pending stones reopened the timing review or never resumed")
        check(incident.clock.engine.blackToPlay && incident.clock.lastTimedMove==88,"Confirmed pending turns selected the wrong live player")
        check(incident.clock.engine.white==agreedWhite,"Verification awarded an overtime reset")
        incident.pause();try incident.flushStorage()
        let reopened=GameRecorder(storage:incidentRoot);reopened.clock.audible=false
        try reopened.restoreSavedGame(from:incident.autosaveURL!)
        check(reopened.clock.saveError==nil && !reopened.clock.requiresReview && reopened.clock.lastTimedMove==88,"Restart lost the acknowledged timing boundary")
        // A genuinely new move after the acknowledged position still switches
        // once, even while the old placements have not reached SGF.
        var freshBlack=agreedBlack;freshBlack.remaining=15
        check(incident.confirmClockReview(black:freshBlack,white:agreedWhite,resume:true),"A second explicit balance correction failed")
        stamp=max(stamp,ProcessInfo.processInfo.systemUptime)
        func feedIncident(_ values:[Occupancy],_ count:Int) {
            for _ in 0..<count {
                stamp+=0.21
                incident.consume(.init(readings:values.enumerated().map{.init(row:$0.offset/19,col:$0.offset%19,occupancy:$0.element,confidence:1,delta:0)},size:19,capturedAt:stamp,handObstructed:false),now:stamp)
            }
        }
        feedIncident(target,8)
        var nextTarget=target;nextTarget[0] = .black
        check(target[0] == .empty,"Test next move was occupied")
        feedIncident(nextTarget,6)
        check(!incident.clock.requiresReview && incident.clock.lastTimedMove==89 && !incident.clock.engine.blackToPlay,"Acknowledged history swallowed or duplicated the next live turn")
        incident.pause();try incident.flushStorage()

        // Exit at the earlier, still-pending boundary: the players have agreed
        // on balances, but no camera observation has certified the locations.
        let acknowledgedCopy = root.appendingPathComponent("acknowledged")
        try copyMetadata(from: fixtures, to: acknowledgedCopy)
        let resumedFile = acknowledgedCopy.appendingPathComponent("game.sgf")
        let beforeExit = GameRecorder(storage: acknowledgedCopy, deferredLocations: false)
        beforeExit.clock.audible = false
        try beforeExit.restoreSavedGame(from: resumedFile)
        check(beforeExit.confirmClockReview(black: freshBlack, white: agreedWhite, resume: true) &&
              beforeExit.moveCount == 86 && beforeExit.pendingMoveCount == 2 &&
              beforeExit.sgf() == beforeSGF && !beforeExit.clock.running,
              "Agreeing to the clocks certified the pending board without a fresh view")
        check(beforeExit.flushForExit(), "Pending acknowledgement did not save at shutdown")

        // Use a new recorder and ordinary Resume, with no second confirmation.
        let resumed = GameRecorder(storage: acknowledgedCopy, deferredLocations: false)
        resumed.clock.audible = false
        let persistedSGF = try String(contentsOf: resumedFile, encoding: .utf8)
        try resumed.restoreSavedGame(from: resumedFile)
        let acknowledgedTurns = resumed.clock.provisionalMoves
        check(resumed.state == .paused && resumed.moveCount == 86 && resumed.pendingMoveCount == 2 &&
              !resumed.clock.requiresReview && !resumed.clock.running && resumed.clock.lastTimedMove == 88 &&
              resumed.clock.engine.blackToPlay,
              "A fresh recorder lost the paused pending-turn boundary")
        check(acknowledgedTurns.map(\.number) == [87, 88] && acknowledgedTurns.map(\.black) == [true, false] &&
              acknowledgedTurns.allSatisfy { $0.reviewed == true && $0.estimate == nil } &&
              !resumed.clock.pressEvidence.contains { [87, 88].contains($0.number) },
              "Reopening lost acknowledgement or invented pending press times")
        check(resumed.clock.engine.black == freshBlack && resumed.clock.engine.white == agreedWhite &&
              resumed.sgf() == persistedSGF,
              "Reopening altered the saved SGF or agreed clock balances")
        check(resumed.resume() == .checking && !resumed.clock.running,
              "Ordinary Resume requested another timing review or skipped clear-board verification")

        var resumedStamp = max(stamp, ProcessInfo.processInfo.systemUptime)
        func feedResumed(_ values: [Occupancy], count: Int) {
            for _ in 0..<count {
                resumedStamp += 0.21
                let readings = values.enumerated().map {
                    IntersectionReading(row: $0.offset / 19, col: $0.offset % 19,
                                        occupancy: $0.element, confidence: 1, delta: 0)
                }
                resumed.consume(BoardObservation(readings: readings, size: 19,
                                                 capturedAt: resumedStamp, handObstructed: false),
                                now: resumedStamp)
            }
        }
        feedResumed(target, count: 8)
        check(resumed.clock.running && !resumed.clock.requiresReview && resumed.clock.lastTimedMove == 88 &&
              resumed.clock.engine.blackToPlay && resumed.clock.engine.white == agreedWhite,
              "The already acknowledged position reopened review or counted another turn")
        feedResumed(target, count: 6)
        check(resumed.clock.lastTimedMove == 88 && resumed.clock.engine.blackToPlay,
              "Repeated observations advanced the acknowledged position")
        feedResumed(nextTarget, count: 6)
        let nextTurns = (resumed.clock.moves + resumed.clock.provisionalMoves).filter { $0.number == 89 }
        check(resumed.clock.lastTimedMove == 89 && !resumed.clock.engine.blackToPlay &&
              !resumed.clock.requiresReview && nextTurns.count == 1 &&
              nextTurns[0].black && nextTurns[0].estimate != nil,
              "The next independently observed black turn did not switch the clock exactly once")
        let atPress = nextTurns[0].after
        if let pressedAt = atPress.anchor, let accountedAt = resumed.clock.engine.anchor {
            let white = resumed.clock.engine.white
            let elapsed = accountedAt - pressedAt
            check(atPress.white == agreedWhite && elapsed >= 0 &&
                  abs(white.remaining - (agreedWhite.remaining - elapsed)) < 0.001 &&
                  white.periods == agreedWhite.periods && white.stones == agreedWhite.stones,
                  "Recognition lag did not account for White's elapsed time after the single press")
        } else {
            check(false, "The new timing entry lacked its observed running-clock boundary")
        }
        let nextPresses = resumed.clock.pressEvidence.filter { $0.number == 89 }
        check(nextPresses.count == 1 && nextPresses[0].estimate != nil,
              "The new timed turn did not retain one observed press")
        feedResumed(nextTarget, count: 8)
        let repeatedPresses = resumed.clock.pressEvidence.filter { $0.number == 89 }
        let historicalTurns = resumed.clock.moves.filter { [87, 88].contains($0.number) }
        check(resumed.clock.lastTimedMove == 89 && !resumed.clock.engine.blackToPlay &&
              (resumed.clock.moves + resumed.clock.provisionalMoves).filter { $0.number == 89 }.count == 1 &&
              repeatedPresses.count == nextPresses.count &&
              zip(repeatedPresses, nextPresses).allSatisfy { $0.estimate == $1.estimate && $0.applied == $1.applied } &&
              historicalTurns.map { $0.number } == [87, 88] &&
              historicalTurns.allSatisfy { $0.estimate == nil } &&
              !resumed.clock.pressEvidence.contains { [87, 88].contains($0.number) },
              "Repeated next-turn views duplicated timing or backfilled unknown presses")
        check(resumed.flushForExit(), "The once-only next turn did not save at shutdown")
        return checks
    }
}
