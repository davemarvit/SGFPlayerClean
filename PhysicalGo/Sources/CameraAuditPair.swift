import Foundation

/// Paired offline execution. Never withhold an incumbent result. This owner
/// deliberately has no authority over the app, clocks, safety or hardware.
@MainActor final class CameraAuditPair {
    typealias Schedule = CameraAuditSchedule
    typealias Pipeline = CameraAnalysisPipeline

    struct Receipt {
        let context: Schedule.Context
        let id: UInt64
        let darkAndStationary: Bool
        let foregroundResolved: Bool
        let fullCoverage: Bool
    }

    private final class Pair {
        let receipt: Receipt
        let current: () -> Bool
        var direct: Schedule.Exposure?
        var full: Pipeline.Output?
        var offeredAt: Double?
        var reuseFull = false
        var advice: CameraRecognitionDemand.Decision = .foreground
        init(receipt: Receipt, current: @escaping () -> Bool) {
            self.receipt = receipt
            self.current = current
        }
    }
    private let pipeline: Pipeline
    private let reference: GrayFrame
    private let referenceGrid: BoardCalibration
    private let threshold: Double
    private let clock: @Sendable () -> Double
    private var demand = CameraRecognitionDemand()
    private var latest: Pair?
    private var ready = false
    private var bound: Schedule.Context?
    private var needsVerification = true
    private(set) var lastDecision: CameraRecognitionDemand.Decision = .foreground
    private(set) var rejected: (UInt64, CameraBoardAudit.Rejection)?
    private(set) var observed = 0
    // Count at proposal time. A subsequent mismatch, dropped callback or
    // interruption must never silently turn a proposed skip into a success.
    private(set) var due = 0
    private(set) var proposed = 0
    private(set) var verified = 0
    private(set) var contradicted = 0
    var unresolved: Int { proposed - verified - contradicted }
    private let changed: (CameraTileDifference.Result) -> Bool
    private lazy var schedule = Schedule(changed: changed,
        detect: Schedule.detector(empty: reference, grid: referenceGrid, threshold: threshold),
        clock: clock, stillCurrent: { [weak self] sample in
            guard let self, let latest = self.latest, latest.current(),
                  latest.receipt.context == sample.context, latest.receipt.id == sample.id,
                  latest.direct?.frame.patchIdentity == sample.frame.patchIdentity else { return false }
            return true
        }, onRejected: { [weak self] sample, reason in
            guard let self else { return }
            if self.rejected == nil { self.rejected = (sample.id, reason) }
            self.ready = false
            self.needsVerification = true
            self.demand.interrupt()
            self.lastDecision = .foreground
        })

    var baselineID: UInt64? { schedule.baselineID }
    var refreshCount: Int { schedule.committed }

    init(pipeline: Pipeline, reference: GrayFrame, grid: BoardCalibration, threshold: Double,
         clock: @escaping @Sendable () -> Double = { ProcessInfo.processInfo.systemUptime },
         changed: @escaping (CameraTileDifference.Result) -> Bool) {
        self.pipeline = pipeline
        self.reference = reference
        self.referenceGrid = grid
        self.threshold = threshold
        self.clock = clock
        self.changed = changed
    }

    func interrupt(_ event: Schedule.Event) {
        latest = nil
        schedule.interrupt(event)
        demand.interrupt()
        lastDecision = .foreground
        ready = false
        if event != .movement { needsVerification = true }
    }

    /// A single immutable input feeds both paths. Join only callbacks belonging
    /// to this pair, even if an event returns to the same phase before delivery.
    func submit(_ input: Pipeline.Input, receipt: Receipt, scope: String,
                current: @escaping () -> Bool, publish: @escaping (Pipeline.CameraSafety) -> Void,
                deliver: @escaping @MainActor (Pipeline.Output) -> Void) {
        if bound != receipt.context {
            if bound != nil { interrupt(.discontinuity) }
            bound = receipt.context
        }
        let pair = Pair(receipt:receipt,current:current)
        latest = pair
        lastDecision = .foreground
        pipeline.submitPendingSafety(input,scope:scope,current:current,comparison:{ [weak self, weak pair] frame, safety in
            Task { @MainActor in
                guard let self, let pair, self.latest === pair else { return }
                self.direct(pair, input: input, frame:frame, safety:safety)
            }
        },publish:publish)
        pipeline.submit(input,safetyScope:scope,safetyCurrent:current) { [weak self,weak pair] output in
            deliver(output)
            guard let self, let pair, self.latest === pair else { return }
            pair.full = output
            self.join(pair)
        }
    }

