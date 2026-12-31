import Foundation
import CryptoKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

/// Latest-only, immutable, unrotated frames for the optical controller. Camera
/// callbacks only hand off references; compression and disk IO run on this queue.
final class PhysicalLaserFrameBroker: @unchecked Sendable {
    struct Frame: Codable, Equatable {
        var clockOriginUS: String? = PhysicalBridgeClock.origin
        let streamEpoch: UUID
        let frameID: UInt64
        let capturedAtUptime: Double
        let arrivedAtUptime: Double
        let capturedAtUnix: Double
        let timestampSource: String
        let presentationSeconds: Double?

        // Rejected paths only, after releasing any broker lock. Never use
        // trace outcomes as evidence or retry a rejected publication.
        func recordPrimaryRefusal(_ stage:String,_ reason:String) {
            PhysicalLatencyTrace.shared?.record("laser_primary_refusal",fields:[
                "streamEpoch":streamEpoch.uuidString,"frameID":String(frameID),
                "stage":stage,"reason":reason],metrics:["captureUptime":capturedAtUptime])
        }

        func freshPresentation(now:Double,wall:Double,maximumAge:Double=CameraFrameTimestamp.safetyMaximumAge)->Bool {
            clockOriginUS==PhysicalBridgeClock.origin && timestampSource=="cameraPresentation" && capturedAtUptime<=arrivedAtUptime &&
                presentationSeconds?.isFinite==true && capturedAtUptime<=now && now<capturedAtUptime+maximumAge &&
                capturedAtUnix<=wall && wall<capturedAtUnix+maximumAge
        }
    }
    /// A same-frame comparison can support a passive wait on this point only.
    /// Both manifests retain the actual board-wide hand verdict.
    struct StationaryDot: Codable, Equatable {
        let sequence:Int
        let referenceFrame:UInt64
        let referenceUptime:Double
        struct Measurement:Codable,Equatable {
            let frameID:UInt64,capturedAtUptime:Double
            let offsetCells:Double,shiftCells:Double,clearanceCells:Double
        }
        var measurement:Measurement?
    }
    struct VisionWait:Codable,Equatable {
        let prior:Frame
        let dot:StationaryDot
        static func fresh(_ prior:Frame,_ next:Frame,now:Double,wall:Double)->Bool {
            prior.streamEpoch==next.streamEpoch && prior.frameID<next.frameID &&
                prior.capturedAtUptime<next.capturedAtUptime && prior.capturedAtUnix<next.capturedAtUnix &&
                prior.freshPresentation(now:now,wall:wall,maximumAge:0.200) &&
                next.freshPresentation(now:now,wall:wall)
        }
    }
    struct BoardAnalysis: Codable {
        let schemaVersion: Int
        let frame: Frame
        let imageSHA256: String
        let readings: [IntersectionReading]
        let footprints: [StoneFootprint]
        let placementFits: [StoneFootprint]
        // Optional, image-bound evidence only. Never convert it to occupancy.
        var centeringEvidence: [StoneCenteringEvidence]? = nil
    }
    struct Manifest: Codable {
        let schemaVersion: Int
        let frame: Frame
        let publishedAtUnix: Double
        let imageFile: String
        let encoding: String
        let width: Int
        let height: Int
        let cameraID: String
        let cameraContext: String
        let referenceCalibration: BoardCalibration?
        let currentCalibration: BoardCalibration?
        let handObstructed: Bool?
        let alignmentValid: Bool
        var stationaryDot:StationaryDot? = nil
        // PNG only. This explains absence of a verdict during OFF startup.
        // Neither this tag nor this image can establish clearance.
        var cameraUnavailableReason:CameraAnalysisPipeline.AnalysisUnavailable?
        var boardAnalysis: BoardAnalysis? = nil
    }
    /// Clearance supervision only. No image locator: consumers must continue
    /// to read the independently timestamped PNG manifest for optical evidence.
    struct SafetyManifest: Codable {
        let schemaVersion: Int
        let kind: String
        let frame: Frame
        var publishedAtUnix: Double
        let width: Int
        let height: Int
        let cameraID: String
        let cameraContext: String
        let referenceCalibration: BoardCalibration?
        let currentCalibration: BoardCalibration?
        let handObstructed: Bool?
        let alignmentValid: Bool
        var stationaryDot:StationaryDot? = nil
        var producer: UUID? = nil
        var stationaryCueSequence: Int? = nil
        var renewalReference:StationaryDot? = nil
        var visionWait:VisionWait? = nil
        var surfaceHold:StationaryDot? = nil
    }
    /// Main-owner permission snapshot. The stream epoch is also the consumer's
    /// authority fence: an old write may finish after revocation, but cannot be
    /// accepted against the new request epoch. No model or guidance state is read
    /// from the analysis worker, and no filesystem IO occurs under the lock.
    struct WorkerTicket {
        let frame:Frame
        let cameraID:String
        let context:String
        let reference:BoardCalibration?
        let alignmentNeedsRecovery:Bool
        let capturedAfterUptime:Double
        var stationaryCueSequence:Int?=nil
        var placementScope:VerifiedDotMonitor.Scope?
        var placementProof:VerifiedDotMonitor.Proof?
        var poseSchedulingCutoff:PhysicalGuidanceContract.EvidenceCutoff?=nil
        var darkStandby=false
        var approachSequence:Int?=nil
    }
    private struct FrameIdentity: Hashable {
        let streamEpoch: UUID
        let frameID: UInt64
        init(_ frame: Frame) {streamEpoch=frame.streamEpoch;frameID=frame.frameID}
    }
    private struct Item {
        let image: CGImage
        let manifest: Manifest
        let generation:UInt64
    }
    let directory: URL
    private let lock=NSLock()
    private let queue=DispatchQueue(label:"PhysicalGo.laserFrames",qos:.userInitiated)
    private let boardQueue = DispatchQueue(label:"PhysicalGo.boardPublication",qos:.utility)
    private struct BoardItem {
        let image: CGImage
        let ticket: WorkerTicket
        let grid: BoardCalibration
        let observation: BoardObservation
        let generation:UInt64
    }
    private var pendingBoard: BoardItem?
    private let boardNow: () -> Double
    private let boardWallNow: () -> Double
    private var boardWorking = false
    private var latestBoardID: UInt64 = 0 // lock-owned, independent of the faster safety stream
    private var retainedBoards: [URL]? // boardQueue-owned
    private let safetyQueue=DispatchQueue(label:"PhysicalGo.laserSafety",qos:.userInteractive)
    private let mirrorQueue=DispatchQueue(label:"PhysicalGo.laserSafetyMirror",qos:.userInitiated)
    private struct MirrorItem {
        let bytes:Data
        let frame:Frame
        let publicationBegan:Double
    }
    private var mirrorPending:MirrorItem?
    private var mirrorWorking=false
    private var epoch=UUID()
    private var nextID: UInt64=0
    private var workerAuthorityIssued=false // lock-owned, coalesces one transition into one revocation
    private var pending: Item?
    private var pendingPreparation: (CGImage,Frame,UInt64)?
    private var bulkImagesEnabled=true
    private var bulkImageGeneration:UInt64=0
    private var bulkCaptureFloor = -Double.infinity
    private var working=false
    private var safetyPending: SafetyManifest?
    private var safetyWorking=false
    private var publishLiveSafety: ((Data)->Void)?
    private var publishStationarySafety: ((Data)->Void)?
    private let stationaryQueue=DispatchQueue(label:"PhysicalGo.stationarySafety",qos:.userInteractive)
    private var stationaryPending:SafetyManifest?
    private var stationaryWorking=false
    private var lastStationary:Frame?
    private var lastOffered: Frame? // lock-owned; immutable, advancing observations
    private let qualificationLoss:QualificationLossCapture?
    private let encodeImage: ((CGImage)->Data?)?
    private let injectedWriteFile:((Data,URL)throws->Void)?
    // One immutable capture for the optical reader. The rotating evidence
    // mirror has its own writer and at most one waiting replacement.
    private struct FullImage {
        let frame:Frame, generation:UInt64, manifest:Data, pixels:Data
        let name:String, began:Double, encoded:Double, ready:Double, prepared:Bool
    }
    private let imageMirrorQueue=DispatchQueue(label:"PhysicalGo.fullImageMirror",qos:.utility)
    private var latestImage:FullImage?
    private var imagePending:FullImage?
    private var imageWriting=false
    func fullImageSnapshot()->(Data,Data,()->Bool)? {
        lock.lock();defer {lock.unlock()}
        guard let item=latestImage,admitsBulkImage(item.frame),
              bulkImageGeneration==item.generation else {return nil}
        let frame=item.frame,generation=item.generation
        return (item.manifest,item.pixels,{ [weak self] in
            self?.bulkImageIsCurrent(frame,generation:generation) == true
        })
    }
    private var directoryPrepared=false // queue-owned; orphan scan is once per broker
    private var publishedFrame: Frame? // mirror queue only
    private var encodedFrame:Frame? // encoder queue only
    private var preparedPixels:[FrameIdentity:(generation:UInt64,bytes:Data)]=[:] // queue-owned
    private var retained=[URL]() // queue-owned; at most four published PNGs
    init(directory: URL,encodeImage:((CGImage)->Data?)?=nil,
         qualificationLoss:QualificationLossCapture?=QualificationLossCapture.shared,
         boardNow:@escaping ()->Double = {ProcessInfo.processInfo.systemUptime},
         boardWallNow:@escaping ()->Double = {PhysicalBridgeClock.now()},
         writeFile:((Data,URL)throws->Void)? = nil) {
        self.directory=directory;self.encodeImage=encodeImage;self.injectedWriteFile=writeFile
        self.qualificationLoss=qualificationLoss
        self.boardNow=boardNow
        self.boardWallNow=boardWallNow
    }
    // The control owner can request an earlier sample before Main delivers
    // a new worker template. This hint conveys no publication authority.
    private var approachHint:VerifiedDotMonitor.Scope?
    func scheduleApproach(_ scope:VerifiedDotMonitor.Scope?) {
        lock.lock();defer {lock.unlock()}
        approachHint=scope?.epoch==epoch ? scope:nil
    }
    var scheduledApproach:VerifiedDotMonitor.Scope? {
        lock.lock();defer {lock.unlock()};return approachHint
    }
    var streamEpoch: UUID {lock.lock();defer {lock.unlock()};return epoch}
    var hasRevocableFrames:Bool {lock.lock();defer {lock.unlock()};return workerAuthorityIssued || nextID>0}

