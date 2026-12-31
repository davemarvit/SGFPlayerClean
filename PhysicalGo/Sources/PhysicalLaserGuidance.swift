import Foundation
import Combine
import CoreGraphics

/// Main-actor facade for UI state, game commands and presentation callbacks.
@MainActor final class PhysicalLaserGuidance: ObservableObject {
    typealias PlaySession=PhysicalGuidanceContract.PlaySession
    typealias HardFault=PhysicalGuidanceContract.HardFault
    typealias ThermalStatus=PhysicalGuidanceContract.ThermalStatus
    typealias AlignmentPreparation=PhysicalGuidanceContract.AlignmentPreparation
    typealias Target=PhysicalGuidanceContract.Target
    typealias Request=PhysicalGuidanceContract.Request
    typealias EvidenceAfter=PhysicalGuidanceContract.EvidenceAfter
    typealias OpticalEvidence=PhysicalGuidanceContract.OpticalEvidence
    typealias DriverStatus=PhysicalGuidanceContract.DriverStatus
    typealias FirstHealthSnapshot=PhysicalGuidanceContract.FirstHealthSnapshot
    typealias LifecyclePhase=PhysicalGuidanceCoordinator.Phase
    @Published private(set) var enabled=false
    @Published private(set) var message="Laser bridge disabled"
    @Published private(set) var suppressed=false
    @Published private(set) var standbyEnabled=false
    @Published private(set) var motorMessage="Motor holding is off"
    @Published private(set) var temperatureMessage="Temperature unavailable"
    private(set) var shadowHolding = false
    @Published private(set) var standbyAvailable=false
    @Published private(set) var holdingInterrupted=false
    @Published private(set) var controllerResetRequired=false
    @Published private(set) var gameFaultNeedsRecheck=false
    @Published private(set) var physicalOffCameraReady=false
    @Published private(set) var recoveringCamera=false
    @Published private(set) var interrupted=false
    var gameFaultRecheckReason:String? {control.inspect { $0.gameFaultRecheckReason }}
    var playSession:PlaySession? {control.inspect { $0.playSession }}
    var mayHaveMotorSession:Bool {control.inspect { $0.mayHaveMotorSession }}
    var admissionBlocker:PhysicalMotorAdmission.Blocker? {control.inspect { $0.admissionBlocker }}
    var target:Target? {control.inspect { $0.target }}
    var alignmentPreparation:AlignmentPreparation? {control.inspect { $0.alignmentPreparation }}
    var sequence:Int {control.inspect { $0.sequence }}
    var cameraContext:String? {control.inspect { $0.cameraContext }}
    var currentIndication:Target? {
        control.inspect { $0.currentIndication(now:control.uptime(),wall:control.wallTime()) }
    }
    var lifecyclePhase:LifecyclePhase {control.inspect { $0.phase }}
    var adaptiveCalibrationAvailable:Bool {control.inspect { $0.adaptiveCalibrationAvailable }}
    var adaptiveCalibrationResult:PhysicalGuidanceContract.CalibrationResult? {
        control.inspect { $0.adaptiveCalibrationResult }
    }
    let producer:UUID
    let directory:URL
    let frames:PhysicalLaserFrameBroker
    var setupConnectionBlocker:(()->String?)?
    var onResumeWorkInvalidated:(()->Void)?
    var onHardFault:((HardFault)->Void)?
    var onTargetIndicated:((Target)->Void)?
    var onRequestPublished:((Request)->Void)?

    private let control:PhysicalGuidanceControl
    private var appliedViewRevision:UInt64=0
    private var applyingView=false
    private var pendingView:PhysicalGuidanceControl.ViewState?

    init(directory:URL?=nil,automatic:Bool=true,frameBroker:PhysicalLaserFrameBroker?=nil,
         wallTime:@escaping ()->Double={PhysicalBridgeClock.now()},
         uptime:@escaping ()->Double={ProcessInfo.processInfo.systemUptime}) {
        let directory=directory ?? FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("Physical Go/LaserBridge")
        let broker=frameBroker ?? PhysicalLaserFrameBroker(directory:directory.appendingPathComponent("frames"))
        let producer=UUID()
        self.directory=directory;frames=broker;self.producer=producer
        control=PhysicalGuidanceControl(directory:directory,frames:broker,producer:producer,
            automatic:automatic,wallTime:wallTime,uptime:uptime)
        if automatic {
            control.scheduleUI = { [weak self] in
                DispatchQueue.main.async { [weak self] in self?.updateFromControl() }
            }
        }
    }

    var firstHealthSnapshotURL:URL {control.firstHealthSnapshotURL}

    @discardableResult private func send(_ event:PhysicalGuidanceCoordinator.Event)->Bool {
        if control.automatic {
            let (confirmed,view)=control.synchronize {
                let confirmed=control.send([event])
                return (confirmed,control.view())
            }
            // Commands update bindings before returning. Timer/safety/IO events
            // continue even if MainActor is occupied applying this snapshot.
            apply(view)
            return confirmed
        }
        // The deterministic manual driver retains synchronous delivery and
        // queues reentrant events ahead of the remaining effects.
        return control.send([event],manualView:apply,manualEffect:deliver)
    }

    private func updateFromControl() {
        let update=control.synchronize {control.takeUIUpdate()}
        apply(update.view)
        for effect in update.effects {
            if let current=control.synchronize({control.admitNotification(effect)}) {deliver(current)}
        }
    }

    private func deliver(_ notification:PhysicalGuidanceControl.Notification) {
        switch notification {
        case let .published(request):onRequestPublished?(request)
        case let .indicated(target):onTargetIndicated?(target)
        case let .hardFault(event):onHardFault?(event)
        }
    }

    private func apply(_ view:PhysicalGuidanceControl.ViewState) {
        guard view.revision>appliedViewRevision,
              pendingView.map({view.revision>$0.revision}) ?? true else {return}
        pendingView=view
        guard !applyingView else {return}
        applyingView=true
        defer {applyingView=false}
        while let latest=pendingView {
            pendingView=nil
            appliedViewRevision=latest.revision
            publishView(latest)
        }
    }

