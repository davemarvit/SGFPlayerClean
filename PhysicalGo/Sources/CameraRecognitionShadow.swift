import Foundation

/// Passive comparison for AI play. Owns no camera, recorder, clock, or control reference.
/// The producers only offer immutable values to a bounded queue after normal publication.
final class CameraRecognitionShadow: @unchecked Sendable {
    struct Key: Hashable {
        let epoch: UUID
        let id: UInt64
        let capture: Double
    }

    struct State: Equatable {
        let game: UUID
        let move: Int
        let lastPoint: Int?
        let phase: String
        let setup: String
        let reference: UUID?
        let expected: [Occupancy]
        let settled: Bool
        let standby: Bool
        var eligible: Bool {
            (phase == "human" || phase == "thinking") && settled && standby &&
            reference != nil && expected.count == 361 && !expected.contains(.uncertain)
        }
    }

    struct Result {
        let raw: BoardObservation?
        let hand: Bool?
        let alignmentOK: Bool
        let delivered: Bool
        let press: Bool
        let black: Double
        let white: Double
    }

    typealias Record = (String, [String:String], [String:Double]) -> Bool
    typealias Preserve = ([String:String], GrayFrame, GrayFrame) -> Void
    private let queue = DispatchQueue(label:"PhysicalGo.recognition-shadow",qos:.utility)
    private let permits: DispatchSemaphore
    private let lost = DispatchSemaphore(value:0)
    private let now: () -> Double
    // Below this line, mutable state is owned exclusively by queue.
    private var record: Record?
    private var preserve: Preserve?
    private var dropped = 0
    private var firstFault = false
    private var history = [Key:Pair]()
    private var order = [Key]()
    private var latest: Key?
    private var baseline: (key:Key, state:State, image:GrayFrame)?
    private var nextReview = Double.infinity
    private var lastRequired: Double?
    private var interrupted = true
    private var generation: UInt64 = 0

    static func configured() -> CameraRecognitionShadow? {
        guard RecognitionShadowLog.requested() else { return nil }
        let shadow = CameraRecognitionShadow()
        shadow.queue.async {
            guard let log = RecognitionShadowLog.configured() else { return }
            shadow.record = { log.record($0,fields:$1,metrics:$2) }
            shadow.preserve = { fields, base, frame in
                _ = log.preserve(fields,baseline:base.pixels,current:frame.pixels,width:frame.width,height:frame.height)
            }
        }
        return shadow
    }

    init(capacity:Int = 6, now:@escaping () -> Double = { ProcessInfo.processInfo.systemUptime },
         record:Record? = nil, preserve:Preserve? = nil) {
        permits = .init(value:max(1,min(8,capacity)))
        self.now = now
        self.record = record
        self.preserve = preserve
    }

    /// Tests only. Producers never wait for the observer.
    func drainForTesting() { queue.sync {} }

    private func offer(_ body:@escaping (CameraRecognitionShadow)->Void) {
        guard permits.wait(timeout:.now()) == .success else { lost.signal(); return }
        queue.async { [self] in
            defer { permits.signal() }
            guard record != nil else { return }
            for _ in 0..<1024 {
                guard lost.wait(timeout:.now()) == .success else { break }
                dropped += 1
                interrupt()
            }
            body(self)
        }
    }

    private func interrupt() {
        interrupted = true
        lastRequired = nil
        generation &+= 1
    }

    private struct Prediction {
        let state: State
        let image: GrayFrame?
        let baseline: GrayFrame?
        let proposed: Bool
        let reason: String
        let time: Double
        let generation: UInt64
        let usable: Bool
    }
    private final class Pair {
        var dispatch: (State,Double)?
        var prediction: Prediction?
        var full: (State,Result,Double)?
        var joined = false
    }

    private func pair(_ key:Key) -> Pair {
        if let existing = history[key] { return existing }
        if order.count >= 5 {
            let oldest = order.removeFirst()
            if let prior = history.removeValue(forKey:oldest), !prior.joined {
                emit("unpaired",oldest,["reason":prior.dispatch == nil ? "noDispatch":"missingCallback"])
                if prior.dispatch != nil { interrupt() }
            }
        }
        let item = Pair()
        order.append(key)
        history[key] = item
        return item
    }

