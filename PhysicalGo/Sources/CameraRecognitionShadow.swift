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
        var origin:(Placement,Placement.Frame)?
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
                validInput:Bool,origin:(Placement,Placement.Frame)?=nil) {
        offer { owner in
            if let origin,origin.1.streamEpoch==key.epoch,origin.1.frameID==key.id,
               origin.1.capturedAtUptime==key.capture {owner.pair(key).origin=origin}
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
                let diff = Self.difference(image,base.image) {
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
                    if let (owner,frame)=item.origin {
                        owner.acceptDark(frame,state:p.state,image:image)
                    }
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

// Placement shares the shadow's exact tiled comparison and raw audit, but never
// its decision to defer. A scene sample describes appearance only. It can be
// promoted to a verified board solely by a timely matching full exposure.
extension CameraRecognitionShadow {
    static func difference(_ image:GrayFrame, _ base:GrayFrame)->CameraTileDifference.Result? {
        CameraTileDifference.compare(
            current:.init(pixels:image.pixels,width:image.width,height:image.height),
            previous:nil,reference:.init(pixels:base.pixels,width:base.width,height:base.height)).reference
    }
    final class Placement: @unchecked Sendable {
        typealias Frame = PhysicalLaserFrameBroker.Frame
        typealias Proof = VerifiedDotMonitor.Proof
        struct Context:Equatable {
            let game:UUID
            let move:Int
            let point:Int
            let setup:String
            let revision:Int
            let reference:UUID
            let expected:[Occupancy]
            // nil is reserved for confirmed dark standby or the unplugged fixture.
            let sequence:Int?
        }
        private struct Sample {
            let frame:Frame
            let image:GrayFrame
            var audited=false
            var grid:BoardCalibration?
            // Inert until the driver nominates this exact image and time.
            var prepared:StationaryScene?
        }
        private let queue=DispatchQueue(label:"PhysicalGo.placement-reference",qos:.utility)
        private let slots=DispatchSemaphore(value:6)
        private let lost=DispatchSemaphore(value:0)
        private let now:()->Double,wall:()->Double
        private let record:(String,[String:String],[String:Double])->Void
        private var context:Context?
        private var latest:Frame?
        private var recent=[Sample]()
        private var base:Sample?
        // Retain geometry separately from optional exact-board audits. Only
        // the original safety-cleared image can supply this measurement.
        private let sceneLock=NSLock()
        private var fixed:(Context,StationaryScene)?
        func scene(for c:Context,epoch:UUID)->StationaryScene? {
            sceneLock.lock();defer {sceneLock.unlock()}
            guard let (owner,value)=fixed,owner==c,value.epoch==epoch else {return nil}
            return value
        }
        private func freeze(_ sample:Sample,context c:Context,nomination:Proof?) {
            let f=sample.frame
            guard scene(for:c,epoch:f.streamEpoch)==nil,let grid=sample.grid else {return}
            if c.sequence != nil {
                guard nomination?.id==f.frameID,nomination?.capturedAt==f.capturedAtUptime else {return}
            } else if nomination != nil {return}
            guard let scene=sample.prepared ?? StationaryScene(image:sample.image,grid:grid,epoch:f.streamEpoch,
                    frameID:f.frameID,captured:f.capturedAtUptime,revision:c.revision,sequence:c.sequence) else {
                report("geometry_missing",f);return
            }
            sceneLock.lock();fixed=(c,scene);sceneLock.unlock()
            report("geometry",f)
        }
        // A notification of host verification can arrive before the next
        // camera verdict. Look up only its original qualified exposure.
        @discardableResult
        func nominate(_ p:Proof,context c:Context,epoch:UUID)->DispatchGroup {
            let completion=DispatchGroup()
            offer(group:completion) { [self] in
                guard context==c,c.sequence != nil,let latest,latest.streamEpoch==epoch,
                      (0...5).contains(latest.capturedAtUptime-p.capturedAt),
                      let exact=recent.last(where:{$0.frame.frameID==p.id &&
                        $0.frame.capturedAtUptime==p.capturedAt && $0.frame.streamEpoch==epoch}) else {return}
                freeze(exact,context:c,nomination:p)
            }
            return completion
        }
        // One qualified thinking-turn comparison, never an empty-board
        // calibration or a source of clearance. Consumed once on transition.
        private var dark:(State,Sample)?
        fileprivate func acceptDark(_ frame:Frame,state:State,image:GrayFrame) {
            offer { [self] in
                guard state.eligible,fresh(frame) else {return}
                dark=(state,Sample(frame:frame,image:image,audited:true))
            }
        }
        private func takeDark(_ c:Context,_ f:Frame)->Sample? {
            defer {dark=nil}
            guard let (state,old)=dark,state.game==c.game,state.move+1==c.move,
                  state.setup==c.setup,state.reference==c.reference,state.expected==c.expected,
                  old.frame.streamEpoch==f.streamEpoch,old.frame.frameID<f.frameID,
                  (0..<10).contains(f.capturedAtUptime-old.frame.capturedAtUptime),
                  (0..<10).contains(f.capturedAtUnix-old.frame.capturedAtUnix) else {return nil}
            return old
        }
        private var proof:Proof?
        private var review=Double.infinity
        private var interrupted=true
        init(now:@escaping ()->Double={ProcessInfo.processInfo.systemUptime},
             wall:@escaping ()->Double={PhysicalBridgeClock.now()},
             record:@escaping (String,[String:String],[String:Double])->Void={event,fields,metrics in
                 PhysicalLatencyTrace.shared?.record("camera_placement_"+event,fields:fields,metrics:metrics)
             }) {
            self.now=now; self.wall=wall; self.record=record
        }
        private func offer(group:DispatchGroup?=nil,_ work:@escaping ()->Void) {
            guard slots.wait(timeout:.now()) == .success else {lost.signal();return}
            queue.async(group:group) { [self] in
                defer {slots.signal()}
                if lost.wait(timeout:.now()) == .success {
                    reset();dark=nil
                    for _ in 0..<1024 {if lost.wait(timeout:.now()) != .success {break}}
                }
                work()
            }
        }
        func drainForTesting() {queue.sync {}}
        private func reset() {
            sceneLock.lock();fixed=nil;sceneLock.unlock()
            recent.removeAll();base=nil;proof=nil;latest=nil;context=nil
            review = .infinity;interrupted=true
        }
        func invalidate() {offer { [self] in reset() }}
        private func report(_ action:String,_ f:Frame,_ extra:[String:Double]=[:],reason:String="") {
            record("reference",["action":action,"frame":String(f.frameID),
                "baseline":base.map{String($0.frame.frameID)} ?? "none",
                "verified":String(base?.audited == true),"reason":reason,
                "sequence":context?.sequence.map(String.init) ?? "dark","epoch":f.streamEpoch.uuidString],
                extra.merging(["capture":f.capturedAtUptime,"time":now()],uniquingKeysWith:{$1}))
        }
        private func fresh(_ f:Frame)->Bool {
            f.freshPresentation(now:now(),wall:wall(),maximumAge:0.2) && f.arrivedAtUptime<=now()
        }
        func direct(_ f:Frame,context c:Context,proof nomination:Proof?,image:GrayFrame?,
                    safety:CameraAnalysisPipeline.CameraSafety) {
            offer { [self] in
                guard c.expected.count==361,c.expected.indices.contains(c.point),
                      c.expected[c.point] == .empty,!c.expected.contains(.uncertain),
                      !c.setup.isEmpty,c.sequence != nil || nomination==nil else {
                    reset();report("invalid",f);return
                }
                guard fresh(f) else {interrupted=true;recent.removeAll();report("stale",f);return}
                if let previous=latest,previous.streamEpoch==f.streamEpoch,
                   (previous.frameID>=f.frameID || previous.capturedAtUptime>=f.capturedAtUptime ||
                    previous.capturedAtUnix>=f.capturedAtUnix) {
                    interrupted=true;recent.removeAll();report("invalid",f);return
                }
                if context != c || latest?.streamEpoch != f.streamEpoch {
                    // Preserve a dark comparison through acquisition only for
                    // the same game, target, revision, calibration and stream.
                    let keepDark = c.sequence != nil && latest?.streamEpoch==f.streamEpoch &&
                        context == Context(game:c.game,move:c.move,point:c.point,setup:c.setup,
                            revision:c.revision,reference:c.reference,expected:c.expected,sequence:nil)
                    let prior=keepDark ? base:takeDark(c,f)
                    reset();context=c;base=prior
                    if let prior {review=prior.frame.capturedAtUptime+10;report("carry",f)}
                }
                if let prior=latest,f.capturedAtUptime>=prior.capturedAtUptime+0.2 ||
                   f.capturedAtUnix>=prior.capturedAtUnix+0.2 {
                    interrupted=true;recent.removeAll()
                }
                latest=f
                guard let image,safety.analysisUnavailable==nil,safety.poseUnavailable==nil,
                      !safety.exposureFailure,!safety.possibleBoardShift,safety.brokerCalibration != nil,
                      safety.lightingBlocked==false,safety.handObstructed==false,safety.handExit==nil else {
                    interrupted=true;recent.removeAll();report("blocked",f);return
                }
                var sample=Sample(frame:f,image:image,grid:safety.brokerCalibration)
                if c.sequence==nil && safety.lightweightHeartbeat && safety.alignmentRejection==nil {
                    freeze(sample,context:c,nomination:nil)
                }
                let start=now()
                func score(_ old:Sample)->[String:Double]? {
                    guard let d=CameraRecognitionShadow.difference(image,old.image) else {return nil}
                    return ["peak":d.peakTileMean,"mean":d.mean,"cost":now()-start]
                }
                var retain=true
                defer {
                    if retain && fresh(f) {
                        // Build candidate geometry on this serial comparison
                        // queue after fresh clearance, before an optical reply.
                        // Do not publish it or wait for it on the safety lane.
                        if c.sequence != nil,proof==nil,let grid=sample.grid,
                           scene(for:c,epoch:f.streamEpoch)==nil {
                            sample.prepared=StationaryScene(image:image,grid:grid,epoch:f.streamEpoch,
                                frameID:f.frameID,captured:f.capturedAtUptime,revision:c.revision,sequence:c.sequence)
                            if !fresh(f) {
                                report("late_preparation",f)
                            }
                        }
                        if fresh(f) {recent.append(sample)}
                        // Acquisition can deliver the exact host proof 11–13 frames
                        // later at 10 Hz. Keep its geometry until nomination. This
                        // never extends the audit, pose or camera safety lifetime.
                        let limit = c.sequence != nil && proof == nil ? 16 : 8
                        if recent.count>limit {recent.removeFirst(recent.count-limit)}
                    }
                }
                if c.sequence != nil {
                    guard let nomination,nomination.id<f.frameID,nomination.capturedAt<f.capturedAtUptime,
                          f.capturedAtUptime-nomination.capturedAt<=5 else {
                        if proof != nil {base=nil;proof=nil;recent.removeAll()}
                        interrupted=true;report("waitingProof",f,base.flatMap(score) ?? [:]);return
                    }
                    if nomination != proof {
                        guard let match=recent.last(where:{$0.frame.frameID==nomination.id &&
                            $0.frame.capturedAtUptime==nomination.capturedAt}),
                            proof.map({nomination.id>$0.id && nomination.capturedAt>$0.capturedAt}) ?? true else {
                            interrupted=true;report("waitingProof",f);return
                        }
                        // Never learn a later image as the optical baseline.
                        // Retain an existing lit baseline across routine renewals.
                        if proof==nil {
                            freeze(match,context:c,nomination:nomination)
                            var optical=match
                            optical.audited=match.audited && fresh(match.frame)
                            base=optical;review=match.frame.capturedAtUptime+10
                            interrupted=false;report("optical",match.frame)
                            if optical.audited {report("verified",match.frame)}
                        } else if !interrupted,match.audited,fresh(match.frame),
                                  base?.audited != true || match.frame.capturedAtUptime>=review {
                            let action=base?.audited==true ? "refresh":"verified"
                            base=match;review=match.frame.capturedAtUptime+10
                            report(action,match.frame)
                        }
                        proof=nomination
                    }
                }
                guard let old=base else {
                    base=sample;interrupted=false;report("sample",f);return
                }
                guard let metrics=score(old),let peak=metrics["peak"],fresh(f) else {
                    retain=false;interrupted=true;recent.removeAll();report("invalid",f);return
                }
                if peak>12 {
                    retain=false;interrupted=true;recent.removeAll();report("change",f,metrics)
                } else {
                    if interrupted {review=f.capturedAtUptime+10}
                    interrupted=false;report("quiet",f,metrics)
                }
            }
        }
        func full(_ f:Frame,context c:Context,raw:BoardObservation?,aligned:Bool,hand:Bool?) {
            offer { [self] in
                guard context==c,let index=recent.firstIndex(where:{$0.frame==f}),
                      fresh(f),raw?.capturedAt==f.capturedAtUptime else {
                    report("rejected",f,reason:"unpaired_or_expired");return
                }
                let check=CameraBoardAudit.evaluate(raw,expected:c.expected,size:19,aligned:aligned,
                    handObstructed:hand,capturedAt:f.capturedAtUptime,now:now(),maximumAge:0.2,isCurrent:{true})
                guard check == .verified,fresh(f) else {
                    report("rejected",f,reason:String(describing:check));return
                }
                let optical=c.sequence != nil
                guard !interrupted || (optical && proof==nil) else {
                    report("rejected",f,reason:"interrupted");return
                }
                recent[index].audited=true
                guard !optical || (proof?.id==f.frameID && proof?.capturedAt==f.capturedAtUptime) else {return}
                let refreshing=base?.audited==true
                guard !refreshing || f.capturedAtUptime>=review else {return}
                guard fresh(f) else {return}
                base=recent[index];review=f.capturedAtUptime+10
                report(refreshing ? "refresh":"verified",f)
            }
        }
    }
}
