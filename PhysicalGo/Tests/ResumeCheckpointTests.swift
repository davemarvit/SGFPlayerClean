import Foundation

@main struct ResumeCheckpointTests {
    @MainActor static func main() async throws {
        var checks=0
        func check(_ value:Bool,_ reason:String) {checks+=1;precondition(value,reason)}
        func wait(_ busy:@MainActor ()->Bool) async throws {
            for _ in 0..<300 where busy() {try await Task.sleep(nanoseconds:10_000_000)}
            check(!busy(),"Optional worker failed to quiesce")
        }
        let root=try TestArtifacts.directory("ResumeCheckpoint-"+UUID().uuidString)
        let save=root.appendingPathComponent("current.json")
        let file=root.appendingPathComponent(AIResumeCheckpoint.filename)
        let fm=FileManager.default
        var now=33.0
        var settings=PhysicalAISettings()
        settings.size=9
        var prior=Array(repeating:"empty",count:81)
        prior[10]="black"
        let game=PhysicalAI.Snapshot(id:UUID(),settings:settings,
            moves:[.init(point:10),.init(point:40,decisionReceivedAtUnix:999)],pendingPlacement:true,
            timing:PhysicalAITiming(blackSeconds:17,whiteSeconds:95),
            verifiedPosition:.init(cells:prior,cameraContext:"grid"))
        let data=try JSONEncoder().encode(game)
        try data.write(to:save)
        func load()->PhysicalAI {
            let laser=PhysicalLaserGuidance(directory:root.appendingPathComponent("bridge"),automatic:false,
                wallTime:{1000},uptime:{now})
            return PhysicalAI(directory:root,generate:{_,_ in preconditionFailure("Recomputed decision")},
                laser:laser,uptime:{now},wallTime:{1000})
        }
        let cold=load()
        check(!cold.restoredCheckpoint && cold.preparingResume && cold.phase == .paused,"Cold fallback")
        try await wait {cold.preparingResume}
        let good=try Data(contentsOf:file)
        let record=try JSONDecoder().decode(AIResumeCheckpoint.self,from:good)
        check(try Data(contentsOf:save)==data,"Worker changed authoritative save")
        check(good.count<=AIResumeCheckpoint.limit && record.target==40 && record.decidedAt==999 &&
              record.verified==prior && record.cameraContext=="grid" && record.timing==game.timing,"Wrong identity or clocks")
        check(record.board.before==prior && record.board.after[40]=="white" && record.pending,"Physical and logical positions")
        let hit=load()
        check(hit.restoredCheckpoint && !hit.preparingResume && hit.phase == .paused && hit.boardReuses==1,"Checkpoint hit")
        check(hit.cells==cold.cells && hit.referenceCells==prior && hit.pendingPoint==40 && hit.timing==game.timing,"Hit changed state")
        hit.resume()
        check(hit.phase == .placing && hit.pendingPoint==40 && hit.boardReuses==2,"Pending decision or fast path lost")
        now+=2
        hit.pause()
        check(hit.timing.blackSeconds==19 && hit.timing.whiteSeconds==95 && hit.preparingResume,"Clock charging or Pause")
        hit.resume()
        check(!hit.preparingResume && hit.phase == .placing,"Immediate Resume waited")
        hit.pause()
        hit.laser.cameraStreamChanged()
        check(!hit.preparingResume,"Stream transition left old work running")
        try await Task.sleep(nanoseconds:450_000_000)
        check(try Data(contentsOf:file)==good,"Late publication after cancellation")
        let stale=load()
        check(!stale.restoredCheckpoint && stale.timing.blackSeconds==19 && stale.referenceCells==prior,"Clock binding")
        stale.setupPlayBlocker={"simulated setup"}
        stale.resume()
        check(!stale.preparingResume && stale.phase == .paused,"Blocked Resume failed to cancel")
        try data.write(to:save,options:.atomic)
        var json=try JSONSerialization.jsonObject(with:good) as! [String:Any]
        var board=json["board"] as! [String:Any]
        var after=record.board.after
        after[41]="black"
        board["after"]=after
        json["board"]=board
        for malformed in [Data("{".utf8),Data(repeating:32,count:65537),
                          try JSONSerialization.data(withJSONObject:json)] {
            try malformed.write(to:file,options:.atomic)
            let fallback=load()
            check(!fallback.restoredCheckpoint && fallback.cells==hit.cells && fallback.pendingPoint==40,"Malformed or forged board accepted")
            fallback.shutdown()
        }
        let other=root.appendingPathComponent("other")
        try good.write(to:other)
        try fm.removeItem(at:file)
        try fm.createSymbolicLink(at:file,withDestinationURL:other)
        let linked=load()
        check(!linked.restoredCheckpoint && linked.phase == .paused,"Followed link")
        linked.shutdown()
        try fm.removeItem(at:file)
        try good.write(to:file)
        var invalid=game
        invalid.moves[1] = .init(point:10)
        try JSONEncoder().encode(invalid).write(to:save)
        check(load().phase == .failed,"Optional record bypassed legal replay")
        var fault=game
        fault.guidanceInterruption="interrupted"
        try JSONEncoder().encode(fault).write(to:save)
        let blocked=load()
        blocked.resume()
        check(blocked.phase == .paused && !blocked.restoredCheckpoint && !blocked.preparingResume,"Fault bypass")
        var undo=game
        undo.takeBackNeedsBoardCheck=true
        try JSONEncoder().encode(undo).write(to:save)
        let taken=load()
        taken.resume()
        check(taken.phase == .paused && !taken.preparingResume,"Missing physical reconciliation")
        var capture=game
        capture.settings.humanBlack=false
        capture.moves=[.init(point:9),.init(point:0),.init(point:1,decisionReceivedAtUnix:999)]
        capture.verifiedPosition=nil
        capture.captureIndication = .init(moveNumber:3,acceptedAtUnix:999)
        try JSONEncoder().encode(capture).write(to:save)
        let cap=load()
        try await wait {cap.preparingResume}
        let recovered=load()
        check(recovered.restoredCheckpoint && recovered.lastCapturePoints==[0] && recovered.referenceCells[0]=="white" &&
              recovered.cells[0]=="empty" && recovered.referenceCells[1]=="empty" && recovered.cells[1]=="black","Capture recovery")
        let metadata=hit.laser.frames.frame(capturedAt:now,timestamp:nil,now:now,wall:1000)
        let gray=GrayFrame(width:256,height:256,pixels:(0..<65536).map{UInt8(truncatingIfNeeded:$0)})
        let cal=BoardCalibration(size:9,corners:[.init(x:0.1,y:0.1),.init(x:0.9,y:0.1),.init(x:0.9,y:0.9),.init(x:0.1,y:0.9)])!
        let image=PhysicalAI.AppearanceFrame(frame:gray,calibration:cal,metadata:metadata)
        let samples=AIResumeSamples.prepare(image,cancelled:{false})!
        check(samples.patches.compactMap{$0}.count==81,"Missing samples")
        for point in 0..<81 {
            check(samples.patch(image,point)==HistoryAppearancePatch.sample(image.frame,cal,point),"Prior patch changed")
        }
        let newImage=PhysicalAI.AppearanceFrame(frame:gray,calibration:cal,metadata:metadata)
        check(samples.patch(newImage,40)==nil,"Different pixel identity")
        let shifted=BoardCalibration(size:9,corners:cal.corners.map{.init(x:$0.x+0.02,y:$0.y)})!
        let mismatch=AIResumeSamples(identity:samples.identity,calibration:shifted,patches:samples.patches)
        check(mismatch.patch(image,40)==nil,"Different calibration")
        var steps=0
        check(AIResumeSamples.prepare(image,cancelled:{steps+=1;return steps==4})==nil && steps==4,"Partial samples escaped")
        let worker=AIResumePreparation()
        var receipts=0
        func run(_ valid:@escaping @MainActor ()->Bool) {
            worker.schedule(directory:root,data:data,saved:game,board:record.board,image:image,delay:0,
                valid:valid,receive:{ result in
                    check(result?.patches==samples.patches,"Wrong prepared samples")
                    receipts+=1
                })
        }
        run({true})
        try await wait {worker.running}
        check(receipts==0,"Saved game replaced before publication")
        try data.write(to:save)
        run({false})
        try await wait {worker.running}
        check(receipts==0,"Stale context")
        run({worker.cancel();return true})
        try await wait {worker.running}
        check(receipts==0 && worker.published==0,"Cancellation at publication")
        run({true})
        try await wait {worker.running}
        check(worker.published==1 && receipts==1,"Valid publication failed")
        try fm.removeItem(at:file)
        try fm.createDirectory(at:file,withIntermediateDirectories:false)
        run({true})
        try await wait {worker.running}
        check(receipts==1 && worker.failures==1,"Disk failure reported success")
        check(try Data(contentsOf:save)==data && Data(contentsOf:other)==good,"Storage failure changed game or link target")
        print("Resume checkpoint passed",checks,"checks")
    }
}
