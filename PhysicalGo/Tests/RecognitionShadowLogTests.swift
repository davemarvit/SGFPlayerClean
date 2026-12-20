import Foundation
import os

@main
struct RecognitionShadowLogTests {
    private struct Row: Decodable {
        let event: String
        let fields: [String: String]
        let metrics: [String: Double]
        let uptimeSeconds: Double
        let sequence: UInt64
        let dropped: UInt64
        let writeFailures: UInt64
        let runID: String
    }

    static func main() throws {
        let files = FileManager.default
        let requestedRoot = ProcessInfo.processInfo.environment["PHYSICAL_GO_SHADOW_TEST_ROOT"]
        let scratch = requestedRoot.map { URL(fileURLWithPath: $0) } ?? files.temporaryDirectory
        guard let canonical = realpath(scratch.path,nil) else { throw CocoaError(.fileNoSuchFile) }
        defer { free(canonical) }
        let root = URL(fileURLWithPath:String(cString:canonical)).appendingPathComponent("shadow-log-tests-\(UUID())")
        try files.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? files.removeItem(at: root) }

        var checks = 0
        func check(_ condition: Bool, _ message: String) {
            checks += 1
            precondition(condition, message)
        }
        func directory(_ name: String) throws -> URL {
            let path = root.appendingPathComponent(name)
            try files.createDirectory(at: path, withIntermediateDirectories: false)
            return path
        }
        func rows(_ folder: URL) throws -> [Row] {
            let data = try String(contentsOf: folder.appendingPathComponent("shadow.jsonl"), encoding: .utf8)
            check(data.last == "\n", "Incomplete JSONL line")
            return try data.split(separator: "\n").map { try JSONDecoder().decode(Row.self, from: Data($0.utf8)) }
        }
        func makeLog(_ path: URL, _ writer: DispatchQueue) throws -> RecognitionShadowLog {
            guard let log = RecognitionShadowLog.testing(directory: path.path, writer: writer) else {
                throw CocoaError(.fileWriteUnknown)
            }
            return log
        }
        func data(_ name: String, in folder: URL) throws -> Data {
            try Data(contentsOf: folder.appendingPathComponent(name))
        }

        let arg = "-PhysicalGoRecognitionShadowDirectory"
        let env = "PHYSICAL_GO_RECOGNITION_SHADOW_DIRECTORY"
        let parse = RecognitionShadowLog.configuredPathForTesting
        check(parse(["physical-go"], [:]) == nil, "Unset option enabled logging")
        check(parse(["physical-go"], [env: "/launch/run-a"]) == "/launch/run-a", "Environment path ignored")
        check(parse(["physical-go", arg, "/launch/run-b"], [env: "/launch/run-a"]) == "/launch/run-b",
              "Explicit path did not take precedence")
        for bad in ["", "/", ".", "relative", "/a/../b", "/a/./b", "/a\u{0}b"] {
            check(parse(["physical-go"], [env: bad]) == nil, "Malformed environment path accepted")
        }
        check(parse(["physical-go", arg], [env: "/launch/run-a"]) == nil, "Missing argument used environment fallback")
        check(parse(["physical-go", arg, "/a", arg, "/b"], [:]) == nil, "Ambiguous duplicate arguments accepted")

        let writer = DispatchQueue(label: "PhysicalGo.RecognitionShadowLogTests", qos: .utility)
        let launch = try directory("valid")
        let marker = launch.appendingPathComponent("launch-marker")
        try Data("off-board synthetic run".utf8).write(to: marker)
        let log = try makeLog(launch, writer)
        let start = try rows(launch)
        check(start.count == 1 && start[0].event == "start" && start[0].sequence == 1, "Start is missing or late")
        check(start[0].fields["pid"] == String(getpid()) && start[0].metrics["unixSeconds"] != nil,
              "Start cannot be joined to the launcher")
        check(UUID(uuidString: start[0].runID) != nil && start[0].uptimeSeconds > 0, "Run identity missing")
        check(try data("launch-marker", in: launch) == Data("off-board synthetic run".utf8), "Launch marker changed")
        check(RecognitionShadowLog.testing(directory: launch.path, writer: writer) == nil, "Reused an existing run")
        check(try rows(launch).count == 1, "Second writer modified the start line")