    /// Bulk image publication has its own fence. Safety, capture IDs, and the
    /// camera epoch keep advancing while the two PNG channels are suspended.
    func setBulkImagePublication(_ enabled:Bool,capturedAfterUptime:Double) {
        lock.lock();defer {lock.unlock()}
        guard enabled != bulkImagesEnabled else {return}
        bulkImagesEnabled=enabled
        bulkImageGeneration &+= 1
        if enabled {bulkCaptureFloor=capturedAfterUptime}
        pending=nil;pendingPreparation=nil;pendingBoard=nil;latestImage=nil;imagePending=nil
    }

    private func admitsBulkImage(_ frame:Frame)->Bool {
        bulkImagesEnabled && frame.streamEpoch==epoch && frame.capturedAtUptime>bulkCaptureFloor
    }
    private func bulkImageIsCurrent(_ frame:Frame,generation:UInt64)->Bool {
        lock.lock();defer {lock.unlock()}
        return generation==bulkImageGeneration && admitsBulkImage(frame)
    }
    typealias DotLookup = (Frame,String,HandMotionPose?)->StationaryDot?
    private var lookup:DotLookup?
    func setDotLookup(_ value:@escaping DotLookup) {
        lock.lock();lookup=value;lock.unlock()
    }
    func setLiveSafetyPublisher(_ publish:@escaping (Data)->Void) {
        lock.lock();publishLiveSafety=publish;lock.unlock()
    }
    func setStationarySafetyPublisher(_ publish:@escaping (Data)->Void) {
        lock.lock();publishStationarySafety=publish;lock.unlock()
    }
    func resetStream() { _ = resetStream(onlyIfWorkerAuthority:false) }
    /// Applies the coordinator's already-committed epoch before any request or UI effect.
    func resetStream(to epoch:UUID) { _ = resetStream(onlyIfWorkerAuthority:false,newEpoch:epoch) }
    @discardableResult func revokeWorkerPublication()->Bool {resetStream(onlyIfWorkerAuthority:true)}
    private func resetStream(onlyIfWorkerAuthority:Bool,newEpoch:UUID=UUID())->Bool {
        lock.lock()
        if onlyIfWorkerAuthority && !workerAuthorityIssued && nextID==0 {lock.unlock();return false}
        approachHint=nil
        epoch=newEpoch;nextID=0;pending=nil;pendingPreparation=nil;pendingBoard=nil;latestImage=nil;imagePending=nil;latestBoardID=0
        workerAuthorityIssued=false;safetyPending=nil;mirrorPending=nil;lastOffered=nil
        stationaryPending=nil;lastStationary=nil;lock.unlock()
        // Leave any old safety file to fail its epoch/age checks. Removing it
        // could make a reader mistake a failed new producer for a legacy one.
        queue.async { [self] in
            preparedPixels.removeAll()
            encodedFrame=nil
        }
        imageMirrorQueue.async { [self] in
            guard let owned=publishedFrame else {return}
            // Readers must also compare the request's streamEpoch. An old
            // manifest may exist briefly while its queued IO finishes.
            let url=directory.appendingPathComponent("latest.json")
            if let data=try? Data(contentsOf:url),let old=try? JSONDecoder().decode(Manifest.self,from:data),
               old.frame.streamEpoch==owned.streamEpoch,old.frame.streamEpoch != streamEpoch {
                try? FileManager.default.removeItem(at:url)
            }
        }
        return true
    }
    /// Called only by the main owner after checking current session permissions.
    func workerTicket(frame:Frame,cameraID:String,context:String,reference:BoardCalibration?,
                      alignmentNeedsRecovery:Bool,capturedAfterUptime:Double=0)->WorkerTicket? {
        lock.lock();defer {lock.unlock()}
        guard frame.streamEpoch==epoch,frame.capturedAtUptime>=capturedAfterUptime else {return nil}
        workerAuthorityIssued=true
        return .init(frame:frame,cameraID:cameraID,context:context,reference:reference,
                     alignmentNeedsRecovery:alignmentNeedsRecovery,capturedAfterUptime:capturedAfterUptime)
    }
    /// Read-only revocation/ordering check for queued analysis work. Publication
    /// still repeats the atomic fence in offer(); this grants no new authority.
    func workerTicketIsCurrent(_ ticket:WorkerTicket,safetyOnly:Bool=false)->Bool {
        lock.lock();defer {lock.unlock()}
        guard ticket.frame.streamEpoch==epoch,ticket.frame.capturedAtUptime>=ticket.capturedAfterUptime else {return false}
        if safetyOnly {
            let frame=ticket.frame
            // A newer primary observation cannot hide an earlier hazard. The
            // control owner orders this result against its current frame.
            return lastStationary.map {$0.frameID<frame.frameID && $0.capturedAtUptime<frame.capturedAtUptime} ?? true
        }
        return lastOffered.map {$0.streamEpoch != epoch || $0.frameID<=ticket.frame.frameID} ?? true
    }
    /// The same frame's completed safety verdict admits BOTH metadata and pixels.
    /// offer() checks the epoch and duplicate counter atomically; both writers
    /// additionally fence queued work. Original capture/arrival times survive.
    func offerWorker(_ image:CGImage,ticket:WorkerTicket,evidence:CameraAnalysisPipeline.CameraSafety,
                     inputCalibration:BoardCalibration?=nil,caller:String="offerWorker",safetyOnly:Bool=false) {
        let age=ProcessInfo.processInfo.systemUptime-ticket.frame.capturedAtUptime
        guard age.isFinite,age>=0,age<=1.5,ticket.frame.capturedAtUptime>=ticket.capturedAfterUptime else {
            ticket.frame.recordPrimaryRefusal("worker","age_or_scope")
            return
        }
        let direct = caller=="capture.directSafety" && !ticket.alignmentNeedsRecovery
        let pendingOnly = direct &&
            evidence.handObstructed==nil && evidence.aligned==nil && evidence.printedGrid==nil &&
            !evidence.exposureFailure && evidence.lightingBlocked==nil && !evidence.possibleBoardShift &&
            evidence.alignmentRejection==nil && evidence.alignmentOutcome==nil
        let poseOnly = direct && age<CameraFrameTimestamp.safetyMaximumAge && ticket.frame.timestampSource=="cameraPresentation" &&
            evidence.poseUnavailable?.isPoseFailure == true && evidence.quietOutlineForPoseWait &&
            evidence.analysisUnavailable==nil && evidence.handObstructed==nil && !evidence.exposureFailure &&
            evidence.aligned != nil && evidence.alignmentRejection==nil && evidence.lightingBlocked==false &&
            !evidence.possibleBoardShift && !evidence.requiresPrintedGrid && evidence.printedGrid==nil
        let unavailable:CameraAnalysisPipeline.AnalysisUnavailable? = poseOnly ? evidence.poseUnavailable
            : pendingOnly ? evidence.analysisUnavailable.flatMap {$0.isPoseFailure ? nil:$0} : nil
        offer(image,frame:ticket.frame,cameraID:ticket.cameraID,context:ticket.context,
              reference:ticket.reference,current:poseOnly ? nil:evidence.brokerCalibration,hand:evidence.handObstructed,
              aligned:!poseOnly && evidence.brokerCalibration != nil && !evidence.exposureFailure &&
                !ticket.alignmentNeedsRecovery && evidence.lightingBlocked == false && !evidence.possibleBoardShift,
              cameraUnavailableReason:unavailable,safetyOnly:safetyOnly,
              stationaryHandPose:evidence.stationaryHandPose,
              qualification:qualificationObservation(image,ticket:ticket,evidence:evidence,
                  inputCalibration:inputCalibration,caller:caller,possibleBoardShift:evidence.possibleBoardShift))
    }
    /// Supplemental safety has a separate live-only route. It cannot become
    /// the ordinary camera sample, overwrite a PNG or displace a primary job.
    /// The serialized control owner has already checked the exact hold scope.
    func offerStationarySafety(_ image:CGImage,ticket:WorkerTicket,evidence:CameraAnalysisPipeline.CameraSafety,
                               calibration:BoardCalibration,producer:UUID,sequence:Int,dot:StationaryDot?,
                               renewalReference:StationaryDot?=nil,visionWait:VisionWait?=nil,surfaceHold:StationaryDot?=nil) {
        let frame=ticket.frame
        guard !ticket.alignmentNeedsRecovery,frame.capturedAtUptime>=ticket.capturedAfterUptime,
              frame.freshPresentation(now:ProcessInfo.processInfo.systemUptime,
                wall:PhysicalBridgeClock.now()) else {return}
        let valid=evidence.brokerCalibration != nil && !evidence.exposureFailure &&
            evidence.lightingBlocked==false && !evidence.possibleBoardShift
        let hand=evidence.handObstructed
        let item=SafetyManifest(schemaVersion:2,kind:"cameraSafety",frame:frame,publishedAtUnix:0,
            width:image.width,height:image.height,cameraID:ticket.cameraID,cameraContext:ticket.context,
            referenceCalibration:ticket.reference,currentCalibration:evidence.brokerCalibration,
            handObstructed:hand,alignmentValid:valid,stationaryDot:valid && hand==true ? dot:nil,
            producer:producer,stationaryCueSequence:sequence,renewalReference:renewalReference,visionWait:visionWait,
            surfaceHold:valid && evidence.surfaceHoldOnly && hand==nil && visionWait==nil ? surfaceHold:nil)
        lock.lock()
        guard frame.streamEpoch==epoch,
              lastStationary.map({$0.frameID<frame.frameID && $0.capturedAtUptime<frame.capturedAtUptime}) ?? true else {
            lock.unlock();return
        }
        lastStationary=frame
        // Keep the earliest undelivered veto until it has been sent. Control
        // separately receives each admitted verdict in exposure order.
        if let pending=stationaryPending,pending.visionWait==nil,
           !pending.alignmentValid || pending.handObstructed != false && pending.stationaryDot==nil {
            lock.unlock();return
        }
        if let observation=qualificationObservation(image,ticket:ticket,evidence:evidence,
            inputCalibration:calibration,caller:"capture.supplementalSafety",possibleBoardShift:evidence.possibleBoardShift) {
            qualificationLoss?.observe(image,observation)
        }
        stationaryPending=item
        let start = !stationaryWorking
        stationaryWorking=true;lock.unlock()
        if start {stationaryQueue.async {[self] in drainStationarySafety()}}
    }

