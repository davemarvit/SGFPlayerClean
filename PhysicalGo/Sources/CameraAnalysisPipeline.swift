import Foundation
import CoreGraphics

/// Processes immutable camera snapshots off the main thread. It has no game,
/// clock, persistence or UI dependencies. ExperimentModel checks its revision
/// before applying a result, so a stopped or reconfigured session stays isolated.
final class CameraAnalysisPipeline {
    enum PrintedGridCheck {
        case disabled, optional, required
        // A fixed hold tests the original rim and current pixels. A second,
        // optional grid fit could move the coordinate system under the spot.
        // Sparse boards still need a verified printed grid.
        var forStationaryProof: Self { self == .optional ? .disabled : self }
        // Required fits and stationary inspection are independent. Use the
        // nominated scene for surface motion and the same exposure for grid
        // refinement. Never substitute the scene calibration for a failed fit.
        var allowsStationaryComparison: Bool { self == .disabled || self == .required }
    }

    private static let heartbeatEnabled = !UserDefaults.standard.bool(forKey:"DisableLightweightCameraHeartbeat")
    private let nativePose:Bool
    private let handPose: (CGImage, BoardCalibration) -> HandMotionPose?
    private let prepareReference: (GrayFrame, ()->Bool) -> GrayFrame?

    init(handPose: ((CGImage, BoardCalibration) -> HandMotionPose?)? = nil,
         prepareReference: @escaping (GrayFrame, ()->Bool) -> GrayFrame? = {$0.preparingPatchSamples(while:$1)}) {
        self.nativePose = handPose == nil
        self.handPose = handPose ?? BoardHandDetector.pose
        self.prepareReference = prepareReference
    }

    /// Keep one fixed, fully checked scene for a run of direct primary checks.
    /// The capture advances, but the reference pixels never follow the board.
    struct AnchorHistory {
        let check:EstablishedStoneTracker.StationaryAnchorCheck
        let scene:StationaryScene?
        let capture:PhysicalLaserFrameBroker.Frame?

        func recent(before current:PhysicalLaserFrameBroker.Frame,now:Double,wall:Double)->Bool {
            guard !check.isolated,let capture,let scene,
                  scene.epoch==capture.streamEpoch,current.streamEpoch==capture.streamEpoch,
                  current.frameID>capture.frameID,current.capturedAtUptime>capture.capturedAtUptime,
                  current.capturedAtUnix>capture.capturedAtUnix,
                  let a=capture.presentationSeconds,let b=current.presentationSeconds,b>a else {return false}
            return capture.freshPresentation(now:now,wall:wall) && current.freshPresentation(now:now,wall:wall)
        }
    }
    struct Input {
        var target: CGImage
        var preparedSafetyPixels: SafetyPixels? = nil
        var earlyPose:EarlyPose?=nil
        var visionAnchor:PhysicalLaserFrameBroker.Frame?=nil
        var priorForScheduling:PhysicalLaserFrameBroker.Frame?=nil
        var poseSchedulingCutoff:PhysicalGuidanceContract.EvidenceCutoff?=nil
        var aiming=false
        var retryPose=false
        var stationaryPlacement=false
        var stationaryTarget:PhysicalGuidanceContract.Target?
        var inspection:StationaryScene.Request?
        var stationaryHandCapture:PhysicalLaserFrameBroker.Frame?
        let calibration: BoardCalibration
        let threshold: Double
        var reference: GrayFrame?
        let referenceCalibration: BoardCalibration?
        let straighten: Bool
        let longAxisRows: Bool
        let checkStoneAspect: Bool
        let previousStoneCount: Int
        let pendingAxis: Bool?
        let trackingAnchor: AutoGridDetector.TrackingAnchor?
        let alignmentExpected: [Occupancy]
        let checkAlignment: Bool
        let trackingState: EstablishedStoneTracker
        var safetyMovement:EstablishedStoneTracker?=nil
        var priorStationaryAnchorCheck:AnchorHistory?=nil
        let trackingExpected: [Occupancy]
        let trackingContext: String
        let trackingManualPoints: Set<Int>
        let trackingFresh: Bool
        var trackingTime: Double
        var checkHands=false
        var printedGridCheck: PrintedGridCheck = .disabled
        var handTracking=HandOutlineTracker()
        var handTimestampSource="callback"
        var emptyLighting=KnownEmptyLighting()
        var lightingContext:String?
        var perimeter:WoodenBoardPerimeter.Snapshot = .absent
        /// Original camera capture time only; redraw/processing fallback is nil.
        var adaptiveDeparture=false
        var originalCaptureUptime:Double?=nil
        var traceFields:[String:String]=[:]
    }
    enum AnalysisUnavailable:String,Codable {
        case timeout="analysis_timeout"
        case busy="analysis_busy"
        case poseSlotBusy="pose_slot_busy"
        case poseTimeout="pose_timeout"
        case poseFailed="pose_failed"

        var isPoseFailure:Bool {
            switch self {
            case .poseSlotBusy,.poseTimeout,.poseFailed: return true
            case .timeout,.busy: return false
            }
        }
    }
    enum VisionRecovery {case unavailable, timeout, appearance, buildingReference, clear}
    struct DarkProposal {
        let sequence:Int
        let frame:PhysicalLaserFrameBroker.Frame
        let cause:String
        // Typed counterevidence belongs to exactly this capture. Reaching
        // over the board never yields a clear frame.
        enum Finding:String {
            case noStructuralChange, remoteStructureIntact, measuredReachRequired, unresolved
        }
        let finding:Finding
        var pose:HandMotionPose?=nil
        var target:PhysicalGuidanceContract.Target?=nil
    }
    struct CameraSafety {
        let aligned:BoardCalibration?
        let handObstructed:Bool?
        let exposureFailure:Bool
        let lightingBlocked:Bool?
        var alignmentOutcome:String?=nil
        var alignmentRejection:String?=nil
        var possibleBoardShift=false
        var printedGrid: BoardCalibration? = nil
        var requiresPrintedGrid = false
        var lightweightHeartbeat = false
        var analysisUnavailable:AnalysisUnavailable?
        var heartbeatDetail:String?
        var poseUnavailable:AnalysisUnavailable?
        // A separate, same-exposure observation. Never a clear hand reading.
        var quietStationarySurface=false
        var surfaceHoldOnly:Bool {
            quietStationarySurface && delayedOnly && !buildingReference && handExit==nil &&
                stationaryHandPose==nil
        }
        var quietOutlineForPoseWait=false
        var visionWaitPrior:PhysicalLaserFrameBroker.Frame?=nil
        var delayedOnly:Bool {
            (poseUnavailable == .poseTimeout || poseUnavailable == .poseSlotBusy) &&
                handObstructed==nil && detectedHands==nil && poseReliable==nil &&
                analysisUnavailable==nil && !exposureFailure && lightingBlocked==false &&
                !possibleBoardShift && brokerCalibration != nil && alignmentRejection==nil &&
                !requiresPrintedGrid && printedGrid==nil && usedDirectSamples &&
                lightweightHeartbeat && heartbeatDetail=="stationary_scene"
        }
        var buildingReference=false
        // An unresolved appearance never clears a cue. After darkness it
        // can request two new views if all independent checks succeeded.
        var appearanceOnly=false
        var visionRecovery:VisionRecovery {
            // A remote dispute can only maintain the existing indication.
            if darkProposal?.finding == .remoteStructureIntact {return .unavailable}
            if delayedOnly {return .timeout}
            if appearanceOnly,usedDirectSamples,handObstructed==nil,detectedHands==0,
               poseReliable==true,poseUnavailable==nil,analysisUnavailable==nil,
               !exposureFailure,!possibleBoardShift,alignmentRejection=="unresolved_stationary_fit",
               heartbeatDetail=="scene_change" {return .appearance}
            guard poseReliable==true,detectedHands==0,poseUnavailable==nil,analysisUnavailable==nil,
                  !exposureFailure,lightingBlocked==false,!possibleBoardShift,
                  brokerCalibration != nil,alignmentRejection==nil else {return .unavailable}
            if buildingReference && handObstructed==nil {return .buildingReference}
            return handObstructed==false && !buildingReference ? .clear:.unavailable
        }
        var handExit:ClockPressEstimate?
        var handReason:String?
        var handEdge:Int?
        var handDepth:Double?
        var detectedHands:Int?
        var poseReliable:Bool?
        // Same-exposure projection only. Never substitute a tracked or predicted pose.
        var stationaryHandPose:HandMotionPose?
        var usedDirectSamples=false
        var darkProposal:DarkProposal?

        var handTraceFields:[String:String] {
            var fields:[String:String]=["directBGRA":String(usedDirectSamples),"lightweightHeartbeat":String(lightweightHeartbeat),
             "heartbeatDetail":analysisUnavailable?.rawValue ?? heartbeatDetail ?? "not_requested",
             "handReason":String((handReason ?? "unavailable").prefix(96)),
             "handEdge":handEdge.map {String($0)} ?? "none",
             "detectedHands":detectedHands.map {String($0)} ?? "unknown",
             "poseReliable":poseReliable.map {String($0)} ?? "unknown",
             "handDepth":handDepth.map {String($0)} ?? "none"]
            fields["alignment"]=alignmentRejection ?? (aligned == nil ? "missing":"present")
            fields["grid"]=printedGrid != nil ? "verified":requiresPrintedGrid ? "missing":"not_required"
            fields["shift"]=String(possibleBoardShift)
            if let poseUnavailable {
                if let prior=visionWaitPrior {fields["visionWaitPrior"]=String(prior.frameID)}
                fields["poseUnavailableReason"]=poseUnavailable.rawValue
                fields["quietOutlineForPoseWait"]=String(quietOutlineForPoseWait)
            }
            return fields
        }

        var brokerCalibration: BoardCalibration? {
            guard aligned != nil else { return nil }
            return printedGrid ?? (requiresPrintedGrid ? nil : aligned)
        }
    }
    struct Output {
        let handPose:HandMotionPose?
        let handObstructed:Bool?
        let handOutline:HandOutlineTracker.Result?
        let handTracking:HandOutlineTracker
        let frame: GrayFrame?
        let exposureFailure: Bool
        let alignmentReport: [String:Any]
        let aligned: BoardCalibration?
        let result: BoardObservation?
        let trackedObservation: BoardObservation?
        let trackingResult: EstablishedStoneTracker
        let stoneAspect: StoneAspectEstimator.Estimate?
        let applyAspect: Bool
        let geometry: BoardRectifiedGeometry?
        let corrected: CGImage?
        let emptyLighting:KnownEmptyLighting
        let rawResult:BoardObservation?
        let preparedReferenceBytes:Int
        var safetyMovementDetected=false
        var printedGridChecked=false
        var printedGridReady=false
    }
    private enum RawDetectorMode:Equatable {case reference(adaptLighting:Bool),appearance}
    private struct RawDetectorKey {
        let image:CGImage
        let scope:String
        let capturedAt:Double
        let calibration:BoardCalibration
        let thresholdBits:UInt64
        let referenceIdentity:UUID?
        let referenceCalibration:BoardCalibration?
        let preparedReferenceBytes:Int
        let mode:RawDetectorMode
        func matches(_ other:Self)->Bool {
            image === other.image && scope==other.scope && capturedAt.bitPattern==other.capturedAt.bitPattern &&
            calibration==other.calibration && thresholdBits==other.thresholdBits &&
            referenceIdentity==other.referenceIdentity && referenceCalibration==other.referenceCalibration &&
            preparedReferenceBytes==other.preparedReferenceBytes && mode==other.mode
        }
    }
    /// One immutable image/detector result may bridge a pending-safety pass to
    /// its later full analysis. Queue confined; retaining the CGImage prevents
    /// object-identity reuse while the entry exists.
    private struct RawDetectorEntry {
        let key:RawDetectorKey
        let frame:GrayFrame
        let observation:BoardObservation
    }
    private struct Processed {
        let output:Output
        let rawEntry:RawDetectorEntry?
        let cacheOutcome:String
        let movementState:EstablishedStoneTracker
        var stationaryAnchorCheck:AnchorHistory?=nil
    }
    private var rawDetectorEntry:RawDetectorEntry?
    private var rawDetectorCacheHits=0
    private var rawDetectorCacheMisses=0
    private var rawDetectorCacheKeyMisses=0
    // The direct lane owns history, the one-entry raw cache and reference
    // snapshots. Full recognition takes a snapshot here, then leaves the lane
    // before inspecting pixels. The direct lane never waits for full work.
    private let queue = DispatchQueue(label: "PhysicalGo.directSafety", qos: .userInteractive)
    private let fullQueue = DispatchQueue(label: "PhysicalGo.detection", qos: .userInitiated)
    private let preparationQueue = DispatchQueue(label:"PhysicalGo.referencePreparation",qos:.utility)
    // Accessed only on the direct lane. Keep one ready reference and at
    // most one preparation job; a replacement supersedes stale queued work.
    private var latestReference:GrayFrame?
    private var preparedReference:GrayFrame?
    private var preparationInFlight=false
    private let referencePreparation=ReferencePreparation()

