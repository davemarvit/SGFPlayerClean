import Foundation

/// One synchronous owner for native guidance decisions. All changing inputs enter
/// reduce(); it performs no IO, timers, callbacks or actor hops. Its committed
/// phase selects the wire action; the adapter executes returned effects afterward.
final class PhysicalGuidanceCoordinator {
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

    enum Phase:Equatable {
        case disabled
        case waitingForOFF(String)
        case waitingForEvidence(String)
        case recovering(String)
        case cameraRecovery(Target)
        case standby(retainOnly:Bool)
        case aiming(Target)
        case indicating(Target)
        case stopped(String)
        var action:String {
            switch self {case .aiming,.indicating:return "point";case .standby,.cameraRecovery:return "standby";default:return "off"}
        }
    }
    enum Verification {
        case empty,move,centering,capture,calibration
        case timedVacancy(Target,PhysicalLaserFrameBroker.Frame)
    }
    typealias StationaryDot=PhysicalLaserFrameBroker.StationaryDot
    // Flight of one diagnostic cue. It can only narrow the normal gameplay
    // permissions. All timing decisions run here, independently of SwiftUI.
    private struct N11Trial {
        let target: Target
        let context: String
        let epoch: UUID
        let began: Double
        let wall: Double
        var pointRevision: Int?
    }
    private var n11: N11Trial?
    var observingN11: Bool { n11 != nil }
    var waitingForInitialN11View:Bool {
        n11 != nil && n11?.pointRevision == nil && lastAction=="off" &&
        targetEmptyAt==nil && !mayHaveMotorSession && !closingStandby && standbyFault==nil
    }
    private(set) var n11Result: String?
    // Historical UI result only. Never read by admission or renewal.
    private(set) var n11OffConfirmed=false
    private var n11Closing=false

    enum Event {
        case beginN11(Target, context:String), stopN11
        case restoreFault(String),standby(Bool),playSession(PlaySession?),enabled(Bool)
        case target(Target?,allowTargetlessStandby:Bool=false)
        case prepareAlignment(session:UUID,moveNumber:Int,size:Int),clearAlignment
        case camera(hand:Bool?,valid:Bool,capturedAt:Double,now:Double,context:String)
        case cameraFrame(PhysicalLaserFrameBroker.Frame,hand:Bool?,valid:Bool,now:Double,context:String,stationaryDot:StationaryDot?=nil,primary:Bool=true,vision:CameraAnalysisPipeline.VisionRecovery = .unavailable,proposal:CameraAnalysisPipeline.DarkProposal?=nil)
        case dotChanged(VerifiedDotMonitor.Change)
        case verify(Verification,capturedAt:Double,now:Double)
        case resetHandEvidence,resetSetup,invalidateCamera(String),streamChanged,frame(PhysicalLaserFrameBroker.Frame?)
        case suppress(String),showAgain,confirmPhysicalOFF(PlaySession),tick
        case acceptedPoint(Target)
        case capturePlacementConfirmed(Target,capturedAt:Double,now:Double)
        case publicationCompleted(Request,error:String?)
        case consumedDarkObservation(capturedAt:Double,now:Double)
        case indicationDelivered(Target,sequence:Int)
        case hardFaultDelivered(HardFault)
    }
    struct Input {
        let now:Double,wall:Double
        let driver:DriverStatus?
        let streamEpoch:UUID,frameAuthorityActive:Bool
        let statusBytes:Data?
        let provenance:FileReadProvenance?
        var liveStatusInvalidated=false
        var tracing:Bool=false
        var statusReadOutcome:String {
            Self.statusReadOutcome(driver:driver,bytes:statusBytes,liveInvalidated:liveStatusInvalidated)
        }
        static func statusReadOutcome(driver:DriverStatus?,bytes:Data?,liveInvalidated:Bool)->String {
            if driver != nil {return "decoded"}
            if bytes != nil {return "undecodable"}
            return liveInvalidated ? "live_invalidated":"missing"
        }
    }
    enum Effect {
        case resetFrames(UUID),timer(Bool),reader(Bool)
        case publish(Request),published(Request),indicated(Target),hardFault(HardFault)
        case healthSnapshot(FirstHealthSnapshot)
        case trace(String,fields:[String:String],metrics:[String:Double])
    }
    struct Transition {
        let serial:UInt64
        let sequence:Int
        let effects:[Effect]
        let confirmedPhysicalOFF:Bool
    }
    private(set) var phase=Phase.disabled
    private(set) var transitionSerial:UInt64=0
    private var effects=[Effect]()
    private var dirty=false
    private var hasPendingPublication=false
    private var timerActive=false
    var timerRequested:Bool {timerActive}
    var setupResetIsIdle: Bool {
        !requiresDriverObservation && playSession == nil && target == nil && alignmentPreparation == nil
    }
    var requiresDriverObservation:Bool {enabled || mayHaveIlluminated || mayHaveMotorSession || awaitingFaultResume || timerActive || hasPendingPublication}
    private(set) var readerRequested=false
    // A fault recheck followed by Disable still needs new camera metadata so
    // the host can attach a current-epoch watermark to its actual OFF receipt.
    // This grants observation publication only; output authority stays disabled.
    var mayPublishFrames:Bool {enabled || mayHaveIlluminated || mayHaveMotorSession || awaitingFaultResume}
    private var verifiedIdleImageOFF:(epoch:UUID,context:String,sequence:Int)?
    /// Historical OFF can suppress optional writes after its producer closes.
    /// It never participates in control, camera, or optical admission.
    var mayIdleBulkImagePublication:Bool {
        idleImageOFFScope && !mayHaveMotorSession && !closingStandby &&
        verifiedIdleImageOFF?.epoch==streamEpoch && verifiedIdleImageOFF?.context==cameraContext
    }
    private var idleImageOFFScope:Bool {
        enabled && lastAction=="off" && playSession==nil && target==nil && alignmentPreparation==nil &&
        !awaitingFaultResume && !gameFaultNeedsRecheck && !controllerResetRequired &&
        !transientRecovery.isPending && unresolvedLinkLoss==nil && standbyLinkRecovery==nil
    }
    private func updateIdleImageOFF(driver:DriverStatus?,wall:Double) {
        guard idleImageOFFScope,let context=cameraContext else {verifiedIdleImageOFF=nil;return}
        if verifiedIdleImageOFF?.epoch != streamEpoch || verifiedIdleImageOFF?.context != context {
            verifiedIdleImageOFF=nil
        }
        if input.liveStatusInvalidated || driver==nil && input.statusBytes != nil {
            verifiedIdleImageOFF=nil;return
        }
        guard let driver else {return}
        let age=wall-driver.updatedAtUnix
        guard driver.producer==producer,age.isFinite,age>=0 else {verifiedIdleImageOFF=nil;return}
        guard age<PhysicalGuidanceContract.driverStatusMaxAgeSeconds else {return}
        let electricallyOff=driver.mode=="hardware" && driver.state=="off" && !driver.laserOn &&
            driver.illuminationConfirmed==false && driver.motorsHeld==false && driver.motorBusPowered==false
        if let receipt=verifiedIdleImageOFF,
           !electricallyOff || driver.sequence>=receipt.sequence &&
            (driver.cameraContext != context || driver.streamEpoch != streamEpoch || driver.playSession != nil) {
            verifiedIdleImageOFF=nil
        }
        if electricallyOff,fullOff(driver,wall:wall),driver.playSession==nil,
           driver.cameraContext==context,driver.streamEpoch==streamEpoch {
            verifiedIdleImageOFF=(streamEpoch,context,driver.sequence)
        }
    }
    private var frameAuthorityActive=false
    private(set) var streamEpoch:UUID
    private var clockNow:Double {input.now}
    private var clockWall:Double {input.wall}
    private var input:Input
    init(producer:UUID,streamEpoch:UUID,automatic:Bool) {
        self.producer=producer;self.streamEpoch=streamEpoch;self.automatic=automatic
        input=Input(now:0,wall:0,driver:nil,streamEpoch:streamEpoch,frameAuthorityActive:false,statusBytes:nil,provenance:nil)
    }
    func reduce(_ event:Event,input:Input,wakeStage:String?=nil)->Transition {
        let priorEpoch=streamEpoch
        let sessionWasAbsent=playSession == nil
        self.input=input;effects=[];dirty=false;transitionSerial &+= 1
        timeoutAtPoint=nil;appearanceAtPoint=nil
        let previousSequence=sequence
        cameraReviewSequence=nil
        if streamEpoch != input.streamEpoch {
            requireDark("camera_stream_changed")
            streamEpoch=input.streamEpoch;currentFrame=nil;cameraAt=nil;cameraHand=nil;clearAt=nil;targetEmptyAt=nil
            resetSafetyFrameScope()
            resetHandRecoveryEvidence();refreshManualDarkBarrier();sequence+=1
            if wireSchema==2 {latchStandby("camera_stream_changed")}
            if target != nil {suppressed=true;reason="camera_stream_changed"}
            requestReconcile()
        }
        frameAuthorityActive=input.frameAuthorityActive
        // Read once before any event changes the request revision.
        // The adapter has already compared this capture with the same
        // renewed source. Never relabel a receipt from the previous source.
        if case let .cameraFrame(frame,_,valid,_,context,comparison,_,_,_)=event,
           valid,context==cameraContext,frame.streamEpoch==streamEpoch,
           let comparison,let renewal=stationaryRenewal(in:input),
           comparison.sequence==sequence,comparison.referenceFrame==renewal.id,
           comparison.referenceUptime==renewal.capturedAt {
            dotProof=renewal
        }
        let previousDriver=driver
        driver=input.driver
        traceTransitionWake=input.tracing && wakeStage=="transition"
        if input.tracing,wakeStage=="hold" {traceReturn("wake","hold")}
        var confirmed=false
        switch event {
        case let .beginN11(point,context):
            beginN11(point,context:context)
        case .stopN11:
            stopN11("Stopped by operator")
        case let .restoreFault(reason):verifiedIdleImageOFF=nil;restoreGameFaultRequirement(reason)
        case let .standby(value):
            if value != standbyEnabled {verifiedIdleImageOFF=nil}
            setStandbyEnabled(value)
        case let .playSession(value):setPlaySession(value)
        case let .enabled(value):verifiedIdleImageOFF=nil;setEnabled(value)
        case let .target(value,allowTargetlessStandby):
            setTarget(value,allowTargetlessStandby:allowTargetlessStandby)
        case let .prepareAlignment(session,move,size):prepareAlignment(session:session,moveNumber:move,size:size)
        case .clearAlignment:clearAlignmentPreparation()
        case let .camera(hand,valid,capturedAt,now,context):
            if !valid || hand != false {requireDark(hand==true ? "hand":"camera_unverified")}
            observeCamera(hand:hand,valid:valid,capturedAt:capturedAt,now:now,context:context)
        case let .cameraFrame(frame,hand,valid,now,context,comparison,primary,vision,proposal):
            // Adjudicate before observeCamera can erase vacancy, clear the
            // current view or latch a stop. A positive hand stays positive.
            let allow=reviewFrameAlarm(frame,hand:hand,valid:valid,context:context,
                                       comparison:comparison,proposal:proposal)
            observeCameraFrame(frame,hand:hand,valid:valid && allow,now:now,context:context,
                               comparison:allow ? comparison:nil,primary:primary,vision:vision)
        case let .dotChanged(change):
            if change.scope==dotScope,change.proof==comparisonProof,change.frame.streamEpoch==streamEpoch,
               change.frame.frameID>change.proof.id,change.frame.capturedAtUptime>change.proof.capturedAt,
               (0..<0.2).contains(clockNow-change.frame.capturedAtUptime),change.scores.independentStop {
                if input.tracing {
                    effects.append(.trace("verified_dot_changed",fields:[
                        "sequence":String(sequence),"streamEpoch":streamEpoch.uuidString,
                        "referenceFrame":String(change.proof.id),"frameID":String(change.frame.frameID)],
                        metrics:["local":Double(change.scores.local),"broad":Double(change.scores.broad),
                                 "noise":Double(change.scores.noise),"peakX":Double(change.scores.peakX),
                                 "peakY":Double(change.scores.peakY),"peakR":Double(change.scores.peak.x),
                                 "peakG":Double(change.scores.peak.y),"peakB":Double(change.scores.peak.z)]))
                }
                requireDark("verified_dot_changed",frame:change.frame)
                suppress("verified_dot_changed")
            }
        case let .verify(kind,capturedAt,now):
            let checking=input.tracing && recoveryTrace?.verified==false && transientRecovery.isRetainedCameraPending
            defer {
                if checking,recoveryTrace?.verified==false {
                    switch kind {
                    case .empty,.timedVacancy:
                        let id=pairedClearFrame(capturedAt:capturedAt,now:clockNow)?.frameID
                        traceReturn("vacancy","rejected",frameID:id,capture:capturedAt)
                    default:break
                    }
                }
            }
            switch kind {
            case let .timedVacancy(target,frame):
                guard frame.capturedAtUptime==capturedAt,let d=driver,
                      timedFrame(capturedAt,now:max(clockNow,now),wall:clockWall,driver:d)==frame,
                      target==ordinaryAIPlacement else {break}
                verifyTarget(capturedAt:capturedAt,now:now,verifiedVacancy:true,timed:true)
            case .empty:verifyEmptyTarget(capturedAt:capturedAt,now:now)
            case .move:verifyMoveTarget(capturedAt:capturedAt,now:now)
            case .centering:verifyCenteringTarget(capturedAt:capturedAt,now:now)
            case .capture:verifyCaptureTarget(capturedAt:capturedAt,now:now)
            case .calibration:
                if target?.purpose == "adaptiveCalibration" {
                    verifyTarget(capturedAt:capturedAt,now:now)
                }
            }
        case .resetHandEvidence:
            resetHandRecoveryEvidence()
            // A reset cannot reuse an earlier clear observation. Only a
            // new pose/outline and vacancy pair can qualify after the reset.
            visionClearIDs.removeAll()
        case .resetSetup:
            if setupResetIsIdle {
                manualDarkBarrier=nil;calibrationCompletion=nil
                cameraContext=nil;cameraAt=nil;cameraHand=nil;clearAt=nil;targetEmptyAt=nil
                indicatedSession=nil;indicatedMoves.removeAll();blockedMove=nil
                transientRecovery.reduce(.cancel)
                resetHandRecoveryEvidence();resetFrameStream()
            }
        case .invalidateCamera:requireDark("camera_invalidated");invalidateCamera()
        case .streamChanged:requireDark("camera_stream_changed");cameraStreamChanged()
        case let .frame(frame):noteFrame(frame)
        case let .acceptedPoint(value):markAcceptedPoint(value)
        case let .capturePlacementConfirmed(value,capturedAt,now):
            if cameraHand==false,acceptsObservation(capturedAt:capturedAt,now:max(now,clockNow),requireDarkEvidence:true) {
                markAcceptedPoint(value,allowTargetlessStandby:true)
            }
        case let .suppress(reason):requireDark(reason);suppress(reason)
        case .showAgain:verifiedIdleImageOFF=nil;showAgain()
        case let .confirmPhysicalOFF(session):confirmed=confirmPhysicalLaserOff(session:session)
        case .tick:requestReconcile()
        case let .consumedDarkObservation(capturedAt,now):
            if !enabled,let driver,fullOff(driver,wall:clockWall),
               acceptsObservation(capturedAt:capturedAt,now:now) {
                mayHaveIlluminated=false;motorAdmission.reduce(.releasePossibleSession)
            }
        case let .hardFaultDelivered(event):
            if shouldDeliverHardFault(event) {notifiedHardFault=hardFaultIdentity(event)}
        case let .indicationDelivered(target,revision):
            if revision==sequence,self.target==target,phase.action=="point" {
                if indicatedSession != target.session {indicatedSession=target.session;indicatedMoves=[]}
                indicatedMoves.insert(target.id)
            }
        case let .publicationCompleted(request,error):
            if request.producer==producer,request.sequence==sequence,
               request.streamEpoch==streamEpoch,request.action==phase.action {
                if let error {driver=nil;message="Laser bridge unavailable: \(error)"}
                else {hasPendingPublication=false;effects.append(.published(request))}
            }
        }
        // A queued cancellation can invalidate an intent before its first IO
        // effect runs. Even without possible light or an active timer, its newer
        // OFF must be emitted; otherwise the adapter only drops the old request.
        if dirty {reconcile(previousDriver:previousDriver,force:hasPendingPublication && sequence != previousSequence)}
        if let trial=n11 {
            if let end=n11StopReason(trial,event:event) {
                // Drop any point/standby queued by this reduction before the
                // adapter sees it. Keep health evidence and teardown effects.
                effects.removeAll {
                    switch $0 { case .publish,.indicated: return true; default: return false }
                }
                stopN11(end)
                reconcile(previousDriver:driver,force:true)
            } else if lastAction=="point" {
                n11?.pointRevision=sequence
            }
        }
        updateComparisonSource()
        if input.tracing {traceReturnState()}
        // Resume may finish the save before another worker receives frame
        // authority. In that case setPlaySession cannot revoke it a second
        // time. Give the observer a positive, ordered record of this path.
        // This is diagnostic only. It neither issues nor renews a request.
        if input.tracing,sessionWasAbsent,case let .playSession(value)=event,
           let session=value,session==playSession,session.source=="ai",enabled,
           priorEpoch==streamEpoch,!input.frameAuthorityActive,target==nil,
           phase.action=="off",sequence==previousSequence+1 {
            effects.insert(.trace("camera_session_joined_without_frames",fields:[
                "producer":producer.uuidString,"streamEpoch":streamEpoch.uuidString,
                "session":session.session.uuidString,"source":session.source,"size":String(session.size),
                "previousSequence":String(previousSequence),"sequence":String(sequence)
            ],metrics:[:]),at:0)
        }
        if input.tracing,priorEpoch != streamEpoch {
            let trigger:String,cause:String
            switch event {
            case let .invalidateCamera(value):trigger="invalidateCamera";cause=String(String.UnicodeScalarView(value.unicodeScalars.prefix(96)))
            case .streamChanged:trigger="streamChanged";cause="camera stream"
            case .enabled:trigger="enabled";cause="guidance permission"
            case .playSession:trigger="playSession";cause="play session"
            case .consumedDarkObservation:trigger="consumedDarkObservation";cause="possible output cleared"
            default:trigger="coordinator";cause="lifecycle transition"
            }
            effects.append(.trace("camera_authority_epoch_changed",fields:[
                "oldEpoch":priorEpoch.uuidString,"newEpoch":streamEpoch.uuidString,
                "trigger":trigger,"cause":cause,"sequence":String(sequence)],metrics:[:]))
        }
        return Transition(serial:transitionSerial,sequence:sequence,effects:effects,confirmedPhysicalOFF:confirmed)
    }
    private func beginN11(_ point:Target,context:String) {
        guard n11==nil,!n11Closing,hasPairedCameraEvidence,idleImageOFFScope,standbyEnabled,!closingStandby,!mayHaveMotorSession,
              standbyFault==nil,standbyAvailable,context==cameraContext,
              point.source=="ai",point.size==19,point.black,point.moveNumber==177,
              point.row==12,point.col==10,point.purpose==nil,
              point.decisionReceivedAtUnix.isFinite,point.decisionReceivedAtUnix>0,point.decisionReceivedAtUnix<=clockWall,
              let driver,driver.mode=="hardware",driver.playSession==nil,
              driver.capabilities?.contains("darkMotorStandbyV1")==true,
              driver.requiresNewRevision != true,driver.reasonCode != "controller_fault",
              driver.motorsHeld != true,driver.motorBusPowered != true,fullOff(driver,wall:clockWall),
              let frame=currentFrame,frame.streamEpoch==streamEpoch,frame.capturedAtUptime==clearAt,
              frame.freshPresentation(now:clockNow,wall:clockWall),cameraHand==false else { return }
        setPlaySession(.init(source:"ai",session:point.session,size:19))
        setTarget(point)
        n11OffConfirmed=false
        n11Result=nil
        n11=N11Trial(target:point,context:context,epoch:streamEpoch,began:clockNow,wall:clockWall)
    }

