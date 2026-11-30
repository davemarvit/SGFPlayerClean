import Foundation
import CoreGraphics

/// Processes immutable camera snapshots off the main thread. It has no game,
/// clock, persistence or UI dependencies. ExperimentModel checks its revision
/// before applying a result, so a stopped or reconfigured session stays isolated.
final class CameraAnalysisPipeline {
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
        let trackingExpected: [Occupancy]
        let trackingContext: String
        let trackingManualPoints: Set<Int>
        let trackingFresh: Bool
        var trackingTime: Double
        var checkHands=false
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
    }
    private let queue = DispatchQueue(label: "PhysicalGo.detection", qos: .userInitiated)
    private let preparationQueue = DispatchQueue(label:"PhysicalGo.referencePreparation",qos:.utility)
    // Accessed only on the detection queue. Keep one ready reference and at
    // most one preparation job; a replacement supersedes stale queued work.
    private var latestReference:GrayFrame?
    private var preparedReference:GrayFrame?
    private var preparationInFlight=false
    private struct PendingSafety {
        let input:Input
        let scope:String
        let current:()->Bool
        let publish:(CameraSafety)->Void
    }
    private let pendingSafety=LatestCameraDelivery<PendingSafety>()
    // Detection-queue owned. Continue hand history from completed pixel work,
    // never from a main completion that may still be waiting. Lighting/tracker
    // state remains the immutable main-accepted snapshot (lit frames cannot
    // silently become a new lighting/reference baseline).
    private var handContinuation:(scope:String,capturedAt:Double,tracking:HandOutlineTracker)?
    private func continuing(_ input:Input,scope:String?)->Input {
        var value=input
        if let scope,let previous=handContinuation,previous.scope==scope,
           input.trackingTime>previous.capturedAt {value.handTracking=previous.tracking}
        return value
    }
    private func rememberHand(_ output:Output,input:Input,scope:String?) {
        guard let scope else {return}
        if let previous=handContinuation,previous.scope==scope,previous.capturedAt>=input.trackingTime {return}
        handContinuation=(scope,input.trackingTime,output.handTracking)
    }
    /// An already-delivered latest frame may earn its own safety verdict while
    /// UI application of the previous frame waits. This never applies a game,
    /// tracking, lighting, reference or UI result, and never renews capture time.
    func submitPendingSafety(_ input:Input,scope:String,current:@escaping ()->Bool,
                             publish:@escaping (CameraSafety)->Void) {
        let job=PendingSafety(input:input,scope:scope,current:current,publish:publish)
        let generation=pendingSafety.generation
        guard pendingSafety.offer(job,generation:generation) else {return}
        queue.async { [self] in
            guard let job=pendingSafety.take(generation:generation),job.current(),
                  let captured=job.input.originalCaptureUptime else {return}
            let age=ProcessInfo.processInfo.systemUptime-captured
            guard age.isFinite,age>=0,age<=0.2 else {return}
            if let previous=handContinuation,previous.scope==job.scope,previous.capturedAt>=captured {return}
            let input=continuing(job.input,scope:job.scope)
            let output=Self.process(input,safetyOnly:true,safety:{evidence in
                guard job.current() else {return}
                job.publish(evidence)
            })
            if job.current() {rememberHand(output,input:input,scope:job.scope)}
        }
    }
    func submit(_ input: Input, safetyScope:String?=nil, safetyCurrent:(()->Bool)?=nil, workerSafety: ((CameraSafety)->Void)? = nil, safety: (@MainActor (CameraSafety)->Void)? = nil, completion: @escaping @MainActor (Output) -> Void) {
        let submitted=ProcessInfo.processInfo.systemUptime
        queue.async {
            let began=ProcessInfo.processInfo.systemUptime
            var input=self.continuing(input,scope:safetyScope)
            self.latestReference=input.reference
            if self.preparedReference?.patchIdentity != input.reference?.patchIdentity {self.preparedReference=nil}
            if let prepared=self.preparedReference {input.reference=prepared}
            let output = Self.process(input,safety:{ evidence in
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
            if safetyCurrent?() == true {self.rememberHand(output,input:input,scope:safetyScope)}
            let completed=CameraStageTiming.enabled ? ProcessInfo.processInfo.systemUptime:nil
            DispatchQueue.main.async {
                let timing=CameraStageTiming.start("camera_completion_apply",capturedAt:input.originalCaptureUptime,fields:input.traceFields)
                if let completed,timing != nil {
                    var metrics=["mainDeliverySeconds":ProcessInfo.processInfo.systemUptime-completed]
                    if let captured=input.originalCaptureUptime {metrics["captureUptime"]=captured}
                    // Keep the verdict that precedes a possible main-actor scope reset.
                    // Bounded text only: no image, readings, checkpoint or new IO.
                    let fields=input.traceFields.merging([
                        "aligned":String(output.aligned != nil),
                        "handObstructed":output.handObstructed.map {String($0)} ?? "unknown",
                        "exposureFailure":String(output.exposureFailure),
                        "lightingBlocked":output.result.map {String($0.lightingBlocked)} ?? "unknown",
                        "possibleBoardShift":String(output.trackingResult.report.possibleBoardShift),
                        "alignmentOutcome":String(String.UnicodeScalarView((output.alignmentReport["outcome"] as? String ?? "unknown").unicodeScalars.prefix(96))),
                        "alignmentRejection":String(String.UnicodeScalarView((output.alignmentReport["rejectionReason"] as? String ?? "none").unicodeScalars.prefix(96)))
                    ],uniquingKeysWith:{$1})
                    PhysicalLatencyTrace.shared?.record("camera_completion_delivery",fields:fields,metrics:metrics)
                }
                completion(output)
                timing?.mark("apply");timing?.finish()
            }
            // The current camera result never waits for preparation. The next
            // observations use ordinary exact sampling until the cache is ready.
            self.prepareReferenceIfNeeded()
        }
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
        let frame=GrayFrame(image:target)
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
        var result:BoardObservation? = exposureFailure
            ? BoardObservation(readings:(0..<calibration.size*calibration.size).map {
                .init(row:$0/calibration.size,col:$0%calibration.size,occupancy:.uncertain,confidence:0,delta:0)
            },size:calibration.size,notice:"The board is too dark or overexposed to read.",lightingBlocked:true)
            : aligned.flatMap { current in
            frame.flatMap { frame -> BoardObservation? in
                if let reference {
                    return BoardDetector.detect(frame:frame,reference:reference,calibration:current,
                        threshold:threshold,referenceCalibration:referenceCalibration,capturedAt:input.originalCaptureUptime)
                }
                return BoardAppearanceDetector.detect(frame:frame,calibration:current,threshold:threshold)
            }
        }
        timing?.mark("detect")
        let rawResult=result
        let handPose=input.checkHands ? BoardHandDetector.pose(image:target,calibration:aligned ?? calibration):nil
        timing?.mark("pose")
        var handTracking=input.handTracking
        let handOutline:HandOutlineTracker.Result?
        if input.checkHands,let failure=input.perimeter.failure {
            handTracking.reset();handOutline = .init(obstructed:nil,reason:failure)
        } else if input.checkHands,input.trackingFresh,let frame,!exposureFailure,
           aligned != nil || BoardAlignmentGate.likelyObstruction(alignmentReport) {
            handOutline=handTracking.observe(HandOutlineSampling.sample(frame,calibration:aligned ?? calibration,observation:rawResult,boundary:input.perimeter.boundary),
                pose:handPose,at:trackingTime,source:input.handTimestampSource)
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
        // Publish only the same-frame hand, exposure, alignment and lighting
        // verdict. Stone tracking and display rendering cannot improve these
        // checks and should not delay the laser's camera stream.
        safety?(.init(aligned:aligned,handObstructed:handObstructed,
                      exposureFailure:exposureFailure,lightingBlocked:result?.lightingBlocked,
                      alignmentOutcome:alignmentReport["outcome"] as? String,
                      alignmentRejection:alignmentReport["rejectionReason"] as? String))
        timing?.mark("safetyDispatch");timing?.finish()
        // A pending safety job must not spend its capture budget on display or
        // stone tracking work whose result has no main-owner application.
        if safetyOnly {
            return Output(handPose:handPose,handObstructed:handObstructed,handOutline:handOutline,
                handTracking:handTracking,frame:frame,exposureFailure:exposureFailure,
                alignmentReport:alignmentReport,aligned:aligned,result:result,trackedObservation:nil,
                trackingResult:trackingState,stoneAspect:nil,applyAspect:false,geometry:nil,corrected:nil,
                emptyLighting:emptyLighting,rawResult:rawResult,preparedReferenceBytes:reference?.preparedPatchBytes ?? 0)
        }
        let post=CameraStageTiming.start("camera_post_safety_stages",capturedAt:input.originalCaptureUptime,fields:input.traceFields)
        var tracker=trackingState
        let trackedObservation:BoardObservation?
        if var raw=result {
            raw.manualPoints.formUnion(trackingManualPoints)
            trackedObservation=tracker.observe(raw,expected:trackingExpected,context:trackingContext,
                now:trackingTime,valid:trackingFresh && aligned != nil)
        } else {tracker.reset();trackedObservation=nil}
        post?.mark("tracking")
        let trackingResult=tracker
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
        return Output(handPose:handPose,handObstructed:handObstructed,handOutline:handOutline,handTracking:handTracking,frame: frame, exposureFailure: exposureFailure, alignmentReport: alignmentReport, aligned: aligned, result: result, trackedObservation: trackedObservation, trackingResult:trackingResult, stoneAspect:stoneAspect, applyAspect:applyAspect, geometry:geometry, corrected:corrected,emptyLighting:emptyLighting,rawResult:rawResult,preparedReferenceBytes:reference?.preparedPatchBytes ?? 0)
    }
}
