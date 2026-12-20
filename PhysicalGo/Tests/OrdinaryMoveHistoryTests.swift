import Foundation

/// Synthetic board photographs with controlled detector uncertainty. No
/// hardware, app session or live game directory participates in these tests.
@main struct OrdinaryMoveHistoryTests {
    typealias Evidence = PhysicalBoardTransitionEvidence
    static func grid(_ n:Int) -> BoardCalibration {
        let a = 1/Double(n+1), b = 1-a
        return BoardCalibration(size:n,corners:[.init(x:a,y:a),.init(x:b,y:a),
            .init(x:b,y:b),.init(x:a,y:b)])!
    }
    static func picture(_ board:[String],_ n:Int,offsets:[Int:(Int,Int)]=[:]) -> GrayFrame {
        let side=(n+1)*40+1
        var pixels=[UInt8](repeating:176,count:side*side)
        for i in 1...n {
            for j in 40...n*40 {
                for d in -1...1 {
                    pixels[(40*i+d)*side+j]=82
                    pixels[j*side+40*i+d]=82
                }
            }
        }
        for p in board.indices where board[p] != "empty" {
            let (dx,dy)=offsets[p] ?? (0,0)
            let x=40*(p%n+1)+dx, y=40*(p/n+1)+dy
            for u in -19...19 {
                for v in -19...19 where u*u+v*v<=19*19 {
                    pixels[(y+v)*side+x+u]=board[p]=="black" ? 33:236
                }
            }
        }
        return .init(width:side,height:side,pixels:pixels)
    }
    static func observation(_ board:[String],_ n:Int,_ frame:GrayFrame,_ weak:Set<Int>) -> BoardObservation {
        let rows:[IntersectionReading]=board.enumerated().map {p,v in
            .init(row:p/n,col:p%n,occupancy:weak.contains(p) ? .uncertain:Occupancy(rawValue:v)!,
                  confidence:weak.contains(p) ? 0.1:0.91,delta:0)
        }
        return BoardObservation(readings:rows,size:n,capturedAt:100,handObstructed:false,
                                evidenceFrameID:frame.patchIdentity)
    }