    private func n11StopReason(_ trial:N11Trial,event:Event)->String? {
        guard (0..<30).contains(clockNow-trial.began),(0..<30).contains(clockWall-trial.wall)
        else {return "Acquisition timed out or a clock changed"}
        guard enabled,standbyEnabled,!gameFaultNeedsRecheck,!controllerResetRequired,
              !holdingInterrupted,standbyFault==nil,!suppressed,!transientRecovery.isPending,
              trial.target==target,trial.target.session==playSession?.session,
              cameraContext==trial.context,streamEpoch==trial.epoch else {return "Guidance interrupted"}
        switch event {
        case .showAgain,.streamChanged,.invalidateCamera,.resetSetup,.enabled,.standby,
             .acceptedPoint,.capturePlacementConfirmed,.prepareAlignment,.playSession,.target:
            return "Guidance changed"
        case let .cameraFrame(_,hand,valid,_,context,_,_,_,_),let .camera(hand,valid,_,_,context):
            if !valid || hand != false || context != trial.context {return "Camera clearance interrupted"}
        default:break
        }
        if let revision=trial.pointRevision, lastAction != "point" || sequence != revision {
            return "Point interrupted"
        }
        if lastAction=="point" {
            guard wireSchema==2,let frame=currentFrame,frame.streamEpoch==streamEpoch,
                  frame.freshPresentation(now:clockNow,wall:clockWall),
                  frame.capturedAtUptime>=trial.began,clearAt==frame.capturedAtUptime,
                  cameraHand==false else {return "No fresh clear camera view"}
            if let d=driver,d.sequence==sequence,d.producer==producer,d.mode=="hardware",
               d.illuminationConfirmed==true,
               d.capabilities?.contains("lightExpiryV1") != true || !d.lightWindowCurrent(now:clockNow,wall:clockWall) {
                return "Missing current light deadline"
            }
            if case .indicating = phase {return "Driver reported optical confirmation"}
        }
        return nil
    }

    private func stopN11(_ reason:String) {
        guard n11 != nil else {return}
        n11=nil
        n11Result=reason
        n11Closing=true
        setTarget(nil)
        setPlaySession(nil)
        clearAlignmentPreparation()
        requestReconcile()
    }
    private func requestReconcile() {dirty=true}
    private func resetFrameStream() {
        streamEpoch=UUID();frameAuthorityActive=false;currentFrame=nil
        resetSafetyFrameScope()
        // Manual physical-off confirmation survives a Resume/view authority
        // change, but its camera proof must restart in the new epoch. Never
        // carry an old frame counter into the newly reset broker.
        refreshManualDarkBarrier()
        effects.append(.resetFrames(streamEpoch))
    }
    private var clockModeSince = -Double.infinity
    private(set) var enabled=false {didSet {
        if oldValue != enabled {clockModeSince=clockNow;revokeWorkerPublication()}
    }}
    private(set) var message="Laser bridge disabled"
    private(set) var suppressed=false
    private(set) var standbyEnabled=false
    private(set) var motorMessage="Motor holding is off"
    private(set) var temperatureMessage="Temperature unavailable"
    private(set) var standbyAvailable=false
    private(set) var holdingInterrupted=false
    private(set) var controllerResetRequired=false
    private(set) var gameFaultNeedsRecheck=false
    private(set) var gameFaultRecheckReason:String?
    private var notifiedHardFault:String?
    private var activeHardFault:HardFault?
    private func hardFaultIdentity(_ event:HardFault)->String {
        "\(event.session.source)/\(event.session.session)/\(event.requestSequence)/\(event.reason)"
    }
    func shouldDeliverHardFault(_ event:HardFault)->Bool {
        guard gameFaultNeedsRecheck,gameFaultRecheckReason==event.reason,playSession==event.session,
              let activeHardFault,hardFaultIdentity(activeHardFault)==hardFaultIdentity(event) else {return false}
        return notifiedHardFault != hardFaultIdentity(event)
    }
    /// A user assertion of physical switch-off, never a controller OFF receipt.
    struct ManualPhysicalOffScope:Equatable {
        let confirmationID:UUID
        let session:PlaySession
        let context:String
        let epoch:UUID
    }
    struct ManualPlacementAuthority: Equatable {
        let confirmationID:UUID
        let session:PlaySession
        let context:String
        let epoch:UUID
        let frameID:UInt64
        let capturedAt:Double
    }
    private struct ManualDarkBarrier {
        let confirmationID:UUID
        let assertedSession:PlaySession
        let session: PlaySession
        let context: String
        let epoch: UUID
        let frameID: UInt64
        let uptime: Double
        let wall: Double
    }
    private var manualDarkBarrier: ManualDarkBarrier?
    private typealias Recovery=PhysicalGuidanceRecovery<PlaySession,Target,EvidenceAfter>
    private static let transientReasons=Recovery.Cause.allCases.map(\.rawValue)
    private var transientRecovery=Recovery()
    private var deferredColdStandby:(scope:Recovery.Scope,setup:String)?
    private var deferringColdStandby:Bool {
        guard let deferredColdStandby else {return false}
        return enabled && standbyEnabled && target==nil &&
            deferredColdStandby.scope==recoveryScope && deferredColdStandby.setup==standbySetup
    }
    private var recoveryScope:Recovery.Scope {
        .init(schema:wireSchema,session:playSession,context:cameraContext,epoch:streamEpoch)
    }
    private func recoveryOperation(_ target:Target?)->Recovery.Operation {
        .init(target:target,owner:target.map {PlaySession(source:$0.source,session:$0.session,size:$0.size)})
    }
    private(set) var playSession: PlaySession? {didSet {
        if oldValue != playSession {revokeWorkerPublication()}
    }}
    private var motorAdmission=PhysicalMotorAdmission() {didSet {
        if oldValue.mayHaveMotorSession && !mayHaveMotorSession && !enabled && !mayHaveIlluminated {revokeWorkerPublication()}
    }}
    var mayHaveMotorSession:Bool {motorAdmission.mayHaveMotorSession}
    private(set) var admissionBlocker:PhysicalMotorAdmission.Blocker?
    private var lastAdmissionTraceKey:String?
    private enum MotorLifecycle {
        case legacy,negotiating(setup:String?),ready(setup:String),closing(setup:String?)
        var schema:Int {if case .legacy=self {return 1};return 2}
        var setup:String? {
            switch self {case .legacy:return nil;case let .negotiating(setup),let .closing(setup):return setup;case let .ready(setup):return setup}
        }
    }
    private var motors=MotorLifecycle.legacy
    private var wireSchema:Int {motors.schema}
    private var standbyReady:Bool {if case .ready=motors {return true};return false}
    private var closingStandby:Bool {if case .closing=motors {return true};return false}
    private var standbySetup:String? {motors.setup}
    private func closeMotorLifecycle() {if wireSchema==2 {motors = .closing(setup:standbySetup)}}
    private func revokeMotorReadiness() {if wireSchema==2 && !closingStandby {motors = .negotiating(setup:standbySetup)}}
    private var awaitingFaultResume=false
    private var standbyFault: String?
    private var unresolvedLinkLoss: (session:PlaySession,sequence:Int,since:Double)?
    private struct StandbyLinkRecovery {
        let scope:Recovery.Scope
        let setup:String
        let heldRevision:Int
        let startedAtWall:Double
        var offRevision:Int?
        var sawTransition=false
    }
    private var standbyLinkRecovery:StandbyLinkRecovery?
    private static let standbyLinkRecoverySeconds=0.2
    private var lastRetainOnly: Bool?
    // Status may still name the immediately preceding standby while the
    // host acknowledges a retain-only revision. Only that exact handoff is
    // eligible to carry an already confirmed dark hold.
    private var retainOnlyPredecessor:(from:Int,to:Int)?
    private var standbyCameraGapBeganAt:Double?
    // Only the exact point dispatched from authenticated dark standby can
    // ask the host to interrupt a pre-travel handoff and recheck the pose.
    private var warmPointOrigin:(revision:Int,standbyRevision:Int,controllerSession:String,generation:Int,epoch:Int?,returning:Bool)?
    private var retainedCameraSourceRevision:Int?
    private var cameraAt: Double?
    private var cameraHand: Bool?
    private var heldComparison:StationaryDot?
    // Scheduling hint only. A point in flight has no verified dot or scene.
    var approachSequence:Int? {
        guard case .aiming(let point)=phase,point==ordinaryAIPlacement,
              !suppressed,lastAction=="point",enabled else {return nil}
        return sequence
    }
    var localCueEligible:Bool {
        guard case .indicating(let point)=phase,point==ordinaryAIPlacement,
              dotProof != nil,!suppressed,lastAction=="point" else {return false}
        return true
    }
    // Keep the original optical reference for comparison only. A lapsed
    // report cannot indicate, authorize a hand exception or issue a grant.
    private var comparisonSource:DriverStatus?
    var comparisonProof:VerifiedDotMonitor.Proof? {
        if let dotProof {return dotProof}
        guard let optical=comparisonSource?.opticalEvidence else {return nil}
        return .init(id:optical.frameID,capturedAt:optical.capturedAtUptime)
    }
    private func comparisonAllowed(_ original:DriverStatus,at now:Double,wall:Double)->Bool {
        guard enabled,!suppressed,lastAction=="point",wireSchema==2,
              let target=ordinaryAIPlacement,let context=cameraContext,
              interruptedPlacementRevision==sequence,dotScope != nil,
              !transientRecovery.isPending,standbyFault==nil,!controllerResetRequired,
              !input.liveStatusInvalidated,let latest=driver,
              let window=original.lightWindow,let end=original.stationaryEvidenceUntil,
              original.illuminationConfirmed==true,
              original.lightWindowCurrent(now:window.publishedAtUptime,wall:original.updatedAtUnix),
              window.expiresAtUptime<end.uptime,end.uptime<=window.expiresAtUptime+0.100,
              window.expiresAtUnix<end.unix,end.unix<=window.expiresAtUnix+0.100,
              now>=window.publishedAtUptime,now<end.uptime,wall<end.unix,
              latest.updatedAtUnix>=original.updatedAtUnix,
              let source=original.opticalEvidence else {return false}
        for d in [original,latest] {
            guard matchedStandby(d),d.producer==producer,d.sequence==sequence,d.mode=="hardware",
                  d.capabilities?.contains("lightExpiryV1")==true,d.state=="adequate",d.laserOn,
                  d.motorBusPowered==true,d.requiresNewRevision==false,d.reasonCode==nil,
                  d.expiredLightSequence==nil,d.beamOffSinceUnix==nil,d.darkEvidenceAfter==nil,
                  d.thermal?.admissible(statusAge:wall-d.updatedAtUnix,updatedAtUnix:d.updatedAtUnix)==true,
                  source.current(now:now,wall:wall,producer:producer,sequence:sequence,
                    target:target,context:context,epoch:streamEpoch,thermal:d.thermal,schema:wireSchema)
                  else {return false}
        }
        if latest.illuminationConfirmed==false {
            return latest.lightWindow==nil && latest.opticalEvidence==nil
        }
        return latest.illuminationConfirmed==true && latest.updatedAtUnix==original.updatedAtUnix &&
            latest.lightWindow?.publishedAtUptime==window.publishedAtUptime &&
            latest.opticalEvidence?.frameID==source.frameID &&
            latest.opticalEvidence?.capturedAtUptime==source.capturedAtUptime
    }
    private func updateComparisonSource() {
        if localCueEligible,let d=driver,d.lightWindowCurrent(now:clockNow,wall:clockWall),
           d.opticalEvidence?.frameID==dotProof?.id,d.opticalEvidence?.capturedAtUptime==dotProof?.capturedAt {
            comparisonSource=d
        }
        guard let original=comparisonSource,comparisonAllowed(original,at:clockNow,wall:clockWall),
              cameraHand==false,!currentFrameFencedByLateHazard else {comparisonSource=nil;return}
    }
    // This is a camera scheduling hint. Never feed it back into the light
    // window, command lease, hand exception or indication predicates.
    var poseSchedulingCutoff:PhysicalGuidanceContract.EvidenceCutoff? {
        guard localCueEligible,cameraHand==false,!currentFrameFencedByLateHazard,
              let source=comparisonSource,let proof=dotProof,
              source.opticalEvidence?.frameID==proof.id,
              source.opticalEvidence?.capturedAtUptime==proof.capturedAt,
              comparisonAllowed(source,at:clockNow,wall:clockWall) else {return nil}
        return source.stationaryEvidenceUntil
    }
    func acceptsRenewalSample(_ frame:PhysicalLaserFrameBroker.Frame,sequence expected:Int,
                              context:String,now:Double,wall:Double,applied:Bool)->Bool {
        guard let original=comparisonSource,let window=original.lightWindow,
              comparisonAllowed(original,at:now,wall:wall),sequence==expected,context==cameraContext,
              frame.streamEpoch==streamEpoch,frame.capturedAtUptime>=cameraScopeBeganAt,
              frame.freshPresentation(now:now,wall:wall),let source=original.opticalEvidence,
              frame.frameID>source.frameID,frame.capturedAtUptime>source.capturedAtUptime,
              frame.capturedAtUnix>source.capturedAtUnix,
              cameraHand==false,!currentFrameFencedByLateHazard,
              now>=window.expiresAtUptime,wall>=window.expiresAtUnix else {return false}
        if applied {return currentFrame==frame && clearAt==frame.capturedAtUptime}
        guard let last=currentFrame else {return false}
        return last.frameID<frame.frameID && last.capturedAtUptime<frame.capturedAtUptime
    }

    // A short-lived light status can lapse between camera events while a
    // newer controller report is already in flight. Only request an early
    // ordinary tick. Neither the previous status nor this check grants light.
    func canPollStationaryStatus(sequence expected:Int,epoch:UUID,context:String)->Bool {
        enabled && !suppressed && !localCueEligible && lastAction=="point" &&
        sequence==expected && streamEpoch==epoch && cameraContext==context &&
        interruptedPlacementRevision==sequence && dotScope != nil &&
        !transientRecovery.isPending && standbyFault==nil && !controllerResetRequired
    }
    func hasNewStationaryStatus(_ input:Input,sequence expected:Int,epoch:UUID,context:String)->Bool {
        guard canPollStationaryStatus(sequence:expected,epoch:epoch,context:context),
              input.streamEpoch==epoch,!input.liveStatusInvalidated,let target=ordinaryAIPlacement,
              let previous=driver,let status=input.driver,
              matchedStandby(previous),matchedStandby(status),
              previous.producer==producer,previous.sequence==sequence,previous.mode=="hardware",
              previous.state=="adequate",previous.laserOn,previous.illuminationConfirmed==true,
              previous.requiresNewRevision != true,previous.reasonCode==nil,
              let first=previous.lightWindow,let window=status.lightWindow,
              window.publishedAtUptime>first.publishedAtUptime,status.updatedAtUnix>previous.updatedAtUnix,
              status.producer==producer,status.sequence==sequence,status.mode=="hardware",
              status.state=="adequate",status.laserOn,status.illuminationConfirmed==true,
              status.requiresNewRevision != true,status.reasonCode==nil,
              status.lightWindowCurrent(now:input.now,wall:input.wall),
              let old=previous.opticalEvidence,let next=status.opticalEvidence,
              old.controllerSession==next.controllerSession,old.controllerGeneration==next.controllerGeneration,
              (next.frameID==old.frameID && next.capturedAtUptime==old.capturedAtUptime ||
               next.frameID>old.frameID && next.capturedAtUptime>old.capturedAtUptime) else {return false}
        return next.current(now:input.now,wall:input.wall,producer:producer,sequence:sequence,
            target:target,context:context,epoch:epoch,thermal:status.thermal,schema:wireSchema)
    }

