import Foundation
import CoreGraphics
import Darwin

/// The opt-in recording has its own owner and never publishes control evidence.
@MainActor final class IncidentCameraRecording {
    struct Request: Codable {
        let schemaVersion: Int
        let runId: String
        let sessionKey: String
        let appPID: Int32
        let action: String
        let issuedAtUnix: Double
        let expiresAtUnix: Double
        let durationSeconds: Int
        let byteLimit: Int64
        var recordingProfile: String? = nil

        var profile: DiagnosticRecordingProfile? {recordingProfile.flatMap(DiagnosticRecordingProfile.init(rawValue:))}

        func matches(runId: String, appPID: Int32, now: Double) -> Bool {
            schemaVersion == 1 && self.runId == runId && self.appPID == appPID && action == "start" &&
                !sessionKey.isEmpty && sessionKey.utf8.count <= 128 &&
                issuedAtUnix.isFinite && (0...10).contains(now-issuedAtUnix)
        }

        func remaining(runId: String, appPID: Int32, now: Double) -> Double? {
            guard matches(runId:runId,appPID:appPID,now:now),expiresAtUnix.isFinite else {return nil}
            if recordingProfile != nil {
                guard let profile,durationSeconds==profile.durationSeconds,byteLimit==profile.byteLimit,
                      expiresAtUnix==issuedAtUnix+Double(durationSeconds) else {return nil}
            } else {
                guard (1...600).contains(durationSeconds),(1...4_000_000_000).contains(byteLimit),
                      expiresAtUnix<=issuedAtUnix+Double(durationSeconds) else {return nil}
            }
            let remaining=expiresAtUnix-now
            return remaining>0 ? remaining:nil
        }
    }

    struct Stop: Codable {
        let schemaVersion: Int
        let runId: String
        let sessionKey: String
        let appPID: Int32

        func matches(_ request: Request) -> Bool {
            schemaVersion == 1 && runId == request.runId && sessionKey == request.sessionKey && appPID == request.appPID
        }
    }

    enum State: String, Codable {
        case starting, recording, finishing, stopped, failed
        var terminal: Bool {self == .stopped || self == .failed}
    }

    struct Status: Codable {
        let schemaVersion: Int
        let runId: String
        let sessionKey: String
        let appPID: Int32
        let state: State
        let updatedAtUnix: Double
        let savedFrames: Int
        let omittedImages: Int
        let recordingFolder: String?
        let reason: String?
        let recordingProfile: String?
        let durationSeconds: Int?
        let requestedByteLimit: Int64?
        let grantedByteLimit: Int64?
        let reserveBytes: Int64?
    }

    struct Clock {
        var uptime: () -> Double = { ProcessInfo.processInfo.systemUptime }
        var wallTime: () -> Double = { Date().timeIntervalSince1970 }
    }

    struct Observation {
        struct SourceID: Hashable {let epoch: UUID;let frame: UInt64}
        let image: CGImage
        let frame: PhysicalLaserFrameBroker.Frame
        let cameraID: String
        let cameraContext: String
        let handObstructed: Bool?
        let alignmentValid: Bool
        var sourceID: SourceID {.init(epoch:frame.streamEpoch,frame:frame.frameID)}

        init(image: CGImage, frame: PhysicalLaserFrameBroker.Frame, cameraID: String, cameraContext: String,
             evidence: CameraAnalysisPipeline.CameraSafety, alignmentNeedsRecovery: Bool) {
            self.image=image;self.frame=frame;self.cameraID=cameraID;self.cameraContext=cameraContext
            handObstructed=evidence.handObstructed
            alignmentValid=evidence.brokerCalibration != nil && !evidence.exposureFailure && !alignmentNeedsRecovery &&
                evidence.lightingBlocked == false && !evidence.possibleBoardShift
        }
    }

    /// One scheduled main-queue drain. The legacy run takes the newest result.
    /// Full-rate runs retain a bounded burst or report a terminal delivery loss.
    final class Mailbox: @unchecked Sendable {
        private let lock: NSLock
        private let lossGate=DispatchSemaphore(value:0)
        private var pending=[Observation]()
        private var scheduled=false
        private var delivery: (@MainActor (Observation)->Void)?
        private var onLoss: (@MainActor ()->Void)?

