import Foundation
import Darwin

/// Advisory locks also protect writers in another app process. A crashed writer
/// releases its lease automatically, so its incomplete archive can rotate later.
final class DiagnosticArchiveLock {
    private let descriptor:Int32
    init(_ file:URL)throws {
        let opened=Darwin.open(file.path,O_CREAT|O_RDWR|O_NOFOLLOW,0o600)
        guard opened>=0 else {throw CocoaError(.fileWriteUnknown)}
        guard flock(opened,LOCK_EX|LOCK_NB)==0 else {
            Darwin.close(opened)
            throw NSError(domain:"PhysicalGo.Diagnostics",code:1,userInfo:[NSLocalizedDescriptionKey:"Diagnostic storage is busy. The current capture is protected."])
        }
        descriptor=opened
    }
    deinit {flock(descriptor,LOCK_UN);Darwin.close(descriptor)}
}

/// One budget for automatic evidence and continuous diagnostic camera captures.
/// Only recognized archive directories are eligible; recordings and photo labels
/// live elsewhere. KEEP files pin important captures without changing their data.
// Mutable configuration/counts are lock-protected; filesystem allocation is serialized.
final class DiagnosticArchiveStorage:@unchecked Sendable {
    nonisolated static let defaultLimit:Int64=20_000_000_000
    nonisolated static let metadataAllowance:Int64=1_000_000
    let roots:[URL]
    private var configuredLimit:Int64
    private let configurationLock=NSLock()
    var limit:Int64 {configurationLock.lock();defer {configurationLock.unlock()};return configuredLimit}
    /// A change affects future allocations only. Existing writer reservations
    /// still block new allocation when their allowance exceeds a smaller cap.
    func setLimit(_ value:Int64) {
        guard value>Self.metadataAllowance else {return}
        configurationLock.lock();configuredLimit=value;configurationLock.unlock()
    }
    private let allocationLock=NSLock()
    private var rotations=0
    var rotatedCount:Int {allocationLock.lock();defer {allocationLock.unlock()};return rotations}
    init(roots:[URL],limit:Int64=defaultLimit) {self.roots=roots;self.configuredLimit=limit}
    struct ClearResult:Sendable {
        var removed=0,kept=0,active=0,unrecognized=0
        var failures=[String]()
        var message:String {
            var text="Deleted \(removed) diagnostic camera archive(s)."
            if kept>0 {text+=" Preserved \(kept) kept capture(s)."}
            if active>0 {text+=" Preserved \(active) active capture(s)."}
            if unrecognized>0 {text+=" Left \(unrecognized) unrecognized item(s) untouched."}
            if !failures.isEmpty {text+=" Could not delete \(failures.count) item(s): "+failures.joined(separator:"; ")}
            return text
        }
    }
    /// Explicit user cleanup uses the same interprocess locks as rotation. Run
    /// off the UI thread; never follow directory links or remove a live writer.
    nonisolated static func clearInactive(roots:[URL])throws->ClearResult {
        guard let first=roots.first else {return ClearResult()}
        let fm=FileManager.default
        if (try? first.resourceValues(forKeys:[.isSymbolicLinkKey]).isSymbolicLink)==true {
            throw NSError(domain:"PhysicalGo.Diagnostics",code:4,userInfo:[NSLocalizedDescriptionKey:"Diagnostic archive folder is a symbolic link; no data was deleted."])
        }
        try fm.createDirectory(at:first,withIntermediateDirectories:true)
        let lock=try DiagnosticArchiveLock(first.appendingPathComponent(".rotation.lock"))
        defer {withExtendedLifetime(lock) {}}
        var result=ClearResult()
        for root in Set(roots) where fm.fileExists(atPath:root.path) {
            guard try root.resourceValues(forKeys:[.isSymbolicLinkKey]).isSymbolicLink != true else {
                result.unrecognized+=1;continue
            }
            for item in try fm.contentsOfDirectory(at:root,includingPropertiesForKeys:nil) {
                if item.lastPathComponent==".rotation.lock" {continue}
                do {
                    let info=try item.resourceValues(forKeys:[.isDirectoryKey,.isSymbolicLinkKey])
                    let manifestURL=item.appendingPathComponent("session.json")
                    guard info.isDirectory==true,info.isSymbolicLink != true,item.lastPathComponent.hasPrefix("Diagnostic "),
                          (try? manifestURL.resourceValues(forKeys:[.isSymbolicLinkKey]).isSymbolicLink) != true,
                          let data=try? Data(contentsOf:manifestURL),
                          let manifest=(try? JSONSerialization.jsonObject(with:data)) as? [String:Any],
                          manifest["schemaVersion"] as? Int==1,let date=manifest["startedAt"] as? Double,date.isFinite else {
                        result.unrecognized+=1;continue
                    }
                    if fm.fileExists(atPath:item.appendingPathComponent("KEEP").path) {result.kept+=1;continue}
                    let leaseFile=item.appendingPathComponent(".writer.lock")
                    let legacyRecording = !fm.fileExists(atPath:leaseFile.path) && manifest["status"] as? String=="recording" && Date().timeIntervalSince1970-(manifest["updatedAt"] as? Double ?? date)<120
                    guard !legacyRecording,let lease=try? DiagnosticArchiveLock(leaseFile) else {result.active+=1;continue}
                    defer {withExtendedLifetime(lease) {}}
                    try fm.removeItem(at:item)
                    result.removed+=1
                } catch {result.failures.append("\(item.lastPathComponent): \(error.localizedDescription)")}
            }
        }
        return result
    }
    private struct Archive {
        let url:URL,bytes:Int64,date:Double
        let lease:DiagnosticArchiveLock?
        let removable:Bool
    }
    private func bytes(at url:URL)throws->Int64 {
        let info=try url.resourceValues(forKeys:[.isSymbolicLinkKey,.isDirectoryKey,.fileSizeKey])
        if info.isSymbolicLink==true {return Int64(info.fileSize ?? 0)}
        if info.isDirectory != true {return Int64(info.fileSize ?? 0)}
        return try FileManager.default.contentsOfDirectory(at:url,includingPropertiesForKeys:nil).reduce(0){try $0+bytes(at:$1)}
    }
    /// Keep this lock through writer creation: its manifest reserves its maximum
    /// size before a second process can start a competing capture.
    func allocate<T>(payload:Int64,minimumPayload:Int64?=nil,allocationObserved:((Int64)->Void)?=nil,create:(Int64,Int)->T)throws->T {
        allocationLock.lock();defer {allocationLock.unlock()}
        let limit=self.limit
        allocationObserved?(limit)
        var required=payload+Self.metadataAllowance
        guard payload>0,required<=limit else {
            throw NSError(domain:"PhysicalGo.Diagnostics",code:2,userInfo:[NSLocalizedDescriptionKey:"Diagnostic storage allowance is too small for this capture."])
        }
        let fm=FileManager.default
        try fm.createDirectory(at:roots[0],withIntermediateDirectories:true)
        let lock=try DiagnosticArchiveLock(roots[0].appendingPathComponent(".rotation.lock"))
        defer {withExtendedLifetime(lock) {}}
        var archives=[Archive](),used:Int64=0
        for root in roots where fm.fileExists(atPath:root.path) {
            for item in try fm.contentsOfDirectory(at:root,includingPropertiesForKeys:[.isDirectoryKey,.isSymbolicLinkKey]) {
                let info=try item.resourceValues(forKeys:[.isDirectoryKey,.isSymbolicLinkKey])
                let actual=try bytes(at:item)
                guard info.isDirectory==true,info.isSymbolicLink != true,item.lastPathComponent.hasPrefix("Diagnostic "),
                      let data=try? Data(contentsOf:item.appendingPathComponent("session.json")),
                      let manifest=(try? JSONSerialization.jsonObject(with:data)) as? [String:Any],
                      manifest["schemaVersion"] as? Int==1,let date=manifest["startedAt"] as? Double,date.isFinite else {used+=actual;continue}
                let leaseFile=item.appendingPathComponent(".writer.lock")
                let legacyRecording = !fm.fileExists(atPath:leaseFile.path) && manifest["status"] as? String=="recording" && Date().timeIntervalSince1970-(manifest["updatedAt"] as? Double ?? date)<120
                let lease=legacyRecording ? nil:try? DiagnosticArchiveLock(leaseFile)
                let pinned=fm.fileExists(atPath:item.appendingPathComponent("KEEP").path)
                let allocation=min(limit,max(0,manifest["byteLimit"] as? Int64 ?? actual))
                let reserved=lease==nil ? max(actual,allocation+Self.metadataAllowance):actual
                used+=reserved
                archives.append(.init(url:item,bytes:reserved,date:date,lease:lease,removable:lease != nil && !pinned))
            }
        }
        let eligible=archives.filter(\.removable).sorted{$0.date==$1.date ? $0.url.path<$1.url.path:$0.date<$1.date}
        let protectedBytes=used-eligible.reduce(0,{$0+$1.bytes})
        var granted=payload
        // Continuous capture uses the available remainder up to its selected
        // maximum; Finder metadata or another writer must not defeat the shared
        // request. Automatic clips still require their entire reserved budget.
        if let minimumPayload {
            granted=min(payload,max(0,limit-protectedBytes-Self.metadataAllowance))
            if granted<minimumPayload {granted=payload}
            required=granted+Self.metadataAllowance
        }
        // Do not delete any evidence if protected data makes this request impossible.
        guard protectedBytes+required<=limit else {
            throw NSError(domain:"PhysicalGo.Diagnostics",code:3,userInfo:[NSLocalizedDescriptionKey:"Diagnostic storage is occupied by active captures, kept evidence or unrecognized files. Close a capture or check the archive folders to make room."])
        }
        var removed=0
        for archive in eligible where used+required>limit {
            try fm.removeItem(at:archive.url);used-=archive.bytes;removed+=1
        }
        rotations+=removed
        return create(granted,removed)
    }
}