    /// Only the utility worker waits. It keeps completed sums while foreground
    /// pixels are busy and drops the attempt when its input is superseded.
    private final class ReferencePreparation {
        private let condition=NSCondition()
        private var foregroundWork=0
        private var cancelled=false

        func beginForegroundWork() {
            condition.lock()
            foregroundWork+=1
            condition.unlock()
        }

        func endForegroundWork() {
            condition.lock()
            foregroundWork-=1
            if foregroundWork==0 {condition.signal()}
            condition.unlock()
        }

        func beginPreparation() {
            condition.lock()
            cancelled=false
            condition.unlock()
        }

        func cancel() {
            condition.lock()
            cancelled=true
            condition.signal()
            condition.unlock()
        }

        var isCancelled:Bool {
            condition.lock()
            defer {condition.unlock()}
            return cancelled
        }

        func waitForForegroundWork()->Bool {
            condition.lock()
            defer {condition.unlock()}
            while foregroundWork>0 && !cancelled {condition.wait()}
            return !cancelled
        }
    }
    private struct PendingSafety {
        let input:Input
        let scope:String
        let submitted:Double
        let current:()->Bool
        let publish:(CameraSafety)->Void
        let comparison: ((GrayFrame?, CameraSafety) -> Void)?
    }
    // Only this lane publishes direct observations. The image worker can be
    // inside Vision or a stone fit when its capture expires. It owns no
    // callbacks, tracker or cache, and can never publish after a timeout.
    // Only immutable camera pixels are prepared concurrently. Alignment,
    // hand history and the decision still run in original exposure order.
    // A conversion may outlive its deadline. One slot per route prevents a
    // stalled optional conversion from occupying a primary slot or piling up.
    final class SafetyPixels: @unchecked Sendable {
        private let source: CGImage
        private let capture: Double
        // One publication barrier for this exact image. Waiting on the
        // submitted item lets Dispatch see the dependency. Never park the
        // primary behind the optional queue or release a timed-out slot early.
        private final class Output {
            var frame:GrayFrame?
            var began:CameraStageTiming.Sample?
            var ended:CameraStageTiming.Sample?
        }
        private let result=Output()
        private let conversion:DispatchWorkItem?

        fileprivate let deferred:Bool
        fileprivate func matches(_ image:CGImage,_ time:Double)->Bool {
            source === image && capture==time
        }
        fileprivate init(_ image:CGImage,capture:Double,route:(DispatchQueue,DispatchSemaphore)?) {
            source=image
            self.capture=capture
            deferred=route==nil
            guard let (queue,slot)=route else {conversion=nil;return}
            let output=result
            let tracing=CameraStageTiming.enabled && PhysicalLatencyTrace.shared != nil
            let queued=tracing ? ProcessInfo.processInfo.systemUptime:0
            let item=DispatchWorkItem {
                defer {slot.signal()}
                guard ProcessInfo.processInfo.systemUptime<capture+CameraFrameTimestamp.safetyMaximumAge else {return}
                if tracing {output.began = .read()}
                output.frame=GrayFrame(image:image,retainCameraSource:true)
                if tracing {output.ended = .read()}
            }
            conversion=item
            if tracing {
                let label=queue.label
                item.notify(queue:.global(qos:.utility)) { [weak output] in
                    guard let first=output?.began,let last=output?.ended else {return}
                    var metrics=["captureUptime":capture,"queueSeconds":first.wall-queued,
                        "wallSeconds":last.wall-first.wall]
                    if let begin=first.threadCPU,let end=last.threadCPU {metrics["cpuSeconds"]=end-begin}
                    PhysicalLatencyTrace.shared?.record("camera_pixel_conversion",fields:["route":label],metrics:metrics)
                }
            }
            queue.async(execute:item)
        }

        func read(for image:CGImage, capture:Double, before deadline:Double) -> GrayFrame? {
            let remaining=deadline-ProcessInfo.processInfo.systemUptime
            guard source === image, self.capture==capture, remaining>0,
                  let conversion,conversion.wait(timeout:.now()+remaining) == .success,
                  ProcessInfo.processInfo.systemUptime<deadline else {return nil}
            return result.frame
        }
    }
    private let primaryConverter=DispatchQueue(label:"PhysicalGo.primaryConversion",qos:.userInteractive)
    private let extraConverter=DispatchQueue(label:"PhysicalGo.supplementalConversion",qos:.userInitiated)
    private let primaryConversion=DispatchSemaphore(value:1)
    private let extraConversion=DispatchSemaphore(value:1)
    func prepareSafetyPixels(_ image:CGImage,capture:Double,supplemental:Bool,deferConversion:Bool=false)->SafetyPixels? {
        if deferConversion,capture.isFinite {return SafetyPixels(image,capture:capture,route:nil)}
        let slot=supplemental ? extraConversion:primaryConversion
        guard capture.isFinite,slot.wait(timeout:.now()) == .success else {return nil}
        return SafetyPixels(image,capture:capture,route:(supplemental ? extraConverter:primaryConverter,slot))
    }

    private let directPixels = DispatchQueue(label:"PhysicalGo.directPixels",qos:.userInteractive)
    private let pixelSlot = DispatchSemaphore(value:1)
    private let poseSlot = DispatchSemaphore(value:1)
    // A slow optional inference must never occupy a primary pixel or Vision slot.
    private let supplementalPixelSlot=DispatchSemaphore(value:1)
    private let supplementalPoseSlot=DispatchSemaphore(value:1)
    private let safetyWorkLock=NSLock()
    private var primarySafetyJobs=0
    private struct SupplementalSafetyJob {
        let input:Input
        let scope:String
        let capture:Double
        let submitted:Double
        let deadline:Double
        let current:()->Bool
        let publish:(CameraSafety,@escaping ()->Void)->Void
    }
    private var supplementalActive:SupplementalSafetyJob?
    private var supplementalPending:SupplementalSafetyJob?
    private let optionalWorker=DispatchQueue(label:"PhysicalGo.stationarySafety",qos:.userInitiated)
    // The stationary comparison can finish while a newer primary is still
    // being assessed. A newer completed primary can supersede a clear only.
    private var lastPrimary:(scope:String,capture:Double)?
    private func releaseOptional() {
        safetyWorkLock.lock()
        let next=supplementalPending
        supplementalActive=next
        supplementalPending=nil
        safetyWorkLock.unlock()
        if let next {launchSupplementalSafety(next)}
    }
    func drainSafetyForTesting() {
        queue.sync {}
        optionalWorker.sync {}
        queue.sync {}
    }

    var primaryIdle:Bool {
        safetyWorkLock.lock();defer {safetyWorkLock.unlock()}
        return primarySafetyJobs==0 && supplementalActive==nil && supplementalPending==nil
    }

    var canSubmitSupplementalSafety:Bool {
        safetyWorkLock.lock();defer {safetyWorkLock.unlock()}
        guard supplementalPending==nil else {return false}
        // One distinct exposure can be prepared while the previous one is
        // being assessed or delivered. A hung worker leaves no idle capacity.
        if supplementalActive != nil {return true}
        guard supplementalPixelSlot.wait(timeout:.now()) == .success else {return false}
        supplementalPixelSlot.signal()
        guard supplementalPoseSlot.wait(timeout:.now()) == .success else {return false}
        supplementalPoseSlot.signal()
        return true
    }

    private func countPrimarySafety(_ change:Int) {
        safetyWorkLock.lock();primarySafetyJobs+=change;safetyWorkLock.unlock()
    }
    private func noteCompletedPrimary(scope:String,capture:Double) {
        safetyWorkLock.lock();lastPrimary=(scope,capture);safetyWorkLock.unlock()
    }
    private func supersededByPrimary(scope:String,capture:Double)->Bool {
        safetyWorkLock.lock();defer {safetyWorkLock.unlock()}
        return lastPrimary.map {$0.scope==scope && $0.capture>=capture} == true
    }
    private static let directLifetime = CameraFrameTimestamp.safetyMaximumAge
    // Keep the usual pose join inside one 10 Hz period. Bound the entire
    // pixel job separately for a slow fit, alignment or image conversion.
    private static let poseBudget = 0.040
    private static let fixedPoseBudget = 0.100
    // One bounded retry may start while an expired Vision call still owns
    // its slot. It cannot queue work or occupy the opposite lane's slot.
    private let retryPoseSlot=DispatchSemaphore(value:1)

    // Scheduling only. Neither this timestamp nor the preceding assessment
    // supplies hand or light authority. Leave 10 ms before the 240 ms
    // controller projection for delivery, on both original capture clocks.
    static func poseWindow(now:Double,wall:Double,frame:PhysicalLaserFrameBroker.Frame,
                           prior:PhysicalLaserFrameBroker.Frame?,
                           stationary:PhysicalGuidanceContract.EvidenceCutoff?=nil,
                           aimingImage:Bool=false)->Double {
        func remaining(_ f:PhysicalLaserFrameBroker.Frame)->Double {
            min(f.capturedAtUptime+0.230-now,f.capturedAtUnix+0.230-wall)
        }
        guard frame.freshPresentation(now:now,wall:wall) else {return 0}
        let budget=max(0,min(fixedPoseBudget,remaining(frame)))
        guard let prior,prior.streamEpoch==frame.streamEpoch,prior.frameID<frame.frameID,
              prior.capturedAtUptime<frame.capturedAtUptime,prior.capturedAtUnix<frame.capturedAtUnix,
              prior.freshPresentation(now:now,wall:wall),remaining(prior)>0 else {return budget}
        let ordinary=min(budget,remaining(prior))
        // During direct aiming the prior image can be much older than
        // the one in Vision. Keep 5 ms of its 10 ms delivery reserve on
        // both clocks. Never spend the current frame's reserve or extend
        // the inference ceiling. The prior image grants no authority.
        if aimingImage {return min(budget,ordinary+0.005)}
        // A verified stationary observation may already have a later V2
        // collection cutoff. Spend at most 10 ms more on this same job.
        // Keep the original delivery reserve before BOTH cutoff clocks.
        guard let stationary,stationary.uptime.isFinite,stationary.unix.isFinite else {return ordinary}
        let limit=min(stationary.uptime-now,stationary.unix-wall)-0.010
        return max(ordinary,min(budget,ordinary+0.010,limit))
    }

    // This only schedules the wait. The original camera clocks, independent
    // light checks and current ticket still govern publication and use.
    static func aimingDeadline(_ input:Input,launch:Double,wall:Double)->Double? {
        guard input.aiming,let frame=input.stationaryHandCapture,
              frame.capturedAtUptime==input.originalCaptureUptime else {return nil}
        return launch+poseWindow(now:launch,wall:wall,frame:frame,prior:input.priorForScheduling,aimingImage:true)
    }

    // One in-flight job per existing slot. Do not serialize primary,
    // supplemental and retry behind one another or behind diagnostics.
    private static let safetyPoseQueue=DispatchQueue(label:"PhysicalGo.safetyPose",
        qos:.userInteractive,attributes:.concurrent,autoreleaseFrequency:.workItem)

    /// Only the group publishes the result. A timed-out waiter reads no
    /// worker state. The detector still owns its slot until it returns.
    final class PoseWork<Value>: @unchecked Sendable {
        private let done=DispatchGroup()
        private let fields:[String:String]
        private let launched:Double
        private let trace:PhysicalLatencyTrace?
        private var value:Value?
        private var finished=Double.infinity