    private func drainStationarySafety() {
        while true {
            lock.lock()
            guard var item=stationaryPending else {stationaryWorking=false;lock.unlock();return}
            let publish=publishStationarySafety
            stationaryPending=nil;lock.unlock()
            let frame=item.frame
            let now=ProcessInfo.processInfo.systemUptime,wall=PhysicalBridgeClock.now()
            guard let publish,frame.streamEpoch==streamEpoch,frame.freshPresentation(now:now,wall:wall) else {continue}
            item.publishedAtUnix=wall
            guard let bytes=try? JSONEncoder().encode(item),frame.streamEpoch==streamEpoch,
                  frame.freshPresentation(now:ProcessInfo.processInfo.systemUptime,
                    wall:PhysicalBridgeClock.now()) else {continue}
            publish(bytes)
            PhysicalLatencyTrace.shared?.record("laser_stationary_safety_live_handoff",fields:[
                "frameID":String(frame.frameID),"streamEpoch":frame.streamEpoch.uuidString,
                "stationaryCueSequence":String(item.stationaryCueSequence ?? -1)],metrics:[
                    "totalSeconds":ProcessInfo.processInfo.systemUptime-now,
                    "captureAgeSeconds":PhysicalBridgeClock.now()-frame.capturedAtUnix])
        }
    }