        init(lock: NSLock=NSLock()) {self.lock=lock}

        func begin(onLoss: (@MainActor ()->Void)?=nil,_ delivery: @escaping @MainActor (Observation)->Void) {
            lock.withLock {
                self.delivery=delivery;self.onLoss=onLoss
                if onLoss != nil {lossGate.signal()}
            }
        }

        @discardableResult func retire() -> (observations:[Observation],lost:Bool) {
            lock.withLock {
                let fullRate=onLoss != nil
                // Consuming the gate races atomically with an unsuccessful offer.
                // A late offer after retirement cannot turn a closed run into a loss.
                let lost=fullRate && lossGate.wait(timeout:.now()) == .timedOut
                let observations=fullRate ? pending:[]
                delivery=nil;onLoss=nil;pending=[]
                return (observations,lost)
            }
        }

        func offer(_ observation: Observation) {
            guard lock.try() else {signalLoss();return}
            guard delivery != nil else {lock.unlock();return}
            if onLoss != nil {
                guard !pending.contains(where:{$0.sourceID==observation.sourceID}) else {lock.unlock();return}
                guard pending.count<12 else {signalLoss();lock.unlock();return}
                pending.append(observation)
            } else {
                guard pending.first.map({$0.frame.capturedAtUptime<observation.frame.capturedAtUptime}) ?? true else {
                    lock.unlock();return
                }
                pending=[observation]
            }
            let dispatch = !scheduled;scheduled=true;lock.unlock()
            if dispatch {DispatchQueue.main.async { [weak self] in self?.drain() }}
        }

        private func signalLoss() {
            // The safety producer never waits. Only the first loss can schedule a notification.
            guard lossGate.wait(timeout:.now()) == .success else {return}
            DispatchQueue.main.async { [weak self] in
                guard let self else {return}
                let callback=self.lock.withLock {self.onLoss}
                callback?()
            }
        }

        @MainActor private func drain() {
            let (observations,deliver)=lock.withLock {
                let batch=(pending,delivery)
                pending=[];scheduled=false
                return batch
            }
            for observation in observations.sorted(by:{$0.frame.capturedAtUptime<$1.frame.capturedAtUptime}) {
                deliver?(observation)
            }
        }
    }

    private struct Paths: Sendable {
        let bridge: URL
        let captures: URL
        let runId: String
        let volumeRequirement: CaptureFolders.VolumeRequirement?
        private var namespace: URL {bridge.appendingPathComponent("incident-recording",isDirectory:true)}
        private var endpoint: URL {namespace.appendingPathComponent(runId,isDirectory:true)}
        private var incidentRoot: URL {captures.appendingPathComponent("Incidents",isDirectory:true)}

        private func failure(_ reason: String) -> NSError {
            NSError(domain:"PhysicalGo.IncidentRecording",code:1,userInfo:[NSLocalizedDescriptionKey:reason])
        }

        private func verifyDirectory(_ url: URL) throws {
            let values=try url.resourceValues(forKeys:[.isDirectoryKey,.isSymbolicLinkKey])
            guard values.isDirectory==true,values.isSymbolicLink==false else {
                throw failure("Incident recording requires local, real directories.")
            }
        }

        private func verifyEndpoint() throws {
            try verifyDirectory(bridge);try verifyDirectory(namespace);try verifyDirectory(endpoint)
        }

        func read<Value: Decodable>(_ leaf: String, as type: Value.Type) throws -> Value? {
            try verifyEndpoint()
            let fd=Darwin.open(endpoint.appendingPathComponent(leaf).path,O_RDONLY|O_CLOEXEC|O_NOFOLLOW|O_NONBLOCK)
            if fd<0 {
                if errno==ENOENT {return nil}
                throw failure("Cannot open incident recording \(leaf).")
            }
            let file=FileHandle(fileDescriptor:fd,closeOnDealloc:true)
            defer {try? file.close()}
            var info=stat()
            guard fstat(fd,&info)==0,info.st_mode & mode_t(S_IFMT) == mode_t(S_IFREG),
                  (1...8192).contains(info.st_size),let data=try file.read(upToCount:8193),
                  data.count==info.st_size else {throw failure("Invalid incident recording \(leaf).")}
            return try JSONDecoder().decode(type,from:data)
        }

