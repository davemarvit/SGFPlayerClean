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

        func remaining(runId: String, appPID: Int32, now: Double) -> Double? {
            guard schemaVersion == 1, self.runId == runId, self.appPID == appPID, action == "start",
                  !sessionKey.isEmpty, sessionKey.utf8.count <= 128,
                  issuedAtUnix.isFinite, expiresAtUnix.isFinite, (0...10).contains(now-issuedAtUnix),
                  (1...600).contains(durationSeconds), (1...4_000_000_000).contains(byteLimit),
                  expiresAtUnix <= issuedAtUnix+Double(durationSeconds) else {return nil}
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
    }

    struct Observation {
        let image: CGImage
        let frame: PhysicalLaserFrameBroker.Frame
        let cameraID: String
        let cameraContext: String
        let handObstructed: Bool?
        let alignmentValid: Bool

        init(image: CGImage, frame: PhysicalLaserFrameBroker.Frame, cameraID: String, cameraContext: String,
             evidence: CameraAnalysisPipeline.CameraSafety, alignmentNeedsRecovery: Bool) {
            self.image=image;self.frame=frame;self.cameraID=cameraID;self.cameraContext=cameraContext
            handObstructed=evidence.handObstructed
            alignmentValid=evidence.aligned != nil && !evidence.exposureFailure && !alignmentNeedsRecovery &&
                evidence.lightingBlocked == false && !evidence.possibleBoardShift
        }
    }

    /// One newest current result and one main-queue drain. The camera safety
    /// lane never waits for the lock, main application, recording or I/O.
    final class Mailbox: @unchecked Sendable {
        private let lock=NSLock()
        private var pending: Observation?
        private var scheduled=false
        private var delivery: (@MainActor (Observation)->Void)?

        func begin(_ delivery: @escaping @MainActor (Observation)->Void) {
            lock.lock();self.delivery=delivery;lock.unlock()
        }

        func retire() {
            lock.lock();delivery=nil;pending=nil;lock.unlock()
        }

        func offer(_ observation: Observation) {
            guard lock.try() else {return}
            guard delivery != nil,
                  pending.map({$0.frame.capturedAtUptime<observation.frame.capturedAtUptime}) ?? true else {
                lock.unlock();return
            }
            pending=observation
            let dispatch = !scheduled;scheduled=true;lock.unlock()
            if dispatch {DispatchQueue.main.async { [weak self] in self?.drain() }}
        }

        @MainActor private func drain() {
            lock.lock()
            let observation=pending,delivery=self.delivery
            pending=nil;scheduled=false;lock.unlock()
            if let observation {delivery?(observation)}
        }
    }

    private struct Paths: Sendable {
        let bridge: URL
        let captures: URL
        let runId: String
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
            try verifyEndpoint();try verifyDirectory(captures)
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
            try data.write(to:endpoint.appendingPathComponent("status.json"),options:.atomic)
        }
    }

    nonisolated let mailbox=Mailbox()
    let runId: String
    private let appPID: Int32
    private let paths: Paths
    private let readQueue=DispatchQueue(label:"PhysicalGo.incidentRecordingInput",qos:.utility)
    private let makeRecorder: @MainActor (URL)->DiagnosticRecorder
    private var recorder: DiagnosticRecorder?
    private var owner: Request?
    private var monitor: Task<Void,Never>?
    private var deadline=0.0
    private var beganAt=0.0
    private var lastCapture=0.0
    private var stopReason: String?
    private var failureReason: String?
    private var finalStatusSubmitted=false
    private var exitCompletion: (() -> Void)?
    private var terminalPublished=false
    private lazy var statusWriter: LatestFileExchange<Status> = {
        let paths=self.paths
        return LatestFileExchange(read:{nil},write:{try paths.write($0)},completed:{ [weak self] status,error in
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
         makeRecorder: @escaping @MainActor (URL)->DiagnosticRecorder = {DiagnosticRecorder(root:$0)}) {
        precondition(UUID(uuidString:runId)?.uuidString.lowercased()==runId)
        self.runId=runId;self.appPID=appPID;self.makeRecorder=makeRecorder
        self.paths=Paths(bridge:bridge,captures:captures,runId:runId)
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
        let waitUntil=ProcessInfo.processInfo.systemUptime+10
        while !Task.isCancelled,stopReason==nil,ProcessInfo.processInfo.systemUptime<waitUntil {
            do {
                if let request=try await background({try $0.read("request.json",as:Request.self)}) {
                    guard let remaining=request.remaining(runId:runId,appPID:appPID,now:Date().timeIntervalSince1970),
                          stopReason==nil else {return}
                    let acceptedDeadline=ProcessInfo.processInfo.systemUptime+remaining
                    let folder=try await background {try $0.reserveRun()}
                    owner=request;deadline=acceptedDeadline
                    guard stopReason==nil,ProcessInfo.processInfo.systemUptime<deadline else {
                        publish(.failed,reason:"Incident recording stopped before its writer started.");return
                    }
                    let recorder=makeRecorder(folder);self.recorder=recorder
                    try recorder.start(context:["runId":runId,"sessionKey":request.sessionKey,"appPID":appPID,
                        "capturePolicy":"Bounded recording of analyzed camera frames with original source identity."],
                        recordStartEvent:true,byteLimit:request.byteLimit)
                    beganAt=ProcessInfo.processInfo.systemUptime
                    mailbox.begin { [weak self] in self?.record($0) }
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
            if stopReason==nil,ProcessInfo.processInfo.systemUptime>=deadline {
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
            let state: State = stopReason != nil ? .finishing : recorder.savedFrames>0 ? .recording:.starting
            publish(state,reason:failureReason ?? stopReason)
            try? await Task.sleep(nanoseconds:100_000_000)
        }
    }

    private func record(_ observation: Observation) {
        let frame=observation.frame
        let now=ProcessInfo.processInfo.systemUptime
        guard let recorder,let owner,stopReason==nil,now<deadline,frame.frameID>0,
              frame.capturedAtUptime>=beganAt,frame.capturedAtUptime>lastCapture,
              frame.capturedAtUptime<=frame.arrivedAtUptime,frame.arrivedAtUptime<=now,
              frame.capturedAtUnix>=owner.issuedAtUnix,frame.capturedAtUnix<owner.expiresAtUnix,
              frame.timestampSource=="cameraPresentation" || frame.timestampSource=="callback",
              !observation.cameraID.isEmpty,
              !observation.cameraContext.isEmpty else {return}
        lastCapture=frame.capturedAtUptime
        var source: [String:Any]=["streamEpoch":frame.streamEpoch.uuidString,
            "frameID":frame.frameID,"capturedAtUptime":frame.capturedAtUptime,
            "capturedAtUnix":frame.capturedAtUnix,"arrivedAtUptime":frame.arrivedAtUptime,
            "timestampSource":frame.timestampSource]
        if let presentation=frame.presentationSeconds,presentation.isFinite {source["presentationSeconds"]=presentation}
        let hand: Any = observation.handObstructed.map { $0 as Any } ?? NSNull()
        _=recorder.capture(observation.image,at:frame.capturedAtUptime,context:[
            "runId":runId,"cameraID":observation.cameraID,"cameraContext":observation.cameraContext,
            "sourceFrame":source,"handObstructed":hand,"alignmentValid":observation.alignmentValid
        ],reference:nil,anchor:nil,anchorRevision:0)
    }

    func stop(reason: String, failure: Bool=false) {
        if failure && failureReason==nil {failureReason=reason}
        guard stopReason==nil else {return}
        stopReason=reason;mailbox.retire()
        recorder?.stop(reason:reason,failure:failure)
    }

    private func publish(_ state: State,reason: String?) {
        guard let owner,!finalStatusSubmitted else {return}
        if state.terminal {finalStatusSubmitted=true;mailbox.retire()}
        statusWriter.submit(.init(schemaVersion:1,runId:runId,sessionKey:owner.sessionKey,appPID:appPID,
            state:state,updatedAtUnix:Date().timeIntervalSince1970,
            savedFrames:recorder?.savedFrames ?? 0,omittedImages:recorder?.omittedImages ?? 0,
            recordingFolder:recorder?.folder?.path,reason:reason))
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
