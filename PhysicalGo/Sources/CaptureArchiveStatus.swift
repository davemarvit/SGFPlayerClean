import AppKit
import Darwin
import SwiftUI

struct CaptureArchiveInbox: Sendable {
    enum Kind: String, Encodable, Sendable { case capture, incident }

    private struct Ticket: Encodable {
        let id: String
        let kind: Kind
        let original: String
        let date: String
        let closed = true
        let receipt: String
    }

    let directory: URL
    var inbox: URL {directory.appendingPathComponent("inbox",isDirectory:true)}
    var status: URL {directory.appendingPathComponent("status.json")}

    func unreadCount() throws -> Int {
        let fm=FileManager.default
        let tickets: [URL]
        do {
            let values=try inbox.resourceValues(forKeys:[.isDirectoryKey,.isSymbolicLinkKey])
            guard values.isDirectory==true,values.isSymbolicLink==false else {
                throw CocoaError(.fileReadCorruptFile)
            }
            tickets=try fm.contentsOfDirectory(at:inbox,includingPropertiesForKeys:[.isRegularFileKey],
                                               options:.skipsHiddenFiles)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            return 0
        }
        let pending=directory.appendingPathComponent("pending",isDirectory:true)
        let reviews=directory.appendingPathComponent("reviews",isDirectory:true)
        return tickets.count { ticket in
            let name=ticket.lastPathComponent
            return ticket.pathExtension=="json"
                && (try? ticket.resourceValues(forKeys:[.isRegularFileKey]))?.isRegularFile==true
                && !fm.fileExists(atPath:pending.appendingPathComponent(name).path)
                && !fm.fileExists(atPath:reviews.appendingPathComponent(name).path)
        }
    }

    // Call only from the recorder's close queue, after all recording writers finish.
    func enqueue(_ kind: Kind, folder: URL, now: Date = Date()) throws {
        let id=UUID().uuidString.lowercased()
        let ticket=Ticket(id:id,kind:kind,original:folder.path,date:ISO8601DateFormatter().string(from:now),
                          receipt:folder.appendingPathComponent("session.json").path)
        for path in [directory,inbox] {
            do {
                try FileManager.default.createDirectory(at:path,withIntermediateDirectories:false,
                                                        attributes:[.posixPermissions:0o700])
            } catch let error as CocoaError where error.code == .fileWriteFileExists {}
            let values=try path.resourceValues(forKeys:[.isDirectoryKey,.isSymbolicLinkKey])
            guard values.isDirectory==true,values.isSymbolicLink==false else {throw CocoaError(.fileWriteInvalidFileName)}
        }

        let partial=inbox.appendingPathComponent(".\(id).partial")
        let published=inbox.appendingPathComponent("\(id).json")
        try JSONEncoder().encode(ticket).write(to:partial,options:.withoutOverwriting)
        defer {try? FileManager.default.removeItem(at:partial)}
        let file=try FileHandle(forWritingTo:partial)
        defer {try? file.close()}
        try file.synchronize()
        try FileManager.default.moveItem(at:partial,to:published)
        // Commit the ticket and its parents on the first close after setup.
        for path in [inbox,directory,directory.deletingLastPathComponent()] {
            let fd=Darwin.open(path.path,O_RDONLY|O_DIRECTORY|O_CLOEXEC)
            guard fd >= 0 else {throw POSIXError(POSIXErrorCode(rawValue:errno) ?? .EIO)}
            defer {Darwin.close(fd)}
            guard fsync(fd)==0 else {throw POSIXError(POSIXErrorCode(rawValue:errno) ?? .EIO)}
        }
    }
}

struct CaptureArchiveSnapshot: Equatable, Sendable {
    enum Drive: Equatable, Sendable {case ready, missing, wrong}
    struct TransferReport: Decodable, Equatable, Sendable {
        let pendingBytes: Int64
        let oldest: String?
        let lastVerified: String?
        let failures: [String]
        enum CodingKeys: String, CodingKey {
            case pendingBytes="pending_bytes", oldest, lastVerified="last_verified", failures
        }
    }

    static let spaceWarning: Int64=100_000_000_000
    static let mount=URL(fileURLWithPath:"/Volumes/T9",isDirectory:true)
    static let expectedUUID=UUID(uuidString:"77F3A7FC-474F-355F-AEBB-B6517A0681D2")!
    var drive: Drive
    var availableBytes: Int64?
    var report: TransferReport?
    var reportUnreadable=false

