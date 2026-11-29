// Real controller replay of distinct recorded frames. Clocks/storage are isolated
// test doubles; the retained camera timestamps and per-image proof are preserved.
// The combined controller may also use accepted-state + current unique-location
// evidence. Dropping a pixel receipt must drop THAT proof, not prohibit an
// independently supported transition through the accepted-state path.
import Foundation

@main struct WhiteNeighborControllerTests {
    struct Recording:Decodable {
        struct Frame:Decodable {
            let frameID:Int,capturedAt:Double
            let readings,originalReadings:[IntersectionReading]
            let footprints:[StoneFootprint]
            let evidence:[Int:EmptyCrossingEvidence]
        }
        let frames:[Frame]
    }
    @MainActor static func main() throws {
        setbuf(stdout,nil)
        let file=URL(fileURLWithPath:#filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/O16WhiteNeighbor/observations.json")
        let recording=try JSONDecoder().decode(Recording.self,from:Data(contentsOf:file))
        let root=FileManager.default.temporaryDirectory.appendingPathComponent("white-neighbor-controller-"+UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:root)}
        var checks=0
        func check(_ value:Bool,_ message:String) {precondition(value,message);checks+=1}
        final class Clock {var now:Double;init(_ t:Double){now=t}}
        check(recording.frames.count>=6,"Need independent recorded frames, not cloned timestamps")
        check(Set(recording.frames.map(\.frameID)).count==recording.frames.count,"Recording contains duplicate frames")
        for black in [false,true] {
            for mode in ["valid","prompt-reply","original","missing-proof","mask-color","mask-geometry","manual-mask","reassigned-mask","hand","stale","wrong-frame","wrong-reference","extra-black","extra-white","covering-outline"] {
                let directory=root.appendingPathComponent(UUID().uuidString)
                try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
                var settings=PhysicalAISettings();settings.size=19;settings.humanBlack = !black
                // The Black case is a synthetic color/turn variant, not another
                // physical recording. White97 remains the same mask contributor.
                let moves:[Int?]=black ? [60,300,53,288,111,40,41,59,79,97,nil,66,98]:[60,300,53,288,111,40,41,59,79,97,66,98]
                var saved=PhysicalAI.Snapshot(id:UUID(),settings:settings,moves:moves.map{.init(point:$0)},pendingPlacement:true)
                let player=SGFPlayer();player.load(game:PhysicalAI.game(saved));player.seek(to:moves.count)
                var verified=player.board.grid.flatMap{$0}.map{$0?.rawValue ?? "empty"};verified[98]="empty"
                saved.verifiedPosition = .init(cells:verified,cameraContext:"o16-recorded-grid")
                try JSONEncoder().encode(saved).write(to:directory.appendingPathComponent("current.json"))
                let clock=Clock(recording.frames[0].capturedAt-0.2)
                let laser=PhysicalLaserGuidance(directory:directory.appendingPathComponent("bridge"),automatic:false,uptime:{clock.now})
                let ai=PhysicalAI(directory:directory,generate:{_,_ in "pass"},laser:laser,uptime:{clock.now})
                laser.observeCamera(hand:false,valid:true,capturedAt:clock.now,now:clock.now,context:"o16-recorded-grid")
                ai.resume();let anchor=ai.timing.anchor
                var confirmation:Double?
                for sample in recording.frames {
                    clock.now=sample.capturedAt+(mode=="stale" ? 2:0.125)
                    var o=BoardObservation(readings:mode=="original" ? sample.originalReadings:sample.readings,size:19,
                        footprints:sample.footprints,capturedAt:sample.capturedAt,handObstructed:false,
                        evidenceFrameID:sample.evidence.values.first!.frameID,evidenceReferenceID:sample.evidence.values.first!.referenceID,
                        emptyCrossingEvidence:mode=="original" ? sample.evidence.filter{$0.value.whiteOccluders==nil}:sample.evidence)
                    if black {
                        o.readings[66] = .init(row:3,col:9,occupancy:.white,confidence:1,delta:0.3)
                        o.readings[98] = .init(row:5,col:3,occupancy:.black,confidence:1,delta:-0.3)
                    }
                    if mode=="missing-proof" {o.emptyCrossingEvidence[78]=nil}
                    if mode=="mask-color" {
                        let white=o.readings[97];o.readings[97] = .init(row:5,col:2,occupancy:.black,confidence:1,delta:-0.3);o.readings[97]=white
                    }
                    if mode=="mask-geometry" {let shapes=o.footprints;o.footprints.removeAll{$0.row==5 && $0.col==2};o.footprints=shapes}
                    if mode=="manual-mask" {o.manualPoints=[97];o.manualPoints=[]}
                    if mode=="reassigned-mask" {o.trackedAssignments=[97:78];o.trackedAssignments=[:]}
                    if mode=="hand" {o.handObstructed=true}
                    if mode=="wrong-frame" {o.evidenceFrameID=UUID()}
                    if mode=="wrong-reference" {o.evidenceReferenceID=UUID()}
                    if mode=="extra-black" || mode=="extra-white" {
                        let color:Occupancy=mode=="extra-black" ? .black:.white
                        for point in [78,80] {o.readings[point] = .init(row:point/19,col:point%19,occupancy:color,confidence:1,delta:0)}
                    }
                    if mode=="prompt-reply" {o.readings[78] = .init(row:4,col:2,occupancy:black ? .white:.black,confidence:1,delta:0)}
                    if mode=="covering-outline" {o.footprints.append(.init(row:4,col:2,center:.init(x:2,y:4),radiusCol:0.44,radiusRow:0.46,quality:0.99))}
                    if ["original","missing-proof","mask-color","mask-geometry","manual-mask","reassigned-mask","wrong-frame","wrong-reference","extra-black","extra-white"].contains(mode) {
                        check(!o.hasFreshEmptyCrossingEvidence(at:78),"\(mode) retained an invalid pixel proof")
                    }
                    laser.observeCamera(hand:o.handObstructed,valid:true,capturedAt:sample.capturedAt,now:clock.now,context:"o16-recorded-grid")
                    ai.consume(o,now:clock.now)
                    check(ai.snapshot!.moves.count==moves.count+(mode=="prompt-reply" && !ai.snapshot!.pendingPlacement ? 1:0),"\(mode) appended a phantom reply")
                    if !ai.snapshot!.pendingPlacement,confirmation==nil {confirmation=sample.capturedAt}
                    if ai.snapshot!.pendingPlacement {check(ai.timing.anchor==anchor,"\(mode) switched the clock while placement remained unresolved")}
                }
                let shouldConfirm=["valid","original","missing-proof","mask-color","mask-geometry","manual-mask","reassigned-mask","wrong-frame","wrong-reference"].contains(mode)
                if shouldConfirm {
                    check(confirmation != nil && ai.phase == .human,"Located target never confirmed from distinct supported frames")
                    check(confirmation!-recording.frames[0].capturedAt>=0.5,"Transition bypassed temporal stability")
                    print("CONFIRMED",mode,black ? "synthetic Black":"recorded White","span",confirmation!-recording.frames[0].capturedAt)
                } else if mode=="prompt-reply" {
                    check(confirmation != nil && ai.snapshot!.moves.last?.point==78,"A single legal prompt human reply must remain supported")
                } else {check(confirmation==nil && ai.snapshot!.pendingPlacement,"\(mode) incorrectly confirmed placement")}
                ai.pause()
            }
        }
        print("PASS: \(checks) white-neighbor controller checks")
    }
}