    private func publishView(_ view:PhysicalGuidanceControl.ViewState) {
        shadowHolding = view.shadowHolding
        if enabled != view.enabled {enabled=view.enabled}
        if message != view.message {message=view.message}
        if suppressed != view.suppressed {suppressed=view.suppressed}
        if standbyEnabled != view.standbyEnabled {standbyEnabled=view.standbyEnabled}
        if motorMessage != view.motorMessage {motorMessage=view.motorMessage}
        if temperatureMessage != view.temperatureMessage {temperatureMessage=view.temperatureMessage}
        if standbyAvailable != view.standbyAvailable {standbyAvailable=view.standbyAvailable}
        if holdingInterrupted != view.holdingInterrupted {holdingInterrupted=view.holdingInterrupted}
        if controllerResetRequired != view.controllerResetRequired {controllerResetRequired=view.controllerResetRequired}
        if gameFaultNeedsRecheck != view.gameFaultNeedsRecheck {gameFaultNeedsRecheck=view.gameFaultNeedsRecheck}
        if physicalOffCameraReady != view.physicalOffCameraReady {physicalOffCameraReady=view.physicalOffCameraReady}
        if recoveringCamera != view.recoveringCamera {recoveringCamera=view.recoveringCamera}
        if interrupted != view.interrupted {interrupted=view.interrupted}
    }

    nonisolated var usesAutomaticControl:Bool {control.automatic}

    nonisolated func admitSceneClear(frame:PhysicalLaserFrameBroker.Frame,scope:VerifiedDotMonitor.Scope,
                         proposal:CameraAnalysisPipeline.DarkProposal?=nil,
                                    current:@escaping ()->Bool,accepted:@escaping ()->Void) {
        control.admitSceneClear(frame:frame,scope:scope,proposal:proposal,current:current,accepted:accepted)
    }

    nonisolated func receiveSafety(frame:PhysicalLaserFrameBroker.Frame,evidence:CameraAnalysisPipeline.CameraSafety,
                                  context:String,alignmentNeedsRecovery:Bool) {
        control.receiveSafety(frame:frame,hand:evidence.handObstructed,
            valid:evidence.brokerCalibration != nil && !evidence.exposureFailure && !alignmentNeedsRecovery &&
                evidence.lightingBlocked == false && !evidence.possibleBoardShift,
            context:context,vision:alignmentNeedsRecovery ? .unavailable:evidence.visionRecovery,proposal:evidence.darkProposal)
    }

    nonisolated func receiveSupplementalSafety(_ image:CGImage,ticket:PhysicalLaserFrameBroker.WorkerTicket,
        evidence:CameraAnalysisPipeline.CameraSafety,calibration:BoardCalibration,sequence:Int,done:@escaping ()->Void) {
        control.receiveSupplementalSafety(image,ticket:ticket,evidence:evidence,calibration:calibration,sequence:sequence,done:done)
    }

    nonisolated func observeDot(_ image:CGImage,ticket:PhysicalLaserFrameBroker.WorkerTicket,calibration:BoardCalibration) {
        control.observeDot(image,ticket:ticket,calibration:calibration)
    }

    nonisolated func invalidateWorkerCamera() {
        control.invalidateWorkerCamera()
    }