    private func emit(_ event:String,_ key:Key,_ fields:[String:String],_ metrics:[String:Double] = [:]) {
        var fields = fields, metrics = metrics
        fields["epoch"] = key.epoch.uuidString
        fields["id"] = String(key.id)
        metrics["capture"] = key.capture
        metrics["observerDropped"] = Double(dropped)
        if record?(event,fields,metrics) != true {
            dropped += 1
            interrupt()
        }
    }
    private static func fields(_ state:State) -> [String:String] {
        ["game":state.game.uuidString,"phase":state.phase,"move":String(state.move),
         "lastPoint":state.lastPoint.map { String($0) } ?? "none",
         "standby":String(state.standby),"settled":String(state.settled)]
    }

    /// Stamp the existing submission. Never gate or resubmit it.
    func dispatch(_ key:Key,state:State,at time:Double) {
        offer { owner in
            let item = owner.pair(key)
            guard item.dispatch == nil else { owner.interrupt(); return }
            item.dispatch = (state,time)
            owner.emit("dispatch",key,Self.fields(state),["dispatched":time])
            owner.join(key,item)
        }
    }

    func direct(_ key:Key,state:State,image:GrayFrame?,safety:CameraAnalysisPipeline.CameraSafety,
                validInput:Bool) {
        offer { owner in
            owner.predict(key,state:state,image:image,safety:safety,validInput:validInput)
        }
    }

    private static func fresh(_ key:Key,_ time:Double) -> Bool {
        key.capture.isFinite && key.capture >= 0 && time >= key.capture && time < key.capture + 0.2
    }

    private func predict(_ key:Key,state:State,image:GrayFrame?,safety:CameraAnalysisPipeline.CameraSafety,
                         validInput:Bool) {
        let item = pair(key)
        guard item.prediction == nil, !item.joined else { interrupt(); return }
        // No access to this exposure's full reading or delivery state here.
        let start = now()
        var reason = "foreground", peak = -1.0, mean = -1.0
        let ordered = latest.map {
            key.capture > $0.capture && (key.epoch != $0.epoch || key.id > $0.id)
        } ?? true
        let continuous = latest.map {
            key.epoch == $0.epoch && key.capture < $0.capture + 0.2
        } ?? false
        if ordered { latest = key }
        if !continuous { interrupt() }
        let safe = validInput && ordered && image != nil && safety.analysisUnavailable == nil &&
            !safety.exposureFailure && !safety.possibleBoardShift && safety.brokerCalibration != nil &&
            safety.lightingBlocked == false && safety.handObstructed == false && safety.handExit == nil && Self.fresh(key,start)
        var usable = safe && state.eligible
        if !ordered { reason = "outOfOrder" }
        else if !Self.fresh(key,start) { reason = "stale" }
        else if safety.handObstructed != false { reason = "handOrUnknown" }
        else if !safe { reason = "directUnavailable" }
        else if !state.eligible { reason = "foreground" }
        else if let image, let base = baseline, base.key.epoch == key.epoch, base.state == state,
                let diff = CameraTileDifference.compare(
                    current:.init(pixels:image.pixels,width:image.width,height:image.height),
                    previous:nil,reference:.init(pixels:base.image.pixels,width:base.image.width,
                                                height:base.image.height)).reference {
            peak = diff.peakTileMean
            mean = diff.mean
            // Widespread changes also require recognition. No lighting or
            // translation estimate can clear a possible simultaneous placement.
            if peak > 12 { reason = "change"; interrupt() }
            else if interrupted { reason = "reverify" }
            else if key.capture >= nextReview { reason = "audit" }
            else if !safety.lightweightHeartbeat { reason = "fullDirect" }
            else if let lastRequired, key.capture < lastRequired + 0.30 { reason = "quiet" }
            else { reason = "consumerDeadline" }
        } else { reason = "baseline"; interrupt() }
        let decided = now()
        if !Self.fresh(key,decided) { usable = false; reason = "stale" }
        if !usable { interrupt() }
        let proposed = usable && reason == "quiet"
        let p = Prediction(state:state,image:image,baseline:baseline?.image,proposed:proposed,
                           reason:reason,time:decided,generation:generation,usable:usable)
        item.prediction = p
        var fields = Self.fields(state)
        fields["decision"] = proposed ? "defer":"full"
        fields["reason"] = reason
        fields["baseline"] = baseline.map { String($0.key.id) } ?? "none"
        fields["hand"] = safety.handObstructed.map { $0 ? "blocked":"clear" } ?? "unknown"
        fields["direct"] = safety.analysisUnavailable?.rawValue ?? (safety.lightweightHeartbeat ? "heartbeat":"full")
        emit("prediction",key,fields,["decided":decided,"age":decided-key.capture,
                                     "peak":peak,"mean":mean,"cost":decided-start])
        join(key,item)
    }