    func acceptsScene(_ frame:PhysicalLaserFrameBroker.Frame,scope:VerifiedDotMonitor.Scope,
                      now:Double,wall:Double)->Bool {
        sceneRefusal(frame,scope:scope,now:now,wall:wall)==nil
    }
    // Only the caller records a rejection. Do not poll or re-evaluate the
    // optical state to reconstruct an earlier decision.
    enum SceneRefusal:String {case cue,scope,epoch,beforeScope,presentation}
    func sceneRefusal(_ frame:PhysicalLaserFrameBroker.Frame,scope:VerifiedDotMonitor.Scope,
                      now:Double,wall:Double)->SceneRefusal? {
        guard localCueEligible else {return .cue}
        guard dotScope==scope else {return .scope}
        guard frame.streamEpoch==streamEpoch else {return .epoch}
        guard frame.capturedAtUptime>=cameraScopeBeganAt else {return .beforeScope}
        guard frame.freshPresentation(now:now,wall:wall) else {return .presentation}
        return nil
    }
    func stationaryRenewal(in snapshot:Input)->VerifiedDotMonitor.Proof? {
        guard localCueEligible,let proof=dotProof,let old=driver?.opticalEvidence,
              old.frameID==proof.id,old.capturedAtUptime==proof.capturedAt,
              snapshot.streamEpoch==streamEpoch,let status=snapshot.driver,matchedStandby(status),
              status.producer==producer,status.sequence==sequence,status.mode=="hardware",
              status.state=="adequate",status.laserOn,status.illuminationConfirmed==true,
              status.lightWindowCurrent(now:snapshot.now,wall:snapshot.wall),
              status.requiresNewRevision != true,let next=status.opticalEvidence,let target,
              next.frameID>proof.id,next.capturedAtUptime>proof.capturedAt,
              next.controllerSession==old.controllerSession,next.controllerGeneration==old.controllerGeneration,
              next.current(now:snapshot.now,wall:snapshot.wall,producer:producer,sequence:sequence,
                  target:target,context:cameraContext,epoch:streamEpoch,thermal:status.thermal,schema:wireSchema)
              else {return nil}
        return .init(id:next.frameID,capturedAt:next.capturedAtUptime)
    }
    func acceptsSurfaceHold(_ frame:PhysicalLaserFrameBroker.Frame,dot:StationaryDot,now:Double,wall:Double)->Bool {
        guard let prior=currentFrame,cameraHand==false,clearAt==prior.capturedAtUptime,
              prior.capturedAtUptime>=cameraScopeBeganAt,!currentFrameFencedByLateHazard,
              frame.streamEpoch==prior.streamEpoch,frame.frameID>prior.frameID,
              frame.capturedAtUptime>prior.capturedAtUptime,frame.capturedAtUnix>prior.capturedAtUnix,
              prior.freshPresentation(now:now,wall:wall),frame.freshPresentation(now:now,wall:wall),
              matchesStationaryCue(dot,now:now),driver?.lightWindowCurrent(now:now,wall:wall)==true else {return false}
        return true
    }
    private var consumedVisionAnchor:PhysicalLaserFrameBroker.Frame?
    // No new camera receipt, clear time, lease, movement or return from dark.
    func admitVisionWait(_ prior:PhysicalLaserFrameBroker.Frame,frame:PhysicalLaserFrameBroker.Frame,
                         dot:StationaryDot,now:Double,wall:Double)->Bool {
        guard currentFrame==prior,consumedVisionAnchor != prior,cameraHand==false,
              clearAt==prior.capturedAtUptime,!currentFrameFencedByLateHazard,
              prior.capturedAtUptime>=cameraScopeBeganAt,prior.frameID>dot.referenceFrame,
              PhysicalLaserFrameBroker.VisionWait.fresh(prior,frame,now:now,wall:wall),
              matchesStationaryCue(dot,now:now),driver?.lightWindowCurrent(now:now,wall:wall)==true else {return false}
        consumedVisionAnchor=prior
        return true
    }
    private(set) var handComparisonUntil:Double?
    private func measuredHandDot(_ d:DriverStatus,now:Double,wall:Double)->Double? {
        guard wireSchema==2,localCueEligible,let point=ordinaryAIPlacement,
              let base=d.opticalEvidence,let verified=dotProof,
              base.frameID==verified.id,base.capturedAtUptime==verified.capturedAt,
              let hand=d.handOpticalEvidence,hand.referenceFrame==verified.id,
              hand.referenceUptime==verified.capturedAt else {return nil}
        let fresh=hand.measurement
        guard fresh.frameID>base.frameID,fresh.capturedAtUptime>base.capturedAtUptime,
              fresh.capturedAtUnix>base.capturedAtUnix,fresh.arrivedAtUptime>=fresh.capturedAtUptime,
              fresh.publishedAtUnix>=fresh.capturedAtUnix,
              fresh.controllerSession==base.controllerSession,fresh.controllerGeneration==base.controllerGeneration,
              base.current(now:base.arrivedAtUptime,wall:base.publishedAtUnix,producer:producer,
                  sequence:sequence,target:point,context:cameraContext,epoch:streamEpoch,thermal:d.thermal,schema:wireSchema),
              fresh.current(now:now,wall:wall,producer:producer,sequence:sequence,target:point,
                  context:cameraContext,epoch:streamEpoch,thermal:d.thermal,schema:wireSchema),
              now<fresh.expiresAtUptime,wall<fresh.expiresAtUnix else {return nil}
        return fresh.expiresAtUptime
    }
    private func matchesStationaryCue(_ comparison:StationaryDot,now:Double)->Bool {
        guard localCueEligible,comparison.sequence==sequence,let proof=dotProof,
              proof.id==comparison.referenceFrame,proof.capturedAt==comparison.referenceUptime,
              let driver,matchedStandby(driver),driver.producer==producer,driver.sequence==sequence,
              driver.mode=="hardware",driver.state=="adequate",driver.laserOn,
              driver.illuminationConfirmed==true,driver.lightWindowCurrent(now:now,wall:clockWall),
              driver.requiresNewRevision != true,
              let point=target,let source=driver.opticalEvidence,source.frameID==proof.id,
              source.capturedAtUptime==proof.capturedAt else {return false}
        return source.current(now:now,wall:clockWall,producer:producer,sequence:sequence,
            target:point,context:cameraContext,epoch:streamEpoch,thermal:driver.thermal,schema:wireSchema) ||
            (cameraHand==true && measuredHandDot(driver,now:now,wall:clockWall) != nil)
    }
    var recoveringCamera:Bool {enabled && (transientRecovery.isPending || target != nil && suppressed && ["camera_frame_stale","request_lease_expired"].contains(reason))}
    var interrupted:Bool {enabled && target != nil && suppressed && ["driver_interrupted","driver_link_lost"].contains(reason)}
    private(set) var target: Target?
    private var acceptedCompletion:Target?
    private(set) var alignmentPreparation: AlignmentPreparation?
    private(set) var sequence=0
    let producer:UUID
    private var currentFrame: PhysicalLaserFrameBroker.Frame?
    // Full recognition may finish after a later safety verdict. Retain only
    // exact clear frames from this uninterrupted scope, with a fixed bound at
    // the existing maximum 10 Hz capture cadence.
    private var clearSafetyFrames=[PhysicalLaserFrameBroker.Frame]()
    private var hasPairedCameraEvidence=false
    private(set) var cameraScopeBeganAt=0.0
    private var lastHazardFrameID:UInt64?
    private var lastPositiveHandFrameID:UInt64?
    private var cueReturnNeedsVacancy=false
    // A wake can only advance an ordinary tick. Reject duplicate receipts
    // and unrelated revisions before the reducer can emit any request.
    private var lastWakeRevision:Int?
    var mayWakeRecovery:Bool {
        guard enabled,wireSchema==2,standbyReady,standbyEnabled,!closingStandby,
              lastWakeRevision != sequence,!gameFaultNeedsRecheck,!controllerResetRequired,
              standbyFault==nil,standbyLinkRecovery==nil,blockedMove==nil,
              cameraHand != true,!currentFrameFencedByLateHazard,
              let source=interruptedPlacementRevision else {return false}
        if lastAction=="point" {
            return source==sequence && !suppressed && !transientRecovery.isPending
        }
        guard case .cameraRecovery=phase else {return false}
        return transientRecovery.isRetainedCameraPending && source==retainedCameraSourceRevision &&
            cueReturnNeedsVacancy && reason==Recovery.Cause.camera.rawValue
    }
    func acceptRecoveryWake(_ value:Input)->String? {
        guard mayWakeRecovery,!value.liveStatusInvalidated,value.provenance==nil,
              value.streamEpoch==streamEpoch,let d=value.driver,
              currentHardFaultScope(d,wall:value.wall) != nil,matchedStandby(d),
              d.setupId==interruptedPlacement?.setup,d.illuminationConfirmed==false,
              d.requiresNewRevision==false,d.offSinceUnix==nil,d.evidenceAfter==nil,
              let prior=driver,prior.producer==d.producer,prior.updatedAtUnix<d.updatedAtUnix,
              let session=prior.thermal?.controllerSession,d.thermal?.controllerSession==session,
              canRetainCameraHold(d,wall:value.wall,observeThermalRejection:nil) else {return nil}
        let stage:String
        if lastAction=="point" {
            guard d.reasonCode==Recovery.Cause.camera.rawValue else {return nil}
            let changing=d.state=="transitioning" && d.laserOn && d.beamOffSinceUnix==nil && d.darkEvidenceAfter==nil
            let held=d.state=="holding" && !d.laserOn && d.motorsHeld==true &&
                d.darkEvidenceAfter?.streamEpoch==streamEpoch &&
                d.beamOffSinceUnix.map{$0.isFinite && $0>0 && $0<=d.updatedAtUnix}==true
            guard changing || held else {return nil}
            stage="transition"
        } else {
            guard let mark=d.darkEvidenceAfter,mark.timestampSource=="cameraPresentation",
                  d.beamOffSinceUnix.map({$0>0})==true,
                  mark.confirmedDarkUptime.map({$0.isFinite && $0>0 && $0<=value.now}) ?? true,
                  retainedCameraReceipt(d,wall:value.wall) != nil,
                  retainedCameraReceipt(prior,wall:value.wall)==nil else {return nil}
            stage="hold"
        }
        lastWakeRevision=sequence
        return stage
    }

    // The trace follows one interrupted AI point across its new standby
    // and point revisions. No admission or recovery logic reads these fields.
    private struct RecoveryTrace {
        let point:Int,target:Target,scope:Recovery.Scope,setup:String
        var route:String
        var dark=false,verified=false
        var returning:Int?
        var timedFrame:UInt64?
    }
    private var traceTransitionWake=false
    private var recoveryTrace:RecoveryTrace?
    private func traceReturn(_ stage:String,_ outcome:String,frameID:UInt64?=nil,capture:Double?=nil) {
        guard input.tracing,let t=recoveryTrace else {return}
        let p=t.target
        var fields=["stage":stage,"outcome":outcome,"route":t.route,"producer":producer.uuidString,
            "sequence":String(sequence),"pointSequence":String(t.point),"setup":t.setup,
            "session":p.session.uuidString,"row":String(p.row),"col":String(p.col),
            "moveNumber":String(p.moveNumber),"size":String(p.size),"black":String(p.black),
            "decisionReceivedAtUnix":String(p.decisionReceivedAtUnix)]
        fields["streamEpoch"]=streamEpoch.uuidString
        fields["frameID"]=frameID.map{String($0)} ?? "none"
        fields["statusSequence"]=driver.map{String($0.sequence)} ?? "none"
        var metrics=["uptime":clockNow]
        if let capture {metrics["captureUptime"]=capture}
        if let barrier=driver?.darkEvidenceAfter?.confirmedDarkUptime {metrics["confirmedDarkUptime"]=barrier}
        effects.append(.trace("guidance_recovery_stage",fields:fields,metrics:metrics))
    }
    private func traceReturnState() {
        guard input.tracing,let t=recoveryTrace else {return}
        guard enabled,t.target==ordinaryAIPlacement,t.scope==recoveryScope,t.setup==standbySetup,
              !gameFaultNeedsRecheck,!controllerResetRequired,standbyFault==nil,lastAction != "off",
              t.returning.map({$0==sequence && lastAction=="point"}) ?? true else {
            let fault=gameFaultNeedsRecheck || controllerResetRequired || standbyFault != nil
            traceReturn("recovery",fault ? "fault":"refused")
            recoveryTrace=nil
            return
        }
        if t.verified,lastAction=="point",t.returning==nil {
            recoveryTrace?.returning=sequence
            traceReturn("return","point")
        }
        if recoveryTrace?.returning==sequence,localCueEligible,let proof=dotProof {
            traceReturn("return","indicating",frameID:proof.id,capture:proof.capturedAt)
            recoveryTrace=nil
        }
    }
    // Admission lasts for exactly one reducer event. A retained timeout
    // then belongs to one point and its one dark standby revision.
    private var timeoutAtPoint:Int?,appearanceAtPoint:Int?
    private var needsAppearancePair=false
    private var visionReturn:(point:Int,standby:Int?)?
    private var visionClearIDs=Set<UInt64>()
    private var expiredLightRecovery:(point:Int,standby:Int?)?
    // A newer clear sample cannot erase the reason for interrupting
    // this point. Even a delayed supplemental veto received after the
    // standby revision must rule out a timing-only return.
    private var withheldPointRevision:Int?
    func withholdTimedRecovery(point:Int,epoch:UUID,context:String) {
        guard epoch==streamEpoch,context==cameraContext,point==interruptedPlacementRevision,
              point==sequence || (transientRecovery.isRetainedCameraPending &&
                                  retainedCameraSourceRevision==point) else {return}
        withheldPointRevision=point
        if visionReturn?.point==point {
            visionReturn=nil
            if recoveryTrace?.point==point {recoveryTrace?.route="ordinary"}
        }
        if expiredLightRecovery?.point==point {
            expiredLightRecovery=nil
            if recoveryTrace?.point==point {recoveryTrace?.route="ordinary"}
        }
    }
    var awaitingTimedDark:Bool {expiredLightRecovery != nil && transientRecovery.isRetainedCameraPending}
    // A hand verdict can publish standby before the host's stop reaches us.
    // Keep only the point withdrawn for this AI placement and camera scope.
    private var interruptedPlacement:(sequence:Int,target:Target,scope:Recovery.Scope,setup:String)?
    private var currentFrameFencedByLateHazard=false
    private var clearAt: Double?
    private var targetEmptyAt: Double?
    private var handEmptyFirst: Double?
    private var handEmptyLast: Double?
    private var handEmptyCount=0
    private var emptyEvidenceAfter=0.0
    private(set) var cameraContext: String?
    private var lastAction="off"
    private var reason="disabled"
    private var blockedMove:(session:UUID,number:Int,reason:String)?
    private var mayHaveIlluminated=false {didSet {
        if oldValue && !mayHaveIlluminated && !enabled && !mayHaveMotorSession {revokeWorkerPublication()}
    }}
    private var captureWireSupported:Bool?
    private var driver: DriverStatus?
    var dotScope:VerifiedDotMonitor.Scope? {
        guard phase.action=="point",let target,target.source=="ai",target.purpose==nil,
              let cameraContext else {return nil}
        return .init(target:target,sequence:sequence,epoch:streamEpoch,context:cameraContext)
    }
    private(set) var dotProof:VerifiedDotMonitor.Proof?
    private static let placementInterruptions=["hand_entered_board","verified_dot_changed"]
    private static let placementStops=placementInterruptions+["stone_seen_at_target"]
    private var calibrationCompletion: (Target, String?, UUID, PhysicalGuidanceContract.CalibrationResult)?

    var adaptiveCalibrationAvailable: Bool {
        guard enabled, standbyEnabled, let driver, driver.producer == producer,
              driver.mode == "hardware",
              (0..<PhysicalGuidanceContract.driverStatusMaxAgeSeconds).contains(clockWall-driver.updatedAtUnix)
        else {return false}
        return driver.capabilities?.contains("adaptiveStartupCalibrationV1") == true
    }

    var adaptiveCalibrationResult: PhysicalGuidanceContract.CalibrationResult? {
        guard let completion=calibrationCompletion, completion.0==target,
              completion.1==cameraContext, completion.2==streamEpoch else {return nil}
        return completion.3
    }
    private var indicatedSession: UUID?
    private var indicatedMoves=Set<String>()
    // Audio marks first light. It grants no optical or placement authority.
    // Recheck at delivery too, since the UI queue can lag behind the driver.
    func audibleTarget(now:Double,wall:Double)->Target? {
        guard enabled,phase.action=="point",!suppressed,let target,target.purpose==nil,
              target.source=="ai",let driver,driver.mode=="hardware",
              driver.schemaVersion==wireSchema,driver.producer==producer,driver.sequence==sequence,
              driver.laserOn,driver.illuminationConfirmed==true,driver.requiresNewRevision != true,
              driver.reasonCode==nil,driver.lightWindowCurrent(now:now,wall:wall),
              (0..<PhysicalGuidanceContract.driverStatusMaxAgeSeconds).contains(wall-driver.updatedAtUnix)
        else {return nil}
        // Legacy drivers have no bounded first-light receipt. Keep their
        // existing optically verified fallback.
        guard driver.lightWindow != nil else {return currentIndication(now:now,wall:wall)}
        guard wireSchema==2,matchedStandby(driver),ordinaryAIPlacement==target,
              ["approaching","refining","spot_not_found","adequate"].contains(driver.state)
        else {return nil}
        return target
    }

    func currentIndication(now:Double,wall:Double)->Target? {
        guard case let .indicating(point)=phase,point==target,!suppressed,
              let driver,driver.lightWindowCurrent(now:now,wall:wall),
              (0..<PhysicalGuidanceContract.driverStatusMaxAgeSeconds).contains(wall-driver.updatedAtUnix),
              (cameraHand==true && handComparisonUntil != nil && measuredHandDot(driver,now:now,wall:wall) != nil) ||
              driver.opticalEvidence?.current(now:now,wall:wall,producer:producer,sequence:sequence,
                  target:point,context:cameraContext,epoch:streamEpoch,thermal:driver.thermal,schema:wireSchema)==true
        else {return nil}
        return point
    }