    func restoreGameFaultRequirement(_ reason:String) {send(.restoreFault(reason))}
    func setStandbyEnabled(_ value:Bool) {onResumeWorkInvalidated?();send(.standby(value))}
    func beginN11(_ point:Target,context:String)->Bool {
        send(.beginN11(point,context:context))
        return observingN11
    }
    var observingN11:Bool {control.inspect { $0.observingN11 }}
    var waitingForInitialN11View:Bool {control.inspect { $0.waitingForInitialN11View }}
    var n11Result:String? {control.inspect { $0.n11Result }}
    var n11OffConfirmed:Bool {control.inspect { $0.n11OffConfirmed }}
    func stopN11() {send(.stopN11)}
    func setPlaySession(_ value:PlaySession?) {send(.playSession(value))}
    func setPausedImageIdleAllowed(_ allowed:Bool) {
        guard control.automatic else {return}
        control.synchronize {control.setPausedImageIdleAllowed(allowed)}
    }
    var setupResetIsIdle: Bool {control.inspect { $0.setupResetIsIdle }}
    func resetSetupAuthority() {onResumeWorkInvalidated?();send(.resetSetup)}
    func setEnabled(_ value:Bool) {
        onResumeWorkInvalidated?()
        if value,let reason=setupConnectionBlocker?() {message=reason;return}
        send(.enabled(value))
    }
    func setTarget(_ value:Target?,allowTargetlessStandby:Bool=false) {
        send(.target(value,allowTargetlessStandby:allowTargetlessStandby))
    }
    func confirmAcceptedPoint(_ value:Target) {send(.acceptedPoint(value))}
    func confirmCapturePlacement(_ value:Target,capturedAt:Double,now:Double) {
        send(.capturePlacementConfirmed(value,capturedAt:capturedAt,now:now))
    }
    func hasSteadyPlacementCue(at stamp:Double)->Bool {
        control.hasSteadyPlacementCue(at:stamp)
    }
    func belongsToCurrentTarget(_ stamp:Double)->Bool {control.inspect {$0.belongsToCurrentTarget(stamp)}}
    func prepareAlignment(session:UUID,moveNumber:Int,size:Int) {send(.prepareAlignment(session:session,moveNumber:moveNumber,size:size))}
    func clearAlignmentPreparation() {send(.clearAlignment)}
    func observeCamera(hand:Bool?,valid:Bool,capturedAt:Double,now:Double,context:String) {send(.camera(hand:hand,valid:valid,capturedAt:capturedAt,now:now,context:context))}
    func observeCameraFrame(_ frame:PhysicalLaserFrameBroker.Frame,hand:Bool?,valid:Bool,now:Double,context:String) {
        send(.cameraFrame(frame,hand:hand,valid:valid,now:now,context:context))
    }
    var awaitingTimedDark:Bool {control.inspect {$0.awaitingTimedDark}}
    func timedTarget(_ frame:PhysicalLaserFrameBroker.Frame)->Target? {
        control.inspect {$0.timedTarget(for:frame,now:control.uptime(),wall:control.wallTime())}
    }
    func verifyTimedVacancy(_ target:Target,frame:PhysicalLaserFrameBroker.Frame) {
        send(.verify(.timedVacancy(target,frame),capturedAt:frame.capturedAtUptime,now:control.uptime()))
    }
    func verifyEmptyTarget(capturedAt:Double,now:Double) {send(.verify(.empty,capturedAt:capturedAt,now:now))}
    func verifyMoveTarget(capturedAt:Double,now:Double) {send(.verify(.move,capturedAt:capturedAt,now:now))}
    func verifyCenteringTarget(capturedAt:Double,now:Double) {send(.verify(.centering,capturedAt:capturedAt,now:now))}
    func verifyCaptureTarget(capturedAt:Double,now:Double) {send(.verify(.capture,capturedAt:capturedAt,now:now))}
    func verifyCalibration(capturedAt:Double,now:Double) {send(.verify(.calibration,capturedAt:capturedAt,now:now))}
    func resetHandRecoveryEvidence() {send(.resetHandEvidence)}
    func invalidateCamera(cause:String = #function) {onResumeWorkInvalidated?();send(.invalidateCamera(cause))}
    func cameraStreamChanged() {onResumeWorkInvalidated?();send(.streamChanged)}
    func diagnosticFrame(capturedAt:Double)->PhysicalLaserFrameBroker.Frame? {control.inspect {$0.diagnosticFrame(capturedAt:capturedAt)}}
    func noteFrame(_ frame:PhysicalLaserFrameBroker.Frame?) {send(.frame(frame))}
    func suppress(_ why:String) {send(.suppress(why))}
    func showAgain() {send(.showAgain)}
    func canConfirmPhysicalOffWithCamera()->Bool {control.inspect {$0.physicalOffCameraReady(now:control.uptime())}}
    func confirmPhysicalLaserOff(session:PlaySession)->Bool {send(.confirmPhysicalOFF(session))}
    func hasManualPhysicalOff(session:PlaySession)->Bool {control.inspect {$0.hasManualPhysicalOff(session:session)}}
    func manualPhysicalOffScope(session:PlaySession)->PhysicalGuidanceCoordinator.ManualPhysicalOffScope? {
        control.inspect {$0.manualPhysicalOffScope(session:session)}
    }
    func manualPlacementAuthority(session:PlaySession,capturedAt:Double?=nil)->PhysicalGuidanceCoordinator.ManualPlacementAuthority? {
        control.inspect {$0.manualPlacementAuthority(session:session,now:control.uptime(),capturedAt:capturedAt)}
    }
    func readyToResumeFaultPausedGame(session:UUID)->Bool {control.inspect {$0.readyToResumeFaultPausedGame(session:session,now:control.uptime(),wall:control.wallTime())}}
    func takeBackAuthority(session:PlaySession,capturedAt:Double)->PhysicalGuidanceCoordinator.TakeBackAuthority? {
        control.inspect {$0.takeBackAuthority(session:session,capturedAt:capturedAt,now:control.uptime(),wall:control.wallTime())}
    }
    func permitsDeparture(_ estimate:ClockPressEstimate,through stamp:Double,epoch:UUID,context:String?)->Bool {
        control.inspect { state in
            state.permitsDeparture(estimate,through:stamp,now:control.uptime(),wall:control.wallTime(),
                                   epoch:epoch,context:context)
        }
    }
    func acceptsObservation(capturedAt:Double,now:Double,requireDarkEvidence:Bool=false,
                            allowCurrentInvalidFrame:Bool=false)->Bool {
        if control.automatic {
            let (accepted,view)=control.synchronize {
                let accepted=control.acceptsObservation(capturedAt:capturedAt,now:now,requireDarkEvidence:requireDarkEvidence,
                    allowCurrentInvalidFrame:allowCurrentInvalidFrame)
                return (accepted,control.view())
            }
            apply(view)
            return accepted
        }
        let (accepted,enabled)=control.inspect {
            ($0.acceptsObservation(capturedAt:capturedAt,now:now,requireDarkEvidence:requireDarkEvidence,wall:control.wallTime()),$0.enabled)
        }
        if accepted,!enabled {send(.consumedDarkObservation(capturedAt:capturedAt,now:now))}
        return accepted
    }
    func tick() {send(.tick)}
    func workerPublicationTicket(frame:PhysicalLaserFrameBroker.Frame?,cameraID:String,context:String,
                                 reference:BoardCalibration?,alignmentNeedsRecovery:Bool)->PhysicalLaserFrameBroker.WorkerTicket? {
        control.inspect { coordinator in
            guard coordinator.mayPublishFrames,let frame,
                  var ticket=frames.workerTicket(frame:frame,cameraID:cameraID,context:context,reference:reference,
                    alignmentNeedsRecovery:alignmentNeedsRecovery,capturedAfterUptime:coordinator.cameraScopeBeganAt)
                    else {return nil}
            ticket.darkStandby=coordinator.shadowHolding
            if context==coordinator.cameraContext {ticket.approachSequence=coordinator.approachSequence}
            if let scope=coordinator.dotScope,scope.context==context,scope.epoch==frame.streamEpoch {
                ticket.placementScope=scope
            }
            if coordinator.localCueEligible,context==coordinator.cameraContext {
                ticket.placementProof=coordinator.dotProof
                ticket.stationaryCueSequence=coordinator.sequence
                if !alignmentNeedsRecovery,!ticket.darkStandby,
                   ticket.placementScope?.sequence==coordinator.sequence {
                    ticket.poseSchedulingCutoff=coordinator.poseSchedulingCutoff
                }
            }
            return ticket
        }
    }
    func publishFrame(_ image:CGImage,frame:PhysicalLaserFrameBroker.Frame?,cameraID:String,
                      context:String,reference:BoardCalibration?,current:BoardCalibration?,hand:Bool?,aligned:Bool) {
        guard control.inspect({$0.mayPublishFrames}),let frame else {return}
        frames.offer(image,frame:frame,cameraID:cameraID,context:context,reference:reference,current:current,hand:hand,aligned:aligned)
    }
}


/// Encode once on the ordered control queue. The file worker receives the
/// very same bytes (or encoding error), never a callback that can resend them.
struct LaserRequestPublication {
    typealias Request=PhysicalGuidanceContract.Request
    let request:Request
    let payload:Result<Data,Error>

    init(_ request:Request) {
        self.request=request
        payload=Result {try JSONEncoder().encode(request)}
    }

    // Called only after the publish effect passes its current-scope check.
    // The single nonblocking socket attempt is independent of mirror progress.
    func submit(to mirror:LatestFileExchange<Self>,sendLive:(Data)->Bool) {
        if case let .success(bytes)=payload {
            let sent=sendLive(bytes)
            if let trace=PhysicalLatencyTrace.shared {
                let wall=PhysicalBridgeClock.now()
                trace.record("request_live_dispatch",fields:[
                    "producer":request.producer.uuidString,"sequence":String(request.sequence),
                    "action":request.action,"sent":String(sent)],metrics:[
                    "decisionAgeSeconds":wall-request.sentAtUnix,
                    "remainingLeaseSeconds":request.expiresAtUnix-wall])
            }
        }
        mirror.submit(self)
    }
}

/// Automatic control owns all mutable reducer and transport state on one
/// dispatch queue. The manual mode uses the same state machine and mailbox
/// inline for deterministic fixtures with synchronous injected clocks and IO.
private final class PhysicalGuidanceControl: @unchecked Sendable {
    typealias Coordinator=PhysicalGuidanceCoordinator
    typealias HardFault=PhysicalGuidanceContract.HardFault
    typealias Target=PhysicalGuidanceContract.Target
    typealias Request=PhysicalGuidanceContract.Request
    typealias DriverStatus=PhysicalGuidanceContract.DriverStatus

