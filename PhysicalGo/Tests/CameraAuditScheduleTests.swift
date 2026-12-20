import Foundation
import ImageIO

@main struct CameraAuditScheduleTests {
    typealias Schedule = CameraAuditSchedule
    final class Clock: @unchecked Sendable {
        let lock = NSLock()
        private var time: Double = 1
        func read() -> Double { lock.withLock { time } }
        func set(_ value: Double) { lock.withLock { time = value } }
    }

    static let grid = BoardCalibration(size: 19, corners: [.init(x:0.05,y:0.05),.init(x:0.95,y:0.05),
                                                            .init(x:0.95,y:0.95),.init(x:0.05,y:0.95)])!
    static func board(_ level: UInt8 = 190) -> GrayFrame {
        let side = 641
        var pixels = [UInt8](repeating: level, count: side * side)
        for i in 1...19 {
            for j in 24...616 {
                pixels[i*32*side+j] = 55
                pixels[j*side+i*32] = 55
            }
        }
        return GrayFrame(width: side, height: side, pixels: pixels)
    }
    static func expected(_ sample: Schedule.Exposure) -> BoardObservation {
        BoardObservation(readings: (0..<361).map {
            IntersectionReading(row: $0/19, col: $0%19, occupancy:.empty, confidence:1, delta:0)
        },size:19,capturedAt:sample.captured)
    }

    @MainActor
    static func waitForResult(_ schedule: Schedule) async {
        for _ in 0..<2000 {
            if !schedule.auditing { return }
            try! await Task.sleep(nanoseconds: 1_000_000)
        }
        preconditionFailure("audit did not complete")
    }

    static func verifySavedBoard() {
        // Camera-free fixture. Times exclude image loading, the queue, hand
        // assessment and capture. They cannot certify the live deadline.
        let root = URL(fileURLWithPath:"PhysicalGo/Tests/Fixtures/EdgeStones")
        struct Metadata: Decodable { let calibration:BoardCalibration; let threshold:Double }
        func load(_ name: String) -> GrayFrame {
            let url = root.appendingPathComponent(name)
            let source = CGImageSourceCreateWithURL(url as CFURL,nil)!
            return GrayFrame(image:CGImageSourceCreateImageAtIndex(source,0,nil)!)!
        }
        let meta = try! JSONDecoder().decode(Metadata.self, from:Data(contentsOf:root.appendingPathComponent("sample.json")))
        let reference = load("empty-reference.png"), image = load("frame.png")
        var target = Array(repeating:Occupancy.empty,count:361)
        target[15*19] = .white
        target[18*19+5] = .black
        var ms = [Double]()
        for _ in 0..<5 {
            let start = ProcessInfo.processInfo.systemUptime
            let raw = BoardDetector.detect(frame:image,reference:reference,calibration:meta.calibration,
                         threshold:meta.threshold,capturedAt:start,continuing:{true})
            let finish = ProcessInfo.processInfo.systemUptime
            ms.append((finish-start)*1000)
            let result = CameraBoardAudit.evaluate(raw,expected:target,size:19,aligned:true,
                handObstructed:false,capturedAt:start,now:finish,maximumAge:0.2,isCurrent:{true})
            if finish >= start + 0.2 { precondition(result == .rejected(.stale)) }
            else { precondition(result == .verified, "Unexpected fixture result: \(result)") }
            precondition(raw?.readings.count == 361 && raw?.readings.map(\.occupancy) == target)
        }
        print("PASS: saved edge stones and 359 empty intersections, detector ms",ms)
    }