    func needsIndicationCue(_ target:Target)->Bool {indicatedSession != target.session || !indicatedMoves.contains(target.id)}
    private let automatic: Bool
    /// Saved interruption metadata restores only the native retry requirement.
    /// It is not fresh hardware state, OFF evidence or a new fault notification.
    private func restoreGameFaultRequirement(_ reason:String) {
        gameFaultNeedsRecheck=true;gameFaultRecheckReason=reason;activeHardFault=nil;phase = .stopped(reason)
        if reason=="controller_fault" {controllerResetRequired=true}
        requestReconcile()
    }
    private func setStandbyEnabled(_ value: Bool) {
        guard value != standbyEnabled else {return}
        interruptedPlacement=nil
        standbyEnabled=value
        if !value {
            deferredColdStandby=nil
            if transientRecovery.isRetainedCameraPending {transientRecovery.reduce(.cancel)}
            closeMotorLifecycle()
        }
        targetEmptyAt=nil;emptyEvidenceAfter=clockNow;sequence+=1;requestReconcile()
    }
    private func setPlaySession(_ value: PlaySession?) {
        let value=value?.valid == true ? value:nil
        guard value != playSession else {return}
        interruptedPlacement=nil
        acceptedCompletion=nil
        deferredColdStandby=nil
        allowsTargetlessStandby=false
        resetSafetyFrameScope()
        revokeWorkerPublication()
        closeMotorLifecycle()
        // Explicit game suspension revokes transient proof. It is not a
        // contradictory camera scope or a retry of any retained hard fault.
        if value==nil,transientRecovery.isPending {
            transientRecovery.reduce(.cancel)
            if Self.transientReasons.contains(reason) {suppressed=false;reason="game_suspended"}
        }
        // A new game revokes the old lease, but is not a hardware-fault retry.
        if let value,let barrier=manualDarkBarrier,barrier.session != value {refreshManualDarkBarrier(session:value)}
        playSession=value;revokeMotorReadiness()
        if value != nil {awaitingFaultResume=false}
        motorAdmission.reduce(.playSessionChanged);unresolvedLinkLoss=nil;standbyLinkRecovery=nil
        targetEmptyAt=nil;emptyEvidenceAfter=clockNow;sequence+=1;requestReconcile()
    }
    private func setEnabled(_ value: Bool) {
        if value,automatic {readerRequested=true;effects.append(.reader(true))}
        transientRecovery.reduce(.cancel)
        interruptedPlacement=nil
        if value {manualDarkBarrier=nil}
        resetHandRecoveryEvidence()
        targetEmptyAt=nil;emptyEvidenceAfter=clockNow
        if !value {closeMotorLifecycle();standbyLinkRecovery=nil;deferredColdStandby=nil}
        enabled=value;sequence+=1;reason=value ? "waiting_for_clear_camera":"disabled"
        if !timerActive,automatic {timerActive=true;effects.append(.timer(true))}
        requestReconcile()
    }
    // The camera and stationary motors belong to the game. Every new
    // placement or prisoner still needs its own post-transition observation.
    private func belongsToBoardPlay(_ point:Target?)->Bool {
        guard let session=playSession,session.source=="ai" else {return false}
        guard let point else {return true}
        return point.source==session.source && point.session==session.session &&
            point.size==session.size && (point.purpose==nil || point.purpose=="capture" || point.purpose=="adjustment")
    }
    private var monitoredBoardPlay:Bool {
        enabled && standbyEnabled && standbyReady && hasPairedCameraEvidence &&
        belongsToBoardPlay(target) && !transientRecovery.isPending && !gameFaultNeedsRecheck &&
        !controllerResetRequired && standbyFault==nil
    }
    // Descriptive telemetry for the shadow observer only. Never supplies
    // darkness authority. The game checks its own exact frame independently.
    var shadowHolding: Bool {
        guard case .standby = phase, target == nil, monitoredBoardPlay,
              let driver, driver.sequence == sequence, driver.producer == producer,
              driver.state == "holding", driver.motorsHeld == true, !driver.laserOn,
              driver.illuminationConfirmed != true, driver.requiresNewRevision != true,
              (0..<PhysicalGuidanceContract.driverStatusMaxAgeSeconds).contains(clockWall - driver.updatedAtUnix)
        else { return false }
        return true
    }
    private var allowsTargetlessStandby=false
    private func canStartTargetlessStandby(now:Double,wall:Double)->Bool {
        guard allowsTargetlessStandby,!deferringColdStandby,target==nil,lastAction=="off",
              let driver,matchedStandby(driver),fullOff(driver,wall:wall),driver.illuminationConfirmed != true,
              let stamp=clearAt,now>=stamp,now<stamp+CameraFrameTimestamp.safetyMaximumAge else {return false}
        return acceptsObservation(capturedAt:stamp,now:now,requireDarkEvidence:true,wall:wall)
    }
    private func continuesColdBoardObservation(_ next:Target?,allowTargetlessStandby:Bool)->Bool {
        guard monitoredBoardPlay,belongsToBoardPlay(next),let driver,matchedStandby(driver),
              let stamp=clearAt else {return false}
        // The camera can confirm a placement before the first motor start.
        // Keep that camera identity while the game switches to dark standby.
        let retiredPoint=target?.purpose=="capture" || next?.purpose=="capture" || allowTargetlessStandby
        return retiredPoint && lastAction=="off" && fullOff(driver,wall:clockWall) &&
            acceptsObservation(capturedAt:stamp,now:clockNow,requireDarkEvidence:true)
    }
    private func setTarget(_ value: Target?, accepting:Target?=nil,allowTargetlessStandby:Bool=false) {
        let allowsStandby=value==nil && allowTargetlessStandby
        if allowsTargetlessStandby != allowsStandby {
            allowsTargetlessStandby=allowsStandby
            requestReconcile()
        }
        guard target != value else {return}
        if value != nil {deferredColdStandby=nil}
        interruptedPlacement=nil
        cueReturnNeedsVacancy=false
        calibrationCompletion=nil
        let completionChanged=acceptedCompletion != accepting
        acceptedCompletion=accepting
        let previousScope=recoveryScope
        let held=monitoredBoardPlay && belongsToBoardPlay(value) &&
            driver.map { d in
                (d.sequence==sequence || d.sequence==retainOnlyPredecessor?.from) &&
                    confirmsExistingDarkStandby(d,wall:clockWall)
            }==true
        let coldBoard=continuesColdBoardObservation(value,allowTargetlessStandby:allowsStandby)
        let oldDarkObservation=(held || coldBoard) && input.tracing && clearAt.map {
            acceptsObservation(capturedAt:$0,now:clockNow,requireDarkEvidence:true)
        }==true
        resetSafetyFrameScope()
        // Standing authority belongs to the same game and setup. The
        // capture-time floor and empty-evidence reset belong to the new target.
        if mayPublishFrames && !held && !coldBoard {revokeWorkerPublication()}
        if (held || coldBoard) && input.tracing {
            let capture=target?.purpose=="capture" || value?.purpose=="capture"
            effects.append(.trace(capture ? "capture_dark_observation_retained":"ordinary_turn_standby_retained",
                fields:["streamEpoch":streamEpoch.uuidString,"move":String(value?.moveNumber ?? 0),
                        "priorDarkObservationUsable":String(oldDarkObservation)],
                metrics:["captureFloor":cameraScopeBeganAt]))
        }
        let retarget=transientRecovery.retarget(previousScope,operation:recoveryOperation(value),
            cause:Recovery.Cause(rawValue:reason),permitted:!gameFaultNeedsRecheck && !controllerResetRequired && standbyFault==nil,
            at:clockNow,replacementScope:recoveryScope)
        if retarget == .requestOFF {
            target=value;suppressed=value != nil;targetEmptyAt=nil;emptyEvidenceAfter=clockNow
            resetHandRecoveryEvidence();sequence+=1;requestReconcile();return
        }
        if suppressed,let old=target,
           !(Self.placementInterruptions+["stone_seen_at_target","capture_evidence_changed"]+Self.transientReasons).contains(reason) {
            blockedMove=(old.session,old.moveNumber,reason)
        }
        if let value,let blocked=blockedMove,(value.session != blocked.session || value.moveNumber != blocked.number) {blockedMove=nil}
        let retainFault=value.map {value in blockedMove.map {$0.session==value.session && $0.number==value.moveNumber} ?? false} ?? false
        let previousReason=blockedMove?.reason ?? reason
        target=value;suppressed=retainFault
        // Standby carries no target. Reconcile still advances the revision
        // whenever the resulting action or retain-only permission changes.
        if completionChanged || lastAction != "standby" {sequence+=1}
        resetHandRecoveryEvidence()
        targetEmptyAt=nil;emptyEvidenceAfter=clockNow
        reason=retainFault ? previousReason:value == nil ? "no_pending_move":value?.purpose=="adjustment" ? "adjustment_requested":value?.purpose=="centering" ? "centering_requested":value?.purpose=="capture" ? "capture_requested":"move_received"
        requestReconcile()
    }
    private func markAcceptedPoint(_ value:Target,allowTargetlessStandby:Bool=false) {
        guard let target,target==value,target.purpose==nil,value.source=="ai",
              let session=playSession,session.source==value.source,session.session==value.session,
              session.size==value.size else {return}
        // Complete the optical request before switching the target. Capture
        // cleanup still requires its own board agreement and save.
        if transientRecovery.isRetainedCameraPending,ordinaryAIPlacement==value,
           let driver,let receipt=retainedCameraReceipt(driver,wall:clockWall),
           transientRecovery.canCompleteHeldTarget(value,scope:recoveryScope,receipt:receipt,now:clockNow) {
            transientRecovery.reduce(.cancel)
        }
        // Retire the preparation and its accepted target in one standby revision.
        alignmentPreparation=nil
        setTarget(nil,accepting:value,allowTargetlessStandby:allowTargetlessStandby)
    }
    private func prepareAlignment(session: UUID, moveNumber: Int, size: Int) {
        if let p=alignmentPreparation,p.session==session,p.moveNumber==moveNumber,p.size==size {return}
        acceptedCompletion=nil
        alignmentPreparation = .init(session:session,moveNumber:moveNumber,size:size,positionConfirmedAtUnix:clockWall)
        sequence+=1;requestReconcile()
    }
    private func clearAlignmentPreparation() {
        guard alignmentPreparation != nil else {return}
        alignmentPreparation=nil;sequence+=1;requestReconcile()
    }
    /// A steady crop can preserve only an existing cue. Never enter it into
    /// the clear-frame history or use it to arm, move or accept a stone.
    private func observeCamera(hand: Bool?, valid: Bool, capturedAt: Double, now: Double, context: String,
                               comparison:StationaryDot?=nil,waitingForVision:Bool=false) {
        if !waitingForVision && (!valid || hand != false),let point=interruptedPlacementRevision {
            withholdTimedRecovery(point:point,epoch:streamEpoch,context:context)
        }
        heldComparison=comparison
        guard capturedAt.isFinite,now>=capturedAt,now-capturedAt<1.5 else {
            clearSafetyFrames.removeAll(keepingCapacity:true)
            cameraAt=nil;cameraHand=nil;clearAt=nil;resetHandRecoveryEvidence();requestReconcile();return
        }
        if let old=cameraContext,old != context {
            // suppress() publishes immediately: revoke the old scope before
            // that callback can issue an intermediate clear standby request.
            refreshManualDarkBarrier(context:context);cameraAt=nil;cameraHand=nil;clearAt=nil;targetEmptyAt=nil
            clearSafetyFrames.removeAll(keepingCapacity:true)
            if wireSchema==2 {latchStandby("camera_context_changed")}
            if target != nil {suppress("camera_context_changed")}
        }
        if cameraContext != context {sequence+=1}
        cameraContext=context;cameraAt=valid && hand != nil ? capturedAt:nil;cameraHand=hand
        clearAt=valid && hand == false ? capturedAt:nil
        if clearAt == nil {
            clearSafetyFrames.removeAll(keepingCapacity:true)
            resetHandRecoveryEvidence()
        }
        if hand == true && comparison == nil {suppress("hand_entered_board")}
        requestReconcile()
    }
    private func observeCameraFrame(_ frame:PhysicalLaserFrameBroker.Frame,hand:Bool?,valid:Bool,now:Double,context:String,
                                    comparison:StationaryDot?,primary:Bool,vision:CameraAnalysisPipeline.VisionRecovery) {
        let stamp=frame.capturedAtUptime
        guard frame.streamEpoch==streamEpoch,stamp>=cameraScopeBeganAt,(0..<1.5).contains(now-stamp) else {return}
        let clear=valid && hand==false
        let steady=comparison.flatMap { receipt -> StationaryDot? in
            guard hand==true,valid,context==cameraContext,frame.timestampSource=="cameraPresentation",
                  frame.frameID>receipt.referenceFrame,stamp>receipt.referenceUptime,
                  (0..<0.2).contains(now-stamp),matchesStationaryCue(receipt,now:now) else {return nil}
            return receipt
        }
        if let recent=currentFrame,recent.streamEpoch==streamEpoch,
           (frame.frameID<=recent.frameID || stamp<=recent.capturedAtUptime) {
            if !clear,let point=interruptedPlacementRevision {
                withholdTimedRecovery(point:point,epoch:frame.streamEpoch,context:context)
            }
            // An older verdict with its own matching steady crop cannot
            // advance the current frame or renew a hold.
            if steady != nil {return}
            if clear {
                // A full result may supply the only safety verdict for its
                // capture after the pending slot replaced it. Join it behind
                // the latest clear frame without renewing current authority.
                guard primary,context==cameraContext,frame.frameID<recent.frameID,
                      (0..<0.7).contains(recent.capturedAtUptime-stamp),
                      clearAt==recent.capturedAtUptime,
                      (0..<0.7).contains(now-recent.capturedAtUptime),
                      lastHazardFrameID.map({frame.frameID>$0}) ?? true else {return}
                rememberClearFrame(frame,now:now)
                return
            }
            // Postponed full recognition can still discover a hazard after a
            // newer lightweight verdict. Inhibit without restoring old times.
            let covered=hand==true ? lastPositiveHandFrameID:lastHazardFrameID
            guard context==cameraContext,covered.map({frame.frameID>$0}) ?? true else {return}
            noteHazard(frame,hand:hand)
            heldComparison=nil
            currentFrameFencedByLateHazard=true
            clearSafetyFrames.removeAll(keepingCapacity:true)
            cameraAt=nil;cameraHand=hand;clearAt=nil;resetHandRecoveryEvidence()
            if hand==true {suppress("hand_entered_board")}
            requestReconcile()
            return
        }
        let freshPrimary=primary && context==cameraContext && frame.arrivedAtUptime<=clockNow &&
            frame.freshPresentation(now:clockNow,wall:clockWall)
        let trusted=freshPrimary && valid
        if freshPrimary,!valid,vision == .appearance,hand==nil,localCueEligible,
           !currentFrameFencedByLateHazard,interruptedPlacementRevision==sequence,
           withheldPointRevision != sequence {appearanceAtPoint=sequence}
        let waiting=trusted && hand==nil && (vision == .timeout || vision == .buildingReference)
        if waiting,vision == .timeout,localCueEligible,!currentFrameFencedByLateHazard,
           interruptedPlacementRevision==sequence,withheldPointRevision != sequence {
            timeoutAtPoint=sequence
        }
        if visionReturn != nil,!waiting && !(trusted && clear && vision == .clear),
           let point=interruptedPlacementRevision {
            withholdTimedRecovery(point:point,epoch:frame.streamEpoch,context:context)
        }
        hasPairedCameraEvidence=true
        currentFrame=frame
        currentFrameFencedByLateHazard=false
        if let clearAt,stamp-clearAt>=0.7 {clearSafetyFrames.removeAll(keepingCapacity:true)}
        observeCamera(hand:hand,valid:valid,capturedAt:stamp,now:now,context:context,comparison:steady,
                      waitingForVision:waiting && visionReturn != nil)
        if clear {
            if primary {rememberClearFrame(frame,now:now)}
            if visionReturn != nil,trusted,vision == .clear {
                visionClearIDs.formIntersection(clearSafetyFrames.map { $0.frameID })
                visionClearIDs.insert(frame.frameID)
            }
        } else {noteHazard(frame,hand:hand)}
        if input.tracing {
            effects.append(.trace("camera_safety_applied",fields:[
                "producer":producer.uuidString,"sequence":String(sequence),
                "streamEpoch":frame.streamEpoch.uuidString,"frameID":String(frame.frameID),
                "stationaryDot":String(steady != nil),
                "comparisonSource":comparison.map{String($0.referenceFrame)} ?? "none",
                "driverSource":driver?.opticalEvidence.map{String($0.frameID)} ?? "none",
                "activeSource":dotProof.map{String($0.id)} ?? "none",
                "handObstructed":hand.map {String($0)} ?? "unknown","valid":String(valid)],
                metrics:["captureUptime":stamp,"captureAgeSeconds":now-stamp]))
        }
    }
    private func rememberClearFrame(_ frame:PhysicalLaserFrameBroker.Frame,now:Double) {
        clearSafetyFrames.removeAll {now-$0.capturedAtUptime>=1.5}
        let insertion=clearSafetyFrames.firstIndex(where:{$0.frameID>=frame.frameID}) ?? clearSafetyFrames.endIndex
        guard insertion==clearSafetyFrames.endIndex || clearSafetyFrames[insertion].frameID != frame.frameID else {return}
        clearSafetyFrames.insert(frame,at:insertion)
        if clearSafetyFrames.count>16 {clearSafetyFrames.removeFirst()}
    }
    private func noteHazard(_ frame:PhysicalLaserFrameBroker.Frame,hand:Bool?) {
        lastHazardFrameID=max(frame.frameID,lastHazardFrameID ?? 0)
        if hand==true {lastPositiveHandFrameID=frame.frameID}
    }
    private func freshPositiveHandAt(now:Double)->Double? {
        guard cameraHand==true,!currentFrameFencedByLateHazard,let frame=currentFrame,
              frame.frameID==lastPositiveHandFrameID,frame.timestampSource=="cameraPresentation",
              now>=frame.capturedAtUptime,now<frame.capturedAtUptime+CameraFrameTimestamp.safetyMaximumAge else {return nil}
        return frame.capturedAtUptime
    }
    private func resetSafetyFrameScope() {
        visionReturn=nil;visionClearIDs.removeAll()
        heldComparison=nil
        clearSafetyFrames.removeAll(keepingCapacity:true)
        cameraScopeBeganAt=clockNow
        lastHazardFrameID=nil;lastPositiveHandFrameID=nil
        currentFrameFencedByLateHazard=false
    }
    func belongsToCurrentTarget(_ stamp:Double)->Bool {
        !hasPairedCameraEvidence || stamp>=cameraScopeBeganAt
    }
    private func pairedClearFrame(capturedAt:Double,now:Double)->PhysicalLaserFrameBroker.Frame? {
        guard let clearAt,(0..<1.5).contains(now-capturedAt) else {return nil}
        let latestAgeLimit=abs(clearAt-capturedAt)<0.000001 ? 1.5:0.7
        guard (0..<latestAgeLimit).contains(now-clearAt) else {return nil}
        return clearSafetyFrames.last {frame in
            frame.streamEpoch==streamEpoch && abs(frame.capturedAtUptime-capturedAt)<0.000001
        }
    }
    private func clearEvidenceAt(capturedAt:Double,now:Double)->Double? {
        if hasPairedCameraEvidence {return pairedClearFrame(capturedAt:capturedAt,now:now)?.capturedAtUptime}
        guard let clearAt,abs(clearAt-capturedAt)<0.000001 else {return nil}
        return clearAt
    }
    /// Called only for a positive, unambiguous EMPTY reading in a validated
    /// observation. Prior-to-decision or illuminated frames cannot authorize aim.
    private func verifyEmptyTarget(capturedAt: Double, now: Double) {
        guard target?.purpose==nil else {return}
        verifyTarget(capturedAt:capturedAt,now:now,verifiedVacancy:true)
    }
    /// An authoritative pending move supplies its coordinate, not a guessed
    /// camera assignment. The caller must reject positively observed stones and
    /// validate the complete camera observation. Uncertain occupancy can keep
    /// the placement cue available; it never confirms a stone or changes play.
    private func verifyMoveTarget(capturedAt:Double,now:Double) {
        guard let target,target.purpose==nil,["ai","online"].contains(target.source) else {return}
        verifyTarget(capturedAt:capturedAt,now:now)
    }
    /// Centering intentionally aims at an observed stone. Its caller must
    /// supply repeated, positive outline/assignment evidence, never mere glare.
    private func verifyCenteringTarget(capturedAt:Double,now:Double) {
        guard target?.purpose=="centering" || target?.purpose=="adjustment" else {return}
        verifyTarget(capturedAt:capturedAt,now:now)
    }
    /// Caller has a stable, positive prisoner observation from dark frames.
    private func verifyCaptureTarget(capturedAt:Double,now:Double) {
        guard target?.purpose=="capture" else {return}
        verifyTarget(capturedAt:capturedAt,now:now)
    }
    // Only an exact frame from a retained, verified point can take this route.
    // Never change acceptsObservation, which also serves stones and clocks.
    func timedTarget(for frame:PhysicalLaserFrameBroker.Frame,now:Double,wall:Double)->Target? {
        guard let d=driver,timedFrame(frame.capturedAtUptime,now:now,wall:wall,driver:d)==frame else {return nil}
        return ordinaryAIPlacement
    }
    private func timedFrame(_ stamp:Double,now:Double,wall:Double,driver d:DriverStatus)->PhysicalLaserFrameBroker.Frame? {
        guard enabled,standbyLinkRecovery==nil,reason==Recovery.Cause.camera.rawValue,
              let origin=expiredLightRecovery,origin.standby==sequence,
              origin.point==interruptedPlacementRevision,cueReturnNeedsVacancy,
              hasPairedCameraEvidence,cameraHand==false,!currentFrameFencedByLateHazard,
              d.mode=="hardware",d.state=="holding",!d.laserOn,d.illuminationConfirmed != true,
              d.requiresNewRevision != true,d.producer==producer,d.schemaVersion==2,
              (0..<PhysicalGuidanceContract.driverStatusMaxAgeSeconds).contains(wall-d.updatedAtUnix),
              let receipt=retainedCameraReceipt(d,wall:wall),let off=receipt.offSince,
              off.isFinite,off>0,off<=d.updatedAtUnix,let mark=receipt.watermark,
              let barrier=mark.confirmedDarkUptime,barrier.isFinite,barrier>0,
              mark.timestampSource=="cameraPresentation",mark.streamEpoch==streamEpoch,
              let f=pairedClearFrame(capturedAt:stamp,now:now),
              f.streamEpoch==mark.streamEpoch,f.frameID>mark.frameID,f.capturedAtUptime==stamp,
              f.freshPresentation(now:now,wall:wall),f.arrivedAtUptime<=now,
              f.capturedAtUptime>barrier,f.capturedAtUnix>off,wall-(now-stamp)>off else {return nil}
        return f
    }
    private func verifyTarget(capturedAt:Double,now:Double,verifiedVacancy:Bool=false,timed:Bool=false) {
        let now=hasPairedCameraEvidence ? max(now,clockNow):now
        let matchingClearAt=clearEvidenceAt(capturedAt:capturedAt,now:now)
        // A delayed full result without an exact match is not a new loss of
        // clearance. Safety invalidation already revoked the affected streak.
        if hasPairedCameraEvidence,matchingClearAt==nil {return}
        if cueReturnNeedsVacancy && !verifiedVacancy {
            visionReturn=nil
            if capturedAt>=emptyEvidenceAfter,matchingClearAt != nil {resetHandRecoveryEvidence()}
            return
        }
        // A stone already seen on the target must never turn a pending
        // recovery into permission to point at the occupied intersection.
        if suppressed && reason=="stone_seen_at_target" {return}
        if transientRecovery.isPending {
            let now=transientRecovery.isRetainedCameraPending ? clockNow:now
            // Appearance disputes require two distinct post-dark Vision
            // views plus positive vacancy on the second. The existing
            // timed and pose-only paths require a single paired vacancy.
            if verifiedVacancy,enabled,let origin=expiredLightRecovery ?? visionReturn,
               origin.standby==sequence,origin.point==interruptedPlacementRevision,
               reason==Recovery.Cause.camera.rawValue,cueReturnNeedsVacancy,
               let point=ordinaryAIPlacement,hasPairedCameraEvidence,cameraHand==false,
               !currentFrameFencedByLateHazard,let d=driver,
               let receipt=retainedCameraReceipt(d,wall:clockWall),
               let frame=pairedClearFrame(capturedAt:capturedAt,now:now),
               expiredLightRecovery != nil || (!timed && visionClearIDs.contains(frame.frameID) &&
                   frame.capturedAtUptime==capturedAt && frame.freshPresentation(now:now,wall:clockWall)),
               frame.timestampSource=="cameraPresentation",
               (0..<CameraFrameTimestamp.safetyMaximumAge).contains(clockWall-frame.capturedAtUnix),
               (timed ? timedFrame(capturedAt,now:now,wall:clockWall,driver:d)==frame :
                  acceptsObservation(capturedAt:capturedAt,now:now,requireDarkEvidence:true)) {
                let requirePair=visionReturn != nil && needsAppearancePair
                let previous=clearSafetyFrames.last(where:{$0.frameID<frame.frameID})
                let effect=transientRecovery.recoverSingleObservation(scope:recoveryScope,target:point,
                    receipt:receipt,capturedAt:capturedAt,now:now,
                    requirePair:requirePair,priorVision:previous.flatMap {
                        visionClearIDs.contains($0.frameID) && $0.freshPresentation(now:now,wall:clockWall) &&
                            $0.capturedAtUnix<frame.capturedAtUnix ? $0.capturedAtUptime:nil
                    })
                if case .recovered=effect {
                    finishTransientRecovery(effect)
                    targetEmptyAt=capturedAt;requestReconcile();return
                }
            }
            if timed {return}
            let effect=transientRecovery.reduce(.verify(.init(enabled:enabled,hasTarget:target != nil,
                capturedAt:capturedAt,clearAt:matchingClearAt,
                healthyOFF:driver.map {fullOff($0,wall:clockWall)}==true,
                frameAdmissible:enabled && acceptsObservation(capturedAt:capturedAt,now:now,requireDarkEvidence:true),
                now:now,retainedReceipt:driver.flatMap {retainedCameraReceipt($0,wall:clockWall)},
                allowEarlierQualifiedFrame:hasPairedCameraEvidence)))
            guard case .recovered=effect else {return}
            finishTransientRecovery(effect)
            targetEmptyAt=capturedAt;requestReconcile();return
        }
        let recovering=suppressed && ((Self.placementInterruptions+["camera_frame_stale","request_lease_expired"]).contains(reason) || (target?.purpose=="capture" && reason=="capture_evidence_changed"))
        guard enabled,target != nil,(!suppressed || recovering),capturedAt>=emptyEvidenceAfter,
              (0..<1.5).contains(now-capturedAt),matchingClearAt != nil,
              acceptsObservation(capturedAt:capturedAt,now:now,requireDarkEvidence:recovering) else {resetHandRecoveryEvidence();return}
        if recovering {
            guard let driver,driver.requiresNewRevision != true else {resetHandRecoveryEvidence();return}
            if ["camera_frame_stale","request_lease_expired"].contains(reason),driver.reasonCode != reason || now-capturedAt>=0.5 {
                resetHandRecoveryEvidence();return
            }
            if let last=handEmptyLast {
                if capturedAt<=last {return}
                if capturedAt-last>0.6 {resetHandRecoveryEvidence()}
            }
            if handEmptyFirst == nil {handEmptyFirst=capturedAt}
            handEmptyLast=capturedAt;handEmptyCount+=1
            guard handEmptyCount>=3,capturedAt-handEmptyFirst!>=0.45 else {return}
            let recovered=reason=="request_lease_expired" ? "fresh_after_lease_expiry":reason=="camera_frame_stale" ? "fresh_after_camera_delay":target?.purpose=="centering" ? "centering_after_hand":"empty_after_hand"
            suppressed=false;reason=reason=="verified_dot_changed" ? "empty_after_dot_change":recovered;sequence+=1
            resetHandRecoveryEvidence()
        }
        targetEmptyAt=capturedAt;requestReconcile()
    }
    private func resetHandRecoveryEvidence() {expiredLightRecovery=nil;handEmptyFirst=nil;handEmptyLast=nil;handEmptyCount=0}
    private func invalidateCamera() {
        resetSafetyFrameScope()
        revokeWorkerPublication();cameraAt=nil;cameraHand=nil;clearAt=nil;targetEmptyAt=nil
        resetHandRecoveryEvidence();emptyEvidenceAfter=clockNow;requestReconcile()
    }
    private func cameraStreamChanged() {
        resetFrameStream();cameraAt=nil;cameraHand=nil;clearAt=nil;sequence+=1
        if wireSchema==2 {latchStandby("camera_stream_changed")}
        resetHandRecoveryEvidence()
        targetEmptyAt=nil;emptyEvidenceAfter=clockNow
        if target != nil {suppressed=true;reason="camera_stream_changed"}
        requestReconcile()
    }
    /// Exact metadata used for optical history and diagnostics. Hardware
    /// admission additionally checks the current receipt and its watermark.
    func diagnosticFrame(capturedAt:Double)->PhysicalLaserFrameBroker.Frame? {
        if let frame=currentFrame,frame.streamEpoch==streamEpoch,abs(frame.capturedAtUptime-capturedAt)<0.000001 {return frame}
        return pairedClearFrame(capturedAt:capturedAt,now:clockNow)
    }
    private func noteFrame(_ frame: PhysicalLaserFrameBroker.Frame?) {
        currentFrame=frame?.streamEpoch == streamEpoch ? frame:nil
    }
    /// Authority changes revoke outstanding worker snapshots without recursively
    /// ticking or latching a hardware fault. The caller's ordinary tick publishes
    /// the new epoch; normal target/hand/holding changes do not call this method.
    private func revokeWorkerPublication() {
        guard frameAuthorityActive else {return}
        resetFrameStream()
        currentFrame=nil;cameraAt=nil;cameraHand=nil;clearAt=nil;targetEmptyAt=nil
        sequence+=1
    }
    private func suppress(_ why: String) {
        guard target != nil else {return}
        if Self.placementInterruptions.contains(why),target?.source=="ai",target?.purpose==nil {
            cueReturnNeedsVacancy=true
        }
        resetHandRecoveryEvidence()
        if recoveringPlacementCoverage {
            if why=="hand_entered_board" {
                clearAt=nil;clearSafetyFrames.removeAll(keepingCapacity:true)
                emptyEvidenceAfter=clockNow;requestReconcile()
            }
            if Self.placementStops.contains(why) {return}
        }
        // Recoverable hand/capture observations must not downgrade an existing
        // different latch, including camera/lease faults with stricter recovery.
        if (Self.placementInterruptions+["capture_evidence_changed"]).contains(why),suppressed,reason != why {return}
        // Stone/capture sightings inhibit light without invalidating camera
        // clearance needed to accept that same observation after confirmed OFF.
        if why != "stone_seen_at_target" && why != "capture_evidence_changed" {
            clearSafetyFrames.removeAll(keepingCapacity:true)
        }
        suppressed=true;reason=why;targetEmptyAt=nil;emptyEvidenceAfter=clockNow;requestReconcile()
    }
    private func showAgain() {
        guard enabled,(target != nil || standbyFault != nil || gameFaultNeedsRecheck),let clearAt,(0..<1.5).contains(clockNow-clearAt) else {return}
        if controllerResetRequired || gameFaultNeedsRecheck {
            guard let driver,driver.mode=="hardware",fullOff(driver,wall:clockWall),driver.requiresNewRevision != true,
                  driver.reasonCode != "controller_fault" else {return}
            if gameFaultNeedsRecheck {awaitingFaultResume=true}
            controllerResetRequired=false;gameFaultNeedsRecheck=false;gameFaultRecheckReason=nil;activeHardFault=nil
        }
        if standbyFault != nil {standbyFault=nil;holdingInterrupted=false;closeMotorLifecycle()}
        transientRecovery.reduce(.cancel);deferredColdStandby=nil;targetEmptyAt=nil;emptyEvidenceAfter=clockNow
        interruptedPlacement=nil
        resetHandRecoveryEvidence()
        blockedMove=nil;suppressed=false;reason="explicit_show_again";sequence+=1;requestReconcile()
    }
    func physicalOffCameraReady(now:Double)->Bool {
        guard cameraContext != nil,let clearAt else {return false}
        return (0..<1.5).contains(now-clearAt)
    }
    /// Fault-paused games require an explicit native recheck plus a fresh
    /// healthy OFF receipt. This cannot reset firmware or start the game.
    private func confirmPhysicalLaserOff(session:PlaySession)->Bool {
        guard !enabled,session.valid,let cameraContext else {return false}
        awaitingFaultResume=false
        manualDarkBarrier = .init(confirmationID:UUID(),assertedSession:session,session:session,context:cameraContext,epoch:streamEpoch,
            frameID:currentFrame?.frameID ?? 0,uptime:clockNow,wall:clockWall)
        return true
    }
    private func refreshManualDarkBarrier(session:PlaySession?=nil,context:String?=nil) {
        // The user's physical switch-off remains in force while guidance is
        // disabled. A new game/view must nevertheless earn its own fresh proof.
        guard !enabled,let old=manualDarkBarrier else {return}
        manualDarkBarrier = .init(confirmationID:old.confirmationID,assertedSession:old.assertedSession,session:session ?? old.session,context:context ?? cameraContext ?? old.context,
            epoch:streamEpoch,frameID:currentFrame.flatMap {$0.streamEpoch==streamEpoch ? $0.frameID:nil} ?? 0,
            uptime:clockNow,wall:clockWall)
    }
    private func manualDarkFrame(capturedAt:Double,now:Double,session:UUID?=nil)->PhysicalLaserFrameBroker.Frame? {
        let candidate=hasPairedCameraEvidence ? pairedClearFrame(capturedAt:capturedAt,now:now):currentFrame
        guard !enabled,let barrier=manualDarkBarrier,session==nil || session==barrier.session.session,
              barrier.context==cameraContext,barrier.epoch==streamEpoch,
              let frame=candidate,frame.streamEpoch==barrier.epoch,frame.frameID>barrier.frameID,
              frame.timestampSource=="cameraPresentation",abs(frame.capturedAtUptime-capturedAt)<0.000001,
              (0..<1.5).contains(now-capturedAt),clearEvidenceAt(capturedAt:capturedAt,now:now) != nil,
              frame.capturedAtUptime>=barrier.uptime+0.3,frame.capturedAtUnix>=barrier.wall+0.3 else {return nil}
        return frame
    }
    func hasManualPhysicalOff(session:PlaySession)->Bool {
        !enabled && manualDarkBarrier?.session == session && manualDarkBarrier?.assertedSession == session
    }
    func manualPhysicalOffScope(session:PlaySession)->ManualPhysicalOffScope? {
        guard hasManualPhysicalOff(session:session),let barrier=manualDarkBarrier,
              barrier.context==cameraContext,barrier.epoch==streamEpoch else {return nil}
        return .init(confirmationID:barrier.confirmationID,session:session,context:barrier.context,epoch:barrier.epoch)
    }
    func manualPlacementAuthority(session:PlaySession,now:Double,capturedAt:Double?=nil)->ManualPlacementAuthority? {
        guard hasManualPhysicalOff(session:session),let barrier=manualDarkBarrier,
              let stamp=capturedAt ?? currentFrame?.capturedAtUptime,
              let frame=manualDarkFrame(capturedAt:stamp,now:now,session:session.session) else {return nil}
        return .init(confirmationID:barrier.confirmationID,session:session,context:barrier.context,
                     epoch:barrier.epoch,frameID:frame.frameID,capturedAt:frame.capturedAtUptime)
    }
    struct TakeBackAuthority: Equatable {
        let context: String
        let epoch: UUID
        let revision: Int
        let physicalOffConfirmation: UUID?
    }
    func takeBackAuthority(session:PlaySession,capturedAt:Double,now:Double,wall:Double)->TakeBackAuthority? {
        guard playSession == nil,target == nil,alignmentPreparation == nil,lastAction == "off",
              let cameraContext,(0..<1.5).contains(now-capturedAt) else {return nil}
        if let manual=manualPlacementAuthority(session:session,now:now,capturedAt:capturedAt) {
            return .init(context:manual.context,epoch:manual.epoch,revision:sequence,physicalOffConfirmation:manual.confirmationID)
        }
        guard let driver,driver.mode=="hardware",fullOff(driver,wall:wall),
              driver.motorsHeld != true,driver.motorBusPowered != true,
              clearEvidenceAt(capturedAt:capturedAt,now:now) != nil,
              acceptsObservation(capturedAt:capturedAt,now:now,requireDarkEvidence:true,wall:wall) else {return nil}
        return .init(context:cameraContext,epoch:streamEpoch,revision:sequence,physicalOffConfirmation:nil)
    }
    func readyToResumeFaultPausedGame(session:UUID,now:Double,wall:Double)->Bool {
        if !enabled,manualDarkBarrier != nil,let frame=currentFrame {
            return manualDarkFrame(capturedAt:frame.capturedAtUptime,now:now,session:session) != nil
        }
        guard !gameFaultNeedsRecheck,!controllerResetRequired,!holdingInterrupted,!transientRecovery.isPending,
              let clearAt,(0..<1.5).contains(now-clearAt),let driver,
              driver.mode=="hardware",fullOff(driver,wall:wall),driver.requiresNewRevision != true,
              driver.reasonCode != "controller_fault" else {return false}
        if enabled {return true}
        // Explicit recheck can also be followed by disabling guidance. Resume
        // then verifies the board in darkness without asserting a physical
        // switch-off or authorizing the still-pending placement cue.
        guard let frame=currentFrame,abs(frame.capturedAtUptime-clearAt)<0.000001 else {return false}
        return acceptsObservation(capturedAt:frame.capturedAtUptime,now:now,requireDarkEvidence:true,wall:wall)
    }
    private func currentHardFaultScope(_ d:DriverStatus?,wall:Double,revision:Int?=nil)->PlaySession? {
        guard enabled,let d,d.mode=="hardware",d.producer==producer,d.sequence==(revision ?? sequence),
              d.schemaVersion==wireSchema,(0..<PhysicalGuidanceContract.driverStatusMaxAgeSeconds).contains(wall-d.updatedAtUnix),
              let session=playSession,session.valid else {return nil}
        if wireSchema==2 {
            // Capability withdrawal may itself be the fault; identity is still
            // mandatory. A malformed or unrelated status cannot pause a game.
            guard d.playSession==session,d.cameraContext==cameraContext,cameraContext != nil,
                  d.streamEpoch==streamEpoch,let standbySetup,d.setupId==standbySetup else {return nil}
        } else {
            // Legacy status has no session echo. The producer/revision binds
            // the native session: setPlaySession always advances the revision.
            if let target,target.session != session.session || target.source != session.source || target.size != session.size {return nil}
            if let p=alignmentPreparation,p.session != session.session || p.size != session.size {return nil}
        }
        return session
    }
    private var ordinaryAIPlacement:Target? {
        guard wireSchema==2,let target,target.purpose==nil,target.source=="ai",
              recoveryOperation(target).owner==playSession else {return nil}
        return target
    }
    private func isBoardCapture(_ status:DriverStatus)->Bool {
        target?.purpose=="capture" && belongsToBoardPlay(target) &&
            status.capabilities?.contains("capturedStoneIndication")==true
    }
    private var interruptedPlacementRevision:Int? {
        guard let interruptedPlacement,interruptedPlacement.target==ordinaryAIPlacement,
              interruptedPlacement.scope==recoveryScope else {return nil}
        return interruptedPlacement.sequence
    }
    private var recoveringPlacementCoverage:Bool {
        transientRecovery.isPending && reason==Recovery.Cause.evidence.rawValue &&
            interruptedPlacementRevision != nil
    }
    private func latchStandby(_ why: String) {
        transientRecovery.reduce(.cancel)
        if why=="controller_fault" {standbyFault=why;controllerResetRequired=true}
        else if standbyFault == nil {standbyFault=why}
        holdingInterrupted=true;revokeMotorReadiness()
        targetEmptyAt=nil;emptyEvidenceAfter=clockNow
    }
    private func fullOff(_ status: DriverStatus, wall: Double) -> Bool {
        status.producer==producer && status.sequence==sequence && status.schemaVersion==wireSchema &&
        (0..<PhysicalGuidanceContract.driverStatusMaxAgeSeconds).contains(wall-status.updatedAtUnix) && ["hardware","simulation"].contains(status.mode) &&
        status.state=="off" && !status.laserOn && status.offSinceUnix.map {$0.isFinite && $0<=status.updatedAtUnix} == true &&
        (status.schemaVersion==1 || (status.mode=="hardware" && status.motorsHeld==false && status.motorBusPowered==false))
    }
    private func matchedStandby(_ status: DriverStatus) -> Bool {
        status.schemaVersion==2 && status.capabilities?.contains("darkMotorStandbyV1")==true &&
        playSession != nil && status.playSession==playSession && cameraContext != nil && status.cameraContext==cameraContext &&
        status.streamEpoch==streamEpoch && standbySetup != nil && status.setupId==standbySetup
    }
    private func matchedTransition(_ status:DriverStatus)->Bool {
        if matchedStandby(status) {return true}
        // A cold schema2 OFF replacement can report uncertain output before
        // its first confirmed OFF supplies the setup identity. Accept only
        // liveness for the exact current scope; do not adopt this setup, grant
        // motor admission or treat the transition as darkness. The same3s
        // deadline still bounds the wait, including a nullable closing scope.
        if lastAction=="off",!standbyReady,!mayHaveMotorSession,standbySetup==nil,
           status.schemaVersion==2,status.capabilities?.contains("darkMotorStandbyV1")==true,
           status.playSession==playSession,cameraContext != nil,status.cameraContext==cameraContext,
           status.streamEpoch==streamEpoch,status.setupId.map({!$0.isEmpty})==true {return true}
        // Pause revokes the play session before its OFF acknowledgement. The
        // host can report an uncertain, bounded handoff for this nullable scope.
        return closingStandby && lastAction=="off" && playSession==nil && status.playSession==nil &&
            status.schemaVersion==2 && status.capabilities?.contains("darkMotorStandbyV1")==true &&
            cameraContext != nil && status.cameraContext==cameraContext && status.streamEpoch==streamEpoch &&
            standbySetup != nil && status.setupId==standbySetup
    }
    // A dark recognition frame may arrive well after the hand left. Only
    // credit a withdrawal contained in this same confirmed dark interval.
    static func coversDeparture(_ press:ClockPressEstimate,offSince:Double,updated:Double,
                                wallOffset:Double,through:Double)->Bool {
        guard press.valid,let lower=press.observedLower,let upper=press.observedUpper,
              lower.isFinite,upper.isFinite,lower<=press.time,press.time<=upper,upper<=through,
              offSince.isFinite,updated.isFinite,wallOffset.isFinite else{return false}
        let first=min(lower,press.earliestPlausibleTime)
        let last=max(upper,press.latestPlausibleTime)
        return first+wallOffset>=offSince && last+wallOffset<=updated && last<=through
    }
    func permitsDeparture(_ press:ClockPressEstimate,through stamp:Double,now:Double,wall:Double,
                          epoch:UUID,context:String?)->Bool {
        guard press.valid,let lower=press.observedLower,lower>=clockModeSince,
              press.earliestPlausibleTime>=clockModeSince,standbyLinkRecovery==nil,
              manualDarkBarrier==nil else{return false}
        if !enabled && !mayHaveIlluminated && !mayHaveMotorSession {return true}
        guard epoch==streamEpoch,context==cameraContext,let d=driver,
              d.mode=="hardware",d.illuminationConfirmed != true,d.requiresNewRevision != true,
              let frame=pairedClearFrame(capturedAt:stamp,now:now),
              acceptsObservation(capturedAt:stamp,now:now,requireDarkEvidence:true,wall:wall),
              let since=d.state=="off" ? d.offSinceUnix:d.beamOffSinceUnix else{return false}
        // Reject a clock discontinuity rather than inferring an earlier OFF.
        let offset=frame.capturedAtUnix-frame.capturedAtUptime
        guard abs(offset-(wall-now))<0.05 else{return false}
        return Self.coversDeparture(press,offSince:since,updated:d.updatedAtUnix,wallOffset:offset,through:stamp) &&
            Self.coversDeparture(press,offSince:since,updated:d.updatedAtUnix,wallOffset:wall-now,through:stamp)
    }
    /// Darkness permits recognition; only a genuine full OFF permits shutdown.
    /// Powered darkness also requires a fresh thermal sample and exact session,
    /// camera, setup and optical watermark. A request is never an acknowledgement.
    func acceptsObservation(capturedAt:Double,now:Double,requireDarkEvidence:Bool=false,wall:Double?=nil,
                            allowCurrentInvalidFrame:Bool=false)->Bool {
        guard standbyLinkRecovery==nil else {return false}
        if !enabled,manualDarkBarrier != nil {return manualDarkFrame(capturedAt:capturedAt,now:now) != nil}
        var observationFrame=currentFrame
        if hasPairedCameraEvidence {
            if allowCurrentInvalidFrame,cameraHand != true,let currentFrame,!currentFrameFencedByLateHazard,
               currentFrame.streamEpoch==streamEpoch,
               currentFrame.capturedAtUptime>=cameraScopeBeganAt,
               (0..<1.5).contains(now-capturedAt),
               abs(currentFrame.capturedAtUptime-capturedAt)<0.000001 {
                // This query certifies darkness. The current frame can show
                // invalid alignment and still let the model diagnose/recover it.
                observationFrame=currentFrame
            } else {
                guard let exact=pairedClearFrame(capturedAt:capturedAt,now:now) else {return false}
                observationFrame=exact
            }
        }
        let deferredStandby=deferringColdStandby
        guard mayHaveIlluminated || mayHaveMotorSession || requireDarkEvidence || monitoredBoardPlay || deferredStandby else {return true}
        let wall=wall ?? clockWall
        guard let driver,driver.producer==producer,driver.sequence==sequence,
              driver.schemaVersion==wireSchema,(0..<PhysicalGuidanceContract.driverStatusMaxAgeSeconds).contains(wall-driver.updatedAtUnix),
              !driver.laserOn else {return false}
        if deferredStandby {
            guard matchedStandby(driver),fullOff(driver,wall:wall),driver.requiresNewRevision != true,
                  driver.illuminationConfirmed != true else {return false}
        }
        if recoveringPlacementCoverage {
            guard capturedAt>=emptyEvidenceAfter,matchedStandby(driver),fullOff(driver,wall:wall),
                  driver.setupId==interruptedPlacement?.setup,
                  driver.requiresNewRevision != true,
                  driver.reasonCode==nil || Self.transientReasons.contains(driver.reasonCode!) else {return false}
        }
        let off: Double
        let watermark: EvidenceAfter?
        if fullOff(driver,wall:wall),let since=driver.offSinceUnix {
            off=since;watermark=driver.evidenceAfter
        } else {
            guard matchedStandby(driver),driver.mode=="hardware",driver.requiresNewRevision != true,
                  driver.motorBusPowered==true,
                  (driver.state=="holding" && driver.motorsHeld==true || driver.state=="cooling" && driver.motorsHeld==false),
                  driver.thermal?.admissible(statusAge:wall-driver.updatedAtUnix,updatedAtUnix:driver.updatedAtUnix)==true,
                  let since=driver.beamOffSinceUnix,since.isFinite else {return false}
            off=since;watermark=driver.darkEvidenceAfter
        }
        guard off<=driver.updatedAtUnix,wall-(now-capturedAt)>=off+0.3 else {return false}
        if driver.mode == "hardware" {
            guard let frame=observationFrame,let watermark,
                  frame.streamEpoch==streamEpoch,frame.streamEpoch==watermark.streamEpoch,
                  frame.frameID>watermark.frameID,abs(frame.capturedAtUptime-capturedAt)<0.000001,
                  frame.timestampSource==watermark.timestampSource else {return false}
            let delay: Double
            if frame.timestampSource == "cameraPresentation" {delay=0.3}
            else if frame.timestampSource == "callback",let bound=watermark.callbackFlushSeconds,bound.isFinite,bound>=0.3 {delay=bound}
            else {return false}
            guard frame.capturedAtUnix>=off+delay else {return false}
        } else if driver.mode != "simulation" {return false}
        return true
    }
    private func updateMotorDisplay(wall: Double) {
        guard let driver,driver.producer==producer,
              (driver.sequence==sequence || holdingInterrupted),
              (0..<PhysicalGuidanceContract.driverStatusMaxAgeSeconds).contains(wall-driver.updatedAtUnix) else {
            motorMessage=mayHaveMotorSession ? "Waiting for motor status":"Motor holding is off"
            temperatureMessage="Temperature unavailable";return
        }
        motorMessage=driver.state=="transitioning" ? "Changing laser mode · waiting for confirmation":
            driver.state=="holding" && driver.motorsHeld==true && !driver.laserOn ? "Holding · laser off":
            driver.state=="cooling" && driver.motorsHeld==false && !driver.laserOn ? "Cooling · motors released":
            fullOff(driver,wall:wall) ? "Motors off":driver.motorBusPowered==true ? "Motors active": "Motor status unavailable"
        if holdingInterrupted {motorMessage=controllerResetRequired ? "Controller stopped; reset required":"Motor holding stopped · check the driver before retrying"}
        guard driver.motorBusPowered==true,driver.state != "off",let t=driver.thermal,t.fresh(statusAge:wall-driver.updatedAtUnix,updatedAtUnix:driver.updatedAtUnix),let base=t.baseC,let tilt=t.tiltC else {
            temperatureMessage="Temperature unavailable";return
        }
        func axis(_ name:String,_ current:Double,_ maximum:Double?,_ trend:Double?) -> String {
            var result=String(format:"%@ %.0f°C",name,current)
            if let maximum,maximum.isFinite {result+=String(format:" · max %.0f°C",maximum)}
            if let trend,trend.isFinite {result+=String(format:" · %+.1f°C/min",trend)}
            return result
        }
        temperatureMessage=axis("Base",base,t.maxBaseC,t.baseTrendCPerMinute)+"\n"+axis("Tilt",tilt,t.maxTiltC,t.tiltTrendCPerMinute)
    }
    private func beginTransientRecovery(_ d:DriverStatus?,now:Double,wall:Double) {
        guard enabled,!gameFaultNeedsRecheck,!controllerResetRequired,
              let d,d.producer==producer,d.schemaVersion==wireSchema,
              ["hardware","simulation"].contains(d.mode),(0..<PhysicalGuidanceContract.driverStatusMaxAgeSeconds).contains(wall-d.updatedAtUnix),
              let code=d.reasonCode,let cause=Recovery.Cause(rawValue:code),
              cameraContext != nil,blockedMove==nil,
              standbyFault==nil || standbyFault=="driver_link_lost" else {return}
        let placementStop=cause == .evidence && d.sequence==interruptedPlacementRevision &&
            d.setupId==interruptedPlacement?.setup &&
            (d.sequence==sequence || !transientRecovery.isPending && Self.placementStops.contains(reason))
        guard d.sequence==sequence || placementStop,
              !suppressed || (Self.placementInterruptions+["capture_evidence_changed","driver_link_lost"]+Self.transientReasons).contains(reason) ||
                  placementStop && reason=="stone_seen_at_target" else {return}
        if wireSchema==2 {guard currentHardFaultScope(d,wall:wall,revision:placementStop ? d.sequence:nil) != nil else {return}}
        let hostCameraStop=(cause == .camera || cause == .hand && (ordinaryAIPlacement != nil || isBoardCapture(d))) &&
            wireSchema==2 && lastAction=="point" &&
            ["transitioning","holding","cooling","off"].contains(d.state)
        guard d.state=="fault" || d.requiresNewRevision==true || hostCameraStop ||
                (d.state=="off" && (reason=="driver_link_lost" || standbyFault=="driver_link_lost")) else {return}
        // The host can publish the old point revision during its priority SB.
        // Joining that handoff does not count the transitional status as dark.
        let joiningTransition=d.state=="transitioning" && d.laserOn && d.illuminationConfirmed==false &&
            d.offSinceUnix==nil && d.evidenceAfter==nil && d.beamOffSinceUnix==nil && d.darkEvidenceAfter==nil
        let joiningHold=d.state=="holding" && !d.laserOn && d.motorsHeld==true
        let eligiblePose=hostCameraStop && (joiningTransition || joiningHold)
        var thermalRejection:ThermalStatus.Rejection?
        let retainWarm=eligiblePose && canRetainCameraHold(d,wall:wall,
            allowKnownHand:ordinaryAIPlacement != nil || isBoardCapture(d),
            observeThermalRejection:input.tracing ? {thermalRejection=$0}:nil)
        // Retry deliberately leaves a fault-paused game targetless until the
        // user resumes. Its OFF heartbeat can still expire in that interval.
        // Retain that explicit retry intent so a rejected OFF revision can earn
        // a new receipt/witness streak, without creating a play session/target.
        guard playSession != nil || target != nil || awaitingFaultResume else {return}
        if cause == .camera {
            if cameraReviewSequence==nil {
                requireDark(d.reasonCode ?? "host_camera_alarm",action:retainWarm ? "standby":"off")
            }
            traceCameraRecoveryAdmission(d,wall:wall,trigger:"host",retainWarm:retainWarm,thermalRejection:thermalRejection,
                                         preconditionRejection:eligiblePose ? "standby_precondition":"no_retained_host_handoff")
        }
        if cause == .evidence,wireSchema==2,playSession?.source=="ai",target==nil,allowsTargetlessStandby,
           lastAction=="standby",lastRetainOnly==false,motorAdmission.armingStartedAt != nil,
           d.requiresNewRevision==true,(d.state=="fault" || fullOff(d,wall:wall)),let setup=d.setupId {
            // An inconclusive cold fit shouldn't repeatedly interrupt the board
            // witness. Keep this game and camera scope on an independently
            // confirmed full OFF until it needs a point or the scope changes.
            deferredColdStandby=(recoveryScope,setup)
        }
        if placementStop {cueReturnNeedsVacancy=true}
        let timingOnly = retainWarm && cause == .camera && d.expiredLightSequence==d.sequence &&
            d.capabilities?.contains("lightExpiryV1")==true && d.sequence==interruptedPlacementRevision &&
            d.setupId==interruptedPlacement?.setup && cameraHand==false && !suppressed &&
            !currentFrameFencedByLateHazard && d.requiresNewRevision != true && withheldPointRevision != d.sequence
        enterTransientRecovery(cause:cause,setup:d.setupId,now:now,retainWarm:retainWarm,timed:timingOnly)
        if timingOnly {expiredLightRecovery=(d.sequence,nil)}
    }
    /// The camera gate can expire before the host's matching timeout reaches
    /// the status mailbox. Classify that local event BEFORE changing revision,
    /// so both orderings use the same receipt/witness/target recovery state machine.
    private func beginLocalCameraRecovery(now:Double,wall:Double) {
        guard let d=driver else {return}
        let capture=isBoardCapture(d)
        let knownHandGap=cameraAt==nil && cameraHand==true && reason=="hand_entered_board" &&
            (ordinaryAIPlacement != nil || capture) && !currentFrameFencedByLateHazard &&
            currentFrame.map {
                $0.timestampSource=="cameraPresentation" && now >= $0.capturedAtUptime &&
                    now < $0.capturedAtUptime+CameraFrameTimestamp.safetyMaximumAge
            }==true
        // A valid hand verdict can overtake a dark return. Suppression
        // has already revoked vacancy. Keep the move identity only for
        // a fresh, paired hand on this exact warm camera handoff.
        let interruptedReturn=warmPointOrigin?.returning==true && ordinaryAIPlacement != nil &&
            reason=="hand_entered_board" && cameraAt != nil && cameraAt==freshPositiveHandAt(now:now)
        // A capture may be withdrawn before the host even publishes its point
        // status. Allow only the verified standby receipt that gave this exact
        // point its origin. The host still has to confirm no travel and earn SB.
        let awaitingCapturePoint=capture && warmPointOrigin.map {
            $0.revision==sequence && d.sequence==$0.standbyRevision
        }==true && confirmsDarkHold(d,wall:wall)
        guard wireSchema==2,lastAction=="point",target != nil,(!suppressed || knownHandGap || interruptedReturn),
              !transientRecovery.isPending,!gameFaultNeedsRecheck,!controllerResetRequired,
              standbyFault==nil,!closingStandby,blockedMove==nil,
              awaitingCapturePoint || currentHardFaultScope(d,wall:wall) != nil,
              d.reasonCode==nil,d.requiresNewRevision != true,
              ["approaching","adequate","refining","spot_not_found","holding"].contains(d.state) else {return}
        let stale=cameraHand==false && cameraAt.map {now-$0>=0.7}==true
        // A known hand on an invalid frame can only request darkness. A
        // stationary cue still needs its current optical source to join SB.
        let lostStationaryCue=target.map { point in
            return cameraAt==nil && (localCueEligible || capture || knownHandGap && dotProof != nil) &&
                d.state=="adequate" && d.laserOn && d.illuminationConfirmed==true &&
                d.opticalEvidence?.current(now:now,wall:wall,producer:producer,sequence:sequence,
                    target:point,context:cameraContext,epoch:streamEpoch,thermal:d.thermal,schema:wireSchema)==true
        } ?? false
        // A dark point startup status is not proof of a stationary pose.
        // It can request a bounded interruption of its exact warm handoff.
        // The host must check that travel hasn't started and confirm SB.
        let lostWarmHandoff=(cameraAt==nil || interruptedReturn) && (ordinaryAIPlacement != nil || capture) && !d.laserOn &&
            d.illuminationConfirmed==false && ["holding","approaching"].contains(d.state) &&
            warmPointOrigin.map {
                $0.revision==sequence && (d.sequence==sequence || awaitingCapturePoint) &&
                    d.thermal?.controllerSession==$0.controllerSession &&
                    (d.thermal?.controllerGeneration==$0.generation || d.thermal?.controllerGeneration==$0.generation+1) &&
                    (!capture || $0.epoch.map {epoch in d.thermal?.controllerEpoch.map {$0>=epoch}==true}==true)
            }==true
        guard stale || lostStationaryCue || lostWarmHandoff else {return}
        if cameraReviewSequence==nil {
            requireDark(stale ? "camera_frame_stale":"camera_authority_unavailable",frame:currentFrame)
        }
        let eligiblePose=d.state != "holding" || confirmsDarkHold(d,wall:wall)
        var thermalRejection:ThermalStatus.Rejection?
        let retainWarm=eligiblePose && canRetainCameraHold(d,wall:wall,allowKnownHand:knownHandGap || interruptedReturn,
            observeThermalRejection:input.tracing ? {thermalRejection=$0}:nil)
        traceCameraRecoveryAdmission(d,wall:wall,trigger:"native",retainWarm:retainWarm,thermalRejection:thermalRejection,
                                     preconditionRejection:eligiblePose ? "standby_precondition":"invalid_held_pose")
        let visionOnly=retainWarm && lostStationaryCue && (timeoutAtPoint==sequence || appearanceAtPoint==sequence) &&
            d.sequence==sequence && d.setupId==interruptedPlacement?.setup && cameraHand==nil
        let source=sequence
        enterTransientRecovery(cause:.camera,setup:d.setupId,now:now,retainWarm:retainWarm,visionOnly:visionOnly)
        if visionOnly {
            visionReturn=(source,nil)
            needsAppearancePair=appearanceAtPoint==source
            if needsAppearancePair {recoveryTrace?.route="appearance"}
        }
    }
    private func canRetainCameraHold(_ d:DriverStatus,wall:Double,allowKnownHand:Bool=false,
                                    observeThermalRejection:((ThermalStatus.Rejection?) -> Void)?)->Bool {
        standbyEnabled && standbyReady && standbyFault==nil && target != nil &&
            (cameraHand==false || (cameraHand==nil || allowKnownHand) && playSession?.source=="ai") &&
            matchedStandby(d) && d.mode=="hardware" && d.requiresNewRevision != true &&
            d.motorBusPowered==true && d.thermal?.policy=="warm_hold" &&
            d.thermal?.admissible(statusAge:wall-d.updatedAtUnix,updatedAtUnix:d.updatedAtUnix,
                                  observeRejection:observeThermalRejection)==true
    }
    private func confirmsExistingDarkStandby(_ d:DriverStatus,wall:Double)->Bool {
        lastAction=="standby" && playSession?.source=="ai" && mayHaveMotorSession && confirmsDarkHold(d,wall:wall)
    }
    private func confirmsDarkHold(_ d:DriverStatus,wall:Double)->Bool {
        matchedStandby(d) && d.producer==producer && d.mode=="hardware" &&
            (0..<PhysicalGuidanceContract.driverStatusMaxAgeSeconds).contains(wall-d.updatedAtUnix) &&
            d.state=="holding" && !d.laserOn && d.illuminationConfirmed != true &&
            d.motorsHeld==true && d.motorBusPowered==true && d.requiresNewRevision != true &&
            d.reasonCode==nil && d.offSinceUnix==nil && d.evidenceAfter==nil &&
            d.beamOffSinceUnix.map {$0.isFinite && $0<=d.updatedAtUnix}==true &&
            d.darkEvidenceAfter?.streamEpoch==streamEpoch && d.thermal?.policy=="warm_hold" &&
            d.thermal?.admissible(statusAge:wall-d.updatedAtUnix,updatedAtUnix:d.updatedAtUnix)==true
    }
    private func traceCameraRecoveryAdmission(_ d:DriverStatus,wall:Double,trigger:String,retainWarm:Bool,
                                               thermalRejection:ThermalStatus.Rejection?,preconditionRejection:String) {
        guard input.tracing else {return}
        let statusAgeMs=(wall-d.updatedAtUnix)*1000
        var fields=["producer":producer.uuidString,"statusSequence":String(d.sequence),"statusState":d.state,
                    "trigger":trigger,"retainWarm":String(retainWarm),
                    "warmRejection":retainWarm ? "none":thermalRejection?.rawValue ?? preconditionRejection]
        if let sample=d.thermal?.sampleSequence {fields["thermalSampleSequence"]=String(sample)}
        var metrics=["statusUpdatedAtUnix":d.updatedAtUnix,"statusAgeMs":statusAgeMs]
        if let received=d.thermal?.receivedAtUnix,received.isFinite {metrics["thermalReceivedAtUnix"]=received}
        if let age=d.thermal?.sampleAgeUpperMs,age.isFinite {
            metrics["thermalSampleAgeUpperMs"]=age
            let causalAge=age+statusAgeMs
            if causalAge.isFinite {metrics["thermalCausalAgeUpperMs"]=causalAge}
        }
        effects.append(.trace("camera_recovery_admission",fields:fields,metrics:metrics))
    }
    private func enterTransientRecovery(cause:Recovery.Cause,setup:String?,now:Double,retainWarm:Bool=false,timed:Bool=false,visionOnly:Bool=false) {
        visionReturn=nil;visionClearIDs.removeAll()
        if input.tracing,cause == .camera,let prior=interruptedPlacement,interruptedPlacementRevision==sequence {
            recoveryTrace = .init(point:sequence,target:prior.target,scope:prior.scope,setup:prior.setup,
                                  route:visionOnly ? "vision_timeout":timed ? "timed":"ordinary")
            if traceTransitionWake {traceReturn("wake","transition")}
            traceReturn("admission",retainWarm ? "retained":"refused",frameID:currentFrame?.frameID,capture:currentFrame?.capturedAtUptime)
            if !retainWarm {recoveryTrace=nil}
        }
        // Once a verified cue has gone dark, a stone could have been placed
        // during a gap even if no hand was classified. Reuse the same positive
        // vacancy check on local and host-initiated interruptions. A general
        // move observation can include uncertain occupancy.
        if cause == .hand || (cause == .camera && interruptedPlacementRevision==sequence),
           target?.source=="ai",target?.purpose==nil {
            cueReturnNeedsVacancy=true
        }
        if retainWarm {
            retainedCameraSourceRevision=sequence
            transientRecovery.reduce(.beginRetainedCamera(recoveryScope,recoveryOperation(target),setup:setup,at:now))
        } else {
            transientRecovery.reduce(.begin(recoveryScope,recoveryOperation(target),setup:setup,cause:cause,at:now))
        }
        standbyFault=nil;holdingInterrupted=false;suppressed=target != nil;reason=cause.rawValue
        targetEmptyAt=nil;emptyEvidenceAfter=now;resetHandRecoveryEvidence()
        // The new OFF or retained standby revision must earn its own receipt.
        sequence+=1
    }
    private func advanceTransientRecovery(now:Double,wall:Double) {
        guard transientRecovery.isPending else {return}
        var receipt:Recovery.Receipt?
        if !gameFaultNeedsRecheck,!controllerResetRequired,standbyFault==nil,
           let d=driver,fullOff(d,wall:wall),d.requiresNewRevision != true,
           d.reasonCode==nil || Self.transientReasons.contains(d.reasonCode!) {
            receipt = .init(scope:.init(schema:d.schemaVersion,session:d.playSession,context:d.cameraContext,
                epoch:d.streamEpoch),setup:d.setupId,offSince:d.offSinceUnix,watermark:d.evidenceAfter)
        }
        if receipt == nil,transientRecovery.isRetainedCameraPending,let d=driver {
            receipt=retainedCameraReceipt(d,wall:wall)
        }
        // Keep the original bounded dark hold until the board controller
        // confirms the move. A provisional sighting grants no new authority.
        let occupiedHold=transientRecovery.isRetainedCameraPending && ordinaryAIPlacement != nil &&
            suppressed && reason=="stone_seen_at_target"
        let timed=clearAt.flatMap {stamp in driver.flatMap {timedFrame(stamp,now:now,wall:wall,driver:$0)}} != nil
        let effect=transientRecovery.reduce(.observe(.init(scope:recoveryScope,target:target,enabled:enabled,
            cause:occupiedHold ? .camera:Recovery.Cause(rawValue:reason),receipt:receipt,clearAt:clearAt,
            frameAdmissible:enabled && clearAt.map {acceptsObservation(capturedAt:$0,now:now,requireDarkEvidence:true)}==true,
            now:now,positiveHandAt:ordinaryAIPlacement != nil ? freshPositiveHandAt(now:now):nil,timedExposure:timed,
            ordinaryPlacement:ordinaryAIPlacement != nil)))
        if input.tracing,receipt?.retainedHold==true,transientRecovery.isRetainedCameraPending,
           recoveryTrace != nil {
            if recoveryTrace?.dark==false {
                recoveryTrace?.dark=true
                traceReturn("dark","confirmed",frameID:receipt?.watermark?.frameID)
            }
            if timed,let stamp=clearAt,let frame=pairedClearFrame(capturedAt:stamp,now:now),
               recoveryTrace?.timedFrame != frame.frameID {
                recoveryTrace?.timedFrame=frame.frameID
                traceReturn("timed_frame","eligible",frameID:frame.frameID,capture:stamp)
            }
        }
        if effect == .scopeChanged {
            suppressed=target != nil;reason="recovery_scope_changed"
            if wireSchema==2 {latchStandby("recovery_scope_changed")}
        } else {finishTransientRecovery(effect)}
    }
    private func retainedCameraReceipt(_ d:DriverStatus,wall:Double)->Recovery.Receipt? {
        guard transientRecovery.isRetainedCameraPending,
           !gameFaultNeedsRecheck,!controllerResetRequired,standbyFault==nil,
           d.sequence==sequence,confirmsDarkHold(d,wall:wall),let since=d.beamOffSinceUnix,
           let watermark=d.darkEvidenceAfter else {return nil}
        return .init(scope:.init(schema:d.schemaVersion,session:d.playSession,context:d.cameraContext,
            epoch:d.streamEpoch),setup:d.setupId,offSince:since,watermark:watermark,retainedHold:true)
    }
    private func finishTransientRecovery(_ effect:Recovery.Effect) {
        guard case let .recovered(stamp,cause)=effect else {return}
        if input.tracing,recoveryTrace != nil {
            let id=pairedClearFrame(capturedAt:stamp,now:clockNow)?.frameID
            recoveryTrace?.verified=true
            traceReturn("vacancy","accepted",frameID:id,capture:stamp)
            traceReturn("recovery","verified",frameID:id,capture:stamp)
        }
        visionReturn=nil;visionClearIDs.removeAll()
        suppressed=false;reason=cause.recoveredReason
        targetEmptyAt=nil;emptyEvidenceAfter=stamp;resetHandRecoveryEvidence()
    }
    private func advanceStandbyLinkRecovery(now:Double,wall:Double)->HardFault? {
        guard let recovery=standbyLinkRecovery,let lost=unresolvedLinkLoss else {return nil}
        func fail()->HardFault {
            standbyLinkRecovery=nil
            return .init(session:lost.session,requestSequence:lost.sequence,
                         reason:"driver_link_lost",detectedAtUptime:now)
        }
        guard recovery.scope==recoveryScope,recovery.setup==standbySetup,
              enabled,standbyEnabled,!closingStandby,allowsTargetlessStandby,target==nil,alignmentPreparation==nil,
              !gameFaultNeedsRecheck,!controllerResetRequired,standbyFault=="driver_link_lost",
              lastAction=="off",recovery.offRevision==sequence,
              now>=lost.since,now<lost.since+Self.standbyLinkRecoverySeconds else {return fail()}
        guard let d=driver else {return recovery.sawTransition ? fail():nil}
        // The host may still expose the qualified predecessor until it consumes
        // OFF. That status conveys no authority during this handshake.
        if d.sequence==recovery.heldRevision,d.producer==producer,matchedStandby(d),
           d.state=="holding",!d.laserOn,d.illuminationConfirmed != true,d.reasonCode==nil,
           d.requiresNewRevision != true,!recovery.sawTransition {return nil}
        guard matchedStandby(d),d.producer==producer,d.sequence==sequence,d.mode=="hardware",
              (0..<Self.standbyLinkRecoverySeconds).contains(wall-d.updatedAtUnix),
              d.updatedAtUnix>=recovery.startedAtWall,d.reasonCode==nil,d.requiresNewRevision != true else {return fail()}
        if d.state=="transitioning",d.laserOn,d.illuminationConfirmed==false,
           d.offSinceUnix==nil,d.evidenceAfter==nil,d.beamOffSinceUnix==nil,d.darkEvidenceAfter==nil {
            standbyLinkRecovery?.sawTransition=true
            return nil
        }
        guard fullOff(d,wall:wall),d.illuminationConfirmed==false,
              d.beamOffSinceUnix==nil,d.darkEvidenceAfter==nil,
              let offSince=d.offSinceUnix,offSince>=recovery.startedAtWall,
              d.evidenceAfter.map({$0.streamEpoch==streamEpoch}) != false else {return fail()}
        standbyLinkRecovery=nil;unresolvedLinkLoss=nil;standbyFault=nil;holdingInterrupted=false
        clearAt=nil;resetSafetyFrameScope()
        reason="standby_status_recovered"
        if input.tracing {
            effects.append(.trace("standby_status_recovered",fields:["producer":producer.uuidString,
                "sequence":String(sequence),"streamEpoch":streamEpoch.uuidString],
                metrics:["recoverySeconds":now-lost.since]))
        }
        return nil
    }
    // A frame proposes darkness before recovery mutates the cue. Review
    // only a continuation of the indicated point. A mandatory stop or a
    // retired revision is never reversible here or in the transport.
    private var cameraReviewSequence:Int?
    // During approach there is no verified stationary point to retain.
    // A newer clear camera frame cannot acknowledge a controller OFF.
    private var cameraCancellation:Int?
    private func logReview(_ requested:String,_ selected:String,_ decision:String,
                           cause:String,finding:String,frame:PhysicalLaserFrameBroker.Frame?) {
        guard lastAction=="point" else {return}
        cameraReviewSequence=sequence
        guard input.tracing else {return}
        effects.append(.trace("dark_command_review",fields:[
            "sequence":String(sequence),"requested":requested,"selected":selected,
            "decision":decision,"cause":cause,"finding":finding,
            "frameID":frame.map {String($0.frameID)} ?? "none",
            "streamEpoch":streamEpoch.uuidString,"stage":"before_recovery"],metrics:[:]))
    }
    private func requireDark(_ reason:String,frame:PhysicalLaserFrameBroker.Frame?=nil,action:String?=nil) {
        let request=action ?? (wireSchema==2 ? "standby":"off")
        logReview(request,request,"required_transition",cause:reason,finding:"mandatory",frame:frame)
    }

