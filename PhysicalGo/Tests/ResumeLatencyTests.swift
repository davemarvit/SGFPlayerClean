import Foundation

/// Recorded move coordinates only. No real game files, camera or hardware.
@main struct ResumeLatencyTests {
    @MainActor static func main() throws {
        let path = try TestArtifacts.directory("ResumeLatency-" + UUID().uuidString)
        let points = [72, 288, 300, 41, 306, 287, 307, 289, 309, 290, 310, 173, 291, 66, 253, 317, 231, 232, 251, 250, 233, 213, 249, 269, 230, 305, 193, 324, 326, 194, 267, 286, 174, 212, 211, 192, 154, 191, 210, 153, 190, 172, 176, 175, 155, 156, 134, 51, 255, 314, 137, 138, 118, 196, 332, 119, 99, 97, 100, 121, 318, 136, 135, 117, 101, 140, 78, 115, 152, 79, 98, 116, 171, 77, 59, 58, 40, 39, 21, 20, 114, 96, 22, 42, 60, 61, 44, 63, 62, 43, 25, 81, 64, 80, 23, 102, 82, 83, 62, 271, 24, 252, 1, 111, 298, 54, 239, 186, 224, 313, 331, 297, 279, 238, 257, 258, 237, 240, 219, 278, 260, 259, 73, 53, 71, 31, 149, 187, 336, 129, 148, 127, 147, 146, 128, 109, 165, 166, 108, 125, 110, 91, 90, 112, 164, 144, 110, 92, 74, 150, 169, 131, 188, 109, 168, 207, 185, 204, 167, 184, 183, 166, 110, 225, 185, 222, 203, 223, 205, 243, 206, 242, 263, 220, 200, 276, 238]
        let moves = points.enumerated().map { i,p in
            PhysicalAI.SavedMove(point:p < 0 ? nil:p,decisionReceivedAtUnix:i%2 == 0 ? Double(i+1):nil)
        }
        var settings = PhysicalAISettings()
        settings.humanBlack = false
        let snapshot = PhysicalAI.Snapshot(id:UUID(),settings:settings,moves:moves,pendingPlacement:true,
            timing:PhysicalAITiming(blackSeconds:1081.6,whiteSeconds:13321.59,blackToPlay:false))
        let save = path.appendingPathComponent("current.json")
        try JSONEncoder().encode(snapshot).write(to:save)
        let laser = PhysicalLaserGuidance(directory:path.appendingPathComponent("bridge"),automatic:false)
        func timestamp()->Double { ProcessInfo.processInfo.systemUptime * 1000 }
        var loads=[Double](),resumes=[Double](),pauses=[Double]()
        for _ in 0..<12 {
            let start=timestamp()
            let ai=PhysicalAI(directory:path,generate:{_,_ in "pass"},laser:laser)
            let loaded=timestamp()
            precondition(ai.phase == .paused && ai.pendingPoint == 238 && ai.lastCapturePoints.isEmpty)
            precondition(ai.referenceCells[238]=="empty" && ai.cells[238]=="black")
            precondition(ai.referenceCells[237]=="black" && ai.referenceCells[218]=="empty")
            let ready=timestamp()
            ai.resume()
            let active=timestamp()
            precondition(ai.phase == .placing && ai.pendingPoint == 238)
            ai.pause()
            let end=timestamp()
            precondition(ai.phase == .paused && ai.pendingPoint == 238 && ai.snapshot!.moves.count==177)
            loads.append(loaded-start); resumes.append(active-ready); pauses.append(end-active)
            ai.shutdown()
        }
        for (stage,times) in [("load",loads),("resume",resumes),("pause",pauses)] {
            print("latency_ms",stage,"median",times.sorted()[times.count/2],"max",times.max()!,"samples",times)
        }
    }
}
