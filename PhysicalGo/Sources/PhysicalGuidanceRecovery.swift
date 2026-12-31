import Foundation

/// One owner for a classified transient's OFF barrier and camera witnesses.
/// Inputs are immutable values; the facade authenticates receipts and performs IO.
struct PhysicalGuidanceRecovery<Session:Equatable,Target:Equatable,Watermark:Equatable> {
    static var retainedDarkRecoverySeconds:Double {2.5}

    enum Cause:String,CaseIterable {
        case hand="hand_obstructed",evidence="camera_evidence_unavailable"
        case camera="camera_frame_stale",lease="request_lease_expired"
        var recoveredReason:String {
            switch self {
            case .camera:return "fresh_after_camera_delay"
            case .lease:return "fresh_after_lease_expiry"
            default:return "fresh_after_transient"
            }
        }
    }
    struct Scope:Equatable {
        let schema:Int
        let session:Session?
        let context:String?
        let epoch:UUID?
        func sameCameraSession(as other:Self)->Bool {
            session==other.session && context==other.context && epoch==other.epoch
        }
    }
    struct Operation {
        let target:Target?
        let owner:Session?
    }
    struct Receipt {
        let scope:Scope
        let setup:String?
        let offSince:Double?
        let watermark:Watermark?
        /// True only for a fresh, authenticated schema-2 SB receipt that still
        /// reports the same monitored stationary holding state.
        var retainedHold:Bool=false
    }
    struct Observation {
        let scope:Scope
        let target:Target?
        let enabled:Bool
        let cause:Cause?
        /// Nil means no currently authenticated receipt for this recovery.
        let receipt:Receipt?
        let clearAt:Double?
        let frameAdmissible:Bool
        let now:Double
        var positiveHandAt:Double?=nil
        var timedExposure=false
        var ordinaryPlacement=false
    }
    struct Verification {
        let enabled:Bool
        let hasTarget:Bool
        let capturedAt:Double
        let clearAt:Double?
        let healthyOFF:Bool
        let frameAdmissible:Bool
        let now:Double
        var retainedReceipt:Receipt?=nil
        var allowEarlierQualifiedFrame=false
    }
    enum Event {
        case begin(Scope,Operation,setup:String?,cause:Cause,at:Double)
        case retarget(Scope,Operation,cause:Cause?,permitted:Bool,at:Double)
        case observe(Observation)
        case verify(Verification)
        case beginRetainedCamera(Scope,Operation,setup:String?,at:Double)
        case cancel
    }
    enum Effect:Equatable {
        case none
        case requestOFF
        case requestRetainedStandby
        case scopeChanged
        case recovered(at:Double,cause:Cause)
    }
    private struct Pending {
        var scope:Scope
        var operation:Operation
        let setup:String?
        var cause:Cause
        var began:Double
        var offSince:Double?
        var watermark:Watermark?
        var first:Double?
        var last:Double?
        var count=0
        var qualifiedFrames=[Double]()
        // Exact observations admitted after the current dark receipt. These
        // never populate the ordinary three-observation recovery streak.
        var darkFrames=[Double]()
        var retainsWarmHold=false
        var lastPositiveHandAt:Double?
        // A verified dark hold can outwait a positively observed hand.
        // Bound any renewal to the time of the qualifying exposure.
        var deadline:Double {
            max(began,lastPositiveHandAt ?? began)+PhysicalGuidanceRecovery.retainedDarkRecoverySeconds
        }
        mutating func resetWitnesses() {first=nil;last=nil;count=0;qualifiedFrames.removeAll(keepingCapacity:true);darkFrames.removeAll(keepingCapacity:true)}
        var ready:Bool {count>=3 && first != nil && last != nil && last!-first!>=0.45}
    }
    private var pending:Pending?
    // A placement belongs to the game. The renewable dark receipt is
    // optional and never permits travel, illumination or stone acceptance.
    func waitingForHand(now:Double)->Bool {
        guard let p=pending,p.retainsWarmHold,let hand=p.lastPositiveHandAt else {return false}
        return now>=hand && now<hand+CameraFrameTimestamp.safetyMaximumAge
    }
    var isPending:Bool {pending != nil}
    var isRetainedCameraPending:Bool {pending?.retainsWarmHold == true}