    static func driveStatus(at mount: URL, expectedUUID: UUID) -> Drive {
        // Construct a fresh URL on each probe to avoid a cached volume UUID after remount.
        let root=URL(fileURLWithPath:mount.path,isDirectory:true)
        let values=try? root.resourceValues(forKeys:[.isSymbolicLinkKey,.volumeURLKey,.volumeUUIDStringKey])
        if values?.isSymbolicLink==true {return .wrong}
        guard values?.volume?.standardizedFileURL.path==root.path else {return .missing}
        return values?.volumeUUIDString.flatMap(UUID.init(uuidString:))==expectedUUID ? .ready : .wrong
    }

    static func read(captures: URL, inbox: CaptureArchiveInbox) -> Self {
        let drive=driveStatus(at:mount,expectedUUID:expectedUUID)
        let bytes=(try? DiagnosticStorageCapacity.read(captures,includeImportant:false))?.immediateBytes
        var snapshot=Self(drive:drive,availableBytes:bytes)
        do {
            let file=inbox.status
            let info=try file.resourceValues(forKeys:[.isRegularFileKey,.isSymbolicLinkKey])
            guard info.isRegularFile==true,info.isSymbolicLink==false else {throw CocoaError(.fileReadCorruptFile)}
            let handle=try FileHandle(forReadingFrom:file)
            defer {try? handle.close()}
            let maxBytes=65_536
            guard let data=try handle.read(upToCount:maxBytes+1),data.count<=maxBytes else {
                throw CocoaError(.fileReadCorruptFile)
            }
            let report=try JSONDecoder().decode(TransferReport.self,from:data)
            guard report.pendingBytes>=0 else {throw CocoaError(.fileReadCorruptFile)}
            snapshot.report=report
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            // The archive tool has not published its first status.
        } catch {
            snapshot.reportUnreadable=true
        }
        return snapshot
    }
}

@MainActor final class CaptureArchiveMonitor: ObservableObject {
    enum Warning: Hashable {case space, driveMissing, wrongDrive, ticket, transfer}

    @Published private(set) var snapshot: CaptureArchiveSnapshot?
    @Published private(set) var unreadTickets: Int?
    @Published private(set) var ticketFailure: String?
    @Published private(set) var dismissed=Set<Warning>()
    private let captures: URL
    private let inbox: CaptureArchiveInbox
    private var refreshing=false
    private var refreshAgain=false
    private var refreshUnread=false

    init(captures: URL) {
        self.captures=captures
        inbox=CaptureArchiveInbox(directory:FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0]
            .appendingPathComponent("Physical Go Storage",isDirectory:true))
    }

    var warnings: Set<Warning> {
        var warnings=Set<Warning>()
        if let snapshot {
            if snapshot.availableBytes.map({$0<CaptureArchiveSnapshot.spaceWarning}) ?? false {warnings.insert(.space)}
            if snapshot.drive == .missing {warnings.insert(.driveMissing)}
            if snapshot.drive == .wrong {warnings.insert(.wrongDrive)}
            if snapshot.reportUnreadable || snapshot.report?.failures.isEmpty==false {warnings.insert(.transfer)}
        }
        if ticketFailure != nil {warnings.insert(.ticket)}
        return warnings
    }

    func dismissWarning() {dismissed.formUnion(warnings)}

    nonisolated func recordClosed(_ kind: CaptureArchiveInbox.Kind, folder: URL) {
        let failure: String?
        do {try inbox.enqueue(kind,folder:folder);failure=nil}
        catch {
            let message="Could not queue \(folder.path). \(error.localizedDescription)"
            failure=message
            NSLog("%@",message)
        }
        Task { @MainActor in
            if let failure,self.ticketFailure != failure {
                self.ticketFailure=failure
                self.dismissed.remove(.ticket)
            }
            self.refresh()
        }
    }

    func refresh(includeUnread: Bool = false) {
        guard !refreshing else {
            refreshAgain=true
            refreshUnread = refreshUnread || includeUnread
            return
        }
        refreshing=true
        let captures=self.captures,inbox=self.inbox
        Task {
            let (latest,unread)=await Task.detached(priority:.utility) {
                let snapshot=CaptureArchiveSnapshot.read(captures:captures,inbox:inbox)
                return (snapshot,includeUnread ? try? inbox.unreadCount() : nil)
            }.value
            if snapshot != latest {
                if snapshot?.report?.failures != latest.report?.failures {dismissed.remove(.transfer)}
                snapshot=latest
                dismissed.formIntersection(warnings)
            }
            if includeUnread,unreadTickets != unread {unreadTickets=unread}
            refreshing=false
            if refreshAgain {
                let includeUnread=refreshUnread
                refreshAgain=false
                refreshUnread=false
                refresh(includeUnread:includeUnread)
            }
        }
    }
}