    @MainActor static func main() async {
        runCameraTileDifferenceTests()
        verifySavedBoard()
        let original = board()
        let clock = Clock()
        let context = Schedule.Context(game: UUID(),revision: 172,camera: UUID(),setup: UUID(),
                               turn: .aiThinking,expected:Array(repeating:.empty,count:361))
        let human = Schedule.Context(game:context.game,revision:174,camera:context.camera,setup:context.setup,
                               turn:.humanThinking,expected:context.expected)
        func frame(_ id: UInt64, _ time: Double, _ pixels: GrayFrame? = nil, hand: Bool? = false,
                   dark: Bool = true, turn: Schedule.Context? = nil) -> Schedule.Exposure {
            clock.set(time)
            return .init(id:id,context:turn ?? context,captured:time,frame:pixels ?? original,grid:grid,
                         handObstructed:hand,aligned:true,lightingOK:true,darkAndStationary:dark,
                         noPendingAction:true,fullCoverage:true)
        }
        // Artificial times and thresholds exercise branch boundaries only.
        func make(worker: CameraAuditWorker = CameraAuditWorker(),
                  detect: @escaping Schedule.Detector = { sample, _ in expected(sample) }) -> Schedule {
            Schedule(interval:0.125, changed:{ $0.peakTileMean >= 5 }, detect:detect,
                     clock:{clock.read()}, worker:worker)
        }
        func seed(_ s: Schedule, turn: Schedule.Context? = nil) {
            let a = frame(1,1,turn:turn)
            precondition(s.beginVerified(a,raw:expected(a)))
        }

        // Simulated monotonic time, with a new camera sample every 100 ms.
        // A full pass is due only after ten quiet seconds on either turn.
        for turn in [context, human] {
            let timer = Schedule(changed:{ $0.peakTileMean >= 5 },
                                 detect:{ sample,_ in expected(sample) }, clock:{ clock.read() })
            seed(timer,turn:turn)
            for tick in 1...219 {
                let id = UInt64(tick + 1)
                let sample = frame(id,1 + Double(tick)/10,turn:turn)
                let action = timer.offer(sample)
                if tick.isMultiple(of:100) {
                    precondition(action == .started)
                    await waitForResult(timer)
                    precondition(timer.baselineID == id && timer.committed == tick/100)
                } else { precondition(action == .waiting) }
            }
            timer.interrupt(turn.turn == .humanThinking ? .movement : .aiDecision)
            precondition(timer.offer(frame(221,23,turn:turn)) != .started)
        }
        let early = Schedule(changed:{ $0.peakTileMean >= 5 },
                             detect:{ sample,_ in expected(sample) }, clock:{ clock.read() })
        seed(early)
        for tick in 1...98 {
            precondition(early.offer(frame(UInt64(tick + 1),1 + Double(tick)/10)) == .waiting)
        }
        precondition(early.offer(frame(100,10.9,board(220))) == .foreground(.movement))
        precondition(early.offer(frame(101,11)) == .foreground(.movement) && early.committed == 0)
        print("PASS: 10 and 20 second audits on both turns, 9.9 second movement preempts first audit")
        let raw = BoardDetector.detect(frame:original,reference:original,calibration:grid,threshold:0.1,capturedAt:1)!
        let engine = make(detect:Schedule.detector(empty:original,grid:grid,threshold:0.1))
        precondition(engine.beginVerified(frame(1,1),raw:raw))
        precondition(engine.offer(frame(2,1.10)) == .waiting)
        precondition(engine.offer(frame(3,1.125)) == .started)
        await waitForResult(engine)
        precondition(engine.committed == 1 && engine.baselineID == 3)
        for limit in [1, 3, 15, 26, 42] {
            var probes = 0
            let interrupted = BoardDetector.detect(frame:original,reference:original,calibration:grid,threshold:0.1,
                    continuing:{probes += 1; return probes < limit})
            precondition(interrupted == nil && probes == limit)
        }
        print("PASS: production 19 × 19 detector and five interrupted passes")
        let drift = make()
        seed(drift,turn:human)
        precondition(drift.offer(frame(2,1.125,board(193),turn:human)) == .started)
        await waitForResult(drift)
        precondition(drift.baselineID == 2)
        // The original level was 190. Successive verified 3-level changes are
        // quiet even when they diverge substantially from that original image.
        precondition(drift.offer(frame(3,1.21,board(196),turn:human)) == .waiting)
        precondition(drift.offer(frame(4,1.25,board(196),turn:human)) == .started)
        await waitForResult(drift)
        precondition(drift.baselineID == 4 && drift.committed == 2)
        // Ignore the difference from the preceding noisy frame as well.
        precondition(drift.offer(frame(5,1.28,board(193),turn:human)) == .waiting)
        precondition(drift.offer(frame(6,1.32,board(199),turn:human)) == .waiting)
        // A significant difference from the current baseline must still wake
        // recognition even if it only just crossed the bound on this frame.
        precondition(drift.offer(frame(7,1.35,board(201),turn:human)) == .foreground(.movement))
        precondition(drift.offer(frame(8,1.40,board(201),turn:human)) == .foreground(.movement))
        precondition(drift.baselineID == 4)
        precondition(!drift.resumeUnchanged(frame(9,1.42,board(196),turn:human), foregroundResolved:false))
        precondition(!drift.resumeUnchanged(frame(10,1.43,board(196)), foregroundResolved:true))
        precondition(!drift.resumeUnchanged(frame(11,1.44,board(220),turn:human), foregroundResolved:true))
        precondition(drift.resumeUnchanged(frame(12,1.45,board(196),turn:human), foregroundResolved:true))
        precondition(drift.baselineID == 4 && drift.committed == 2)
        let mismatch = make { sample,_ in
            var raw = expected(sample)
            raw.readings[220] = .init(row:11,col:11,occupancy:.black,confidence:1,delta:1)
            return raw
        }
        seed(mismatch)
        precondition(mismatch.offer(frame(2,1.125)) == .started)
        await waitForResult(mismatch)
        precondition(mismatch.lastEvent == .boardMismatch && mismatch.rejection == .differentPoint(220))
        precondition(mismatch.committed == 0 && mismatch.baselineID == 1)
        for sample in [frame(2,1.1,hand:true),frame(2,1.1,hand:nil),frame(2,1.1,dark:false),
                       frame(2,1.1,turn:human),frame(2,1.2),frame(1,1.125)] {
            let subject = make()
            seed(subject)
            clock.set(sample.captured)
            guard case .foreground = subject.offer(sample) else { preconditionFailure() }
            precondition(subject.baselineID == 1)
        }
        let expired = make { sample,_ in
            clock.set(sample.captured + 0.2)
            return expected(sample)
        }
        seed(expired)
        precondition(expired.offer(frame(2,1.125)) == .started)
        await waitForResult(expired)
        precondition(expired.committed == 0 && expired.rejection == .stale)
        precondition(expired.baselineID == 1 && expired.lastEvent == nil)
        precondition(expired.offer(frame(3,1.34)) == .foreground(.discontinuity))
        print("PASS: human and AI scheduling, single baseline across repeated refresh, mismatch, stale and unknown input")
        for event in Schedule.Event.allCases {
            let queue = DispatchQueue(label:"test.audit.delivery")
            let subject = make(worker: CameraAuditWorker(queue:queue))
            seed(subject)
            precondition(subject.offer(frame(2,1.125)) == .started)
            // Delivery is queued on this same main actor, but cannot yet commit.
            queue.sync {}
            subject.interrupt(event)
            precondition(subject.baselineID == 1)
            let stale = frame(2,1.125)
            precondition(!subject.beginVerified(stale,raw:expected(stale)))
            let restored = frame(3,1.15)
            precondition(subject.beginVerified(restored, raw:expected(restored)))
            await Task.yield()
            precondition(subject.baselineID == 3 && subject.committed == 0)
        }
        let running = DispatchSemaphore(value:0), release = DispatchSemaphore(value:0)
        let queue = DispatchQueue(label:"test.audit.running")
        let stopped = make(worker: CameraAuditWorker(queue:queue)) { sample,token in
            running.signal()
            precondition(release.wait(timeout:.now()+5) == .success)
            precondition(token.isCancelled)
            return expected(sample)
        }
        seed(stopped)
        precondition(stopped.offer(frame(2,1.125)) == .started)
        precondition(running.wait(timeout:.now()+5) == .success)
        precondition(stopped.offer(frame(3,1.16)) == .busy)
        precondition(stopped.offer(frame(4,1.18,hand:true)) == .foreground(.movement))
        release.signal()
        queue.sync {}
        await Task.yield()
        precondition(stopped.committed == 0 && !stopped.auditing && stopped.baselineID == 1)
        precondition(stopped.resumeUnchanged(frame(5,1.22),foregroundResolved:true))
        precondition(stopped.baselineID == 1 && stopped.offer(frame(6,1.25)) == .waiting)
        print("PASS: interrupted reviews retain the last valid baseline and resume only after resolution")
        print("PASS: all event types revoke pending publication, blocked work yields without a join")
    }
}
