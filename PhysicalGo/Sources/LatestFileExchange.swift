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
    private let pollingInterval:Double?
    private var poller:DispatchSourceTimer?
    private var readEpoch=0,readActive=true,closed=false
    private var reading=false,writing=false
    private var snapshot:Data?
    private var provenance=FileReadProvenance()
    private var inFlightScheduledAt:Double?
    private var pending:Value?
    init(pollingInterval:Double?=nil,read:@escaping ()->Data?,write:@escaping (Value)throws->Void,
         completed:@escaping (Value,Error?)->Void) {
        precondition(pollingInterval.map {$0.isFinite && $0>0} ?? true)
        self.pollingInterval=pollingInterval
        self.read=read;self.write=write;self.completed=completed
    }
    deinit {poller?.cancel()}
    /// Stop acquisition and invalidate an in-flight result. Blocking filesystem
    /// IO cannot be cancelled, but it cannot publish or start another read after
    /// this boundary. Resume still waits for that sole in-flight read to return.
    func stopReading() {
        lock.lock();readActive=false;readEpoch+=1;snapshot=nil;provenance=FileReadProvenance()
        let timer=poller;poller=nil;lock.unlock();timer?.cancel()
    }
    func resumeReading() {
        lock.lock();if !closed {readActive=true};lock.unlock()
    }
    func close() {
        lock.lock();closed=true;pending=nil;lock.unlock();stopReading()
    }
    /// The consumer must check the timestamp INSIDE this snapshot every time.
    /// A slow/failed read cannot make cached evidence fresh.
    func latest()->Data? {
        latestWithProvenance().data
    }
    func latestWithProvenance()->(data:Data?,provenance:FileReadProvenance) {
        lock.lock()
        let result=snapshot
        var observed=provenance
        observed.inFlightScheduledAtUptime=inFlightScheduledAt
        // Poll independently of consumer/UI ticks at the existing live camera
        // cadence. The serial timer queue coalesces missed firings; requestRead
        // additionally permits only one read, never a queue of catch-up work.
        if let interval=pollingInterval,readActive,!closed,poller==nil {
            let timer=DispatchSource.makeTimerSource(queue:reads)
            timer.schedule(deadline:.now(),repeating:interval)
            timer.setEventHandler { [weak self] in self?.requestRead() }
            poller=timer;timer.resume()
        }
        let manual=pollingInterval==nil
        lock.unlock()
        if manual {requestRead()}
        return (result,observed)
    }
    private func requestRead() {
        lock.lock()
        guard readActive,!closed,!reading else {lock.unlock();return}
        let epoch=readEpoch,scheduled=ProcessInfo.processInfo.systemUptime
        reading=true;inFlightScheduledAt=scheduled;lock.unlock()
        reads.async { [self] in
            lock.lock();let allowed=readActive && !closed && epoch==readEpoch;lock.unlock()
            guard allowed else {
                lock.lock();reading=false;inFlightScheduledAt=nil;lock.unlock();return
            }
            let began=ProcessInfo.processInfo.systemUptime
            let value=read()
            let finished=ProcessInfo.processInfo.systemUptime
            lock.lock()
            if readActive,!closed,epoch==readEpoch {
                snapshot=value
                provenance=FileReadProvenance(scheduledAtUptime:scheduled,startedAtUptime:began,finishedAtUptime:finished)
            }
            reading=false;inFlightScheduledAt=nil
            lock.unlock()
        }
    }
    func submit(_ value:Value) {
        lock.lock();guard !closed else {lock.unlock();return};pending=value
        let start = !writing;writing=true;lock.unlock()
        if start {writes.async { [self] in drain()}}
    }
    /// Revocation removes work that has not entered the serial writer. A write
    /// already in flight finishes before its replacement OFF, never after it.
    /// Its original epoch and expiry remain independently checked by the host.
    func discardPendingWrite() {
        lock.lock();pending=nil;lock.unlock()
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