        init(slot:DispatchSemaphore,fields:[String:String],route:String,launch:Double,
             deadline:Double?=nil,trace:PhysicalLatencyTrace?=PhysicalLatencyTrace.shared,
             queue:DispatchQueue=CameraAnalysisPipeline.safetyPoseQueue,
             perform:@escaping ()->Value?) {
            self.launched=launch
            self.fields=fields.merging(["scheduling":route],uniquingKeysWith:{$1})
            self.trace=trace
            done.enter()
            queue.async { [self] in
                let start=CameraStageTiming.Sample.read()
                let skipped=deadline.map {start.wall >= $0} ?? false
                if !skipped {value=perform()}
                let end=CameraStageTiming.Sample.read()
                finished=end.wall
                done.leave()
                slot.signal()
                guard let trace else {return}
                var metrics=["launchUptime":launch,"startUptime":start.wall,
                    "finishUptime":end.wall,"durationSeconds":end.wall-start.wall,
                    "dispatchSeconds":start.wall-launch]
                if let deadline {metrics["budgetSeconds"]=deadline-launch}
                if let a=start.threadCPU,let b=end.threadCPU {metrics["threadCPUSeconds"]=b-a}
                let outcome=skipped ? "expired_before_start" : value == nil ? "unavailable":"completed"
                trace.record("camera_pose_analysis",fields:self.fields.merging(
                    ["route":route=="image" ? "direct_image":"direct","outcome":outcome],
                    uniquingKeysWith:{$1}),metrics:metrics)
            }
        }

        func stillRunning(at time:DispatchTime)->Bool {done.wait(timeout:time) == .timedOut}

        func collect(until:DispatchTime,validBefore:Double,
                     unavailable:inout AnalysisUnavailable?)->(Value?,Double)? {
            let begin=ProcessInfo.processInfo.systemUptime
            let joined=done.wait(timeout:until) == .success
            let end=ProcessInfo.processInfo.systemUptime
            if let trace {
                var metrics=["launchUptime":launched,"joinUptime":begin,"collectedUptime":end,
                    "waitSeconds":end-begin,"validBefore":validBefore]
                if joined {metrics["finishUptime"]=finished}
                trace.record("camera_pose_collection",fields:fields.merging(
                    ["outcome":joined ? "joined":"timeout"],uniquingKeysWith:{$1}),metrics:metrics)
            }
            guard joined else {unavailable = .poseTimeout;return nil}
            return (value,finished)
        }
    }

    // Each job owns one result. The ordinary and supplemental routes keep
    // their separate existing Vision slots. No shared last-clear cache.
    final class EarlyPose: @unchecked Sendable {
        let image:CGImage
        let frame:PhysicalLaserFrameBroker.Frame
        let grid:BoardCalibration
        let scope:String
        let deadline:Double
        private let work:PoseWork<HandMotionPose>

        init(image:CGImage,frame:PhysicalLaserFrameBroker.Frame,grid:BoardCalibration,
                         scope:String,slot:DispatchSemaphore,fields:[String:String],
                         prior:PhysicalLaserFrameBroker.Frame?=nil,
                         stationary:PhysicalGuidanceContract.EvidenceCutoff?=nil,
                         detector:@escaping (CGImage,BoardCalibration)->HandMotionPose?) {
            self.image=image;self.frame=frame;self.grid=grid;self.scope=scope
            let launch=ProcessInfo.processInfo.systemUptime
            let wall=PhysicalBridgeClock.now()
            let window=CameraAnalysisPipeline.poseWindow(now:launch,wall:wall,frame:frame,prior:prior,stationary:stationary)
            deadline=launch+window
            var diagnostics=fields
            if prior != nil,PhysicalLatencyTrace.shared != nil {
                let ordinary=CameraAnalysisPipeline.poseWindow(now:launch,wall:wall,frame:frame,prior:prior)
                if ordinary<CameraAnalysisPipeline.fixedPoseBudget {
                    diagnostics["stationaryPoseBudget"]=stationary==nil ? "absent":window>ordinary ? "used":"limited"
                    diagnostics["ordinaryPoseMicroseconds"]=String(Int(ordinary*1_000_000))
                }
            }
            work=PoseWork(slot:slot,fields:diagnostics,route:"early",launch:launch,deadline:deadline) {
                detector(image,grid)
            }
        }

        func stillRunning(at time:DispatchTime)->Bool {work.stillRunning(at:time)}

        // Never wait for Vision at the scene checkpoint. If it is still
        // running the ordinary join retains its entire original budget.
        func completed(_ input:Input,aligned:BoardCalibration?,scope:String?,validBefore:Double)->HandMotionPose? {
            guard !work.stillRunning(at:.now()) else {return nil}
            var failure:AnalysisUnavailable?
            return read(input,aligned:aligned,scope:scope,until:.now(),validBefore:validBefore,unavailable:&failure)
        }

        func read(_ input:Input,aligned:BoardCalibration?,scope:String?,until:DispatchTime,
                  validBefore:Double,
                  unavailable:inout AnalysisUnavailable?)->HandMotionPose? {
            guard input.target===image,frame==input.stationaryHandCapture,
                  frame.capturedAtUptime==input.trackingTime,scope==self.scope
            else {unavailable = .poseFailed;return nil}
            guard let (result,completedAt)=work.collect(until:until,validBefore:validBefore,
                unavailable:&unavailable) else {return nil}
            // Wait only for inference within the remaining window.
            // An on-time result can already be ready while pixel work finishes.
            // Collection remains subject to the original worker and frame clocks.
            if result?.obstructed(size:grid.size,boundary:input.perimeter.boundary)==true {return result}
            guard aligned==grid else {unavailable = .poseFailed;return nil}
            let collected=ProcessInfo.processInfo.systemUptime
            guard completedAt<deadline,collected<validBefore,
                  frame.freshPresentation(now:collected,wall:PhysicalBridgeClock.now()) else {
                unavailable = .poseTimeout;return nil
            }
            if result==nil {unavailable = .poseFailed}
            return result
        }
    }

    // The lane has already validated the feed, ticket, epoch and exact
    // fixed scene. Start before waiting for the conversion or pixel worker.
    func preparingPose(_ input:Input,scope:String,supplemental:Bool)->Input {
        guard input.checkHands,input.checkAlignment,input.trackingFresh,
              let scene=input.inspection?.scene,let frame=input.stationaryHandCapture,
              scene.epoch==frame.streamEpoch,scene.frameID<frame.frameID,
              scene.captured<frame.capturedAtUptime,frame.capturedAtUptime==input.trackingTime,
              input.originalCaptureUptime==input.trackingTime,
              frame.freshPresentation(now:ProcessInfo.processInfo.systemUptime,wall:PhysicalBridgeClock.now())
              else {return input}
        var slot=supplemental ? supplementalPoseSlot:poseSlot
        if slot.wait(timeout:.now()) != .success {
            guard input.retryPose,retryPoseSlot.wait(timeout:.now()) == .success else {return input}
            slot=retryPoseSlot
        }
        var job=input
        job.earlyPose=EarlyPose(image:input.target,frame:frame,grid:scene.grid,scope:scope,
            slot:slot,fields:input.traceFields,prior:input.priorForScheduling,
            stationary:scene.sequence != nil && !input.aiming ? input.poseSchedulingCutoff:nil,detector:handPose)
        return job
    }
    // One job, one exposure and the existing direct pose slot. A timeout
    // cannot release the slot early or make the result reusable.
    final class ImagePose {
        let image:CGImage
        let capture:Double
        private let work:PoseWork<BoardHandDetector.ImageHands>
        let deadline:Double?
        init?(input:Input,capture:Double,slot:DispatchSemaphore,
              detect:@escaping (CGImage)->BoardHandDetector.ImageHands?=BoardHandDetector.imageHands) {
            guard slot.wait(timeout:.now()) == .success else {return nil}
            let launch=ProcessInfo.processInfo.systemUptime
            let image=input.target
            self.image=image;self.capture=capture
            deadline=CameraAnalysisPipeline.aimingDeadline(input,launch:launch,wall:PhysicalBridgeClock.now())
            work=PoseWork(slot:slot,fields:input.traceFields,route:"image",
                launch:launch,deadline:deadline) {detect(image)}
        }
        func read(_ source:CGImage,capture:Double,calibration:BoardCalibration,until:DispatchTime,
                  validBefore:Double,unavailable:inout AnalysisUnavailable?)->HandMotionPose? {
            guard source===image,capture==self.capture else {unavailable = .poseFailed;return nil}
            guard let (result,finished)=work.collect(until:until,validBefore:validBefore,
                unavailable:&unavailable) else {return nil}
            guard let result else {unavailable = .poseFailed;return nil}
            if let deadline,finished>=deadline {unavailable = .poseTimeout;return nil}
            let pose=result.project(calibration)
            guard ProcessInfo.processInfo.systemUptime<validBefore else {unavailable = .poseTimeout;return nil}
            return pose
        }
    }

    static func freshForSafety(_ input:Input)->Bool {
        guard let t=input.originalCaptureUptime else {return false}
        let age=ProcessInfo.processInfo.systemUptime-t
        return age>=0 && age<directLifetime
    }

    private final class PixelResult {
        var evidence:CameraSafety?
        var analysis:Processed?
    }
    private func directResult(_ input:Input, scope:String, candidate:RawDetectorEntry?,
                              captured:Double,supplementalDeadline:Double?=nil)->(CameraSafety,Processed?) {
        let supplemental=supplementalDeadline != nil
        let pixelSlot=supplemental ? supplementalPixelSlot:self.pixelSlot
        let poseSlot=supplemental ? supplementalPoseSlot:self.poseSlot
        func unavailable(_ cause:AnalysisUnavailable,_ reason:String)->(CameraSafety,Processed?) {
            (.init(aligned:nil,handObstructed:nil,exposureFailure:false,lightingBlocked:nil,
                   analysisUnavailable:cause,handReason:reason),nil)
        }
        // A blocked inference cannot queue a second image or delay a new
        // unavailable verdict. Never borrow the last clear frame.
        guard pixelSlot.wait(timeout:.now()) == .success else {
            return unavailable(.busy,"Previous camera analysis still in flight")
        }
        let expires=min(captured+Self.directLifetime,supplementalDeadline ?? .infinity)
        // Start camera-space inference before conversion and alignment.
        // Never borrow another image, calibration, pose slot or deadline.
        let imagePose = nativePose && !supplemental && input.inspection==nil && input.checkHands &&
            input.earlyPose==nil && input.trackingTime==captured && input.originalCaptureUptime==captured &&
            ProcessInfo.processInfo.systemUptime<expires
            ? ImagePose(input:input,capture:captured,slot:poseSlot):nil
        // This queue already owns the bounded wait for pixel completion.
        // Do not also park a pixel worker waiting for the same conversion.
        let prepared:GrayFrame?
        if let source=input.preparedSafetyPixels,candidate==nil {
            guard source.matches(input.target,captured) else {
                pixelSlot.signal()
                return unavailable(.timeout,"Mismatched safety source")
            }
            if source.deferred {prepared=nil}
            else {
                let began=ProcessInfo.processInfo.systemUptime
                prepared=source.read(for:input.target,capture:captured,before:expires)
                if CameraStageTiming.enabled {
                    PhysicalLatencyTrace.shared?.record("camera_conversion_wait",fields:input.traceFields,
                        metrics:["beginUptime":began,"seconds":ProcessInfo.processInfo.systemUptime-began])
                }
                guard prepared != nil else {
                    pixelSlot.signal()
                    return unavailable(.timeout,"Safety conversion unavailable before deadline")
                }
            }
        } else {prepared=nil}
        let result=PixelResult()
        referencePreparation.beginForegroundWork()
        let work=DispatchWorkItem { [pixelSlot,poseSlot,handPose,referencePreparation] in
            defer {
                referencePreparation.endForegroundWork()
                pixelSlot.signal()
            }
            guard ProcessInfo.processInfo.systemUptime<expires else {return}
            result.analysis=Self.processed(input,safetyOnly:true,scope:scope,reusable:candidate,prepared:prepared,
                                           handPose:handPose,poseSlot:poseSlot,imagePose:imagePose,
                                           supplementalDeadline:supplementalDeadline,safety:{result.evidence=$0})
        }
        if supplemental {
            // Already isolated on optionalWorker, with one pending exposure at most.
            // A second timed waiter used to race the Vision timeout on this very
            // frame. Keep one owner through disposition. Vision itself stays on
            // its separate bounded slot, independent of primary analysis.
            work.perform()
        } else {
            directPixels.async(execute:work)
            let remaining=expires-ProcessInfo.processInfo.systemUptime
            guard remaining>0,work.wait(timeout:.now()+remaining) == .success else {
                return unavailable(.timeout,"Camera analysis exceeded capture lifetime")
            }
        }
        guard ProcessInfo.processInfo.systemUptime<expires,
              let evidence=result.evidence,let analysis=result.analysis else {
            return unavailable(.timeout,"Camera analysis exceeded capture lifetime")
        }
        return (evidence,analysis)
    }

