import Foundation
import Combine
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

enum DiagnosticRecordingProfile: String {
    case stationaryVisibilityFullRate = "stationary_visibility_full_rate_v1"
    case stationaryVisibilityFullRate10GB = "stationary_visibility_full_rate_v2"
    case stationaryVisibilityLong10GB = "stationary_visibility_full_rate_v3"

    var durationSeconds: Int {self == .stationaryVisibilityLong10GB ? 720:420}
    var byteLimit: Int64 {
        switch self {
        case .stationaryVisibilityFullRate: return 40_000_000_000
        case .stationaryVisibilityFullRate10GB, .stationaryVisibilityLong10GB: return 10_000_000_000
        }
    }
    var reserveBytes: Int64 {2_000_000_000}
    var maximumOriginals: Int {durationSeconds * 10 + 1}
    var maximumOriginalBytes: Int {9_000_000}
    var maximumMetadataBytes: Int {16 * 1024}
}

@MainActor final class DiagnosticRecorder:ObservableObject {
    struct Ticket:Equatable {let session:UUID;let frame:Int}
    struct Operation {let session:UUID;let id:Int;let frame:Int?}
    enum State {case idle,capturing,finishing,stopped,failed}
    @Published private(set) var state:State = .idle
    @Published private(set) var status="Camera recording is off."
    @Published private(set) var folder:URL?
    @Published private(set) var savedFrames=0
    @Published private(set) var savedBytes:Int64=0
    @Published private(set) var omittedImages=0
    @Published var limitGB=10
    @Published var archiveLimitGB=20 {didSet {
        if DiagnosticRecordingLimits.archiveGB.contains(archiveLimitGB) {archiveStorage?.setLimit(Int64(archiveLimitGB)*1_000_000_000)}
    }}
    @Published private(set) var requestedRecordingBytes:Int64?
    @Published private(set) var grantedRecordingBytes:Int64?
    @Published private(set) var storageCapacity:DiagnosticStorageCapacity?
    @Published private(set) var storageCheckError:String?
    func refreshStorageCapacity() {
        let root=self.root,probe=self.capacityProbe,volumeRequirement=self.volumeRequirement
        Task { @MainActor in
            do {
                storageCapacity=try await Task.detached(priority:.utility) {
                    try volumeRequirement?.validate(root)
                    return try probe(root,true)
                }.value
                storageCheckError=nil
            } catch {storageCapacity=nil;storageCheckError=error.localizedDescription}
        }
    }
    /// Explicit, session-only opt-in. Arming does not open a writer or save images.
    @Published var startWithNextGame=false
    private let archiveStorage:DiagnosticArchiveStorage?
    var isCapturing:Bool {state == .capturing}
    var isOpen:Bool {worker != nil && (state == .capturing || state == .finishing)}
    var canStart:Bool {worker == nil}
    private let root:URL
    private var worker:DiagnosticWriter?
    private var sessionID=UUID()
    private var nextFrame=0,nextOperation=0,nextAsset=0
    private var writingGap:(first:Double,last:Double,count:Int)?
    private var operations=[Int:Operation]()
    private var finishing=false
    private var closeFailed=false
    private var endReason="Stopped by user"
    private var lastReference:CGImage?
    private var referencePath:String?
    private var lastAnchorRevision:Int?
    private var anchorPath:String?
    private var anchorInfo:[String:Any]?
    private let maximumPendingFrames:Int
    private let capacityProbe:(URL,Bool)throws->DiagnosticStorageCapacity
    private let writeFile:(Data,URL)throws->Void
    private let synchronizeJournal:(FileHandle)throws->Void
    private let writeJournal:(FileHandle,Data)throws->Void
    private let encodeOriginal:((CGImage)throws->Data)?
    private let volumeRequirement:CaptureFolders.VolumeRequirement?
    var onClosed:(@Sendable (URL)->Void)?
    init(root:URL=CaptureFolders.diagnostics,maximumPendingFrames:Int=12,archiveStorage:DiagnosticArchiveStorage?=nil,
         capacityProbe:@escaping(URL,Bool)throws->DiagnosticStorageCapacity = {try DiagnosticStorageCapacity.read($0,includeImportant:$1)},
         writeFile:@escaping(Data,URL)throws->Void = {try $0.write(to:$1,options:.atomic)},
         synchronizeJournal:@escaping(FileHandle)throws->Void = {try $0.synchronize()},
         encodeOriginal:((CGImage)throws->Data)?=nil,
         volumeRequirement:CaptureFolders.VolumeRequirement?=CaptureFolders.volumeRequirement,
         writeJournal:@escaping(FileHandle,Data)throws->Void = {try $0.write(contentsOf:$1)}) {
        self.root=root;self.maximumPendingFrames=max(1,maximumPendingFrames);self.writeFile=writeFile
        self.synchronizeJournal=synchronizeJournal;self.capacityProbe=capacityProbe;self.encodeOriginal=encodeOriginal
        self.writeJournal=writeJournal
        self.volumeRequirement=volumeRequirement.flatMap {$0.applies(to:root) ? $0:nil}
        self.archiveStorage=archiveStorage ?? (root==CaptureFolders.diagnostics ? .shared:nil)
    }
    nonisolated static func value<T:Encodable>(_ value:T?)->Any {
        guard let value,let data=try? JSONEncoder().encode(value),let json=try? JSONSerialization.jsonObject(with:data,options:.fragmentsAllowed) else {return NSNull()}
        return json
    }
    /// Snapshot value types on the caller; convert large checkpoints only on the
    /// serial writer queue. The optional start event uses that same snapshot and
    /// precedes every frame, including frames accepted before the archive opens.
    func start(context:[String:Any],handOutlineCheckpoint:HandOutlineTracker.Checkpoint?=nil,
               recordStartEvent:Bool=false,byteLimit:Int64?=nil,reserveBytes:Int64=2_000_000_000,
               profile:DiagnosticRecordingProfile?=nil) throws {
        guard canStart else {return}
        guard reserveBytes>=0,(byteLimit != nil || DiagnosticRecordingLimits.recordingGB.contains(limitGB)),
              byteLimit.map({$0>0 && $0<Int64.max-DiagnosticArchiveStorage.metadataAllowance}) ?? true else {
            throw NSError(domain:"PhysicalGo.Diagnostics",code:2,userInfo:[NSLocalizedDescriptionKey:"Invalid recording storage allowance."])
        }
        if let profile,byteLimit != profile.byteLimit || reserveBytes != profile.reserveBytes || archiveStorage != nil {
            throw NSError(domain:"PhysicalGo.Diagnostics",code:2,userInfo:[NSLocalizedDescriptionKey:"Invalid storage allowance for the incident recording profile."])
        }
        let id=UUID(),formatter=DateFormatter();formatter.dateFormat="yyyy-MM-dd HH-mm-ss"
        let url=root.appendingPathComponent("Diagnostic \(formatter.string(from:Date())) \(id.uuidString.prefix(8))",isDirectory:true)
        let requested=byteLimit ?? Int64(limitGB)*1_000_000_000
        let allocationRequest=byteLimit == nil ? min(requested,(archiveStorage?.limit ?? requested+DiagnosticArchiveStorage.metadataAllowance)-DiagnosticArchiveStorage.metadataAllowance):requested
        // Cheap validation stays synchronous; directory scans, rotation and
        // opening the archive run before writes on the writer's serial queue.
        if let archiveStorage,allocationRequest<=0 || allocationRequest+DiagnosticArchiveStorage.metadataAllowance>archiveStorage.limit {
            throw NSError(domain:"PhysicalGo.Diagnostics",code:2,userInfo:[NSLocalizedDescriptionKey:"Diagnostic storage allowance is too small for this recording."])
        }
        let startEvent:[String:Any]?=recordStartEvent ? ["event":"capture started",
            "time":Date().timeIntervalSince1970,"uptime":ProcessInfo.processInfo.systemUptime]:nil
        let writer=DiagnosticWriter(folder:url,limit:allocationRequest,requested:requested,reserve:reserveBytes,context:context,capacityProbe:capacityProbe,
            handOutlineCheckpoint:handOutlineCheckpoint,startEvent:startEvent,
            archiveStorage:archiveStorage,minimumPayload:byteLimit==nil ? 64_000_000:nil,writeFile:writeFile,
            synchronizeJournal:synchronizeJournal,profile:profile,encodeOriginal:encodeOriginal,volumeRequirement:volumeRequirement,
            writeJournal:writeJournal,onClosed:onClosed)
        requestedRecordingBytes=requested;grantedRecordingBytes=nil
        writer.onAllocation={ [weak self] granted,capacity in
            guard let self,self.sessionID==id else {return}
            self.grantedRecordingBytes=granted;self.storageCapacity=capacity;self.storageCheckError=nil
        }
        worker=writer;sessionID=id;folder=url;nextFrame=0;nextOperation=0;nextAsset=0;writingGap=nil
        operations=[:];finishing=false;closeFailed=false;endReason="Stopped by user";lastReference=nil;referencePath=nil;lastAnchorRevision=nil;anchorPath=nil;anchorInfo=nil
        savedFrames=0;savedBytes=0;omittedImages=0;state = .capturing;status="Saving camera recording · game recording is separate."
        writer.onFailure={ [weak self] message,frames,bytes in
            guard let self,self.sessionID==id else {return}
            self.savedFrames=frames;self.savedBytes=bytes
            self.state = .failed;self.status="Camera recording stopped: \(message). Saved files are retained; game recording continues."
            self.operations=[:];self.worker=nil;self.lastReference=nil
        }
    }
    func capture(_ image:CGImage,at time:Double,context:[String:Any],reference:CGImage?,anchor:AutoGridDetector.TrackingAnchor?,anchorRevision:Int)->Ticket? {
        guard isCapturing,let worker else {return nil}
        guard worker.reserveFrame(maximum:maximumPendingFrames) else {
            // Never wait on disk from the camera/main queue or retain an
            // unbounded image backlog. Coalesce omissions until recovery, so
            // even a stalled writer gets only one small gap record.
            omittedImages += 1
            writingGap=(writingGap?.first ?? time,time,(writingGap?.count ?? 0)+1)
            status="Image writing is catching up. Recording remains on; \(omittedImages) images omitted and logged."
            return nil
        }
        flushWritingGap()
        status=omittedImages==0 ? "Saving camera recording · game recording is separate." : "Saving camera recording · \(omittedImages) omitted images logged."
        nextFrame += 1
        let ticket=Ticket(session:sessionID,frame:nextFrame)
        var assets=[DiagnosticWriter.Asset]()
        if let reference {
            if lastReference !== reference {
                nextAsset += 1;referencePath=String(format:"assets/reference-%06d.png",nextAsset)
                lastReference=reference;assets.append(.png(referencePath!,reference))
            }
        } else {lastReference=nil;referencePath=nil}
        if let anchor {
            if lastAnchorRevision != anchorRevision {
                nextAsset += 1;anchorPath=String(format:"assets/anchor-%06d.gray",nextAsset)
                lastAnchorRevision=anchorRevision
                anchorInfo=["pixels":anchorPath!,"width":anchor.frame.width,"height":anchor.frame.height,
                    "calibration":Self.value(anchor.calibration),"fittedGrid":Self.value(anchor.fittedGrid)]
                assets.append(.bytes(anchorPath!,Data(anchor.frame.pixels)))
            }
        } else {lastAnchorRevision=nil;anchorPath=nil;anchorInfo=nil}
        var entry=context
        entry["event"]="frame";entry["frameID"]=ticket.frame;entry["captureUptime"]=time
        entry["time"]=Date().timeIntervalSince1970;entry["image"]=String(format:"frames/%06d.png",ticket.frame)
        entry["width"]=image.width;entry["height"]=image.height
        entry["referenceImage"]=referencePath.map{$0 as Any} ?? NSNull()
        entry["trackingAnchor"]=anchorInfo.map{$0 as Any} ?? NSNull()
        worker.frame(image,entry:entry,assets:assets) { [weak self] frames,bytes in
            guard let self,self.sessionID==ticket.session else {return}
            self.savedFrames=frames;self.savedBytes=bytes
        }
        return ticket
    }
    private func flushWritingGap() {
        guard let gap=writingGap,let worker else {return}
        worker.gap(first:gap.first,last:gap.last,count:gap.count)
        writingGap=nil
    }
    func event(_ name:String,ticket:Ticket?=nil,details:@autoclosure ()->[String:Any]=[:]) {
        guard isOpen,let worker,ticket.map({$0.session==sessionID}) ?? true else {return}
        var entry=details();entry["event"]=name;entry["time"]=Date().timeIntervalSince1970
        entry["uptime"]=ProcessInfo.processInfo.systemUptime
        if let ticket {entry["frameID"]=ticket.frame}
        worker.event(entry)
    }
    func begin(_ kind:String,ticket:Ticket?,details:@autoclosure ()->[String:Any]=[:])->Operation? {
        guard isCapturing,ticket.map({$0.session==sessionID}) ?? true else {return nil}
        nextOperation += 1
        let operation=Operation(session:sessionID,id:nextOperation,frame:ticket?.frame)
        operations[operation.id]=operation
        var entry=details();entry["operationID"]=operation.id;entry["kind"]=kind
        event("operation started",ticket:ticket,details:entry)
        return operation
    }
    func end(_ operation:Operation?,outcome:String,details:@autoclosure ()->[String:Any]=[:]) {
        guard let operation,operation.session==sessionID,operations.removeValue(forKey:operation.id) != nil else {return}
        var entry=details();entry["operationID"]=operation.id;entry["outcome"]=outcome
        event("operation finished",ticket:operation.frame.map{Ticket(session:sessionID,frame:$0)},details:entry)
        finishIfReady()
    }
    func stop(reason:String="Stopped by user",failure:Bool=false,cancelOperations:Bool=false) {
        startWithNextGame=false
        guard worker != nil,!finishing else {return}
        flushWritingGap()
        closeFailed = closeFailed || failure
        endReason=reason
        event("capture stopping",details:["reason":reason,"pendingOperations":operations.count])
        state = .finishing;status=failure ? "Camera recording stopped: \(reason). Finishing saved files…" : "Finishing diagnostic files…"
        if cancelOperations {
            for op in operations.values {event("operation canceled",details:["operationID":op.id,"reason":reason])}
            operations=[:]
        }
        finishIfReady()
    }
    private func finishIfReady() {
        guard state == .finishing,operations.isEmpty,!finishing,let writer=worker else {return}
        finishing=true;let id=sessionID,reason=endReason,failure=closeFailed
        writer.finish(reason:reason,status:failure ? "failed" : "complete") { [weak self] in
            guard let self,self.sessionID==id,self.worker != nil else {return}
            self.worker=nil;self.lastReference=nil;self.finishing=false
            self.state=failure ? .failed : .stopped
            self.status=failure ? "Camera recording stopped: \(reason). Saved files are retained." : "Camera recording saved."+(self.omittedImages>0 ? " \(self.omittedImages) omitted images are logged.":"")
        }
    }
    /// Called on application termination. Cancel unfinished analysis explicitly,
    /// then drain the bounded image queue before the process can exit.
    func closeForExit() {
        startWithNextGame=false
        guard let writer=worker else {return}
        if writer.usesConcurrentEncoding {
            stop(reason:"Application closing",cancelOperations:true)
            return
        }
        flushWritingGap()
        for op in operations.values {event("operation canceled",details:["operationID":op.id,"reason":"Application closing"])}
        operations=[:];state = .finishing
        writer.finishSynchronously(reason:"Application closing",status:closeFailed ? "failed" : "complete")
        worker=nil;lastReference=nil;state = .stopped;status="Camera recording saved."
    }
}

