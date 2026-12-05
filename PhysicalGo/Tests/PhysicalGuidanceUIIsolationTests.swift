import Foundation
import CoreGraphics

/// Runs the automatic production bridge against a fake host in a temporary
/// directory. An actual main-thread stall must never interrupt a fresh lease.
@main struct PhysicalGuidanceUIIsolationTests {
    private static let cameraContext = "ui-isolation-synthetic-camera"
    private static let expectedLease = 0.600

    private static var uptime: Double { ProcessInfo.processInfo.systemUptime }
    private static var wall: Double { Date().timeIntervalSince1970 }

    private struct FixtureFailure: Error, CustomStringConvertible {
        let description: String
        var evidence: FailureEvidence?
    }

    private struct HostObservation: Encodable {
        let uptime: Double
        let wall: Double
        let request: PhysicalLaserGuidance.Request
        let safety: PhysicalLaserFrameBroker.SafetyManifest?
    }

    private struct FailureEvidence: Encodable {
        let reason: String
        let blockedFromUptime: Double
        let blockedUntilUptime: Double
        let handAtUptime: Double
        let revocationAtUptime: Double
        let previous: HostObservation?
        let firstFailure: HostObservation
    }

    /// Confined to its serial queue. Reads actual wire requests and stays live
    /// throughout the UI stall. The fixture cannot assert physical light.
    private final class FakeHost: @unchecked Sendable {
        private let queue = DispatchQueue(label: "PhysicalGo.tests.ui-isolation.host", qos: .userInitiated)
        private let requestURL: URL
        private let statusURL: URL
        private let safetyURL: URL
        private var timer: DispatchSourceTimer?
        private var observations: [HostObservation] = []
        private var errors: [String] = []

        init(directory: URL, safetyDirectory: URL) {
            requestURL = directory.appendingPathComponent("request.json")
            statusURL = directory.appendingPathComponent("status.json")
            safetyURL = safetyDirectory.appendingPathComponent("safety.json")
        }

        func start() {
            queue.sync {
                let timer = DispatchSource.makeTimerSource(queue: queue)
                timer.schedule(deadline: .now(), repeating: .milliseconds(20), leeway: .milliseconds(2))
                timer.setEventHandler { [weak self] in self?.poll() }
                self.timer = timer
                timer.resume()
            }
        }

        func stop() {
            queue.sync { timer?.cancel(); timer = nil }
        }

        private func poll() {
            guard let data = try? Data(contentsOf: requestURL) else { return }
            do {
                let request = try JSONDecoder().decode(PhysicalLaserGuidance.Request.self, from: data)
                let safety = try? Data(contentsOf: safetyURL)
                let verdict = try safety.map { try JSONDecoder().decode(PhysicalLaserFrameBroker.SafetyManifest.self, from: $0) }
                let now = PhysicalGuidanceUIIsolationTests.wall
                observations.append(.init(uptime: PhysicalGuidanceUIIsolationTests.uptime, wall: now,
                    request: request, safety: verdict))
                let point = request.action == "point" && now < request.expiresAtUnix
                let status = PhysicalLaserGuidance.DriverStatus(
                    schemaVersion: request.schemaVersion, producer: request.producer, sequence: request.sequence,
                    updatedAtUnix: now, mode: "simulation", state: point ? "approaching" : "off",
                    laserOn: false, offSinceUnix: point ? nil : now - 1, detail: "Offline fake host")
                try JSONEncoder().encode(status).write(to: statusURL, options: .atomic)
            } catch {
                errors.append(String(describing: error))
            }
        }

        func snapshot() throws -> [HostObservation] {
            try queue.sync {
                if let error = errors.first { throw FixtureFailure(description: "Fake host I/O: \(error)") }
                return observations
            }
        }
    }

    private struct CaptureObservations {
        var timestamps: [Double] = []
        var hand: Double?
        var revocation: Double?
    }

    /// Configured before capture starts. The timer and stimulus observations
    /// share the capture queue, just as detached production frames do.
    private final class CaptureFeed: @unchecked Sendable {
        private let queue = DispatchQueue(label: "PhysicalGo.tests.ui-isolation.camera", qos: .userInitiated)
        private let camera = CameraCapture()
        private let image: CGImage
        private let guidance: PhysicalLaserGuidance
        private let broker: PhysicalLaserFrameBroker
        private let calibration: BoardCalibration
        private var timer: DispatchSourceTimer?
        private var observations = CaptureObservations()
        @MainActor private(set) var mainDeliveries = 0