    // Keep the original grayscale comparison on its own ordered worker.
    // A stalled render cannot block hand detection or build up a FIFO.
    // Omission always requires a comparison of the exact requested frame.
    private let comparisons=LatestCameraDelivery<()->Void>()
    private var offeredComparison:UInt64=0 // safety owner only
    private var takenComparison:UInt64=0 // comparison owner only
    private let comparisonQueue=DispatchQueue(label:"PhysicalGo.cameraComparison",qos:.userInitiated)
    private func compareAfterPublication(_ compare:@escaping (GrayFrame?,CameraSafety)->Void,
                                         image:CGImage,frame:GrayFrame?,direct:Bool,evidence:CameraSafety) {
        let generation=comparisons.generation
        offeredComparison &+= 1
        let sequence=offeredComparison
        guard comparisons.offer({ [weak self] in
            guard let self else {return}
            let contiguous=self.takenComparison &+ 1 == sequence
            self.takenComparison=sequence
            // If a waiting comparison was replaced it may have contained
            // a veto. Break continuity and require a full observation.
            guard contiguous else {compare(nil,evidence);return}
            let gray=direct ? GrayFrame(image:image,includeColor:false):frame
            compare(gray,evidence)
        },generation:generation) else {return}
        comparisonQueue.async { [comparisons] in comparisons.take(generation:generation)?() }
    }

    private let pendingSafety=LatestCameraDelivery<PendingSafety>()
    private func traceJob(_ input:Input,route:String,outcome:String,submitted:Double) {
        guard CameraStageTiming.progressEnabled else {return}
        let now=ProcessInfo.processInfo.systemUptime
        var metrics=["queueOrElapsedSeconds":now-submitted]
        if let captured=input.originalCaptureUptime {metrics["captureAgeSeconds"]=now-captured}
        PhysicalLatencyTrace.shared?.record("camera_analysis_job",fields:input.traceFields.merging([
            "route":route,"outcome":outcome],uniquingKeysWith:{$1}),metrics:metrics)
    }
    // Direct-lane owned. Continue hand history from completed pixel work,
    // never from a main completion that may still be waiting. Lighting/tracker
    // state remains the immutable main-accepted snapshot (lit frames cannot
    // silently become a new lighting/reference baseline).
    private var handContinuation:(scope:String,capturedAt:Double,tracking:HandOutlineTracker,movement:EstablishedStoneTracker)?
    // Only a timely, still-current direct result can carry forward an anchor
    // check. The full worker never refreshes this live optical continuity.
    private var anchorContinuation:(scope:String,check:AnchorHistory)?
    private func continuing(_ input:Input,scope:String?)->Input {
        var value=input
        if let scope,let previous=handContinuation,previous.scope==scope,
           input.trackingTime>previous.capturedAt {
            value.handTracking=previous.tracking;value.safetyMovement=previous.movement
        }
        return value
    }
    private func rememberHand(_ tracking:HandOutlineTracker,input:Input,scope:String?,movement:EstablishedStoneTracker) {
        guard let scope else {return}
        if let previous=handContinuation,previous.scope==scope,previous.capturedAt>=input.trackingTime {return}
        handContinuation=(scope,input.trackingTime,tracking,movement)
    }
    /// An already-delivered latest frame may earn its own safety verdict while
    /// UI application of the previous frame waits. This never applies a game,
    /// tracking, lighting, reference or UI result, and never renews capture time.
    func submitPendingSafety(_ input:Input,scope:String,current:@escaping ()->Bool,
                             comparison: ((GrayFrame?, CameraSafety) -> Void)? = nil,
                             publish:@escaping (CameraSafety)->Void) {
        let submitted=ProcessInfo.processInfo.systemUptime
        let job=PendingSafety(input:input,
            scope:scope,submitted:submitted,current:current,publish:publish,comparison:comparison)
        let generation=pendingSafety.generation
        countPrimarySafety(1)
        guard pendingSafety.offer(job,generation:generation) else {
            countPrimarySafety(-1)
            // False means no new callback ownership, not necessarily rejection:
            // the latest payload normally replaces the already queued job.
            traceJob(input,route:"pending",outcome:"coalesced_or_generation_changed",submitted:submitted);return
        }
        traceJob(input,route:"pending",outcome:"queued",submitted:submitted)
        queue.async { [self] in
            defer {countPrimarySafety(-1)}
            guard let job=pendingSafety.take(generation:generation) else {
                traceJob(input,route:"pending",outcome:"empty_or_superseded",submitted:submitted)
                self.rawDetectorEntry=nil
                return
            }
            let submitted=job.submitted
            traceJob(job.input,route:"pending",outcome:"started",submitted:submitted)
            guard job.current(),let captured=job.input.originalCaptureUptime else {
                traceJob(job.input,route:"pending",outcome:"revoked_or_missing_capture",submitted:submitted)
                self.rawDetectorEntry=nil
                if anchorContinuation?.scope==job.scope {anchorContinuation=nil}
                return
            }
            let began=ProcessInfo.processInfo.systemUptime
            let age=began-captured
            guard age.isFinite,age>=0,age<Self.directLifetime else {
                traceJob(job.input,route:"pending",outcome:"capture_age_rejected",submitted:submitted)
                self.rawDetectorEntry=nil
                if anchorContinuation?.scope==job.scope {anchorContinuation=nil}
                return
            }
            if let previous=handContinuation,previous.scope==job.scope,previous.capturedAt>=captured {
                traceJob(job.input,route:"pending",outcome:"already_analyzed",submitted:submitted)
                self.rawDetectorEntry=nil;return
            }
            job.input.inspection?.resolveForAnalysis()
            let admitted=preparingPose(job.input,scope:job.scope,supplemental:false)
            var input=continuing(admitted,scope:job.scope)
            if let previous=anchorContinuation,previous.scope==job.scope {
                input.priorStationaryAnchorCheck=previous.check
            }
            anchorContinuation=nil
            if let prepared=self.preparedReference,
               prepared.patchIdentity==input.reference?.patchIdentity {input.reference=prepared}
            let candidate=self.takeRawDetectorEntry(image:input.target,scope:job.scope,capturedAt:captured)
            let (evidence,processed)=directResult(input,scope:job.scope,candidate:candidate,captured:captured)
            let current=job.current()
            if current && (processed==nil || Self.freshForSafety(input)) {
                let ready=ProcessInfo.processInfo.systemUptime
                noteCompletedPrimary(scope:job.scope,capture:captured)
                job.publish(evidence)
                PhysicalLatencyTrace.shared?.record("camera_direct_safety_ready",fields:input.traceFields.merging(
                    evidence.handTraceFields,uniquingKeysWith:{$1}),metrics:[
                    "queueSeconds":began-submitted,"analysisSeconds":ready-began,
                    "captureAgeSeconds":ready-captured,"handoffSeconds":ProcessInfo.processInfo.systemUptime-ready])
                self.traceJob(input,route:"pending",outcome:"publication_offered",submitted:submitted)
                // Paired replay observes the very pixels used by this verdict,
                // after publication. No second capture or detector invocation.
                if let compare=job.comparison {
                    compareAfterPublication(compare,image:input.target,frame:processed?.output.frame,
                        direct:evidence.usedDirectSamples,evidence:evidence)
                }
            } else {
                self.traceJob(input,route:"pending",outcome:"revoked_before_publish",submitted:submitted)
            }
            if current,job.current(),let processed,Self.freshForSafety(input),
               evidence.alignmentRejection != "unresolved_stationary_fit" {
                if let entry=processed.rawEntry {self.rawDetectorEntry=entry}
                self.recordRawDetectorCache(processed.cacheOutcome,input:input)
                rememberHand(processed.output.handTracking,input:input,scope:job.scope,movement:processed.movementState)
                if let check=processed.stationaryAnchorCheck {anchorContinuation=(job.scope,check)}
            }
        }
    }
    /// Keep one distinct exposure pending while the previous result is still
    /// being worked or delivered. A full mailbox retains its original capture.
    /// The optional path owns no recognition, cache or hand history updates.
    @discardableResult func submitSupplementalSafety(_ input:Input,scope:String,deadline:Double,
                                   current:@escaping ()->Bool,publish:@escaping (CameraSafety,@escaping ()->Void)->Void)->Bool {
        let submitted=ProcessInfo.processInfo.systemUptime
        guard deadline-submitted>=0.020,input.handTimestampSource=="cameraPresentation",
              let captured=input.originalCaptureUptime,input.checkHands,input.checkAlignment,
              input.trackingFresh,input.printedGridCheck == .disabled else {return false}
        let job=SupplementalSafetyJob(input:input,
                                      scope:scope,capture:captured,submitted:submitted,
                                      deadline:deadline,current:current,publish:publish)
        safetyWorkLock.lock()
        if let active=supplementalActive {
            guard supplementalPending==nil,job.capture>active.capture else {safetyWorkLock.unlock();return false}
            supplementalPending=job
            safetyWorkLock.unlock()
            traceJob(input,route:"supplemental",outcome:"queued_behind_previous",submitted:submitted)
            return true
        }
        supplementalActive=job
        safetyWorkLock.unlock()
        traceJob(input,route:"supplemental",outcome:"queued",submitted:submitted)
        launchSupplementalSafety(job)
        return true
    }

    private func launchSupplementalSafety(_ job:SupplementalSafetyJob) {
        let scope=job.scope,captured=job.capture,submitted=job.submitted
        // Only the active job owns this slot. Queued and refused frames
        // cannot contend with it or reserve a request for a future frame.
        let input=job.deadline-ProcessInfo.processInfo.systemUptime>=0.018
            ? preparingPose(job.input,scope:scope,supplemental:true) : job.input
        queue.async { [self] in
            // A primary may have been scheduled while this block waited.
            safetyWorkLock.lock();let primaryWaiting=primarySafetyJobs>0;safetyWorkLock.unlock()
            let began=ProcessInfo.processInfo.systemUptime
            guard (!primaryWaiting || input.inspection != nil),job.deadline-began>=0.018,
                  job.current(),Self.freshForSafety(input) else {
                releaseOptional()
                traceJob(input,route:"supplemental",outcome:"skipped_before_analysis",submitted:submitted)
                return
            }
            var snapshot=continuing(input,scope:scope)
            if let previous=anchorContinuation,previous.scope==scope {
                snapshot.priorStationaryAnchorCheck=previous.check
            }
            if let prepared=preparedReference,prepared.patchIdentity==snapshot.reference?.patchIdentity {
                snapshot.reference=prepared
            }
            let immutable=snapshot
            optionalWorker.async { [self] in
                let end=min(job.deadline,began+(immutable.inspection?.scene==nil ? 0.080:0.110))
                let (evidence,processed)=directResult(immutable,scope:scope,candidate:nil,captured:captured,
                                                      supplementalDeadline:end)
                let assessed=processed != nil && (evidence.lightweightHeartbeat || evidence.handObstructed==true ||
                    evidence.exposureFailure || evidence.alignmentRejection != nil || evidence.possibleBoardShift)
                let completed=ProcessInfo.processInfo.systemUptime
                let deliver = { [self] in
                    guard assessed,job.current(),Self.freshForSafety(immutable) else {
                        traceJob(input,route:"supplemental",outcome:"no_completed_verdict",submitted:submitted)
                        releaseOptional()
                        return
                    }
                    let ready=ProcessInfo.processInfo.systemUptime
                    let clear=evidence.handObstructed==false && evidence.brokerCalibration != nil &&
                        !evidence.exposureFailure && evidence.lightingBlocked==false && !evidence.possibleBoardShift
                    if clear && (ready>=end || supersededByPrimary(scope:scope,capture:captured)) {
                        traceJob(input,route:"supplemental",outcome:"superseded_or_late_clear",submitted:submitted)
                        releaseOptional()
                        return
                    }
                    job.publish(evidence,{[self] in releaseOptional()})
                    PhysicalLatencyTrace.shared?.record("camera_direct_safety_ready",fields:immutable.traceFields.merging(
                        evidence.handTraceFields,uniquingKeysWith:{$1}),metrics:[
                        "queueSeconds":began-submitted,"analysisSeconds":completed-began,
                        "applyQueueSeconds":ready-completed,"captureAgeSeconds":ready-captured,
                        "handoffSeconds":ProcessInfo.processInfo.systemUptime-ready])
                    traceJob(input,route:"supplemental",outcome:"publication_offered",submitted:submitted)
                }
                // A fixed-scene comparison has independent pixels and its
                // own capture lifetime. Send it to the control owner without
                // waiting for a newer primary's pixel work. The owner's
                // existing frame ordering still applies to clears and vetoes.
                if immutable.inspection?.scene != nil {deliver()}
                else {queue.async(execute:deliver)}
            }
        }
    }

