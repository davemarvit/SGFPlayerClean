import Foundation

/// Offline scheduling experiment. No move, motor, light or safety authority.
/// One owner serializes exposure offers, foreground interruptions and commits.
/// Existing recognition and direct safety run independently of these decisions.
@MainActor
final class CameraAuditSchedule {
    enum Turn: Equatable { case humanThinking, aiThinking }
    struct Context: Equatable {
        let game: UUID
        let revision: UInt64    // Changes on a decision, pass, edit, undo or cleanup.
        let camera: UUID        // Stream epoch
        let setup: UUID         // Calibration, reference and configuration revision
        let turn: Turn
        let expected: [Occupancy]
    }
    enum Event: CaseIterable {
        case movement, placement, capture, aiDecision, pass, pause, cameraChange
        case guidance, uncertainty, discontinuity, boardMismatch
    }
    enum Decision: Equatable {
        case foreground(Event), waiting, started, busy
    }
    struct Exposure {
        let id: UInt64
        let context: Context
        let captured: Double
        let frame: GrayFrame
        let grid: BoardCalibration
        // Each value belongs to this original exposure. Unknown fails closed.
        let handObstructed: Bool?
        let aligned: Bool
        let lightingOK: Bool
        let darkAndStationary: Bool
        let noPendingAction: Bool
        let fullCoverage: Bool
        var plane: CameraTileDifference.Plane {
            .init(pixels: frame.pixels, width: frame.width, height: frame.height)
        }
    }
    typealias Detector = @Sendable (Exposure, CameraAuditWorker.Token) -> BoardObservation?
    typealias Difference = CameraTileDifference.Result

    /// Never use a game-position baseline as the detector's empty-board reference.
    static func detector(empty: GrayFrame, grid: BoardCalibration, threshold: Double) -> Detector {
        { exposure, token in
            guard !token.isCancelled, threshold.isFinite else { return nil }
            return BoardDetector.detect(frame: exposure.frame, reference: empty,
                calibration: exposure.grid, threshold: threshold, referenceCalibration: grid,
                capturedAt: exposure.captured, continuing: { !token.isCancelled })
        }
    }

    private let worker: CameraAuditWorker
    private let interval: Double
    private let detect: Detector
    private let changed: (Difference) -> Bool  // Configured by the experiment only
    private let clock: @Sendable () -> Double
    // Only one comparison image. Retain sequence metadata, never a rolling
    // image or a lifetime reference that outlives a verified refresh.
    private var previous: (id: UInt64, captured: Double)?
    private var baseline: Exposure?
    private var nextAudit = Double.infinity
    private var active = false
    private var lastEventAt = -Double.infinity
    private(set) var lastEvent: Event?
    private(set) var rejection: CameraBoardAudit.Rejection?
    private(set) var committed = 0
    var baselineID: UInt64? { baseline?.id }
    var auditing: Bool { active }

    init(interval: Double = 10, changed: @escaping (Difference) -> Bool, detect: @escaping Detector,
         clock: @escaping @Sendable () -> Double = { ProcessInfo.processInfo.systemUptime },
         worker: CameraAuditWorker = CameraAuditWorker()) {
        precondition(interval.isFinite && interval > 0)
        self.interval = interval
        self.changed = changed
        self.detect = detect
        self.clock = clock
        self.worker = worker
    }

    nonisolated private static func fresh(_ stamp: Double, _ now: Double) -> Bool {
        stamp.isFinite && stamp >= 0 && now >= stamp && now < stamp + 0.2
    }

    private func issue(_ sample: Exposure, at now: Double) -> Event? {
        guard sample.darkAndStationary else { return .guidance }
        guard sample.noPendingAction, sample.handObstructed == false else { return .movement }
        guard sample.aligned, sample.lightingOK, sample.fullCoverage,
              sample.context.expected.count == sample.grid.size * sample.grid.size,
              !sample.context.expected.contains(.uncertain),
              sample.frame.width > 0, sample.frame.height > 0,
              sample.frame.pixels.count / sample.frame.width >= sample.frame.height,
              sample.captured > lastEventAt, Self.fresh(sample.captured, now) else { return .uncertainty }
        return nil
    }

