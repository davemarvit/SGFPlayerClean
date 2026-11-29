import Foundation

/// Diagnostic provenance only. These clocks never renew evidence or a lease.
struct FileReadProvenance: Codable {
    var scheduledAtUptime:Double?
    var startedAtUptime:Double?
    var finishedAtUptime:Double?
    var inFlightScheduledAtUptime:Double?
}

/// A bounded file exchange: one read and one write may be in flight, with only
/// the newest pending write retained. Neither queue can block the caller or the
/// other queue. Values keep their original timestamps; this never renews a lease.
final class LatestFileExchange<Value>: @unchecked Sendable {
    private let lock=NSLock()
    private let reads=DispatchQueue(label:"PhysicalGo.bridgeRead",qos:.userInitiated)
    private let writes=DispatchQueue(label:"PhysicalGo.bridgeWrite",qos:.userInitiated)
    private let read:()->Data?
    private let write:(Value)throws->Void
    private let completed:(Value,Error?)->Void
    private var reading=false,writing=false
    private var snapshot:Data?
    private var provenance=FileReadProvenance()
    private var inFlightScheduledAt:Double?
    private var pending:Value?
    init(read:@escaping ()->Data?,write:@escaping (Value)throws->Void,
         completed:@escaping (Value,Error?)->Void) {
        self.read=read;self.write=write;self.completed=completed
    }
    /// The consumer must check the timestamp INSIDE this snapshot every time.
    /// A slow/failed read cannot make cached evidence fresh.
    func latest()->Data? {
        latestWithProvenance().data
    }
    func latestWithProvenance()->(data:Data?,provenance:FileReadProvenance) {
        lock.lock()
        let result=snapshot,start = !reading
        var observed=provenance
        observed.inFlightScheduledAtUptime=inFlightScheduledAt
        let scheduled=ProcessInfo.processInfo.systemUptime
        if start {inFlightScheduledAt=scheduled}
        reading=true;lock.unlock()
        if start {reads.async { [self] in
            let began=ProcessInfo.processInfo.systemUptime
            let value=read()
            let finished=ProcessInfo.processInfo.systemUptime
            lock.lock();snapshot=value;reading=false;inFlightScheduledAt=nil
            provenance=FileReadProvenance(scheduledAtUptime:scheduled,startedAtUptime:began,finishedAtUptime:finished)
            lock.unlock()
        }}
        return (result,observed)
    }
    func submit(_ value:Value) {
        lock.lock();pending=value
        let start = !writing;writing=true;lock.unlock()
        if start {writes.async { [self] in drain()}}
    }
    private func drain() {
        while true {
            lock.lock()
            guard let value=pending else {writing=false;lock.unlock();return}
            pending=nil;lock.unlock()
            do {try write(value);completed(value,nil)}
            catch {completed(value,error)}
        }
    }
}

/// One immutable diagnostic per guidance instance; encoding and filesystem IO
/// run off the caller. Later health/OFF samples cannot replace the first fault.
final class FirstHealthSnapshotWriter: @unchecked Sendable {
    enum Failure:Error {case snapshotTooLarge}
    /// Publish a complete file with an atomic, non-replacing hard link. Data's
    /// atomic and withoutOverwriting options cannot be combined on macOS.
    static func persist(_ data:Data,to destination:URL)throws {
        let directory=destination.deletingLastPathComponent()
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
        let temporary=directory.appendingPathComponent(".first-health-\(UUID().uuidString).tmp")
        defer {try? FileManager.default.removeItem(at:temporary)}
        try data.write(to:temporary,options:.withoutOverwriting)
        try FileManager.default.linkItem(at:temporary,to:destination)
    }
    private let lock=NSLock()
    private let queue=DispatchQueue(label:"PhysicalGo.firstHealthSnapshot",qos:.utility)
    private var submitted=false
    private let write:(Data)throws->Void
    private let completed:(Error?)->Void
    init(write:@escaping (Data)throws->Void,completed:@escaping (Error?)->Void={_ in}) {
        self.write=write;self.completed=completed
    }
    @discardableResult func submit(_ encode:@escaping ()throws->Data)->Bool {
        lock.lock()
        guard !submitted else {lock.unlock();return false}
        submitted=true;lock.unlock()
        queue.async { [self] in
            do {
                let data=try encode()
                guard data.count<=262144 else {throw Failure.snapshotTooLarge}
                try write(data);completed(nil)
            } catch {completed(error)}
        }
        return true
    }
}
