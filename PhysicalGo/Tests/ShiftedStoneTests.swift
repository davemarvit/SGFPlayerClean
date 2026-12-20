import Foundation

/// The saved move sequence, sample timestamps, readings of interest and first
/// ambiguous outline come from 361-2. The rest of each view is reconstructed.
/// All clocks, images and guidance in this test are local to the fixture.
@main struct ShiftedStoneTests {
    struct Fixture: Decodable {
        struct Reading: Decodable { let point:Int, occupancy:Occupancy, confidence:Double }
        struct View: Decodable { let time:Double, readings:[Reading] }
        struct Shape: Decodable { let offsetX,offsetY,quality:Double }
        let moves:[Int?],board:String,observations:[View],shape:Shape
    }

    @MainActor static func main() throws {
        let url=URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Fixtures/N10/reach.json")
        let fixture=try JSONDecoder().decode(Fixture.self,from:Data(contentsOf:url))
        let accepted=fixture.board.map {$0=="B" ? "black":$0=="W" ? "white":"empty"}
        let original=237, neighbor=218, pending=238
        let grid=BoardCalibration(size:19,corners:[.init(x:0.05,y:0.05),.init(x:0.95,y:0.05),
            .init(x:0.95,y:0.95),.init(x:0.05,y:0.95)])!
        let shape=fixture.shape
        let shifted=(9+shape.offsetX,11+shape.offsetY)
        let origin=(9.0,12.0), extra=(9.0,11.0), target=(10.0,12.0)
        var checks=0,failures=0
        func check(_ ok:Bool,_ reason:String) {
            checks+=1
            if !ok {failures+=1;print("FAIL: "+reason)}
        }
        func photo(_ disks:[(Double,Double)]) -> GrayFrame {
            let side=801
            var bytes=Array(repeating:UInt8(178),count:side*side)
            for y in 420...560 {
                for x in 320...480 {
                    let u=Double(x)/40-1, v=Double(y)/40-1
                    if x%40==0 || y%40==0 {bytes[y*side+x]=77}
                    if disks.contains(where:{hypot(u-$0.0,v-$0.1)<0.485}) {bytes[y*side+x]=47}
                }
            }
            return .init(width:side,height:side,pixels:bytes)
        }
        func observation(_ image:GrayFrame,_ view:Fixture.View?=nil) -> BoardObservation {
            var readings=accepted.enumerated().map { p,v in
                IntersectionReading(row:p/19,col:p%19,occupancy:Occupancy(rawValue:v)!,confidence:1,delta:0)
            }
            for r in (view ?? fixture.observations[fixture.observations.count-2]).readings {
                readings[r.point] = .init(row:r.point/19,col:r.point%19,occupancy:r.occupancy,confidence:r.confidence,delta:0)
            }
            var o=BoardObservation(readings:readings,size:19,capturedAt:100,handObstructed:false,evidenceFrameID:image.patchIdentity)
            if readings[neighbor].occupancy == .uncertain {
                o.footprints=[.init(row:11,col:9,center:.init(x:shifted.0,y:shifted.1),
                                    radiusCol:0.45,radiusRow:0.45,quality:shape.quality)]
            }
            return o
        }
        func set(_ o:inout BoardObservation,_ p:Int,_ value:Occupancy) {
            o.readings[p] = .init(row:p/19,col:p%19,occupancy:value,confidence:value == .uncertain ? 0:1,delta:0)
        }
        let single=photo([shifted]), double=photo([origin,extra]), withTarget=photo([shifted,target])
        let root=FileManager.default.temporaryDirectory.appendingPathComponent("shifted-stone-"+UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:root)}
        var now=100.0
        func makeAI(_ name:String,pendingAI:Bool=true) throws -> PhysicalAI {
            let folder=root.appendingPathComponent(name)
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            var settings=PhysicalAISettings()
            settings.humanBlack = !pendingAI
            var moves=fixture.moves.enumerated().map { i,p in
                PhysicalAI.SavedMove(point:p,decisionReceivedAtUnix:i%2==(pendingAI ? 0:1) ? Double(1000+i):nil)
            }
            if !pendingAI {moves.removeLast()}
            let save=PhysicalAI.Snapshot(id:UUID(),settings:settings,moves:moves,pendingPlacement:pendingAI,
                timing:.init(blackSeconds:100,whiteSeconds:200),
                verifiedPosition:.init(cells:accepted,cameraContext:"grid",historyReason:"camera_verified_position"))
            try JSONEncoder().encode(save).write(to:folder.appendingPathComponent("current.json"))
            let laser=PhysicalLaserGuidance(directory:folder.appendingPathComponent("bridge"),automatic:false,
                wallTime:{now+2000},uptime:{now})
            return PhysicalAI(directory:folder,generate:{_,_ in
                try await Task.sleep(nanoseconds:60_000_000_000);return "pass"
            },laser:laser,uptime:{now},wallTime:{now+2000})
        }
        func feed(_ ai:PhysicalAI,_ input:BoardObservation,_ image:GrayFrame,step:Double=0.25) {
            now+=step
            let f=ai.laser.frames.frame(capturedAt:now,timestamp:.init(capturedAt:now,arrivedAt:now,
                source:"cameraPresentation",presentationSeconds:now),now:now,wall:now+2000)
            ai.laser.noteFrame(f)
            ai.laser.observeCamera(hand:false,valid:true,capturedAt:now,now:now,context:"grid")
            var o=input
            o.capturedAt=now
            ai.consume(o,now:now,appearance:.init(frame:image,calibration:grid,metadata:f))
        }
        func start(_ ai:PhysicalAI) {
            let o=observation(single)
            feed(ai,o,single);ai.confirmLaserPhysicallyOff()
            for _ in 0..<3 {feed(ai,o,single)}
            ai.resume()
        }

