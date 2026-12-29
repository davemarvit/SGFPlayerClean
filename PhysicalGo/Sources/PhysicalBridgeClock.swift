import Foundation
import Darwin

/// Only for cross-process guidance and camera timestamps. The paired launcher
/// freezes the origin before starting any participant. Calendar dates, game
/// clocks and logs are separate. Raw continuous time includes sleep and avoids calendar corrections.
enum PhysicalBridgeClock {
    static let origin = ProcessInfo.processInfo.environment["PHYSICAL_GO_CLOCK_ORIGIN_US"]
    private static let epoch: Double? = {
        guard let origin else { return nil }
        // Mixed clock sources must fail before any timestamp can be trusted.
        let prefix = "raw1:"
        let digits = origin.dropFirst(prefix.count)
        guard origin.hasPrefix(prefix), digits.utf8.count == 16,
              let us = UInt64(digits), String(us) == digits else {
            fatalError("Invalid guidance clock origin")
        }
        return Double(us) / 1_000_000
    }()

    static func now() -> Double {
        guard let epoch else { return Date().timeIntervalSince1970 }
        return epoch + Double(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)) / 1_000_000_000
    }
}