    private func reviewFrameAlarm(_ frame:PhysicalLaserFrameBroker.Frame,hand:Bool?,valid:Bool,context:String,
        comparison:StationaryDot?,proposal:CameraAnalysisPipeline.DarkProposal?)->Bool {
        guard lastAction=="point" else {return proposal==nil}
        let now=clockNow,wall=clockWall
        let requested:Phase=wireSchema==2 ? .standby(retainOnly:true):.waitingForOFF("scene_change")
        guard let proposal else {
            if !valid || hand != false {
                // Preserve the existing paired hand comparison. Missing
                // evidence never creates or extends a light grant.
                let held=valid && hand==true && context==cameraContext && frame.streamEpoch==streamEpoch &&
                    frame.timestampSource=="cameraPresentation" && (0..<0.2).contains(now-frame.capturedAtUptime) &&
                    comparison.map {matchesStationaryCue($0,now:now)}==true
                logReview(requested.action,held ? "point":requested.action,
                    held ? "steady_comparison":"required_transition",
                    cause:hand==true ? "hand":"camera_unverified",finding:"no_scene_proposal",frame:frame)
            }
            return true
        }
        // Ignore a superseded positive observation. Late hazards still go
        // through the original fencing rules in observeCameraFrame.
        if valid,hand==false,let old=currentFrame,old.streamEpoch==frame.streamEpoch,
           frame.frameID<=old.frameID || frame.capturedAtUptime<=old.capturedAtUptime {return true}
        let review=DarkReview(proposed:requested,authorized:phase,proposal:proposal)
        let result=review.resolve {
            guard valid,enabled,localCueEligible,wireSchema==2,!transientRecovery.isPending,
                  !gameFaultNeedsRecheck,!controllerResetRequired,standbyFault==nil,!closingStandby,
                  !input.liveStatusInvalidated,!currentFrameFencedByLateHazard,
                  proposal.frame==frame,proposal.sequence==sequence,
                  frame.streamEpoch==streamEpoch,context==cameraContext,frame.capturedAtUptime>=cameraScopeBeganAt,
                  frame.freshPresentation(now:now,wall:wall),let target=ordinaryAIPlacement,
                  proposal.target==nil || proposal.target==target,let driver,matchedStandby(driver),
                  driver.producer==producer,driver.sequence==sequence,driver.mode=="hardware",
                  (0..<PhysicalGuidanceContract.driverStatusMaxAgeSeconds).contains(wall-driver.updatedAtUnix),
                  driver.state=="adequate",driver.laserOn,driver.illuminationConfirmed==true,
                  driver.requiresNewRevision != true,driver.reasonCode==nil,
                  driver.lightWindowCurrent(now:now,wall:wall) else {return false}
            switch proposal.finding {
            case .measuredReachRequired:
                guard hand==true,let comparison,matchesStationaryCue(comparison,now:now),
                      let m=comparison.measurement,m.frameID==frame.frameID,
                      m.capturedAtUptime==frame.capturedAtUptime,m.clearanceCells.isFinite,
                      m.clearanceCells>=2,(0...0.30).contains(m.offsetCells),
                      (0..<0.025).contains(m.shiftCells) else {return false}
                return true
            case .remoteStructureIntact:
                guard hand==false,proposal.target==target,let comparison,
                      frame.frameID>comparison.referenceFrame,frame.capturedAtUptime>comparison.referenceUptime,
                      (0..<0.2).contains(now-frame.capturedAtUptime) else {return false}
                return matchesStationaryCue(comparison,now:now)
            case .noStructuralChange:
                return hand==false && driver.opticalEvidence?.current(now:now,wall:wall,producer:producer,
                    sequence:sequence,target:target,context:context,epoch:streamEpoch,thermal:driver.thermal,schema:wireSchema)==true
            case .unresolved:return false
            }
        }
        logReview(requested.action,result.phase.action,result.decision,cause:proposal.cause,
                  finding:proposal.finding.rawValue,frame:frame)
        return result.phase.action=="point"
    }