        func reserveRun() throws -> URL {
            try verifyEndpoint()
            try volumeRequirement?.validate(incidentRoot)
            try verifyDirectory(captures)
            if mkdir(incidentRoot.path,0o700) != 0 && errno != EEXIST {
                throw failure("Cannot create the incident recordings directory.")
            }
            try verifyDirectory(incidentRoot)
            let folder=incidentRoot.appendingPathComponent(runId,isDirectory:true)
            guard mkdir(folder.path,0o700)==0 else {throw failure("Cannot reserve a fresh incident recording run.")}
            return folder
        }

        func write(_ status: Status) throws {
            try verifyEndpoint()
            let data=try JSONEncoder().encode(status)
            if let rawProfile=status.recordingProfile,let profile=DiagnosticRecordingProfile(rawValue:rawProfile),
               data.count>profile.maximumMetadataBytes {throw failure("Incident recording status exceeds its byte limit.")}
            try data.write(to:endpoint.appendingPathComponent("status.json"),options:.atomic)
        }
    }

    nonisolated let mailbox: Mailbox
    let runId: String
    private let appPID: Int32
    private let paths: Paths
    private let clock: Clock
    private let readQueue=DispatchQueue(label:"PhysicalGo.incidentRecordingInput",qos:.utility)
    private let makeRecorder: @MainActor (URL)->DiagnosticRecorder
    var onClosed: (@Sendable (URL)->Void)?
    private var recorder: DiagnosticRecorder?
    private var owner: Request?
    private var monitor: Task<Void,Never>?
    private var deadline=0.0
    private var beganAt=0.0
    private var lastCapture=0.0
    private var recordedSources=Set<Observation.SourceID>()
    private var retiring=false
    private var stopReason: String?
    private var failureReason: String?
    private var finalStatusSubmitted=false
    private var exitCompletion: (() -> Void)?
    private var terminalPublished=false
    private lazy var statusWriter: LatestFileExchange<Status> = {
        let paths=self.paths,onClosed=self.onClosed
        return LatestFileExchange(read:{nil},write:{ status in
            try paths.write(status)
            if status.state == .stopped,status.omittedImages==0,let folder=status.recordingFolder {
                onClosed?(URL(fileURLWithPath:folder,isDirectory:true))
            }
        },completed:{ [weak self] status,error in
            DispatchQueue.main.async { self?.statusWritten(status,error:error) }
        })
    }()

    static func launchRunID(arguments: [String]) -> String? {
        let matches=arguments.indices.filter {arguments[$0] == "--incident-recording-run"}
        guard matches.count==1,let i=matches.first,i+1<arguments.count else {return nil}
        let supplied=arguments[i+1]
        return UUID(uuidString:supplied)?.uuidString.lowercased()==supplied ? supplied:nil
    }

    init(runId: String, bridge: URL, captures: URL, appPID: Int32=ProcessInfo.processInfo.processIdentifier,
         clock: Clock = .init(),
         volumeRequirement: CaptureFolders.VolumeRequirement?=CaptureFolders.volumeRequirement,
         mailbox: Mailbox = .init(),
         makeRecorder: (@MainActor (URL)->DiagnosticRecorder)?=nil) {
        precondition(UUID(uuidString:runId)?.uuidString.lowercased()==runId)
        self.runId=runId;self.appPID=appPID;self.clock=clock;self.mailbox=mailbox
        self.makeRecorder=makeRecorder ?? {DiagnosticRecorder(root:$0,volumeRequirement:volumeRequirement)}
        self.paths=Paths(bridge:bridge,captures:captures,runId:runId,volumeRequirement:volumeRequirement)
    }

    func start() {
        guard monitor==nil,stopReason==nil else {return}
        monitor=Task { [weak self] in await self?.observeRun() }
    }

    private func background<Value>(_ body: @escaping (Paths)throws->Value) async throws -> Value {
        let paths=self.paths
        return try await withCheckedThrowingContinuation { continuation in
            readQueue.async {continuation.resume(with:Result {try body(paths)})}
        }
    }