    struct ViewState:Equatable, Sendable {
        var revision:UInt64=0
        let enabled:Bool,message:String,suppressed:Bool,standbyEnabled:Bool
        let motorMessage:String,temperatureMessage:String,standbyAvailable:Bool,holdingInterrupted:Bool
        let controllerResetRequired:Bool,gameFaultNeedsRecheck:Bool,physicalOffCameraReady:Bool
        let recoveringCamera:Bool,interrupted:Bool
        var shadowHolding:Bool = false
    }
    enum Notification {
        case published(Request),indicated(Target),hardFault(HardFault)
    }
    struct PendingEffect {
        let sequence:Int
        let epoch:UUID
        let effect:Coordinator.Effect
    }

    private let queue=DispatchQueue(label:"PhysicalGo.guidanceControl",qos:.userInitiated)
    let automatic:Bool
    let uptime:()->Double
    let wallTime:()->Double
    private let directory:URL
    private let frames:PhysicalLaserFrameBroker
    private let producer:UUID
    private let dotMonitor=VerifiedDotMonitor()
    private let coordinator:Coordinator
    private var timer:DispatchSourceTimer?
    private let pausedDemandQueue=DispatchQueue(label:"PhysicalGo.pausedImageDemand",qos:.utility)
    private var pausedDemandTimer:DispatchSourceTimer?
    private var pausedDemandGeneration:UInt64=0
    private var pausedImageIdleAllowed=false
    private var scheduledTick:Double?
    private var draining=false
    private var events=[Coordinator.Event]()
    private var effects=[PendingEffect]()
    private var lastStatusBytes:Data?
    private var lastLiveStatusInvalidated=false
    private var lastStatusProvenance:FileReadProvenance?
    private var lastDriver:DriverStatus?
    private var lastLatencyDriverKey:String?
    private var viewRevision:UInt64=0
    private var lastView:ViewState?
    private var uiScheduled=false
    private var pendingPublication:PendingEffect?
    private var pendingIndication:PendingEffect?
    private var pendingHardFault:PendingEffect?
    // Installed once before the automatic control queue receives any work.
    var scheduleUI:(@Sendable ()->Void)?

    init(directory:URL,frames:PhysicalLaserFrameBroker,producer:UUID,automatic:Bool,
         wallTime:@escaping ()->Double,uptime:@escaping ()->Double) {
        self.directory=directory;self.frames=frames;self.producer=producer
        self.automatic=automatic;self.wallTime=wallTime;self.uptime=uptime
        coordinator=Coordinator(producer:producer,streamEpoch:frames.streamEpoch,automatic:automatic)
        if automatic {
            // Hand manifests are offered after receiveSafety, outside the
            // broker lock. Join that decision before reading its proof.
            frames.setDotLookup { [dotMonitor,queue] frame,context,pose in
                queue.sync {dotMonitor.receipt(frame:frame,context:context,now:uptime(),pose:pose)}
            }
        }
    }

    deinit {
        timer?.cancel()
        pausedDemandTimer?.cancel()
        recoveryWake?.cancel()
        fileExchangeStorage?.close()
        liveExchange?.close()
    }

    func synchronize<T>(_ body:()->T)->T {automatic ? queue.sync(execute:body):body()}
    func inspect<T>(_ body:(Coordinator)->T)->T {synchronize {body(coordinator)}}

    func setPausedImageIdleAllowed(_ allowed:Bool) {
        pausedImageIdleAllowed=allowed
        refreshPausedImageDemand()
    }

    private func refreshPausedImageDemand() {
        guard automatic else {return}
        guard pausedImageIdleAllowed,coordinator.mayIdleBulkImagePublication else {
            if let pausedDemandTimer {
                pausedDemandTimer.cancel()
                self.pausedDemandTimer=nil
                pausedDemandGeneration &+= 1
                frames.setBulkImagePublication(true,capturedAfterUptime:uptime())
            }
            return
        }
        guard pausedDemandTimer==nil else {return}
        pausedDemandGeneration &+= 1
        let generation=pausedDemandGeneration, directory=frames.directory
        let deliveries=LatestCameraDelivery<Bool>()
        let deliveryGeneration=deliveries.generation
        let timer=DispatchSource.makeTimerSource(queue:pausedDemandQueue)
        timer.schedule(deadline:.now(),repeating:.milliseconds(100),leeway:.milliseconds(10))
        timer.setEventHandler { [weak self] in
            let demanded=PausedImageDemand.hasDemand(at:directory)
            guard deliveries.offer(demanded,generation:deliveryGeneration) else {return}
            self?.queue.async { [weak self] in
                guard let self,self.pausedDemandGeneration==generation,
                      let demanded=deliveries.take(generation:deliveryGeneration) else {return}
                self.frames.setBulkImagePublication(demanded,capturedAfterUptime:self.uptime())
            }
        }
        pausedDemandTimer=timer
        timer.resume()
    }

    func acceptsObservation(capturedAt:Double,now:Double,requireDarkEvidence:Bool,allowCurrentInvalidFrame:Bool)->Bool {
        let now=max(now,uptime())
        let accepted=coordinator.acceptsObservation(capturedAt:capturedAt,now:now,
            requireDarkEvidence:requireDarkEvidence,wall:wallTime(),allowCurrentInvalidFrame:allowCurrentInvalidFrame)
        if accepted,!coordinator.enabled,!allowCurrentInvalidFrame {
            send([.consumedDarkObservation(capturedAt:capturedAt,now:now)])
        }
        return accepted
    }

    func observeDot(_ image:CGImage,ticket:PhysicalLaserFrameBroker.WorkerTicket,calibration:BoardCalibration) {
        guard automatic,let change=dotMonitor.observe(image,frame:ticket.frame,context:ticket.context,
                                                     calibration:calibration) else {return}
        queue.async { [self] in send([.dotChanged(change)]) }
    }

    func hasSteadyPlacementCue(at stamp:Double)->Bool {
        inspect { state in
            state.localCueEligible && dotMonitor.matches(capturedAt:stamp,scope:state.dotScope,proof:state.dotProof)
        }
    }

    // A cue can retire on this queue while the camera is working. Check
    // again here before applying a positive verdict and before publication.
    func admitSceneClear(frame:PhysicalLaserFrameBroker.Frame,scope:VerifiedDotMonitor.Scope,
                         proposal:CameraAnalysisPipeline.DarkProposal?=nil,
                         current:@escaping ()->Bool,accepted:@escaping ()->Void) {
        guard automatic else {return}
        queue.async { [self] in
            func valid(_ stage:String)->Bool {
                guard current() else {
                    frame.recordPrimaryRefusal(stage,"capture_scope")
                    return false
                }
                if let reason=coordinator.sceneRefusal(frame,scope:scope,now:uptime(),wall:wallTime()) {
                    frame.recordPrimaryRefusal(stage,reason.rawValue)
                    return false
                }
                return true
            }
            guard valid("before_control") else {return}
            send([.cameraFrame(frame,hand:false,valid:true,now:uptime(),context:scope.context,proposal:proposal)])
            guard valid("after_control") else {return}
            accepted()
        }
    }

