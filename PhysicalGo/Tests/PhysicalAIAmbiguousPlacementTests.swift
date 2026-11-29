// Replays recorded spatial-assignment evidence through the real AI controller.
// No engine, camera, hardware bridge, audio or live game storage is used.
import Foundation

private struct AssignmentRecording: Decodable {
    struct Frame: Decodable {
        let frameID:Int
        let capturedAt:Double
        let handObstructed:Bool
        let lightingBlocked:Bool
        let readings:[IntersectionReading]
        let footprints:[StoneFootprint]
        let placementFits:[StoneFootprint]
        var observation:BoardObservation {
            var o=BoardObservation(readings:readings,size:19,footprints:footprints,placementFits:placementFits)
            o.handObstructed=handObstructed;o.lightingBlocked=lightingBlocked
            return o
        }
    }
    let validFrames:[Frame]
    let ambiguousFrames:[Frame]
}

@MainActor private final class AssignmentScenario {
    final class Clock {var now=100.0}
    let clock=Clock()
    let ai:PhysicalAI
    let folder:URL
    init(root:URL,moves:[Int?],humanBlack:Bool=false,pending:Bool=false,hints:Bool=false,trace:AIRecognitionTrace?=nil) throws {
        folder=root.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        var settings=PhysicalAISettings();settings.size=19;settings.humanBlack=humanBlack
        var saved=PhysicalAI.Snapshot(id:UUID(),settings:settings,moves:moves.map {.init(point:$0)},pendingPlacement:pending)
        let player=SGFPlayer();player.load(game:PhysicalAI.game(saved));player.seek(to:moves.count)
        var prior=player.board.grid.flatMap{$0}.map{$0?.rawValue ?? "empty"}
        if pending,let p=moves.last ?? nil {prior[p]="empty"}
        saved.verifiedPosition = .init(cells:prior,cameraContext:"recorded-assignment-grid")
        try JSONEncoder().encode(saved).write(to:folder.appendingPathComponent("current.json"))
        let c=clock
        let laser=PhysicalLaserGuidance(directory:folder.appendingPathComponent("bridge"),automatic:false,uptime:{c.now})
        ai=PhysicalAI(directory:folder,generate:{_,_ in "pass"},laser:laser,recognitionTrace:trace,uptime:{c.now})
        ai.centeringEnabled=hints
        laser.observeCamera(hand:false,valid:true,capturedAt:c.now,now:c.now,context:"recorded-assignment-grid")
        ai.resume()
    }
    func feed(_ input:BoardObservation,step:Double=0.2) {
        clock.now+=step;var o=input;o.capturedAt=clock.now
        ai.consume(o,now:clock.now)
    }
    func replay(_ frames:[AssignmentRecording.Frame]) {
        for (i,f) in frames.enumerated() {
            feed(f.observation,step:i==0 ? 0.2:f.capturedAt-frames[i-1].capturedAt)
        }
    }
    func feed(_ o:BoardObservation,count:Int) {for _ in 0..<count {feed(o)}}
    func clean(_ cells:[String]?=nil)->BoardObservation {
        var o=BoardObservation(readings:(cells ?? ai.cells).enumerated().map {
            .init(row:$0.offset/19,col:$0.offset%19,occupancy:Occupancy(rawValue:$0.element)!,confidence:1,delta:0)
        },size:19)
        o.handObstructed=false;return o
    }
}

