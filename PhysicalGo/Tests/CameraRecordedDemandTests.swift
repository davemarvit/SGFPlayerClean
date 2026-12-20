import Foundation

@main struct CameraRecordedDemandTests {
    struct View: Decodable { let time: Double, position: String }
    struct Capture: Decodable {
        let capturePoint: Int, captured: Set<Int>, firstCompleteTime: Double, frames: [View]
    }
    struct TimedRecording: Decodable {
        struct Frame: Decodable {
            let frameID: Int, capturedAt: Double, processedAt: Double
            let handObstructed: Bool, lightingBlocked: Bool
            let readings: [IntersectionReading], footprints: [StoneFootprint], placementFits: [StoneFootprint]
            let estimate: ClockPressEstimate?
        }
        let initialSGF: String, expectedPoints: [Int], frames: [Frame]
    }
    struct Exposure {
        let id: Int, capture: Double, process: Double, observation: BoardObservation?
    }
    struct Clip {
        let name: String, sgf: String, exposures: [Exposure], expected: [Int], clock: Clock
        enum Clock { case none, capture, rapid }
    }
    enum Policy: String { case incumbent, naive, guarded }
    struct Commit: Equatable {
        let frame: Int, point: Int, black: Bool, removed: [Int]
    }
    struct Receipt: Equatable {
        let number: Int, black: Bool, press: Double?, method: String?
    }
    struct State: Equatable {
        let saved: Int, timed: Int, running: Bool, review: Bool, captureHold: Bool
        let recorderState: GameRecorder.State
    }
    struct Result: Equatable {
        var moves = [Commit]()
        var timeline = [State]()
        var holds = [Int]()
        var receipts = [Receipt]()
        var balances = [Double]()
        var omitted = 0
        var pending = 0
        var deferred = false
    }

    static func decode<T: Decodable>(_ type: T.Type, _ folder: URL, _ file: String) throws -> T {
        try JSONDecoder().decode(type, from: Data(contentsOf: folder.appendingPathComponent(file)))
    }

    static func observation(_ values: [Occupancy]) -> BoardObservation {
        .init(readings: values.enumerated().map {
            .init(row: $0.offset / 19, col: $0.offset % 19, occupancy: $0.element, confidence: 1, delta: 0)
        }, size: 19)
    }

    /// Position-only fixtures infer hand intervals from gaps in clear views.
    static func exposures(_ views: [View], handGap: Double, correctedPoint: Int? = nil) -> [Exposure] {
        let origin = views[0].time
        var previous = -0.1
        var result = [Exposure]()
        for view in views {
            let now = view.time - origin
            while now - previous > handGap {
                previous += 0.3
                result.append(.init(id: result.count, capture: previous, process: previous, observation: nil))
            }
            var values = view.position.map { $0 == "B" ? Occupancy.black : $0 == "W" ? .white : $0 == "?" ? .uncertain : .empty }
            if let correctedPoint, values[correctedPoint] == .uncertain { values[correctedPoint] = .white }
            result.append(.init(id: result.count, capture: now, process: now, observation: observation(values)))
            previous = now
        }
        return result
    }

    static func shift(_ estimate: ClockPressEstimate?, by offset: Double) -> ClockPressEstimate? {
        estimate.map {
            .init(time: $0.time + offset, method: $0.method,
                  observedLower: $0.observedLower.map { $0 + offset },
                  observedUpper: $0.observedUpper.map { $0 + offset },
                  estimatedError: $0.estimatedError, samples: $0.samples,
                  timestampSource: $0.timestampSource, fallbackReason: $0.fallbackReason)
        }
    }

