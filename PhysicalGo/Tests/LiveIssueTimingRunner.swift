import Foundation

@main struct LiveIssueTimingRunner {
    @MainActor static func main() {
        do {
            let checks = try LiveIssueTimingTests.run()
            print("PASS: \(checks) live-issue timing checks")
            let postHandChecks = try PostHandOrderTests.run()
            print("PASS: \(postHandChecks) post-hand ordered-stage and clock checks")
        } catch {
            fputs("FAIL: \(error.localizedDescription)\n", stderr)
            exit(1)
        }
    }
}