        @MainActor init(image: CGImage, guidance: PhysicalLaserGuidance, lane: CameraSafetyLane,
                        calibration: BoardCalibration) {
            self.image = image
            self.guidance = guidance
            self.broker = guidance.frames
            self.calibration = calibration
            camera.configureSafetyLane(lane)
            camera.onScopedFrame = { [weak self] _, _, _ in self?.mainDeliveries += 1 }
        }

        func start() {
            queue.sync {
                let timer = DispatchSource.makeTimerSource(queue: queue)
                timer.schedule(deadline: .now(), repeating: .milliseconds(100), leeway: .milliseconds(2))
                timer.setEventHandler { [weak self] in self?.capture() }
                self.timer = timer
                timer.resume()
            }
        }

        func stop() -> CaptureObservations {
            queue.sync {
                timer?.cancel()
                timer = nil
                return observations
            }
        }

        private func capture() {
            let timestamp = PhysicalGuidanceUIIsolationTests.captureTimestamp()
            observations.timestamps.append(timestamp.capturedAt)
            camera.offerDetachedFrame(image, timestamp: timestamp)
        }

        func scheduleInterruption() {
            queue.asyncAfter(deadline: .now() + 2.25) { [self] in
                guard timer != nil else { return }
                let timestamp = PhysicalGuidanceUIIsolationTests.captureTimestamp()
                let now = PhysicalGuidanceUIIsolationTests.uptime
                let frame = broker.frame(capturedAt: timestamp.capturedAt, timestamp: timestamp,
                    now: now, wall: PhysicalGuidanceUIIsolationTests.wall)
                // Inject the verdict at the same control entry point as the
                // pixel worker. Hand classification is outside this assertion.
                let hand = CameraAnalysisPipeline.CameraSafety(aligned: calibration,
                    handObstructed: true, exposureFailure: false, lightingBlocked: false)
                observations.hand = now
                guidance.receiveSafety(frame: frame, evidence: hand,
                    context: PhysicalGuidanceUIIsolationTests.cameraContext, alignmentNeedsRecovery: false)
            }
            queue.asyncAfter(deadline: .now() + 2.85) { [self] in
                guard timer != nil else { return }
                observations.revocation = PhysicalGuidanceUIIsolationTests.uptime
                guidance.invalidateWorkerCamera()
            }
        }
    }

    private static func captureTimestamp() -> CameraFrameTimestamp {
        let now = uptime
        let captured = now - 0.005
        return .init(capturedAt: captured, arrivedAt: now, source: "cameraPresentation", presentationSeconds: captured)
    }

    @MainActor private static func waitForPoint(
        host: FakeHost, after: Double = 0, admitTarget: (HostObservation) -> Void = { _ in }
    ) async throws -> PhysicalLaserGuidance.Request {
        let deadline = uptime + 3
        repeat {
            if let sample = try host.snapshot().last {
                let request = sample.request
                if request.action == "point", request.sentAtUnix > after, wall < request.expiresAtUnix {
                    return request
                }
                admitTarget(sample)
            }
            try await Task.sleep(nanoseconds: 20_000_000)
        } while uptime < deadline
        let last = try host.snapshot().last
        let safety = last?.safety.map { "frame \($0.frame.frameID), hand \(String(describing: $0.handObstructed)), alignment \($0.alignmentValid)" } ?? "none"
        throw FixtureFailure(description: "Fixture did not reach a fresh point request (last action: \(last?.request.action ?? "none"), last safety: \(safety))")
    }

    @MainActor private static func blockMain(for duration: Double, starting: () -> Void) -> ClosedRange<Double> {
        precondition(Thread.isMainThread)
        let start = uptime
        starting()
        Thread.sleep(forTimeInterval: duration)
        return start...uptime
    }