    private func observeRun() async {
        let waitUntil=clock.uptime()+10
        while !Task.isCancelled,stopReason==nil,clock.uptime()<waitUntil {
            do {
                if let request=try await background({try $0.read("request.json",as:Request.self)}) {
                    let now=clock.wallTime()
                    guard request.matches(runId:runId,appPID:appPID,now:now),
                          stopReason==nil else {return}
                    let remaining=request.remaining(runId:runId,appPID:appPID,now:now)
                    guard remaining != nil || request.recordingProfile != nil else {return}
                    let acceptedDeadline=clock.uptime()+(remaining ?? 0)
                    let folder: URL
                    do {folder=try await background {try $0.reserveRun()}}
                    catch let error as CaptureFolders.VolumeError {
                        // An unavailable volume cannot be reserved. Preserve any prior
                        // run receipt already published at this endpoint.
                        guard try await background({try $0.read("status.json",as:Status.self)})==nil else {return}
                        owner=request;publish(.failed,reason:error.localizedDescription);return
                    }
                    owner=request;deadline=acceptedDeadline
                    guard remaining != nil else {
                        let reason=request.profile == nil ? "Unsupported incident recording profile." : "Invalid incident recording profile bounds."
                        publish(.failed,reason:reason);return
                    }
                    guard stopReason==nil,clock.uptime()<deadline else {
                        publish(.failed,reason:"Incident recording stopped before its writer started.");return
                    }
                    let recorder=makeRecorder(folder);self.recorder=recorder
                    try recorder.start(context:["runId":runId,"sessionKey":request.sessionKey,"appPID":appPID,
                        "capturePolicy":"Bounded recording of analyzed camera frames with original source identity."],
                        recordStartEvent:true,byteLimit:request.byteLimit,profile:request.profile)
                    beganAt=clock.uptime()
                    let onLoss: (@MainActor ()->Void)?
                    if request.profile != nil {
                        onLoss = { [weak self] in self?.stop(reason:"Incident recording mailbox could not retain an analyzed original.") }
                    } else {onLoss=nil}
                    mailbox.begin(onLoss:onLoss) { [weak self] in self?.record($0) }
                    await report(request,recorder:recorder)
                    return
                }
            } catch {
                if owner != nil {publish(.failed,reason:error.localizedDescription)}
                return
            }
            try? await Task.sleep(nanoseconds:100_000_000)
        }
        finishExit()
    }

    private func report(_ request: Request,recorder: DiagnosticRecorder) async {
        while !Task.isCancelled {
            if recorder.state == .failed {publish(.failed,reason:failureReason ?? recorder.status);return}
            if recorder.state == .stopped {
                publish(failureReason==nil ? .stopped:.failed,reason:failureReason ?? stopReason)
                return
            }
            if stopReason==nil,clock.uptime()>=deadline {
                stop(reason:"Incident recording deadline elapsed.")
            }
            if stopReason==nil {
                do {
                    if try await background({try $0.read("stop.json",as:Stop.self)})?.matches(request)==true {
                        stop(reason:"Incident recording stopped by its run owner.")
                    }
                } catch {stop(reason:error.localizedDescription,failure:true)}
            }
            if recorder.state == .failed {continue}
            if let profile=request.profile,recorder.grantedRecordingBytes != profile.byteLimit {
                try? await Task.sleep(nanoseconds:100_000_000)
                continue
            }
            let state: State = stopReason != nil ? .finishing : recorder.savedFrames>0 ? .recording:.starting
            publish(state,reason:failureReason ?? stopReason)
            try? await Task.sleep(nanoseconds:100_000_000)
        }
    }