    func full(_ key:Key,state:State,result:Result,at completed:Double) {
        offer { owner in
            let item = owner.pair(key)
            guard item.full == nil, !item.joined else { owner.interrupt(); return }
            item.full = (state,result,completed)
            var fields = Self.fields(state)
            fields["board"] = result.raw.map { String($0.readings.map {
                switch $0.occupancy {
                case .white: return Character("W")
                case .black: return Character("B")
                case .empty: return Character(".")
                case .uncertain: return Character("?")
                }
            }) } ?? ""
            fields["hand"] = result.hand.map { $0 ? "blocked":"clear" } ?? "unknown"
            fields["press"] = String(result.press)
            fields["delivered"] = String(result.delivered)
            owner.emit("full",key,fields,["completed":completed,"black":result.black,"white":result.white])
            owner.join(key,item)
        }
    }

    private func join(_ key:Key,_ item:Pair) {
        guard !item.joined, let p = item.prediction, let (before,dispatch) = item.dispatch,
              let (after,full,completed) = item.full else { return }
        item.joined = true
        let current = now()
        let matching = before == p.state && after == before
        let audit = CameraBoardAudit.evaluate(full.raw,expected:p.state.expected,size:19,
            aligned:full.alignmentOK,handObstructed:full.hand,capturedAt:key.capture,
            now:completed,maximumAge:0.2,isCurrent:{ true })
        let consistent = matching && full.delivered && !full.press && full.raw?.capturedAt == key.capture &&
            audit == .verified && Self.fresh(key,completed) && dispatch >= key.capture && completed >= dispatch && completed <= current
        let timing = p.time < dispatch ? "early":"late"
        let conflict: Bool
        if case .rejected(.differentPoint) = audit { conflict = true }
        else { conflict = full.press || after.move != before.move || after.phase != before.phase }
        var verdict = "required"
        let inScope = p.generation == generation && latest == key
        if p.proposed {
            verdict = conflict ? "contradiction" : consistent && inScope ? "agree":"unresolved"
            // The simulated path cannot use a reading it chose to omit.
            if verdict != "agree", !firstFault, let base = p.baseline, let image = p.image {
                firstFault = true
                preserve?(["epoch":key.epoch.uuidString,"id":String(key.id),"capture":String(key.capture),
                           "game":before.game.uuidString,"verdict":verdict,"audit":String(describing:audit)],
                          base,image)
            }
        } else if inScope {
            if p.usable && consistent && Self.fresh(key,current) && Self.fresh(key,now()), let image = p.image {
                lastRequired = key.capture
                if p.reason == "baseline" || p.reason == "audit" {
                    baseline = (key,p.state,image)
                    nextReview = key.capture + 10
                } else if interrupted {
                    nextReview = key.capture + 10
                }
                interrupted = p.reason == "change"
            } else { interrupt() }
        }
        emit("comparison",key,["decision":p.proposed ? "defer":"full","verdict":verdict,
            "timing":timing,"reason":p.reason,"audit":String(describing:audit),
            "matched":String(matching),"current":String(inScope)],
            ["lead":dispatch-p.time,"fullAge":completed-key.capture])
        // Retain a tombstone for duplicate callbacks, not image history.
        item.prediction = nil
        item.full = nil
    }
}
