import Foundation

/// One pending camera payload and one scheduled delivery per generation.
/// Producer work and consumer callbacks always run outside the lock. Taking a
/// payload releases the slot, so a producer racing an executing callback can
/// schedule exactly one successor rather than lose the newest camera frame.
final class LatestCameraDelivery<Value> {
    private let lock=NSLock()
    private var current:UInt64=0
    private var pending:Value?
    private var scheduled=false

    var generation:UInt64 {
        lock.lock();defer {lock.unlock()};return current
    }
    func invalidate() {
        lock.lock()
        let previous=pending
        current &+= 1;pending=nil;scheduled=false
        lock.unlock()
        withExtendedLifetime(previous) {}
    }
    /// True means the caller owns scheduling this generation's one callback.
    func offer(_ value:Value,generation:UInt64)->Bool {
        lock.lock()
        guard generation==current else {lock.unlock();return false}
        let previous=pending
        pending=value
        let needsCallback = !scheduled
        scheduled=true
        lock.unlock()
        withExtendedLifetime(previous) {}
        return needsCallback
    }
    func take(generation:UInt64)->Value? {
        lock.lock();defer {lock.unlock()}
        guard generation==current else {return nil}
        let value=pending
        pending=nil;scheduled=false
        return value
    }
}