    private func record(_ observation: Observation) {
        let frame=observation.frame
        let now=clock.uptime()
        guard let recorder,let owner,stopReason==nil else {return}
        let fullRate=owner.profile != nil
        guard fullRate || now<deadline else {return}
        let supportedSource=frame.frameID>0 &&
            (frame.timestampSource=="cameraPresentation" || frame.timestampSource=="callback") &&
            !observation.cameraID.isEmpty && !observation.cameraContext.isEmpty
        if fullRate && (!supportedSource || !frame.capturedAtUptime.isFinite ||
            !frame.arrivedAtUptime.isFinite || !frame.capturedAtUnix.isFinite || frame.presentationSeconds?.isFinite==false) {
            stop(reason:"Unsupported source for the incident recording profile.",failure:true);return
        }
        guard supportedSource,
              !fullRate || frame.capturedAtUptime<deadline,
              frame.capturedAtUptime>=beganAt,
              frame.capturedAtUptime<=frame.arrivedAtUptime,frame.arrivedAtUptime<=now,
              frame.capturedAtUnix>=owner.issuedAtUnix,frame.capturedAtUnix<owner.expiresAtUnix else {return}
        if fullRate {
            guard !recordedSources.contains(observation.sourceID) else {return}
            guard frame.capturedAtUptime>lastCapture else {
                stop(reason:"Incident recording received a distinct analyzed original out of capture order.",failure:true);return
            }
            recordedSources.insert(observation.sourceID)
        } else if frame.capturedAtUptime<=lastCapture {return}
        lastCapture=frame.capturedAtUptime
        var source: [String:Any]=["streamEpoch":frame.streamEpoch.uuidString,
            "frameID":frame.frameID,"capturedAtUptime":frame.capturedAtUptime,
            "capturedAtUnix":frame.capturedAtUnix,"arrivedAtUptime":frame.arrivedAtUptime,
            "timestampSource":frame.timestampSource]
        if let presentation=frame.presentationSeconds,presentation.isFinite {source["presentationSeconds"]=presentation}
        let hand: Any = observation.handObstructed.map { $0 as Any } ?? NSNull()
        let ticket=recorder.capture(observation.image,at:frame.capturedAtUptime,context:[
            "runId":runId,"cameraID":observation.cameraID,"cameraContext":observation.cameraContext,
            "sourceFrame":source,"handObstructed":hand,"alignmentValid":observation.alignmentValid
        ],reference:nil,anchor:nil,anchorRevision:0)
        if fullRate,ticket==nil,recorder.isCapturing {
            stop(reason:"The incident recording writer could not retain every analyzed original.",failure:true)
        }
    }

    func stop(reason: String, failure: Bool=false) {
        if failure && failureReason==nil {failureReason=reason}
        guard stopReason==nil,!retiring else {return}
        retiring=true
        let pending=mailbox.retire()
        if failureReason==nil {
            for observation in pending.observations.sorted(by:{$0.frame.capturedAtUptime<$1.frame.capturedAtUptime}) {
                record(observation)
                if failureReason != nil {break}
            }
        }
        if pending.lost && failureReason==nil {failureReason="Incident recording mailbox could not retain an analyzed original."}
        let finalReason=failureReason ?? reason
        stopReason=finalReason
        recorder?.stop(reason:finalReason,failure:failureReason != nil)
    }

    private func publish(_ state: State,reason: String?) {
        guard let owner,!finalStatusSubmitted else {return}
        if state.terminal {finalStatusSubmitted=true;mailbox.retire()}
        let accepted=owner.profile.flatMap {recorder?.grantedRecordingBytes==$0.byteLimit ? $0:nil}
        let boundedReason=owner.recordingProfile == nil ? reason : reason.map {String(decoding:$0.utf8.prefix(2048),as:UTF8.self)}
        statusWriter.submit(.init(schemaVersion:1,runId:runId,sessionKey:owner.sessionKey,appPID:appPID,
            state:state,updatedAtUnix:clock.wallTime(),
            savedFrames:recorder?.savedFrames ?? 0,omittedImages:recorder?.omittedImages ?? 0,
            recordingFolder:recorder?.folder?.path,reason:boundedReason,recordingProfile:accepted?.rawValue,
            durationSeconds:accepted?.durationSeconds,requestedByteLimit:accepted?.byteLimit,
            grantedByteLimit:accepted?.byteLimit,reserveBytes:accepted?.reserveBytes))
    }

    private func statusWritten(_ status: Status,error: Error?) {
        if status.state.terminal {
            terminalPublished=true
            finishExit()
        } else if let error {stop(reason:error.localizedDescription,failure:true)}
    }

    /// The app starts its ordinary control shutdown first. A blocked file sink
    /// can neither delay that shutdown nor hold app termination indefinitely.
    func finishForExit(_ completion: @escaping () -> Void) {
        stop(reason:"Application closing.")
        guard owner != nil,!terminalPublished else {completion();return}
        exitCompletion=completion
        DispatchQueue.main.asyncAfter(deadline:.now()+5) { [weak self] in self?.finishExit() }
    }

    private func finishExit() {
        let completion=exitCompletion;exitCompletion=nil;completion?()
    }
}
