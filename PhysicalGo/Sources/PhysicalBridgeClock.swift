import Foundation
import Darwin

/// Only for cross-process guidance and camera timestamps. The paired launcher
/// freezes the origin before starting any participant. Calendar dates, game
/// clocks and logs are separate. CLOCK_MONOTONIC includes sleep on macOS.
enum PhysicalBridgeClock {
    static let origin = ProcessInfo.processInfo.environment["PHYSICAL_GO_CLOCK_ORIGIN_US"]
    private static let epoch: Double? = {
        guard let origin else { return nil }
        guard let us = UInt64(origin), origin.utf8.count == 16, String(us) == origin else {
            fatalError("Invalid guidance clock origin")
        }
        return Double(us) / 1_000_000
    }()

    static func now() -> Double {
        guard let epoch else { return Date().timeIntervalSince1970 }
        return epoch + Double(clock_gettime_nsec_np(CLOCK_MONOTONIC)) / 1_000_000_000
    }
}