    private func qualificationObservation(_ image:CGImage,ticket:WorkerTicket,
            evidence:CameraAnalysisPipeline.CameraSafety,inputCalibration:BoardCalibration?,
            caller:String,possibleBoardShift:Bool)->QualificationLossCapture.Observation? {
        guard qualificationLoss != nil else {return nil}
        return .init(frame:ticket.frame,cameraID:ticket.cameraID,cameraContext:ticket.context,
            referenceCalibration:ticket.reference,inputCalibration:inputCalibration,currentCalibration:evidence.brokerCalibration,
            width:image.width,height:image.height,verdict:.init(aligned:evidence.brokerCalibration != nil,
                handObstructed:evidence.handObstructed,exposureFailure:evidence.exposureFailure,
                lightingBlocked:evidence.lightingBlocked,alignmentNeedsRecovery:ticket.alignmentNeedsRecovery,
                possibleBoardShift:possibleBoardShift,caller:caller,
                reason:possibleBoardShift ? "established stones suggest board movement":"worker alignment verdict",
                alignmentOutcome:evidence.alignmentOutcome.map {String(String.UnicodeScalarView($0.unicodeScalars.prefix(256)))},
                alignmentRejection:evidence.alignmentRejection.map {String(String.UnicodeScalarView($0.unicodeScalars.prefix(512)))}))
    }
    /// Exact main completion evidence, before its recovery setter revokes the epoch.
    /// This records diagnostics only and cannot publish or admit a camera frame.
    func recordQualificationLoss(_ image:CGImage,ticket:WorkerTicket,
            evidence:CameraAnalysisPipeline.CameraSafety,inputCalibration:BoardCalibration,
            caller:String,possibleBoardShift:Bool) {
        guard let observation=qualificationObservation(image,ticket:ticket,evidence:evidence,
            inputCalibration:inputCalibration,caller:caller,possibleBoardShift:possibleBoardShift) else {return}
        lock.lock();defer {lock.unlock()}
        guard ticket.frame.streamEpoch==epoch,
              lastOffered?.frameID == ticket.frame.frameID else {return}
        qualificationLoss?.observe(image,observation)
    }
    func frame(capturedAt: Double, timestamp: CameraFrameTimestamp?, now: Double, wall: Double)->Frame {
        lock.lock();defer {lock.unlock()};nextID+=1
        return .init(streamEpoch:epoch,frameID:nextID,capturedAtUptime:capturedAt,
                     arrivedAtUptime:timestamp?.arrivedAt ?? now,capturedAtUnix:timestamp?.capturedAtUnix ?? wall-(now-capturedAt),
                     timestampSource:timestamp?.source ?? "callback",presentationSeconds:timestamp?.presentationSeconds)
    }
    /// Encode alongside recognition, but publish nothing until that exact frame's
    /// hand/alignment checks arrive through offer(). Never borrow another frame's verdict.
    func prepare(_ image:CGImage,frame:Frame) {
        lock.lock()
        guard admitsBulkImage(frame) else {lock.unlock();return}
        pendingPreparation=(image,frame,bulkImageGeneration)
        let start = !working;working=true;lock.unlock()
        if start {queue.async {[self] in drain()}}
    }
    private func encode(_ image:CGImage)->Data? {
        if let encodeImage {return encodeImage(image)}
        let pixels=NSMutableData()
        guard let destination=CGImageDestinationCreateWithData(pixels,UTType.png.identifier as CFString,1,nil) else {return nil}
        CGImageDestinationAddImage(destination,image,nil)
        guard CGImageDestinationFinalize(destination) else {return nil}
        return pixels as Data
    }
    func offer(_ image: CGImage, frame: Frame, cameraID: String, context: String,
               reference: BoardCalibration?, current: BoardCalibration?, hand: Bool?, aligned: Bool,
               cameraUnavailableReason:CameraAnalysisPipeline.AnalysisUnavailable?=nil,safetyOnly:Bool=false,
               stationaryHandPose:HandMotionPose?=nil,
               qualification:QualificationLossCapture.Observation?=nil) {
        lock.lock();let provider=lookup;lock.unlock()
        let comparison = aligned && hand==true ? provider?(frame,context,stationaryHandPose):nil
        let manifest=Manifest(schemaVersion:1,frame:frame,publishedAtUnix:0,
                              imageFile:"\(frame.streamEpoch)-\(frame.frameID).png",encoding:"PNG",
                              width:image.width,height:image.height,cameraID:cameraID,cameraContext:context,
                              referenceCalibration:reference,currentCalibration:current,handObstructed:hand,alignmentValid:aligned,stationaryDot:comparison,
                              cameraUnavailableReason:cameraUnavailableReason)
        lock.lock()
        guard frame.streamEpoch==epoch else {
            lock.unlock()
            frame.recordPrimaryRefusal("broker","epoch")
            return
        }
        if let old=lastOffered,old.streamEpoch==frame.streamEpoch,old.frameID>=frame.frameID {
            lock.unlock()
            frame.recordPrimaryRefusal("broker",old.frameID==frame.frameID ? "duplicate":"older")
            return
        }
        lastOffered=frame
        if let qualification {qualificationLoss?.observe(image,qualification)}
        let bulk = !safetyOnly && admitsBulkImage(frame)
        if bulk {pending=Item(image:image,manifest:manifest,generation:bulkImageGeneration)}
        safetyPending=SafetyManifest(schemaVersion:2,kind:"cameraSafety",frame:frame,publishedAtUnix:0,
            width:image.width,height:image.height,cameraID:cameraID,cameraContext:context,
            referenceCalibration:reference,currentCalibration:current,handObstructed:hand,alignmentValid:aligned,stationaryDot:comparison)
        let start = bulk && !working,safetyStart = !safetyWorking
        if bulk {working=true}
        safetyWorking=true;lock.unlock()
        if safetyStart {safetyQueue.async {[self] in drainSafety()}}
        if start {queue.async {[self] in drain()}}
    }
    /// This slower result cannot update the safety stream. Its age is always
    /// measured from the exposure shared by the detector and the PNG.
    func offerBoard(_ input: CameraAnalysisPipeline.Input, ticket: WorkerTicket,
                    analysis: CameraAnalysisPipeline.Output) {
        let frame = ticket.frame
        guard input.trackingFresh, input.checkHands, input.checkAlignment,
              input.originalCaptureUptime == frame.capturedAtUptime,
              !ticket.alignmentNeedsRecovery, !analysis.exposureFailure,
              analysis.handObstructed == false, !analysis.safetyMovementDetected,
              !analysis.trackingResult.report.possibleBoardShift,
              input.printedGridCheck != .required || analysis.printedGridReady,
              let grid = analysis.aligned, let observation = analysis.rawResult,
              !observation.lightingBlocked, analysis.result?.lightingBlocked == false,
              frame.capturedAtUptime >= ticket.capturedAfterUptime,
              (0..<1.5).contains(boardNow()-frame.capturedAtUptime),
              observation.size == grid.size, observation.readings.count == grid.size * grid.size else {return}
        lock.lock()
        guard admitsBulkImage(frame), frame.frameID > latestBoardID else { lock.unlock(); return }
        latestBoardID = frame.frameID
        pendingBoard = BoardItem(image:input.target,ticket:ticket,grid:grid,observation:observation,generation:bulkImageGeneration)
        let start = !boardWorking
        boardWorking = true
        lock.unlock()
        if start { boardQueue.async { [self] in drainBoard() } }
    }

