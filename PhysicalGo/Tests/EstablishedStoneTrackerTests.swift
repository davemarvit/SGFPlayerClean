import Foundation

@main struct EstablishedStoneTrackerTests {
    static func main() throws {
        setbuf(stdout,nil);var checks=0
        func check(_ ok:Bool,_ message:String) {checks += 1;if !ok {fatalError(message)}}
        func view(_ stones:[Int:Occupancy],offsets:[Int:ImagePoint]=[:],unknown:Set<Int>=[],quality:Double=0.98,size:Int=9)->BoardObservation {
            let readings=(0..<size*size).map {i in IntersectionReading(row:i/size,col:i%size,occupancy:unknown.contains(i) ? .uncertain:stones[i] ?? .empty,confidence:0.98,delta:0)}
            let shapes=stones.keys.sorted().map {p in StoneFootprint(row:p/size,col:p%size,
                center:offsets[p] ?? .init(x:Double(p%size),y:Double(p/size)),radiusCol:0.5,radiusRow:0.5,quality:quality)}
            return .init(readings:readings,size:size,footprints:shapes)
        }
        let expected=(0..<81).map {$0==40 ? Occupancy.white:.empty}
        var t=EstablishedStoneTracker(),now=0.0
        func feed(_ observation:BoardObservation,_ count:Int=3,context:String="game")->BoardObservation {
            var result=observation
            for _ in 0..<count {now += 0.51;result=t.observe(observation,expected:expected,context:context,now:now)}
            return result
        }
        let centered=view([40:.white])
        _=feed(centered,2);check(t.tracks.isEmpty,"Initialized from fewer than three independent views")
        _=feed(centered,1);check(t.tracks.count==1,"Stable stone not established")
        let nudged=view([40:.white],offsets:[40:.init(x:4.25,y:4)])
        _=feed(nudged,2);check(t.tracks[40]!.shape.center.x==4,"One nudge immediately replaced stable geometry")
        _=feed(nudged,1);check(t.tracks[40]!.shape.center.x==4.25,"Stable off-center position did not update")
        check(t.tracks[40]!.point==40,"Nudge changed logical identity")
        let saved=t.tracks[40]!.shape.center
        _=feed(view([:],unknown:[40]),4)
        check(t.tracks[40]!.shape.center==saved,"Occlusion erased the prior physical center")
        check(t.report.uncertain==[40],"Missing outline not reported")
        _=feed(nudged,3)
        let stableTime=now
        _=t.observe(nudged,expected:expected,context:"game",now:now+0.1)
        check(!t.report.scanned,"Background scan ignored rate limit")
        _=t.observe(nudged,expected:expected,context:"game",now:now+0.1)
        check(!t.report.scanned,"Duplicate timestamp produced evidence")
        now=stableTime+0.2
        // Two fitted labels for ONE disk. Both fits see the same physical center.
        let duplicate=view([40:.white,41:.white],offsets:[40:.init(x:4.50,y:4),41:.init(x:4.50,y:4)])
        let firstDuplicate=feed(duplicate,1)
        check(firstDuplicate.signature[41] == .uncertain,"Duplicate entered move evidence while physical update was pending")
        check(t.tracks[40]!.shape.center.x==4.25,"Duplicate quarantine prematurely moved the physical anchor")
        let resolved=feed(duplicate,2)
        check(resolved.signature[40] == .white && resolved.signature[41] == .uncertain,"One disk was counted twice")
        check(resolved.trackedAssignments==[41:40],"Derived assignment lacks provenance")
        check(duplicate.signature[41] == .white && duplicate.trackedAssignments.isEmpty,"Raw camera evidence was overwritten")
        let shiftedAlias=view([41:.white],offsets:[41:.init(x:4.52,y:4)],unknown:[40])
        let associated=feed(shiftedAlias)
        check(associated.signature[40] == .white && associated.signature[41] == .uncertain,"Shifted disk lost its established identity")
        let definiteEmpty=view([41:.white],offsets:[41:.init(x:4.52,y:4)])
        check(feed(definiteEmpty).signature[40] == .empty,"A definite empty observation was overridden")
        let two=view([40:.white,41:.white])
        let untouched=feed(two)
        check(untouched.signature[41] == .white && untouched.trackedAssignments.isEmpty,"Two real stones merged")
        check(t.tracks[41]==nil,"New move enrolled before authoritative game update")
        // A recorded stone may disappear in a capture; never fill it from history.
        let absent=feed(view([:]))
        check(absent.signature[40] == .empty,"History filled a missing/captured stone")
        _=t.observe(view([:]),expected:Array(repeating:.empty,count:81),context:"game",now:now+0.51)
        check(t.tracks.isEmpty,"Captured identity retained after game update")
        now += 0.51
        _=feed(centered)
        let original=t.tracks[40]!.shape.center
        _=feed(view([40:.white],offsets:[40:.init(x:4.3,y:4)],quality:0.75))
        check(t.tracks[40]!.shape.center==original,"Weak outline poisoned tracking")
        var manual=duplicate;manual.manualPoints=[40,41]
        check(feed(manual).trackedAssignments.isEmpty,"Tracking overrode manual corrections")
        var blocked=centered;blocked.lightingBlocked=true
        _=feed(blocked,1);check(t.tracks.isEmpty,"Lighting failure retained active associations")
        _=feed(centered)
        _=feed(duplicate,1,context:"different game");check(t.tracks.isEmpty,"Track reused across games/orientations")
        _=feed(centered)
        now += 3
        _=feed(duplicate,1);check(t.tracks.isEmpty,"Camera gap retained active associations")
        _=feed(centered)
        let wildlyMoved=view([40:.white],offsets:[40:.init(x:4.75,y:4)])
        _=feed(wildlyMoved)
        check(t.tracks[40]!.shape.center.x==4,"Historical center drifted into a neighboring intersection")
        // Simultaneous coherent motion belongs to grid recovery, not individual nudges.
        let group:[Int:Occupancy]=[20:.black,24:.white,56:.white,60:.black]
        let expectedGroup=(0..<81).map{group[$0] ?? .empty}
        var motion=EstablishedStoneTracker()
        for n in 0..<3 {_=motion.observe(view(group),expected:expectedGroup,context:"group",now:Double(n)*0.51)}
        let shifted=view(group,offsets:Dictionary(uniqueKeysWithValues:group.keys.map{($0,ImagePoint(x:Double($0%9)+0.25,y:Double($0/9)))}))
        _=motion.observe(shifted,expected:expectedGroup,context:"group",now:1.53)
        check(!motion.report.possibleBoardShift,"One motion frame triggered board recovery")
        _=motion.observe(shifted,expected:expectedGroup,context:"group",now:2.04)
        check(motion.report.possibleBoardShift,"Coordinated motion was assimilated as independent nudges")
        check(motion.tracks[20]!.shape.center.x==2,"Coordinated shift overwrote anchored geometry")
        // The safety lane carries movement timing, never new stone tracks.
        var anchor=EstablishedStoneTracker()
        for n in 0..<3 {_=anchor.observe(view(group),expected:expectedGroup,context:"guard",now:Double(n)*0.51)}
        check(anchor.needsSafetyFits(at:3.02),"Four eligible motion anchors lost their safety check at the boundary")
        check(!anchor.needsSafetyFits(at:3.021),"Expired anchors retained stone analysis on the heartbeat")
        let points=anchor.tracks.values.sorted{$0.point<$1.point}
        let current=points.map{Optional($0.shape)}
        func steady(_ fits:[StoneFootprint?])->Bool {
            EstablishedStoneTracker.stationary(anchors:points,fits:fits,size:9)
        }
        check(steady(current),"Stable current anchors requested a full board fit")
        var missing=current
        missing[0]=nil
        check(!steady(missing),"Less than four measured anchors bypassed movement analysis")
        check(!steady(current.reversed()),"A different anchor order was treated as a match")
        check(!steady(shifted.footprints.sorted{$0.row*9+$0.col<$1.row*9+$1.col}),
              "A coherent shift suppressed movement analysis")
        var poor=current
        let referenceAnchor=points[0].shape
        poor[0]=StoneFootprint(row:referenceAnchor.row,col:referenceAnchor.col,center:referenceAnchor.center,
                                radiusCol:0.45,radiusRow:0.45,quality:0.89)
        check(!steady(poor),"A weak outline counted toward the motion quorum")
        var conflict=current
        conflict[0]=StoneFootprint(row:referenceAnchor.row,col:referenceAnchor.col,
            center:.init(x:referenceAnchor.center.x+0.1,y:referenceAnchor.center.y),radiusCol:0.45,radiusRow:0.45,quality:1)
        check(!steady(conflict),"A single displaced outline bypassed the full check")
        // A high-scoring crossing-centered outline and a neighbor-masked
        // placement estimate can differ on a stationary disk of either color.
        for color in [Occupancy.white,.black] {
            let stones=group.merging([12:color,40:color,68:color]) {a,_ in a}
            let base=view(stones)
            func offset(_ dx:Double=0,_ q:Double=0.94)->StoneFootprint {
                StoneFootprint(row:4,col:4,center:.init(x:4.08+dx,y:3.88),radiusCol:0.5,radiusRow:0.5,quality:q)
            }
            func train(_ history:[[StoneFootprint]])->[EstablishedStoneTracker.Track] {
                var tracker=EstablishedStoneTracker()
                for (n,fits) in history.enumerated() {
                    var frame=base
                    frame.placementFits=fits
                    _=tracker.observe(frame,expected:base.signature,context:"masked",now:Double(n)*0.51)
                }
                return tracker.tracks.values.sorted{$0.point<$1.point}
            }
            let good=[offset()]
            let trained=train([good,good,good])
            let i=trained.firstIndex{$0.point==40}!
            check(trained[i].shape.center.x==4 && trained[i].maskedCenter==offset().center,"Mixed placement and recognition centers")
            var first=trained.map{Optional($0.shape)}
            for j in [i,5,6] {first[j]=nil}
            func refitted(_ tracks:[EstablishedStoneTracker.Track],_ fit:StoneFootprint)->Bool {
                var second=first
                second[i]=fit
                return EstablishedStoneTracker.stationary(anchors:tracks,fits:first,size:9,refit:{second})
            }
            check(refitted(trained,offset()),"Stationary masked disk refused")
            check(!refitted(trained,offset(0.091)),"Displaced masked disk cleared")
            check(!refitted(trained,trained[i].shape),"Switched back to outline after a masked disagreement")
            for history in [[[],good,good],[good,good,[offset(0,0.89)]],[good,good,good+good],[good,good,[]]] {
                check(!refitted(train(history),offset()),"Missing, weak or ambiguous placement evidence cleared")
            }
            first[i]=offset()
            check(!EstablishedStoneTracker.stationary(anchors:trained,fits:first,size:9,refit:{fatalError()}),
                  "First-pass contradiction rescued by secondary fit")
        }
        do {
            let grid=BoardCalibration(size:9,corners:[.init(x:0.1,y:0.1),.init(x:0.9,y:0.1),
                .init(x:0.9,y:0.9),.init(x:0.1,y:0.9)])!
            func cameraFrame(stones:[Int:Occupancy],shift:Double=0)->GrayFrame {
                let side=401
                var pixels=[UInt8](repeating:136,count:side*side)
                var colors=[UInt8](repeating:255,count:side*side*4)
                for y in 0..<side {for x in 0..<side {
                    let i=y*side+x
                    let col=Double(x)/40-1-shift,row=Double(y)/40-1
                    let color=stones.first {
                        hypot(col-Double($0.key%9),row-Double($0.key/9))<0.43
                    }?.value
                    switch color {
                    case .black: pixels[i]=16;colors[i*4]=16;colors[i*4+1]=16;colors[i*4+2]=16
                    case .white: pixels[i]=242;colors[i*4]=242;colors[i*4+1]=242;colors[i*4+2]=242
                    default: colors[i*4]=184;colors[i*4+1]=133;colors[i*4+2]=80
                    }
                }}
                return GrayFrame(width:side,height:side,pixels:pixels,colorBytes:colors)
            }
            let empty=cameraFrame(stones:[:]),unchanged=cameraFrame(stones:group)
            let moved=cameraFrame(stones:group,shift:0.2)
            func verify(_ now:Double,after prior:EstablishedStoneTracker.StationaryAnchorCheck?=nil,
                        frame:GrayFrame=unchanged,reference:GrayFrame=empty,context:String="guard",
                        expected:[Occupancy]=expectedGroup,source:EstablishedStoneTracker=anchor)
                ->EstablishedStoneTracker.StationaryAnchorCheck? {
                source.stationaryAnchors(frame:frame,reference:reference,grid:grid,refGrid:grid,
                    expected:expected,context:context,at:now,correction:0,shift:.init(red:0,green:0),after:prior)
            }
            let first=verify(1.90)
            check(first != nil,"Current anchor fits did not begin optical continuity")
            let three=cameraFrame(stones:group.filter{$0.key != 60})
            func isolatedFrame(_ now:Double,_ prior:EstablishedStoneTracker.StationaryAnchorCheck?,
                               _ edge:Bool=true,_ ref:GrayFrame?=nil)->EstablishedStoneTracker.StationaryAnchorCheck? {
                    return anchor.stationaryAnchors(frame:three,reference:ref ?? empty,grid:grid,refGrid:grid,
                        expected:expectedGroup,context:"guard",at:now,correction:0,shift:.init(red:0,green:0),
                        after:prior,allowIsolated:{n in edge && n==3})
            }
            let weak=isolatedFrame(2.0,first)
            check(weak?.isolated==true,"Strong to three did not continue")
            check(isolatedFrame(2.1,weak)==nil,"Two shortages continued")
            check(verify(2.1,after:weak)?.isolated==false,"Strict confirmation failed")
            check(isolatedFrame(1.95,nil)==nil && isolatedFrame(1.95,first,false)==nil,
                  "Started weak or accepted missing edges")
            check(isolatedFrame(1.90,first)==nil && isolatedFrame(2.15,first)==nil,"Repeated or expired strong evidence")
            check(isolatedFrame(1.95,first,true,cameraFrame(stones:[:]))==nil,"Weak view crossed a reference")

            check(verify(2.30)==nil,"An old dark snapshot began optical continuity after the gap")
            let next=verify(2.30,after:first)
            check(next != nil,"Continuous current anchor refits unnecessarily needed full detection")
            check(verify(2.30,after:first,frame:moved)==nil,"Previously accepted anchors hid current movement")
            check(verify(2.30,after:first,frame:empty)==nil,"Previously accepted anchors hid missing current stones")
            check(verify(2.30,after:first,reference:cameraFrame(stones:[:]))==nil,"Continuity crossed a new reference")
            check(verify(2.30,after:first,context:"new game")==nil,"Continuity crossed a new context")
            var changed=expectedGroup;changed[0] = .black
            check(verify(2.30,after:first,expected:changed)==nil,"Continuity crossed an altered expected board")
            var refreshed=anchor
            _=refreshed.observe(view(group),expected:expectedGroup,context:"guard",now:1.08)
            check(verify(2.30,after:first,source:refreshed)==nil,"Continuity crossed a different dark snapshot")
            check(verify(2.30,after:next)==nil,"A repeated capture extended continuity")
            check(verify(2.901,after:first)==nil,"A gap over one second extended continuity")
            check(verify(3.02,after:next) != nil,"The existing two-second boundary was reduced")
            check(verify(3.021,after:next)==nil,"Safety refits extended the original track expiry")
        }
        // 30 of 43 is below 70 percent. A missing rim may be remeasured,
        // while even one contradictory measurement still requires full work.
        do {
            let many=(0..<43).map { i -> EstablishedStoneTracker.Track in
                let shape=StoneFootprint(row:i/9,col:i%9,center:.init(x:Double(i%9),y:Double(i/9)),
                    radiusCol:0.45,radiusRow:0.45,quality:0.94)
                return .init(point:i,color:.white,shape:shape,lastSeen:1)
            }
            let all=many.map { Optional($0.shape) }
            func subset(_ n:Int)->[StoneFootprint?] { all.indices.map { $0<n ? all[$0]:nil } }
            func retry(_ first:[StoneFootprint?],_ second:[StoneFootprint?],calls:Int)->Bool {
                var count=0
                let ok=EstablishedStoneTracker.stationary(anchors:many,fits:first,size:9) {
                    count+=1;return second
                }
                check(count==calls,"Unexpected number of outline retries")
                return ok
            }
            // Only a coverage shortage may consult the independent scene.
            func isolated(_ n:Int,_ valid:Bool=true)->Bool {
                EstablishedStoneTracker.stationary(anchors:many,fits:subset(n),size:9,
                    allowIsolated:{ count in count==n && valid },refit:{subset(n)})
            }
            check(isolated(3) && isolated(30),"Isolated shortage did not use scene evidence")
            check(!isolated(2) && !isolated(3,false),"Missing third landmark or unstable scene passed")
            var rejected=0
            func conflictVeto(_ first:[StoneFootprint?],_ second:[StoneFootprint?])->Bool {
                EstablishedStoneTracker.stationary(anchors:many,fits:first,size:9,
                    allowIsolated:{_ in rejected+=1;return true},refit:{second})
            }
            var displaced=all
            displaced[30]=StoneFootprint(row:3,col:3,center:.init(x:3.12,y:3),radiusCol:0.45,radiusRow:0.45,quality:0.96)
            check(!conflictVeto(displaced,all) && !conflictVeto(subset(30),displaced) && rejected==0,
                  "Contradictory fits consulted a weak continuation")
            let crowd=(0..<77).map { i -> EstablishedStoneTracker.Track in
                let shape=StoneFootprint(row:i/19,col:i%19,center:.init(x:Double(i%19),y:Double(i/19)),
                    radiusCol:0.45,radiusRow:0.45,quality:0.94)
                return .init(point:i,color:.black,shape:shape,lastSeen:1)
            }
            func batch(_ n:Int)->[StoneFootprint?] {crowd.indices.map{$0<n ? crowd[$0].shape:nil}}
            var weakUses=0
            for (n,m) in [(54,54),(50,53),(55,55)] {
                let ok=EstablishedStoneTracker.stationary(anchors:crowd,fits:batch(n),size:19,
                    allowIsolated:{ count in weakUses+=1;return count==53 },refit:{batch(m)})
                check(ok,"1781 to 1783 count replay")
            }
            check(weakUses==1,"Strong count used a reduced check")
            check(!retry(subset(30),subset(30),calls:1),"Rounded up insufficient coverage")
            check(retry(subset(30),subset(31),calls:1),"Independent recovery missed quorum")
            check(retry(subset(31),[],calls:0),"Unnecessary second fit")
            check(!retry(subset(3),all,calls:0),"Sparse evidence admitted a refit")
            check(!retry(displaced,all,calls:0),"Displaced fit was discarded")
            check(!retry(subset(30),displaced,calls:1),"Displaced recovery was counted")
        }
        var guardState=anchor
        check(!guardState.observeSafetyMovement(shifted,anchor:anchor,expected:expectedGroup,
            context:"guard",now:1.53,valid:true),"Safety movement skipped the existing observation interval")
        var interrupted=guardState
        interrupted.observeWithoutSafetyFits(context:"guard",now:1.8)
        check(!interrupted.observeSafetyMovement(shifted,anchor:anchor,expected:expectedGroup,
            context:"guard",now:2.04,valid:true),"Motion streak crossed a gap without eligible anchors")
        check(guardState.observeSafetyMovement(shifted,anchor:anchor,expected:expectedGroup,
            context:"guard",now:2.04,valid:true),"Safety movement streak waited for Main application")
        check(guardState.tracks[20]!.shape.center==anchor.tracks[20]!.shape.center &&
            guardState.tracks[20]!.lastSeen==anchor.tracks[20]!.lastSeen,"Safety pixels renewed dark-approved anchors")
        check(!guardState.observeSafetyMovement(shifted,anchor:anchor,expected:expectedGroup,
            context:"guard",now:2.14,valid:false),"Invalid safety preserved motion authority")
        check(!guardState.observeSafetyMovement(shifted,anchor:anchor,expected:expectedGroup,
            context:"guard",now:3.1,valid:true),"Expired dark-approved anchors were treated as current")
        // Ambiguous same-color neighbors cannot share a disk.
        var shared=EstablishedStoneTracker()
        var expectedPair=expected;expectedPair[41] = .white
        for n in 0..<3 {_=shared.observe(two,expected:expectedPair,context:"pair",now:Double(n)*0.51)}
        for n in 3..<8 {
            let out=shared.observe(duplicate,expected:expectedPair,context:"pair",now:Double(n)*0.51)
            check(out.trackedAssignments.isEmpty,"Ambiguous disk assigned to two established stones")
        }
        // Replay measured outlines, not invented labels, from the saved off-center clip.
        struct Frame:Decodable {let captureUptime:Double;let readings:[IntersectionReading];let footprints:[StoneFootprint];let placementFits:[StoneFootprint]}
        let file=URL(fileURLWithPath:"PhysicalGo/Tests/Fixtures/UniqueOffCenter/observations.json")
        let frames=try JSONDecoder().decode([Frame].self,from:Data(contentsOf:file))
        var historical=EstablishedStoneTracker(),samples=0
        let accepted=frames.last!.readings.map(\.occupancy).map{$0 == .uncertain ? Occupancy.empty:$0}
        for frame in frames {
            let observation=BoardObservation(readings:frame.readings,size:19,footprints:frame.footprints,placementFits:frame.placementFits)
            let out=historical.observe(observation,expected:accepted,context:"archive",now:frame.captureUptime)
            check(out.signature==observation.signature,"Tracker changed archived camera classifications without a duplicate")
            samples += 1
        }
        check(!historical.tracks.isEmpty,"Saved camera outlines never established physical tracks")
        var dense=EstablishedStoneTracker(),costs=[Double]()
        let packed=Dictionary(uniqueKeysWithValues:(0..<361).map{($0,$0%2==0 ? Occupancy.black:.white)})
        let packedView=view(packed,size:19),packedExpected=packedView.signature
        for n in 0..<200 {
            _=dense.observe(packedView,expected:packedExpected,context:"dense",now:Double(n)*0.21)
            costs.append(dense.report.processingSeconds)
        }
        print("Tracking 361 stones: mean \(costs.reduce(0,+)/Double(costs.count)*1000) ms; p95 \(costs.sorted()[189]*1000) ms")
        print("PASS: \(checks) established-stone checks; \(samples) historical observations; periodic updates, nudges, duplicate disks, real neighbors, capture, manual labels, gaps, lighting, and coordinated motion")
    }
}
