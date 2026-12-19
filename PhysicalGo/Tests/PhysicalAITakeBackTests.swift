import Foundation

/// The real game controller, save files, and guidance coordinator with synthetic frames.
@main struct PhysicalAITakeBackTests {
    @MainActor static func main() async throws {
        let root = try TestArtifacts.directory("TakeBack-" + UUID().uuidString)
        var now = 100.0
        var wall = 1000.0
        var checks = 0
        var engineCalls = 0
        let balances = PhysicalAITiming(blackSeconds: 93.25, whiteSeconds: 201.5)
        let current = "current.json"

        func check(_ condition: Bool, _ detail: String) {
            precondition(condition, detail)
            checks += 1
        }

        func load(_ directory: URL) -> PhysicalAI {
            let laser = PhysicalLaserGuidance(directory: directory.appendingPathComponent("bridge"),
                                               automatic: false, wallTime: {wall}, uptime: {now})
            return PhysicalAI(directory: directory, generate: {_,_ in
                engineCalls += 1
                try? await Task.sleep(nanoseconds: 60_000_000_000)
                return "pass"
            }, laser: laser, uptime: {now}, wallTime: {wall})
        }

        func fixture(_ name: String, moves: [Int?], pending: Bool = false, humanBlack: Bool = false, ended: Bool = false) throws -> PhysicalAI {
            let directory = root.appendingPathComponent(name)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            var settings = PhysicalAISettings()
            settings.size = 9
            settings.humanBlack = humanBlack
            var clock = balances
            clock.blackToPlay = moves.count % 2 == 0
            var snapshot = PhysicalAI.Snapshot(id: UUID(), settings: settings,
                moves: moves.map { .init(point: $0, decisionReceivedAtUnix: 998) },
                pendingPlacement: pending, ended: ended, timing: clock)
            let player = SGFPlayer()
            player.load(game: PhysicalAI.game(snapshot))
            player.seek(to: moves.count)
            snapshot.verifiedPosition = .init(cells: player.board.grid.flatMap { $0 }.map { $0?.rawValue ?? "empty" },
                                              cameraContext: "previous-grid")
            try JSONEncoder().encode(snapshot).write(to: directory.appendingPathComponent(current))
            return load(directory)
        }

        func directory(_ ai: PhysicalAI) -> URL { ai.savedURL!.deletingLastPathComponent() }
        func frame(_ ai: PhysicalAI, context: String = "camera-grid", hand: Bool? = false, valid: Bool = true) {
            now += 0.25
            wall += 0.25
            let laser = ai.laser
            let frame = laser.frames.frame(capturedAt: now, timestamp: .init(capturedAt: now, arrivedAt: now,
                source: "cameraPresentation", presentationSeconds: now), now: now, wall: wall)
            laser.noteFrame(frame)
            laser.observeCamera(hand: hand, valid: valid, capturedAt: now, now: now, context: context)
        }
        func observation(_ cells: [String], uncertain: Int? = nil, manual: Set<Int> = [], hand: Bool? = false) -> BoardObservation {
            var o = BoardObservation(readings: cells.enumerated().map { index, value in
                .init(row: index / 9, col: index % 9, occupancy: uncertain == index ? .uncertain : Occupancy(rawValue: value)!,
                      confidence: uncertain == index ? 0.4 : 0.95, delta: 0)
            }, size: 9)
            o.capturedAt = now
            o.handObstructed = hand
            o.manualPoints = manual
            return o
        }
        func observe(_ ai: PhysicalAI, cells: [String]? = nil, context: String = "camera-grid",
                     uncertain: Int? = nil, manual: Set<Int> = [], hand: Bool? = false) {
            frame(ai, context: context, hand: hand)
            ai.observeTakeBack(observation(cells ?? ai.cells, uncertain: uncertain, manual: manual, hand: hand), now: now)
        }
        func manualOff(_ ai: PhysicalAI, context: String = "camera-grid") {
            frame(ai, context: context)
            ai.confirmLaserPhysicallyOff()
            check(ai.hasManualPhysicalOff, "The existing physical switch-off confirmation establishes authority")
        }
        func clockIsPaused(_ ai: PhysicalAI, black: Bool) -> Bool {
            ai.timing.blackSeconds == balances.blackSeconds && ai.timing.whiteSeconds == balances.whiteSeconds &&
                ai.timing.anchor == nil && ai.timing.blackToPlay == black
        }

        let pending = try fixture("pending-AI", moves: [0, 1, 40], pending: true)
        let ahead = pending.cells
        let bytes = try Data(contentsOf: directory(pending).appendingPathComponent(current))
        check(pending.takeBack() && pending.snapshot?.moves.count == 2 && pending.pendingPoint == nil,
              "One click removes precisely the already-decided AI placement")
        check(pending.phase == .paused && pending.takeBackAwaitingBoard && clockIsPaused(pending, black: true),
              "Rewind pauses, preserves elapsed totals, and restores Black to play")
        check(pending.snapshot?.verifiedPosition == nil && pending.cells[40] == "empty", "The virtual position commits and the previous verified map is invalidated")
        let backups = try FileManager.default.contentsOfDirectory(at: directory(pending).appendingPathComponent("Take Backs"),
            includingPropertiesForKeys: nil)
        let backup = try Data(contentsOf: backups[0].appendingPathComponent("before.json"))
        let export = try String(contentsOf: pending.savedURL!, encoding: .utf8)
        check(backups.count == 1 && backup == bytes && !export.contains(";B[ee]"), "The prior authoritative save is preserved and the derived SGF is rewound")
        pending.resume()
        check(pending.phase == .paused && engineCalls == 0, "Resume refuses an unverified take-back")
        for _ in 0..<4 {observe(pending)}
        check(!pending.canResumeAfterTakeBack, "Matching frames without verified OFF confer no authority")

        manualOff(pending)
        observe(pending, cells: ahead)
        observe(pending, cells: ahead)
        check(pending.mismatch?.remove == [40] && !pending.canResumeAfterTakeBack, "A mirrored pending AI stone must be removed if present")
        for _ in 0..<2 {observe(pending)}
        observe(pending, uncertain: 50)
        let repeated = observation(pending.cells)
        for _ in 0..<6 {pending.observeTakeBack(repeated, now: now)}
        check(!pending.canResumeAfterTakeBack, "Uncertain points, including away from the removed stone, and a repeated frame cannot establish a match")
        for _ in 0..<3 {observe(pending, manual: [40])}
        check(!pending.canResumeAfterTakeBack, "Manual classification cannot validate a take-back")
        for _ in 0..<3 {observe(pending)}
        check(pending.canResumeAfterTakeBack, "Three fresh stable board matches admit Resume without creating a move")
        observe(pending, hand: true)
        check(!pending.canResumeAfterTakeBack, "A hand revokes a ready match")
        for _ in 0..<3 {observe(pending)}
        check(pending.canResumeAfterTakeBack, "A hand withdrawal can qualify fresh matching views")
        now += 1.6; wall += 1.6
        check(!pending.canResumeAfterTakeBack, "Stale evidence disables Resume without another camera frame")
        pending.resume()
        check(pending.phase == .paused && engineCalls == 0, "Resume revalidates stale camera evidence")
        check(pending.takeBack() && pending.snapshot?.moves.count == 1 && clockIsPaused(pending, black: false),
              "A repeated click while unmatched removes exactly the last human move")

        let reopened = load(directory(pending))
        check(reopened.phase == .paused && reopened.takeBackAwaitingBoard && reopened.snapshot?.verifiedPosition == nil,
              "The rewritten position and unverified Resume gate survive reopening")
        reopened.resume()
        check(reopened.phase == .paused, "A freshly loaded game cannot bypass reconciliation")
        manualOff(reopened)
        for _ in 0..<4 {observe(reopened)}
        check(reopened.canResumeAfterTakeBack, "Fresh post-restart camera and OFF can confirm the new position")
        observe(reopened, context: "moved-grid")
        check(!reopened.canResumeAfterTakeBack, "Camera context changes invalidate the evidence cohort")
        for _ in 0..<4 {observe(reopened, context: "moved-grid")}
        check(reopened.canResumeAfterTakeBack && engineCalls == 0, "The new camera cohort can verify without generating a move")
        reopened.resume()
        check(reopened.phase == .checking && !reopened.takeBackAwaitingBoard && reopened.timing.anchor == nil,
              "Explicit Resume returns to the ordinary board check with the correct paused side")

        let captured = try fixture("capture", moves: [1, 0, 9])
        let capturedBoard = captured.cells
        check(captured.takeBack() && captured.cells[0] == "white" && captured.cells[9] == "empty",
              "Replaying retained moves restores a captured stone to the virtual position")
        manualOff(captured)
        for _ in 0..<4 {observe(captured, cells: capturedBoard)}
        check(captured.mismatch?.place == [0] && captured.mismatch?.remove == [9] && !captured.canResumeAfterTakeBack,
              "Camera mismatch lists the captor to remove and the prisoner to restore")
        for _ in 0..<3 {observe(captured)}
        check(captured.canResumeAfterTakeBack && engineCalls == 0, "Done restoring the capture leaves play paused")

        let driver = try fixture("controller-off", moves: [10])
        check(driver.takeBack(), "A hardware-guided game's final move can be taken back")
        driver.laser.setEnabled(true)
        func controllerFrame(mode: String, state: String = "off", staleRevision: Bool = false) throws {
            let laser = driver.laser
            frame(driver)
            let request = try JSONDecoder().decode(PhysicalLaserGuidance.Request.self,
                from: Data(contentsOf: laser.directory.appendingPathComponent("request.json")))
            check(request.action == "off" && request.playSession == nil, "A paused take-back sends only nullable OFF requests")
            let payload: [String: Any] = [
                "schemaVersion": request.schemaVersion, "producer": laser.producer.uuidString,
                "sequence": request.sequence - (staleRevision ? 1 : 0), "updatedAtUnix": wall,
                "mode": mode, "state": state, "laserOn": false, "offSinceUnix": wall - 0.5,
                "motorsHeld": state == "holding", "motorBusPowered": state == "holding",
                "evidenceAfter": ["streamEpoch": laser.frames.streamEpoch.uuidString,
                                  "frameID": 0, "timestampSource": "cameraPresentation"]
            ]
            try JSONSerialization.data(withJSONObject: payload).write(to: laser.directory.appendingPathComponent("status.json"), options: .atomic)
            laser.tick()
            driver.observeTakeBack(observation(driver.cells), now: now)
        }
        for _ in 0..<3 {try controllerFrame(mode: "simulation")}
        check(!driver.canResumeAfterTakeBack, "A simulator receipt does not authorize physical board reconciliation")
        for _ in 0..<3 {try controllerFrame(mode: "hardware", state: "holding")}
        check(!driver.canResumeAfterTakeBack, "Powered dark standby does not qualify as full OFF")
        for _ in 0..<3 {try controllerFrame(mode: "hardware", staleRevision: true)}
        check(!driver.canResumeAfterTakeBack, "A stale OFF revision is not current take-back authority")
        for _ in 0..<3 {try controllerFrame(mode: "hardware")}
        check(driver.canResumeAfterTakeBack, "Current hardware OFF and matching camera evidence can qualify the board")
        wall += PhysicalGuidanceContract.driverStatusMaxAgeSeconds
        check(!driver.canResumeAfterTakeBack, "A disconnected driver's aging OFF status cannot authorize Resume")

        let passed = try fixture("pass", moves: [0, nil], humanBlack: true)
        let boardBefore = passed.cells
        check(passed.takeBack() && passed.snapshot?.moves.count == 1 && passed.cells == boardBefore,
              "One pass is removed without changing stones")
        check(passed.takeBack() && passed.snapshot?.moves.isEmpty == true && !passed.canTakeBack && !passed.takeBack(),
              "Repeated take-back stops at the empty game")

        let blocker = try fixture("disk-error", moves: [24])
        let unwanted = directory(blocker).appendingPathComponent("Take Backs")
        try Data().write(to: unwanted)
        check(!blocker.takeBack() && blocker.snapshot?.moves.count == 1 && !blocker.takeBackAwaitingBoard,
              "A failed archive leaves authoritative history intact")

        let finished = try fixture("finished", moves: [24], ended: true)
        check(!finished.canTakeBack && !finished.takeBack(), "Finished games keep their recorded results")

        let thinking = try fixture("in-flight", moves: [24], humanBlack: true)
        thinking.resume()
        for _ in 0..<4 {
            frame(thinking)
            thinking.consume(observation(thinking.cells), now: now)
        }
        for _ in 0..<4 where engineCalls == 0 {await Task.yield()}
        check(thinking.phase == .thinking && engineCalls == 1, "Fixture has an outstanding AI move")
        let before = thinking.timing.saved(at: now)
        check(thinking.takeBack() && thinking.snapshot?.moves.isEmpty == true && thinking.phase == .paused,
              "Take Back pauses an active turn and cancels the in-flight decision")
        await Task.yield()
        check(thinking.snapshot?.moves.isEmpty == true && thinking.timing.anchor == nil &&
              thinking.timing.blackSeconds == before.blackSeconds && thinking.timing.whiteSeconds == before.whiteSeconds,
              "A late engine reply cannot commit or change the frozen elapsed balances")
        print("PASS: \(checks) AI take-back checks")
    }
}