    /// Only foreground verification may start a new quiet period. A quiet
    /// difference score alone cannot clear a pending event or install a baseline.
    @discardableResult
    func beginVerified(_ sample: Exposure, raw: BoardObservation?) -> Bool {
        worker.invalidate()
        active = false
        let now = clock()
        guard issue(sample, at: now) == nil, raw?.capturedAt == sample.captured,
              previous.map({ sample.captured > $0.captured }) ?? true,
              CameraBoardAudit.evaluate(raw, expected: sample.context.expected, size: sample.grid.size,
                  aligned: sample.aligned, handObstructed: sample.handObstructed,
                  capturedAt: sample.captured, now: now, maximumAge: 0.2, isCurrent: { true }) == .verified,
              Self.fresh(sample.captured, clock()) else {
            interrupt(.uncertainty)
            return false
        }
        baseline = sample
        previous = (sample.id, sample.captured)
        nextAudit = now + interval
        lastEvent = nil
        rejection = nil
        return true
    }

    @discardableResult
    func interrupt(_ event: Event) -> Decision {
        worker.invalidate()
        active = false
        lastEventAt = max(lastEventAt, clock())
        if lastEvent == nil { lastEvent = event }
        previous = nil
        // Drop only the candidate. The last accepted image remains immutable
        // and available to inspect the event, even if the worker returns later.
        nextAudit = .infinity
        return .foreground(event)
    }

    /// An event is resolved by the foreground owner, never by a quiet image.
    /// For an empty reach or aborted review, keep using the same reference.
    /// A new game position, decision, setup or stream needs beginVerified.
    @discardableResult
    func resumeUnchanged(_ sample: Exposure, foregroundResolved: Bool) -> Bool {
        guard foregroundResolved, previous == nil, let baseline,
              sample.context == baseline.context, sample.grid.size == baseline.grid.size,
              sample.id > baseline.id, sample.captured > baseline.captured,
              issue(sample, at: clock()) == nil, matchesBaseline(sample, baseline),
              Self.fresh(sample.captured, clock()) else { return false }
        previous = (sample.id, sample.captured)
        lastEvent = nil
        rejection = nil
        nextAudit = clock() + interval
        return true
    }

    private func matchesBaseline(_ sample: Exposure, _ baseline: Exposure) -> Bool {
        guard let diff = CameraTileDifference.compare(current: sample.plane, previous: nil,
                                                       reference: baseline.plane).reference
        else { return false }
        return !changed(diff)
    }

    func offer(_ sample: Exposure) -> Decision {
        guard let baseline, let previous else { return .foreground(lastEvent ?? .uncertainty) }
        let now = clock()
        if let problem = issue(sample, at: now) { return interrupt(problem) }
        guard sample.context == baseline.context, sample.grid.size == baseline.grid.size,
              sample.id > previous.id, sample.captured > previous.captured,
              sample.captured < previous.captured + 0.2 else { return interrupt(.discontinuity) }
        guard matchesBaseline(sample, baseline) else { return interrupt(.movement) }
        self.previous = (sample.id, sample.captured)
        guard Self.fresh(sample.captured, clock()) else { return interrupt(.uncertainty) }
        guard !active else { return .busy }
        guard now >= nextAudit else { return .waiting }
        let clock = self.clock, detect = self.detect
        let admitted = worker.start(work: { token -> CameraBoardAudit.Result? in
            guard !token.isCancelled else { return nil }
            guard Self.fresh(sample.captured, clock()) else { return .rejected(.stale) }
            let raw = detect(sample, token)
            guard !token.isCancelled else { return nil }
            guard let raw, raw.capturedAt == sample.captured else { return .rejected(.invalidCaptureTime) }
            return CameraBoardAudit.evaluate(raw, expected: sample.context.expected, size: sample.grid.size,
                aligned: sample.aligned, handObstructed: sample.handObstructed,
                capturedAt: sample.captured, now: clock(), maximumAge: 0.2,
                isCurrent: { !token.isCancelled })
        }, completion: { [weak self] token, result in
            Task { @MainActor [weak self] in
                self?.finish(token, sample: sample, result: result)
            }
        })
        guard admitted else { return .busy }
        active = true
        nextAudit = now + interval
        return .started
    }

    private func finish(_ token: CameraAuditWorker.Token, sample: Exposure, result: CameraBoardAudit.Result) {
        guard active, worker.isCurrent(token), baseline?.context == sample.context else { return }
        active = false
        guard Self.fresh(sample.captured, clock()) else {
            // Expiry of an optional review cannot overrule the independent
            // camera checks. Keep the last verified reference. A missing or
            // late direct frame is handled independently by offer/interrupt.
            rejection = .stale
            return
        }
        switch result {
        case .verified:
            baseline = sample
            rejection = nil
            committed += 1
        case .cancelled:
            interrupt(.uncertainty)
        case let .rejected(reason):
            rejection = reason
            if case .differentPoint = reason { interrupt(.boardMismatch) }
            else { interrupt(.uncertainty) }
        }
    }
}
