import Foundation

@main struct CaptureArchiveStatusTests {
    static func main() async throws {
        let fm=FileManager.default
        let root=fm.temporaryDirectory.appendingPathComponent("capture-archive-test-\(UUID().uuidString)",isDirectory:true)
        try fm.createDirectory(at:root,withIntermediateDirectories:false)
        defer {try? fm.removeItem(at:root)}

        let capture=root.appendingPathComponent("Finished capture",isDirectory:true)
        try fm.createDirectory(at:capture,withIntermediateDirectories:false)
        let receipt=capture.appendingPathComponent("session.json")
        try Data(#"{"status":"complete"}"#.utf8).write(to:receipt)
        let inbox=CaptureArchiveInbox(directory:root.appendingPathComponent("Physical Go Storage",isDirectory:true))
        let initial=CaptureArchiveSnapshot.read(captures:capture,inbox:inbox)
        precondition(initial.report==nil && !initial.reportUnreadable)
        let initialUnread=try inbox.unreadCount()
        precondition(initialUnread==0)
        precondition(!fm.fileExists(atPath:inbox.directory.path),"The initial status probe must be read-only")

        try await checkTickets(inbox:inbox,capture:capture,receipt:receipt)
        try checkStatus(inbox:inbox,capture:capture)
        try checkDriveIdentity(root:root)
        print("PASS: concurrent durable closure tickets, transfer status bounds, and ready, missing and wrong drive checks")
    }

    private static func checkTickets(inbox: CaptureArchiveInbox, capture: URL, receipt: URL) async throws {
        let date=Date(timeIntervalSince1970:0)
        let kinds:[CaptureArchiveInbox.Kind]=[.capture,.incident,.capture,.incident]
        try await withThrowingTaskGroup(of:Void.self) {group in
            for kind in kinds {
                group.addTask {try inbox.enqueue(kind,folder:capture,now:date)}
            }
            try await group.waitForAll()
        }
        let tickets=try FileManager.default.contentsOfDirectory(at:inbox.inbox,includingPropertiesForKeys:nil)
        precondition(tickets.count==kinds.count && tickets.allSatisfy {$0.pathExtension=="json"})
        let unread=try inbox.unreadCount()
        precondition(unread==kinds.count)
        var writtenKinds=[String:Int]()
        for ticket in tickets {
            let data=try Data(contentsOf:ticket)
            let fields=try JSONSerialization.jsonObject(with:data) as? [String:Any]
            let id=ticket.deletingPathExtension().lastPathComponent
            precondition(UUID(uuidString:id) != nil && fields?["id"] as? String==id)
            precondition(fields?["closed"] as? Bool==true)
            precondition(fields?["date"] as? String=="1970-01-01T00:00:00Z")
            precondition(fields?["original"] as? String==capture.path)
            precondition(fields?["receipt"] as? String==receipt.path)
            let kind=fields?["kind"] as? String ?? ""
            writtenKinds[kind,default:0] += 1
        }
        precondition(writtenKinds==["capture":2,"incident":2])
        for (index,folder) in ["pending","reviews"].enumerated() {
            let destination=inbox.directory.appendingPathComponent(folder)
            try FileManager.default.createDirectory(at:destination,withIntermediateDirectories:false)
            try Data("{}".utf8).write(to:destination.appendingPathComponent(tickets[index].lastPathComponent))
        }
        try Data().write(to:inbox.inbox.appendingPathComponent(".writing.partial"))
        let remaining=try inbox.unreadCount()
        precondition(remaining==2,"Ignore partial tickets and tickets the archive tool has already read")
    }

    private static func checkStatus(inbox: CaptureArchiveInbox, capture: URL) throws {
        let status=Data(#"{"pending_bytes":42,"oldest":"a","last_verified":"b","failures":["c"]}"#.utf8)
        try status.write(to:inbox.status,options:.atomic)
        let report=CaptureArchiveSnapshot.read(captures:capture,inbox:inbox).report
        precondition(report?.pendingBytes==42 && report?.oldest=="a" && report?.lastVerified=="b" && report?.failures==["c"])
        for invalid in [Data(#"{"pending_bytes":-1,"failures":[]}"#.utf8),Data(repeating:32,count:65_537)] {
            try invalid.write(to:inbox.status,options:.atomic)
            let snapshot=CaptureArchiveSnapshot.read(captures:capture,inbox:inbox)
            precondition(snapshot.report==nil && snapshot.reportUnreadable)
        }
    }

    private static func checkDriveIdentity(root: URL) throws {
        let info=try root.resourceValues(forKeys:[.volumeURLKey,.volumeUUIDStringKey])
        guard let mount=info.volume,let raw=info.volumeUUIDString,let expected=UUID(uuidString:raw) else {
            preconditionFailure("The temporary directory needs a volume with a UUID")
        }
        precondition(CaptureArchiveSnapshot.driveStatus(at:mount,expectedUUID:expected) == .ready)
        precondition(CaptureArchiveSnapshot.driveStatus(at:mount,expectedUUID:UUID()) == .wrong)
        precondition(CaptureArchiveSnapshot.driveStatus(at:root,expectedUUID:expected) == .missing)
        precondition(CaptureArchiveSnapshot.driveStatus(at:root.appendingPathComponent("absent"),expectedUUID:expected) == .missing)
        let alias=root.appendingPathComponent("volume link")
        try FileManager.default.createSymbolicLink(at:alias,withDestinationURL:mount)
        precondition(CaptureArchiveSnapshot.driveStatus(at:alias,expectedUUID:expected) == .wrong)
    }
}