    private func drainBoard() {
        while true {
            lock.lock()
            guard let item = pendingBoard else { boardWorking = false; lock.unlock(); return }
            pendingBoard = nil
            lock.unlock()
            autoreleasepool { publishBoard(item) }
        }
    }

    private func publishBoard(_ item: BoardItem) {
        let ticket = item.ticket, frame = ticket.frame
        func current() -> Bool {
            bulkImageIsCurrent(frame,generation:item.generation) &&
                (0..<1.5).contains(boardNow()-frame.capturedAtUptime)
        }
        guard current(), let pixels = encode(item.image), current() else {return}
        let name = "board-\(frame.streamEpoch)-\(frame.frameID).png"
        let file = directory.appendingPathComponent(name)
        let manifestURL = directory.appendingPathComponent("board.json")
        var unpublished: URL?
        defer { if let unpublished {try? FileManager.default.removeItem(at:unpublished)} }
        do {
            if retainedBoards == nil {
                try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
                let files = try FileManager.default.contentsOfDirectory(at:directory,includingPropertiesForKeys:nil)
                // Keep the current manifest's image even after a process died
                // between writing another PNG and committing its manifest.
                let active = (try? Data(contentsOf:manifestURL)).flatMap {try? JSONDecoder().decode(Manifest.self,from:$0)}?.imageFile
                let previous = files.filter {
                    let parts = $0.deletingPathExtension().lastPathComponent.split(separator:"-")
                    return $0.pathExtension == "png" && parts.count == 7 && parts.first == "board" &&
                        UInt64(parts.last!) != nil && UUID(uuidString:parts.dropFirst().dropLast().joined(separator:"-")) != nil
                }
                retainedBoards = previous.filter {$0.lastPathComponent != active} + previous.filter {$0.lastPathComponent == active}
            }
            while let files = retainedBoards, files.count >= 3 {
                do { try FileManager.default.removeItem(at:files[0]) }
                catch let error as CocoaError where error.code == .fileNoSuchFile {}
                retainedBoards?.removeFirst()
            }
            guard current() else {return}
            unpublished = file
            try writeFile(pixels,file)
            let digest = SHA256.hash(data:pixels).map {String(format:"%02x",$0)}.joined()
            let analysis = BoardAnalysis(schemaVersion:1,frame:frame,imageSHA256:digest,readings:item.observation.readings,
                footprints:item.observation.footprints,placementFits:item.observation.placementFits,
                centeringEvidence:item.observation.centeringEvidence.isEmpty ? nil:item.observation.centeringEvidence)
            let manifest = Manifest(schemaVersion:1,frame:frame,publishedAtUnix:boardWallNow(),
                imageFile:name,encoding:"PNG",width:item.image.width,height:item.image.height,
                cameraID:ticket.cameraID,cameraContext:ticket.context,referenceCalibration:ticket.reference,
                currentCalibration:item.grid,handObstructed:false,alignmentValid:true,boardAnalysis:analysis)
            let metadata = try JSONEncoder().encode(manifest)
            guard try writeBulkManifest(metadata,to:manifestURL,isCurrent:current) else {return}
            unpublished = nil
            retainedBoards?.append(file)
        } catch {
            PhysicalLatencyTrace.shared?.record("board_analysis_publication_failed",fields:["frameID":String(frame.frameID)],metrics:[:])
        }
    }