    private func direct(_ pair: Pair,input: Pipeline.Input,frame: GrayFrame?,safety: Pipeline.CameraSafety) {
        observed += 1
        let receipt = pair.receipt
        let now = clock()
        guard pair.current(), let frame, let grid = safety.brokerCalibration,
              input.reference?.patchIdentity == reference.patchIdentity,
              input.referenceCalibration == referenceGrid, input.threshold == threshold,
              input.handTimestampSource == "cameraPresentation",
              let stamp = input.originalCaptureUptime, stamp == input.trackingTime,
              input.trackingExpected == receipt.context.expected, input.trackingManualPoints.isEmpty,
              input.checkAlignment, input.checkHands, input.trackingFresh,
              input.perimeter.failure == nil, input.perimeter.boundary != nil,
              safety.analysisUnavailable == nil, !safety.exposureFailure,
              !safety.possibleBoardShift, safety.lightingBlocked == false, safety.handObstructed == false,
              receipt.fullCoverage, receipt.darkAndStationary, receipt.foregroundResolved,
              now >= stamp, now < stamp + 0.2 else {
            interrupt(safety.handObstructed == true ? .movement : .uncertainty)
            return
        }
        let sample = Schedule.Exposure(id:receipt.id,context:receipt.context,captured:stamp,
            frame:frame,grid:grid,handObstructed:false,aligned:true,lightingOK:true,
            darkAndStationary:true,noPendingAction:true,fullCoverage:true)
        pair.direct = sample
        if !ready, !needsVerification, schedule.resumeUnchanged(sample,foregroundResolved:true) {
            ready = true
        } else if ready {
            switch schedule.offer(sample, fullAlreadyRequested: true) {
            case let .foreground(reason):
                interrupt(reason)
                return
            case .waiting:
                // Time-based consumer continuity remains separate from the
                // ten-second baseline timer. A fallback is always foreground.
                let offered = clock()
                guard offered < stamp + 0.2 else { interrupt(.uncertainty); return }
                pair.offeredAt = offered
                pair.advice = demand.offer(at:offered,quiet:safety.lightweightHeartbeat,
                                           foregroundResolved:receipt.foregroundResolved)
            case .awaitFullResult:
                due += 1
                pair.reuseFull = true
            case .busy,.started: break
            }
        }
        if pair.advice == .mayDefer { proposed += 1 }
        lastDecision = pair.advice
        join(pair)
    }

    private func join(_ pair: Pair) {
        guard let sample = pair.direct, let full = pair.full else { return }
        let now = clock()
        guard pair.current(), !full.exposureFailure, !full.safetyMovementDetected,
              let raw = full.rawResult, raw.capturedAt == sample.captured,
              full.frame?.width == sample.frame.width, full.frame?.height == sample.frame.height,
              now < sample.captured + 0.2 else { interrupt(.uncertainty); return }
        let agreement = CameraBoardAudit.evaluate(raw, expected: sample.context.expected,
            size: sample.grid.size, aligned: full.aligned != nil, handObstructed: full.handObstructed,
            capturedAt: sample.captured, now: now, maximumAge: 0.2, isCurrent: pair.current)
        guard pair.current(), clock() < sample.captured + 0.2 else { interrupt(.uncertainty); return }
        if case .rejected(.differentPoint) = agreement {
            if pair.advice == .mayDefer { contradicted += 1 }
            interrupt(.boardMismatch)
            return
        }
        guard agreement == .verified else { interrupt(.uncertainty); return }
        if pair.advice == .mayDefer { verified += 1 }
        if pair.reuseFull, let grid = full.aligned {
            schedule.completeFull(sample, raw: raw, grid: grid)
        }
        if !ready {
            guard full.aligned == sample.grid else { interrupt(.uncertainty); return }
            ready = schedule.beginVerified(sample,raw:raw)
            needsVerification = !ready
        }
        if ready && pair.advice != .mayDefer {
            // Measure demand in the consumer's monotonic time domain. A
            // proposal must never renew its own full-delivery interval.
            if let offered = pair.offeredAt {
                demand.didDeliver(at: offered)
            } else {
                let offered = clock()
                _ = demand.offer(at: offered, quiet: false, foregroundResolved: true)
                demand.didDeliver(at: offered)
            }
        }
    }
}