    @MainActor static func replay(_ clip: Clip, _ policy: Policy, root: URL, origin: Double) throws -> Result {
        let folder = root.appendingPathComponent(clip.name + "-" + policy.rawValue)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appendingPathComponent("game.sgf")
        try clip.sgf.write(to: file, atomically: true, encoding: .utf8)
        let recorder = GameRecorder(storage: folder)
        recorder.clock.audible = false
        try recorder.restoreSavedGame(from: file)
        let base = recorder.moveCount
        if clip.clock == .capture {
            recorder.attachClock(.init(kind: .absolute, mainSeconds: 300, automaticCaptureMinimum: 2))
        }
        recorder.resume(now: origin - 2.2)
        if clip.clock != .capture {
            for step in 0..<8 {
                let now = origin - 2 + Double(step) * 0.21
                var view = observation(DeferredMoveHistory.states(recorder.positions.last!))
                if clip.clock == .rapid { view.capturedAt = now; view.handObstructed = false }
                recorder.consume(view, now: now)
            }
        }
        if clip.clock == .rapid {
            recorder.clock.configure(.init(kind: .absolute, mainSeconds: 120), blackToPlay: false, baseMove: base)
            recorder.clock.ready(at: origin - 0.1)
        }

        var demand = CameraRecognitionDemand()
        var previous: [Occupancy]?
        var priorCount = base
        var result = Result()
        for exposure in clip.exposures {
            let now = origin + exposure.process
            if var view = exposure.observation {
                if clip.clock != .none {
                    view.capturedAt = origin + exposure.capture
                    view.handObstructed = false
                    view.clockPressEstimate = shift(view.clockPressEstimate, by: origin)
                }
                recorder.noteHandClear()
                let signature = view.signature
                let expected = DeferredMoveHistory.states(recorder.positions.last!)
                // Saved signatures stand in for the separate pixel/event signal.
                let quiet = signature == expected && previous == expected && !view.lightingBlocked
                let resolved = recorder.state == .recording && recorder.synchronized &&
                    !recorder.hasUnfinishedReviews && !recorder.needsAttention && recorder.captureProgressPlan == nil &&
                    !recorder.clock.requiresReview && !recorder.clock.automaticCapturePaused && view.clockPressEstimate == nil
                let omit: Bool
                switch policy {
                case .incumbent: omit = false
                case .naive: omit = previous == signature
                case .guarded:
                    omit = demand.offer(at: now, quiet: quiet, foregroundResolved: resolved) == .mayDefer
                }
                if omit {
                    result.omitted += 1
                } else {
                    recorder.consume(view, now: now)
                    demand.didDeliver(at: now)
                }
                previous = signature
            } else {
                demand.interrupt()
                previous = nil
                recorder.noteHandObstruction(now: now, capturedAt: clip.clock == .rapid ? origin + exposure.capture : nil)
            }
            if clip.clock != .none { recorder.clock.tick(at: now) }
            let held = recorder.clock.automaticCapturePaused
            if held != (result.timeline.last?.captureHold ?? false) { result.holds.append(exposure.id) }
            result.timeline.append(.init(saved: recorder.moveCount, timed: recorder.clock.lastTimedMove,
                                         running: recorder.clock.running, review: recorder.clock.requiresReview,
                                         captureHold: held, recorderState: recorder.state))
            for index in priorCount..<recorder.moveCount {
                let move = recorder.game.moves[index]
                let before = DeferredMoveHistory.states(recorder.positions[index])
                let after = DeferredMoveHistory.states(recorder.positions[index + 1])
                let removed = before.indices.filter { before[$0].stone != nil && after[$0] == .empty }
                result.moves.append(.init(frame: exposure.id, point: move.1.map { $0.1 * 19 + $0.0 } ?? -1,
                                          black: move.0 == .black, removed: removed))
            }
            priorCount = recorder.moveCount
        }
        result.receipts = (recorder.clock.moves + recorder.clock.provisionalMoves).map {
            .init(number: $0.number, black: $0.black, press: $0.estimate.map { $0.time - origin },
                  method: $0.estimate.map { String(describing: $0.method) })
        }
        result.balances = [recorder.clock.engine.black.remaining, recorder.clock.engine.white.remaining]
        result.pending = recorder.pendingMoveCount
        result.deferred = recorder.hasDeferredMoves
        recorder.pause()
        try recorder.flushStorage()
        return result
    }

    static func demandBoundaries() {
        var demand = CameraRecognitionDemand()
        precondition(demand.offer(at: 1, quiet: true, foregroundResolved: true) == .foreground)
        demand.didDeliver(at: 1)
        precondition(demand.offer(at: 1.5, quiet: true, foregroundResolved: true) == .mayDefer)
        precondition(demand.offer(at: 1.9, quiet: true, foregroundResolved: true) == .consumerDeadline)
        demand.didDeliver(at: 1.5)
        precondition(demand.offer(at: 2, quiet: true, foregroundResolved: true) == .consumerDeadline)
        demand.didDeliver(at: 2)
        precondition(demand.offer(at: 2, quiet: true, foregroundResolved: true) == .foreground)
        precondition(demand.offer(at: .nan, quiet: true, foregroundResolved: true) == .foreground)
        precondition(demand.offer(at: 2.1, quiet: false, foregroundResolved: true) == .foreground)
        precondition(demand.offer(at: 2.15, quiet: true, foregroundResolved: true) == .consumerDeadline)
        precondition(demand.offer(at: 2.2, quiet: true, foregroundResolved: false) == .foreground)
        precondition(demand.offer(at: 2.71, quiet: true, foregroundResolved: true) == .foreground)
        demand.interrupt()
        demand.didDeliver(at: 2.71)
        precondition(demand.offer(at: 2.8, quiet: true, foregroundResolved: true) == .foreground)
        precondition(demand.offer(at: 2.9, quiet: true, foregroundResolved: true) == .consumerDeadline)
    }