    struct RecognitionDemand {
        let unchanged:()->Bool
        let omitted:@MainActor ()->Void
        let dispatched:()->Void
    }
    func submit(_ input: Input, demand:RecognitionDemand?=nil, safetyScope:String?=nil, safetyCurrent:(()->Bool)?=nil, workerSafety: ((CameraSafety)->Void)? = nil, safety: (@MainActor (CameraSafety)->Void)? = nil, completion: @escaping @MainActor (Output) -> Void) {
        let submitted=ProcessInfo.processInfo.systemUptime
        traceJob(input,route:"full",outcome:"queued",submitted:submitted)
        fullQueue.async {
            if let demand {
                // The corresponding direct job was submitted before Main
                // received this frame. Fence its publication, then compare
                // on this queue without taking time from the next check.
                self.queue.sync {}
                self.comparisonQueue.sync {}
                if demand.unchanged() {
                    self.traceJob(input,route:"full",outcome:"unchanged_placement",submitted:submitted)
                    DispatchQueue.main.async {demand.omitted()}
                    return
                }
                demand.dispatched()
            }
            self.referencePreparation.beginForegroundWork()
            let cacheScope=safetyScope
            let (input,reusable)=self.queue.sync { () -> (Input,RawDetectorEntry?) in
                var snapshot=self.continuing(input,scope:safetyScope)
                if self.latestReference?.patchIdentity != snapshot.reference?.patchIdentity {
                    self.referencePreparation.cancel()
                    self.preparedReference=nil
                }
                self.latestReference=snapshot.reference
                if let prepared=self.preparedReference {snapshot.reference=prepared}
                guard let cacheScope else {self.rawDetectorEntry=nil;return (snapshot,nil)}
                let entry=self.takeRawDetectorEntry(image:snapshot.target,scope:cacheScope,capturedAt:snapshot.originalCaptureUptime)
                return (snapshot,entry)
            }
            let began=ProcessInfo.processInfo.systemUptime
            self.traceJob(input,route:"full",outcome:"started",submitted:submitted)
            let processed = Self.processed(input,scope:cacheScope,reusable:reusable,handPose:self.handPose,history:{ tracking,movement in
                // Submit before callbacks so an immediate successor can continue
                // history even while full-frame delivery/presentation is blocked.
                // Late completions cannot overwrite newer direct observations.
                guard safetyCurrent != nil else {return}
                self.queue.async {
                    if safetyCurrent?() == true, Self.freshForSafety(input) {
                        self.rememberHand(tracking,input:input,scope:safetyScope,movement:movement)
                    }
                }
            },safety:{ evidence in
                let ready=ProcessInfo.processInfo.systemUptime,captured=input.trackingTime
                if let workerSafety {
                    PhysicalLatencyTrace.shared?.record("camera_safety_ready",fields:input.traceFields.merging(["delivery":"worker"],uniquingKeysWith:{$1}),metrics:[
                        "queueSeconds":began-submitted,"analysisSeconds":ready-began,
                        "mainDeliverySeconds":0,"captureAgeSeconds":ready-captured])
                    workerSafety(evidence)
                }
                if let safety {DispatchQueue.main.async {
                    PhysicalLatencyTrace.shared?.record("camera_safety_ready",fields:input.traceFields,metrics:[
                        "queueSeconds":began-submitted,"analysisSeconds":ready-began,
                        "mainDeliverySeconds":ProcessInfo.processInfo.systemUptime-ready,
                        "captureAgeSeconds":ProcessInfo.processInfo.systemUptime-captured])
                    safety(evidence)
                }}
            })
            self.referencePreparation.endForegroundWork()
            let outcome=processed.cacheOutcome
            self.queue.async {
                if cacheScope != nil {self.recordRawDetectorCache(outcome,input:input)}
                self.prepareReferenceIfNeeded()
            }
            let completed=CameraStageTiming.enabled ? ProcessInfo.processInfo.systemUptime:nil
            DispatchQueue.main.async {
                let timing=CameraStageTiming.start("camera_completion_apply",capturedAt:input.originalCaptureUptime,fields:input.traceFields)
                if let completed,timing != nil {
                    var metrics=["mainDeliverySeconds":ProcessInfo.processInfo.systemUptime-completed]
                    if let captured=input.originalCaptureUptime {metrics["captureUptime"]=captured}
                    // Keep the verdict that precedes a possible main-actor scope reset.
                    // Bounded text only: no image, readings, checkpoint or new IO.
                    let fields=input.traceFields.merging([
                        "aligned":String(processed.output.aligned != nil),
                        "handReason":String((processed.output.handOutline?.reason ?? "unavailable").prefix(96)),
                        "handObstructed":processed.output.handObstructed.map {String($0)} ?? "unknown",
                        "exposureFailure":String(processed.output.exposureFailure),
                        "lightingBlocked":processed.output.result.map {String($0.lightingBlocked)} ?? "unknown",
                        "possibleBoardShift":String(processed.output.trackingResult.report.possibleBoardShift),
                        "alignmentOutcome":String(String.UnicodeScalarView((processed.output.alignmentReport["outcome"] as? String ?? "unknown").unicodeScalars.prefix(96))),
                        "alignmentRejection":String(String.UnicodeScalarView((processed.output.alignmentReport["rejectionReason"] as? String ?? "none").unicodeScalars.prefix(96)))
                    ],uniquingKeysWith:{$1})
                    PhysicalLatencyTrace.shared?.record("camera_completion_delivery",fields:fields,metrics:metrics)
                }
                completion(processed.output)
                timing?.mark("apply");timing?.finish()
            }
        }
    }
    private func takeRawDetectorEntry(image:CGImage,scope:String,capturedAt:Double?)->RawDetectorEntry? {
        defer {rawDetectorEntry=nil}
        guard let entry=rawDetectorEntry,let capturedAt,capturedAt.isFinite,
              entry.key.image === image,entry.key.scope==scope,
              entry.key.capturedAt.bitPattern==capturedAt.bitPattern else {return nil}
        return entry
    }
    private func recordRawDetectorCache(_ outcome:String,input:Input) {
        switch outcome {
        case "hit":rawDetectorCacheHits+=1
        case "key_miss":rawDetectorCacheKeyMisses+=1
        default:rawDetectorCacheMisses+=1
        }
        guard CameraStageTiming.enabled else {return}
        PhysicalLatencyTrace.shared?.record("camera_raw_detector_cache",
            fields:input.traceFields.merging(["outcome":outcome],uniquingKeysWith:{$1}))
    }
    func rawDetectorCacheSnapshotForTesting()->(hits:Int,misses:Int,keyMisses:Int,entries:Int) {
        queue.sync { (rawDetectorCacheHits,rawDetectorCacheMisses,rawDetectorCacheKeyMisses,rawDetectorEntry == nil ? 0:1) }
    }
    func referencePreparedForTesting(_ identity:UUID)->Bool {
        queue.sync { preparedReference?.patchIdentity==identity && (preparedReference?.preparedPatchBytes ?? 0)>0 }
    }
    private func prepareReferenceIfNeeded() {
        guard !preparationInFlight,preparedReference==nil,let reference=latestReference else {return}
        preparationInFlight=true
        referencePreparation.beginPreparation()
        preparationQueue.async {
            let prepared=self.prepareReference(reference,self.referencePreparation.waitForForegroundWork)
            self.queue.async {
                self.preparationInFlight=false
                if let prepared,!self.referencePreparation.isCancelled,
                   self.latestReference?.patchIdentity==prepared.patchIdentity {
                    self.preparedReference=prepared
                }
                self.prepareReferenceIfNeeded()
            }
        }
    }
    static func process(_ input: Input,safetyOnly:Bool=false,safety:((CameraSafety)->Void)?=nil) -> Output {
        processed(input,safetyOnly:safetyOnly,scope:nil,safety:safety).output
    }
    private static func processed(_ input:Input,safetyOnly:Bool=false,scope:String?,reusable:RawDetectorEntry?=nil,prepared:GrayFrame?=nil,
                                  handPose detectHandPose: @escaping (CGImage, BoardCalibration) -> HandMotionPose? = BoardHandDetector.pose,
                                  poseSlot:DispatchSemaphore?=nil,imagePose:ImagePose?=nil,supplementalDeadline:Double?=nil,
                                  history:((HandOutlineTracker,EstablishedStoneTracker)->Void)?=nil,
                                  safety:((CameraSafety)->Void)?=nil)->Processed {
        var cacheOutcome=scope == nil ? "disabled" : (reusable == nil ? "miss":"key_miss")
        var reusedEntry:RawDetectorEntry?
        var newEntry:RawDetectorEntry?
        let target = input.target
        let calibration = input.calibration
        let threshold = input.threshold
        let reference = input.reference
        let referenceCalibration = input.referenceCalibration
        let straighten = input.straighten
        let longAxisRows = input.longAxisRows
        let checkStoneAspect = input.checkStoneAspect
        let previousStoneCount = input.previousStoneCount
        let pendingAxis = input.pendingAxis
        let trackingAnchor = input.trackingAnchor
        let alignmentExpected = input.alignmentExpected
        let checkAlignment = input.checkAlignment
        let trackingState = input.trackingState
        let trackingExpected = input.trackingExpected
        let trackingContext = input.trackingContext
        let trackingManualPoints = input.trackingManualPoints
        let trackingFresh = input.trackingFresh
        let trackingTime = input.trackingTime
        let timing=CameraStageTiming.start("camera_analysis_stages",capturedAt:input.originalCaptureUptime,fields:input.traceFields)
        let inspection=safetyOnly ? input.inspection:nil
        let direct=inspection?.scene?.supportsDirect==true && scope != nil && reusable==nil &&
            prepared==nil && input.printedGridCheck.allowsStationaryComparison ? StationaryPixels(target):nil
        let frame=direct==nil ? (reusable?.frame ?? prepared ?? GrayFrame(image:target,retainCameraSource:safetyOnly)):nil
        let samples:BoardPatchSource? = direct ?? (frame as BoardPatchSource?)
        timing?.mark(direct==nil ? "gray":"directBGRA")
        let exposureFailure=samples.map {LightingCompensation.exposureFailure(frame:$0,calibration:calibration)} ?? false
        timing?.mark("exposure")
        var alignmentReport:[String:Any]=["outcome":checkAlignment ? "unavailable":"tracking disabled"]
        // Verified holds stay in the original camera coordinates. Geometry
        // must be observed again below. Never re-fit a changed scene to itself.
        let aligned:BoardCalibration? = exposureFailure ? nil : inspection != nil
            ? inspection?.scene?.grid : checkAlignment
            ? frame.flatMap { frame in trackingAnchor.flatMap { AutoGridDetector.track(frame:frame,from:calibration,anchor:$0,expected:alignmentExpected,report:{alignmentReport=$0}) } } : calibration
        if checkAlignment,aligned==nil,alignmentReport["rejectionReason"]==nil {
            alignmentReport["rejectionReason"]=frame==nil ? "camera frame decoding failed":"tracking anchor unavailable"
        }
        timing?.mark("alignment")
        // Both operations use only this capture and its checked calibration.
        // Overlap Vision with stone detection on the serial direct lane. Join
        // before history, movement or publication, including a nil pose.
        let concurrentPose=safetyOnly && input.checkHands && scope != nil
        var pose:HandMotionPose?
        func measuredPose() -> HandMotionPose? {
            let start=ProcessInfo.processInfo.systemUptime
            let value=detectHandPose(target,aligned ?? calibration)
            if CameraStageTiming.enabled {
                let end=ProcessInfo.processInfo.systemUptime
                PhysicalLatencyTrace.shared?.record("camera_pose_analysis",fields:input.traceFields.merging(
                    ["route":safetyOnly ? "direct":"full",
                     "outcome":value == nil ? AnalysisUnavailable.poseFailed.rawValue:"completed"],uniquingKeysWith:{$1}),
                    metrics:["startUptime":start,"durationSeconds":end-start])
            }
            return value
        }
        // Pose may finish while the fixed scene is measured. Never wait
        // beyond the original exposure deadline or the optional worker budget.
        let early=concurrentPose ? input.earlyPose:nil
        let currentTime=ProcessInfo.processInfo.systemUptime
        var poseLimit=inspection==nil ? Self.poseBudget:0.065
        if inspection?.scene != nil,let f=input.stationaryHandCapture {
            poseLimit=early == nil ? Self.poseWindow(now:currentTime,wall:PhysicalBridgeClock.now(),
                frame:f,prior:input.priorForScheduling) : Self.fixedPoseBudget
        }
        let end=min(supplementalDeadline ?? .infinity,trackingTime+Self.directLifetime)-0.004
        let finish=imagePose?.deadline ?? min(currentTime+poseLimit,early?.deadline ?? .infinity)
        let poseBudget=max(0,min(end,finish)-currentTime)
        let poseDeadline=DispatchTime.now()+poseBudget
        let poseWork:PoseWork<HandMotionPose>?
        if concurrentPose,early==nil,imagePose==nil,let poseSlot,poseSlot.wait(timeout:.now()) == .success {
            poseWork=PoseWork(slot:poseSlot,fields:input.traceFields,route:"parallel",launch:currentTime) {
                detectHandPose(target,aligned ?? calibration)
            }
        } else {poseWork=nil}
        var poseUnavailable:AnalysisUnavailable?
        var completedPose:HandMotionPose?
        func joinPose() -> HandMotionPose? {
            if let completedPose {return completedPose}
            if let early {
                return early.read(input,aligned:aligned,scope:scope,until:poseDeadline,validBefore:end,unavailable:&poseUnavailable)
            }
            if let imagePose {
                return imagePose.read(target,capture:trackingTime,calibration:aligned ?? calibration,
                    until:poseDeadline,validBefore:end,unavailable:&poseUnavailable)
            }
            guard let poseWork else {poseUnavailable = .poseSlotBusy;return nil}
            guard let (result,_)=poseWork.collect(until:poseDeadline,validBefore:end,
                unavailable:&poseUnavailable) else {return nil}
            if result==nil {poseUnavailable = .poseFailed}
            return result
        }
        // Only direct, fresh camera input may take this route. Never reuse
        // a prior verdict, a dot crop or an occupancy label for clearance.
        // Keep pose work in parallel with lighting and outline sampling.
        var noCrossing=false
        var heartbeatSample:HandOutlineFrame?
        var heartbeatDetail=concurrentPose ? "prerequisite" : "not_requested"
        if concurrentPose,inspection != nil {
            if inspection?.scene==nil {heartbeatDetail="reference_pending"}
            else if !trackingFresh || !checkAlignment {heartbeatDetail="tracking_unavailable"}
            else if exposureFailure {heartbeatDetail="exposure_failure"}
            else if input.originalCaptureUptime != trackingTime || input.handTimestampSource != "cameraPresentation" {
                heartbeatDetail="capture_identity"
            } else if input.perimeter.failure != nil || input.perimeter.boundary==nil {heartbeatDetail="perimeter_unavailable"}
            else if reference==nil || referenceCalibration==nil {heartbeatDetail="calibration_unavailable"}
        }
        var joinedPose=false
        var outlineReason="state"
        var detailReason=""
        var checkedComponents=[[Int]]()
        var entryMetrics=[String:Double]()
        var recheckedPreviousClearCapture:Double?
        func withinTextureRecheckBudget(_ previousClearCapture:Double)->Bool {
            let now=ProcessInfo.processInfo.systemUptime
            guard let captured=input.stationaryHandCapture,captured.capturedAtUptime==trackingTime,
                  now>=previousClearCapture,now-previousClearCapture<Self.directLifetime,
                  DispatchTime.now()<poseDeadline else {return false}
            return captured.freshPresentation(now:now,wall:PhysicalBridgeClock.now())
        }
        var stationaryAnchorCheck:EstablishedStoneTracker.StationaryAnchorCheck?
        var disputedFit=false
        let prior=input.priorStationaryAnchorCheck
        let capture=input.stationaryHandCapture
        // Stationary cues have their own verified optical reference. Supplemental
        // jobs never consume or extend the primary's single shortage allowance.
        let primary=concurrentPose && inspection==nil && !input.stationaryPlacement &&
            supplementalDeadline==nil && capture?.capturedAtUptime==trackingTime && calibration.size==19
        func recentStrongCheck()->Bool {
            guard primary,let capture,let prior else {return false}
            return prior.recent(before:capture,now:ProcessInfo.processInfo.systemUptime,
                                wall:PhysicalBridgeClock.now())
        }
        var appearance:StationaryScene.Reading?
        func stableScene(_ samples:BoardPatchSource,_ aligned:BoardCalibration,
                         _ reference:GrayFrame,_ referenceCalibration:BoardCalibration)->Bool {
            if let inspection {
                guard let fixed=inspection.scene else {heartbeatDetail="reference_pending";return false}
                guard trackingManualPoints.isEmpty else {heartbeatDetail="manual_points";return false}
                guard input.printedGridCheck.allowsStationaryComparison else {
                    heartbeatDetail="unexpected_optional_grid";return false
                }
                let reading:StationaryScene.Reading?
                if let direct {reading=fixed.inspect(direct,boundary:input.perimeter.boundary,
                    heldCapture:safetyOnly && (input.stationaryPlacement || supplementalDeadline != nil) ? input.stationaryHandCapture?.capturedAtUptime:nil)}
                else {reading=frame.flatMap {fixed.inspect($0)}}
                guard let verdict=reading else {
                    heartbeatDetail=direct==nil ? "gray_comparison_unavailable":"direct_comparison_unavailable"
                    return false
                }
                // Same image and analysis invocation only. Collect before
                // diagnostics, lighting and outline work consume the join
                // reserve. Lighting, outline and the independent deadline
                // for publishing a clear verdict still apply.
                if verdict.stable || verdict.reviewAppearance,supplementalDeadline != nil,let early {
                    completedPose=early.completed(input,aligned:aligned,scope:scope,validBefore:end)
                }
                heartbeatDetail=verdict.reason
                if let d=verdict.directScore,let e=d.edges,let region=d.reviewed {
                    PhysicalLatencyTrace.shared?.record("camera_board_edges",
                        fields:input.traceFields.merging(["reason":e.reason,"anchor":String(fixed.frameID)],
                            uniquingKeysWith:{$1}),
                        metrics:["reference":Double(e.reference),"lost":Double(e.lost),"added":Double(e.added),
                            "regionPixels":Double(e.regionPixels),"supportedBands":Double(e.supportedBands),
                            "variationTiles":Double(e.variationTiles),"connectedPixels":Double(e.connectedPixels),"connectedSpanCells":e.connectedSpan,"contrastWindows":Double(e.contrastWindows),"rimSpans":Double(e.rimSpans),
                            "marginReviews":Double(e.marginReviews),"unresolvedTile":Double(e.unresolvedTile ?? -1),"alignedRimWindows":Double(e.alignedRimWindows),"peakLossPercent":Double(e.maxLoss),"peakAddedPercent":Double(e.maxAddition),
                            "x":Double(region.x),"y":Double(region.y),"mean":region.mean])
                }
                if !verdict.stable || verdict.directScore?.outside != nil || verdict.directScore?.perimeter != nil || CameraStageTiming.enabled {
                    PhysicalLatencyTrace.shared?.record("camera_stationary_scene",
                        fields:input.traceFields.merging(["reason":verdict.reason,"anchor":String(fixed.frameID),
                            "pixels":direct==nil ? "rendered":"directBGRA"],
                            uniquingKeysWith:{$1}),
                        metrics:verdict.traceMetrics)
                }
                if !verdict.stable {
                    // The one-shot incident belongs to the final refusal.
                    // A review later cleared by Vision must not consume it.
                    if !(safetyOnly && verdict.reviewAppearance && fixed.sequence != nil),
                       let capture,let direct,let boundary=input.perimeter.boundary {
                        fixed.recordIncident(verdict,direct,capture:capture,boundary:boundary)
                    }
                    // Keep the hand assessment independent of appearance.
                    // A dispute cannot admit this exposure on its own.
                    guard safetyOnly,verdict.reviewAppearance,fixed.sequence != nil else {return false}
                    appearance=verdict
                }
                guard BoardDetector.stableReferenceLight(frame:samples,reference:reference,
                    calibration:aligned,referenceCalibration:referenceCalibration) else {
                    heartbeatDetail="lighting";return false
                }
                return true
            }
            guard let frame else {return false}
            heartbeatDetail="lighting"
            return BoardDetector.stableReferenceLight(frame:frame,reference:reference,calibration:aligned,
               referenceCalibration:referenceCalibration,checkAnchors:{ correction,shift in
                   if !trackingState.needsSafetyFits(at:trackingTime) {
                       if primary && prior?.check.isolated==true {
                           disputedFit=true;heartbeatDetail="strong_confirmation_missing";return false
                       }
                       heartbeatDetail="no_active_anchors";return true
                   }
                   heartbeatDetail="manual_points"
                   guard trackingManualPoints.isEmpty else {return false}
                   stationaryAnchorCheck=trackingState.stationaryAnchors(
                       frame:frame,reference:reference,grid:aligned,refGrid:referenceCalibration,
                       expected:trackingExpected,context:trackingContext,at:trackingTime,
                       correction:correction,shift:shift,after:prior?.check,
                       allowIsolated:{ _ in
                           guard recentStrongCheck(),let fixed=prior?.scene else {return false}
                           guard let verdict=fixed.inspect(frame),verdict.stable else {
                               heartbeatDetail="landmark_scene_changed";return false
                           }
                           return true
                       },
                       fitRejected:{disputedFit=true},diagnostic:{ heartbeatDetail=$0 })
                   if primary && stationaryAnchorCheck==nil {disputedFit=true}
                   return stationaryAnchorCheck != nil
               })
        }
        if concurrentPose,heartbeatEnabled,trackingFresh,checkAlignment,!exposureFailure,
           input.originalCaptureUptime==trackingTime,input.handTimestampSource=="cameraPresentation",
           input.perimeter.failure==nil,let boundary=input.perimeter.boundary,
           let samples,let aligned,let reference,let referenceCalibration,
           stableScene(samples,aligned,reference,referenceCalibration) {
            let sample=HandOutlineSampling.sample(samples,calibration:aligned,boundary:boundary)
            var previousClearCapture:Double?
            let recheck:HandOutlineTracker.TextureRecheck?=inspection.map { _ in
                .init(capturedAt:trackingTime,pose:{
                    pose=joinPose();joinedPose=true
                    return pose
                },withinBudget:{ previous in
                    previousClearCapture=previous
                    return withinTextureRecheckBudget(previous)
                },detail:{ indices in
                    guard let direct,let scene=inspection?.scene else {return false}
                    if let reason=scene.checkOutline(direct,frame:sample,indices:indices) {
                        detailReason=reason
                        return false
                    }
                    checkedComponents.append(indices)
                    return true
                },darkDetail:{ indices in
                    guard let direct,let scene=inspection?.scene else {return false}
                    if let reason=scene.checkOutline(direct,frame:sample,indices:indices,darkEdge:true) {
                        detailReason="dark_"+reason
                        return false
                    }
                    return true
                },report:{outlineReason=$0},inspectEntry:{ groups in
                    guard let direct,let scene=inspection?.scene,
                          let evidence=scene.entryEvidence(direct,boundary:boundary) else {
                        detailReason="entry_unavailable";return false
                    }
                    detailReason="entry_"+evidence.reason
                    entryMetrics=["entryBreaks":Double(evidence.breaks),"entryRegions":Double(evidence.regions),
                        "entryPixels":Double(evidence.area),"entryEdges":Double(evidence.edges),
                        "entryLost":Double(evidence.lost),"entryPeakLoss":Double(evidence.peakLoss),
                        "entryReference":Double(scene.frameID)]
                    guard evidence.clear else {return false}
                    checkedComponents=groups
                    return true
                })
            }
            switch input.handTracking.assessStoneMasks(sample,recheck:recheck) {
            case .unnecessary:
                noCrossing=true
                heartbeatSample=sample
            case .verifiedTexture:
                recheckedPreviousClearCapture=previousClearCapture
                heartbeatDetail=checkedComponents.isEmpty ? "outline_texture_verified":"outline_detail_verified"
                heartbeatSample=sample
            case .required:
                // A reliable hand on the wood is already an obstruction.
                // The outline tracker consults fitted stone masks only for
                // a clear pose. Keep tracking this hand in the original pixels
                // and run the full detector again on any possible withdrawal.
                if !joinedPose {pose=joinPose();joinedPose=true}
                // Without a pose no stone fit can establish clearance.
                // An unavailable pose interrupts exit confirmation. A
                // possible withdrawal with a clear pose still needs the fit.
                if pose == nil || pose?.obstructed(size:calibration.size,boundary:boundary)==true {
                    heartbeatSample=sample
                }
            }
        }
        let heartbeat=heartbeatSample != nil
        if !heartbeat && joinedPose {heartbeatDetail="outline_requires_masks"}
        if joinedPose && (!heartbeat || !checkedComponents.isEmpty) {
            PhysicalLatencyTrace.shared?.record("camera_outline_assessment",
                fields:input.traceFields.merging(["reason":heartbeat ? heartbeatDetail:outlineReason,
                    "detail":detailReason],uniquingKeysWith:{$1}),
                metrics:entryMetrics.merging(["componentsPassed":Double(checkedComponents.count)],uniquingKeysWith:{$1}))
        }
        // Log before full detection so the cause survives a later pixel timeout.
        if concurrentPose,CameraStageTiming.enabled {
            PhysicalLatencyTrace.shared?.record("camera_direct_route",
                fields:input.traceFields.merging(["reason":heartbeatDetail,"lightweight":String(heartbeat)],uniquingKeysWith:{$1}),
                metrics:[:])
        }
        // A disputed stationary fit has no clearance. Leave the expensive retry
        // to normal full recognition, keeping the next direct exposure available.
        let refuseFit=safetyOnly && !heartbeat &&
            (inspection != nil || ((input.stationaryPlacement || primary) && disputedFit))
        var result:BoardObservation? = heartbeat || supplementalDeadline != nil || refuseFit ? nil : exposureFailure
            ? BoardObservation(readings:(0..<calibration.size*calibration.size).map {
                .init(row:$0/calibration.size,col:$0%calibration.size,occupancy:.uncertain,confidence:0,delta:0)
            },size:calibration.size,notice:"The board is too dark or overexposed to read.",lightingBlocked:true)
            : aligned.flatMap { current in
            frame.flatMap { frame -> BoardObservation? in
                guard let scope,let capturedAt=input.originalCaptureUptime,capturedAt.isFinite else {
                    if let reference {
                        return BoardDetector.detect(frame:frame,reference:reference,calibration:current,
                            threshold:threshold,referenceCalibration:referenceCalibration,capturedAt:input.originalCaptureUptime)
                    }
                    return BoardAppearanceDetector.detect(frame:frame,calibration:current,threshold:threshold)
                }
                let mode:RawDetectorMode=reference == nil ? .appearance:.reference(adaptLighting:true)
                let key=RawDetectorKey(image:target,scope:scope,capturedAt:capturedAt,calibration:current,
                    thresholdBits:threshold.bitPattern,referenceIdentity:reference?.patchIdentity,
                    referenceCalibration:referenceCalibration,preparedReferenceBytes:reference?.preparedPatchBytes ?? 0,
                    mode:mode)
                if let reusable,reusable.key.matches(key) {
                    cacheOutcome="hit";reusedEntry=reusable;return reusable.observation
                }
                if reusable != nil {cacheOutcome="key_miss"}
                let raw:BoardObservation?
                if let reference {
                    raw=BoardDetector.detect(frame:frame,reference:reference,calibration:current,
                        threshold:threshold,referenceCalibration:referenceCalibration,adaptLighting:true,capturedAt:capturedAt)
                } else {
                    raw=BoardAppearanceDetector.detect(frame:frame,calibration:current,threshold:threshold)
                }
                if safetyOnly,let raw {newEntry=RawDetectorEntry(key:key,frame:frame,observation:raw)}
                return raw
            }
        }
        timing?.mark(heartbeat ? "heartbeat":"detect")
        // Fast evidence never enters the occupancy cache or game tracker.
        if heartbeat {cacheOutcome="heartbeat"}
        let rawResult=result
        let lightingBlocked:Bool? = heartbeat ? false : rawResult?.lightingBlocked
        // Overlap independent strip work with outstanding Vision. Waiting
        // until the final 10 ms makes strip completion depend on a timer wakeup.
        // Join the actual pose below with the unchanged absolute deadline.
        func intactStrip()->Bool {
            guard let scene=inspection?.scene,let direct,let boundary=input.perimeter.boundary else {return false}
            return scene.intactForVisionWait(direct,boundary:boundary)
        }
        var stripReady:Bool?
        if supplementalDeadline != nil,!joinedPose,input.visionAnchor != nil,
           noCrossing,heartbeatDetail=="stationary_scene",let early,
           early.stillRunning(at:.now()) {
            stripReady=intactStrip()
        }
        if concurrentPose {if !joinedPose {pose=joinPose()}}
        else if input.checkHands {pose=measuredPose()}
        let handPose=pose
        timing?.mark("pose")
        var handTracking=input.handTracking
        let handOutline:HandOutlineTracker.Result?
        if input.checkHands,let failure=input.perimeter.failure {
            handTracking.reset();handOutline = .init(obstructed:nil,reason:failure)
        } else if concurrentPose,handPose==nil {
            handOutline=handTracking.interruptWithdrawal()
        } else if input.checkHands,input.trackingFresh,let samples,!exposureFailure,
           supplementalDeadline == nil || heartbeat,
           aligned != nil || BoardAlignmentGate.likelyObstruction(alignmentReport) {
            let emptyReference:HandOutlineTracker.EmptyReference?
            if aligned != nil,lightingBlocked==false,input.originalCaptureUptime==trackingTime,
               input.handTimestampSource=="cameraPresentation",let reference,let grid=referenceCalibration,
               grid.size==calibration.size,reference.width==samples.width,reference.height==samples.height {
                emptyReference=HandOutlineSampling.emptyReference(reference,grid:grid)
            } else {emptyReference=nil}
            let observed=handTracking.observe(heartbeatSample ?? HandOutlineSampling.sample(samples,calibration:aligned ?? calibration,observation:rawResult,boundary:input.perimeter.boundary),
                pose:handPose,at:trackingTime,source:input.handTimestampSource,emptyReference:emptyReference,
                requireResolvedPose:scope != nil,
                verifiedDetail:recheckedPreviousClearCapture == nil ? []:checkedComponents)
            if input.adaptiveDeparture,let b=input.perimeter.boundary {
                handOutline=handTracking.reviewDeparture(observed,previous:input.handTracking,pose:handPose,time:trackingTime,
                    scope:trackingContext,boundary:b) {
                    guard let grid=aligned else{return nil}
                    if let direct {return direct.departureStrip(grid,b)}
                    guard let frame else{return nil}
                    return frame.withCameraColor { data in
                        HandOutlineSampling.departureStrip(data,width:frame.width,height:frame.height,calibration:grid,boundary:b)
                    } ?? nil
                }
            } else {handTracking.departureReview=DepartureReview();handOutline=observed}
        } else {handTracking.reset();handOutline=nil}
        let handObstructed=handOutline != nil ? handOutline!.obstructed:handPose?.obstructed(size:calibration.size,boundary:input.perimeter.boundary)
        timing?.mark("outline")
        var emptyLighting=input.emptyLighting
        if let raw=result,let frame,let aligned {
            result=emptyLighting.observe(raw,frame:frame,calibration:aligned,expected:trackingExpected,
                context:input.lightingContext ?? trackingContext,now:trackingTime,
                valid:trackingFresh && handObstructed != true && trackingManualPoints.isEmpty,
                appearanceThreshold:threshold)
        } else {emptyLighting.suspend()}
        timing?.mark("lighting")
        // Retain only the movement streak across worker frames. The anchor is
        // the Main owner's dark-approved tracker snapshot; safety pixels never
        // train the game tracker or become recognition/placement evidence.
        var movement=input.safetyMovement ?? trackingState
        let movementHazard:Bool
        if heartbeat {
            movement.observeWithoutSafetyFits(context:trackingContext,now:trackingTime)
            movementHazard=false
        } else if scope != nil,input.checkAlignment,var raw=result {
            raw.manualPoints.formUnion(trackingManualPoints)
            movementHazard=movement.observeSafetyMovement(raw,anchor:trackingState,
                expected:trackingExpected,context:trackingContext,now:trackingTime,
                valid:trackingFresh && aligned != nil && handObstructed == false)
        } else {movement.reset();movementHazard=false}
        var tracker=trackingState
        let trackedObservation:BoardObservation?
        if !safetyOnly,var raw=result {
            raw.manualPoints.formUnion(trackingManualPoints)
            trackedObservation=tracker.observe(raw,expected:trackingExpected,context:trackingContext,
                now:trackingTime,valid:trackingFresh && aligned != nil)
        } else {if !safetyOnly {tracker.reset()};trackedObservation=nil}
        let trackingResult=tracker
        timing?.mark("tracking")
        let possibleBoardShift = input.checkAlignment && (movementHazard || trackingResult.report.possibleBoardShift)
        // The fast path has already checked current alignment and lighting.
        // A missing pose still supplies no hand verdict. Only an independently
        // quiet, established outline qualifies it as a pose-only interruption.
        let quietOutlineForPoseWait = supplementalDeadline==nil && poseUnavailable != nil && handObstructed == nil &&
            !possibleBoardShift && input.printedGridCheck != .required &&
            heartbeatSample.map {
                input.handTracking.quietForPoseWait($0,at:trackingTime,source:input.handTimestampSource)
            } == true
        let quietStationarySurface = safetyOnly && (input.stationaryPlacement || supplementalDeadline != nil) && heartbeat &&
            heartbeatDetail=="stationary_scene" &&
            inspection?.scene?.sequence != nil && noCrossing && !possibleBoardShift &&
            !input.handTracking.departureReview.pending && !input.handTracking.checkpoint.active &&
            input.handTracking.checkpoint.background != nil && handPose==nil && handObstructed==nil &&
            (poseUnavailable == .poseTimeout || poseUnavailable == .poseSlotBusy) &&
            (stripReady ?? intactStrip())
        let waitPrior:PhysicalLaserFrameBroker.Frame? = {
            guard poseUnavailable == .poseTimeout || poseUnavailable == .poseSlotBusy,
                  handPose==nil,handObstructed==nil,noCrossing,!possibleBoardShift,
                  heartbeatDetail=="stationary_scene",let scene=inspection?.scene,scene.sequence != nil,
                  let prior=input.visionAnchor,let capture,
                  !input.handTracking.departureReview.pending,
                  !input.handTracking.checkpoint.active,input.handTracking.checkpoint.background != nil,
                  input.handTracking.checkpoint.temporal?.lastTime==prior.capturedAtUptime,
                  PhysicalLaserFrameBroker.VisionWait.fresh(prior,capture,now:ProcessInfo.processInfo.systemUptime,
                      wall:PhysicalBridgeClock.now()),
                  stripReady ?? intactStrip() else {return nil}
            return prior
        }()
        var printedGrid: PrintedGridJunctions.Result?
        var printedGridChecked = false
        if input.printedGridCheck != .disabled {
            // The retained calibration and reference keep their photometric
            // correspondence. Only the broker gets a same-frame printed fit.
            if let aligned, input.checkAlignment, input.trackingFresh,
               input.originalCaptureUptime != nil, input.handTimestampSource == "cameraPresentation",
               handObstructed == false, !exposureFailure, lightingBlocked == false, !possibleBoardShift,
               let frame=frame ?? (direct != nil ? GrayFrame(image:target,retainCameraSource:false) : nil) {
                printedGridChecked = true
                printedGrid = PrintedGridJunctions.refine(frame: frame, prior: aligned, expected: alignmentExpected)
            }
            if let inspection,let trace=PhysicalLatencyTrace.shared {
                trace.record("stationary_grid",fields:input.traceFields.merging([
                    "required":String(input.printedGridCheck == .required),
                    "scene":inspection.scene.map { String($0.frameID) } ?? "absent",
                    "cameraCheck":heartbeatDetail,
                    "fit":printedGrid != nil ? "verified":printedGridChecked ? "failed":"withheld",
                    "pose":poseUnavailable?.rawValue ?? "available",
                    "hand":handObstructed.map { String($0) } ?? "unknown",
                    "shift":String(possibleBoardShift)],uniquingKeysWith:{$1}),
                    metrics:["matches":Double(printedGrid?.matched ?? 0)])
            }
            var printedReport: [String: Any] = ["required": input.printedGridCheck == .required]
            if let printedGrid {
                printedReport["status"] = "verified"
                printedReport["matchedJunctions"] = printedGrid.matched
                printedReport["heldOutP90Pixels"] = printedGrid.heldOutError
            } else {
                printedReport["status"] = printedGridChecked ? "not verified" : "waiting for a clear aligned frame"
            }
            alignmentReport["printedGrid"] = printedReport
            timing?.mark("printedGrid")
        }
        // Publish this frame's required safety results before presentation.
        // Game recognition keeps its own Main-approved tracking snapshot.
        let expiredRecheck=recheckedPreviousClearCapture.map { !withinTextureRecheckBudget($0) } == true
        var unresolvedAppearance=false,appearanceOnly=false
        var darkProposal:DarkProposal?
        if let appearance {
            unresolvedAppearance=true
            if heartbeat,!expiredRecheck,!possibleBoardShift,poseUnavailable==nil,
               lightingBlocked==false,let direct,let scene=inspection?.scene,
               let boundary=input.perimeter.boundary,let edges=appearance.directScore?.edges,
               edges.reason=="exterior_review" || edges.reason=="variation_review" || edges.reason=="sparse",
               handOutline?.buildingReference != true,!input.handTracking.departureReview.pending,
               // A hand at the bowl is visible to Vision. For an already
               // registered cue, use the same physical wood boundary as the
               // outline tracker. A missing or incomplete pose cannot pass.
               let pose=handPose,pose.reliable,handOutline?.obstructed==false,
               pose.hands.isEmpty || (appearance.directScore?.woodSamples != nil && edges.reference>=40 &&
                  pose.obstructed(size:calibration.size,boundary:boundary)==false) {
                if handObstructed==false,edges.reference>=40,appearance.directScore?.woodSamples != nil {
                    let decision=scene.stationaryVariation(appearance,direct,boundary:boundary)
                    PhysicalLatencyTrace.shared?.record("stationary_variation_review",fields:input.traceFields.merging(
                        ["outcome":decision,"original":edges.reason,"handsOutsideWood":String(pose.hands.count)],uniquingKeysWith:{$1}),metrics:[:])
                    unresolvedAppearance = decision != "structure_intact" && decision != "no_crossing"
                } else if let entry=scene.entryEvidence(direct,boundary:boundary),entry.clear,intactStrip() {
                    // Unregistered observations retain the prior policy.
                    unresolvedAppearance = edges.reason=="sparse"
                    appearanceOnly = unresolvedAppearance && supplementalDeadline==nil && edges.reference>=40
                }
            }
            if let edges=appearance.directScore?.edges,
               unresolvedAppearance || handObstructed==true,
               input.stationaryPlacement || supplementalDeadline != nil,
               let scene=inspection?.scene,let sequence=scene.sequence,let capture,
               capture.streamEpoch==scene.epoch,capture.frameID>scene.frameID,
               capture.capturedAtUptime>scene.captured {
                var finding=unresolvedAppearance ? "independent_check_failed":"no_structural_change"
                var reach:HandMotionPose?
                if heartbeat,!expiredRecheck,!refuseFit,!exposureFailure,!possibleBoardShift,
                   (edges.reason=="contour" || edges.reason=="loss"),poseUnavailable==nil,lightingBlocked==false,handObstructed==false,
                   handOutline?.obstructed==false,handOutline?.buildingReference != true,
                   !input.handTracking.departureReview.pending,let pose=handPose,pose.reliable,
                   let boundary=input.perimeter.boundary,let direct,
                   pose.hands.isEmpty || pose.obstructed(size:calibration.size,boundary:boundary)==false {
                    if edges.reason=="contour" {
                        finding=scene.contourEvidence(appearance,direct,boundary:boundary)
                    }
                    if finding != "no_structural_change",let target=input.stationaryTarget,
                       target.source=="ai",target.purpose==nil,target.size==calibration.size {
                        finding=scene.remoteEdgeEvidence(appearance,direct,boundary:boundary,target:target)
                    }
                    unresolvedAppearance = finding != "no_structural_change" && finding != "remote_structure_intact"
                }
                // A located hand can account for an occlusion well away
                // from the dot. Preserve obstruction and the raw alarm.
                // The command reviewer still needs a same-exposure dot
                // measurement and a bound on the entire projected hand.
                if heartbeat,!expiredRecheck,!refuseFit,!exposureFailure,!possibleBoardShift,
                   poseUnavailable==nil,lightingBlocked==false,handObstructed==true,
                   handOutline?.buildingReference != true,let pose=handPose,
                   let boundary=input.perimeter.boundary,pose.hands.count==1,
                   pose.obstructed(size:calibration.size,boundary:boundary)==true,
                   appearance.directScore?.woodSamples != nil,edges.reference>=40,
                   (edges.contourSearch?.prior ?? edges.reason) != "rim" {
                    reach=pose
                    finding="measured_reach_required"
                    unresolvedAppearance=false
                }
                darkProposal = .init(sequence:sequence,frame:capture,cause:edges.reason,
                    finding:reach != nil ? .measuredReachRequired:
                        (unresolvedAppearance ? .unresolved:finding=="remote_structure_intact" ? .remoteStructureIntact:.noStructuralChange),
                    pose:reach,target:input.stationaryTarget)
                PhysicalLatencyTrace.shared?.record("stationary_dark_proposal",fields:input.traceFields.merging(
                    ["finding":finding,"sequence":String(sequence)],uniquingKeysWith:{$1}),metrics:[:])
            }
            let verified=darkProposal?.pose != nil ? "obstructed_reach":appearance.directScore?.edges?.reason=="exterior_review"
                ? "exterior_verified":"variation_verified"
            heartbeatDetail=unresolvedAppearance ? "scene_change":verified
            if unresolvedAppearance || darkProposal?.finding == .remoteStructureIntact,
               let fixed=inspection?.scene,let capture,
               let direct,let boundary=input.perimeter.boundary {
                fixed.recordIncident(appearance,direct,capture:capture,boundary:boundary)
            }
        }
        if !expiredRecheck && (!unresolvedAppearance || handObstructed==true) {history?(handTracking,movement)}
        let isolated=stationaryAnchorCheck?.isolated==true
        // A reduced landmark count is geometry evidence only. A positive
        // hand still vetoes immediately and an unavailable pose stays unknown.
        let lostContinuity=isolated && (!heartbeat || !recentStrongCheck() ||
            handPose?.reliable != true || handObstructed != false || possibleBoardShift)
        if refuseFit || expiredRecheck || lostContinuity || unresolvedAppearance {
            if expiredRecheck {heartbeatDetail="outline_texture_recheck_expired"}
            if let capture,let sequence=inspection?.scene?.sequence {
                darkProposal = .init(sequence:sequence,frame:capture,
                    cause:darkProposal?.cause ?? heartbeatDetail,finding:.unresolved,target:input.stationaryTarget)
            }
            safety?(.init(aligned:nil,handObstructed:handObstructed==true ? true:nil,
                exposureFailure:exposureFailure,lightingBlocked:nil,alignmentRejection:"unresolved_stationary_fit",
                possibleBoardShift:possibleBoardShift,heartbeatDetail:heartbeatDetail,
                poseUnavailable:poseUnavailable,appearanceOnly:appearanceOnly && !lostContinuity,handReason:inspection==nil ? "Unresolved stationary landmarks":"Stationary scene withheld: "+heartbeatDetail,
                detectedHands:handPose?.hands.count,poseReliable:handPose?.reliable,
                usedDirectSamples:direct != nil,darkProposal:darkProposal))
        } else {
            safety?(.init(aligned:aligned,handObstructed:handObstructed,
                          exposureFailure:exposureFailure,lightingBlocked:lightingBlocked,
                          alignmentOutcome:alignmentReport["outcome"] as? String,
                          alignmentRejection:alignmentReport["rejectionReason"] as? String,
                          possibleBoardShift:possibleBoardShift,printedGrid:printedGrid?.calibration,
                          requiresPrintedGrid:input.printedGridCheck == .required,
                          lightweightHeartbeat:heartbeat,heartbeatDetail:heartbeatDetail,
                          poseUnavailable:poseUnavailable,quietStationarySurface:quietStationarySurface,quietOutlineForPoseWait:quietOutlineForPoseWait,visionWaitPrior:waitPrior,
                          buildingReference:handOutline?.buildingReference==true,
                          handExit:handOutline?.estimate,handReason:handOutline?.reason,
                          handEdge:handOutline?.edge,handDepth:handOutline?.depth,
                          detectedHands:handPose?.hands.count,poseReliable:handPose?.reliable,
                          stationaryHandPose:handObstructed==true && poseUnavailable==nil ? handPose:nil,
                          usedDirectSamples:direct != nil,darkProposal:darkProposal))
        }
        timing?.mark("safetyDispatch");timing?.finish()
        // A pending safety job does no presentation work.
        if safetyOnly {
            var output=Output(handPose:handPose,handObstructed:unresolvedAppearance && handObstructed != true ? nil:handObstructed,handOutline:handOutline,
                handTracking:unresolvedAppearance && handObstructed != true ? input.handTracking:handTracking,frame:frame,exposureFailure:exposureFailure,
                alignmentReport:alignmentReport,aligned:aligned,result:result,trackedObservation:trackedObservation,
                trackingResult:trackingResult,stoneAspect:nil,applyAspect:false,geometry:nil,corrected:nil,
                emptyLighting:emptyLighting,rawResult:rawResult,preparedReferenceBytes:reference?.preparedPatchBytes ?? 0)
            output.safetyMovementDetected=input.checkAlignment && movementHazard
            output.printedGridChecked=printedGridChecked;output.printedGridReady=printedGrid != nil
            var anchorCheck:AnchorHistory?
            if heartbeat,!unresolvedAppearance,!lostContinuity,!expiredRecheck,handObstructed==false,lightingBlocked==false,
               !possibleBoardShift,(input.printedGridCheck != .required || printedGrid != nil),
               let check=stationaryAnchorCheck {
                var fixed:StationaryScene?
                if primary,handPose?.reliable==true,let capture,let frame,let aligned,
                   let reference,let referenceCalibration {
                    if let prior,prior.check.samePosition(trackingContext,trackingExpected,reference,referenceCalibration),
                       prior.capture?.streamEpoch==capture.streamEpoch {
                        fixed=prior.scene
                    }
                    if fixed==nil && !isolated && frame.width==1920 && frame.height==1080 {
                        fixed=StationaryScene(image:frame,grid:aligned,epoch:capture.streamEpoch,
                            frameID:capture.frameID,captured:trackingTime,revision:0,sequence:nil)
                    }
                }
                anchorCheck=AnchorHistory(check:check,scene:fixed,capture:capture)
            }
            return Processed(output:output,rawEntry:reusedEntry ?? newEntry,cacheOutcome:cacheOutcome,
                movementState:movement,stationaryAnchorCheck:anchorCheck)
        }
        let post=CameraStageTiming.start("camera_post_safety_stages",capturedAt:input.originalCaptureUptime,fields:input.traceFields)
        let stoneAspect:StoneAspectEstimator.Estimate?
        if checkStoneAspect,let frame,let aligned,let result,!result.lightingBlocked {
            stoneAspect=StoneAspectEstimator.estimate(frame:frame,calibration:aligned,readings:result.readings)
        } else { stoneAspect=nil }
        post?.mark("aspect")
        // Changing an established stone-based choice needs agreement on a second check.
        let applyAspect=stoneAspect.map { previousStoneCount==0 || $0.longAxisRows==longAxisRows || pendingAxis==$0.longAxisRows } ?? false
        let displayRows=applyAspect ? stoneAspect!.longAxisRows : longAxisRows
        // Presentation can keep the last established transform while alignment
        // is checked. This renders the CURRENT pixels; it does not authorize
        // recognition or recording from an unverified frame (both remain nil).
        let geometry = straighten ? BoardRectifiedGeometry(calibration:aligned ?? calibration,longAxisRows:displayRows) : nil
        let corrected = geometry.flatMap { BoardRectifier.render(target,geometry:$0) }
        post?.mark("rectify");post?.finish()
        var output=Output(handPose:handPose,handObstructed:handObstructed,handOutline:handOutline,handTracking:handTracking,frame: frame, exposureFailure: exposureFailure, alignmentReport: alignmentReport, aligned: aligned, result: result, trackedObservation: trackedObservation, trackingResult:trackingResult, stoneAspect:stoneAspect, applyAspect:applyAspect, geometry:geometry, corrected:corrected,emptyLighting:emptyLighting,rawResult:rawResult,preparedReferenceBytes:reference?.preparedPatchBytes ?? 0)
        // The full pass consumes the cache but never retains its previous entry
        // until the main-queue completion. Only a pending safety pass can seed it.
        output.safetyMovementDetected=input.checkAlignment && movementHazard
        output.printedGridChecked=printedGridChecked;output.printedGridReady=printedGrid != nil
        return Processed(output:output,rawEntry:nil,cacheOutcome:cacheOutcome,movementState:movement)
    }
}