    // The coordinator binds a host expiry, scene dispute or Vision timeout to the interrupted
    // placement. A fresh paired vacancy may finish this recovery alone.
    // All other recovery causes continue through the unchanged verifier.
    mutating func recoverSingleObservation(scope:Scope,target:Target,receipt:Receipt,
                                     capturedAt:Double,now:Double,requirePair:Bool=false,priorVision:Double?=nil)->Effect {
        guard let p=pending,p.retainsWarmHold,p.cause == .camera,p.lastPositiveHandAt==nil,
              p.operation.target==target,p.scope==scope,p.scope.schema==2,
              receipt.retainedHold,receipt.scope==scope,receipt.setup==p.setup,
              receipt.offSince != nil,receipt.offSince==p.offSince,
              receipt.watermark != nil,receipt.watermark==p.watermark,
              now<p.deadline,capturedAt>p.began,
              (0..<CameraFrameTimestamp.safetyMaximumAge).contains(now-capturedAt),
              p.darkFrames.contains(where:{abs($0-capturedAt)<0.000001}) else {return .none}
        if requirePair {
            // Both must belong to the same uninterrupted, ordinary dark
            // streak. A timed frame or a duplicate cannot add a witness.
            guard p.count>=2,p.last==capturedAt,p.darkFrames.count>=2,
                  let prior=p.darkFrames.dropLast().last,prior==priorVision,prior<capturedAt,
                  (0..<CameraFrameTimestamp.safetyMaximumAge).contains(now-prior) else {return .none}
        }
        pending=nil
        return .recovered(at:capturedAt,cause:.camera)
    }

    func canCompleteHeldTarget(_ target:Target,scope:Scope,receipt:Receipt,now:Double)->Bool {
        guard let p=pending,p.retainsWarmHold,p.operation.target==target,p.scope==scope,
              receipt.retainedHold,receipt.scope==scope,receipt.setup==p.setup else {return false}
        return now<p.deadline
    }

    mutating func retarget(_ scope:Scope,operation:Operation,cause:Cause?,permitted:Bool,
                           at:Double,replacementScope:Scope?=nil)->Effect {
        guard var p=pending,permitted,let cause,p.scope.sameCameraSession(as:scope),
              operation.target==nil || (p.scope.session ?? p.operation.owner).map({$0==operation.owner})==true else {return .none}
        if let replacementScope {
            guard replacementScope.schema==p.scope.schema,replacementScope.session==p.scope.session,
                  replacementScope.context==p.scope.context else {return .none}
            p.scope=replacementScope
        }
        p.operation=operation;p.cause=cause;p.began=at
        p.retainsWarmHold=false
        p.resetWitnesses();p.offSince=nil;p.watermark=nil;pending=p
        return .requestOFF
    }

