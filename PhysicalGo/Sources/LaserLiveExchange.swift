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
    private let recoveryHint:(()->Void)?

    typealias ImageProvider = () -> (Data,Data,()->Bool)?
    private let imageQueue = DispatchQueue(label:"PhysicalGo.imageSocket",qos:.userInitiated)
    private var imageListener:DispatchSourceRead?
    private var readers=[Int32:DispatchSourceRead]()
    private var imagesClosed=false
    // Only the original, general safety publication is admissible here.
    // A stationary renewal, bulk frame or status cannot stand in for it.
    private var observedRequest:Data?
    private var observedSafety:Data?
    private let witness = Witness()


    init?(directory: URL, imageProvider:ImageProvider? = nil, recoveryHint:(()->Void)? = nil) {
        self.recoveryHint=recoveryHint
        guard directory.isFileURL,
              let local = UnixAddress(directory.appendingPathComponent("native-live.sock").path),
              let peer = UnixAddress(directory.appendingPathComponent("host-live.sock").path) else { return nil }
        self.peer = peer
        if imageProvider != nil {
            witness.start(directory) { [weak self] in self?.snapshot() }
        }
        queue.async { [weak self] in self?.open(directory: directory, local: local, images:imageProvider) }
    }

    deinit {
        witness.stop()
        source?.cancel()
        imageListener?.cancel()
        for reader in readers.values {reader.cancel()}
    }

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
        if !closed {
            if channel == .request { observedRequest = fits ? payload:nil }
            if channel == .safety { observedSafety = fits ? payload:nil }
        }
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
        witness.stop()
        // The image socket never waits on the control or safety queue.
        imageQueue.async { [weak self] in self?.stopImages() }
    }

    private func snapshot() -> (Data,Data)? {
        lock.lock()
        defer { lock.unlock() }
        guard !closed, let observedRequest, let observedSafety else {return nil}
        return (observedRequest,observedSafety)
    }

    /// Independent read-only trial endpoint. No camera callback performs
    /// I/O here. No cursor, disk mirror, PNG queue, timer or replay history.
    /// Each W gets the latest two original publications. The observer must
    /// check their scope and separate deadlines against its own trial feed.
    private final class Witness: @unchecked Sendable {
        typealias Snapshot = () -> (Data,Data)?
        private let queue = DispatchQueue(label:"PhysicalGo.trialWitness",qos:.userInitiated)
        private var listener:DispatchSourceRead?
        private var clients=[Int32:DispatchSourceRead]()

        func start(_ directory:URL, snapshot:@escaping Snapshot) {
            queue.async { [self] in
                guard let address=UnixAddress(directory.appendingPathComponent("witness.sock").path),
                      let endpoint=LaserLiveExchange.bind(directory:directory,address:address,stream:true,witness:true)
                else {return}
                let fd=endpoint.descriptor
                guard Darwin.listen(fd,2)==0 else {endpoint.close();return}
                let source=DispatchSource.makeReadSource(fileDescriptor:fd,queue:queue)
                source.setCancelHandler {endpoint.close()}
                source.setEventHandler { [weak self] in self?.accept(fd,snapshot) }
                listener=source
                source.activate()
            }
        }

        func stop() {
            queue.async { [self] in
                listener?.cancel()
                listener=nil
                for reader in clients.values {reader.cancel()}
                clients.removeAll()
            }
        }

        private func accept(_ fd:Int32,_ snapshot:@escaping Snapshot) {
            guard listener != nil else {return}
            let client=Darwin.accept(fd,nil,nil)
            guard client>=0 else {return}
            var uid:uid_t=0,gid:gid_t=0,yes:Int32=1,size:Int32=32768
            let n=socklen_t(MemoryLayout<Int32>.size)
            guard clients.count<2,getpeereid(client,&uid,&gid)==0,uid==geteuid(),
                  fcntl(client,F_SETFD,FD_CLOEXEC) != -1,fcntl(client,F_SETFL,O_NONBLOCK) != -1,
                  setsockopt(client,SOL_SOCKET,SO_NOSIGPIPE,&yes,n)==0,
                  setsockopt(client,SOL_SOCKET,SO_SNDBUF,&size,n)==0 else {
                _=Darwin.close(client);return
            }
            let source=DispatchSource.makeReadSource(fileDescriptor:client,queue:queue)
            source.setCancelHandler { _=Darwin.close(client) }
            source.setEventHandler { [weak self] in
                guard let self, self.clients[client] != nil else {return}
                var op:UInt8=0
                let count=Darwin.recv(client,&op,1,0)
                if count<0 && (errno==EAGAIN || errno==EINTR) {return}
                guard count==1,op==87,let (request,safety)=snapshot() else {
                    self.clients.removeValue(forKey:client)?.cancel()
                    return
                }
                var data=Data("PGW1".utf8)
                for length in [request.count,safety.count] {
                    withUnsafeBytes(of:UInt32(length).bigEndian) {data.append(contentsOf:$0)}
                }
                data.append(request)
                data.append(safety)
                // A blocked or partial response invalidates this connection.
                let sent=data.withUnsafeBytes {Darwin.send(client,$0.baseAddress,$0.count,0)}
                if sent != data.count {self.clients.removeValue(forKey:client)?.cancel()}
            }
            clients[client]=source
            source.activate()
        }
    }

    private static func header(_ channel: Channel) -> Data {
        Data("PG1\n\(channel.rawValue)\n".utf8)
    }

    private func open(directory: URL, local: UnixAddress, images:ImageProvider?) {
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
            if let images {
                imageQueue.async { [weak self] in self?.listenForImages(directory,images) }
            }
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
        var hint=false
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
            hint=false
            guard count <= Self.maximumPacketBytes else { next = .received(nil); continue }
            let payload = Data(packet[header.count..<count])
            let object = (try? JSONSerialization.jsonObject(with: payload)) as? [String:Any]
            next = .received(object != nil ? payload : nil)
            // Only the last authenticated payload in this drain can signal.
            // No status bytes or authority are forwarded by this hint.
            if let state=object?["state"] as? String {
                hint=state=="holding" || (state=="transitioning" && object?["reasonCode"] as? String=="camera_frame_stale")
            }
        }
        guard case .received = next else { return }
        lock.lock()
        let notify = !closed && hint
        if !closed { status = next }
        lock.unlock()
        if notify {recoveryHint?()}
    }

    private static func socketInfo(at path: String, privateOnly: Bool) -> stat? {
        var info = stat()
        guard Darwin.lstat(path, &info) == 0,
              info.st_mode & S_IFMT == S_IFSOCK, info.st_uid == geteuid(),
              !privateOnly || info.st_mode & 0o777 == privateMode else { return nil }
        return info
    }

    private static func bind(directory: URL, address: UnixAddress, stream:Bool = false, witness:Bool = false) -> Endpoint? {
        do { try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true) }
        catch { return nil }
        var directoryInfo = stat()
        guard Darwin.lstat(directory.path, &directoryInfo) == 0,
              directoryInfo.st_mode & S_IFMT == S_IFDIR, directoryInfo.st_uid == geteuid(),
              directoryInfo.st_mode & 0o022 == 0 else { return nil }

        let lockPath = directory.appendingPathComponent(witness ? "witness.lock":(stream ? "images.lock":"native-live.lock")).path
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
        let descriptor = Darwin.socket(AF_UNIX, stream ? SOCK_STREAM:SOCK_DGRAM, 0)
        guard descriptor >= 0 else { return nil }
        defer { if !owned { _ = Darwin.close(descriptor) } }
        var sendBytes = Int32(maximumPacketBytes)
        // Darwin includes the source address in the receive-buffer charge.
        // A renewal and the periodic publisher can arrive before the queue runs.
        // Match the host's bounded burst capacity for datagrams only. The
        // packet limit, original timestamps and latest-status drain stay fixed.
        let packets = stream ? 1 : 8
        var receiveBytes = Int32(packets * (maximumPacketBytes + MemoryLayout<sockaddr_un>.size + 1))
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

    // The control socket carries no image bytes. A private stream client
    // requests the current manifest (N), then optionally its exact PNG (P).
    // No history or FIFO. Another N releases the previous selection.
    private func stopImages() {
        imagesClosed=true
        imageListener?.cancel()
        imageListener=nil
        for reader in readers.values {reader.cancel()}
        readers.removeAll()
    }
    private func listenForImages(_ directory:URL,_ provider:@escaping ImageProvider) {
        guard !imagesClosed,
              let local=UnixAddress(directory.appendingPathComponent("images.sock").path),
              let endpoint=Self.bind(directory:directory,address:local,stream:true) else {return}
        guard Darwin.listen(endpoint.descriptor,4)==0 else {endpoint.close();return}
        let listener=DispatchSource.makeReadSource(fileDescriptor:endpoint.descriptor,queue:imageQueue)
        listener.setCancelHandler {endpoint.close()}
        listener.setEventHandler { [weak self] in self?.acceptImageClient(endpoint.descriptor,provider) }
        imageListener=listener
        listener.activate()
    }
    private func acceptImageClient(_ fd:Int32,_ provider:@escaping ImageProvider) {
        let client=Darwin.accept(fd,nil,nil)
        guard client>=0 else {return}
        var uid:uid_t=0,gid:gid_t=0,yes:Int32=1,buffer:Int32=256*1024
        let size=socklen_t(MemoryLayout<Int32>.size)
        guard !imagesClosed,readers.count<4,getpeereid(client,&uid,&gid)==0,uid==geteuid(),
              fcntl(client,F_SETFD,FD_CLOEXEC) != -1,fcntl(client,F_SETFL,O_NONBLOCK) != -1,
              setsockopt(client,SOL_SOCKET,SO_NOSIGPIPE,&yes,size)==0,
              setsockopt(client,SOL_SOCKET,SO_SNDBUF,&buffer,size)==0 else {
            _=Darwin.close(client);return
        }
        let reader=DispatchSource.makeReadSource(fileDescriptor:client,queue:imageQueue)
        let cursor=ImageCursor()
        reader.setCancelHandler { _=Darwin.close(client) }
        reader.setEventHandler { [weak self] in
            guard let self,!self.imagesClosed else {return}
            if !cursor.service(client,provider) {self.readers.removeValue(forKey:client)?.cancel()}
        }
        readers[client]=reader
        reader.activate()
    }

    private final class ImageCursor {
        private var selection:(Data,Data,()->Bool)?
        func service(_ fd:Int32,_ provider:ImageProvider)->Bool {
            var op:UInt8=0
            let count=Darwin.recv(fd,&op,1,0)
            if count<0 && (errno==EAGAIN || errno==EINTR) {return true}
            guard count==1 else {return false}
            let deadline=ProcessInfo.processInfo.systemUptime+0.6
            if op==78 { // N
                selection=provider()
                guard let (manifest,png,valid)=selection,valid(),manifest.count<=262144,
                      png.count<=33554432 else {return false}
                var header=Data("PGI1".utf8)
                for length in [manifest.count,png.count] {
                    withUnsafeBytes(of:UInt32(length).bigEndian) {header.append(contentsOf:$0)}
                }
                header.append(manifest)
                return sendAll(header,fd,deadline)
            }
            guard op==80,let (_,png,valid)=selection,valid() else {return false}
            selection=nil
            // Invalidate a transfer straddling stream reset or bulk suspension.
            return sendAll(png,fd,deadline) && valid() && sendAll(Data([1]),fd,deadline)
        }
        private func sendAll(_ data:Data,_ fd:Int32,_ deadline:Double)->Bool {
            data.withUnsafeBytes { raw in
                guard let base=raw.baseAddress else {return false}
                var offset=0
                while offset<raw.count {
                    let left=deadline-ProcessInfo.processInfo.systemUptime
                    guard left>0 else {return false}
                    let n=Darwin.send(fd,base.advanced(by:offset),raw.count-offset,0)
                    if n>0 {offset+=n;continue}
                    if n<0 && errno==EINTR {continue}
                    guard n<0 && errno==EAGAIN else {return false}
                    var p=pollfd(fd:fd,events:Int16(POLLOUT),revents:0)
                    if Darwin.poll(&p,1,Int32(ceil(left*1000)))<=0 {return false}
                }
                return true
            }
        }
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
