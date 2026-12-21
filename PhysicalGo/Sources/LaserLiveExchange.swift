import Darwin
import Foundation

/// Local, bounded delivery of the same JSON exchanged through the bridge files.
/// The receiver stores one status. Its original scope and clocks are authoritative.
final class LaserLiveExchange: @unchecked Sendable {
    enum Channel: String { case request, safety, stationarySafety, status }
    enum Status {
        case waiting
        case received(Data?)
    }

    static let maximumPacketBytes = 8192
    private static let privateMode = mode_t(0o600)
    private static let drainLimit = 16

    private let queue = DispatchQueue(label: "PhysicalGo.laserLiveStatus", qos: .userInitiated)
    private let lock = NSLock()
    private let peer: UnixAddress
    private var source: DispatchSourceRead?
    private var descriptor: Int32?
    private var status: Status = .waiting
    private var closed = false

    init?(directory: URL) {
        guard directory.isFileURL,
              let local = UnixAddress(directory.appendingPathComponent("native-live.sock").path),
              let peer = UnixAddress(directory.appendingPathComponent("host-live.sock").path) else { return nil }
        self.peer = peer
        queue.async { [weak self] in self?.open(directory: directory, local: local) }
    }

    deinit { close() }

    var latestStatus: Status {
        lock.lock()
        defer { lock.unlock() }
        return status
    }

    @discardableResult
    func publish(_ payload: Data, on channel: Channel) -> Bool {
        guard channel != .status else { return false }
        var packet = Self.header(channel)
        let fits = payload.count <= Self.maximumPacketBytes - packet.count
        packet.append(fits ? payload : Data("null".utf8))
        lock.lock()
        defer { lock.unlock() }
        guard let descriptor else { return false }
        let sent = peer.withAddress { address, length in
            packet.withUnsafeBytes { bytes in
                Darwin.sendto(descriptor, bytes.baseAddress, bytes.count, 0, address, length)
            }
        }
        return fits && sent == packet.count
    }

    func close() {
        lock.lock()
        closed = true
        descriptor = nil
        let source = self.source
        self.source = nil
        lock.unlock()
        source?.cancel()
    }

    private static func header(_ channel: Channel) -> Data {
        Data("PG1\n\(channel.rawValue)\n".utf8)
    }

    private func open(directory: URL, local: UnixAddress) {
        guard let endpoint = Self.bind(directory: directory, address: local) else { return }
        let source = DispatchSource.makeReadSource(fileDescriptor: endpoint.descriptor, queue: queue)
        source.setEventHandler { [weak self] in self?.drain(endpoint.descriptor) }
        source.setCancelHandler { endpoint.close() }
        lock.lock()
        if closed {
            source.cancel()
        } else {
            self.source = source
            descriptor = endpoint.descriptor
        }
        source.activate()
        lock.unlock()
    }

    // At most one authenticated pathname per endpoint. Keep filesystem calls
    // off the established status and publication paths.
    private var peerChecked = false // receive queue only

    private func drain(_ descriptor: Int32) {
        let header = Self.header(.status)
        var packet = [UInt8](repeating: 0, count: Self.maximumPacketBytes + 1)
        var next: Status = .waiting
        for _ in 0..<Self.drainLimit {
            var address = sockaddr_un()
            var length = socklen_t(MemoryLayout<sockaddr_un>.size)
            let count = withUnsafeMutablePointer(to: &address) { pointer in
                pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { source in
                    packet.withUnsafeMutableBytes { bytes in
                        Darwin.recvfrom(descriptor, bytes.baseAddress, bytes.count, 0, source, &length)
                    }
                }
            }
            guard count >= 0 else { break }
            guard address.sun_family == sa_family_t(AF_UNIX), peer.matches(address),
                  count >= header.count, packet.prefix(header.count).elementsEqual(header) else { continue }
            if !peerChecked {
                guard Self.socketInfo(at: peer.path, privateOnly: true) != nil else { continue }
                peerChecked = true
            }
            guard count <= Self.maximumPacketBytes else { next = .received(nil); continue }
            let payload = Data(packet[header.count..<count])
            let object = (try? JSONSerialization.jsonObject(with: payload)) is [String: Any]
            next = .received(object ? payload : nil)
        }
        guard case .received = next else { return }
        lock.lock()
        if !closed { status = next }
        lock.unlock()
    }

    private static func socketInfo(at path: String, privateOnly: Bool) -> stat? {
        var info = stat()
        guard Darwin.lstat(path, &info) == 0,
              info.st_mode & S_IFMT == S_IFSOCK, info.st_uid == geteuid(),
              !privateOnly || info.st_mode & 0o777 == privateMode else { return nil }
        return info
    }

