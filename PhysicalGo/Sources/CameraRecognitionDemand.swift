/// Recognition demand for an individual recorder consumer. The caller owns
/// evidence freshness, event resolution and the decision to use this advice.
struct CameraRecognitionDemand: Sendable {
    enum Decision: Equatable, Sendable {
        case foreground
        case consumerDeadline
        case mayDefer
    }

    // The recorder currently treats gaps over 1.5 seconds as interruptions.
    // Reserve room for the next exposure while the input cadence is continuous.
    private static let maximumExposureGap = 0.5
    private static let fullDeliveryInterval = 0.9

    private var lastExposure: Double?
    private var lastFullDelivery: Double?

    /// Use one monotonic time domain for offers and their delivery receipts.
    /// Supply quiet evidence for the current exposure and a resolved foreground.
    mutating func offer(at now: Double, quiet: Bool, foregroundResolved: Bool) -> Decision {
        guard now.isFinite, now >= 0, lastExposure.map({ now > $0 }) ?? true else {
            return .foreground
        }
        let continuous = lastExposure.map { now <= $0 + Self.maximumExposureGap } ?? false
        lastExposure = now
        guard continuous, quiet, foregroundResolved else {
            lastFullDelivery = nil
            return .foreground
        }
        guard let lastFullDelivery, now < lastFullDelivery + Self.fullDeliveryInterval else {
            return .consumerDeadline
        }
        return .mayDefer
    }

    /// Record only a full delivery from the current offer. A retired worker
    /// cannot extend the interval by reporting an older exposure.
    mutating func didDeliver(at now: Double) {
        guard now == lastExposure else { return }
        lastFullDelivery = now
    }

    /// A hand, stream change or other interruption revokes prior continuity.
    mutating func interrupt() {
        lastExposure = nil
        lastFullDelivery = nil
    }
}
