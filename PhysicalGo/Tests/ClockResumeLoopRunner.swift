import Foundation

@main struct ClockResumeLoopRunner {
    @MainActor static func main() throws {
        let checks = try ClockResumeLoopTests.run()
        print("PASS: \(checks) headless clock-resume checks")
        let exportChecks = try PreReviewClockExportTests.run()
        print("PASS: \(exportChecks) pre-review SGF export checks")
    }
}
