import Darwin
import Foundation
import os

/// Optional evidence sink for a read-only comparison. Producers only validate and enqueue.
final class RecognitionShadowLog: @unchecked Sendable {
    private static let argument = "-PhysicalGoRecognitionShadowDirectory"
    private static let environment = "PHYSICAL_GO_RECOGNITION_SHADOW_DIRECTORY"
    private static let logName = "shadow.jsonl"
    private static let discrepancyName = "first-discrepancy"
    private static let reserveBytes: UInt64 = 42_000_000_000
    private static let maxLogBytes = 256_000_000
    private static let maxPlaneBytes = 4 * 1_024 * 1_024

    private enum Setting {
        case disabled, malformed, directory(String)
    }

    private struct State {
        var pending = 0
        var dropped: UInt64 = 0
        var writeFailures: UInt64 = 0
        var preserving = false
        var logFull = false
    }

    private struct Entry: Encodable {
        let event: String
        let fields: [String: String]
        let metrics: [String: Double]
        let uptimeSeconds: Double
        let sequence: UInt64
        let dropped: UInt64
        let writeFailures: UInt64
        let runID: String
    }

    private struct Discrepancy: Encodable {
        let fields: [String: String]
        let width: Int
        let height: Int
        let uptimeSeconds: Double
        let runID: String
        let baseline = "baseline.pgm"
        let current = "current.pgm"
    }

    private let directory: Int32
    private let log: Int32
    private let writer: DispatchQueue
    private let capacity: Int
    private let byteLimit: Int
    private let availableBytes: (Int32) -> UInt64?
    private let state = OSAllocatedUnfairLock(initialState: State())
    private let runID = UUID().uuidString
    // Startup and then the single writer own the encoding and file state.
    private let encoder = JSONEncoder()
    private var writtenBytes = 0
    private var sequence: UInt64 = 0

    static func requested() -> Bool {
        switch setting(arguments: CommandLine.arguments, environment: ProcessInfo.processInfo.environment) {
        case .disabled: return false
        case .malformed, .directory: return true
        }
    }

    /// Call on a utility lane. A successful return means the start line is already readable.
    static func configured() -> RecognitionShadowLog? {
        guard case .directory(let path) = setting(arguments: CommandLine.arguments,
                                                  environment: ProcessInfo.processInfo.environment) else { return nil }
        return openLog(directory: path, requireInternalDataVolume: true,
                       writer: DispatchQueue(label: "PhysicalGo.RecognitionShadowLog", qos: .utility),
                       capacity: 64, byteLimit: maxLogBytes, availableBytes: freeBytes)
    }

    private static func setting(arguments: [String], environment: [String: String]) -> Setting {
        let indices = arguments.indices.dropFirst().filter { arguments[$0] == argument }
        if let index = indices.first {
            guard indices.count == 1, arguments.indices.contains(index + 1) else { return .malformed }
            return validPath(arguments[index + 1]) ? .directory(arguments[index + 1]) : .malformed
        }
        guard let path = environment[Self.environment] else { return .disabled }
        return validPath(path) ? .directory(path) : .malformed
    }

    private static func validPath(_ path: String) -> Bool {
        guard path.hasPrefix("/"), path.utf8.prefix(4097).count <= 4096, !path.utf8.contains(0) else { return false }
        let components = path.split(separator: "/")
        return !components.isEmpty && !components.contains(".") && !components.contains("..")
    }

    private static func openDirectory(_ path: String) -> Int32 {
        guard validPath(path) else { return -1 }
        let flags = O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC
        var directory = open("/", flags)
        for component in path.split(separator: "/") {
            guard directory >= 0 else { return -1 }
            let next = openat(directory, String(component), flags)
            close(directory)
            directory = next
        }
        return directory
    }

    private static func openLog(directory path: String, requireInternalDataVolume: Bool, writer: DispatchQueue,
                                capacity: Int, byteLimit: Int,
                                availableBytes: @escaping (Int32) -> UInt64?) -> RecognitionShadowLog? {
        let directory = openDirectory(path)
        guard directory >= 0 else { return nil }
        var existingDiscrepancy = stat()
        guard (!requireInternalDataVolume || isInternalDataVolume(directory)),
              fstatat(directory, discrepancyName, &existingDiscrepancy, AT_SYMLINK_NOFOLLOW) == -1,
              errno == ENOENT,
              hasSpace(availableBytes(directory), for: 1024) else {
            close(directory)
            return nil
        }
        let log = openat(directory, logName, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_APPEND | O_CLOEXEC, 0o600)
        guard log >= 0 else {
            close(directory)
            return nil
        }
        let result = RecognitionShadowLog(directory: directory, log: log, writer: writer,
                                          capacity: capacity, byteLimit: byteLimit, availableBytes: availableBytes)
        guard result.append("start", fields: ["pid": String(getpid())],
                            metrics: ["unixSeconds": Date().timeIntervalSince1970],
                            uptime: ProcessInfo.processInfo.systemUptime, limit: byteLimit) == .written else { return nil }
        return result
    }