    private func drainSafety() {
        while true {
            lock.lock()
            guard var item=safetyPending else {safetyWorking=false;lock.unlock();return}
            let publishLive=publishLiveSafety
            safetyPending=nil;lock.unlock()
            guard item.frame.streamEpoch==streamEpoch else {continue}
            let began=ProcessInfo.processInfo.systemUptime
            do {
                item.publishedAtUnix=PhysicalBridgeClock.now()
                let bytes=try JSONEncoder().encode(item)
                guard item.frame.streamEpoch==streamEpoch else {continue}
                if let publishLive {
                    publishLive(bytes)
                    PhysicalLatencyTrace.shared?.record("laser_safety_live_handoff",fields:[
                        "frameID":String(item.frame.frameID),"streamEpoch":item.frame.streamEpoch.uuidString],metrics:[
                            "totalSeconds":ProcessInfo.processInfo.systemUptime-began,
                            "captureAgeSeconds":PhysicalBridgeClock.now()-item.frame.capturedAtUnix])
                }
                enqueueMirror(MirrorItem(bytes:bytes,frame:item.frame,publicationBegan:began))
            } catch {
                // Atomic failure retains the prior message with its ORIGINAL
                // capture/publication times; host expiry must still stop use.
                PhysicalLatencyTrace.shared?.record("laser_safety_publication_failed",fields:[
                    "frameID":String(item.frame.frameID)],metrics:[
                        "totalSeconds":ProcessInfo.processInfo.systemUptime-began])
            }
        }
    }
    // One write in flight and one replaceable successor. Live and file-only
    // consumers receive identical serialized observations with original clocks.
    private func enqueueMirror(_ item:MirrorItem) {
        lock.lock()
        guard item.frame.streamEpoch==epoch else {lock.unlock();return}
        mirrorPending=item
        let start = !mirrorWorking
        mirrorWorking=true
        lock.unlock()
        if start {mirrorQueue.async {[self] in drainMirror()}}
    }

