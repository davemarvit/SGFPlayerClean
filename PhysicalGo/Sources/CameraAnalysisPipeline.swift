import Foundation
import CoreGraphics

/// Processes immutable camera snapshots off the main thread. It has no game,
/// clock, persistence or UI dependencies. ExperimentModel checks its revision
/// before applying a result, so a stopped or reconfigured session stays isolated.
final class CameraAnalysisPipeline {
    enum PrintedGridCheck { case disabled, optional, required }

    private static let heartbeatEnabled = !UserDefaults.standard.bool(forKey:"DisableLightweightCameraHeartbeat")
    private let handPose: (CGImage, BoardCalibration) -> HandMotionPose?

    init(handPose: @escaping (CGImage, BoardCalibration) -> HandMotionPose? = BoardHandDetector.pose) {
        self.handPose = handPose
    }

    struct Input {
        var target: CGImage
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
        var originalCaptureUptime:Double?=nil
        var traceFields:[String:String]=[:]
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
        var handExit:ClockPressEstimate?
        var handReason:String?
        var handEdge:Int?
        var handDepth:Double?
        var detectedHands:Int?
        var poseReliable:Bool?

        var handTraceFields:[String:String] {
            ["lightweightHeartbeat":String(lightweightHeartbeat),
             "handReason":String((handReason ?? "unavailable").prefix(96)),
             "handEdge":handEdge.map {String($0)} ?? "none",
             "detectedHands":detectedHands.map {String($0)} ?? "unknown",
             "poseReliable":poseReliable.map {String($0)} ?? "unknown",
             "handDepth":handDepth.map {String($0)} ?? "none"]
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
    }
    private var rawDetectorEntry:RawDetectorEntry?
    private var rawDetectorCacheHits=0
    private var rawDetectorCacheMisses=0
    private var rawDetectorCacheKeyMisses=0
    // The direct lane owns history, the one-entry raw cache and reference
    // snapshots. Full recognition takes a snapshot here, then leaves the lane
    // before inspecting pixels. The direct lane never waits for full work.
    private let queue = DispatchQueue(label: "PhysicalGo.directSafety", qos: .userInitiated)
    private let fullQueue = DispatchQueue(label: "PhysicalGo.detection", qos: .userInitiated)
    private let preparationQueue = DispatchQueue(label:"PhysicalGo.referencePreparation",qos:.utility)
    // Accessed only on the direct lane. Keep one ready reference and at
    // most one preparation job; a replacement supersedes stale queued work.
    private var latestReference:GrayFrame?
    private var preparedReference:GrayFrame?
    private var preparationInFlight=false
    private struct PendingSafety {
        let input:Input
        let scope:String
        let submitted:Double
        let current:()->Bool
        let publish:(CameraSafety)->Void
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
                             publish:@escaping (CameraSafety)->Void) {
        let submitted=ProcessInfo.processInfo.systemUptime
        let job=PendingSafety(input:input,scope:scope,submitted:submitted,current:current,publish:publish)
        let generation=pendingSafety.generation
        guard pendingSafety.offer(job,generation:generation) else {
            // False means no new callback ownership, not necessarily rejection:
            // the latest payload normally replaces the already queued job.
            traceJob(input,route:"pending",outcome:"coalesced_or_generation_changed",submitted:submitted);return
        }
        traceJob(input,route:"pending",outcome:"queued",submitted:submitted)
        queue.async { [self] in
            guard let job=pendingSafety.take(generation:generation) else {
                traceJob(input,route:"pending",outcome:"empty_or_superseded",submitted:submitted)
                self.rawDetectorEntry=nil
                return
            }
            let submitted=job.submitted
            traceJob(job.input,route:"pending",outcome:"started",submitted:submitted)
            guard job.current(),let captured=job.input.originalCaptureUptime else {
                traceJob(job.input,route:"pending",outcome:"revoked_or_missing_capture",submitted:submitted)
                self.rawDetectorEntry=nil;return
            }
            let began=ProcessInfo.processInfo.systemUptime
            let age=began-captured
            guard age.isFinite,age>=0,age<=0.2 else {
                traceJob(job.input,route:"pending",outcome:"capture_age_rejected",submitted:submitted)
                self.rawDetectorEntry=nil;return
            }
            if let previous=handContinuation,previous.scope==job.scope,previous.capturedAt>=captured {
                traceJob(job.input,route:"pending",outcome:"already_analyzed",submitted:submitted)
                self.rawDetectorEntry=nil;return
            }
            var input=continuing(job.input,scope:job.scope)
            if let prepared=self.preparedReference,
               prepared.patchIdentity==input.reference?.patchIdentity {input.reference=prepared}
            let candidate=self.takeRawDetectorEntry(image:input.target,scope:job.scope,capturedAt:captured)
            let processed=Self.processed(input,safetyOnly:true,scope:job.scope,reusable:candidate,handPose:self.handPose,safety:{evidence in
                guard job.current() else {
                    self.traceJob(input,route:"pending",outcome:"revoked_before_publish",submitted:submitted);return
                }
                let ready=ProcessInfo.processInfo.systemUptime
                job.publish(evidence)
                PhysicalLatencyTrace.shared?.record("camera_direct_safety_ready",fields:input.traceFields.merging(
                    evidence.handTraceFields,uniquingKeysWith:{$1}),metrics:[
                    "queueSeconds":began-submitted,"analysisSeconds":ready-began,
                    "captureAgeSeconds":ready-captured,"handoffSeconds":ProcessInfo.processInfo.systemUptime-ready])
                self.traceJob(input,route:"pending",outcome:"publication_offered",submitted:submitted)
            })
            if job.current() {
                if let entry=processed.rawEntry {self.rawDetectorEntry=entry}
                self.recordRawDetectorCache(processed.cacheOutcome,input:input)
                rememberHand(processed.output.handTracking,input:input,scope:job.scope,movement:processed.movementState)
            }
        }
    }
    func submit(_ input: Input, safetyScope:String?=nil, safetyCurrent:(()->Bool)?=nil, workerSafety: ((CameraSafety)->Void)? = nil, safety: (@MainActor (CameraSafety)->Void)? = nil, completion: @escaping @MainActor (Output) -> Void) {
        let submitted=ProcessInfo.processInfo.systemUptime
        traceJob(input,route:"full",outcome:"queued",submitted:submitted)
        fullQueue.async {
            let cacheScope=safetyScope
            let (input,reusable)=self.queue.sync { () -> (Input,RawDetectorEntry?) in
                var snapshot=self.continuing(input,scope:safetyScope)
                self.latestReference=snapshot.reference
                if self.preparedReference?.patchIdentity != snapshot.reference?.patchIdentity {self.preparedReference=nil}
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
                    if safetyCurrent?() == true {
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
        preparationQueue.async {
            let prepared=reference.preparingPatchSamples()
            self.queue.async {
                self.preparationInFlight=false
                if self.latestReference?.patchIdentity==prepared.patchIdentity {self.preparedReference=prepared}
                self.prepareReferenceIfNeeded()
            }
        }
    }
    static func process(_ input: Input,safetyOnly:Bool=false,safety:((CameraSafety)->Void)?=nil) -> Output {
        processed(input,safetyOnly:safetyOnly,scope:nil,safety:safety).output
    }
    private static func processed(_ input:Input,safetyOnly:Bool=false,scope:String?,reusable:RawDetectorEntry?=nil,
                                  handPose detectHandPose: @escaping (CGImage, BoardCalibration) -> HandMotionPose? = BoardHandDetector.pose,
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
        let frame=reusable?.frame ?? GrayFrame(image:target)
        timing?.mark("gray")
        let exposureFailure=frame.map {LightingCompensation.exposureFailure(frame:$0,calibration:calibration)} ?? false
        timing?.mark("exposure")
        var alignmentReport:[String:Any]=["outcome":checkAlignment ? "unavailable":"tracking disabled"]
        let aligned:BoardCalibration? = exposureFailure ? nil : checkAlignment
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
        let poseWork=DispatchWorkItem {pose=detectHandPose(target,aligned ?? calibration)}
        if concurrentPose {DispatchQueue.global(qos:.userInitiated).async(execute:poseWork)}
        // Only direct, fresh camera input may take this route. Never reuse
        // a prior verdict, a dot crop or an occupancy label for clearance.
        // Keep pose work in parallel with lighting and outline sampling.
        var heartbeatSample:HandOutlineFrame?
        var joinedPose=false
        if concurrentPose,heartbeatEnabled,trackingFresh,checkAlignment,!exposureFailure,
           input.originalCaptureUptime==trackingTime,input.handTimestampSource=="cameraPresentation",
           input.perimeter.failure==nil,let boundary=input.perimeter.boundary,
           let frame,let aligned,let reference,let referenceCalibration,
           !trackingState.needsSafetyFits(at:trackingTime),
           BoardDetector.stableReferenceLight(frame:frame,reference:reference,calibration:aligned,
                                              referenceCalibration:referenceCalibration) {
            let sample=HandOutlineSampling.sample(frame,calibration:aligned,boundary:boundary)
            if input.handTracking.canOmitStoneMasks(sample) {heartbeatSample=sample}
            else {
                // A reliable hand on the wood is already an obstruction.
                // The outline tracker consults fitted stone masks only for
                // a clear pose. Keep tracking this hand in the original pixels
                // and run the full detector again on any possible withdrawal.
                poseWork.wait()
                joinedPose=true
                if pose?.obstructed(size:calibration.size,boundary:boundary)==true {
                    heartbeatSample=sample
                }
            }
        }
        let heartbeat=heartbeatSample != nil
        var result:BoardObservation? = heartbeat ? nil : exposureFailure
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
        if concurrentPose {if !joinedPose {poseWork.wait()}}
        else if input.checkHands {pose=detectHandPose(target,aligned ?? calibration)}
        let handPose=pose
        timing?.mark("pose")
        var handTracking=input.handTracking
        let handOutline:HandOutlineTracker.Result?
        if input.checkHands,let failure=input.perimeter.failure {
            handTracking.reset();handOutline = .init(obstructed:nil,reason:failure)
        } else if input.checkHands,input.trackingFresh,let frame,!exposureFailure,
           aligned != nil || BoardAlignmentGate.likelyObstruction(alignmentReport) {
            let emptyReference:HandOutlineTracker.EmptyReference?
            if aligned != nil,lightingBlocked==false,input.originalCaptureUptime==trackingTime,
               input.handTimestampSource=="cameraPresentation",let reference,let grid=referenceCalibration,
               grid.size==calibration.size,reference.width==frame.width,reference.height==frame.height {
                emptyReference=HandOutlineSampling.emptyReference(reference,grid:grid)
            } else {emptyReference=nil}
            handOutline=handTracking.observe(heartbeatSample ?? HandOutlineSampling.sample(frame,calibration:aligned ?? calibration,observation:rawResult,boundary:input.perimeter.boundary),
                pose:handPose,at:trackingTime,source:input.handTimestampSource,emptyReference:emptyReference)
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
        var printedGrid: PrintedGridJunctions.Result?
        var printedGridChecked = false
        if input.printedGridCheck != .disabled {
            // The retained calibration and reference keep their photometric
            // correspondence. Only the broker gets a same-frame printed fit.
            if let frame, let aligned, input.checkAlignment, input.trackingFresh,
               input.originalCaptureUptime != nil, input.handTimestampSource == "cameraPresentation",
               handObstructed == false, !exposureFailure, lightingBlocked == false, !possibleBoardShift {
                printedGridChecked = true
                printedGrid = PrintedGridJunctions.refine(frame: frame, prior: aligned, expected: alignmentExpected)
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
        history?(handTracking,movement)
        safety?(.init(aligned:aligned,handObstructed:handObstructed,
                      exposureFailure:exposureFailure,lightingBlocked:lightingBlocked,
                      alignmentOutcome:alignmentReport["outcome"] as? String,
                      alignmentRejection:alignmentReport["rejectionReason"] as? String,
                      possibleBoardShift:possibleBoardShift,printedGrid:printedGrid?.calibration,
                      requiresPrintedGrid:input.printedGridCheck == .required,
                      lightweightHeartbeat:heartbeat,handExit:handOutline?.estimate,handReason:handOutline?.reason,
                      handEdge:handOutline?.edge,handDepth:handOutline?.depth,
                      detectedHands:handPose?.hands.count,poseReliable:handPose?.reliable))
        timing?.mark("safetyDispatch");timing?.finish()
        // A pending safety job does no presentation work.
        if safetyOnly {
            var output=Output(handPose:handPose,handObstructed:handObstructed,handOutline:handOutline,
                handTracking:handTracking,frame:frame,exposureFailure:exposureFailure,
                alignmentReport:alignmentReport,aligned:aligned,result:result,trackedObservation:trackedObservation,
                trackingResult:trackingResult,stoneAspect:nil,applyAspect:false,geometry:nil,corrected:nil,
                emptyLighting:emptyLighting,rawResult:rawResult,preparedReferenceBytes:reference?.preparedPatchBytes ?? 0)
            output.safetyMovementDetected=input.checkAlignment && movementHazard
            output.printedGridChecked=printedGridChecked;output.printedGridReady=printedGrid != nil
            return Processed(output:output,rawEntry:reusedEntry ?? newEntry,cacheOutcome:cacheOutcome,movementState:movement)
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