        check(!log.record("", fields: [:], metrics: [:]), "Empty event was accepted")
        check(!log.record("invalid", fields: ["large": String(repeating: "a", count: 4097)]),
              "Oversized field was accepted")
        check(!log.record("invalid", metrics: ["bad": .infinity]), "Non-finite metric was accepted")
        check(!log.preserve([:], baseline: [], current: [], width: 0, height: 1), "Empty plane accepted")
        check(!log.preserve([:], baseline: [], current: [], width: Int.max, height: 2), "Overflowing dimensions accepted")
        check(!log.preserve([:], baseline: [0], current: [], width: 1, height: 1), "Mismatched plane accepted")
        check(log.record("paired", fields: ["frameID": "1"], metrics: ["capturedAt": 1.5]), "Valid event rejected")
        writer.sync {}
        let result = try rows(launch)
        check(result.count == 2 && result[1].event == "paired" && result[1].sequence == 2, "Valid event missing")
        check(result[1].dropped == 6 && result[1].writeFailures == 0, "Validation losses miscounted")
        check(result[1].fields["frameID"] == "1" && result[1].metrics["capturedAt"] == 1.5, "Event data changed")
        check(result[1].runID == start[0].runID && result[1].uptimeSeconds >= start[0].uptimeSeconds,
              "Event appears to belong to a different run")

        let absent = launch.appendingPathComponent("absent")
        check(RecognitionShadowLog.testing(directory: absent.path, writer: writer) == nil && !files.fileExists(atPath: absent.path),
              "Missing run directory was created")
        let alias = root.appendingPathComponent("alias")
        try files.createSymbolicLink(at: alias, withDestinationURL: launch)
        check(RecognitionShadowLog.testing(directory: alias.path, writer: writer) == nil, "Run directory symlink accepted")
        let nested = launch.appendingPathComponent("inside")
        try files.createDirectory(at: nested, withIntermediateDirectories: false)
        check(RecognitionShadowLog.testing(directory: alias.appendingPathComponent("inside").path, writer: writer) == nil,
              "Ancestor symlink accepted")
        check(!files.fileExists(atPath: nested.appendingPathComponent("shadow.jsonl").path), "Wrote through an alias")

        let occupied = try directory("prior-log")
        let occupiedLog = occupied.appendingPathComponent("shadow.jsonl")
        try files.createSymbolicLink(at: occupiedLog, withDestinationURL: marker)
        check(RecognitionShadowLog.testing(directory: occupied.path, writer: writer) == nil, "Log symlink accepted")
        check(try data("launch-marker", in: launch) == Data("off-board synthetic run".utf8), "Prior symlink target changed")
        let priorMismatch = try directory("prior-mismatch")
        try files.createDirectory(at: priorMismatch.appendingPathComponent("first-discrepancy"), withIntermediateDirectories: false)
        check(RecognitionShadowLog.testing(directory: priorMismatch.path, writer: writer) == nil, "Prior discrepancy accepted")
        if requestedRoot != nil, root.path.hasPrefix("/Volumes/") {
            let external = try directory("external-refusal")
            check(RecognitionShadowLog.testing(directory: external.path, writer: writer, requireInternalDataVolume: true) == nil,
                  "Production admission accepted the external volume")
            check(!files.fileExists(atPath: external.appendingPathComponent("shadow.jsonl").path), "External refusal wrote a log")
        }

        let backlog = try directory("backlog")
        guard let bounded = RecognitionShadowLog.testing(directory: backlog.path, writer: writer, capacity: 2) else {
            throw CocoaError(.fileWriteUnknown)
        }
        let accepted = OSAllocatedUnfairLock(initialState: 0)
        writer.suspend()
        DispatchQueue.concurrentPerform(iterations: 32) { i in
            if bounded.record("sample", fields: ["index": String(i)]) { accepted.withLock { $0 += 1 } }
        }
        check(accepted.withLock { $0 } == 2, "Bounded backlog admitted the wrong number of items")
        check(try rows(backlog).count == 1, "Producer wrote while disk writer was suspended")
        check(bounded.preserve(["reason": "first"], baseline: [0, 1, 2, 3], current: [6, 7, 8, 9], width: 2, height: 2),
              "Full summaries starved first discrepancy")
        check(!bounded.preserve(["reason": "later"], baseline: [9], current: [0], width: 1, height: 1),
              "Later discrepancy replaced first evidence")
        writer.resume()
        writer.sync {}
        let backlogRows = try rows(backlog)
        check(backlogRows.map(\.sequence) == [1, 2, 3] && backlogRows[2].dropped == 30,
              "Concurrent admissions lost sequence or drop counts")
        let first = backlog.appendingPathComponent("first-discrepancy")
        let header = Data("P5\n2 2\n255\n".utf8)
        check(try data("baseline.pgm", in: first) == header + Data([0, 1, 2, 3]), "Baseline bytes changed")
        check(try data("current.pgm", in: first) == header + Data([6, 7, 8, 9]), "Current bytes changed")
        let metadata = try JSONSerialization.jsonObject(with: data("metadata.json", in: first)) as? [String: Any]
        check(metadata?["runID"] as? String == backlogRows[0].runID && metadata?["width"] as? Int == 2 &&
              metadata?["height"] as? Int == 2 && (metadata?["fields"] as? [String: String])?["reason"] == "first",
              "Discrepancy metadata cannot identify the original evidence")