    @MainActor static func main() async throws {
        var checks=0, failures=0
        func check(_ pass:Bool, _ message:String) {
            checks+=1
            if !pass {failures+=1;print("FAIL "+message)}
        }
        for n in [9,13,19] {
            let k=n/2
            let cases=[(k,k+1,n+k,0,-12), (n*n-1-k,n*n-k,n*n-1-k-n,0,12),
                       (k*n,k*n+n,k*n+1,-12,0),(k*n+n-1,k*n-1,k*n+n-2,12,0),
                       (0,1,n,0,-12),(n-1,n-2,n*2-1,0,-12),
                       (n*n-n,n*n-n+1,n*n-2*n,0,12),(n*n-1,n*n-2,n*n-1-n,0,12),
                       (k*n+k,k*n+k+1,k*n+k+n,0,-12)]
            for (q,p,owner,dx,dy) in cases {
                for color in [Occupancy.black,.white] {
                    var prior=Array(repeating:"empty",count:n*n)
                    prior[owner]=color == .black ? "white":"black"
                    let offsets=[owner:(dx,dy)]
                    let cal=grid(n), before=picture(prior,n,offsets:offsets)
                    var after=prior
                    after[p]=color.rawValue
                    let current=picture(after,n,offsets:offsets)
                    let source=observation(after,n,current,[q])
                    let tag="size \(n) move \(p) weak \(q) \(color)"
                    func run(_ o:BoardObservation,_ image:GrayFrame,pending:Bool=false,
                             usePrior:Bool=true,challenged:Set<Int>=[]) -> Evidence.Result {
                        Evidence.reconcile(observation:o,expected:pending ? after:prior,accepted:prior,
                            pendingPoint:pending ? p:nil,expectedPlacementColor:color,quarantined:challenged,
                            appearance:.init(stoneChanges:[p]),
                            placementImage:(image,cal),placementReference:(before,cal),
                            ordinaryPosition:usePrior ? (prior,image):nil)
                    }
                    check(run(source,current,usePrior:false).unresolvedPlacementNeighbors[p]==[q],
                          "original weak neighbor blocked "+tag)
                    for pending in [false,true] {
                        let t=run(source,current,pending:pending)
                        check(t.values==after.map(Optional.some) && t.freshPoints.contains(p) &&
                            t.retainedMoveHistory==[q] && !t.freshPoints.contains(q) &&
                            t.unresolvedPoints.isEmpty && t.uniquelyLocatedPoints.contains(p),"placement "+tag)
                        check(source.readings[q].occupancy == .uncertain,"preserve raw "+tag)
                    }
                    for extra in ["black","white"] {
                        var two=after
                        two[q]=extra
                        let photo=picture(two,n)
                        let hidden=run(observation(two,n,photo,[q]),photo)
                        check(hidden.retainedMoveHistory.isEmpty && !hidden.unresolvedPoints.isEmpty,
                              "extra with weak label "+tag)
                        let clear=run(observation(two,n,photo,[]),photo)
                        check(clear.changedPoints==[q,p] && clear.retainedMoveHistory.isEmpty,"extra positive "+tag)
                    }
                    if n==9 {
                        check(run(source,before).retainedMoveHistory.isEmpty,"wrong pixels "+tag)
                        check(run(source,current,challenged:[q]).retainedMoveHistory.isEmpty,"challenge "+tag)
                        var bad=source
                        bad.manualPoints=[q]
                        check(run(bad,current).retainedMoveHistory.isEmpty,"manual "+tag)
                        bad=source;bad.handObstructed=true
                        check(run(bad,current).retainedMoveHistory.isEmpty,"hand "+tag)
                        bad=source;bad.trackedAssignments=[q:p]
                        check(run(bad,current).retainedMoveHistory.isEmpty,"track "+tag)
                        bad=source;bad.coveredGridPoints=[q]
                        check(run(bad,current).retainedMoveHistory.isEmpty,"cover "+tag)
                        bad=source;bad.lightingBlocked=true
                        check(run(bad,current).retainedMoveHistory.isEmpty,"light "+tag)
                    }
                }
            }
        }
        let n=9,cal=grid(9)
        let empty=Array(repeating:"empty",count:81)
        for color in [Occupancy.black,.white] {
            var prior=empty
            prior[12]=color.rawValue
            let before=picture(prior,n)
            var now=prior
            now[40]=color.rawValue
            for dx in [0,5,14,40] {
                let frame=picture(now,n,offsets:[12:(dx,0)])
                let o=observation(now,n,frame,[12])
                let t=Evidence.reconcile(observation:o,expected:prior,accepted:prior,pendingPoint:nil,
                    expectedPlacementColor:color,appearance:.init(stoneChanges:[40],possibleChanges:[12]),
                    placementImage:(frame,cal),placementReference:(before,cal),ordinaryPosition:(prior,frame))
                check(t.freshPoints.contains(40) && t.retainedMoveHistory.contains(12)==(dx<=5) &&
                    t.unresolvedPoints.contains(12)==(dx>5),"limited displacement \(color) \(dx)")
            }
        }

        // Run the actual detector on before/after images, without supplying
        // labels or fits for the added stone or any captured intersections.
        let reference=picture(empty,n)
        for color in [Occupancy.black,.white] {
            let other=color == .black ? "white":"black"
            for count in 0...2 {
                var prior=empty
                let move:Int
                switch count {
                case 1:
                    prior[0]=other;prior[9]=color.rawValue;move=1
                case 2:
                    prior[0]=other;prior[9]=other;prior[1]=color.rawValue;prior[10]=color.rawValue;move=18
                default:
                    prior[12]=other;move=40
                }
                let prediction=PhysicalMoveInference.position(after:move,board:prior,size:n,color:color.rawValue)!
                let prisoners=prior.indices.filter {prior[$0] != "empty" && prediction[$0]=="empty"}
                check(prisoners.count==count,"expected prisoner count")
                let before=picture(prior,n)
                for lifted in 0...count {
                    var board=prior
                    board[move]=color.rawValue
                    for q in prisoners.prefix(lifted) {board[q]="empty"}
                    let frame=picture(board,n)
                    var o=BoardDetector.detect(frame:frame,reference:reference,calibration:cal,
                        threshold:0.15,referenceCalibration:cal,capturedAt:100)!
                    o.handObstructed=false
                    let t=Evidence.reconcile(observation:o,expected:prior,accepted:prior,pendingPoint:nil,
                        expectedPlacementColor:color,appearance:.init(stoneChanges:[move]),
                        placementImage:(frame,cal),placementReference:(before,cal),ordinaryPosition:(prior,frame))
                    let seen=t.values.compactMap{$0}
                    let tag="\(color) \(lifted)/\(count)"
                    check(t.freshPoints.contains(move) && t.values[move]==color.rawValue,"detected move "+tag)
                    check(Set(prisoners.prefix(lifted)).isSubset(of:t.freshPoints),"fresh removals "+tag)
                    check(seen==board && PhysicalMoveInference.candidate(board:prior,observed:seen,size:n,
                        color:color.rawValue)==move,"detector and rules "+tag)
                }
            }
        }

        // Bright wood can resemble a White disk in an absolute exposure
        // test. Match the previous wood and all three grid arms instead.
        for color in [Occupancy.black,.white] {
            let p=13, q=3
            var after=empty
            after[p]=color.rawValue
            func light(_ f:GrayFrame, _ wood:UInt8, eraseLine:Bool=false) -> GrayFrame {
                let values=f.pixels.enumerated().map { i,v -> UInt8 in
                    if eraseLine && abs(i%f.width-160)<=1 && (42...58).contains(i/f.width) {return wood}
                    return v==176 ? wood:v
                }
                return .init(width:f.width,height:f.height,pixels:values)
            }
            let current=light(picture(after,n),220)
            let earlier=light(reference,213)
            for kind in ["same","twoBlack","twoWhite","darkBefore","clipped","noInk","noFit",
                         "changed","covered","ambiguous","otherColor","hand","wrongPixels","alias"] {
                var board=after
                if kind=="twoBlack" {board[q]="black"}
                if kind=="twoWhite" {board[q]="white"}
                let frame=light(picture(board,n),kind=="clipped" ? 255:220,eraseLine:kind=="noInk")
                let before=kind=="darkBefore" ? reference:earlier
                var o=observation(board,n,frame,[q])
                o.readings[p] = .init(row:1,col:4,occupancy:color,confidence:0.98,delta:0)
                if kind != "noFit" {
                    o.footprints=[.init(row:1,col:4,center:.init(x:4,y:kind=="ambiguous" ? 0.5:1),
                        radiusCol:0.475,radiusRow:0.475,quality:0.97)]
                }
                if kind=="covered" {o.coveredGridPoints=[q]}
                if kind=="alias" {o.trackedAssignments=[q:p]}
                if kind=="hand" {o.handObstructed=true}
                if kind=="wrongPixels" {o.evidenceFrameID=current.patchIdentity}
                if kind=="otherColor" {o.readings[q] = .init(row:0,col:3,
                    occupancy:color == .black ? .white:.black,confidence:0.9,delta:0)}
                let t=Evidence.reconcile(observation:o,expected:empty,accepted:empty,pendingPoint:nil,
                    expectedPlacementColor:color,appearance:.init(changedTargets:[p],
                    stoneChanges:[p],possibleChanges:kind=="changed" ? [q]:[]),
                    placementImage:(frame,cal),placementReference:(before,cal),ordinaryPosition:(empty,frame))
                check(t.retainedMoveHistory.contains(q)==(kind=="same"),"bright exterior \(color) \(kind)")
                if kind=="same" {
                    check(t.freshPoints.contains(p) && !t.freshPoints.contains(q) &&
                          t.values==after.map(Optional.some),"one real addition with bright wood")
                } else {
                    check(t.values != after.map(Optional.some),"competing bright image not cleared "+kind)
                }
            }
        }

        // Drive the production controller, including its stable witness,
        // persisted physical map, engine decision and cleanup loop.
        let root=FileManager.default.temporaryDirectory.appendingPathComponent("ordinary-"+UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:root)}
        var stamp=100.0
        func feed(_ ai:PhysicalAI,_ board:[String],weak:Set<Int>=[],count:Int=3,
                  offsets:[Int:(Int,Int)]=[:],wrongImage:Bool=false) {
            let frame=picture(board,n,offsets:offsets)
            for _ in 0..<count {
                stamp+=0.25
                let f=ai.laser.frames.frame(capturedAt:stamp,timestamp:.init(capturedAt:stamp,
                    arrivedAt:stamp,source:"cameraPresentation",presentationSeconds:stamp),
                    now:stamp,wall:stamp+2000)
                ai.laser.noteFrame(f)
                ai.laser.observeCamera(hand:false,valid:true,capturedAt:stamp,now:stamp,context:"grid")
                var o=observation(board,n,frame,weak)
                if wrongImage {o.evidenceFrameID=UUID()}
                o.capturedAt=stamp
                ai.consume(o,now:stamp,appearance:.init(frame:frame,calibration:cal,metadata:f))
            }
        }
        func start(_ moves:[Int],offsets:[Int:(Int,Int)]=[:]) throws -> (PhysicalAI,[String]) {
            let folder=root.appendingPathComponent(UUID().uuidString)
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            var settings=PhysicalAISettings()
            settings.size=9
            settings.humanBlack=moves.count%2==0
            var prior=empty
            var entries=[PhysicalAI.SavedMove]()
            for (i,p) in moves.enumerated() {
                let black=i%2==0
                prior=PhysicalMoveInference.position(after:p,board:prior,size:n,color:black ? "black":"white")!
                entries.append(.init(point:p,decisionReceivedAtUnix:black==settings.humanBlack ? nil:999))
            }
            let saved=PhysicalAI.Snapshot(id:UUID(),settings:settings,moves:entries,
                timing:.init(blackToPlay:settings.humanBlack),
                verifiedPosition:.init(cells:prior,cameraContext:"grid",historyReason:"camera_verified_position"))
            try JSONEncoder().encode(saved).write(to:folder.appendingPathComponent("current.json"))
            let laser=PhysicalLaserGuidance(directory:folder.appendingPathComponent("bridge"),
                automatic:false,wallTime:{stamp+2000},uptime:{stamp})
            let ai=PhysicalAI(directory:folder,generate:{_,_ in "G3"},laser:laser,
                              uptime:{stamp},wallTime:{stamp+2000})
            feed(ai,prior,count:1,offsets:offsets)
            ai.confirmLaserPhysicallyOff()
            feed(ai,prior,offsets:offsets)
            ai.resume()
            feed(ai,prior,count:5,offsets:offsets)
            check(ai.phase == .human && ai.cells==prior,"start verified game")
            return (ai,prior)
        }
        let offsets=[12:(0,-12)]
        for moves in [[12,70],[12,70,38]] {
            let color=moves.count%2==0 ? "black":"white"
            let opponent=color=="black" ? "white":"black"
            let (ai,prior)=try start(moves,offsets:offsets)
            var placed=prior
            placed[4]=color
            feed(ai,placed,weak:[3,40],count:2,offsets:offsets)
            check(ai.snapshot?.moves.count==moves.count,"single or paired views cannot commit")
            feed(ai,placed,weak:[3,40],count:1,offsets:offsets)
            check(ai.snapshot?.moves.count==moves.count+1 && ai.snapshot?.moves.last?.point==4 &&
                  ai.snapshot?.verifiedPosition?.cells==placed,"human adds \(color) by obscured vacancy")
            feed(ai,placed,weak:[3,40],count:4,offsets:offsets)
            for _ in 0..<100 where ai.snapshot?.pendingPlacement != true {await Task.yield()}
            check(ai.pendingPoint==60 && ai.snapshot?.verifiedPosition?.cells==placed,"decision is unplaced")
            feed(ai,placed,weak:[60,61],count:4,offsets:offsets)
            check(ai.pendingPoint==60,"unknown target stays pending")
            var mirrored=placed
            mirrored[60]=opponent
            feed(ai,mirrored,weak:[61,3],count:2,offsets:offsets)
            check(ai.pendingPoint==60,"two views cannot clear the pending move")
            feed(ai,mirrored,weak:[61,3],count:4,offsets:offsets)
            check(ai.pendingPoint==nil && ai.phase == .human && ai.snapshot?.moves.count==moves.count+2 &&
                  ai.snapshot?.verifiedPosition?.cells==mirrored,"pending \(opponent) confirmed once")
            ai.pause()
        }
        for mode in ["second","hiddenBlack","hiddenWhite","missing","wrongImage","wrongTurn"] {
            let (ai,prior)=try start([12,70],offsets:offsets)
            var changed=prior
            changed[4]=mode=="wrongTurn" ? "white":"black"
            if mode.hasPrefix("hidden") || mode=="second" {changed[40]=mode=="hiddenWhite" ? "white":"black"}
            if mode=="missing" {changed[70]="empty"}
            feed(ai,changed,weak:mode.hasPrefix("hidden") ? [3,40]:[3],count:6,
                 offsets:offsets,wrongImage:mode=="wrongImage")
            check(ai.snapshot?.moves.count==2 && ai.snapshot?.verifiedPosition?.cells==prior,"block "+mode)
            ai.pause()
        }