    func receiveSafety(frame:PhysicalLaserFrameBroker.Frame,hand:Bool?,valid:Bool,context:String,
                       vision:CameraAnalysisPipeline.VisionRecovery,proposal:CameraAnalysisPipeline.DarkProposal?=nil) {
        guard automatic else {return}
        queue.async { [self] in
            let now=uptime()
            guard frame.streamEpoch==coordinator.streamEpoch,frame.streamEpoch==frames.streamEpoch,
                  (0..<1.5).contains(now-frame.capturedAtUptime) else {return}
            send([.cameraFrame(frame,hand:hand,valid:valid,now:now,context:context,vision:vision,proposal:proposal)])
        }
    }

    func receiveSupplementalSafety(_ image:CGImage,ticket:PhysicalLaserFrameBroker.WorkerTicket,
        evidence:CameraAnalysisPipeline.CameraSafety,calibration:BoardCalibration,sequence:Int,done:@escaping ()->Void) {
        guard automatic else {done();return}
        let queued=uptime()
        queue.async { [self] in
            let began=uptime(),frame=ticket.frame
            var outcome="scope_or_expiry"
            defer {
                PhysicalLatencyTrace.shared?.record("laser_stationary_safety_control",fields:[
                    "frameID":String(frame.frameID),"streamEpoch":frame.streamEpoch.uuidString,
                    "stationaryCueSequence":String(sequence),"outcome":outcome],metrics:[
                        "queueSeconds":began-queued,"controlSeconds":uptime()-began,
                        "captureAgeSeconds":uptime()-frame.capturedAtUptime])
                done()
            }
            func fresh()->Bool {
                coordinator.sequence==sequence &&
                    frame.streamEpoch==coordinator.streamEpoch && ticket.context==coordinator.cameraContext &&
                    frame.capturedAtUptime>=coordinator.cameraScopeBeganAt &&
                    frames.workerTicketIsCurrent(ticket,safetyOnly:true) &&
                    frame.freshPresentation(now:uptime(),wall:wallTime())
            }
            func current()->Bool {coordinator.localCueEligible && fresh()}
            let valid=evidence.brokerCalibration != nil && !evidence.exposureFailure &&
                evidence.lightingBlocked==false && !evidence.possibleBoardShift
            // Preserve a withheld verdict even if the transition to a
            // retained dark hold just invalidated the old cue ticket.
            if (!valid || evidence.handObstructed != false),frame.capturedAtUptime>=coordinator.cameraScopeBeganAt {
                coordinator.withholdTimedRecovery(point:sequence,epoch:frame.streamEpoch,context:ticket.context)
            }
            // An intact surface and the current spot can support only a
            // stationary renewal. Leave the hand result unknown. No clear
            // camera event, clock action, optical re-anchor or dark restart.
            if evidence.surfaceHoldOnly,valid,current() {
                if let change=dotMonitor.observe(image,frame:frame,context:ticket.context,calibration:calibration) {
                    send([.dotChanged(change)])
                    outcome="dot_changed"
                    return
                }
                if current(),let dot=dotMonitor.receipt(frame:frame,context:ticket.context,now:uptime()),
                   coordinator.acceptsSurfaceHold(frame,dot:dot,now:uptime(),wall:wallTime()) {
                    frames.offerStationarySafety(image,ticket:ticket,evidence:evidence,calibration:calibration,
                        producer:producer,sequence:sequence,dot:nil,surfaceHold:dot)
                    outcome="surface_hold_unknown_pose"
                    return
                }
            }
            if !evidence.surfaceHoldOnly,let prior=evidence.visionWaitPrior,evidence.delayedOnly {
                if current(),let change=dotMonitor.observe(image,frame:frame,context:ticket.context,calibration:calibration) {
                    send([.dotChanged(change)])
                    outcome="dot_changed"
                    return
                }
                if current(),let dot=dotMonitor.receipt(frame:frame,context:ticket.context,now:uptime()),
                   coordinator.admitVisionWait(prior,frame:frame,dot:dot,now:uptime(),wall:wallTime()) {
                    frames.offerStationarySafety(image,ticket:ticket,evidence:evidence,calibration:calibration,
                        producer:producer,sequence:sequence,dot:nil,visionWait:.init(prior:prior,dot:dot))
                    outcome="awaiting_vision"
                } else if frame.streamEpoch==coordinator.streamEpoch,ticket.context==coordinator.cameraContext,
                          frame.capturedAtUptime>=coordinator.cameraScopeBeganAt {
                    send([.cameraFrame(frame,hand:nil,valid:valid,now:uptime(),context:ticket.context,primary:false)])
                    frames.offerStationarySafety(image,ticket:ticket,evidence:evidence,calibration:calibration,
                        producer:producer,sequence:sequence,dot:nil)
                    outcome="vision_wait_denied"
                }
                return
            }
            func sample(_ applied:Bool)->Bool {
                valid && evidence.handObstructed==false && fresh() &&
                    coordinator.acceptsRenewalSample(frame,sequence:sequence,context:ticket.context,
                        now:uptime(),wall:wallTime(),applied:applied)
            }
            var checkedRenewal=false
            if !coordinator.localCueEligible,fresh(),
               coordinator.canPollStationaryStatus(sequence:sequence,epoch:frame.streamEpoch,context:ticket.context) {
                outcome="awaiting_current_status"
                if !valid || evidence.handObstructed != false {
                    // A late veto cannot be hidden behind a missing positive report.
                    guard coordinator.comparisonProof != nil else {return}
                    send([.cameraFrame(frame,hand:evidence.handObstructed,valid:valid,now:uptime(),
                        context:ticket.context,primary:false,proposal:evidence.darkProposal)])
                    frames.offerStationarySafety(image,ticket:ticket,evidence:evidence,
                        calibration:calibration,producer:producer,sequence:sequence,dot:nil)
                    outcome="renewal_veto"
                    return
                }
                let live=snapshot(readStatus:true)
                guard fresh(),coordinator.hasNewStationaryStatus(live,sequence:sequence,epoch:frame.streamEpoch,
                    context:ticket.context) || sample(false) else {return}
                send([.tick])
                checkedRenewal=true
                outcome="status_rechecked"
            }
            guard current() || sample(false) else {return}
            if let change=dotMonitor.observe(image,frame:frame,context:ticket.context,calibration:calibration) {
                send([.dotChanged(change)])
                outcome="dot_changed"
                return
            }
            guard current() || sample(false) else {return}
            let now=uptime()
            if checkedRenewal && dotMonitor.receipt(frame:frame,context:ticket.context,now:now,forRenewal:true)==nil {
                outcome="renewal_missing_comparison"
                return
            }
            send([.cameraFrame(frame,hand:evidence.handObstructed,valid:valid,now:now,
                context:ticket.context,primary:false,proposal:evidence.darkProposal)])
            // A disputed view belongs only to the indicated point. A refused
            // proposal cannot be sent as a clear renewal after retirement.
            if evidence.darkProposal?.finding == .remoteStructureIntact,!current() {return}
            // Preserve even a veto which just changed the request revision.
            // Advancing a clear lease requires the original stationary scope.
            if valid,evidence.handObstructed==false,!current() {
                guard sample(true),let proof=coordinator.comparisonProof,
                      let reference=dotMonitor.receipt(frame:frame,context:ticket.context,now:uptime(),forRenewal:true),
                      reference.sequence==sequence,reference.referenceFrame==proof.id,
                      reference.referenceUptime==proof.capturedAt else {return}
                frames.offerStationarySafety(image,ticket:ticket,evidence:evidence,
                    calibration:calibration,producer:producer,sequence:sequence,dot:nil,
                    renewalReference:reference)
                outcome="renewal_sample_offered"
                return
            }
            outcome=checkedRenewal ? "renewal_applied":"verdict_applied"
            let receipt=dotMonitor.receipt(frame:frame,context:ticket.context,now:uptime(),pose:evidence.stationaryHandPose)
            frames.offerStationarySafety(image,ticket:ticket,evidence:evidence,
                calibration:calibration,producer:producer,sequence:sequence,dot:receipt)
        }
    }

