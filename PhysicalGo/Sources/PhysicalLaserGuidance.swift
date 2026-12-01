import Foundation
import Combine
import CoreGraphics

/// Main-actor UI/IO adapter for the pure guidance lifecycle owner. Reentrant UI
/// and callback inputs are queued; no observer can mutate a half-finished decision.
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
    @Published private(set) var standbyAvailable=false
    @Published private(set) var holdingInterrupted=false
    @Published private(set) var controllerResetRequired=false
    @Published private(set) var gameFaultNeedsRecheck=false
    @Published private(set) var physicalOffCameraReady=false
    var gameFaultRecheckReason:String? {coordinator.gameFaultRecheckReason}
    var playSession:PlaySession? {coordinator.playSession}
    var mayHaveMotorSession:Bool {coordinator.mayHaveMotorSession}
    var admissionBlocker:PhysicalMotorAdmission.Blocker? {coordinator.admissionBlocker}
    var recoveringCamera:Bool {coordinator.recoveringCamera}
    var interrupted:Bool {coordinator.interrupted}
    var target:Target? {coordinator.target}
    var alignmentPreparation:AlignmentPreparation? {coordinator.alignmentPreparation}
    var sequence:Int {coordinator.sequence}
    var cameraContext:String? {coordinator.cameraContext}
    var lifecyclePhase:LifecyclePhase {coordinator.phase}
    let producer:UUID
    let directory:URL
    let frames:PhysicalLaserFrameBroker
    var onHardFault:((HardFault)->Void)?
    var onTargetIndicated:((Target)->Void)?
    var onRequestPublished:((Request)->Void)?
    private let coordinator:PhysicalGuidanceCoordinator
    private let wallTime:()->Double
    private let uptime:()->Double
    private let automatic:Bool
    private var timer:AnyCancellable?
    private var draining=false
    private var events=[PhysicalGuidanceCoordinator.Event]()
    private struct PendingEffect {
        let sequence:Int
        let epoch:UUID
        let effect:PhysicalGuidanceCoordinator.Effect
    }
    private var effects=[PendingEffect]()
    private var lastStatusBytes:Data?
    private var lastStatusProvenance:FileReadProvenance?
    private var lastDriver:DriverStatus?
    private var lastLatencyDriverKey:String?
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
    private var fileExchangeStorage:LatestFileExchange<Request>?
    private var fileExchange:LatestFileExchange<Request> {
        if let existing=fileExchangeStorage {return existing}
        let directory=self.directory
        let exchange=LatestFileExchange<Request>(pollingInterval:0.1,read:{
            let began=ProcessInfo.processInfo.systemUptime
            let data=try? Data(contentsOf:directory.appendingPathComponent("status.json"))
            let duration=ProcessInfo.processInfo.systemUptime-began
            if duration>=0.02 {PhysicalLatencyTrace.shared?.record("bridge_status_read",metrics:["readSeconds":duration])}
            return data
        },write:{request in
            try Self.writeRequest(request,directory:directory)
        },completed:{[weak self] request,error in
            DispatchQueue.main.async {
                guard let self else {return}
                if let error {
                    guard request.sequence==self.sequence else {return}
                    self.send(.publicationCompleted(request,error:error.localizedDescription))
                } else {self.send(.publicationCompleted(request,error:nil))}
            }
        })
        fileExchangeStorage=exchange
        return exchange
    }
    nonisolated private static func writeRequest(_ request:Request,directory:URL)throws {
        let began=ProcessInfo.processInfo.systemUptime
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
        // Preserve the main-thread decision's sent/expiry times, even if IO is
        // delayed. The driver independently rejects expired requests.
        try EphemeralAtomicFile.write(JSONEncoder().encode(request),to:directory.appendingPathComponent("request.json"))
        PhysicalLatencyTrace.shared?.record("request_published",fields:[
            "producer":request.producer.uuidString,"sequence":String(request.sequence),
            "action":request.action,"reason":request.reason],metrics:[
                "writeSeconds":ProcessInfo.processInfo.systemUptime-began,
                "decisionAgeSeconds":Date().timeIntervalSince1970-request.sentAtUnix])
    }
    init(directory:URL?=nil,automatic:Bool=true,frameBroker:PhysicalLaserFrameBroker?=nil,
         wallTime:@escaping ()->Double={Date().timeIntervalSince1970},
         uptime:@escaping ()->Double={ProcessInfo.processInfo.systemUptime}) {
        let directory=directory ?? FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("Physical Go/LaserBridge")
        let broker=frameBroker ?? PhysicalLaserFrameBroker(directory:directory.appendingPathComponent("frames"))
        let producer=UUID()
        self.directory=directory;frames=broker;self.producer=producer
        self.automatic=automatic;self.wallTime=wallTime;self.uptime=uptime
        coordinator=PhysicalGuidanceCoordinator(producer:producer,streamEpoch:broker.streamEpoch,automatic:automatic)
    }
    deinit {fileExchangeStorage?.close()}
    private func snapshot(readStatus:Bool)->PhysicalGuidanceCoordinator.Input {
        if readStatus {
            let began=ProcessInfo.processInfo.systemUptime
            if automatic {
                let value=fileExchange.latestWithProvenance()
                lastStatusBytes=value.data;lastStatusProvenance=value.provenance
            } else {lastStatusBytes=try? Data(contentsOf:directory.appendingPathComponent("status.json"));lastStatusProvenance=nil}
            lastDriver=lastStatusBytes.flatMap {try? JSONDecoder().decode(DriverStatus.self,from:$0)}
            if let trace=PhysicalLatencyTrace.shared {
                let d=lastDriver
                let key="\(d?.producer.uuidString ?? "none")/\(d?.sequence ?? -1)/\(d?.state ?? "unavailable")/\(d?.reasonCode ?? "")/\(d?.illuminationConfirmed == true)"
                let duration=ProcessInfo.processInfo.systemUptime-began
                if key != lastLatencyDriverKey || duration>=0.02 {
                    trace.record("driver_status_observed",fields:["producer":d?.producer.uuidString ?? producer.uuidString,
                        "sequence":String(d?.sequence ?? -1),"state":d?.state ?? "unavailable",
                        "reason":d?.reasonCode ?? "none","illuminationConfirmed":String(d?.illuminationConfirmed == true)],
                        metrics:["readSeconds":duration,"statusWallAgeSeconds":d.map {wallTime()-$0.updatedAtUnix} ?? -1])
                    lastLatencyDriverKey=key
                }
            }
        }
        return .init(now:uptime(),wall:wallTime(),driver:lastDriver,streamEpoch:frames.streamEpoch,
            frameAuthorityActive:frames.hasRevocableFrames,statusBytes:lastStatusBytes,provenance:lastStatusProvenance,
            tracing:PhysicalLatencyTrace.shared != nil)
    }
    /// Input mutations have priority over remaining observable effects. In
    /// particular a callback's Pause invalidates the old batch before another
    /// callback or request can issue an obsolete point. The outer call drains
    /// the entire mailbox before returning; recursive setters never recurse.
    @discardableResult private func send(_ event:PhysicalGuidanceCoordinator.Event)->Bool {
        events.append(event)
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
                let transition=coordinator.reduce(next,input:snapshot(readStatus:readStatus))
                confirmed = confirmed || transition.confirmedPhysicalOFF
                // Internal authority changes execute before publishing UI state
                // or accepting another event. They perform no synchronous IO.
                for effect in transition.effects {
                    if case let .resetFrames(epoch)=effect {frames.resetStream(to:epoch)}
                    else {effects.append(.init(sequence:transition.sequence,epoch:coordinator.streamEpoch,effect:effect))}
                }
                publishView()
            } else {
                let pending=effects.removeFirst()
                perform(pending)
            }
        }
        return confirmed
    }
    private func publishView() {
        // State is already committed when Combine sends synchronous will-change.
        // Only write changed values, avoiding observer-driven no-op event loops.
        if enabled != coordinator.enabled {enabled=coordinator.enabled}
        if message != coordinator.message {message=coordinator.message}
        if suppressed != coordinator.suppressed {suppressed=coordinator.suppressed}
        if standbyEnabled != coordinator.standbyEnabled {standbyEnabled=coordinator.standbyEnabled}
        if motorMessage != coordinator.motorMessage {motorMessage=coordinator.motorMessage}
        if temperatureMessage != coordinator.temperatureMessage {temperatureMessage=coordinator.temperatureMessage}
        if standbyAvailable != coordinator.standbyAvailable {standbyAvailable=coordinator.standbyAvailable}
        if holdingInterrupted != coordinator.holdingInterrupted {holdingInterrupted=coordinator.holdingInterrupted}
        if controllerResetRequired != coordinator.controllerResetRequired {controllerResetRequired=coordinator.controllerResetRequired}
        if gameFaultNeedsRecheck != coordinator.gameFaultNeedsRecheck {gameFaultNeedsRecheck=coordinator.gameFaultNeedsRecheck}
        let ready=canConfirmPhysicalOffWithCamera()
        if physicalOffCameraReady != ready {physicalOffCameraReady=ready}
    }
    private func current(_ request:Request)->Bool {
        request.producer==producer && request.sequence==sequence && request.streamEpoch==coordinator.streamEpoch && request.action==coordinator.phase.action
    }
    private func perform(_ pending:PendingEffect) {
        switch pending.effect {
        case .resetFrames:preconditionFailure("Frame authority effects are committed before UI publication")
        case .timer:
            if coordinator.timerRequested && automatic {
                if timer==nil {timer=Timer.publish(every:0.2,on:.main,in:.common).autoconnect().sink {[weak self] _ in self?.tick()}}
            } else {timer?.cancel();timer=nil}
        case .reader:
            if automatic {
                if coordinator.readerRequested {fileExchange.resumeReading()}else {fileExchangeStorage?.stopReading()}
            }
        case let .publish(request):
            guard current(request) else {return}
            if automatic {fileExchange.submit(request)}
            else {
                do {try Self.writeRequest(request,directory:directory);events.append(.publicationCompleted(request,error:nil))}
                catch {events.append(.publicationCompleted(request,error:error.localizedDescription))}
            }
        case let .published(request):
            guard current(request) else {return}
            onRequestPublished?(request)
        case let .indicated(target):
            guard pending.sequence==sequence,pending.epoch==coordinator.streamEpoch,
                  coordinator.phase.action=="point",coordinator.target==target,
                  coordinator.needsIndicationCue(target) else {return}
            events.append(.indicationDelivered(target,sequence:sequence))
            onTargetIndicated?(target)
        case let .hardFault(event):
            guard coordinator.shouldDeliverHardFault(event) else {return}
            events.append(.hardFaultDelivered(event))
            onHardFault?(event)
        case let .healthSnapshot(snapshot):
            firstHealthWriter.submit {
                let encoder=JSONEncoder()
                encoder.nonConformingFloatEncodingStrategy = .convertToString(positiveInfinity:"Infinity",negativeInfinity:"-Infinity",nan:"NaN")
                return try encoder.encode(snapshot)
            }
        case let .trace(name,fields,metrics):PhysicalLatencyTrace.shared?.record(name,fields:fields,metrics:metrics)
        }
    }
    func restoreGameFaultRequirement(_ reason:String) {send(.restoreFault(reason))}
    func setStandbyEnabled(_ value:Bool) {send(.standby(value))}
    func setPlaySession(_ value:PlaySession?) {send(.playSession(value))}
    func setEnabled(_ value:Bool) {send(.enabled(value))}
    func setTarget(_ value:Target?) {send(.target(value))}
    func prepareAlignment(session:UUID,moveNumber:Int,size:Int) {send(.prepareAlignment(session:session,moveNumber:moveNumber,size:size))}
    func clearAlignmentPreparation() {send(.clearAlignment)}
    func observeCamera(hand:Bool?,valid:Bool,capturedAt:Double,now:Double,context:String) {send(.camera(hand:hand,valid:valid,capturedAt:capturedAt,now:now,context:context))}
    func verifyEmptyTarget(capturedAt:Double,now:Double) {send(.verify(.empty,capturedAt:capturedAt,now:now))}
    func verifyMoveTarget(capturedAt:Double,now:Double) {send(.verify(.move,capturedAt:capturedAt,now:now))}
    func verifyCenteringTarget(capturedAt:Double,now:Double) {send(.verify(.centering,capturedAt:capturedAt,now:now))}
    func verifyCaptureTarget(capturedAt:Double,now:Double) {send(.verify(.capture,capturedAt:capturedAt,now:now))}
    func resetHandRecoveryEvidence() {send(.resetHandEvidence)}
    func invalidateCamera(cause:String = #function) {send(.invalidateCamera(cause))}
    func cameraStreamChanged() {send(.streamChanged)}
    func diagnosticFrame(capturedAt:Double)->PhysicalLaserFrameBroker.Frame? {coordinator.diagnosticFrame(capturedAt:capturedAt)}
    func noteFrame(_ frame:PhysicalLaserFrameBroker.Frame?) {send(.frame(frame))}
    func suppress(_ why:String) {send(.suppress(why))}
    func showAgain() {send(.showAgain)}
    func canConfirmPhysicalOffWithCamera()->Bool {coordinator.physicalOffCameraReady(now:uptime())}
    func confirmPhysicalLaserOff(session:PlaySession)->Bool {send(.confirmPhysicalOFF(session))}
    func hasManualPhysicalOff(session:PlaySession)->Bool {coordinator.hasManualPhysicalOff(session:session)}
    func manualPhysicalOffScope(session:PlaySession)->PhysicalGuidanceCoordinator.ManualPhysicalOffScope? {
        coordinator.manualPhysicalOffScope(session:session)
    }
    func manualPlacementAuthority(session:PlaySession)->PhysicalGuidanceCoordinator.ManualPlacementAuthority? {
        coordinator.manualPlacementAuthority(session:session,now:uptime())
    }
    func readyToResumeFaultPausedGame(session:UUID)->Bool {coordinator.readyToResumeFaultPausedGame(session:session,now:uptime(),wall:wallTime())}
    func acceptsObservation(capturedAt:Double,now:Double,requireDarkEvidence:Bool=false)->Bool {
        let accepted=coordinator.acceptsObservation(capturedAt:capturedAt,now:now,requireDarkEvidence:requireDarkEvidence,wall:wallTime())
        if accepted,!enabled {send(.consumedDarkObservation(capturedAt:capturedAt,now:now))}
        return accepted
    }
    func tick() {send(.tick)}
    func workerPublicationTicket(frame:PhysicalLaserFrameBroker.Frame?,cameraID:String,context:String,
                                 reference:BoardCalibration?,alignmentNeedsRecovery:Bool)->PhysicalLaserFrameBroker.WorkerTicket? {
        guard coordinator.mayPublishFrames,let frame else {return nil}
        return frames.workerTicket(frame:frame,cameraID:cameraID,context:context,reference:reference,
                                   alignmentNeedsRecovery:alignmentNeedsRecovery)
    }
    func publishFrame(_ image:CGImage,frame:PhysicalLaserFrameBroker.Frame?,cameraID:String,
                      context:String,reference:BoardCalibration?,current:BoardCalibration?,hand:Bool?,aligned:Bool) {
        guard coordinator.mayPublishFrames,let frame else {return}
        frames.offer(image,frame:frame,cameraID:cameraID,context:context,reference:reference,current:current,hand:hand,aligned:aligned)
    }
}