        // Black captures White at the corner, with zero, some or all of
        // the prisoners already lifted. Only measured cleanup can finish.
        for (moves,p,prisoners) in [([9,0,80,2],1,[0]),([1,0,10,9],18,[0,9])] {
            for removed in 0...prisoners.count {
                let (ai,prior)=try start(moves)
                var board=prior
                board[p]="black"
                for q in prisoners.prefix(removed) {board[q]="empty"}
                let final=PhysicalMoveInference.position(after:p,board:prior,size:n,color:"black")!
                feed(ai,board,weak:[50])
                check(ai.snapshot?.moves.count==5 && ai.snapshot?.moves.last?.point==p &&
                      ai.cells==final && ai.snapshot?.verifiedPosition?.cells==board,
                      "record capture \(removed)/\(prisoners.count)")
                if removed<prisoners.count {
                    feed(ai,board,weak:Set(prisoners.dropFirst(removed)),count:4)
                    check(ai.snapshot?.captureIndication != nil && ai.phase == .checking,
                          "unseen prisoners still pending")
                }
                feed(ai,final,weak:[50],count:5)
                check(ai.snapshot?.captureIndication==nil && ai.snapshot?.moves.count==5 &&
                      ai.snapshot?.verifiedPosition?.cells==final,"verify cleanup exactly once")
                ai.pause()
            }
        }
        print("Ordinary history: \(checks) checks, \(failures) failures")
        if failures>0 {exit(1)}
    }
}