    func invalidateWorkerCamera() {
        guard automatic else {return}
        queue.async { [self] in send([.invalidateCamera("capture stream ended")]) }
    }
    var firstHealthSnapshotURL:URL {
        directory.appendingPathComponent("first-health-\(producer.uuidString).json")
    }
    private lazy var firstHealthWriter:FirstHealthSnapshotWriter = {
        let destination=firstHealthSnapshotURL
        return FirstHealthSnapshotWriter(write:{data in
            try FirstHealthSnapshotWriter.persist(data,to:destination)
        },completed:{error in
            if let error {PhysicalLatencyTrace.shared?.record("first_health_snapshot_write_failed",
                fields:["error":String(describing:error)])}
        })
    }()
    private var liveExchange:LaserLiveExchange?
    // Coalesce arrival bursts to one pending bit. A delayed handler can
    // inspect only the current live mailbox; never replay a queued report.
    private var recoveryWake:DispatchSourceUserDataOr?
    private func checkRecoveryStatus() {
        guard automatic,!draining,coordinator.mayWakeRecovery,
              let liveExchange,case .received(.some(_))=liveExchange.latestStatus else {return}
        send([.tick],recoveryHint:true)
    }
    private var fileExchangeStorage:LatestFileExchange<LaserRequestPublication>?
    private var fileExchange:LatestFileExchange<LaserRequestPublication> {
        if let existing=fileExchangeStorage {return existing}
        let directory=self.directory
        let wake=DispatchSource.makeUserDataOrSource(queue:queue)
        wake.setEventHandler { [weak self] in self?.checkRecoveryStatus() }
        wake.activate()
        recoveryWake=wake
        let live=LaserLiveExchange(directory:directory,imageProvider:{ [weak frames] in
            frames?.fullImageSnapshot()
        },recoveryHint:{wake.or(data:1)})
        liveExchange=live
        frames.setLiveSafetyPublisher { [weak live] bytes in
            live?.publish(bytes,on:.safety)
        }
        frames.setStationarySafetyPublisher { [weak live] bytes in
            live?.publish(bytes,on:.stationarySafety)
        }
        let exchange=LatestFileExchange<LaserRequestPublication>(pollingInterval:0.1,read:{
            if let live,case .received=live.latestStatus {return nil}
            let began=ProcessInfo.processInfo.systemUptime
            let data=try? Data(contentsOf:directory.appendingPathComponent("status.json"))
            let duration=ProcessInfo.processInfo.systemUptime-began
            if duration>=0.02 {PhysicalLatencyTrace.shared?.record("bridge_status_read",metrics:["readSeconds":duration])}
            return data
        },write:{publication in
            try Self.writeRequest(publication,directory:directory)
        },completed:{[weak self] publication,error in
            let request=publication.request
            let message=error?.localizedDescription
            self?.queue.async { [weak self] in self?.send([.publicationCompleted(request,error:message)]) }
        })
        fileExchangeStorage=exchange
        return exchange
    }
    private static func writeRequest(_ publication:LaserRequestPublication,directory:URL)throws {
        let request=publication.request
        let began=ProcessInfo.processInfo.systemUptime
        // Preserve the control decision's sent/expiry times, even if IO is
        // delayed. The driver independently rejects expired requests.
        let bytes=try publication.payload.get()
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
        try EphemeralAtomicFile.write(bytes,to:directory.appendingPathComponent("request.json"))
        let publishedAt=PhysicalBridgeClock.now()
        PhysicalLatencyTrace.shared?.record("request_published",fields:[
            "producer":request.producer.uuidString,"sequence":String(request.sequence),
            "streamEpoch":request.streamEpoch?.uuidString ?? "none","action":request.action,"reason":request.reason],metrics:[
                "writeSeconds":ProcessInfo.processInfo.systemUptime-began,
                "decisionAgeSeconds":publishedAt-request.sentAtUnix,
                "remainingLeaseSeconds":request.expiresAtUnix-publishedAt])
    }
    private func snapshot(readStatus:Bool)->PhysicalGuidanceCoordinator.Input {
        if readStatus {
            let began=ProcessInfo.processInfo.systemUptime
            lastLiveStatusInvalidated=false
            if automatic {
                let exchange=fileExchange
                // This lookup is independent of any already-blocked file read.
                if let liveExchange,case let .received(bytes)=liveExchange.latestStatus {
                    lastStatusBytes=bytes;lastStatusProvenance=nil
                    // The live receiver already discarded any rejected payload.
                    lastLiveStatusInvalidated=bytes==nil
                } else {
                    let value=exchange.latestWithProvenance()
                    lastStatusBytes=value.data;lastStatusProvenance=value.provenance
                }
            } else {lastStatusBytes=try? Data(contentsOf:directory.appendingPathComponent("status.json"));lastStatusProvenance=nil}
            lastDriver=lastStatusBytes.flatMap {try? JSONDecoder().decode(DriverStatus.self,from:$0)}
            if lastDriver?.clockOriginUS != PhysicalBridgeClock.origin {lastDriver=nil}
            if let trace=PhysicalLatencyTrace.shared {
                let d=lastDriver
                let source=d?.opticalEvidence.map{String($0.frameID)} ?? "none"
                let readOutcome=PhysicalGuidanceCoordinator.Input.statusReadOutcome(
                    driver:d,bytes:lastStatusBytes,liveInvalidated:lastLiveStatusInvalidated)
                let key="\(readOutcome)/\(source)/\(d?.producer.uuidString ?? "none")/\(d?.sequence ?? -1)/\(d?.state ?? "unavailable")/\(d?.reasonCode ?? "")/\(d?.illuminationConfirmed == true)"
                let duration=ProcessInfo.processInfo.systemUptime-began
                if key != lastLatencyDriverKey || duration>=0.02 {
                    trace.record("driver_status_observed",fields:["producer":d?.producer.uuidString ?? producer.uuidString,
                        "opticalSource":source,"sequence":String(d?.sequence ?? -1),"state":d?.state ?? "unavailable",
                        "reason":d?.reasonCode ?? "none","readOutcome":readOutcome,"illuminationConfirmed":String(d?.illuminationConfirmed == true)],
                        metrics:["readSeconds":duration,"statusWallAgeSeconds":d.map {wallTime()-$0.updatedAtUnix} ?? -1])
                    lastLatencyDriverKey=key
                }
            }
        }
        return .init(now:uptime(),wall:wallTime(),driver:lastDriver,streamEpoch:frames.streamEpoch,
            frameAuthorityActive:frames.hasRevocableFrames,statusBytes:lastStatusBytes,provenance:lastStatusProvenance,
            liveStatusInvalidated:lastLiveStatusInvalidated,tracing:PhysicalLatencyTrace.shared != nil)
    }

