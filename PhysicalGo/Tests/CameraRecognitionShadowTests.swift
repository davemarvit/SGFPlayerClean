import Foundation
import ImageIO

@main struct CameraRecognitionShadowTests {
    typealias Shadow = CameraRecognitionShadow
    typealias Safety = CameraAnalysisPipeline.CameraSafety
    typealias Row = (String,[String:String],[String:Double])

    static let grid = BoardCalibration(size:19,corners:[.init(x:0.1,y:0.1),.init(x:0.9,y:0.1),
                                                        .init(x:0.9,y:0.9),.init(x:0.1,y:0.9)])!
    static let cells = Array(repeating:Occupancy.empty,count:361)
    static let game = UUID(), reference = UUID()
    static func state(_ phase:String = "human",move:Int = 172,standby:Bool = true,
                      settled:Bool = true,setup:String = "scope") -> Shadow.State {
        .init(game:game,move:move,lastPoint:34,phase:phase,setup:setup,reference:reference,
              expected:cells,settled:settled,standby:standby)
    }
    static func safety(hand:Bool? = false) -> Safety {
        .init(aligned:grid,handObstructed:hand,exposureFailure:false,lightingBlocked:false,lightweightHeartbeat:true)
    }
    static func runDeterministic() throws {
        var time = 1.0
        var rows = [Row]()
        var epoch = UUID()
        var serial:UInt64 = 0
        let scratch = ProcessInfo.processInfo.environment["PHYSICAL_GO_SHADOW_TEST_ROOT"]
            ?? FileManager.default.temporaryDirectory.path
        guard let canonical = realpath(scratch,nil) else { throw CocoaError(.fileNoSuchFile) }
        defer { free(canonical) }
        let folder = URL(fileURLWithPath:String(cString:canonical))
            .appendingPathComponent("paired-" + UUID().uuidString)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:false)
        let io = DispatchQueue(label:"shadow-test")
        let log = RecognitionShadowLog.testing(directory:folder.path,writer:io)!
        var preserved = [String]()
        let owner = Shadow(now:{time},record:{ event,f,m in
            rows.append((event,f,m))
            return log.record(event,fields:f,metrics:m)
        },preserve:{ f,b,c in
            preserved.append(f["id"]!)
            precondition(log.preserve(f,baseline:b.pixels,current:c.pixels,width:c.width,height:c.height))
        })
        let image = GrayFrame(width:64,height:64,pixels:Array(repeating:128,count:4096))
        func step(_ expected:String, phase:Shadow.State = state(), after:Shadow.State? = nil,
                  change:Bool = false, wrong:Bool = false, hand:Bool? = false, late:Bool = false,
                  age:Double = 0.02, press:Bool = false, reverse:Bool = false) {
            serial += 1
            let capture = 1.0 + Double(serial)/8
            time = capture + age
            let key = Shadow.Key(epoch:epoch,id:serial,capture:capture)
            let raw = BoardObservation(readings:(0..<361).map { i in
                .init(row:i/19,col:i%19,occupancy:i == 3 && wrong ? .black:.empty,confidence:1,delta:0)
            },size:19,capturedAt:capture)
            let value = Shadow.Result(raw:raw,hand:hand,alignmentOK:true,delivered:true,press:press,black:17,white:42)
            let pixels = change ? GrayFrame(width:64,height:64,pixels:Array(repeating:150,count:4096)) : image
            owner.dispatch(key,state:phase,at:capture + (late || reverse ? 0.001:0.03))
            if reverse { owner.full(key,state:after ?? phase,result:value,at:capture+0.01) }
            owner.direct(key,state:phase,image:pixels,safety:safety(hand:hand),validInput:true)
            owner.drainForTesting()
            time = max(time,capture+0.05)
            if !reverse { owner.full(key,state:after ?? phase,result:value,at:capture+0.05) }
            owner.drainForTesting()
            io.sync {}
            let r = rows.last!
            if r.1["verdict"] != expected {print("Unexpected verdict",serial,r.1)}
            precondition(r.0 == "comparison" && r.1["verdict"] == expected,"\(serial) \(r.1)")
            if late || reverse {precondition(r.1["timing"] == "late")}
        }
        step("required")
        step("agree")
        step("contradiction",wrong:true,reverse:true)
        step("required")
        step("contradiction",press:true)
        step("agree",late:true)
        step("required",change:true)
        step("required")
        step("required",hand:true)
        step("required")
        step("required",hand:nil)
        step("required")
        step("required",age:0.2)
        precondition(rows.last?.1["reason"] == "stale")
        step("required")
        step("contradiction",after:state("placing",move:173))
        step("required",phase:state("placing",move:173))
        step("required",phase:state(standby:false))
        step("required",phase:state(settled:false))
        step("required",phase:state("thinking"))
        step("agree",phase:state("thinking"))
        epoch = UUID()
        step("required",phase:state("thinking"))
        step("required",phase:state(setup:"new"))
        step("required")
        for _ in 0..<105 {
            let n = rows.count
            serial += 1
            let stamp = 1 + Double(serial)/8
            time = stamp + 0.01
            let key = Shadow.Key(epoch:epoch,id:serial,capture:stamp)
            let raw = BoardObservation(readings:(0..<361).map {
                .init(row:$0/19,col:$0%19,occupancy:.empty,confidence:1,delta:0)
            },size:19,capturedAt:stamp)
            owner.direct(key,state:state(),image:image,safety:safety(),validInput:true)
            owner.dispatch(key,state:state(),at:stamp+0.03)
            owner.drainForTesting()
            time = stamp + 0.05
            owner.full(key,state:state(),result:.init(raw:raw,hand:false,alignmentOK:true,
                delivered:true,press:false,black:17,white:42),at:stamp+0.05)
            owner.drainForTesting()
            io.sync {}
            precondition(rows.count == n + 4)
        }
        precondition(rows.contains { $0.0=="prediction" && $0.1["reason"]=="audit" })
        precondition(rows.contains { $0.0=="prediction" && $0.1["reason"]=="consumerDeadline" })
        precondition(preserved == ["3"])
        precondition(FileManager.default.fileExists(atPath:folder.appendingPathComponent("first-discrepancy/metadata.json").path))
        // Colliding frame IDs from another stream or another capture never pair.
        for i in 1...8 {
            owner.dispatch(.init(epoch:epoch,id:200+UInt64(i),capture:15+Double(i)),state:state(),at:15+Double(i))
            owner.drainForTesting()
        }
        precondition(rows.contains { $0.0 == "unpaired" && $0.1["reason"] == "missingCallback" })
        io.sync {}
        print("Replay log",folder.path)
        print("PASS deterministic joins, reversed callbacks, stale boundary, clocks, event gates, first disagreement and ten-second review")
    }

    static func overload() {
        let gate = DispatchSemaphore(value:0), started = DispatchSemaphore(value:0)
        var totals = [Double]()
        let observer = Shadow(capacity:1,record:{ _,_,m in
            if totals.isEmpty { started.signal();gate.wait() }
            totals.append(m["observerDropped"]!)
            return true
        })
        let key = Shadow.Key(epoch:UUID(),id:1,capture:1)
        observer.dispatch(key,state:state(),at:1)
        precondition(started.wait(timeout:.now()+2) == .success)
        for i in 0..<100 { observer.dispatch(key,state:state(),at:Double(i)) }
        gate.signal()
        observer.drainForTesting()
        observer.dispatch(.init(epoch:key.epoch,id:2,capture:2),state:state(),at:2)
        observer.drainForTesting()
        precondition(totals == [0,100])
        print("PASS blocked observer sheds all 100 excess offers without delaying producers")
    }

    private typealias Placement = Shadow.Placement
    private typealias Frame = PhysicalLaserFrameBroker.Frame

    private final class PlacementReplay {
        var uptime = 0.0
        var wall = 1000.0
        var rows = [Row]()
        let epoch = UUID()
        let newEpoch = UUID()
        let still = GrayFrame(width:64,height:64,pixels:Array(repeating:128,count:4096))
        let changed = GrayFrame(width:64,height:64,pixels:(0..<4096).map { index in
            index % 64 < 16 && index / 64 < 16 ? 192 : 128
        })
        lazy var placement = Placement(now:{ [unowned self] in self.uptime },wall:{ [unowned self] in self.wall },
            record:{ [unowned self] event, fields, metrics in self.rows.append((event,fields,metrics)) })

        func context(revision:Int = 7,sequence:Int? = nil) -> Placement.Context {
            .init(game:CameraRecognitionShadowTests.game,move:177,point:161,setup:"paired",revision:revision,
                  reference:CameraRecognitionShadowTests.reference,expected:CameraRecognitionShadowTests.cells,
                  sequence:sequence)
        }

        func frame(_ id:UInt64,_ capture:Double,epoch:UUID? = nil) -> Frame {
            .init(streamEpoch:epoch ?? self.epoch,frameID:id,capturedAtUptime:capture,
                  arrivedAtUptime:capture+0.0078125,capturedAtUnix:capture+1000,
                  timestampSource:"cameraPresentation",presentationSeconds:capture)
        }

        func direct(_ frame:Frame,context:Placement.Context? = nil,proof:VerifiedDotMonitor.Proof? = nil,
                    image:GrayFrame? = nil,hand:Bool? = false,uptimeAge:Double = 0.015625,
                    wallAge:Double = 0.015625) {
            uptime = frame.capturedAtUptime + uptimeAge
            wall = frame.capturedAtUnix + wallAge
            placement.direct(frame,context:context ?? self.context(),proof:proof,image:image ?? still,
                             safety:CameraRecognitionShadowTests.safety(hand:hand))
            placement.drainForTesting()
        }

        func full(_ frame:Frame,context:Placement.Context? = nil,at completion:Frame? = nil,
                  addedStone:Bool = false) {
            let current = completion ?? frame
            uptime = max(uptime,current.capturedAtUptime+0.03125)
            wall = max(wall,current.capturedAtUnix+0.03125)
            let raw = BoardObservation(readings:(0..<361).map { point in
                .init(row:point/19,col:point%19,occupancy:addedStone && point == 160 ? .black : .empty,
                      confidence:1,delta:0)
            },size:19,capturedAt:frame.capturedAtUptime)
            placement.full(frame,context:context ?? self.context(),raw:raw,aligned:true,hand:false)
            placement.drainForTesting()
        }

        func expect(_ action:String,frame:UInt64,baseline:UInt64? = nil) {
            let latest = rows.last!
            precondition(latest.0 == "reference" && latest.1["action"] == action &&
                         latest.1["frame"] == String(frame),"Expected \(action) for \(frame): \(latest)")
            if let baseline {
                precondition(latest.1["baseline"] == String(baseline),"Unexpected baseline: \(latest)")
            }
        }

        var learned: [UInt64] {
            rows.compactMap { event, fields, _ in
                guard event == "reference", fields["action"] == "verified" || fields["action"] == "refresh",
                      let frame = fields["frame"] else { return nil }
                return UInt64(frame)
            }
        }
    }

    private static func placementReference() {
        let replay = PlacementReplay()
        let cold = replay.frame(1,1)
        replay.direct(cold)
        replay.expect("sample",frame:1)
        precondition(replay.learned.isEmpty)
        replay.full(cold,addedStone:true)
        replay.expect("rejected",frame:1)
        precondition(replay.learned.isEmpty)

        let matching = replay.frame(2,1.125)
        replay.direct(matching)
        replay.expect("quiet",frame:2,baseline:1)
        replay.full(matching)
        replay.expect("verified",frame:2)

        replay.direct(replay.frame(3,1.25))
        replay.expect("quiet",frame:3,baseline:2)
        let moved = replay.frame(4,1.375)
        replay.direct(moved,image:replay.changed)
        replay.expect("change",frame:4,baseline:2)
        replay.full(moved)

        let covered = replay.frame(5,1.5)
        replay.direct(covered,hand:true)
        replay.expect("blocked",frame:5)
        replay.full(covered)
        let unknown = replay.frame(6,1.625)
        replay.direct(unknown,hand:nil)
        replay.expect("blocked",frame:6)
        replay.full(unknown)

        let revised = replay.context(revision:8)
        let newest = replay.frame(7,1.75)
        replay.direct(newest,context:revised)
        replay.expect("sample",frame:7)
        replay.full(newest)
        precondition(replay.learned == [2])

        let beforeRestart = replay.frame(8,1.8125)
        replay.direct(beforeRestart,context:revised)
        let restarted = replay.frame(8,1.875,epoch:replay.newEpoch)
        replay.direct(restarted,context:revised)
        replay.expect("sample",frame:8)
        replay.full(beforeRestart,context:revised,at:restarted)
        precondition(replay.learned == [2])
        replay.full(restarted,context:revised)
        replay.expect("verified",frame:8)

        for (id,uptimeAge,wallAge) in [(9,0.2,0.015625),(10,0.015625,0.2)] {
            let stale = replay.frame(UInt64(id),2+Double(id-9)*0.25,epoch:replay.newEpoch)
            replay.direct(stale,context:revised,uptimeAge:uptimeAge,wallAge:wallAge)
            replay.expect("stale",frame:UInt64(id))
            replay.full(stale,context:revised)
        }
        precondition(replay.learned == [2,8])

        let delayed = PlacementReplay()
        let fresh = delayed.frame(1,3)
        delayed.direct(fresh)
        delayed.expect("sample",frame:1)
        delayed.full(fresh,at:delayed.frame(2,3.25))
        precondition(delayed.learned.isEmpty)

        let recovered = PlacementReplay()
        recovered.direct(recovered.frame(1,4))
        let changed = recovered.frame(2,4.125)
        recovered.direct(changed,image:recovered.changed)
        recovered.expect("change",frame:2)
        let clear = recovered.frame(3,4.25)
        recovered.direct(clear)
        recovered.full(changed,at:clear)
        recovered.expect("rejected",frame:2)
        precondition(recovered.learned.isEmpty)
        recovered.full(clear)
        recovered.expect("verified",frame:3)
        print("PASS placement learns from a matching board and refuses change, hands, stale exposures and foreign full results")
    }

    private static func placementOpticalReference() {
        let replay = PlacementReplay()
        let lit = replay.context(sequence:12)
        let sample = replay.frame(1,2)
        replay.direct(sample,context:lit)
        replay.expect("waitingProof",frame:1)
        replay.direct(replay.frame(2,2.0625),context:lit,proof:.init(id:1,capturedAt:2.015625))
        replay.expect("waitingProof",frame:2)
        let exact = VerifiedDotMonitor.Proof(id:1,capturedAt:2)
        let nomination = replay.frame(3,2.125)
        replay.direct(nomination,context:lit,proof:exact)
        precondition(replay.rows.contains { event, fields, _ in
            event == "reference" && fields["action"] == "optical" && fields["frame"] == "1"
                && fields["baseline"] == "1"
        })
        replay.expect("quiet",frame:3,baseline:1)
        replay.full(nomination,context:lit)
        precondition(replay.learned.isEmpty)
        replay.full(sample,context:lit,at:nomination)
        replay.expect("verified",frame:1)

        precondition(replay.learned == [1])
        for nextEpoch in [false,true] {
            let retired = PlacementReplay()
            retired.direct(retired.frame(1,2),context:lit)
            let next = retired.frame(2,2.125,epoch:nextEpoch ? retired.newEpoch : retired.epoch)
            let context = nextEpoch ? lit : retired.context(sequence:13)
            retired.direct(next,context:context,proof:exact)
            retired.expect("waitingProof",frame:2)
            precondition(retired.learned.isEmpty)
        }
        print("PASS optical reference requires exact exposure identity, sequence, epoch and matching full board")
    }

    private static func placementAudit() {
        for interrupted in [false,true] {
            let replay = PlacementReplay()
            let initial = replay.frame(1,4)
            replay.direct(initial)
            replay.full(initial)
            replay.expect("verified",frame:1)
            let due = interrupted ? 82 : 80
            for offset in 1...due {
                let frame = replay.frame(UInt64(offset+1),4+Double(offset)/8)
                replay.direct(frame,hand:interrupted && offset == 1)
                replay.full(frame)
                if offset < due { precondition(replay.learned == [1]) }
            }
            let refreshed = UInt64(due+1)
            replay.expect("refresh",frame:refreshed)
            precondition(replay.learned == [1,refreshed])
            let next = refreshed+1
            replay.direct(replay.frame(next,4+Double(due+1)/8))
            replay.expect("quiet",frame:next,baseline:refreshed)
        }
        print("PASS a placement audit refreshes after ten continuous quiet seconds, including after interruption")
    }

    private static func placementTransition() {
        for foreign in [false,true] {
            let r=PlacementReplay()
            let f=r.frame(1,2)
            let k=Shadow.Key(epoch:r.epoch,id:1,capture:2)
            let before=state("thinking",move:176,setup:foreign ? "other":"paired")
            let observer=Shadow(now:{2.06},record:{_,_,_ in true})
            let raw=BoardObservation(readings:(0..<361).map {
                .init(row:$0/19,col:$0%19,occupancy:.empty,confidence:1,delta:0)
            },size:19,capturedAt:2)
            r.uptime=2.06;r.wall=1002.06
            observer.dispatch(k,state:before,at:2.03)
            observer.direct(k,state:before,image:r.still,safety:safety(),validInput:true,origin:(r.placement,f))
            observer.full(k,state:before,result:.init(raw:raw,hand:false,alignmentOK:true,delivered:true,
                press:false,black:12,white:15),at:2.05)
            observer.drainForTesting();r.placement.drainForTesting()
            r.direct(r.frame(2,2.125))
            r.expect(foreign ? "sample":"quiet",frame:2,baseline:foreign ? 2:1)
        }
        let r=PlacementReplay(),lit=r.context(sequence:12)
        for n in 0...81 {
            let frame=r.frame(UInt64(n+1),4+Double(n)/8)
            let nomination:VerifiedDotMonitor.Proof?=n>0 ? .init(id:UInt64(n),capturedAt:4+Double(n-1)/8):nil
            r.direct(frame,context:lit,proof:nomination)
            r.full(frame,context:lit)
        }
        precondition(r.learned==[1,81],"Full-before-optical refresh missed: \(r.learned)")
        print("PASS exact dark handoff, setup isolation and full-before-optical refresh")
    }

    private enum RimSide { case top, right, bottom, left }

    private static func stationaryRimMovement() {
        let dimension = 809
        let firstLine = 80.0
        let cell = 36.0
        let lastLine = firstLine + 18 * cell
        let center = (firstLine + lastLine) / 2
        let nearRim = firstLine - 0.55 * cell
        let farRim = lastLine + 0.55 * cell
        let low = firstLine / Double(dimension - 1)
        let high = lastLine / Double(dimension - 1)
        let grid = BoardCalibration(size:19,corners:[.init(x:low,y:low),.init(x:high,y:low),
                                                     .init(x:high,y:high),.init(x:low,y:high)])!

        func board(dx:Double = 0,dy:Double = 0,angle:Double = 0,contrast:Double = 128,
                   hidden:Set<RimSide> = []) -> GrayFrame {
            let c = cos(angle), s = sin(angle)
            let hideTop = hidden.contains(.top), hideRight = hidden.contains(.right)
            let hideBottom = hidden.contains(.bottom), hideLeft = hidden.contains(.left)
            var pixels = [UInt8]()
            pixels.reserveCapacity(dimension * dimension)
            for row in 0..<dimension {
                for col in 0..<dimension {
                    let imageX = Double(col) - center - dx
                    let imageY = Double(row) - center - dy
                    let x = center + c * imageX + s * imageY
                    let y = center - s * imageX + c * imageY
                    if (hideTop && abs(y - nearRim) < 24) || (hideBottom && abs(y - farRim) < 24) ||
                       (hideLeft && abs(x - nearRim) < 24) || (hideRight && abs(x - farRim) < 24) {
                        pixels.append(48)
                        continue
                    }
                    let distance = min(x - nearRim,farRim - x,y - nearRim,farRim - y)
                    let coverage = min(1,max(0,distance + 0.5))
                    pixels.append(UInt8((48 + contrast * coverage).rounded()))
                }
            }
            return GrayFrame(width:dimension,height:dimension,pixels:pixels)
        }

        let reference = board()
        let rim = StationaryRim(reference:reference,grid:grid)!
        let stationary = rim.measure(reference)!
        precondition(stationary.sides == 4 && stationary.maximumPixels < 0.01)

        for (dx,dy) in [(1.0,0.0),(-1.0,0.0),(0.0,1.0),(0.0,-1.0)] {
            let translation = rim.measure(board(dx:dx,dy:dy))!
            precondition(translation.sides == 4 && abs(translation.maximumPixels - 1) < 0.25,
                         "Unexpected translation for (\(dx), \(dy)): \(translation)")
        }
        let rotated = rim.measure(board(angle:0.006))!
        precondition(rotated.sides == 4 && (2.3...3.2).contains(rotated.maximumPixels),
                     "Unexpected rotation: \(rotated)")

        let smallShift = board(dx:0.75)
        let tiles = CameraTileDifference.compare(
            current:.init(pixels:smallShift.pixels,width:dimension,height:dimension),previous:nil,
            reference:.init(pixels:reference.pixels,width:dimension,height:dimension)).reference!
        let smallMotion = rim.measure(smallShift)!
        precondition(tiles.peakTileMean <= 12 && smallMotion.maximumPixels > 0.5,
                     "Expected measurable rim movement below the tile threshold: \(tiles.peakTileMean), \(smallMotion)")

        let h=PlacementReplay()
        let context=h.context(sequence:28)
        let first=h.frame(1,1)
        let evidence = Safety(aligned:grid,handObstructed:false,exposureFailure:false,
                         lightingBlocked:false,lightweightHeartbeat:true)
        typealias GridPolicy = CameraAnalysisPipeline.PrintedGridCheck
        let fullPolicy = GridPolicy.optional
        precondition(fullPolicy.forStationaryProof == .disabled && fullPolicy == .optional)
        precondition(GridPolicy.required.forStationaryProof == .required)
        for policy in [GridPolicy.required, .optional, .disabled] {
            precondition(policy.forStationaryProof.allowsStationaryComparison)
        }
        var opening=evidence
        opening.requiresPrintedGrid=true
        precondition(opening.brokerCalibration == nil && !opening.surfaceHoldOnly)
        opening.printedGrid=grid
        precondition(opening.brokerCalibration != nil)
        opening.printedGrid=nil
        precondition(opening.brokerCalibration == nil)
        precondition(GridPolicy.disabled.forStationaryProof == .disabled)
        // Replay the observed acquisition lag with no replacement frame.
        for count in [11,12,13,16,17] {
            let delayed=PlacementReplay()
            for n in 0..<count {
                let t=1+Double(n)/10
                delayed.uptime=t+0.07;delayed.wall=1000+t+0.07
                delayed.placement.direct(delayed.frame(UInt64(n+1),t),context:context,proof:nil,
                    image:n==0 ? reference:smallShift,safety:evidence)
                delayed.placement.drainForTesting()
            }
            delayed.placement.nominate(.init(id:1,capturedAt:1.001),context:context,epoch:delayed.epoch)
            delayed.placement.drainForTesting()
            precondition(delayed.placement.scene(for:context,epoch:delayed.epoch)==nil)
            delayed.placement.nominate(.init(id:1,capturedAt:1),context:context,epoch:delayed.epoch)
            delayed.placement.drainForTesting()
            let anchor=delayed.placement.scene(for:context,epoch:delayed.epoch)
            precondition(anchor?.frameID == (count<=16 ? 1:nil) && delayed.learned.isEmpty)
            if let anchor {precondition(anchor.inspect(reference)?.rim?.maximumPixels ?? 99 < 0.01)}
        }
        h.uptime=1.05;h.wall=1001.05
        h.placement.direct(first,context:context,proof:nil,image:reference,safety:evidence)
        h.placement.drainForTesting()
        precondition(h.placement.scene(for:context,epoch:h.epoch)==nil)
        h.placement.nominate(.init(id:1,capturedAt:1.001),context:context,epoch:h.epoch)
        h.placement.drainForTesting()
        precondition(h.placement.scene(for:context,epoch:h.epoch)==nil)
        var attempts=0
        let missing=StationaryScene.Request(scene:nil,pending:{attempts+=1;return nil})
        missing.resolveForAnalysis()
        let done=h.placement.nominate(.init(id:1,capturedAt:1),context:context,epoch:h.epoch)
        let waiting=StationaryScene.Request(scene:nil,pending:{
            precondition(done.wait(timeout:.now()+1) == .success)
            attempts+=1
            return h.placement.scene(for:context,epoch:h.epoch)
        })
        precondition(waiting.scene==nil && attempts==1)
        waiting.resolveForAnalysis()
        waiting.resolveForAnalysis()
        missing.resolveForAnalysis()
        h.placement.drainForTesting()
        let fixed=h.placement.scene(for:context,epoch:h.epoch)!
        precondition(waiting.scene?.frameID==fixed.frameID && missing.scene==nil && attempts==2)
        let immutable=StationaryScene.Request(scene:fixed,pending:{preconditionFailure()})
        immutable.resolveForAnalysis()
        precondition(immutable.scene?.frameID==fixed.frameID)
        precondition(fixed.inspect(reference)?.stable==true && h.learned.isEmpty)
        precondition(fixed.inspect(smallShift)?.stable==true)
        for x in [-1.0,1.0] {
            precondition(fixed.inspect(board(dx:x))?.stable==true)
            precondition(fixed.inspect(board(dy:x))?.stable==true)
        }
        // Always against the original. A second one-pixel step cannot drift.
        precondition(fixed.inspect(board(dx:2))?.reason=="rim_movement")
        precondition(fixed.inspect(board(angle:0.006))?.reason=="rim_movement")
        precondition(fixed.inspect(board(contrast:18))?.stable==false)
        var occlusion=reference.pixels
        for row in 350..<380 {for col in 249..<272 {occlusion[row*dimension+col]=40}}
        let covered=GrayFrame(width:dimension,height:dimension,pixels:occlusion)
        precondition(fixed.inspect(covered)?.reason=="scene_change")
        precondition(h.placement.scene(for:h.context(sequence:29),epoch:h.epoch)==nil)
        precondition(h.placement.scene(for:context,epoch:h.newEpoch)==nil)
        h.placement.invalidate();h.placement.drainForTesting()
        precondition(h.placement.scene(for:context,epoch:h.epoch)==nil)
        print("PASS fixed scene requires exact nomination, allows one pixel, vetoes occlusion and accumulated motion, and never supplies occupancy")
        let adjacentPairs: [Set<RimSide>] = [[.top,.right],[.right,.bottom],
                                             [.bottom,.left],[.left,.top]]
        for hidden in adjacentPairs {
            let partial = board(hidden:hidden)
            let visible = rim.measure(partial)!
            precondition(visible.sides == 2 && visible.maximumPixels < 0.01,
                         "Expected two stationary adjacent sides with \(hidden) obscured: \(visible)")
            let partialRim = StationaryRim(reference:partial,grid:grid)!
            let moved = partialRim.measure(board(dx:1,hidden:hidden))!
            precondition(moved.sides == 2 && abs(moved.maximumPixels - 1) < 0.25)
        }
        let parallelPairs: [Set<RimSide>] = [[.top,.bottom],[.left,.right]]
        for hidden in parallelPairs {
            let parallel = board(hidden:hidden)
            precondition(rim.measure(parallel) == nil)
            precondition(StationaryRim(reference:parallel,grid:grid) == nil)
        }
        let weak = board(contrast:18)
        precondition(rim.measure(weak) == nil)
        precondition(StationaryRim(reference:weak,grid:grid) == nil)
        print("PASS fixed wooden rim measures translation and rotation below tile detection and requires adjacent edge evidence")
    }

    @MainActor static func main() async throws {
        setbuf(stdout,nil)
        try runDeterministic()
        overload()
        placementReference()
        placementOpticalReference()
        placementAudit()
        stationaryRimMovement()
        placementTransition()
        try await comparePipeline()
    }
    // Same saved image and same two production submissions in both arms.
    @MainActor static func comparePipeline() async throws {
        let dir = URL(fileURLWithPath:"PhysicalGo/Tests/Fixtures/EdgeStones")
        struct Meta: Decodable { let calibration:BoardCalibration; let threshold:Double }
        let meta = try JSONDecoder().decode(Meta.self,from:Data(contentsOf:dir.appendingPathComponent("sample.json")))
        let grid = meta.calibration
        func read(_ name:String) -> CGImage {
            let url=dir.appendingPathComponent(name)
            return CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(url as CFURL,nil)!,0,nil)!
        }
        let empty = read("empty-reference.png"),stones = read("frame.png")
        let reference = GrayFrame(image:empty)!
        let anchor = AutoGridDetector.trackingAnchor(frame:reference,calibration:grid)!
        let boundary = HandBoardBoundary(size:19,vertices:[.init(x:-0.3,y:-0.3),.init(x:18.3,y:-0.3),
                                                        .init(x:18.3,y:18.3),.init(x:-0.3,y:18.3)])!

        var referenceAnswers = [[Occupancy]]()
        for enabled in [false,true] {
            let pipeline = CameraAnalysisPipeline(handPose:{_,_ in .init(hands:[])})
            var entries = [Row]()
            let shadow: Shadow? = enabled ? Shadow(record:{ e,f,m in entries.append((e,f,m));return true }):nil
            let epoch = UUID()
            var hand = HandOutlineTracker()
            var ages = [Double]()
            var answers = [[Occupancy]]()
            let session = state()
            for id in 1...24 {
                let image = id == 24 ? stones:empty
                let stamp = ProcessInfo.processInfo.systemUptime
                let key = Shadow.Key(epoch:epoch,id:UInt64(id),capture:stamp)
            let input = CameraAnalysisPipeline.Input(target:image,calibration:grid,threshold:meta.threshold,
                reference:reference,referenceCalibration:grid,straighten:false,longAxisRows:false,
                checkStoneAspect:false,previousStoneCount:0,pendingAxis:nil,trackingAnchor:anchor,
                alignmentExpected:cells,checkAlignment:true,trackingState:EstablishedStoneTracker(),
                trackingExpected:cells,trackingContext:"paired",trackingManualPoints:[],trackingFresh:true,
                trackingTime:stamp,checkHands:true,handTracking:hand,handTimestampSource:"cameraPresentation",
                perimeter:.verified(boundary),originalCaptureUptime:stamp)

                let published = DispatchSemaphore(value:0)
                let observed = DispatchSemaphore(value:0)
                let comparison: ((GrayFrame?,Safety)->Void)? = shadow.map { monitor in
                    { pixels,verdict in
                        precondition(published.wait(timeout:.now()) == .success)
                        monitor.direct(key,state:session,image:pixels,safety:verdict,validInput:true)
                        observed.signal()
                    }
                }
                pipeline.submitPendingSafety(input,scope:"paired",current:{true},comparison:comparison,
                    publish:{_ in published.signal()})
                shadow?.dispatch(key,state:session,at:ProcessInfo.processInfo.systemUptime)
                let output:CameraAnalysisPipeline.Output = await withCheckedContinuation { continuation in
                    pipeline.submit(input,safetyScope:"paired",safetyCurrent:{true}) { value in
                        continuation.resume(returning:value)
                    }
                }
                let completed = ProcessInfo.processInfo.systemUptime
                shadow?.full(key,state:session,result:.init(raw:output.rawResult,hand:output.handObstructed,
                    alignmentOK:output.aligned != nil,delivered:true,press:false,black:17,white:42),at:completed)
                hand = output.handTracking
                precondition((enabled ? observed:published).wait(timeout:.now()+1) == .success)
                shadow?.drainForTesting()
                answers.append(output.rawResult!.signature)
                ages.append((completed-stamp)*1000)
                let delay = 0.10-(ProcessInfo.processInfo.systemUptime-stamp)
                if delay>0 {try await Task.sleep(nanoseconds:UInt64(delay*1e9))}
            }
            let deferred = entries.filter { $0.0=="prediction" && $0.1["decision"]=="defer" }
            let joined = entries.filter { $0.0=="comparison" }
            let ordered = ages.sorted()
            print("enabled",enabled,"full",answers.count,"median ms",ordered[12],"max ms",ordered.last!,
                  "predicted",deferred.count,"joined",joined.count)
            if !enabled {referenceAnswers=answers;continue}
            precondition(answers==referenceAnswers && answers.last![285] == .white && answers.last![347] == .black)
            precondition(deferred.count>0 && joined.count==24 && joined.last!.1["decision"]=="full")
            precondition(!joined.contains {$0.1["verdict"]=="contradiction"})
            precondition(deferred.allSatisfy { $0.2["age"]!<0.2 })
        }
        print("PASS observer on/off, all direct publications before observation and identical board results")
    }
}