    struct DarkReview {
        let proposed:Phase
        let authorized:Phase
        let proposal:CameraAnalysisPipeline.DarkProposal?
        func resolve(continuationCurrent:()->Bool)->(phase:Phase,decision:String) {
            guard proposed.action != "point" else {return (proposed,"unchanged")}
            guard authorized.action=="point",let proposal else {return (proposed,"required_transition")}
            guard proposal.finding != .unresolved else {
                return (proposed,"unresolved_evidence")
            }
            guard continuationCurrent() else {return (proposed,"no_current_authority")}
            return (authorized,"rejected_unsupported")
        }
    }

    private func reconcile(previousDriver:DriverStatus?,force:Bool=false) {
        updateIdleImageOFF(driver:driver,wall:clockWall)
        guard force || enabled || mayHaveIlluminated || mayHaveMotorSession || awaitingFaultResume || timerActive else {
            // An already-published dark operation needs no further IO. Its UI
            // lifecycle must still reflect a queued disable or startup fault.
            phase = gameFaultNeedsRecheck || controllerResetRequired ? .stopped(gameFaultRecheckReason ?? reason):.disabled
            return
        }
        let now=clockNow,wall=clockWall
        if lastAction=="point",let target,target.purpose=="adaptiveCalibration",
           let driver,matchedStandby(driver),fullOff(driver,wall:wall),
           driver.requiresNewRevision != true,driver.reasonCode == nil,
           let result=driver.calibrationResult,["ready","fallback"].contains(result.outcome),
           result.probes>=0,result.elapsedSeconds.isFinite,result.elapsedSeconds>=0 {
            calibrationCompletion=(target,cameraContext,streamEpoch,result)
        }
        let faultScope=currentHardFaultScope(driver,wall:wall)
        var interruptedScope:PlaySession?
        if transientRecovery.isRetainedCameraPending,let revision=retainedCameraSourceRevision {
            interruptedScope=currentHardFaultScope(driver,wall:wall,revision:revision)
        } else if Self.placementStops.contains(reason) || recoveringPlacementCoverage,
           let revision=interruptedPlacementRevision,driver?.setupId==interruptedPlacement?.setup {
            interruptedScope=currentHardFaultScope(driver,wall:wall,revision:revision)
        }
        let statusAtEntry=driver
        var currentHealthFault:String?
        var admissionMonitor:PhysicalMotorAdmission.Monitor?
        var localLinkFault:HardFault?
        func recordHealth(_ code:String) {
            let thermalRejection=driver.map {d in
                d.thermal?.rejection(statusAge:wall-d.updatedAtUnix,updatedAtUnix:d.updatedAtUnix)?.rawValue
                    ?? (d.thermal==nil ? "missingThermal":nil)
            } ?? nil
            let count=input.statusBytes?.count ?? 0
            let snapshot=FirstHealthSnapshot(schemaVersion:1,producer:producer,requestSequence:sequence,
                reason:code,thermalRejection:thermalRejection,observedAtUnix:wall,observedAtUptime:now,
                automatic:automatic,cache:input.provenance,statusBytes:input.statusBytes.map {Data($0.prefix(131072))},
                originalStatusByteCount:count,statusBytesTruncated:count>131072)
            effects.append(.healthSnapshot(snapshot))
        }
        func hardHealth(_ code:String) {
            recordHealth(code)
            currentHealthFault=code;latchStandby(code)
        }
        // Unexpected or uncertain light still contaminates buffered camera
        // frames. Keep optical OFF/flush gating even if we requested only dark
        // holding, and even if this is the previous revision awaiting stop.
        if let d=driver,d.producer==producer,d.mode=="hardware",d.laserOn,
           (0..<PhysicalGuidanceContract.driverStatusMaxAgeSeconds).contains(wall-d.updatedAtUnix) {mayHaveIlluminated=true}
        beginTransientRecovery(driver,now:now,wall:wall)
        beginLocalCameraRecovery(now:now,wall:wall)
        let clear=clearAt.map {(0..<1.5).contains(now-$0)} == true
        let connected=driver.map {$0.schemaVersion==wireSchema && $0.producer==producer && (wireSchema==2 ? $0.mode=="hardware":["hardware","simulation"].contains($0.mode)) && (0..<PhysicalGuidanceContract.driverStatusMaxAgeSeconds).contains(wall-$0.updatedAtUnix)} == true
        standbyAvailable=connected && driver?.mode=="hardware" && driver?.capabilities?.contains("darkMotorStandbyV1")==true
        let wantsStandby=enabled && standbyEnabled && playSession != nil
        if wantsStandby,standbyAvailable,driver?.sequence==sequence,driver?.state=="fault" || driver?.requiresNewRevision==true {
            latchStandby(driver?.reasonCode ?? "driver_interrupted")
        }
        if wireSchema==2 {
            if connected,driver?.sequence==sequence,
               driver?.state=="fault" || driver?.requiresNewRevision==true {latchStandby(driver?.reasonCode ?? "driver_interrupted")}
            if (!transientRecovery.isPending && mayHaveMotorSession || deferringColdStandby),!connected {
                if unresolvedLinkLoss==nil,enabled,let session=playSession,session.valid {
                    unresolvedLinkLoss=(session,sequence,now)
                    if driver==nil {
                        recordHealth("driver_status_"+input.statusReadOutcome)
                        if monitoredBoardPlay,allowsTargetlessStandby,target==nil,alignmentPreparation==nil,
                           let prior=previousDriver,
                           prior.sequence==sequence || prior.sequence==retainOnlyPredecessor?.from,
                           confirmsExistingDarkStandby(prior,wall:wall),let setup=standbySetup {
                            standbyLinkRecovery = .init(scope:recoveryScope,setup:setup,heldRevision:prior.sequence,
                                                        startedAtWall:wall)
                        }
                    }
                }
                latchStandby("driver_link_lost")
                suppressed=target != nil;reason="driver_link_lost";resetHandRecoveryEvidence()
            }
            // A returned classified camera/lease fault enters the existing
            // recovery path above. An unexplained OFF or prolonged absence
            // cannot leave the game clock running behind a permanent OFF latch.
            if transientRecovery.isPending {standbyLinkRecovery=nil}
            else if standbyLinkRecovery?.offRevision != nil {localLinkFault=advanceStandbyLinkRecovery(now:now,wall:wall)}
            if standbyFault != "driver_link_lost" {unresolvedLinkLoss=nil}
            if localLinkFault==nil,let lost=unresolvedLinkLoss,enabled,playSession==lost.session,
               !transientRecovery.isPending,!gameFaultNeedsRecheck,
               now-lost.since>=3 || (faultScope==lost.session && driver.map {fullOff($0,wall:wall)}==true) {
                localLinkFault = .init(session:lost.session,requestSequence:lost.sequence,
                    reason:"driver_link_lost",detectedAtUptime:now)
            }
            if connected,let d=driver,d.sequence==sequence,d.state=="transitioning" {
                if !matchedTransition(d) {latchStandby("standby_context_changed")}
                else if d.illuminationConfirmed != false || !d.laserOn || d.offSinceUnix != nil ||
                        d.evidenceAfter != nil || d.beamOffSinceUnix != nil || d.darkEvidenceAfter != nil {
                    hardHealth("invalid_transition_status")
                } else {
                    motorAdmission.reduce(.authenticatedTransition(at:now))
                    if motorAdmission.transitionTimedOut(now:now) {hardHealth("transition_timeout")}
                }
            } else if connected,let d=driver,d.sequence==sequence,matchedStandby(d),
                      ["off","arming","holding","cooling","approaching","adequate","refining","spot_not_found"].contains(d.state) {
                motorAdmission.reduce(.authenticatedNonTransition)
            }
            if mayHaveMotorSession,connected,driver?.sequence==sequence,!standbyAvailable {hardHealth("standby_capability_lost")}
            if connected,let d=driver,d.sequence==sequence,d.state=="arming" {
                if d.laserOn || d.illuminationConfirmed==true || d.offSinceUnix != nil || d.evidenceAfter != nil ||
                   d.beamOffSinceUnix != nil || d.darkEvidenceAfter != nil {hardHealth("invalid_arming_status")}
                else if !transientRecovery.isPending,matchedStandby(d) {
                    // A hand stop can end the host session between native
                    // samples. A later genuine cold admission gets its own
                    // bounded episode, not the age of the previous warm hold.
                    motorAdmission.reduce(.authenticatedArming(at:now))
                    // Arming never grants light or recognition authority. A
                    // bounded grace requires independent current camera and
                    // same-controller causal monitor liveness, not JSON ticks.
                    var operation:PhysicalMotorAdmission.Operation?
                    var successor:PhysicalMotorAdmission.Successor?
                    if currentHealthFault==nil,standbyFault==nil,!gameFaultNeedsRecheck,enabled,
                       cameraHand==false,cameraAt.map({(0..<0.7).contains(now-$0)})==true,
                       d.motorBusPowered==true,d.illuminationConfirmed==false,let t=d.thermal,
                       t.admissible(statusAge:wall-d.updatedAtUnix,updatedAtUnix:d.updatedAtUnix),
                       let session=t.controllerSession,let generation=t.controllerGeneration,
                       let epoch=t.controllerEpoch,let sample=t.sampleSequence,let age=t.sampleAgeUpperMs {
                        admissionMonitor = .init(session:session,generation:generation,epoch:epoch,sequence:sample,
                            acquiredAfter:now-((wall-d.updatedAtUnix)+age/1000))
                        if lastAction=="standby",lastRetainOnly==false,d.requiresNewRevision != true,d.reasonCode==nil,
                           let playSession=d.playSession,let context=d.cameraContext,let epoch=d.streamEpoch,let setup=d.setupId {
                            operation = .init(producer:d.producer,requestSequence:d.sequence,session:playSession.session,
                                source:playSession.source,size:playSession.size,
                                context:context,streamEpoch:epoch,setup:setup)
                            if let proof=d.admissionSuccessor,let since=motorAdmission.armingStartedAt,
                               proof.current(statusAt:d.updatedAtUnix,wall:wall,episodeAge:now-since) {successor=proof}
                        }
                    }
                    motorAdmission.observeMonitor(admissionMonitor,now:now,operation:operation,successor:successor)
                }
            }
            if connected,let d=driver,d.sequence==sequence,
               ["holding","cooling","approaching","adequate","refining","spot_not_found"].contains(d.state) || (d.laserOn && !["fault","transitioning"].contains(d.state)) || (d.illuminationConfirmed==true && d.state != "transitioning") {
                if d.thermal?.admissible(statusAge:wall-d.updatedAtUnix,updatedAtUnix:d.updatedAtUnix) != true {
                    hardHealth("thermal_telemetry_unavailable")
                }
            }
            if connected,let d=driver,d.sequence==sequence {
                let activeStates=["arming","holding","cooling","approaching","adequate","refining","spot_not_found"]
                if activeStates.contains(d.state) {
                    if !matchedStandby(d) {latchStandby("standby_context_changed")}
                    if d.state=="holding",d.laserOn || d.motorsHeld != true || d.motorBusPowered != true {hardHealth("invalid_motor_status")}
                    if d.state=="cooling",d.laserOn || d.motorsHeld != false || d.motorBusPowered != true {hardHealth("invalid_motor_status")}
                    if !["arming","holding","cooling"].contains(d.state),d.motorBusPowered != true {hardHealth("invalid_motor_status")}
                } else if d.state=="off" {
                    if !fullOff(d,wall:wall) {hardHealth("invalid_off_status")}
                } else if !["fault","transitioning"].contains(d.state) {hardHealth("unknown_driver_state")}
                if currentHealthFault==nil,matchedStandby(d),
                   ["holding","cooling","approaching","adequate","refining","spot_not_found"].contains(d.state) {
                    motorAdmission.reduce(.authenticatedActive)
                }
            }
            if let d=driver,fullOff(d,wall:wall) {
                motorAdmission.reduce(.confirmedFullOFF)
                standbyCameraGapBeganAt=nil
                if closingStandby || !wantsStandby {
                    // Consume the exact schema-2 terminal receipt before the
                    // normal transition to legacy OFF changes the revision.
                    if n11Closing,lastAction=="off",target==nil,playSession==nil,d.playSession==nil,
                       d.illuminationConfirmed==false,d.cameraContext==cameraContext,d.streamEpoch==streamEpoch,
                       d.requiresNewRevision != true,d.reasonCode != "controller_fault" {
                        n11OffConfirmed=true
                        n11Closing=false
                    }
                    if !n11Closing {motors = .legacy;sequence+=1}
                } else if standbyAvailable,d.playSession==playSession,
                          let setup=d.setupId,!setup.isEmpty {
                    motors = .ready(setup:setup)
                }
            }
            // Consume an authenticated terminal active/OFF receipt first. A
            // receipt arriving on the deadline ends that episode; it must not
            // be faulted based on bookkeeping from the previous tick.
            if motorAdmission.armingTimedOut(now:now,transientRecovery:transientRecovery.isPending,currentMonitor:admissionMonitor) {
                hardHealth("arming_timeout")
            }
        }
        let currentFault=connected && driver?.sequence==sequence && (driver?.state == "fault" || driver?.requiresNewRevision == true)
        if target != nil,currentFault {
            let code=driver?.reasonCode ?? ""
            let transient=["camera_frame_stale","request_lease_expired"].contains(code) &&
                (!suppressed || (Self.placementInterruptions+["camera_frame_stale","request_lease_expired","driver_link_lost"]).contains(reason))
            suppressed=true;reason=transient ? code:"driver_interrupted"
            resetHandRecoveryEvidence()
            // A lease can expire during an existing OFF/recovery request. With
            // no point→off transition below, that rejected revision would be
            // renewed forever. Advance only the classified transient OFF
            // handshake; fresh confirmed-dark evidence must still rearm it.
            if transient,lastAction=="off" {
                sequence+=1;targetEmptyAt=nil;emptyEvidenceAfter=now
            }
        } else if target != nil,lastAction == "point",!connected {
            suppressed=true;reason="driver_link_lost";resetHandRecoveryEvidence()
        }
        // A missed status is not a diagnosis. A returning driver may explicitly
        // identify lease expiry after confirming OFF; arbitrary faults stay latched.
        if target != nil,suppressed,reason=="driver_link_lost",connected,
           driver?.sequence==sequence,driver?.state=="off",driver?.laserOn==false,
           driver?.requiresNewRevision != true,driver?.reasonCode=="request_lease_expired" {
            reason="request_lease_expired";resetHandRecoveryEvidence()
        }
        advanceTransientRecovery(now:now,wall:wall)
        // Classify and commit hard faults before selecting the phase/request.
        // Provenance was captured before revisions changed. Notification is an
        // effect dispatched after the resulting OFF, never during mutation.
        var notification=localLinkFault
        if let session=faultScope ?? interruptedScope,let d=statusAtEntry {
            // Host unclassified failures can include normal hand/alignment
            // races. Only explicit hard classification pauses the local game.
            let hardReasons=["controller_fault","laser_transport_fault","serial_authority_expired","laser_setup_fault","laser_optical_fault","laser_operation_fault"]
            let reported=(d.state=="fault" || d.requiresNewRevision==true) && d.reasonCode.map {hardReasons.contains($0)}==true
            if reported || faultScope != nil && currentHealthFault != nil {
                let code=reported ? (d.reasonCode ?? "driver_interrupted"):currentHealthFault!
                if reported,faultScope==nil {latchStandby(code)}
                notification = .init(session:session,requestSequence:d.sequence,reason:code,detectedAtUptime:now)
            }
        }
        if let event=notification {
            let identity=hardFaultIdentity(event)
            if notifiedHardFault != identity {
                activeHardFault=event;gameFaultNeedsRecheck=true;gameFaultRecheckReason=event.reason;manualDarkBarrier=nil
                if event.reason=="controller_fault" {controllerResetRequired=true}
            }
        }
        // Once marking, the beam itself prevents useful empty classification.
        // Keep that operation until OFF, then require new dark empty evidence.
        let freshWitness=targetEmptyAt.map {(0..<0.25).contains(now-$0)} == true
        let empty=target?.purpose=="adjustment"
            ? (freshWitness || (lastAction=="point" && targetEmptyAt != nil))
            : ((lastAction=="point" && targetEmptyAt != nil) || targetEmptyAt.map {(0..<1.5).contains(now-$0)} == true)
        let capability=target?.purpose=="centering" ? "stoneCenteringWiggle":target?.purpose=="capture" ? "capturedStoneIndication":target?.purpose=="adaptiveCalibration" ? "adaptiveStartupCalibrationV1":nil
        let adjusting=target?.purpose=="adjustment"
        let capable=adjusting
            ? (wireSchema==2 && monitoredBoardPlay && driver?.capabilities?.contains("stoneAdjustmentBlinkV1")==true)
            : (capability.map {driver?.capabilities?.contains($0)==true} ?? true)
        // Only schema 1 includes the capture target while off. Schema 2
        // changes revision on entry to or exit from point, never just
        // because a targetless standby acquired a new prisoner.
        if wireSchema==1 && target?.purpose=="capture" {
            if captureWireSupported != capable {sequence+=1;captureWireSupported=capable}
        } else {captureWireSupported=nil}
        let stationary = !adjusting && (heldComparison.map { receipt in
            cameraHand==true && cameraAt.map{(0..<0.6).contains(now-$0)}==true &&
                matchesStationaryCue(receipt,now:now)
        } ?? false)
        // Evaluate against the previous indicating phase, before recomputing
        // aiming/indicating. A hand can only maintain an already lit cue.
        handComparisonUntil=stationary ? driver.flatMap{measuredHandDot($0,now:now,wall:wall)}:nil
        if heldComparison != nil && !stationary {
            heldComparison=nil
            if !suppressed && cameraHand==true {suppress("hand_entered_board")}
        }
        let canPoint=(n11==nil || wireSchema==2) && enabled && !transientRecovery.isPending && connected && capable && !gameFaultNeedsRecheck && !controllerResetRequired && standbyFault==nil && target != nil && !suppressed && (clear || stationary) && empty
        let negotiating=wireSchema==1 && wantsStandby && standbyAvailable
        if negotiating,standbyFault==nil,let d=driver,fullOff(d,wall:wall) {
            motors = .negotiating(setup:nil);sequence+=1
            targetEmptyAt=nil;emptyEvidenceAfter=now
        }
        admissionBlocker=nil
        if retainOnlyPredecessor?.to != sequence || driver?.sequence==sequence {retainOnlyPredecessor=nil}
        var retainDarkStandbyForGap=false
        if wireSchema==2 {
            let cameraFresh=cameraAt.map {(0..<0.7).contains(now-$0)}==true
            let matchedTarget=target.map {$0.source==playSession?.source && $0.session==playSession?.session && $0.size==playSession?.size} ?? true
            admissionBlocker=PhysicalMotorAdmission.blocker(.init(requested:wantsStandby,
                transientRecovery:transientRecovery.isPending,gameRecheck:gameFaultNeedsRecheck,
                controllerReset:controllerResetRequired,closing:closingStandby,ready:standbyReady,
                available:standbyAvailable,fault:standbyFault,cameraFresh:cameraFresh,matchedTarget:matchedTarget))
            if cameraFresh {standbyCameraGapBeganAt=nil}
            if admissionBlocker == .cameraStale,matchedTarget,let d=driver,
               d.sequence==sequence || d.sequence==retainOnlyPredecessor?.from,
               confirmsExistingDarkStandby(d,wall:wall) {
                // A new positive hand on an invalid overall view still
                // fences all actions. Only a confirmed stationary dark hold
                // may distinguish it from a gap with no usable hand reading.
                if let hand=freshPositiveHandAt(now:now),
                   standbyCameraGapBeganAt.map({now-$0<Recovery.retainedDarkRecoverySeconds}) != false {
                    standbyCameraGapBeganAt=hand
                } else if standbyCameraGapBeganAt==nil {standbyCameraGapBeganAt=now}
                retainDarkStandbyForGap=standbyCameraGapBeganAt.map {now-$0<Recovery.retainedDarkRecoverySeconds}==true
                // Drop any vacancy proof associated with the earlier clear
                // view. The retained receipt grants no placement authority.
                targetEmptyAt=nil;emptyEvidenceAfter=now
                clearAt=nil;clearSafetyFrames.removeAll(keepingCapacity:true)
            }
        }
        // This is the single action-selection transition. No caller or effect
        // handler can independently insert standby, restart a target or revise it.
        if transientRecovery.isRetainedCameraPending,let target {phase = .cameraRecovery(target)}
        else if transientRecovery.isPending {phase = .recovering(reason)}
        else if controllerResetRequired || gameFaultNeedsRecheck || standbyFault != nil {phase = .stopped(standbyFault ?? gameFaultRecheckReason ?? reason)}
        else if adaptiveCalibrationResult != nil {phase = .waitingForOFF("calibration_complete")}
        else if retainDarkStandbyForGap {phase = .standby(retainOnly:true)}
        else if negotiating || (wireSchema==2 && admissionBlocker != nil) {
            phase = .waitingForOFF(admissionBlocker?.code ?? "schema_negotiation")
        } else if deferringColdStandby {
            phase = .waitingForEvidence("cold_standby_deferred")
        } else if monitoredBoardPlay && !mayHaveMotorSession {
            // Check a pending point under full OFF before admitting motors.
            // A verified human turn or engine wait may start dark and targetless.
            // Any later point still needs evidence after confirmed darkness.
            let canStart=canPoint || canStartTargetlessStandby(now:now,wall:wall)
            phase = canStart ? .standby(retainOnly:false):.waitingForEvidence("checking_board_before_arming")
        } else if monitoredBoardPlay && motorAdmission.armingStartedAt != nil &&
                    (cameraHand == true || suppressed || lastAction=="off") {
            // A hand or placement overtook cold startup. Get real OFF evidence
            // even if the hand clears before the OFF receipt arrives.
            phase = .waitingForOFF("placement_during_arming")
        } else if canPoint,let target {phase = .aiming(target)}
        else if wireSchema==2 {
            // Retain-only can preserve an existing held pose; it cannot start one.
            phase = .standby(retainOnly:cameraHand != false)
        } else if !enabled {phase = .disabled}
        else {phase = .waitingForEvidence(reason)}
        if let pending=cameraCancellation {
            if pending != sequence || lastAction != "off" || !enabled || wireSchema != 2 ||
                ordinaryAIPlacement==nil || closingStandby {
                cameraCancellation=nil
            } else if let d=driver,fullOff(d,wall:wall),matchedStandby(d),
                      d.illuminationConfirmed==false,d.requiresNewRevision != true,
                      d.reasonCode==nil || d.reasonCode=="camera_frame_stale" {
                cameraCancellation=nil
            } else if phase.action != "off" {
                phase = .waitingForOFF("camera_unverified")
            }
        }
        let cancellingCamera=lastAction=="point" && phase.action=="off" &&
            wireSchema==2 && ordinaryAIPlacement != nil && admissionBlocker == .cameraStale &&
            !transientRecovery.isPending && !closingStandby && enabled
        // Non-camera transitions (including shutdown) are binding.
        if lastAction=="point",phase.action != "point",cameraReviewSequence==nil {
            requireDark(admissionBlocker?.code ?? reason,action:phase.action)
        }
        let action=phase.action
        let warmOrigin=driver.flatMap { d -> DriverStatus? in
            guard action=="point",d.sequence==sequence,confirmsExistingDarkStandby(d,wall:wall) else {return nil}
            return d
        }
        let retainOnly:Bool?
        let recoveryTarget:String?
        switch phase {
        case let .standby(value):retainOnly=value;recoveryTarget=nil
        case let .cameraRecovery(target):retainOnly=true;recoveryTarget=target.cameraRecoveryIdentity
        default:retainOnly=nil;recoveryTarget=nil
        }
        if retainOnly != lastRetainOnly {
            let previous=sequence
            sequence+=1;lastRetainOnly=retainOnly
            if action=="standby",retainOnly==true,let d=driver,d.sequence==previous,
               confirmsExistingDarkStandby(d,wall:wall) {
                retainOnlyPredecessor=(from:previous,to:sequence)
            }
        }
        if action != lastAction {
            if action != "point" {targetEmptyAt=nil;emptyEvidenceAfter=now}
            sequence+=1;lastAction=action
        }
        if cancellingCamera {cameraCancellation=sequence}
        // The action and retainOnly transitions both allocate revisions.
        // Bind exactly once, after both, to the revision sent on the wire.
        if let origin=visionReturn,origin.standby==nil {
            if case .cameraRecovery=phase,retainedCameraSourceRevision==origin.point {
                visionReturn=(origin.point,sequence)
            } else {visionReturn=nil}
        }
        if let origin=expiredLightRecovery,origin.standby==nil {
            if case .cameraRecovery=phase,retainedCameraSourceRevision==origin.point {
                expiredLightRecovery=(origin.point,sequence)
            } else {expiredLightRecovery=nil}
        }
        if action != "standby" || retainOnly != true {retainOnlyPredecessor=nil}
        if action != "point" || warmPointOrigin?.revision != sequence {warmPointOrigin=nil}
        if let warmOrigin,let token=warmOrigin.thermal?.controllerSession,
           let generation=warmOrigin.thermal?.controllerGeneration,
           (1...0xffffffff).contains(generation) {
            warmPointOrigin=(sequence,warmOrigin.sequence,token,generation,warmOrigin.thermal?.controllerEpoch,
                             reason==Recovery.Cause.camera.recoveredReason)
        }
        if action == "point" {
            acceptedCompletion=nil
            mayHaveIlluminated=true
            cueReturnNeedsVacancy=false
            if interruptedPlacement?.sequence != sequence {interruptedPlacement=nil}
        }
        if wireSchema==2,action != "off" {
            motorAdmission.reduce(.motorRequest(at:now))
        }
        if input.tracing {
            let key=[String(wireSchema),admissionBlocker?.code ?? "admitted",standbyFault ?? "none",
                String(standbyReady),String(closingStandby),String(mayHaveMotorSession),action,standbySetup ?? "none",
                String(describing:motorAdmission.armingStartedAt),String(describing:motorAdmission.transitionStartedAt)].joined(separator:"/")
            if key != lastAdmissionTraceKey {
                effects.append(.trace("motor_admission",fields:["producer":producer.uuidString,"sequence":String(sequence),
                    "schema":String(wireSchema),"action":action,"blocker":admissionBlocker?.code ?? "none",
                    "standbyFault":standbyFault ?? "none","ready":String(standbyReady),"closing":String(closingStandby),
                    "possibleMotorSession":String(mayHaveMotorSession),"setup":standbySetup ?? "none"],
                    metrics:["armingAgeSeconds":motorAdmission.armingStartedAt.map {now-$0} ?? -1,
                             "transitionAgeSeconds":motorAdmission.transitionStartedAt.map {now-$0} ?? -1]))
                lastAdmissionTraceKey=key
            }
        }
        dotProof=nil
        // Only the optical path can establish a placement indication.
        if action=="point",let target,target.purpose==nil,let driver,connected,
           driver.sequence==sequence,driver.mode=="hardware",driver.laserOn,
           driver.illuminationConfirmed == true,driver.lightWindowCurrent(now:now,wall:wall),
           driver.state=="adequate",driver.requiresNewRevision != true,
           handComparisonUntil != nil || driver.opticalEvidence?.current(now:now,wall:wall,producer:producer,sequence:sequence,
               target:target,context:cameraContext,epoch:streamEpoch,thermal:driver.thermal,schema:wireSchema)==true {
            phase = .indicating(target)
            if ordinaryAIPlacement==target,let setup=standbySetup,matchedStandby(driver) {
                interruptedPlacement=(sequence,target,recoveryScope,setup)
            }
            if dotScope != nil,let optical=driver.opticalEvidence {
                dotProof = .init(id:optical.frameID,capturedAt:optical.capturedAtUptime)
            }
        }
        if let target,needsIndicationCue(target),audibleTarget(now:now,wall:wall)==target {
            effects.append(.indicated(target))
        }
        let requestReason:String
        if action=="off",cameraCancellation==sequence {requestReason="camera_unverified"}
        else if action=="standby",acceptedCompletion != nil {requestReason="point_accepted"}
        else if action=="standby",recoveryTarget != nil,ordinaryAIPlacement != nil,
                transientRecovery.waitingForHand(now:now),freshPositiveHandAt(now:now) != nil,
                let current=driver,retainedCameraReceipt(current,wall:wall) != nil {
            requestReason="placement_hand_wait"
        }
        else if action=="standby",reason=="verified_dot_changed" {requestReason=reason}
        else {requestReason = !clear && !stationary && enabled ? "camera_unverified":enabled && target==nil && alignmentPreparation != nil ? "ai_thinking":reason}
        if action=="off",standbyLinkRecovery?.offRevision==nil {standbyLinkRecovery?.offRevision=sequence}
        let request=Request(schemaVersion:wireSchema,producer:producer,sequence:sequence,sentAtUnix:wall,expiresAtUnix:wall+0.6,
                            action:action,reason:requestReason,
                            target:(wireSchema==2 && action=="off") || action=="standby" || (target?.purpose=="capture" || adjusting) && !capable ? nil:target,cameraContext:cameraContext,streamEpoch:streamEpoch,
                            // Preparation is part of the immutable command. A new explanation for
                            // the same standby must never add or remove it during a heartbeat.
                            alignmentPreparation:enabled && retainOnly != true && !(wireSchema==2 && action=="off") ? alignmentPreparation:nil,
                            playSession:wireSchema==2 ? playSession:nil,retainOnly:retainOnly,
                            cameraRecovery:recoveryTarget != nil ? true:nil,cameraRecoveryTarget:recoveryTarget,
                            completedTarget:action=="standby" ? acceptedCompletion?.cameraRecoveryIdentity:nil)
        hasPendingPublication=true;effects.append(.publish(request))
        if let driver,driver.schemaVersion==wireSchema,driver.producer==producer,driver.sequence==sequence,
           (0..<PhysicalGuidanceContract.driverStatusMaxAgeSeconds).contains(wall-driver.updatedAtUnix) {
            message=(driver.mode == "simulation" ? "Simulation · ":"Laser · ")+driver.displayDetail
        } else {message=enabled ? "Waiting for laser driver · screen marker available":"Laser off requested · waiting for acknowledgement"}
        if recoveringCamera {message=reason=="request_lease_expired"
            ? "Laser heartbeat interrupted · checking fresh clear frames to restore the pending move"
            : "Camera delayed · waiting for fresh clear frames to restore the pending move"}
        if !enabled,manualDarkBarrier != nil {
            // This is the user's physical switch-off confirmation, never a
            // substitute controller receipt for shutdown verification.
            message="Camera-only · laser power-off confirmed by you"
        }
        updateMotorDisplay(wall:wall)
        if !enabled,!awaitingFaultResume,(!mayHaveIlluminated && !mayHaveMotorSession) || driver.map({fullOff($0,wall:wall)}) == true {
            motorAdmission.reduce(.releasePossibleSession)
            timerActive=false;effects.append(.timer(false))
            if automatic {readerRequested=false;effects.append(.reader(false))}
        }
        if let notification,shouldDeliverHardFault(notification) {effects.append(.hardFault(notification))}
        // Continue renewing OFF while awaiting acknowledgement. On app loss the
        // driver must expire the lease independently, even if its own HB runs.
    }
}
