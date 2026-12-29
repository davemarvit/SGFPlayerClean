import Darwin
import Foundation

@main struct LaserLiveExchangeTests {
    static func main() throws {
        if CommandLine.arguments.count == 3, CommandLine.arguments[1] == "--python-peer" {
            try exercisePythonPeer(at: URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true))
            return
        }
        let directory = URL(fileURLWithPath: "/tmp/pglive-\(UUID().uuidString.prefix(8))")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        let nativePath = directory.appendingPathComponent("native-live.sock").path
        let hostPath = directory.appendingPathComponent("host-live.sock").path
        let host = try Peer(path: hostPath, mode: 0o644)
        let foreign = try Peer(path: directory.appendingPathComponent("foreign.sock").path, mode: 0o600)
        let hints=DispatchSemaphore(value:0)
        // Hold this fixture's status queue while the host renews in a burst.
        let drain = DispatchSemaphore(value: 0)
        defer { drain.signal() }
        let live = try require(LaserLiveExchange(directory: directory, recoveryHint: {
            hints.signal()
            _ = drain.wait(timeout: .now()+2)
        }), "valid endpoint path")
        try awaitCondition("private native socket appeared") { pathInfo(nativePath)?.st_mode == S_IFSOCK | 0o600 }

        let status = Data(#"{ "updatedAtUnix" : 1796460222.136810, "sequence" : 15 }"#.utf8)
        let statusPacket = Data("PG1\nstatus\n".utf8) + status
        try check(host.send(statusPacket, to: nativePath), "insecure peer can send to fixture")
        try check(foreign.send(statusPacket, to: nativePath), "wrong pathname can send to fixture")
        Thread.sleep(forTimeInterval: 0.03)
        try check(isWaiting(live.latestStatus), "untrusted packets leave legacy fallback eligible")
        try check(chmod(hostPath, 0o600) == 0, "host peer permission corrected")
        try check(host.send(Data("PG2\nstatus\n{}".utf8), to: nativePath), "unknown version injected")
        try check(host.send(Data("PG1\nrequest\n{}".utf8), to: nativePath), "wrong channel injected")
        Thread.sleep(forTimeInterval: 0.03)
        try check(isWaiting(live.latestStatus), "unsupported version and channel ignored")

        let blocked = DispatchSemaphore(value: 0)
        let resume = DispatchSemaphore(value: 0)
        let legacy = LatestFileExchange<Int>(read: {
            blocked.signal(); resume.wait(); return Data("legacy".utf8)
        }, write: { _ in }, completed: { _, _ in })
        defer { legacy.close(); resume.signal() }
        _ = legacy.latest()
        try check(blocked.wait(timeout: .now()+2) == .success, "legacy read is in flight")
        try check(host.send(statusPacket, to: nativePath), "valid status sent while file read is blocked")
        try awaitCondition("live snapshot available during the legacy read") { received(live.latestStatus, bytes: status) }
        try check(received(live.latestStatus, bytes: status), "repeated reads preserve original JSON bytes")

        let recoveryPacket=Data("PG1\nstatus\n".utf8) + Data(#"{"state":"holding"}"#.utf8)
        try check(foreign.send(recoveryPacket,to:nativePath),"foreign dark hint")
        try check(hints.wait(timeout:.now()+0.03) == .timedOut,"Foreign and ordinary statuses cannot signal")
        try check(host.send(recoveryPacket,to:nativePath),"trusted dark hint")
        try check(hints.wait(timeout:.now()+2) == .success,"Dark status reaches the wake source")
        try check(received(live.latestStatus,bytes:Data(#"{"state":"holding"}"#.utf8)),"Hint follows latest snapshot")
        var newest = Data()
        for sequence in 1...8 {
            let header = Data("PG1\nstatus\n".utf8)
            var payload = Data("{\"sequence\":\(sequence)}".utf8)
            payload.append(Data(repeating: 0x20, count: LaserLiveExchange.maximumPacketBytes - header.count - payload.count))
            try check(host.send(header + payload, to: nativePath), "queued full status \(sequence)")
            newest = payload
        }
        drain.signal()
        try awaitCondition("burst exposes newest exact status") { received(live.latestStatus, bytes: newest) }
        try check(host.send(statusPacket,to:nativePath),"normal status resumes")
        try awaitCondition("current status restored") { received(live.latestStatus,bytes:status) }

        let request = Data(#"{ "sequence": 15, "expiresAtUnix" : 1796460222.8603578 }"#.utf8)
        try check(live.publish(request, on: .request), "request sent")
        let requestDatagram = try host.receive()
        try check(requestDatagram.bytes == Data("PG1\nrequest\n".utf8) + request && requestDatagram.path == nativePath,
                  "request preserves bytes and originates from the named native socket")

        let safetyHeader = Data("PG1\nsafety\n".utf8)
        let safety = Data("{}".utf8) + Data(repeating: 0x20, count: LaserLiveExchange.maximumPacketBytes - safetyHeader.count - 2)
        try check(live.publish(safety, on: .safety), "maximum-sized safety datagram sent")
        let safetyDatagram = try host.receive()
        try check(safetyDatagram.bytes == safetyHeader + safety && safetyDatagram.path == nativePath,
                  "maximum-sized packet preserves exact bytes")
        try check(!live.publish(safety + Data(" ".utf8), on: .safety), "oversized outbound payload rejected")
        try check(host.receive().bytes == safetyHeader + Data("null".utf8), "oversized outbound payload invalidates channel")
        try check(!live.publish(status, on: .status), "native cannot send status")
        let stationarySafety = Data(#"{ "stationaryCueSequence": 15, "producer": "217C5B5C-86A7-4869-8482-F7A19DD76A2C" }"#.utf8)
        try check(live.publish(stationarySafety, on: .stationarySafety), "stationary safety sent on its own channel")
        let stationaryDatagram = try host.receive()
        try check(stationaryDatagram.bytes == Data("PG1\nstationarySafety\n".utf8) + stationarySafety &&
                  stationaryDatagram.path == nativePath, "stationary safety preserved channel and owning request")

        let maximumStatus = statusPacket + Data(repeating: 0x20, count: LaserLiveExchange.maximumPacketBytes - statusPacket.count)
        try check(host.send(maximumStatus, to: nativePath), "maximum status received")
        try awaitCondition("exactly 8192 bytes accepted") {
            received(live.latestStatus, bytes: Data(maximumStatus.dropFirst("PG1\nstatus\n".utf8.count)))
        }
        try check(host.send(maximumStatus + Data(" ".utf8), to: nativePath), "oversized packet injected")
        try awaitCondition("oversized authenticated status clears cache") { received(live.latestStatus, bytes: nil) }
        try check(host.send(statusPacket, to: nativePath), "valid status replaces invalidation")
        try awaitCondition("status restored") { received(live.latestStatus, bytes: status) }
        try check(host.send(Data("PG1\nstatus\nnull".utf8), to: nativePath), "invalidation sent")
        try awaitCondition("invalidation keeps file fallback disabled") { received(live.latestStatus, bytes: nil) }
        try check(host.send(statusPacket, to: nativePath), "valid status sent again")
        try awaitCondition("status restored again") { received(live.latestStatus, bytes: status) }
        try check(host.send(Data("PG1\nstatus\n{".utf8), to: nativePath), "malformed status injected")
        try awaitCondition("malformed JSON clears live status") { received(live.latestStatus, bytes: nil) }

        let originalInode = pathInfo(nativePath)?.st_ino
        let second = try require(LaserLiveExchange(directory: directory), "second endpoint setup")
        Thread.sleep(forTimeInterval: 0.03)
        try check(!second.publish(request, on: .request) && pathInfo(nativePath)?.st_ino == originalInode,
                  "second owner cannot steal or replace endpoint")
        second.close()
        try check(host.send(statusPacket, to: nativePath), "original owner still receives")
        try awaitCondition("owner intact") { received(live.latestStatus, bytes: status) }
        live.close()
        try check(!live.publish(request, on: .request), "close disables send synchronously")
        try awaitCondition("close unlinks owned socket") { pathInfo(nativePath) == nil }

        try Data("unrelated file".utf8).write(to: URL(fileURLWithPath: nativePath))
        let blockedOwner = try require(LaserLiveExchange(directory: directory), "blocked endpoint setup")
        Thread.sleep(forTimeInterval: 0.03)
        try check(!blockedOwner.publish(request, on: .request), "regular file blocks socket setup")
        try check(Data(contentsOf: URL(fileURLWithPath: nativePath)) == Data("unrelated file".utf8), "regular file preserved")
        blockedOwner.close()
        try FileManager.default.removeItem(atPath: nativePath)
        do { _ = try Peer(path: nativePath, mode: 0o600) }
        let replacement = try require(LaserLiveExchange(directory: directory), "stale socket fixture setup")
        try awaitCondition("new lock owner retires stale socket") { replacement.publish(request, on: .request) }
        replacement.close()
        try awaitCondition("replacement endpoint removed") { pathInfo(nativePath) == nil }
        let longPath = directory.appendingPathComponent(String(repeating: "x", count: 104))
        try check(LaserLiveExchange(directory: longPath) == nil, "Darwin path limit checked before binding")
        print("PASS native datagrams, original payloads, read stall, validation, bounds and ownership")
    }

    private static func exercisePythonPeer(at directory: URL) throws {
        let live = try require(LaserLiveExchange(directory: directory), "pair endpoint setup")
        defer { live.close() }
        let request = Data(#"{ "sequence": 15, "expiresAtUnix" : 1796460222.8603578 }"#.utf8)
        let safetyJSON = Data(#"{ "frame" : { "capturedAtUptime": 2718196.441334 } }"#.utf8)
        let safety = safetyJSON + Data(repeating: 0x20,
            count: LaserLiveExchange.maximumPacketBytes - "PG1\nsafety\n".utf8.count - safetyJSON.count)
        let statusJSON = Data(#"{ "updatedAtUnix" : 1796460222.136810, "sequence" : 15 }"#.utf8)
        let status = statusJSON + Data(repeating: 0x20,
            count: LaserLiveExchange.maximumPacketBytes - "PG1\nstatus\n".utf8.count - statusJSON.count)
        try awaitCondition("request sent to Python peer") { live.publish(request, on: .request) }
        try awaitCondition("8192-byte safety datagram sent to Python peer") { live.publish(safety, on: .safety) }
        try awaitCondition("8192-byte Python status keeps exact JSON and clock") { received(live.latestStatus, bytes: status) }
        try check(!live.publish(safety + Data(" ".utf8), on: .safety), "native oversize rejected")
        try awaitCondition("Python oversize invalidation keeps file fallback ineligible") { received(live.latestStatus, bytes: nil) }
        print("PASS Swift/Python datagrams, original clocks, 8192-byte packets and invalidation")
    }

    private struct Failure: Error, CustomStringConvertible { let description: String }

    private static func check(_ pass: @autoclosure () throws -> Bool, _ message: String) throws {
        guard try pass() else { throw Failure(description: message) }
    }

    private static func require<Value>(_ value: Value?, _ message: String) throws -> Value {
        guard let value else { throw Failure(description: message) }
        return value
    }

    private static func awaitCondition(_ message: String, _ condition: () -> Bool) throws {
        let deadline = ProcessInfo.processInfo.systemUptime + 2
        while ProcessInfo.processInfo.systemUptime < deadline {
            if condition() { return }
            Thread.sleep(forTimeInterval: 0.001)
        }
        throw Failure(description: message)
    }

    private static func isWaiting(_ value: LaserLiveExchange.Status) -> Bool {
        if case .waiting = value { return true }
        return false
    }

    private static func received(_ value: LaserLiveExchange.Status, bytes: Data?) -> Bool {
        if case let .received(payload) = value { return payload == bytes }
        return false
    }

    private static func pathInfo(_ path: String) -> stat? {
        var info = stat()
        return lstat(path, &info) == 0 ? info : nil
    }

    private final class Peer {
        let descriptor: Int32

        init(path: String, mode: mode_t) throws {
            let descriptor = socket(AF_UNIX, SOCK_DGRAM, 0)
            try check(descriptor >= 0, "fixture socket created")
            var buffer: Int32 = 32 * 1024
            let size = socklen_t(MemoryLayout<Int32>.size)
            guard fcntl(descriptor, F_SETFL, O_NONBLOCK) == 0,
                  setsockopt(descriptor, SOL_SOCKET, SO_SNDBUF, &buffer, size) == 0,
                  setsockopt(descriptor, SOL_SOCKET, SO_RCVBUF, &buffer, size) == 0,
                  Self.withAddress(path, { bind(descriptor, $0, $1) }) == 0,
                  chmod(path, mode) == 0 else {
                Darwin.close(descriptor)
                throw Failure(description: "fixture socket bound: errno \(errno)")
            }
            self.descriptor = descriptor
        }

        deinit { Darwin.close(descriptor) }

        func send(_ bytes: Data, to path: String) -> Bool {
            Self.withAddress(path) { address, length in
                bytes.withUnsafeBytes { data in
                    sendto(descriptor, data.baseAddress, data.count, 0, address, length) == data.count
                }
            }
        }

        func receive() throws -> (bytes: Data, path: String) {
            var payload = Data()
            var address = sockaddr_un()
            var bytes = [UInt8](repeating: 0, count: 8193)
            try awaitCondition("fixture received a datagram") {
                var length = socklen_t(MemoryLayout<sockaddr_un>.size)
                let count = withUnsafeMutablePointer(to: &address) { pointer in
                    pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { source in
                        bytes.withUnsafeMutableBytes { recvfrom(descriptor, $0.baseAddress, $0.count, 0, source, &length) }
                    }
                }
                guard count >= 0 else { return false }
                payload = Data(bytes.prefix(count))
                return true
            }
            let path = withUnsafeBytes(of: address.sun_path) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
            return (payload, path)
        }

        private static func withAddress<Result>(_ path: String, _ operation: (UnsafePointer<sockaddr>, socklen_t) -> Result) -> Result {
            let bytes = Array(path.utf8CString)
            var address = sockaddr_un()
            address.sun_family = sa_family_t(AF_UNIX)
            address.sun_len = UInt8(MemoryLayout<sockaddr_un>.offset(of: \.sun_path)! + bytes.count)
            withUnsafeMutableBytes(of: &address.sun_path) { buffer in
                bytes.withUnsafeBytes { buffer.copyBytes(from: $0) }
            }
            let length = socklen_t(address.sun_len)
            return withUnsafePointer(to: &address) { pointer in
                pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { operation($0, length) }
            }
        }
    }
}