        let ai=try makeAI("reach")
        start(ai)
        var last=fixture.observations[0].time-0.25, falseAlarms=0
        for view in fixture.observations {
            feed(ai,observation(single,view),single,step:view.time-last)
            last=view.time
            if ai.mismatch?.remove.contains(neighbor)==true {falseAlarms+=1}
            check(ai.pendingPoint==pending && ai.snapshot?.moves.count==177,"empty reach must preserve decision")
        }
        print("Recorded sequence with reconstructed pixels: \(falseAlarms) false extra-stone reports over \(fixture.observations.count) views")
        check(falseAlarms==0 && ai.mismatch?.place==[pending],"only the pending N11 is missing")
        check(ai.snapshot?.verifiedPosition?.cells==accepted,"no game history rewrite")
        var placed=observation(withTarget)
        set(&placed,pending,.black)
        for _ in 0..<2 {feed(ai,placed,withTarget)}
        check(ai.pendingPoint==pending,"two frames cannot accept N11")
        for _ in 0..<5 {feed(ai,placed,withTarget)}
        check(ai.phase == .human && ai.pendingPoint==nil && ai.snapshot?.moves.count==177,
              "genuine N11 accepted once beside displaced stone")
        check(ai.snapshot?.verifiedPosition?.cells[neighbor]=="empty" && ai.snapshot?.verifiedPosition?.cells[original]=="black",
              "N10 remains the original stone")
        let wrong=try makeAI("extra")
        start(wrong)
        var two=observation(double)
        set(&two,original,.black)
        for _ in 0..<6 {feed(wrong,two,double)}
        check(wrong.mismatch?.remove==[neighbor] && wrong.pendingPoint==pending,"extra M10 while N11 pending")
        let human=try makeAI("human",pendingAI:false)
        start(human)
        for _ in 0..<5 {feed(human,observation(single),single)}
        check(human.phase == .human && human.snapshot?.moves.count==176,"nudge cannot create a human move")
        for _ in 0..<5 {feed(human,two,double)}
        check(human.snapshot?.moves.count==177 && human.snapshot?.moves.last?.point==neighbor,
              "a new M10 is recognized even without fitted outlines after a nudge")
        two.footprints=[original,neighbor].map { p in
            .init(row:p/19,col:p%19,center:.init(x:Double(p%19),y:Double(p/19)),radiusCol:0.48,radiusRow:0.48,quality:0.97)
        }
        for _ in 0..<5 {feed(human,two,double)}
        check(human.snapshot?.moves.count==177 && human.snapshot?.moves.last?.point==neighbor,
              "legal new M10 beside occupied N10 is accepted once")
        // A move can shift a stone after a clean image of the prior position
        // has already been bound. M11 is occupied in the game. The projection
        // in this example is on the N10 side, as seen by the player.
        let anchored=try makeAI("anchored",pendingAI:false)
        start(anchored)
        let m11=(10.0,11.0)
        let priorPhoto=photo([origin,m11])
        var before=observation(priorPhoto)
        set(&before,original,.black)
        set(&before,neighbor,.empty)
        for _ in 0..<6 {feed(anchored,before,priorPhoto)}
        check(anchored.phase == .human,"clean position verified before nudge")
        let near=photo([(9.0,11.56),m11])
        for _ in 0..<6 {feed(anchored,observation(near),near)}
        check(anchored.phase == .human && anchored.mismatch==nil && anchored.snapshot?.moves.count==176,
              "retain a displaced N10 with an earlier appearance reference")
        let beside=photo([origin,extra,m11])
        var addition=observation(beside)
        set(&addition,original,.black)
        for _ in 0..<6 {feed(anchored,addition,beside)}
        check(anchored.snapshot?.moves.count==177 && anchored.snapshot?.moves.last?.point==neighbor,
              "retain the real M10 change relative to the clean position")
        // Actual detector outputs, including the case where both classifications
        // are weak and there is no outline to seed a tracker.
        let reference=photo([])
        func detect(_ image:GrayFrame)->BoardObservation {
            var result=BoardDetector.detect(frame:image,reference:reference,calibration:grid,
                threshold:0.15,referenceCalibration:grid,capturedAt:100)!
            result.handObstructed=false
            return result
        }
        func reconcile(_ input:BoardObservation, _ image:GrayFrame, history:[String]?=nil,
                       pendingPoint:Int?=238, prisoners:Set<Int>=[]) -> PhysicalBoardTransitionEvidence.Result {
            let prior=history ?? accepted
            var expected=prior
            if let point=pendingPoint {expected[point]="black"}
            return PhysicalBoardTransitionEvidence.reconcile(observation:input,expected:expected,accepted:prior,
                pendingPoint:pendingPoint,expectedPlacementColor:.black,placementImage:(image,grid),
                displacementImage:(image,grid),prisonerPoints:prisoners)
        }
        var local=Array(repeating:"empty",count:361)
        local[original]="black"
        let rawSingle=detect(single),rawDouble=detect(double),rawPlaced=detect(withTarget)
        let fromDetector=reconcile(rawSingle,single,history:local)
        check(fromDetector.shiftedStone == .init(origin:original,neighbor:neighbor) &&
              fromDetector.values==local.map(Optional.some),"raw pixels explain one displaced disk")
        check(fromDetector.freshPoints.isDisjoint(with:[original,neighbor]) &&
              fromDetector.candidatePoints.isEmpty && fromDetector.freshPoints.contains(pending),
              "displacement supplies neither placement nor fresh vacancy")
        let newStone=reconcile(rawDouble,double,history:local,pendingPoint:nil)
        check(newStone.shiftedStone==nil && newStone.candidatePoints==[neighbor] &&
              newStone.values[original]=="black" && newStone.values[neighbor]=="black",
              "detector and reconciliation retain genuinely distinct adjacent Black disks")
        let actualPlacement=reconcile(rawPlaced,withTarget,history:local)
        check(actualPlacement.shiftedStone != nil && actualPlacement.candidatePoints==[pending] &&
              actualPlacement.values[pending]=="black" && actualPlacement.unresolvedPoints.isEmpty,
              "detector keeps real placement separate from shifted neighbor")
        // A cold comparison uses the exact same image test and all 361 cells.
        for view in fixture.observations {
            let o=observation(single,view)
            let comparison=reconcile(o,single,pendingPoint:nil)
            check(comparison.values==accepted.map(Optional.some) && comparison.unresolvedPoints.isEmpty,
                  "saved physical position reconciles on reconstructed view at \(view.time)")
        }
        check(reconcile(observation(near),near).shiftedStone == .init(origin:original,neighbor:neighbor),
              "identify the shifted disk slightly closer to N10 beside M11")
        let refused=reconcile(addition,beside,pendingPoint:nil)
        check(refused.values != accepted.map(Optional.some) && refused.changedPoints.contains(neighbor),
              "a second stone must fail a comparison with the saved position")
        var actual=observation(single)
        let match=reconcile(actual,single)
        check(match.retainedPoints.isSuperset(of:[original,neighbor]) &&
              !match.challengePoints.contains(neighbor) && match.changedPoints==[pending],
              "shift is retained, only pending N11 differs")
        for mode in ["hand","unknownHand","lighting","manual","alias","wrongImage","covered",
                     "removal","wrongColor","otherOrigin","prisoner","pending","secondOutline",
                     "noHistory","twoBodies","overlap","replacement","noBody","occupiedOrigin","narrowShadow"] {
            var image=single,prior=accepted
            var point:Int?=pending
            var prisoners=Set<Int>()
            var o=actual
            switch mode {
            case "hand":o.handObstructed=true
            case "unknownHand":o.handObstructed=nil
            case "lighting":o.lightingBlocked=true
            case "manual":o.manualPoints=[original]
            case "alias":o.trackedAssignments[neighbor]=original
            case "wrongImage":o.evidenceFrameID=UUID()
            case "covered":o.coveredGridPoints=[original,neighbor]
            case "removal":set(&o,original,.empty)
            case "wrongColor":set(&o,neighbor,.white)
            case "otherOrigin":prior[neighbor-1]="black";set(&o,neighbor-1,.uncertain)
            case "prisoner":prisoners=[original]
            case "pending":point=neighbor
            case "secondOutline":o.footprints=two.footprints
            case "noHistory":prior[original]="empty"
            case "twoBodies":image=double
            case "overlap":image=photo([(9,11.13),(9,11.88)])
            case "replacement":image=photo([extra])
            case "noBody":image=reference
            case "occupiedOrigin":set(&o,original,.black)
            case "narrowShadow":
                var pixels=reference.pixels
                for y in 480...520 {for x in 394...406 {pixels[y*801+x]=30}}
                image=GrayFrame(width:801,height:801,pixels:pixels)
            default:preconditionFailure()
            }
            if mode != "wrongImage" {o.evidenceFrameID=image.patchIdentity}
            let result=reconcile(o,image,history:prior,pendingPoint:point,prisoners:prisoners)
            check(result.shiftedStone==nil,"do not explain away \(mode)")
            if mode=="twoBodies" || mode=="overlap" || mode=="occupiedOrigin" || mode=="replacement" {
                check(result.candidatePoints.contains(neighbor),"a second or replacement stone stays visible: \(mode)")
            }
        }
        set(&actual,original,.empty)
        let removed=reconcile(actual,single)
        check(removed.values[original]=="empty" && removed.changedPoints.contains(original),"keep observed removal")
        print("Shifted stone: \(checks) checks, \(failures) failures")
        if failures>0 {exit(1)}
    }
}