    @discardableResult func send(_ incoming:[Coordinator.Event],manualView:((ViewState)->Void)?=nil,
                                 manualEffect:((Notification)->Void)?=nil,recoveryHint:Bool=false)->Bool {
        var wake=recoveryHint
        if automatic {dispatchPrecondition(condition:.onQueue(queue))}
        events.append(contentsOf:incoming)
        guard !draining else {return false}
        draining=true;defer {draining=false}
        var confirmed=false
        while !events.isEmpty || !effects.isEmpty {
            if !events.isEmpty {
                let next=events.removeFirst()
                let readStatus:Bool
                switch next {
                case .frame,.resetHandEvidence,.restoreFault,.confirmPhysicalOFF,.publicationCompleted,.consumedDarkObservation,.indicationDelivered,.hardFaultDelivered:readStatus=false
                case .enabled(true):readStatus=true
                default:readStatus=coordinator.requiresDriverObservation
                }
                let previousSequence=coordinator.sequence,previousEpoch=coordinator.streamEpoch
                var state:Coordinator.Input
                var wakeStage:String?
                if wake {
                    wake=false
                    // Read the same authoritative live snapshot as an ordinary tick.
                    // A superseding status must qualify on its own. Rejected hints
                    // cannot change the cached input seen by unrelated events.
                    let saved=(lastDriver,lastStatusBytes,lastStatusProvenance,lastLiveStatusInvalidated)
                    state=snapshot(readStatus:true)
                    guard let stage=coordinator.acceptRecoveryWake(state) else {
                        (lastDriver,lastStatusBytes,lastStatusProvenance,lastLiveStatusInvalidated)=saved
                        continue
                    }
                    wakeStage=stage
                } else {state=snapshot(readStatus:readStatus)}
                // While lit, sample the live exchange on queued N11 events
                // too. A renewal can be overwritten before the next tick.
                // Use normal status processing while the old report is current.
                // Once expired, only a proven overlapping renewal can replace it.
                if !readStatus, coordinator.observingN11,
                   let old=state.driver, old.illuminationConfirmed==true,
                   old.mode=="hardware", old.schemaVersion==2,
                   old.sequence==coordinator.sequence, old.producer==producer,
                   old.capabilities?.contains("lightExpiryV1")==true,
                   let window=old.lightWindow,
                   old.lightWindowCurrent(now:window.publishedAtUptime,wall:old.updatedAtUnix) {
                    let expired = !old.lightWindowCurrent(now:state.now,wall:state.wall)
                    let latest=snapshot(readStatus:true)
                    if !expired, old.lightWindowCurrent(now:latest.now,wall:latest.wall) {
                        state=latest
                    } else {
                        var renewed=false
                        if let d=latest.driver, d.mode==old.mode, d.schemaVersion==old.schemaVersion,
                           d.producer==old.producer, d.sequence==old.sequence,
                           d.streamEpoch==old.streamEpoch, d.streamEpoch==state.streamEpoch,
                           d.playSession==old.playSession, d.cameraContext==old.cameraContext,
                           d.setupId==old.setupId, d.thermal?.controllerSession==old.thermal?.controllerSession,
                           d.thermal?.controllerGeneration==old.thermal?.controllerGeneration,
                           d.illuminationConfirmed==true, d.laserOn, d.requiresNewRevision != true, d.reasonCode==nil,
                           d.capabilities?.contains("lightExpiryV1")==true, let nextWindow=d.lightWindow,
                           nextWindow.publishedAtUptime>window.publishedAtUptime,
                           nextWindow.publishedAtUptime<window.expiresAtUptime,
                           d.updatedAtUnix>old.updatedAtUnix, d.updatedAtUnix<window.expiresAtUnix,
                           d.lightWindowCurrent(now:latest.now,wall:latest.wall) {
                            state=latest
                            renewed=true
                        }
                        // Otherwise the original expired input triggers the normal stop.
                        PhysicalLatencyTrace.shared?.record("n11_cached_light_recheck",
                            fields:["sequence":String(old.sequence),"renewed":String(renewed)],
                            metrics:["oldExpiry":window.expiresAtUptime,"checked":latest.now,
                                     "newPublication":latest.driver?.lightWindow?.publishedAtUptime ?? -1])
                    }
                }
                var event=next
                if automatic,case let .cameraFrame(frame,hand,valid,_,context,_,primary,vision,proposal)=next,
                   valid,hand==true || proposal?.finding == .remoteStructureIntact {
                    if let renewal=coordinator.stationaryRenewal(in:state) {
                        dotMonitor.configure(coordinator.dotScope,proof:renewal)
                    }
                    // Keep one driver snapshot. Charge the comparison and
                    // status read to the original capture's freshness budget.
                    state=snapshot(readStatus:false)
                    let receipt=dotMonitor.receipt(frame:frame,context:context,now:state.now,pose:proposal?.pose)
                    event = .cameraFrame(frame,hand:hand,valid:valid,now:state.now,context:context,
                        stationaryDot:receipt,primary:primary,vision:vision,proposal:proposal)
                }
                if case let .cameraFrame(frame,_,_,_,_,_,primary,_,_)=event,!primary,
                   !frame.freshPresentation(now:uptime(),wall:wallTime()) {continue}
                let transition=coordinator.reduce(event,input:state,wakeStage:wakeStage)
                if automatic {
                    dotMonitor.configure(coordinator.dotScope,proof:coordinator.comparisonProof,
                        comparisonOnly:!coordinator.localCueEligible,handUntil:coordinator.handComparisonUntil)
                }
                confirmed = confirmed || transition.confirmedPhysicalOFF
                for effect in transition.effects {
                    if case let .resetFrames(epoch)=effect {frames.resetStream(to:epoch)}
                    else {effects.append(.init(sequence:transition.sequence,epoch:coordinator.streamEpoch,effect:effect))}
                }
                // Publish scheduling intent on the reducer queue, including
                // a fresh point after camera recovery. No wait for a driver
                // report or a trip through Main to refresh the template.
                if automatic {
                    frames.scheduleApproach(coordinator.approachSequence == nil ? nil:coordinator.dotScope)
                }
                if previousSequence != coordinator.sequence || previousEpoch != coordinator.streamEpoch {
                    fileExchangeStorage?.discardPendingWrite()
                }
                refreshPausedImageDemand()
                if let manualView {manualView(view())}
                else if updateView() {scheduleNotificationDelivery()}
            } else {
                perform(effects.removeFirst(),manualEffect:manualEffect)
            }
        }
        return confirmed
    }