    @discardableResult mutating func reduce(_ event:Event)->Effect {
        switch event {
        case let .begin(scope,operation,setup,cause,at):
            pending=Pending(scope:scope,operation:operation,setup:setup,cause:cause,began:at)
            return .requestOFF
        case let .beginRetainedCamera(scope,operation,setup,at):
            var p=Pending(scope:scope,operation:operation,setup:setup,cause:.camera,began:at)
            p.retainsWarmHold=scope.schema==2 && setup != nil && operation.target != nil
            pending=p
            return p.retainsWarmHold ? .requestRetainedStandby:.requestOFF
        case .cancel:
            pending=nil;return .none
        case let .retarget(scope,operation,cause,permitted,at):
            return retarget(scope,operation:operation,cause:cause,permitted:permitted,at:at)
        case let .observe(o):
            guard var p=pending else {return .none}
            guard o.enabled,o.scope==p.scope,o.target==p.operation.target else {
                pending=nil;return .scopeChanged
            }
            guard !p.retainsWarmHold || o.now < p.deadline else {
                // A new OFF revision gets its own independent receipt and
                // witnesses. The retained deadline is never extended.
                p.retainsWarmHold=false;p.began=o.now
                p.resetWitnesses();p.offSince=nil;p.watermark=nil;pending=p
                return .requestOFF
            }
            guard let cause=o.cause else {pending=nil;return .none}
            p.cause=cause
            if p.retainsWarmHold,let receipt=o.receipt,receipt.retainedHold,
               receipt.scope==p.scope,receipt.setup==p.setup,
               let hand=o.positiveHandAt,o.now>=hand,o.now<hand+CameraFrameTimestamp.safetyMaximumAge,
               hand>(p.lastPositiveHandAt ?? p.began) {
                p.lastPositiveHandAt=hand
                // A hand interrupts every vacancy streak, including timed return.
                p.resetWitnesses()
                pending=p
                return .none
            }
            // If independent observation of a placement has lapsed, leave
            // one camera safety interval to request full OFF before the
            // motor hold expires. Keep the exact game operation pending.
            if o.ordinaryPlacement,p.retainsWarmHold,p.lastPositiveHandAt != nil,
               o.now >= p.deadline-CameraFrameTimestamp.safetyMaximumAge {
                p.retainsWarmHold=false;p.began=o.now
                p.lastPositiveHandAt=nil;p.resetWitnesses()
                p.offSince=nil;p.watermark=nil;pending=p
                return .requestOFF
            }
            guard let receipt=o.receipt,receipt.setup==p.setup,
                  p.scope.schema==1 || receipt.scope.sameCameraSession(as:p.scope),
                  (!p.retainsWarmHold || receipt.retainedHold),
                  let stamp=o.clearAt,stamp>p.began,(0..<0.5).contains(o.now-stamp) else {
                p.resetWitnesses();pending=p;return .none
            }
            if p.offSince != receipt.offSince || p.watermark != receipt.watermark {
                p.resetWitnesses();p.offSince=receipt.offSince;p.watermark=receipt.watermark
            }
            // Frame publication may precede its verdict. Duplicate analysis
            // adds no witness, but must not erase the already counted streak.
            if let last=p.last,stamp<=last {pending=p;return .none}
            guard o.frameAdmissible else {
                // Early timed frames can never contribute to an ordinary streak.
                if o.timedExposure,p.retainsWarmHold,p.cause == .camera,p.lastPositiveHandAt==nil {
                    p.first=nil;p.last=nil;p.count=0;p.qualifiedFrames.removeAll(keepingCapacity:true)
                    if p.darkFrames.last.map({stamp>$0}) ?? true {
                        if p.darkFrames.count==16 {p.darkFrames.removeFirst()}
                        p.darkFrames.append(stamp)
                    }
                } else {p.resetWitnesses()}
                pending=p;return .none
            }
            if let last=p.last,stamp-last>0.6 {p.resetWitnesses()}
            if p.first==nil {p.first=stamp}
            p.last=stamp;p.count+=1
            if p.retainsWarmHold && p.cause == .camera {
                if p.darkFrames.count==16 {p.darkFrames.removeFirst()}
                p.darkFrames.append(stamp)
            }
            if p.ready {
                p.qualifiedFrames.removeAll {o.now-$0>=0.5}
                if p.qualifiedFrames.count==16 {p.qualifiedFrames.removeFirst()}
                p.qualifiedFrames.append(stamp)
            }
            pending=p
            guard p.ready,p.operation.target==nil else {return .none}
            pending=nil;return .recovered(at:stamp,cause:p.cause)
        case let .verify(v):
            guard let p=pending,v.enabled,v.hasTarget,p.ready,let last=p.last,
                  (abs(last-v.capturedAt)<0.000001 || v.allowEarlierQualifiedFrame &&
                    p.qualifiedFrames.contains(where:{abs($0-v.capturedAt)<0.000001})),
                  (0..<0.5).contains(v.now-v.capturedAt),
                  v.clearAt.map({abs($0-v.capturedAt)<0.000001})==true,
                  v.frameAdmissible else {return .none}
            if p.retainsWarmHold {
                guard v.now<p.deadline,let receipt=v.retainedReceipt,receipt.retainedHold,
                      receipt.scope==p.scope,receipt.setup==p.setup,
                      receipt.offSince==p.offSince,receipt.watermark==p.watermark else {return .none}
            } else if !v.healthyOFF {return .none}
            // The verifier must use an exact frame for which the post-dark
            // streak had already qualified under this receipt.
            pending=nil;return .recovered(at:v.capturedAt,cause:p.cause)
        }
    }
}