    private static func bind(directory: URL, address: UnixAddress) -> Endpoint? {
        do { try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true) }
        catch { return nil }
        var directoryInfo = stat()
        guard Darwin.lstat(directory.path, &directoryInfo) == 0,
              directoryInfo.st_mode & S_IFMT == S_IFDIR, directoryInfo.st_uid == geteuid(),
              directoryInfo.st_mode & 0o022 == 0 else { return nil }

        let lockPath = directory.appendingPathComponent("native-live.lock").path
        let owner = Darwin.open(lockPath, O_RDWR | O_CREAT | O_NOFOLLOW | O_CLOEXEC, privateMode)
        guard owner >= 0 else { return nil }
        var owned = false
        defer { if !owned { _ = Darwin.close(owner) } }
        var lockInfo = stat()
        guard Darwin.fstat(owner, &lockInfo) == 0, lockInfo.st_mode & S_IFMT == S_IFREG,
              lockInfo.st_uid == geteuid(), lockInfo.st_mode & 0o777 == privateMode,
              flock(owner, LOCK_EX | LOCK_NB) == 0 else { return nil }

        // Only the owner may retire a stale socket. A different object at this
        // path can belong to an unrelated process or file and remains untouched.
        var existing = stat()
        if Darwin.lstat(address.path, &existing) == 0 {
            guard existing.st_mode & S_IFMT == S_IFSOCK, existing.st_uid == geteuid(),
                  Darwin.unlink(address.path) == 0 else { return nil }
        } else if errno != ENOENT {
            return nil
        }
        let descriptor = Darwin.socket(AF_UNIX, SOCK_DGRAM, 0)
        guard descriptor >= 0 else { return nil }
        defer { if !owned { _ = Darwin.close(descriptor) } }
        var sendBytes = Int32(maximumPacketBytes)
        // Darwin includes the source address in the receive-buffer charge.
        var receiveBytes = Int32(maximumPacketBytes + MemoryLayout<sockaddr_un>.size + 1)
        let optionSize = socklen_t(MemoryLayout<Int32>.size)
        guard Darwin.fcntl(descriptor, F_SETFD, FD_CLOEXEC) != -1,
              Darwin.fcntl(descriptor, F_SETFL, O_NONBLOCK) != -1,
              Darwin.setsockopt(descriptor, SOL_SOCKET, SO_SNDBUF, &sendBytes, optionSize) == 0,
              Darwin.setsockopt(descriptor, SOL_SOCKET, SO_RCVBUF, &receiveBytes, optionSize) == 0,
              address.withAddress({ Darwin.bind(descriptor, $0, $1) }) == 0 else { return nil }
        guard Darwin.chmod(address.path, privateMode) == 0,
              let info = socketInfo(at: address.path, privateOnly: true) else {
            if socketInfo(at: address.path, privateOnly: false) != nil { _ = Darwin.unlink(address.path) }
            return nil
        }
        owned = true
        return Endpoint(descriptor: descriptor, owner: owner, path: address.path, device: info.st_dev, inode: info.st_ino)
    }

    private struct Endpoint {
        let descriptor: Int32
        let owner: Int32
        let path: String
        let device: dev_t
        let inode: ino_t

        func close() {
            if let info = socketInfo(at: path, privateOnly: false), info.st_dev == device, info.st_ino == inode {
                _ = Darwin.unlink(path)
            }
            _ = Darwin.close(descriptor)
            _ = Darwin.close(owner)
        }
    }

    private struct UnixAddress {
        let path: String
        let length: socklen_t
        private let raw: sockaddr_un
        private let pathBytes: [UInt8]

        init?(_ path: String) {
            let bytes = Array(path.utf8) + [0]
            var raw = sockaddr_un()
            guard bytes.count <= MemoryLayout.size(ofValue: raw.sun_path), !bytes.dropLast().contains(0) else { return nil }
            let length = MemoryLayout<sockaddr_un>.offset(of: \.sun_path)! + bytes.count
            raw.sun_len = UInt8(length)
            raw.sun_family = sa_family_t(AF_UNIX)
            withUnsafeMutableBytes(of: &raw.sun_path) { $0.copyBytes(from: bytes) }
            self.raw = raw
            self.path = path
            self.length = socklen_t(length)
            self.pathBytes = bytes
        }

        func withAddress<Result>(_ operation: (UnsafePointer<sockaddr>, socklen_t) -> Result) -> Result {
            withUnsafePointer(to: raw) { pointer in
                pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { operation($0, length) }
            }
        }

        func matches(_ address: sockaddr_un) -> Bool {
            withUnsafeBytes(of: address.sun_path) { $0.prefix(pathBytes.count).elementsEqual(pathBytes) }
        }
    }
}