struct CaptureArchiveWarning: View {
    @ObservedObject var monitor: CaptureArchiveMonitor
    @Binding var showsStatus: Bool

    var body: some View {
        let warnings=monitor.warnings.subtracting(monitor.dismissed)
        if !warnings.isEmpty {
            HStack {
                Label(title(warnings),systemImage:"exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                Button("Storage details") {showsStatus=true}
                Spacer()
                Button("Dismiss storage warning",systemImage:"xmark") {monitor.dismissWarning()}
                    .labelStyle(.iconOnly)
            }
            .padding(.horizontal,16)
            .padding(.vertical,5)
            .background(.bar)
        }
    }

    private func title(_ warnings: Set<CaptureArchiveMonitor.Warning>) -> String {
        var messages=[String]()
        if warnings.contains(.space),let bytes=monitor.snapshot?.availableBytes {
            messages.append("Low recording space (\(decimalGB(bytes)) free)")
        }
        if warnings.contains(.wrongDrive) {messages.append("Incorrect drive at /Volumes/T9")}
        if warnings.contains(.driveMissing) {messages.append("Connect the T9 archive drive")}
        if warnings.contains(.ticket) {messages.append("Recording queue failed")}
        if warnings.contains(.transfer) {messages.append("Archive transfer issue")}
        return messages.joined(separator:" · ")
    }
}

struct CaptureArchiveDetails: View {
    @ObservedObject var monitor: CaptureArchiveMonitor

    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:10) {
                Text("Recording storage").font(.headline)
                if let snapshot=monitor.snapshot {
                    if let bytes=snapshot.availableBytes {
                        Text("\(decimalGB(bytes)) free on the recording disk")
                        if bytes<CaptureArchiveSnapshot.spaceWarning {
                            Text("Review completed archives before starting storage-heavy work. The warning threshold is 100 GB.")
                        }
                    }
                    switch snapshot.drive {
                    case .ready: Text("T9 is mounted at /Volumes/T9")
                    case .missing: Text("Connect the T9 archive drive at /Volumes/T9, then refresh.")
                    case .wrong:
                        Text("Mount the T9 archive drive at /Volumes/T9. Expected volume UUID \(CaptureArchiveSnapshot.expectedUUID.uuidString).")
                    }
                    if let report=snapshot.report {
                        LabeledContent("Pending at last archive check",value:decimalGB(report.pendingBytes))
                        LabeledContent("Oldest pending",value:report.oldest.flatMap {$0.isEmpty ? nil:$0} ?? "—")
                        LabeledContent("Last verified transfer",value:report.lastVerified.flatMap {$0.isEmpty ? nil:$0} ?? "—")
                        ForEach(Array(report.failures.enumerated()),id:\.offset) { _,message in Text(message) }
                    } else if snapshot.reportUnreadable {
                        Text("Could not read the archive status file in ~/Library/Application Support/Physical Go Storage.")
                    } else {
                        Text("The archive tool has yet to publish a transfer report.")
                    }
                } else {
                    Text("Checking recording storage…")
                }
                if let failure=monitor.ticketFailure {Text(failure)}
                LabeledContent("Unread closure tickets",value:monitor.unreadTickets.map(String.init) ?? "—")
                Button("Refresh status") {monitor.refresh(includeUnread:true)}
            }
            .frame(maxWidth:.infinity,alignment:.leading)
            .padding()
        }
        .frame(width:385,height:265)
        .task {monitor.refresh(includeUnread:true)}
    }
}

private func decimalGB(_ bytes: Int64) -> String {
    (Double(bytes)/1_000_000_000).formatted(.number.precision(.fractionLength(1)))+" GB"
}