/// Disk capacity and software allowance are different quantities. Important-use
/// capacity can include OS-reclaimable space and is never added to immediate free
/// bytes or treated as a promise that an atomic write will succeed.
struct DiagnosticStorageCapacity:Sendable {
    let immediateBytes:Int64?
    let importantBytes:Int64?
    let checkedAt:Double
    static func read(_ url:URL,includeImportant:Bool=true)throws->Self {
        var existing=url
        while !FileManager.default.fileExists(atPath:existing.path) && existing.path != "/" {
            existing.deleteLastPathComponent()
        }
        let attributes=try FileManager.default.attributesOfFileSystem(forPath:existing.path)
        let immediate=(attributes[.systemFreeSize] as? NSNumber)?.int64Value
        let important=includeImportant ? (try? existing.resourceValues(forKeys:[.volumeAvailableCapacityForImportantUsageKey]))?.volumeAvailableCapacityForImportantUsage:nil
        return .init(immediateBytes:immediate,importantBytes:important,checkedAt:Date().timeIntervalSince1970)
    }
    var evidence:[String:Any] {
        var result:[String:Any]=["checkedAtUnix":checkedAt,"policy":"immediate_free_reserve_v1","importantCapacityIsAdvisory":true]
        if let immediateBytes {result["immediateFreeBytes"]=immediateBytes}
        if let importantBytes {result["importantUsageAvailableBytes"]=importantBytes}
        return result
    }
    func requireImmediateSpace(amount:Int64,reserve:Int64)throws {
        if let immediateBytes,immediateBytes<reserve || amount>immediateBytes-reserve {
            throw NSError(domain:"PhysicalGo.Diagnostics",code:5,userInfo:[NSLocalizedDescriptionKey:
                "immediate free disk space is below the \(DiagnosticRecordingLimits.format(reserve)) reserve (\(DiagnosticRecordingLimits.format(immediateBytes)) free). The OS reclaimable-space estimate is advisory"])
        }
    }
}

enum DiagnosticRecordingLimits {
    static let recordingGB=[1,5,10,20,50,100,200]
    static let archiveGB=[20,50,100,200,500]
    static func format(_ bytes:Int64)->String {ByteCountFormatter.string(fromByteCount:bytes,countStyle:.decimal)}
}