    @MainActor static func main() async {
        do { try await exercise() }
        catch let failure as FixtureFailure {
            FileHandle.standardError.write(Data("FAIL: \(failure)\n".utf8))
            if let evidence = failure.evidence {
                do {
                    let artifact = try TestArtifacts.file("guidance-ui-isolation-failure-\(UUID()).json")
                    let encoder = JSONEncoder()
                    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
                    try encoder.encode(evidence).write(to: artifact, options: .atomic)
                    FileHandle.standardError.write(Data("First failure samples: \(artifact.path)\n".utf8))
                } catch {
                    FileHandle.standardError.write(Data("Could not preserve first failure samples: \(error)\n".utf8))
                }
            }
            exit(1)
        }
        catch {
            FileHandle.standardError.write(Data("FAIL: \(error)\n".utf8))
            exit(1)
        }
    }

    @MainActor private static func exercise() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("guidance-ui-isolation-\(UUID())")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        let broker = PhysicalLaserFrameBroker(directory: directory.appendingPathComponent("frames"), qualificationLoss: nil)
        let host = FakeHost(directory: directory, safetyDirectory: broker.directory)
        host.start()
        defer { host.stop() }

        let guidance = PhysicalLaserGuidance(directory: directory, automatic: true, frameBroker: broker)
        let boardSize = 9
        let target = PhysicalLaserGuidance.Target(source: "ai", session: UUID(), moveNumber: 8, size: boardSize,
            row: 2, col: 6, black: false, decisionReceivedAtUnix: wall)
        guidance.setPlaySession(.init(source: target.source, session: target.session, size: target.size))
        guidance.setTarget(target)
        guidance.setEnabled(true)
        defer { guidance.setEnabled(false) }