/// Disk commits are serialized off the detection and main queues. Only the
/// full-rate incident profile encodes originals concurrently before those commits.
private final class DiagnosticWriter {
    enum Asset {case png(String,CGImage),bytes(String,Data)}
    private struct EncodedPNG {
        let data:Data
        let duration:Double
    }
    /// Read and written only on the serial writer queue.
    private final class OriginalEncoding {
        let deadline=DispatchTime.now()+5
        var result:Result<EncodedPNG,Error>?
        var timeoutArmed=false
    }
    private struct PendingWrite {
        let encoding:OriginalEncoding?
        let perform:()->Void
    }
    let folder:URL
    private let queue=DispatchQueue(label:"PhysicalGo.diagnostic-writer",qos:.utility)
    private let encoders:OperationQueue?
    private var pendingWrites=[PendingWrite]()
    var usesConcurrentEncoding:Bool {encoders != nil}
    private let pendingLock=NSLock()
    private var pendingFrames=0
    // Capacity is released on the writer queue, independent of a busy main
    // thread's progress publishing counters. UI lag is not a disk backlog.
    func reserveFrame(maximum:Int)->Bool {
        pendingLock.lock();defer {pendingLock.unlock()}
        let limit=usesConcurrentEncoding ? min(maximum,12):maximum
        guard pendingFrames<limit else {return false}
        pendingFrames += 1;return true
    }
    private func releaseFrame() {
        pendingLock.lock();defer {pendingLock.unlock()}
        pendingFrames -= 1
    }
    private var limit:Int64
    private let requested:Int64
    private let capacityProbe:(URL,Bool)throws->DiagnosticStorageCapacity
    private var latestStorageCheck:DiagnosticStorageCapacity?
    private let reserve:Int64
    private var lease:DiagnosticArchiveLock?
    private var handle:FileHandle?
    private var bytes:Int64=0,frames=0,omittedImages=0,closed=false
    private var context:[String:Any]
    private var cachedManifest:DiagnosticManifest?
    private var lastSync=0.0
    private let recordingID=UUID().uuidString
    private let writeFile:(Data,URL)throws->Void
    private let synchronizeJournal:(FileHandle)throws->Void
    private let writeJournal:(FileHandle,Data)throws->Void
    private let profile:DiagnosticRecordingProfile?
    private let encodeOriginal:((CGImage)throws->Data)?
    private let volumeRequirement:CaptureFolders.VolumeRequirement?
    private let onClosed:(@Sendable (URL)->Void)?
    var onFailure:((String,Int,Int64)->Void)?
    var onAllocation:((Int64,DiagnosticStorageCapacity)->Void)?
    init(folder:URL,limit:Int64,requested:Int64,reserve:Int64,context:[String:Any],capacityProbe:@escaping(URL,Bool)throws->DiagnosticStorageCapacity,
         handOutlineCheckpoint:HandOutlineTracker.Checkpoint?,startEvent:[String:Any]?,
         archiveStorage:DiagnosticArchiveStorage?,minimumPayload:Int64?,
         writeFile:@escaping(Data,URL)throws->Void,synchronizeJournal:@escaping(FileHandle)throws->Void,
         profile:DiagnosticRecordingProfile?,encodeOriginal:((CGImage)throws->Data)?,volumeRequirement:CaptureFolders.VolumeRequirement?,
         writeJournal:@escaping(FileHandle,Data)throws->Void,onClosed:(@Sendable (URL)->Void)?) {
        self.folder=folder;self.limit=limit;self.requested=requested;self.reserve=reserve;self.context=context;self.writeFile=writeFile;self.capacityProbe=capacityProbe
        self.synchronizeJournal=synchronizeJournal;self.profile=profile;self.encodeOriginal=encodeOriginal
        self.volumeRequirement=volumeRequirement
        self.writeJournal=writeJournal
        self.onClosed=onClosed
        if profile != nil {
            let encoders=OperationQueue()
            encoders.name="PhysicalGo.incidentPNGEncoding"
            encoders.qualityOfService = .utility
            encoders.maxConcurrentOperationCount=2
            self.encoders=encoders
        } else {self.encoders=nil}
        queue.async {
            do {
                try self.volumeRequirement?.validate(self.folder)
                if let handOutlineCheckpoint {
                    self.context["handOutlineCheckpoint"]=DiagnosticRecorder.value(handOutlineCheckpoint)
                }
                // Keep the original event context, before open adds archive metadata
                // and releases its large dictionary into the encoded manifest cache.
                var initialEvent=startEvent.map {event in self.context.merging(event) {_,new in new}}
                if let archiveStorage {
                    try archiveStorage.allocate(payload:limit,minimumPayload:minimumPayload,recordingRoot:self.folder,allocationObserved:{ budget in
                        self.context["archiveByteLimit"]=budget
                        // Older automatic-clip context used this alias for a
                        // fixed cap. Both records must report the actual grant's cap.
                        if self.context["totalArchiveByteLimit"] != nil {self.context["totalArchiveByteLimit"]=budget}
                        if initialEvent?["totalArchiveByteLimit"] != nil {initialEvent?["totalArchiveByteLimit"]=budget}
                    }) { granted,removed in
                        self.limit=granted
                        self.context["rotatedArchives"]=removed
                        self.context["retentionPolicy"]="Oldest unpinned, inactive camera archives rotate automatically. KEEP files preserve selected archives."
                        return Result {try self.open()}
                    }.get()
                } else {try self.open()}
                if let initialEvent {try self.append(initialEvent)}
            } catch {self.abort(error)}
        }
    }
    private func open() throws {
        if profile != nil {
            let capacity=try capacityProbe(folder,true)
            guard let free=capacity.immediateBytes,free>=reserve,free-reserve>=requested else {
                throw failure("Incident recording profile requires a full \(requested/1_000_000_000) GB grant above the \(reserve/1_000_000_000) GB immediate-free reserve")
            }
            latestStorageCheck=capacity
        }
        for child in ["frames","assets"] {
            let directory=folder.appendingPathComponent(child,isDirectory:true)
            if let volumeRequirement {try volumeRequirement.createDirectory(directory)}
            else {try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)}
        }
        lease=try DiagnosticArchiveLock(folder.appendingPathComponent(".writer.lock"))
        let url=folder.appendingPathComponent("events.jsonl");try Data().write(to:url,options:.atomic)
        handle=try FileHandle(forWritingTo:url)
        self.context["schemaVersion"]=1;self.context["startedAt"]=Date().timeIntervalSince1970
        self.context["recordingID"]=recordingID
        self.context["progressFile"]="progress.json"
        self.context["byteLimit"]=limit;self.context["requestedByteLimit"]=requested;self.context["reserveBytes"]=reserve
        let capacity=try latestStorageCheck ?? capacityProbe(folder,true);latestStorageCheck=capacity
        self.context["storageAtStart"]=capacity.evidence
        if let profile {
            self.context["recordingProfile"]=profile.rawValue
            self.context["durationSeconds"]=profile.durationSeconds
            self.context["grantedByteLimit"]=limit
            self.context["originalIntentFile"]="original-intent.json"
        }
        if self.context["capturePolicy"] == nil {
            self.context["capturePolicy"]="Lossless PNG for camera images delivered to the app (~5 fps), including skipped, frozen and rejected analysis. A bounded writer backlog can omit images; image writing gap events record their count and capture uptime range. Recording resumes automatically. Native camera frames between app deliveries are not captured."
        }
        self.context["writerBackpressurePolicy"]="Bounded queue; omit and log images while full, resume when capacity returns. Recognition and clocks continue independently."
        if profile != nil {
            self.context["writerBackpressurePolicy"]="Stop the incident recording if the bounded writer queue cannot retain an analyzed original."
        }
        try manifest(status:"recording",reason:nil)
        try progress(status:"recording",reason:nil)
        let granted=limit
        DispatchQueue.main.async {self.onAllocation?(granted,capacity)}
    }
    /// Advisory counters, not a replacement checkpoint or proof of clean close.
    /// Replay/crash recovery enumerate events.jsonl; only final session.json is
    /// authoritative for lifecycle completion. Identity prevents a copied/stale
    /// sidecar from being mistaken for this recording's progress.
    private func progress(status:String,reason:String?,useFailureAllowance:Bool=false)throws {
        var entry:[String:Any]=["schemaVersion":1,"kind":"diagnosticProgress","recordingID":recordingID,
            "status":status,"framesSaved":frames,"bytesWritten":bytes,"omittedImages":omittedImages,
            "updatedAt":Date().timeIntervalSince1970]
        entry["requestedByteLimit"]=requested;entry["grantedByteLimit"]=limit;entry["reserveBytes"]=reserve
        if let profile {
            entry["recordingProfile"]=profile.rawValue
            entry["durationSeconds"]=profile.durationSeconds
        }
        if let latestStorageCheck {entry["lastStorageCheck"]=latestStorageCheck.evidence}
        if let reason {entry["reason"]=reason}
        try writeMetadata(JSONSerialization.data(withJSONObject:entry,options:.sortedKeys),path:"progress.json",checkReserve:!useFailureAllowance)
    }
    private func manifest(status:String,reason:String?,useFailureAllowance:Bool=false) throws {
        if cachedManifest==nil {
            cachedManifest=try DiagnosticManifest(context:context)
            // The encoded cache now owns the complete immutable checkpoint.
            // Do not retain its large boxed dictionary for the whole recording.
            context=[:]
        }
        let data=try cachedManifest!.data(status:status,frames:frames,bytes:bytes,
            omittedImages:omittedImages,updatedAt:Date().timeIntervalSince1970,reason:reason)
        try writeMetadata(data,path:"session.json",checkReserve:!useFailureAllowance)
    }
    private func writeMetadata(_ data:Data,path:String,checkReserve:Bool=true)throws {
        if let profile {
            guard data.count<=profile.maximumMetadataBytes else {throw failure("Incident recording sidecar exceeds its metadata byte limit")}
            if checkReserve {try checkSpace(data.count)}
        }
        try write(data,path:path)
    }
    private static func png(_ image:CGImage)throws->Data {
        let data=NSMutableData()
        guard let dest=CGImageDestinationCreateWithData(data,UTType.png.identifier as CFString,1,nil) else {throw pngFailure("PNG encoder unavailable")}
        CGImageDestinationAddImage(dest,image,nil)
        guard CGImageDestinationFinalize(dest) else {throw pngFailure("Could not encode PNG")}
        return data as Data
    }
    private static func pngFailure(_ message:String)->NSError {
        NSError(domain:"PhysicalGo.Diagnostics",code:1,userInfo:[NSLocalizedDescriptionKey:message])
    }
    private func failure(_ text:String)->NSError {Self.pngFailure(text)}
    private func checkSpace(_ amount:Int) throws {
        try volumeRequirement?.validate(folder)
        // Keep room for three atomic sidecars and a bounded terminal journal record.
        let metadataAllowance=Int64(profile.map {7 * $0.maximumMetadataBytes} ?? 0)
        guard bytes+Int64(amount)<=limit-metadataAllowance else {throw failure("recording storage limit reached: granted allowance (\(DiagnosticRecordingLimits.format(limit))); selected maximum was \(DiagnosticRecordingLimits.format(requested))")}
        let capacity=try capacityProbe(folder,false);latestStorageCheck=capacity
        if profile != nil,capacity.immediateBytes==nil {throw failure("Cannot verify the incident recording immediate-free reserve")}
        try capacity.requireImmediateSpace(amount:Int64(amount),reserve:reserve)
    }
    private func synchronize()throws {
        guard let handle else {throw failure("Diagnostic journal unavailable")}
        try synchronizeJournal(handle)
    }
    private func journalData(_ entry:[String:Any])throws->Data {
        var data=try JSONSerialization.data(withJSONObject:entry,options:.sortedKeys);data.append(10)
        if let profile,data.count>profile.maximumMetadataBytes {throw failure("Incident recording event exceeds its metadata byte limit")}
        return data
    }
    private func append(_ entry:[String:Any],enforceLimit:Bool=true)throws {
        let data=try journalData(entry)
        if enforceLimit || profile != nil {try checkSpace(data.count)}
        try appendJournal(data)
    }
    private func appendJournal(_ data:Data)throws {
        try volumeRequirement?.validate(folder)
        guard let handle else {throw failure("Diagnostic journal unavailable")}
        try writeJournal(handle,data);bytes += Int64(data.count)
        let now=ProcessInfo.processInfo.systemUptime
        if now-lastSync>=1 {try synchronize();lastSync=now}
    }
    private func write(_ data:Data,path:String)throws {
        let destination=folder.appendingPathComponent(path)
        try volumeRequirement?.validate(destination.deletingLastPathComponent())
        try writeFile(data,destination)
    }
    private func save(_ data:Data,path:String)throws {
        try checkSpace(data.count);try write(data,path:path);bytes += Int64(data.count)
    }
    private func abort(_ error:Error) {
        guard !closed else {return}
        encoders?.cancelAllOperations()
        let description=error.localizedDescription
        let message=profile == nil ? description : String(decoding:description.utf8.prefix(2048),as:UTF8.self)
        if (profile != nil || volumeRequirement != nil),handle==nil {
            closed=true;lease=nil
            publishFailure(message)
            return
        }
        let failureEntry:[String:Any]=["event":"capture failed","reason":message,"time":Date().timeIntervalSince1970]
        if profile != nil {
            // These bounded writes use the headroom withheld from new originals.
            // The independent owner endpoint also reports failure if this volume is gone.
            try? appendJournal(journalData(failureEntry))
            try? manifest(status:"failed",reason:message,useFailureAllowance:true)
            try? synchronize()
            try? progress(status:"failed",reason:message,useFailureAllowance:true)
        } else {
            try? append(failureEntry,enforceLimit:false)
            try? progress(status:"finishing",reason:message)
            do {
                try manifest(status:"failed",reason:message)
                try synchronize()
                try progress(status:"failed",reason:message)
            } catch {
                // A failed final checkpoint leaves advisory progress at its last durable state.
            }
        }
        closed=true;try? handle?.close();handle=nil;lease=nil
        publishFailure(message)
    }

    private func publishFailure(_ message:String) {
        let frames=self.frames,bytes=self.bytes
        DispatchQueue.main.async {self.onFailure?(message,frames,bytes)}
    }

    private func enqueue(_ encoding:OriginalEncoding?=nil,start:(()->Void)?=nil,_ perform:@escaping()->Void) {
        queue.async {
            guard self.usesConcurrentEncoding,!self.closed else {perform();return}
            self.pendingWrites.append(.init(encoding:encoding,perform:perform))
            start?()
            self.drainReadyWrites()
        }
    }

    private func drainReadyWrites() {
        while let head=pendingWrites.first {
            if !closed,let encoding=head.encoding,encoding.result==nil {
                if !encoding.timeoutArmed {
                    encoding.timeoutArmed=true
                    queue.asyncAfter(deadline:encoding.deadline) { [weak self, weak encoding] in
                        guard let self,let encoding,!self.closed,
                              self.pendingWrites.first?.encoding === encoding,encoding.result==nil else {return}
                        self.abort(self.encodingTimeout())
                        self.drainReadyWrites()
                    }
                }
                return
            }
            pendingWrites.removeFirst()
            head.perform()
        }
    }

    private func encodingTimeout()->NSError {
        failure("The incident recording encoder did not finish its oldest original within five seconds")
    }

    private func startEncoding(_ image:CGImage,for encoding:OriginalEncoding) {
        guard let encoders,let profile else {return}
        let encode=encodeOriginal ?? Self.png
        encoders.addOperation { [weak self] in
            let result=Result {try autoreleasepool {
                let started=ProcessInfo.processInfo.systemUptime
                let data=try encode(image)
                guard (1...profile.maximumOriginalBytes).contains(data.count) else {
                    throw Self.pngFailure("Incident recording original PNG exceeds its encoded byte limit")
                }
                return EncodedPNG(data:data,duration:ProcessInfo.processInfo.systemUptime-started)
            }}
            let finished=DispatchTime.now()
            guard let self else {return}
            self.queue.async {
                guard !self.closed else {return}
                encoding.result=finished<=encoding.deadline ? result:.failure(self.encodingTimeout())
                self.drainReadyWrites()
            }
        }
    }

    func event(_ entry:[String:Any]) {
        enqueue {
            guard !self.closed else {return}
            do {try self.append(entry)}catch {self.abort(error)}
        }
    }
    func gap(first:Double,last:Double,count:Int) {
        enqueue {
            guard !self.closed else {return}
            do {
                self.omittedImages += count
                try self.append(["event":"image writing gap","reason":"Writer queue full",
                    "firstCaptureUptime":first,"lastCaptureUptime":last,"omittedImages":count,
                    "time":Date().timeIntervalSince1970])
                // A gap is already durable in events.jsonl. Rewriting the full
                // checkpoint here makes writer overload generate more overload.
                // Tiny periodic progress and full final/abort counts remain.
            } catch {self.abort(error)}
        }
    }
    func frame(_ image:CGImage,entry:[String:Any],assets:[Asset],completion:@escaping(Int,Int64)->Void) {
        let enqueued=ProcessInfo.processInfo.systemUptime
        let encoding=usesConcurrentEncoding ? OriginalEncoding():nil
        let legacyImage=encoding==nil ? image:nil
        let start:(()->Void)?
        if let encoding {start={self.startEncoding(image,for:encoding)}} else {start=nil}
        enqueue(encoding,start:start) {
            defer {self.releaseFrame()}
            autoreleasepool {
                guard !self.closed else {return}
                do {
                    let started=ProcessInfo.processInfo.systemUptime
                    var entry=entry
                    entry["writerQueueSeconds"]=started-enqueued
                    if let profile=self.profile {
                        guard self.frames<profile.maximumOriginals else {throw self.failure("Incident recording exceeded its original frame count limit")}
                        guard assets.isEmpty else {throw self.failure("Incident recording profile only supports analyzed originals")}
                        guard let result=encoding?.result else {throw self.failure("Incident recording original was not encoded")}
                        let original=try result.get()
                        entry["imageEncodeSeconds"]=original.duration
                        // Check event capacity before writing an image. Reserve the longest finite
                        // JSON numbers for the two timestamps known only after the image write.
                        var budget=entry
                        budget["imageCommittedAtUnix"] = -Double.greatestFiniteMagnitude
                        budget["imageWriteSeconds"] = -Double.greatestFiniteMagnitude
                        let metadataBytes=try self.journalData(budget).count
                        let data=original.data
                        // Persist source provenance before exposing the original. The intent
                        // also describes the surviving image if its journal append fails.
                        let intent:[String:Any]=["schemaVersion":1,"kind":"diagnosticOriginalIntent",
                            "recordingID":self.recordingID,"encodedBytes":data.count,"frame":entry]
                        let intentData=try JSONSerialization.data(withJSONObject:intent,options:.sortedKeys)
                        try self.checkSpace(data.count+metadataBytes+intentData.count)
                        try self.writeMetadata(intentData,path:"original-intent.json",checkReserve:false)
                        try self.write(data,path:entry["image"] as! String)
                        self.bytes += Int64(data.count)
                    } else {
                        for asset in assets {
                            switch asset {
                            case .png(let path,let image):try self.save(Self.png(image),path:path)
                            case .bytes(let path,let data):try self.save(data,path:path)
                            }
                        }
                        try self.save(Self.png(legacyImage!),path:entry["image"] as! String)
                    }
                    if entry["runId"] != nil && entry["sourceFrame"] != nil {
                        entry["imageCommittedAtUnix"]=Date().timeIntervalSince1970
                    }
                    entry["imageWriteSeconds"]=ProcessInfo.processInfo.systemUptime-started
                    if self.profile != nil {
                        // The image and its journal row were admitted together. A new
                        // capacity sample can refuse later originals, never this row.
                        try self.appendJournal(self.journalData(entry))
                    } else {try self.append(entry)}
                    self.frames += 1
                    if self.profile != nil {try self.checkSpace(1)}
                    if self.frames%25==0 {try self.progress(status:"recording",reason:nil)}
                    let frames=self.frames,bytes=self.bytes
                    DispatchQueue.main.async {completion(frames,bytes)}
                }catch {self.abort(error)}
            }
        }
    }
    private func complete(_ reason:String,status:String="complete") {
        guard !closed else {return}
        do {
            try append(["event":"capture ended","reason":reason,"time":Date().timeIntervalSince1970],enforceLimit:false)
            // Publish small final counters before the potentially large close
            // manifest. A slow/failed full write must not pretend close finished.
            try progress(status:"finishing",reason:reason)
            try manifest(status:status,reason:reason);try synchronize()
            try progress(status:status,reason:reason)
            try handle?.close();handle=nil;closed=true;lease=nil
            if status=="complete" {onClosed?(folder)}
        }catch {abort(error)}
    }
    func finish(reason:String,status:String="complete",completion:@escaping()->Void) {
        enqueue {self.complete(reason,status:status);DispatchQueue.main.async {completion()}}
    }
    func finishSynchronously(reason:String,status:String) {queue.sync {complete(reason,status:status)}}
}

@MainActor extension DiagnosticArchiveStorage {
    static let shared=DiagnosticArchiveStorage(roots:[
        FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("Physical Go/Move Evidence"),
        CaptureFolders.diagnostics])
}