@main struct PhysicalAIAmbiguousPlacementTests {
    @MainActor static func main() throws {
        let root=FileManager.default.temporaryDirectory.appendingPathComponent("assignment-replay-"+UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:root)}
        let fixture=URL(fileURLWithPath:#filePath).deletingLastPathComponent()
            .appendingPathComponent("Fixtures/AIAmbiguousPlacement/observations.json")
        let recording=try JSONDecoder().decode(AssignmentRecording.self,from:Data(contentsOf:fixture))
        var checks=0
        func check(_ result:Bool,_ message:String) {precondition(result,message);checks+=1}
        func replace(_ o:BoardObservation,_ point:Int,_ color:Occupancy,_ confidence:Double)->BoardObservation {
            var result=o
            result.readings[point] = .init(row:point/19,col:point%19,occupancy:color,confidence:confidence,delta:0)
            return result
        }

        // This optional mode demonstrates the actual old failure against an
        // unpatched runtime; normal regression mode requires abstention.
        let reproduce=ProcessInfo.processInfo.environment["PHYSICAL_GO_EXPECT_AMBIGUITY_BUG"]=="1"
        for hints in [false,true] {
            let good=try AssignmentScenario(root:root,moves:[72],hints:hints)
            good.replay(recording.validFrames)
            check(good.ai.snapshot!.moves.map(\.point)==[72,180],"Recorded legitimate White180 at fitted offset .28 must remain accepted")
            good.ai.pause()

            let bad=try AssignmentScenario(root:root,moves:[72,180,300],hints:hints)
            let before=bad.ai.snapshot!.moves.map(\.point),anchor=bad.ai.timing.anchor
            bad.replay(recording.ambiguousFrames)
            if reproduce {
                check(bad.ai.snapshot!.moves.map(\.point)==before+[275],"Baseline must reproduce recorded wrong intersection275")
            } else {
                check(bad.ai.snapshot!.moves.map(\.point)==before,"Between-intersection recording must never append point275")
                check(bad.ai.status.contains("intersection is unclear"),"Spatial ambiguity must explain why play is waiting")
                check(bad.ai.timing.anchor==anchor && bad.ai.pendingPoint==nil,"Ambiguous placement must not switch the clock or create an AI target")
                let persisted=try JSONDecoder().decode(PhysicalAI.Snapshot.self,from:Data(contentsOf:bad.folder.appendingPathComponent("current.json")))
                check(persisted.moves.map(\.point)==before,"Ambiguity must not persist a phantom move")
                bad.feed(bad.clean(),count:4)
                check(bad.ai.phase == .human && bad.ai.snapshot!.moves.map(\.point)==before,"Removing ambiguous stone restores the prior physical position")
            }
            bad.ai.pause()
        }
        if reproduce {print("Recorded baseline reproduced: \(checks) checks passed");return}

        let live=try AssignmentScenario(root:root,moves:[72,180,300])
        live.feed(live.clean(),count:4)
        check(live.ai.phase == .human && live.ai.timing.anchor != nil,"Prior board must establish an actively running human turn")
        let runningAnchor=live.ai.timing.anchor
        live.replay(recording.ambiguousFrames)
        check(live.ai.phase == .human && live.ai.snapshot!.moves.count==3,"Recorded ambiguity must also abstain during an already running human turn")
        check(live.ai.timing.anchor==runningAnchor && live.ai.pendingPoint==nil,"Ambiguity must preserve the running human clock without an AI target")
        live.ai.pause()

        // Synthetic variants isolate controller behavior without claiming to
        // reconstruct pixels: confidence boundary, both colors, edge bounds,
        // and uncertainty elsewhere that still may retain verified history.
        for black in [false,true] {
            for point in [0,18,342,360,275] {
                let history:[Int?]=black ? [nil,72,180,300]:[72,180,300]
                let h=try AssignmentScenario(root:root,moves:history,humanBlack:black)
                var cells=h.ai.cells;cells[point]=black ? "black":"white"
                let clean=h.clean(cells),neighbor=point%19==18 ? point-1:point+1
                let blocked=replace(clean,neighbor,.empty,0.79)
                h.feed(blocked,count:4)
                check(h.ai.snapshot!.moves.count==history.count,"Low-confidence adjacent expected-empty crossing must block either color, including corners")
                // Two witnesses followed by a blocked observation must start
                // a new streak, even when the board values then look identical.
                let threshold=replace(clean,neighbor,.empty,0.8)
                h.feed(threshold,count:2);h.feed(blocked);h.feed(threshold)
                check(h.ai.snapshot!.moves.count==history.count,"A blocked neighbor must erase earlier placement witnesses")
                h.feed(threshold,count:3)
                check(h.ai.snapshot!.moves.last?.point==point && h.ai.snapshot!.moves.count==history.count+1,"Fresh .8-confidence neighbors must permit normal temporal confirmation")
                h.ai.pause()
            }
        }
        let distant=try AssignmentScenario(root:root,moves:[72,180,300])
        var distantBoard=distant.ai.cells;distantBoard[275]="white"
        let farUncertain=replace(distant.clean(distantBoard),0,.uncertain,0)
        distant.feed(farUncertain,count:4)
        check(distant.ai.snapshot!.moves.last?.point==275,"Unrelated far-away uncertainty must remain retainable")
        distant.ai.pause()

        // Pending AI stones already exist in game history; their physical
        // confirmation must still require fresh spatial evidence. Cover both
        // standalone placement and placement plus a prompt legal human reply.
        for reply in [false,true] {
            let h=try AssignmentScenario(root:root,moves:[72,180,300],pending:true)
            var cells=h.ai.cells;if reply {cells[275]="white"}
            let clean=h.clean(cells),blocked=replace(clean,319,.uncertain,0.7)
            h.feed(blocked,count:5)
            check(h.ai.snapshot!.pendingPlacement && h.ai.snapshot!.moves.count==3,"Unresolved AI placement must not confirm itself or authorize a reply")
            h.feed(clean,count:2);h.feed(blocked);h.feed(clean)
            check(h.ai.snapshot!.pendingPlacement && h.ai.snapshot!.moves.count==3,"Pending placement cannot reuse witnesses across an unresolved neighbor")
            h.feed(clean,count:3)
            check(!h.ai.snapshot!.pendingPlacement && h.ai.snapshot!.moves.count==(reply ? 4:3),"Fresh clear placement must complete with or without a prompt reply")
            h.ai.pause()
        }
        // Presentation distinguishes an independently located stone from the
        // adjacent crossings that still block it. Geometry is adapted from the
        // retained O17 frame; these are controller fixtures, not pixel replays.
        for pending in [false,true] {
            let history:[Int?]=pending ? [72,97]:[72]
            let h=try AssignmentScenario(root:root,moves:history,humanBlack:pending,pending:pending)
            if !pending {h.feed(h.clean(),count:4)}
            var cells=h.ai.cells;cells[97]="white"
            var blocked=replace(replace(h.clean(cells),78,.uncertain,0.6667),98,.uncertain,0.7419)
            blocked.footprints=[.init(row:5,col:2,center:.init(x:1.92,y:4.64),radiusCol:0.44,radiusRow:0.4664,quality:0.9931)]
            // Positive covered-crossing evidence remains a real challenge.
            // Weak unchanged neighbors alone now retain the accepted board.
            blocked.coveredGridPoints=[78,98]
            let anchor=h.ai.timing.anchor
            h.feed(blocked,count:22)
            check(h.ai.status=="The new stone is located. Nearby intersections are still unclear.","Located target was incorrectly described as an unclear placement")
            check(h.ai.checkingHelp?.reason == .neighboringIntersections && h.ai.checkingHelp?.points==[78,98],"Help must identify only the unresolved neighboring crossings")
            check(h.ai.checkingHelp?.recovery.hasPrefix("Leave the stones in place") == true,"Located-stone ambiguity must not ask the player to move or remove the stone")
            check(h.ai.snapshot!.moves.count==history.count && h.ai.snapshot!.pendingPlacement==pending && h.ai.timing.anchor==anchor,"Presentation changed history, pending placement or the clock")
            var noOutline=blocked;noOutline.footprints=[]
            h.feed(noOutline,count:6)
            check(h.ai.status.contains("intersection is unclear") && h.ai.checkingHelp?.reason == .ambiguousPlacement,"Missing positive geometry must not claim the stone is located")
            h.feed(h.clean(cells),count:4)
            check(h.ai.checkingHelp==nil && !h.ai.snapshot!.pendingPlacement,"A later clear board must still confirm and dismiss the explanation")
            h.ai.pause()
        }
        // This app-level case is separate from the standalone archive suite:
        // it verifies the controller captures BEFORE resetting its witnesses.
        let traceFolder=root.appendingPathComponent("ambiguity-trace")
        let trace=AIRecognitionTrace(url:traceFolder.appendingPathComponent("recognition-trace.json"))
        let diagnosed=try AssignmentScenario(root:root,moves:[72,180,300],trace:trace)
        diagnosed.feed(diagnosed.clean(),count:4)
        var proposed=diagnosed.ai.cells;proposed[275]="white"
        let clean=diagnosed.clean(proposed)
        diagnosed.feed(clean,count:2)
        var rejected=replace(clean,294,.empty,0.75)
        rejected.fitAttempts=[.init(row:14,col:9,stage:"outline",reason:"below_minimum_quality",minimumQuality:0.78,maskCount:0,
            best:.init(row:14,col:9,center:.init(x:9,y:14.12),radiusCol:0.52,radiusRow:0.55,quality:0.73))]
        diagnosed.clock.now+=0.2;rejected.capturedAt=diagnosed.clock.now
        let frame=diagnosed.ai.laser.frames.frame(capturedAt:diagnosed.clock.now,timestamp:nil,now:diagnosed.clock.now,wall:1000)
        diagnosed.ai.laser.noteFrame(frame)
        diagnosed.ai.consume(rejected,now:diagnosed.clock.now)
        let diagnosticFile=traceFolder.appendingPathComponent("placement-ambiguity.json")
        let deadline=Date().addingTimeInterval(3)
        while !FileManager.default.fileExists(atPath:diagnosticFile.path),Date()<deadline {Thread.sleep(forTimeInterval:0.01)}
        let episode=try JSONDecoder().decode(PlacementAmbiguityArchive.Episode.self,from:Data(contentsOf:diagnosticFile))
        let evidence=episode.events[0]
        check(evidence.witnessesBeforeReset==2,"Diagnostic captured already-reset placement witnesses")
        check(evidence.frame?.frameID==frame.frameID && evidence.frame?.streamEpoch==frame.streamEpoch.uuidString,"Controller diagnostic lost exact camera identity")
        check(evidence.verifiedSource=="fresh_board_confirmed" && evidence.verifiedAtUptime != nil,"Controller diagnostic lost fresh verification provenance")
        check(evidence.fitAttempts.first?.reason=="below_minimum_quality" && evidence.readings.first(where:{$0.point==294})?.confidence==0.75,"Controller lost failed-fit or neighbor cause")
        check(diagnosed.ai.snapshot!.moves.count==3 && diagnosed.ai.pendingPoint==nil,"Diagnostic altered placement admission")
        diagnosed.ai.pause()

        // Accepted state is the baseline. A fresh uniquely located new stone
        // need not repeatedly prove every unchanged neighboring intersection.
        func located(_ observation:BoardObservation,_ point:Int)->BoardObservation {
            var o=observation
            o.footprints.append(.init(row:point/19,col:point%19,
                center:.init(x:Double(point%19),y:Double(point/19)),
                radiusCol:0.42,radiusRow:0.42,quality:0.99))
            return o
        }
        for black in [false,true] {
            for point in [0,18,180,342,360] {
                let history:[Int?]=black ? [nil,72]:[72]
                let h=try AssignmentScenario(root:root,moves:history,humanBlack:black)
                h.feed(h.clean(),count:4)
                var after=h.ai.cells;after[point]=black ? "black":"white"
                let neighbor=point%19==18 ? point-1:point+1
                let observation=located(replace(h.clean(after),neighbor,.uncertain,0.6),point)
                h.feed(observation,count:4)
                check(h.ai.snapshot!.moves.count==history.count+1 && h.ai.snapshot!.moves.last?.point==point,
                    "Fresh unique expected-color move must tolerate weak accepted-empty neighbor")
                h.ai.pause()
            }
        }
        for weakCount in [72,73,100] {
            let h=try AssignmentScenario(root:root,moves:[72])
            h.feed(h.clean(),count:4)
            var after=h.ai.cells;after[180]="white"
            var observation=located(h.clean(after),180)
            for point in (0..<361).filter({$0 != 180}).prefix(weakCount) {
                observation=replace(observation,point,.uncertain,0.2)
            }
            h.feed(observation,count:4)
            check(h.ai.snapshot!.moves.count==2 && h.ai.snapshot!.moves.last?.point==180,
                "Unchanged accepted cells must not have an arbitrary uncertainty-count cliff")
            h.ai.pause()
        }
        let fading=try AssignmentScenario(root:root,moves:[72])
        fading.feed(fading.clean(),count:4)
        var proposedFade=fading.ai.cells;proposedFade[180]="white"
        fading.feed(located(fading.clean(proposedFade),180))
        fading.feed(replace(fading.clean(),180,.uncertain,0.2),count:8)
        check(fading.ai.snapshot!.moves.count==1 && !fading.ai.canPass(at:fading.clock.now),
            "A seen new stone cannot disappear into accepted-empty history when its reading weakens")
        fading.feed(fading.clean(),count:4)
        check(fading.ai.canPass(at:fading.clock.now),"Positive empty restoration must clear a faded candidate")
        fading.ai.pause()

        for extraColor in ["black","white"] {
        let extra=try AssignmentScenario(root:root,moves:[72])
        extra.feed(extra.clean(),count:4)
        var two=extra.ai.cells;two[180]="white";two[220]=extraColor
        extra.feed(located(located(extra.clean(two),180),220))
        let hiddenExtra=replace(located(extra.clean(two),180),220,.uncertain,0.3)
        extra.feed(hiddenExtra,count:6)
        check(extra.ai.snapshot!.moves.count==1,"A wrong-color extra stone cannot be forgotten after weak frames")
        two[220]="empty"
        extra.feed(located(extra.clean(two),180),count:4)
        check(extra.ai.snapshot!.moves.count==2 && extra.ai.snapshot!.moves.last?.point==180,
            "Restoring the extra intersection must permit the still-visible legal move")
        extra.ai.pause()
        }

        let removed=try AssignmentScenario(root:root,moves:[72])
        removed.feed(removed.clean(),count:4)
        var changed=removed.ai.cells;changed[72]="empty";changed[180]="white"
        removed.feed(located(removed.clean(changed),180))
        removed.feed(replace(located(removed.clean(changed),180),72,.uncertain,0.4),count:6)
        check(removed.ai.snapshot!.moves.count==1,"Unexpected old-stone removal must survive a weak subsequent reading")
        changed[72]="black"
        removed.feed(located(removed.clean(changed),180),count:4)
        check(removed.ai.snapshot!.moves.count==2,"Positive restoration must permit the otherwise legal move")
        removed.ai.pause()

        let contextChange=try AssignmentScenario(root:root,moves:[72])
        contextChange.feed(contextChange.clean(),count:4)
        contextChange.ai.laser.observeCamera(hand:false,valid:true,capturedAt:contextChange.clock.now,
            now:contextChange.clock.now,context:"different-camera-grid")
        var contextBoard=contextChange.ai.cells;contextBoard[180]="white"
        contextChange.feed(replace(located(contextChange.clean(contextBoard),180),72,.uncertain,0.2),count:6)
        check(contextChange.ai.snapshot!.moves.count==1,"New camera/grid context must not borrow old accepted stone labels")
        contextChange.ai.pause()

        let captured=try AssignmentScenario(root:root,moves:[1,0],humanBlack:true)
        captured.feed(captured.clean(),count:4)
        var beforeRemoval=captured.ai.cells;beforeRemoval[19]="black"
        captured.feed(located(captured.clean(beforeRemoval),19),count:4)
        check(captured.ai.snapshot!.moves.count==3 && captured.ai.lastCapturePoints==[0],
            "A legal placement can precede the expected single captured-stone removal")
        captured.feed(replace(captured.clean(),0,.uncertain,0.2),count:6)
        check(captured.ai.phase == .checking,"Prior occupancy cannot certify a required capture removal")
        captured.feed(captured.clean(),count:4)
        check(captured.ai.phase != .checking && captured.ai.snapshot!.moves.count==3,
            "Fresh positive empty capture evidence must finish the accepted transition")
        captured.ai.pause()
        print("Physical AI ambiguous placement: \(checks) checks passed")
    }
}
