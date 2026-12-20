import Foundation
import CryptoKit
import Darwin

/// A derived, replaceable index. Never supplies physical clearance, a player
/// decision, capture removal, or a clock. current.json remains authoritative.
struct AIResumeCheckpoint: Codable, Equatable {
    struct Board: Codable, Equatable {
        let before, after: [String]
        var captures: [Int] {
            guard before.count == after.count else { return [] }
            return after.indices.filter { before[$0] != "empty" && after[$0] == "empty" }
        }
    }
    static let limit = 65536
    static let filename = "resume-v1.cache"
    let schema: Int
    let build, saveDigest: String
    let session: UUID
    let size, moveCount: Int
    let pending: Bool
    let target: Int?
    let decidedAt: Double?
    let cleanup: Bool
    let removed: [Int]
    let timing: PhysicalAITiming?
    let verified: [String]?
    let cameraContext: String?
    let board: Board
    let captured: [Int]

    init(_ saved: PhysicalAI.Snapshot, data: Data, board: Board) {
        schema = 1
        build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "development"
        saveDigest = Data(SHA256.hash(data:data)).base64EncodedString()
        session = saved.id
        size = saved.settings.size
        moveCount = saved.moves.count
        pending = saved.pendingPlacement
        target = pending ? saved.moves.last?.point : nil
        decidedAt = pending ? saved.moves.last?.decisionReceivedAtUnix : nil
        cleanup = saved.pendingCaptureCleanup == true
        removed = saved.captureIndication?.removed ?? []
        timing = saved.timing
        verified = saved.verifiedPosition?.cells
        cameraContext = saved.verifiedPosition?.cameraContext
        self.board = board
        captured = board.captures
    }

    /// Only an exact match against the legal replay is reusable. The disk
    /// record is a hint and cannot alter even one point of the replay.
    static func validated(in directory: URL, saved: PhysicalAI.Snapshot, data: Data,
                          legal: Board) -> Board? {
        let path = directory.appendingPathComponent(filename)
        let fd = open(path.path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK)
        guard fd >= 0 else { return nil }
        defer { close(fd) }
        var info = stat()
        guard fstat(fd, &info) == 0, (info.st_mode & S_IFMT) == S_IFREG,
              info.st_size > 0, info.st_size <= limit, info.st_nlink == 1 else { return nil }
        let file = FileHandle(fileDescriptor:fd,closeOnDealloc:false)
        guard let bytes = try? file.read(upToCount:limit+1), bytes.count == info.st_size,
              let record = try? JSONDecoder().decode(Self.self,from:bytes),
              record == Self(saved,data:data,board:legal) else { return nil }
        return record.board
    }
}

/// The historical image is already an immutable, authorized appearance
/// anchor. Only its deterministic samples are prepared, never the live half.
struct AIResumeSamples {
    let identity: UUID
    let calibration: BoardCalibration
    let patches: [HistoryAppearancePatch?]

    static func prepare(_ image: PhysicalAI.AppearanceFrame, cancelled: ()->Bool) -> Self? {
        var samples = [HistoryAppearancePatch?]()
        let count = image.calibration.size * image.calibration.size
        samples.reserveCapacity(count)
        for point in 0..<count {
            if cancelled() { return nil }
            samples.append(HistoryAppearancePatch.sample(image.frame,image.calibration,point))
        }
        return Self(identity:image.frame.patchIdentity,calibration:image.calibration,patches:samples)
    }
    func patch(_ image: PhysicalAI.AppearanceFrame, _ point: Int) -> HistoryAppearancePatch? {
        guard image.frame.patchIdentity == identity, image.calibration == calibration,
              patches.indices.contains(point) else { return nil }
        return patches[point]
    }
}

@MainActor final class AIResumePreparation {
    private var job: Task<Void,Never>?
    private var generation: UInt64 = 0
    private(set) var published = 0
    private(set) var failures = 0
    var running: Bool { job != nil }
    deinit { job?.cancel() }

    func cancel() {
        generation &+= 1
        job?.cancel()
        job = nil
    }

    /// Debounce rapid pauses. Only a final rename and a generation check run
    /// on the game actor. No player action waits for the background task.
    func schedule(directory: URL, data: Data, saved: PhysicalAI.Snapshot,
                  board: AIResumeCheckpoint.Board, image: PhysicalAI.AppearanceFrame?,
                  delay: UInt64 = 350_000_000,
                  valid: @escaping @MainActor ()->Bool,
                  receive: @escaping @MainActor (AIResumeSamples?)->Void) {
        cancel()
        let ticket = generation
        job = Task.detached(priority:.background) { [weak self] in
            let staging = directory.appendingPathComponent(".resume-" + UUID().uuidString + ".tmp")
            let destination = directory.appendingPathComponent(AIResumeCheckpoint.filename)
            let current = directory.appendingPathComponent("current.json")
            do {
                try await Task.sleep(nanoseconds:delay)
                try Task.checkCancellation()
                let record = AIResumeCheckpoint(saved,data:data,board:board)
                let bytes = try JSONEncoder().encode(record)
                guard bytes.count <= AIResumeCheckpoint.limit else { throw CocoaError(.fileWriteOutOfSpace) }
                try Task.checkCancellation()
                let samples = image.flatMap { AIResumeSamples.prepare($0) { Task.isCancelled } }
                try Task.checkCancellation()
                try bytes.write(to:staging,options:.withoutOverwriting)
                defer { try? FileManager.default.removeItem(at:staging) }
                try Task.checkCancellation()
                let unchanged = try Self.matchesSave(current, data)
                try Task.checkCancellation()
                await self?.publish(ticket,staging,destination,unchanged,samples,valid,receive)
            } catch {
                await self?.failed(ticket)
            }
        }
    }
    // Read at most the expected bytes. A missing or replaced current.json
    // cannot keep an optional job blocked on a pipe or a growing file.
    private nonisolated static func matchesSave(_ url: URL, _ data: Data) throws -> Bool {
        let fd = open(url.path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK)
        guard fd >= 0 else { return false }
        defer { close(fd) }
        var info = stat()
        guard fstat(fd,&info) == 0, (info.st_mode & S_IFMT) == S_IFREG,
              info.st_size == data.count else { return false }
        let file = FileHandle(fileDescriptor:fd,closeOnDealloc:false)
        var offset = 0
        while offset < data.count {
            try Task.checkCancellation()
            let end = min(offset + 65536, data.count)
            guard let part = try file.read(upToCount:end-offset),
                  part == data[offset..<end] else { return false }
            offset = end
        }
        return true
    }

    private func failed(_ ticket: UInt64) {
        guard generation == ticket else { return }
        job = nil
        failures += 1
    }
    private func publish(_ ticket: UInt64, _ staging: URL, _ destination: URL,
                         _ unchanged: Bool, _ samples: AIResumeSamples?,
                         _ valid: @MainActor ()->Bool, _ receive: @MainActor (AIResumeSamples?)->Void) {
        guard generation == ticket else { return }
        job = nil
        guard unchanged, valid(), generation == ticket, !Task.isCancelled else { return }
        guard rename(staging.path,destination.path) == 0 else { failures += 1; return }
        published += 1
        receive(samples)
    }
}