    @MainActor static func main() throws {
        demandBoundaries()
        let fixtures = URL(fileURLWithPath: "PhysicalGo/Tests/Fixtures", isDirectory: true)
        let root = try TestArtifacts.directory("recorded-demand-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let g18 = fixtures.appendingPathComponent("G18RapidPlay")
        let g18Views = try decode([View].self, g18, "observations.json")
        let g18SGF = try String(contentsOf: g18.appendingPathComponent("before.sgf"), encoding: .utf8)
        let g18Clip = Clip(name: "G18RapidPlay", sgf: g18SGF,
                           exposures: exposures(g18Views, handGap: 0.5, correctedPoint: 131),
                           expected: [131, 170, 130], clock: .none)
        let captureFolder = fixtures.appendingPathComponent("CaptureUncertainty")
        let capture = try decode(Capture.self, captureFolder, "observations.json")
        let captureSGF = try String(contentsOf: captureFolder.appendingPathComponent("before.sgf"), encoding: .utf8)
        let captureClip = Clip(name: "CaptureUncertainty", sgf: captureSGF,
                               exposures: exposures(capture.frames, handGap: 1.5),
                               expected: [capture.capturePoint], clock: .capture)

        let rapidFolder = fixtures.appendingPathComponent("RapidReplyShadow")
        let rapid = try decode(TimedRecording.self, rapidFolder, "sequence.json")
        let rapidOrigin = rapid.frames[0].capturedAt
        let rapidFrames = rapid.frames.map { frame -> Exposure in
            let view: BoardObservation? = frame.handObstructed ? nil : .init(
                readings: frame.readings, size: 19, lightingBlocked: frame.lightingBlocked,
                footprints: frame.footprints, placementFits: frame.placementFits,
                clockPressEstimate: shift(frame.estimate, by: -rapidOrigin))
            return .init(id: frame.frameID, capture: frame.capturedAt - rapidOrigin,
                         process: frame.processedAt - rapidOrigin, observation: view)
        }
        let rapidClip = Clip(name: "RapidReplyShadow", sgf: rapid.initialSGF,
                             exposures: rapidFrames, expected: rapid.expectedPoints, clock: .rapid)

        let origin = ProcessInfo.processInfo.systemUptime + 6
        for clip in [g18Clip, captureClip, rapidClip] {
            let full = try replay(clip, .incumbent, root: root, origin: origin)
            var guarded = try replay(clip, .guarded, root: root, origin: origin)
            let naive = try replay(clip, .naive, root: root, origin: origin)
            precondition(full.moves.map(\.point) == clip.expected && full.pending == 0 && !full.deferred, clip.name)
            print("\(clip.name): omitted \(guarded.omitted) guarded and \(naive.omitted) naive, of \(clip.exposures.filter { $0.observation != nil }.count) clear observations")
            if clip.clock == .none {
                precondition(full.moves.map(\.removed) == [[], [169], []] && guarded.omitted == 0, clip.name)
            } else {
                precondition(guarded.omitted > 0 && naive.receipts.isEmpty, clip.name)
            }
            if clip.clock == .capture {
                precondition(full.moves[0].removed == capture.captured.sorted(), clip.name)
                precondition(full.holds.count == 2 && full.receipts.count == 1 && !full.moves[0].black, clip.name)
                let firstComplete = capture.firstCompleteTime - capture.frames[0].time
                precondition(abs((full.receipts[0].press ?? -1) - firstComplete) < 0.000001, clip.name)
                precondition(naive.moves.isEmpty && naive.holds.isEmpty && naive.pending == 1, clip.name)
            }
            if clip.clock == .rapid {
                let expectedPresses = [1265045.9376668755, 1265050.6216669178, 1265052.620700167]
                let presses = full.receipts.compactMap(\.press)
                precondition(presses.count == expectedPresses.count &&
                             full.moves.map(\.black) == [false, true, false], clip.name)
                precondition(zip(presses, expectedPresses).allSatisfy { abs($0 + rapidOrigin - $1) < 0.000001 }, clip.name)
                precondition(naive.moves.map(\.point) == [288] && naive.pending == 2 &&
                             naive.timeline.last?.review == true, clip.name)
            }
            guarded.omitted = 0
            precondition(guarded == full, "\(clip.name) changed recorder, timing, or cleanup outcomes")
        }
        print("PASS: guarded recognition preserved recorded chronology, capture holds and clock receipts")
    }
}