        let capped = try directory("capped")
        guard let small = RecognitionShadowLog.testing(directory: capped.path, writer: writer, byteLimit: 1024) else {
            throw CocoaError(.fileWriteUnknown)
        }
        writer.suspend()
        check(small.record("oversize_for_remaining_budget", fields: ["value": String(repeating: "z", count: 1024)]),
              "Record could not enter pending queue")
        check(small.record("pending_at_cap"), "Second record could not enter pending queue")
        writer.resume()
        writer.sync {}
        let cappedBefore = try data("shadow.jsonl", in: capped)
        let cappedEvents = try rows(capped).map(\.event)
        check(cappedBefore.count <= 1024 && cappedEvents == ["start", "log_limit"],
              "Size cap exceeded or produced lines after its marker")
        check(!small.record("late"), "Queue remained open after cap")
        check(small.preserve(["reason": "after cap"], baseline: [0], current: [1], width: 1, height: 1),
              "Normal log limit blocked discrepancy retention")
        writer.sync {}
        check(try data("shadow.jsonl", in: capped) == cappedBefore, "Preserving discrepancy rewrote a capped log")
        check(files.fileExists(atPath: capped.appendingPathComponent("first-discrepancy/metadata.json").path),
              "Discrepancy after summary cap was not saved")

        let space = OSAllocatedUnfairLock<UInt64?>(initialState: 42_000_000_000)
        let low = try directory("space")
        let probe: (Int32) -> UInt64? = { _ in space.withLock { $0 } }
        check(RecognitionShadowLog.testing(directory: low.path, writer: writer, availableBytes: probe) == nil,
              "Startup did not protect 42 GB reserve")
        check(!files.fileExists(atPath: low.appendingPathComponent("shadow.jsonl").path), "Low-space startup created output")
        space.withLock { $0 = UInt64.max }
        guard let recovering = RecognitionShadowLog.testing(directory: low.path, writer: writer, availableBytes: probe) else {
            throw CocoaError(.fileWriteUnknown)
        }
        space.withLock { $0 = nil }
        check(recovering.record("space_probe_unavailable"), "Unavailable space probe blocked the producer")
        writer.sync {}
        space.withLock { $0 = 42_000_000_000 }
        check(recovering.preserve(["reason": "below reserve"], baseline: [0], current: [1], width: 1, height: 1),
              "Low reserve blocked discrepancy submission")
        writer.sync {}
        check(!files.fileExists(atPath: low.appendingPathComponent("first-discrepancy").path), "Evidence spent the reserve")
        space.withLock { $0 = UInt64.max }
        check(recovering.record("storage_recovered"), "Writer rejected recovered storage")
        writer.sync {}
        let recovered = try rows(low)
        check(recovered.map(\.event) == ["start", "storage_recovered"], "Storage failure affected the readable prefix")
        check(recovered[1].dropped == 2 && recovered[1].writeFailures == 2, "Storage failures miscounted")
        check(!recovering.preserve([:], baseline: [0], current: [1], width: 1, height: 1),
              "Evidence failure allowed subsequent evidence to replace the first discrepancy")

        let collision = try directory("evidence-collision")
        let blocked = try makeLog(collision, writer)
        try files.createSymbolicLink(at: collision.appendingPathComponent("first-discrepancy"), withDestinationURL: launch)
        check(blocked.preserve([:], baseline: [0], current: [1], width: 1, height: 1), "Discrepancy enqueue failed")
        writer.sync {}
        let collisionRows = try rows(collision)
        check(collisionRows.map(\.event) == ["start", "preserve_failed"] && collisionRows[1].writeFailures == 1,
              "Exclusive evidence write failure was not recorded")
        check(!files.fileExists(atPath: launch.appendingPathComponent("baseline.pgm").path), "Evidence wrote through a symlink")
        print("RecognitionShadowLogTests passed \(checks) checks")
    }
}
