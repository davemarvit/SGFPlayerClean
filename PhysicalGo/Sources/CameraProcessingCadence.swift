import Foundation

/// Camera sampling policy, independent of capture hardware and UI timers.
/// Clock snapshots are advanced on a copy so crossing five seconds does not
/// depend on the next main-thread clock publication arriving in time.
struct CameraProcessingCadence {
    static func interval(clock:LocalClockEngine?,at now:Double,laserGuidance:Bool=false)->Double {
        guard now.isFinite else {return 0.2}
        // The optical feedback stream needs fresh frames throughout AI play,
        // including dark preparation. Recognition still retains only one latest input.
        if laserGuidance {return 0.1}
        guard var clock,clock.running,now.isFinite else {return 0.2}
        clock.advance(to:now)
        guard clock.running else {return 0.2}
        let remaining=(clock.blackToPlay ? clock.black:clock.white).remaining
        return remaining<=5+1e-9 ? 0.1:0.2
    }

    // A single slow optional copy need not suppress several subsequent
    // checks if the next healthy primary has already met the capture budget.
    static func recoveredAfterOverrun(primaryBegan:Double,finished:Double)->Bool {
        (0...0.033).contains(finished-primaryBegan)
    }

    private var next:Double?
    private var last:Double?
    private var lastCapture:Double?
    private var interval=0.2
    private var supplementalClaimed=false

    /// One optional exposure between 10 Hz primaries. An exposure can be
    /// well separated even when the delegate callbacks arrive in a burst.
    func supplementalDeadline(at now:Double,capturedAt:Double,recheck:Bool=false)->Double? {
        // Allow 33 ms for the copy and full feed check, followed by the
        // existing 6 ms primary reserve. Build 367 measured 31.3 ms at p95.
        guard interval==0.1,(!supplementalClaimed || recheck),let last,let lastCapture,let next,
              capturedAt>lastCapture,capturedAt<=now,
              (recheck || capturedAt>=lastCapture+0.030 || now>=last+0.030),
              now<next-0.039 else {return nil}
        return next-0.006
    }

    // A new AI point needs fresh safety observations before the driver
    // reports first light. Spend at most one spare slot per primary period.
    // An exposure arriving after the old copy cutoff can still be useful.
    // Keep the regular schedule and never extend a capture's lifetime.
    func approachRefresh(at now:Double,capturedAt capture:Double)->Bool {
        guard interval==0.1,!supplementalClaimed,let last,let lastCapture,let next,
              now.isFinite,capture.isFinite,lastCapture<=last,now>last,now<next,
              (0..<0.110).contains(now-capture) else {return false}
        return capture>=lastCapture+0.050
    }

    /// Advance a primary when the previous exposure already arrived late
    /// and the normal optional slot was missed. This consumes that slot.
    /// Admission still performs the full copy, health, Vision and scope checks.
    mutating func advanceApproach(at now:Double,capturedAt capture:Double)->Bool {
        guard interval==0.1,!supplementalClaimed,let last,let lastCapture,let next,
              now.isFinite,capture.isFinite,now<next,now>=next-0.039,
              now-last>=0.039,last-lastCapture>=0.060,
              capture-lastCapture>=0.075,(0..<0.110).contains(now-capture) else {return false}
        // Rephase, never queue a catch-up primary or extra work in the
        // advanced period. This cannot buy more time for an old grant.
        self.last=now;self.lastCapture=capture;self.next=now+interval
        supplementalClaimed=true
        return true
    }

    // Only the established stationary lane can spend this slot. Measure
    // spacing from original presentations, even when delivery is bursty.
    // The ordinary image/recognition schedule keeps its phase and priority.
    private var refreshedStationary=false
    mutating func claimStationaryRefresh(at now:Double,capturedAt capture:Double)->Bool {
        guard interval==0.1,!refreshedStationary,let last,let lastCapture,let next,
              now.isFinite,capture.isFinite,now>last,now<next,lastCapture<=last,
              capture>=lastCapture+interval/2,capture<=now,
              now-capture<CameraFrameTimestamp.safetyMaximumAge else {return false}
        refreshedStationary=true
        return true
    }

    mutating func submittedSupplemental() {
        supplementalClaimed=true
    }

    /// Keep a fixed sampling schedule despite camera timestamp jitter. Missed
    /// slots are skipped, never queued for catch-up. A rate change takes effect
    /// relative to the last delivered frame rather than restarting the phase.
    mutating func accept(at now:Double,interval requested:Double,capturedAt:Double?=nil)->Bool {
        guard now.isFinite,last.map({now>$0}) ?? true else {return false}
        let requested=requested==0.1 ? 0.1:0.2
        if requested != interval {
            interval=requested;next=last.map{$0+interval}
        }
        guard next.map({now+1e-7 >= $0}) ?? true else {return false}
        let due=next ?? now
        next=due+(floor(max(0,now-due)/interval)+1)*interval
        // Rounding at an exact deadline must not leave another slot due now.
        if next!<=now+1e-7 {next! += interval}
        last=now;lastCapture=capturedAt;supplementalClaimed=false;refreshedStationary=false
        return true
    }
}

/// Owned by the serial capture queue. A job holds the active token until
/// delivery or refusal. Only a waiting exposure can be replaced.
struct LatestSafetyWork<Value> {
    private var active:UInt64?
    private var pending:Value?
    private var latest = -Double.infinity
    private var serial:UInt64=0

    mutating func reset() {
        active=nil;pending=nil;latest = -.infinity
    }
    mutating func offer(_ value:Value,capturedAt:Double)->(UInt64,Value)? {
        guard capturedAt.isFinite,capturedAt>latest else {return nil}
        latest=capturedAt
        if active != nil {pending=value;return nil}
        return start(value)
    }
    mutating func finished(_ token:UInt64)->(UInt64,Value)? {
        guard active==token else {return nil}
        active=nil
        guard let next=pending else {return nil}
        pending=nil
        return start(next)
    }
    private mutating func start(_ value:Value)->(UInt64,Value) {
        serial &+= 1
        active=serial
        return (serial,value)
    }
}