        let calibration = BoardCalibration(size: boardSize, corners: [
            .init(x: 0.1, y: 0.1), .init(x: 0.9, y: 0.1), .init(x: 0.9, y: 0.9), .init(x: 0.1, y: 0.9)
        ])!
        let bitmap = CGContext(data: nil, width: 160, height: 160, bitsPerComponent: 8, bytesPerRow: 640,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        bitmap.setFillColor(CGColor(red: 0.6, green: 0.5, blue: 0.35, alpha: 1))
        bitmap.fill(CGRect(x: 0, y: 0, width: 160, height: 160))
        bitmap.setStrokeColor(CGColor(gray: 0.10, alpha: 1))
        bitmap.setLineWidth(1)
        for index in 0..<boardSize {
            let coordinate = 16 + Double(index) * 16
            bitmap.move(to: .init(x: 16, y: coordinate))
            bitmap.addLine(to: .init(x: 144, y: coordinate))
            bitmap.move(to: .init(x: coordinate, y: 16))
            bitmap.addLine(to: .init(x: coordinate, y: 144))
        }
        bitmap.strokePath()
        let image = bitmap.makeImage()!
        let issuedAt = uptime
        let scope = broker.frame(capturedAt: issuedAt, timestamp: nil, now: issuedAt, wall: wall)
        guard let ticket = guidance.workerPublicationTicket(frame: scope, cameraID: "synthetic", context: cameraContext,
                reference: calibration, alignmentNeedsRecovery: false) else {
            throw FixtureFailure(description: "Fixture could not establish camera scope")
        }
        let input = CameraAnalysisPipeline.Input(target: image, calibration: calibration, threshold: 0.2,
            reference: GrayFrame(image: image)!, referenceCalibration: calibration, straighten: false, longAxisRows: false,
            checkStoneAspect: false, previousStoneCount: 0, pendingAxis: nil, trackingAnchor: nil,
            alignmentExpected: [], checkAlignment: false, trackingState: EstablishedStoneTracker(), trackingExpected: [],
            trackingContext: cameraContext, trackingManualPoints: [], trackingFresh: true, trackingTime: issuedAt,
            checkHands: true, originalCaptureUptime: issuedAt)
        // The offline fixture supplies the pose that an empty board should
        // yield. The worker still analyzes pixels and earns outline clearance.
        let pipeline = CameraAnalysisPipeline(handPose: { _, _ in .init(hands: [], reliable: true) })
        let lane = CameraSafetyLane(pipeline: pipeline, broker: broker, publish: { [weak guidance] frame, safety, context, recovery in
            guidance?.receiveSafety(frame: frame, evidence: safety, context: context, alignmentNeedsRecovery: recovery)
        })
        lane.install(.init(input: input, revision: 1, ticket: ticket))
        let feed = CaptureFeed(image: image, guidance: guidance, lane: lane, calibration: calibration)
        feed.start()
        defer { _ = feed.stop() }
        let first = try await waitForPoint(host: host) { observation in
            guard let safety = observation.safety, safety.handObstructed == false, safety.alignmentValid else { return }
            guidance.verifyMoveTarget(capturedAt: safety.frame.capturedAtUptime, now: uptime)
        }
        let renewing = try await waitForPoint(host: host, after: first.sentAtUnix)
        guard renewing.target == target else { throw FixtureFailure(description: "Fixture renewed the wrong target") }

        let mainDeliveries = feed.mainDeliveries
        let blocked = blockMain(for: 3.45) { feed.scheduleInterruption() }
        let capture = feed.stop()
        guard feed.mainDeliveries == mainDeliveries else {
            throw FixtureFailure(description: "Main camera delivery ran during the controlled stall")
        }
        let samples = try host.snapshot().filter { blocked.contains($0.uptime) }
        guard let hand = capture.hand, let revocation = capture.revocation,
              blocked.contains(hand), blocked.contains(revocation), hand - blocked.lowerBound >= 2 else {
            throw FixtureFailure(description: "Interruption inputs did not arrive during the controlled stall")
        }
        func failure(_ reason: String, index: Int?) -> FixtureFailure {
            let evidence = index.map { index in
                FailureEvidence(reason: reason, blockedFromUptime: blocked.lowerBound, blockedUntilUptime: blocked.upperBound,
                    handAtUptime: hand, revocationAtUptime: revocation,
                    previous: index > 0 ? samples[index - 1] : nil, firstFailure: samples[index])
            }
            return FixtureFailure(description: reason, evidence: evidence)
        }
        let captureCount = capture.timestamps.filter { blocked.contains($0) }.count
        let captureTimes = Set(capture.timestamps)
        let beforeHand = samples.prefix { $0.uptime < hand }
        func currentSafety(_ sample: HostObservation) -> Bool {
            guard let safety = sample.safety, safety.frame.streamEpoch == scope.streamEpoch,
                  safety.handObstructed == false, safety.alignmentValid,
                  safety.cameraContext == cameraContext, safety.frame.timestampSource == "cameraPresentation",
                  captureTimes.contains(safety.frame.capturedAtUptime) else { return false }
            return (0..<expectedLease).contains(sample.wall - safety.frame.capturedAtUnix)
        }
        func currentPoint(_ sample: HostObservation) -> Bool {
            sample.request.action == "point" && sample.request.target == target && sample.request.streamEpoch == scope.streamEpoch &&
                sample.wall < sample.request.expiresAtUnix
        }
        let renewals = Set(beforeHand.filter(currentPoint).map { $0.request.sentAtUnix }).filter { $0 > renewing.sentAtUnix }.count
        let cameraProofs = beforeHand.compactMap(\.safety).filter { safety in
            safety.frame.streamEpoch == scope.streamEpoch && safety.handObstructed == false && safety.alignmentValid &&
            blocked.contains(safety.frame.capturedAtUptime) && safety.frame.timestampSource == "cameraPresentation" &&
            captureTimes.contains(safety.frame.capturedAtUptime) &&
            (0..<expectedLease).contains(safety.publishedAtUnix - safety.frame.capturedAtUnix)
        }
        let distinctProofs = Set(cameraProofs.map { $0.frame.frameID }).count
        let blockDuration = blocked.upperBound - blocked.lowerBound
        let healthyDuration = hand - blocked.lowerBound
        let minimumProofs = Int(healthyDuration / expectedLease)
        let hostIntervals = zip(samples, samples.dropFirst()).map { $1.uptime - $0.uptime }
        let margins = beforeHand.indices.dropFirst().compactMap { index -> (index: Int, seconds: Double)? in
            let earlier = beforeHand[index - 1], later = beforeHand[index]
            guard currentPoint(earlier), currentPoint(later), earlier.request.sentAtUnix != later.request.sentAtUnix else { return nil }
            return (index, earlier.request.expiresAtUnix - later.wall)
        }
        let tightestRenewal = margins.min { $0.seconds < $1.seconds }
        let invalidPoints = beforeHand.indices.filter { !currentPoint(beforeHand[$0]) }
        let invalidSafety = beforeHand.indices.filter { !currentSafety(beforeHand[$0]) }
        let lateRenewal = margins.first { $0.seconds <= 0 }
        let expiredPoints = beforeHand.filter { $0.request.action == "point" && $0.wall >= $0.request.expiresAtUnix }.count
        print("UI stall: \(String(format: "%.3f", blockDuration))s; healthy segment: \(String(format: "%.3f", healthyDuration))s; synthetic captures: \(captureCount); fresh pixel-derived safety publications before hand: \(distinctProofs); fake-host reads: \(samples.count); fresh point renewals before hand: \(renewals)")
        print("Healthy segment: \(beforeHand.count) host reads, \(invalidPoints.count) without a live scoped point (\(expiredPoints) expired), \(invalidSafety.count) without fresh scoped safety, tightest renewal margin \(tightestRenewal.map { String(format: "%.3fs", $0.seconds) } ?? "none"), widest host read gap \(hostIntervals.max().map { String(format: "%.3fs", $0) } ?? "none")")

        guard let firstSample = samples.first, let lastSample = samples.last,
              firstSample.uptime - blocked.lowerBound < 0.1, blocked.upperBound - lastSample.uptime < 0.1,
              hostIntervals.allSatisfy({ $0 < 0.1 }) else {
            throw failure("Fake host did not observe continuously through the UI stall",
                index: hostIntervals.firstIndex { $0 >= 0.1 }.map { $0 + 1 } ?? samples.indices.last)
        }
        if let index = samples.firstIndex(where: { abs($0.request.expiresAtUnix - $0.request.sentAtUnix - expectedLease) >= 0.000_001 }) {
            throw failure("Production request duration differs from the 600ms lease", index: index)
        }
        if let index = [invalidPoints.first, invalidSafety.first, lateRenewal?.index].compactMap({ $0 }).min() {
            throw failure("A sampled request, camera result or renewal missed its lease during the main-thread stall", index: index)
        }
        // One pre-stall frame may cover the first lease period. After that,
        // enough distinct frames must have reached disk to cover this window.
        // The worker may coalesce frames within each deadline.
        guard distinctProofs >= minimumProofs, renewals >= minimumProofs, let tightestRenewal else {
            throw failure("Fresh captures and point requests did not renew throughout the stall", index: beforeHand.indices.last)
        }
        guard let lastHealthy = beforeHand.last,
              let handOff = samples.first(where: { $0.uptime >= hand && $0.uptime < revocation && $0.request.action == "off" }),
              handOff.wall < lastHealthy.request.expiresAtUnix,
              samples.contains(where: { $0.uptime >= handOff.uptime && $0.uptime < revocation &&
                  $0.request.action == "off" && $0.request.reason == "hand_entered_board" }) else {
            throw failure("Injected hand verdict did not publish OFF before its lease expired", index: samples.firstIndex { $0.wall >= (beforeHand.last?.request.expiresAtUnix ?? 0) })
        }
        guard let revokedOff = samples.first(where: { $0.uptime >= revocation &&
                  $0.request.action == "off" && $0.request.streamEpoch != scope.streamEpoch }),
              revokedOff.uptime - revocation < expectedLease,
              capture.timestamps.contains(where: { $0 > revokedOff.uptime && blocked.contains($0) }),
              samples.filter({ $0.uptime >= handOff.uptime }).allSatisfy({ $0.request.action == "off" }),
              samples.compactMap(\.safety).allSatisfy({ $0.frame.streamEpoch == scope.streamEpoch &&
                  $0.frame.capturedAtUptime < revokedOff.uptime }) else {
            throw failure("Revocation failed to fence the old camera configuration and point requests", index: samples.firstIndex { $0.uptime >= revocation })
        }
        guard guidance.target == target else { throw FixtureFailure(description: "Inhibition changed the pending target") }
        print("PASS: minimum 600ms lease renewal margin \(String(format: "%.3f", tightestRenewal.seconds))s, injected hand OFF in \(String(format: "%.3f", handOff.uptime - hand))s, and revoked epoch OFF in \(String(format: "%.3f", revokedOff.uptime - revocation))s")
    }
}
