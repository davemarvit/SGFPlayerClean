import Foundation

/// Independent camera evidence for resuming from a take-back.
struct PhysicalAITakeBackEvidence {
    private(set) var status = ReviewBoardVerification.Status.waitingForCamera
    private(set) var authority: PhysicalGuidanceCoordinator.TakeBackAuthority?
    private(set) var lastCapture: Double?
    private var firstMatch: Double?
    private var count = 0

    @MainActor mutating func observe(readings: [Occupancy], target: [Occupancy],
                          authority: PhysicalGuidanceCoordinator.TakeBackAuthority, stamp: Double) {
        if self.authority != authority { self = Self() }
        if let lastCapture, stamp <= lastCapture { return }
        if let lastCapture, stamp - lastCapture > PhysicalAI.stablePositionMaximumGap { self = Self() }
        self.authority = authority
        lastCapture = stamp
        let comparison = ReviewBoardVerification.status(readings, target: target, requiredClear: Set(target.indices))
        guard comparison == .ready else {
            status = comparison
            firstMatch = nil
            count = 0
            return
        }
        let first = firstMatch ?? stamp
        firstMatch = first
        count += 1
        status = count >= PhysicalAI.stablePositionFrameCount && stamp - first >= PhysicalAI.stablePositionSpan ? .ready : .checking
    }
}