    private func drainMirror() {
        while true {
            lock.lock()
            guard let item=mirrorPending else {mirrorWorking=false;lock.unlock();return}
            mirrorPending=nil
            lock.unlock()
            let began=ProcessInfo.processInfo.systemUptime
            do {
                try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
                guard item.frame.streamEpoch==streamEpoch else {continue}
                try writeFile(item.bytes,directory.appendingPathComponent("safety.json"))
                PhysicalLatencyTrace.shared?.record("laser_safety_published",fields:[
                    "frameID":String(item.frame.frameID),"streamEpoch":item.frame.streamEpoch.uuidString],metrics:[
                        "totalSeconds":ProcessInfo.processInfo.systemUptime-item.publicationBegan,
                        "mirrorSeconds":ProcessInfo.processInfo.systemUptime-began,
                        "captureAgeSeconds":PhysicalBridgeClock.now()-item.frame.capturedAtUnix])
            } catch {
                PhysicalLatencyTrace.shared?.record("laser_safety_publication_failed",fields:[
                    "frameID":String(item.frame.frameID),"streamEpoch":item.frame.streamEpoch.uuidString,
                    "stage":"mirror"],metrics:["totalSeconds":ProcessInfo.processInfo.systemUptime-item.publicationBegan])
            }
        }
    }
    private func drain() {
        while true {
            lock.lock()
            if let item=pending {
                pending=nil;lock.unlock()
                autoreleasepool {publish(item)}
            } else if let (image,frame,generation)=pendingPreparation {
                pendingPreparation=nil;lock.unlock()
                autoreleasepool {
                    // An approved frame may already have been encoded by publish().
                    // Never queue redundant compression behind newer safety verdicts.
                    if let old=encodedFrame,old.streamEpoch==frame.streamEpoch,old.frameID>=frame.frameID {return}
                    let began=ProcessInfo.processInfo.systemUptime
                    guard bulkImageIsCurrent(frame,generation:generation),let pixels=encode(image),
                          bulkImageIsCurrent(frame,generation:generation) else {return}
                    PhysicalLatencyTrace.shared?.record("laser_frame_encoding",fields:["frameID":String(frame.frameID),"stage":"prepare"],
                        metrics:["encodeSeconds":ProcessInfo.processInfo.systemUptime-began])
                    preparedPixels[FrameIdentity(frame)]=(generation,pixels)
                    for key in preparedPixels.keys.sorted(by:{$0.frameID<$1.frameID}).dropLast(2) {preparedPixels.removeValue(forKey:key)}
                }
            } else {working=false;lock.unlock();return}
        }
    }
    private func prepareDirectory()throws {
        guard !directoryPrepared else {return}
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
        // An earlier process may have left protocol images. Discover them once,
        // then maintain the four-file bound from our queue-owned retained list.
        // Unrelated files are never candidates for deletion.
        let existing=try FileManager.default.contentsOfDirectory(at:directory,includingPropertiesForKeys:[.contentModificationDateKey])
        retained=existing.filter {url in
            let parts=url.deletingPathExtension().lastPathComponent.split(separator:"-")
            return url.pathExtension=="png" && parts.count==6 && UInt64(parts.last!) != nil && UUID(uuidString:parts.dropLast().joined(separator:"-")) != nil
        }.sorted {((try? $0.resourceValues(forKeys:[.contentModificationDateKey]).contentModificationDate) ?? .distantPast) < ((try? $1.resourceValues(forKeys:[.contentModificationDateKey]).contentModificationDate) ?? .distantPast)}
        directoryPrepared=true
    }
    private func makeRoomForPublication()throws {
        // Remove before writing another image. If cleanup fails, stop publishing
        // instead of growing the directory/list without bound. Readers can retry
        // a pruned image using latest.json, as in the existing broker protocol.
        while retained.count>=4 {
            do {try FileManager.default.removeItem(at:retained[0])}
            catch let error as CocoaError where error.code == .fileNoSuchFile {}
            retained.removeFirst()
        }
    }
    private func publish(_ item: Item) {
        let m=item.manifest
        func current()->Bool {bulkImageIsCurrent(m.frame,generation:item.generation)}
        guard current() else {return}
        if let old=encodedFrame,old.streamEpoch==m.frame.streamEpoch,old.frameID>=m.frame.frameID {return}
        let began=ProcessInfo.processInfo.systemUptime
        let cached=preparedPixels.removeValue(forKey:FrameIdentity(m.frame))
        let prepared=cached?.generation==item.generation ? cached?.bytes:nil
        guard let pixels=prepared ?? encode(item.image),current() else {return}
        let encoded=ProcessInfo.processInfo.systemUptime
        let published=Manifest(schemaVersion:1,frame:m.frame,publishedAtUnix:PhysicalBridgeClock.now(),
                                   imageFile:m.imageFile,encoding:m.encoding,width:m.width,height:m.height,
                                   cameraID:m.cameraID,cameraContext:m.cameraContext,referenceCalibration:m.referenceCalibration,
                                   currentCalibration:m.currentCalibration,handObstructed:m.handObstructed,alignmentValid:m.alignmentValid,
                                   stationaryDot:m.stationaryDot,cameraUnavailableReason:m.cameraUnavailableReason)
        guard let raw=try? JSONEncoder().encode(published) else {return}
        let ready=ProcessInfo.processInfo.systemUptime
        let value=FullImage(frame:m.frame,generation:item.generation,manifest:raw,pixels:pixels,
                            name:m.imageFile,began:began,encoded:encoded,ready:ready,prepared:prepared != nil)
        lock.lock()
        guard admitsBulkImage(m.frame),bulkImageGeneration==item.generation else {lock.unlock();return}
        latestImage=value
        imagePending=value
        let schedule = !imageWriting
        imageWriting=true
        lock.unlock()
        encodedFrame=m.frame
        if schedule {imageMirrorQueue.async { [self] in drainImageMirror() }}
        PhysicalLatencyTrace.shared?.record("laser_frame_available",fields:[
            "frameID":String(m.frame.frameID),"streamEpoch":m.frame.streamEpoch.uuidString],metrics:[
            "encodeSeconds":encoded-began,"totalSeconds":ready-began,
            "captureAgeSeconds":ready-m.frame.capturedAtUptime])
    }
    private func drainImageMirror() {
        while true {
            lock.lock()
            guard let item=imagePending else {imageWriting=false;lock.unlock();return}
            imagePending=nil
            lock.unlock()
            autoreleasepool {writeImageMirror(item)}
        }
    }
    private func writeImageMirror(_ m:FullImage) {
        func current()->Bool {bulkImageIsCurrent(m.frame,generation:m.generation)}
        guard current() else {return}
        let began=m.began,encoded=m.encoded,started=ProcessInfo.processInfo.systemUptime
        var stage="prepare_directory",unpublished:URL?
        defer {if let unpublished {try? FileManager.default.removeItem(at:unpublished)}}
        do {
            try prepareDirectory()
            stage="prune";let pruneBegan=ProcessInfo.processInfo.systemUptime
            try makeRoomForPublication()
            let pruned=ProcessInfo.processInfo.systemUptime
            let file=directory.appendingPathComponent(m.name)
            guard current() else {return}
            unpublished=file;stage="pixels"
            try writeFile(m.pixels,file)
            let pixelsWritten=ProcessInfo.processInfo.systemUptime
            guard current() else {return}
            stage="manifest"
            let manifestURL=directory.appendingPathComponent("latest.json")
            guard try writeBulkManifest(m.manifest,to:manifestURL,isCurrent:current) else {return}
            let finished=ProcessInfo.processInfo.systemUptime
            publishedFrame=m.frame;retained.append(file);unpublished=nil
            PhysicalLatencyTrace.shared?.record("laser_frame_published",fields:[
                "frameID":String(m.frame.frameID),"streamEpoch":m.frame.streamEpoch.uuidString,
                "preparedPixels":String(m.prepared)],metrics:[
                    "encodeSeconds":encoded-began,"mirrorQueueSeconds":started-m.ready,"directorySeconds":pruneBegan-started,
                    "pruneSeconds":pruned-pruneBegan,"pixelWriteSeconds":pixelsWritten-pruned,
                    "manifestWriteSeconds":finished-pixelsWritten,"totalSeconds":finished-began,
                    "captureAgeSeconds":PhysicalBridgeClock.now()-m.frame.capturedAtUnix])
        } catch {
            PhysicalLatencyTrace.shared?.record("laser_frame_publication_failed",fields:[
                "frameID":String(m.frame.frameID),"stage":stage],metrics:[
                    "totalSeconds":ProcessInfo.processInfo.systemUptime-began])
            // A failed publication leaves the previous manifest unchanged. The
            // unpublished image is removed, and readers enforce original ages.
        }
    }
    private func writeFile(_ data:Data,_ url:URL)throws {
        if let injectedWriteFile {try injectedWriteFile(data,url)}
        else {try EphemeralAtomicFile.write(data,to:url)}
    }

    private func writeBulkManifest(_ data:Data,to url:URL,isCurrent:()->Bool)throws->Bool {
        guard isCurrent() else {return false}
        if let injectedWriteFile {try injectedWriteFile(data,url)}
        else if try !EphemeralAtomicFile.writeIfCurrent(data,to:url,isCurrent:isCurrent) {return false}
        // A rename already in progress can complete during revocation. This is
        // the only writer of this manifest, so retire that exact commit here.
        guard isCurrent() else {
            if (try? Data(contentsOf:url))==data {try? FileManager.default.removeItem(at:url)}
            return false
        }
        return true
    }
    func flushSafetyForTesting() {safetyQueue.sync {};mirrorQueue.sync {};stationaryQueue.sync {}}
    func flushForTesting() {flushSafetyForTesting();queue.sync {};imageMirrorQueue.sync {};boardQueue.sync {}}
}