    private func updateView()->Bool {
        let state=ViewState(enabled:coordinator.enabled,message:coordinator.message,
            suppressed:coordinator.suppressed,standbyEnabled:coordinator.standbyEnabled,
            motorMessage:coordinator.motorMessage,temperatureMessage:coordinator.temperatureMessage,
            standbyAvailable:coordinator.standbyAvailable,holdingInterrupted:coordinator.holdingInterrupted,
            controllerResetRequired:coordinator.controllerResetRequired,gameFaultNeedsRecheck:coordinator.gameFaultNeedsRecheck,
            physicalOffCameraReady:coordinator.physicalOffCameraReady(now:uptime()),
            recoveringCamera:coordinator.recoveringCamera,interrupted:coordinator.interrupted,
            shadowHolding:coordinator.shadowHolding)
        guard state != lastView else {return false}
        lastView=state;viewRevision &+= 1
        return true
    }

    func view()->ViewState {
        if lastView==nil || !automatic {_ = updateView()}
        var state=lastView!
        state.revision=viewRevision
        return state
    }

    private func scheduleNotificationDelivery() {
        guard !uiScheduled else {return}
        uiScheduled=true;scheduleUI?()
    }

    func takeUIUpdate()->(view:ViewState,effects:[PendingEffect]) {
        let pending=[pendingIndication,pendingHardFault,pendingPublication].compactMap {$0}
        pendingIndication=nil;pendingHardFault=nil;pendingPublication=nil;uiScheduled=false
        return (view(),pending)
    }

    private func current(_ request:Request)->Bool {
        request.producer==producer && request.sequence==coordinator.sequence &&
            request.streamEpoch==coordinator.streamEpoch && request.action==coordinator.phase.action
    }

    func admitNotification(_ pending:PendingEffect)->Notification? {
        switch pending.effect {
        case let .published(request):
            return current(request) ? .published(request):nil
        case let .indicated(target):
            guard pending.sequence==coordinator.sequence,pending.epoch==coordinator.streamEpoch,
                  coordinator.audibleTarget(now:uptime(),wall:wallTime())==target,
                  coordinator.needsIndicationCue(target) else {return nil}
            let event=Coordinator.Event.indicationDelivered(target,sequence:pending.sequence)
            if automatic {send([event])} else {events.append(event)}
            return .indicated(target)
        case let .hardFault(event):
            // The fault itself may advance request sequence/epoch when it
            // revokes the output. Validate the reducer's latched fault identity.
            guard coordinator.shouldDeliverHardFault(event) else {return nil}
            let delivered=Coordinator.Event.hardFaultDelivered(event)
            if automatic {send([delivered])} else {events.append(delivered)}
            return .hardFault(event)
        default:return nil
        }
    }

    private func setTimer() {
        guard automatic,coordinator.timerRequested else {
            timer?.cancel();timer=nil;scheduledTick=nil;return
        }
        guard timer==nil else {return}
        let timer=DispatchSource.makeTimerSource(queue:queue)
        timer.schedule(deadline:.now()+0.2,repeating:0.2)
        scheduledTick=uptime()+0.2
        timer.setEventHandler { [weak self] in
            guard let self else {return}
            let now=self.uptime()
            if let scheduled=self.scheduledTick {
                self.scheduledTick=scheduled+max(1,floor((now-scheduled)/0.2)+1)*0.2
                PhysicalLatencyTrace.shared?.record("guidance_control_tick",fields:["sequence":String(self.coordinator.sequence)],
                    metrics:["scheduledUptime":scheduled,"actualUptime":now,"delaySeconds":now-scheduled])
            }
            self.send([.tick])
        }
        self.timer=timer;timer.resume()
    }

    private func perform(_ pending:PendingEffect,manualEffect:((Notification)->Void)?) {
        switch pending.effect {
        case .resetFrames:preconditionFailure("Frame authority effects are committed during reduction")
        case .timer:setTimer()
        case .reader:
            if automatic {
                if coordinator.readerRequested {fileExchange.resumeReading()}else {fileExchangeStorage?.stopReading()}
            }
        case let .publish(request):
            guard current(request) else {return}
            let publication=LaserRequestPublication(request)
            if automatic {
                // Accessing fileExchange also initializes the live transport.
                publication.submit(to:fileExchange) {liveExchange?.publish($0,on:.request) ?? false}
            } else {
                do {try Self.writeRequest(publication,directory:directory);events.append(.publicationCompleted(request,error:nil))}
                catch {events.append(.publicationCompleted(request,error:error.localizedDescription))}
            }
        case .published,.indicated,.hardFault:
            if let manualEffect {
                if let notification=admitNotification(pending) {manualEffect(notification)}
            } else {
                switch pending.effect {
                case .published:pendingPublication=pending
                case .indicated:pendingIndication=pending
                case .hardFault:pendingHardFault=pending
                default:break
                }
                scheduleNotificationDelivery()
            }
        case let .healthSnapshot(snapshot):
            firstHealthWriter.submit {
                let encoder=JSONEncoder()
                encoder.nonConformingFloatEncodingStrategy = .convertToString(positiveInfinity:"Infinity",negativeInfinity:"-Infinity",nan:"NaN")
                return try encoder.encode(snapshot)
            }
        case let .trace(name,fields,metrics):PhysicalLatencyTrace.shared?.record(name,fields:fields,metrics:metrics)
        }
    }
}