    private init(directory: Int32, log: Int32, writer: DispatchQueue, capacity: Int, byteLimit: Int,
                 availableBytes: @escaping (Int32) -> UInt64?) {
        self.directory = directory
        self.log = log
        self.writer = writer
        self.capacity = capacity
        self.byteLimit = byteLimit
        self.availableBytes = availableBytes
    }

    deinit {
        close(log)
        close(directory)
    }

    private static func isInternalDataVolume(_ fd: Int32) -> Bool {
        var target = statfs()
        var data = statfs()
        guard fstatfs(fd, &target) == 0, statfs("/System/Volumes/Data", &data) == 0 else { return false }
        let fileSystem = withUnsafeBytes(of: target.f_fstypename) {
            String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self)
        }
        return fileSystem == "apfs" && target.f_fsid.val.0 == data.f_fsid.val.0 &&
            target.f_fsid.val.1 == data.f_fsid.val.1
    }

    private static func freeBytes(_ fd: Int32) -> UInt64? {
        var info = statfs()
        guard fstatfs(fd, &info) == 0 else { return nil }
        let (bytes, overflow) = UInt64(info.f_bavail).multipliedReportingOverflow(by: UInt64(info.f_bsize))
        return overflow ? nil : bytes
    }

    private static func hasSpace(_ available: UInt64?, for byteCount: Int) -> Bool {
        // Leave room for filesystem allocation and the directory entries as well as the payload.
        (available ?? 0) >= reserveBytes + UInt64(byteCount) + 16 * 1024
    }

    private static func validMetadata(_ fields: [String: String], _ metrics: [String: Double] = [:]) -> Bool {
        guard fields.count <= 64, metrics.count <= 64 else { return false }
        var fieldBytes = 0
        for (key, value) in fields {
            let valueBytes = value.utf8.prefix(4097).count
            guard !key.isEmpty, key.utf8.prefix(129).count <= 128, valueBytes <= 4096 else { return false }
            fieldBytes += key.utf8.count + valueBytes
            guard fieldBytes <= 16 * 1024 else { return false }
        }
        return metrics.allSatisfy { !$0.key.isEmpty && $0.key.utf8.prefix(129).count <= 128 && $0.value.isFinite }
    }

    @discardableResult
    func record(_ event: String, fields: [String: String] = [:], metrics: [String: Double] = [:]) -> Bool {
        guard !event.isEmpty, event.utf8.prefix(129).count <= 128, Self.validMetadata(fields, metrics) else {
            noteDrop()
            return false
        }
        let admitted = state.withLock {
            guard !$0.logFull, $0.pending < capacity else {
                $0.dropped += 1
                return false
            }
            $0.pending += 1
            return true
        }
        guard admitted else { return false }
        let uptime = ProcessInfo.processInfo.systemUptime
        writer.async { [self] in
            defer { state.withLock { $0.pending -= 1 } }
            guard !state.withLock({ $0.logFull }) else {
                noteDrop()
                return
            }
            // Reserve a final line to mark the size limit.
            switch append(event, fields: fields, metrics: metrics, uptime: uptime, limit: byteLimit - 512) {
            case .written:
                break
            case .limit:
                noteLogFull()
            case .failed:
                noteDrop(writeFailure: true)
            }
        }
        return true
    }

    @discardableResult
    func preserve(_ fields: [String: String], baseline: [UInt8], current: [UInt8],
                  width: Int, height: Int) -> Bool {
        let (count, overflow) = width.multipliedReportingOverflow(by: height)
        guard width > 0, height > 0, !overflow, count <= Self.maxPlaneBytes,
              baseline.count == count, current.count == count, Self.validMetadata(fields) else {
            noteDrop()
            return false
        }
        let admitted = state.withLock {
            guard !$0.preserving else { return false }
            $0.preserving = true
            return true
        }
        guard admitted else { return false }
        let evidence = Discrepancy(fields: fields, width: width, height: height,
                                   uptimeSeconds: ProcessInfo.processInfo.systemUptime, runID: runID)
        // One slot is dedicated to the first discrepancy, even when normal summaries are full.
        writer.async { [self] in
            guard writeDiscrepancy(evidence, baseline: baseline, current: current) else {
                noteDrop(writeFailure: true)
                if !state.withLock({ $0.logFull }) {
                    _ = append("preserve_failed", fields: [:], metrics: [:],
                               uptime: ProcessInfo.processInfo.systemUptime, limit: byteLimit - 512)
                }
                return
            }
        }
        return true
    }

    private enum AppendResult {
        case written, limit, failed
    }

    private func append(_ event: String, fields: [String: String], metrics: [String: Double],
                        uptime: Double, limit: Int) -> AppendResult {
        let counters = state.withLock { ($0.dropped, $0.writeFailures) }
        let entry = Entry(event: event, fields: fields, metrics: metrics, uptimeSeconds: uptime,
                          sequence: sequence + 1, dropped: counters.0, writeFailures: counters.1, runID: runID)
        guard var data = try? encoder.encode(entry) else { return .failed }
        data.append(10)
        guard data.count <= limit - writtenBytes else { return .limit }
        guard Self.hasSpace(availableBytes(directory), for: data.count) else { return .failed }
        guard data.withUnsafeBytes({ Self.writeAll($0, to: log) }) else {
            // Keep a partial line from corrupting later JSONL.
            if ftruncate(log, off_t(writtenBytes)) != 0 {
                state.withLock { $0.logFull = true }
            }
            return .failed
        }
        writtenBytes += data.count
        sequence += 1
        return .written
    }

    private func noteDrop(writeFailure: Bool = false) {
        state.withLock {
            $0.dropped += 1
            if writeFailure { $0.writeFailures += 1 }
        }
    }

    private func noteLogFull() {
        let first = state.withLock {
            $0.dropped += 1
            guard !$0.logFull else { return false }
            $0.logFull = true
            return true
        }
        if first,
           append("log_limit", fields: [:], metrics: [:], uptime: ProcessInfo.processInfo.systemUptime,
                  limit: byteLimit) == .failed {
            state.withLock { $0.writeFailures += 1 }
        }
    }

    private func writeDiscrepancy(_ evidence: Discrepancy, baseline: [UInt8], current: [UInt8]) -> Bool {
        let header = Data("P5\n\(evidence.width) \(evidence.height)\n255\n".utf8)
        guard let metadata = try? encoder.encode(evidence) else { return false }
        let bytes = 2 * (header.count + baseline.count) + metadata.count
        guard Self.hasSpace(availableBytes(directory), for: bytes),
              mkdirat(directory, Self.discrepancyName, 0o700) == 0 else { return false }
        let folder = openat(directory, Self.discrepancyName, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard folder >= 0 else { return false }
        defer { close(folder) }

        // The metadata appears only after both planes are written. Keep any partial incident evidence.
        return writeFile(evidence.baseline, in: folder, header: header, pixels: baseline) &&
            writeFile(evidence.current, in: folder, header: header, pixels: current) &&
            writeFile("metadata.pending", in: folder, header: metadata, pixels: []) &&
            renameatx_np(folder, "metadata.pending", folder, "metadata.json", UInt32(RENAME_EXCL)) == 0
    }

    private func writeFile(_ name: String, in folder: Int32, header: Data, pixels: [UInt8]) -> Bool {
        guard Self.hasSpace(availableBytes(folder), for: header.count + pixels.count) else { return false }
        let fd = openat(folder, name, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard fd >= 0 else { return false }
        let written = header.withUnsafeBytes { Self.writeAll($0, to: fd) } &&
            pixels.withUnsafeBytes { Self.writeAll($0, to: fd) } && fsync(fd) == 0
        let closed = close(fd) == 0
        return written && closed
    }

    private static func writeAll(_ bytes: UnsafeRawBufferPointer, to fd: Int32) -> Bool {
        guard let base = bytes.baseAddress else { return bytes.isEmpty }
        var offset = 0
        while offset < bytes.count {
            let count = write(fd, base.advanced(by: offset), bytes.count - offset)
            if count == -1, errno == EINTR { continue }
            guard count > 0 else { return false }
            offset += count
        }
        return true
    }

    // Injectable writer and capacity probes keep the standalone suite off live storage.
    static func testing(directory: String, writer: DispatchQueue, capacity: Int = 64,
                        byteLimit: Int = maxLogBytes, requireInternalDataVolume: Bool = false,
                        availableBytes: @escaping (Int32) -> UInt64? = { _ in UInt64.max }) -> RecognitionShadowLog? {
        openLog(directory: directory, requireInternalDataVolume: requireInternalDataVolume, writer: writer,
                capacity: capacity, byteLimit: byteLimit, availableBytes: availableBytes)
    }

    static func configuredPathForTesting(arguments: [String], environment: [String: String]) -> String? {
        guard case .directory(let path) = setting(arguments: arguments, environment: environment) else { return nil }
        return path
    }
}
