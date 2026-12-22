import Foundation

/// File exchange and full AI placement analysis on disposable directories.
/// Only the input save is read. No device, camera, app launch or engine.
@main struct SupervisedN11Tests {
    typealias C = PhysicalGuidanceContract
    @MainActor static func main() throws {
        let root=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:root)}
        let input:Data
        if let source=ProcessInfo.processInfo.environment["N11_TEST_SNAPSHOT"] {
            input=try Data(contentsOf:URL(fileURLWithPath:source))
        } else {
            var settings=PhysicalAISettings()
            settings.humanBlack=false
            var game=PhysicalAI.Snapshot(id:UUID(),settings:settings)
            var cells=[String](repeating:"empty",count:361)
            for (black,white) in zip(0..<88,(273...360).filter { $0 != 276 } + [276]) {
                game.moves.append(.init(point:black))
                game.moves.append(.init(point:white))
                cells[black]="black"
                cells[white]="white"
            }
            game.verifiedPosition = .init(cells:cells,cameraContext:"fixture")
            game.pendingPlacement=true
            game.moves.append(.init(point:238,decisionReceivedAtUnix:1797761488))
            input=try JSONEncoder().encode(game)
        }
        let saved=try JSONDecoder().decode(PhysicalAI.Snapshot.self,from:input)
        let context=saved.verifiedPosition!.cameraContext
        let sgf=Data(PhysicalAI.sgf(saved).utf8)
        // Replay original camera readings with simulated transport clocks.
        // These views are never current camera authorization.
        var replay=[String:PhysicalLaserFrameBroker.BoardAnalysis]()
        for path in ProcessInfo.processInfo.environment["N11_REPLAY_VIEWS"]?.split(separator:":") ?? [] {
            let view=try JSONDecoder().decode(PhysicalLaserFrameBroker.Manifest.self,
                from:Data(contentsOf:URL(fileURLWithPath:String(path))))
            precondition(view.cameraContext==context && view.handObstructed==false && view.alignmentValid)
            let analysis=view.boardAnalysis!
            precondition(analysis.frame==view.frame && analysis.readings.count==361)
            replay["recorded-\(view.frame.frameID)"]=analysis
        }
        let cases=["overwrittenOverlap","overwrittenGap","overwrittenExpired","renewedWindow","expiredCache","foreignWindow","lateWindow","armingDark","pointDark","armingHand","armingFrozen","armingTimeout","armingSetupLoss","initialDark","blockedSetup","darkTimeout","darkFreeze","blockAfterVacancy","normal","stop","hand","wall","uptime","occupied","stream","timeout","fault","shutdown","freeze",
                   "unbounded","expired","earlyStop","changed","clockRollback","lateAck","beforePoint"] + replay.keys.sorted()
        for test in cases {
            let directory=root.appendingPathComponent(test)
            try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
            let save=directory.appendingPathComponent("current.json")
            let export=directory.appendingPathComponent(saved.id.uuidString+".sgf")
            try input.write(to:save)
            try sgf.write(to:export)
            var now=100.0, wall=1797899900.0, id:UInt64=100
            var camera=true
            let laser=PhysicalLaserGuidance(directory:directory.appendingPathComponent("bridge"),
                automatic:false,wallTime:{wall},uptime:{now})
            let game=PhysicalAI(directory:directory,generate:{_,_ in fatalError("Engine invoked")},
                laser:laser,uptime:{now},wallTime:{wall})
            game.n11CameraReady={camera}
            let clocks=game.timing
            func req()->C.Request {
                try! JSONDecoder().decode(C.Request.self,from:Data(contentsOf:laser.directory.appendingPathComponent("request.json")))
            }
            func driver(_ state:String="off",revision:Int?=nil,apply:Bool=true) throws {
                let r=req(), held=state=="holding", off=state=="off", lit=state=="adequate" || state=="approaching"
                let mark=C.EvidenceAfter(streamEpoch:laser.frames.streamEpoch,frameID:1,timestampSource:"cameraPresentation")
                var d=C.DriverStatus(schemaVersion:r.schemaVersion,producer:laser.producer,sequence:revision ?? r.sequence,
                    updatedAtUnix:wall,mode:"hardware",state:state,laserOn:lit,offSinceUnix:off ? wall-1:nil,
                    detail:"offline fixture",evidenceAfter:off ? mark:nil,setupId:"setup",
                    reasonCode:state=="fault" ? "controller_fault":nil,requiresNewRevision:state=="fault",
                    illuminationConfirmed:lit,capabilities:lit ? ["darkMotorStandbyV1","lightExpiryV1"]:["darkMotorStandbyV1"],
                    playSession:r.playSession,cameraContext:r.cameraContext,streamEpoch:r.streamEpoch,
                    motorsHeld:held ? true:off ? false:nil,motorBusPowered:!off,
                    beamOffSinceUnix:held ? wall-1:nil,darkEvidenceAfter:held ? mark:nil,
                    thermal:.init(policy:"warm_hold",sampleSequence:1,receivedAtUnix:wall,sampleAgeUpperMs:0,
                        baseC:23,tiltC:24,unavailableReason:off ? "power_off":nil,
                        controllerSession:"ABCDEF01",controllerGeneration:1,controllerEpoch:3))
                if lit {
                    d.lightWindow = .init(publishedAtUptime:now,expiresAtUptime:now+0.15,expiresAtUnix:wall+0.15)
                    d.opticalEvidence = .init(policy:"captured_optical_result_v1",producer:laser.producer,
                        requestSequence:r.sequence,target:r.target!,cameraContext:context,streamEpoch:laser.frames.streamEpoch,
                        frameID:id,capturedAtUptime:now,arrivedAtUptime:now,capturedAtUnix:wall,
                        publishedAtUnix:wall,expiresAtUptime:now+1,expiresAtUnix:wall+1,
                        controllerSession:"ABCDEF01",controllerGeneration:1)
                }
                if state=="approaching" {
                    d.opticalEvidence=nil
                    d.lightWindow = .init(publishedAtUptime:now,expiresAtUptime:now+0.06,expiresAtUnix:wall+0.06)
                }
                if lit && test=="unbounded" {d.capabilities=["darkMotorStandbyV1"];d.lightWindow=nil}
                if lit && test=="expired" {d.lightWindow=nil}
                try JSONEncoder().encode(d).write(to:laser.directory.appendingPathComponent("status.json"),options:.atomic)
                if apply {laser.tick()}
            }
            func exposure(hand:Bool=false) {
                id+=1;now+=0.125;wall+=0.125
                // Issue actual broker frames so admission and OFF both
                // revoke publication and rotate stream epochs as in the app.
                let frame=laser.frames.frame(capturedAt:now,timestamp:.init(capturedAt:now,arrivedAt:now,
                    source:"cameraPresentation",presentationSeconds:now,capturedAtUnix:wall),now:now,wall:wall)
                id=frame.frameID
                laser.observeCameraFrame(frame,hand:hand,valid:true,now:now,context:context)
            }
            func board(occupied:Bool=false) {
                var cells=game.referenceCells
                if occupied {cells[238]="black"}
                if test=="changed" {cells[0]=cells[0]=="empty" ? "white":"empty"}
                var observation=BoardObservation(readings:cells.enumerated().map {
                    .init(row:$0.offset/19,col:$0.offset%19,occupancy:Occupancy(rawValue:$0.element)!,confidence:1,delta:0)
                },size:19)
                if let a=replay[test] {
                    observation=BoardObservation(readings:a.readings,size:19,footprints:a.footprints,placementFits:a.placementFits)
                }
                observation.capturedAt=now;observation.handObstructed=false
                game.consume(observation,now:now)
            }
            func check(_ pass:Bool,_ message:String) {
                if !pass {fatalError("\(test) \(message) | \(game.status) | \(laser.message) | \(laser.n11Result ?? "-") | \(req().action) \(req().reason)")}
            }
            precondition(game.offersN11 && clocks.anchor==nil && !game.startN11())
            laser.setStandbyEnabled(true);laser.setEnabled(true);exposure()
            check(!game.startN11(),"no driver")
            try driver()
            camera=false;check(!game.startN11(),"no recognition shadow or frozen");camera=true
            try Data("wrong save".utf8).write(to:save)
            check(!game.startN11(),"changed disk snapshot")
            try input.write(to:save)
            let initialEpoch=laser.frames.streamEpoch
            check(game.startN11(),"start")
            check(laser.frames.streamEpoch != initialEpoch,"old camera authority retired")
            check(game.testingN11 && !game.canTakeBack && !game.startN11(),"one test only")
            game.finish();game.resume();game.setFastTestMode(false)
            check(game.timing==clocks && game.testingN11,"game mutations blocked")
            try driver()
            exposure();exposure()
            try driver()
            check(req().action=="off","no vacancy yet")
            if ["initialDark","darkTimeout","darkFreeze","blockedSetup"].contains(test) {
                if test != "blockedSetup" {game.interruptObservation(reason:"camera_waiting_for_dark_evidence")}
                game.setupPlayBlocker={"Waiting for a fresh alignment"}
                game.pollN11()
                if test != "blockedSetup" {
                    board()
                    check(req().action=="off" && laser.waitingForInitialN11View,"blocked observation remains OFF")
                    if test=="darkFreeze" {camera=false;game.pollN11()}
                    else if test=="darkTimeout" {now+=30;wall+=30;laser.tick()}
                    else {
                        game.setupPlayBlocker={nil}
                        exposure();try driver()
                        check(req().action=="off","fresh camera alone cannot substitute for vacancy")
                        board()
                    }
                }
            }
            else if test=="earlyStop" {game.stopN11()}
            else if test=="beforePoint" {now+=30;wall+=30;laser.tick()}
            else {board(occupied:test=="occupied")}
            if test=="blockAfterVacancy" {
                game.interruptObservation(reason:"camera_waiting_for_dark_evidence")
                game.setupPlayBlocker={"Blocked after vacancy"}
                game.pollN11()
            }
            if test.hasPrefix("arming") {
                check(req().action=="standby","matched vacancy starts dark standby")
                let seq=req().sequence
                game.setupPlayBlocker={"Missing dark view"}
                game.n11SetupContinuity={test != "armingSetupLoss"}
                game.interruptObservation(reason:"camera_waiting_for_dark_evidence")
                game.pollN11()
                if test != "armingSetupLoss" {
                    check(req().action=="standby" && req().sequence==seq,"wait through arming")
                    switch test {
                    case "armingHand":exposure(hand:true)
                    case "armingFrozen":camera=false;game.pollN11()
                    case "armingTimeout":now+=30;wall+=30;laser.tick()
                    default:
                        try driver("holding");exposure();try driver("holding");board()
                        check(req().action=="standby","no point without a new eligible dark read")
                        game.setupPlayBlocker={nil}
                    }
                }
            }
            if !["armingHand","armingFrozen","armingTimeout","armingSetupLoss","blockedSetup","darkTimeout","darkFreeze","blockAfterVacancy","occupied","earlyStop","changed","beforePoint"].contains(test) {
                check(req().action=="standby","dark acquisition")
                try driver("holding");exposure();try driver("holding");board()
                let r=req()
                check(r.action=="point" && r.schemaVersion==2 && r.target?.row==12 && r.target?.col==10 &&
                    r.target?.session==saved.id && r.target?.decisionReceivedAtUnix==saved.moves.last?.decisionReceivedAtUnix,
                    "earned monitored N11 cue")
                switch test {
                case "overwrittenOverlap","overwrittenGap","overwrittenExpired":
                    // Window A lasts 60 ms. B is visible on a queued event at
                    // 52 ms. C replaces B after A expires but before B expires.
                    try driver("approaching")
                    now+=0.04;wall+=0.04
                    if test != "overwrittenGap" {try driver("approaching",apply:false)}
                    now+=0.012;wall+=0.012
                    laser.resetHandRecoveryEvidence()
                    check(laser.observingN11,"first window remains current")
                    now+=0.013;wall+=0.013
                    if test != "overwrittenExpired" {try driver("approaching",apply:false)}
                    else {now+=0.04;wall+=0.04}
                    laser.resetHandRecoveryEvidence()
                    if test=="overwrittenOverlap" {
                        check(laser.observingN11 && req().action=="point","observed intermediate renewal before replacement")
                        try driver("adequate")
                        check(laser.n11Result=="Driver reported optical confirmation","optics required")
                    } else {check(laser.n11Result=="Missing current light deadline","gap or expiry")}
                case "renewedWindow","expiredCache","foreignWindow","lateWindow":
                    try driver("approaching")
                    let step=test=="lateWindow" ? 0.065:0.04
                    now+=step;wall+=step
                    if test != "expiredCache" {
                        try driver("approaching",revision:test=="foreignWindow" ? r.sequence+1:nil,apply:false)
                    }
                    now+=0.03;wall+=0.03
                    laser.resetHandRecoveryEvidence()
                    if test=="renewedWindow" {
                        check(laser.observingN11 && req().action=="point","new overlapping deadline on queued event")
                        try driver("adequate")
                        check(laser.n11Result=="Driver reported optical confirmation","current optical receipt")
                    } else {check(laser.n11Result=="Missing current light deadline","no qualifying renewal")}
                case "pointDark":
                    game.setupPlayBlocker={"Missing dark view"}
                    game.n11SetupContinuity={true}
                    game.interruptObservation(reason:"camera_waiting_for_dark_evidence")
                    game.pollN11()
                    check(req().action=="point" && req().sequence==r.sequence,"point while waiting for optics")
                    try driver("adequate")
                    check(laser.n11Result=="Driver reported optical confirmation","optics still terminate")
                case "normal","initialDark","armingDark":try driver("adequate");check(laser.n11Result=="Driver reported optical confirmation","optical receipt")
                case "unbounded","expired":
                    try driver("adequate")
                    check(laser.n11Result=="Missing current light deadline","reject missing window")
                case "hand":exposure(hand:true)
                case "clockRollback":wall-=1;laser.tick()
                case "lateAck":game.stopN11();try driver("holding",revision:r.sequence)
                case "stop":game.pause()
                case "stream":laser.cameraStreamChanged()
                case "shutdown":game.shutdown()
                case "wall":wall+=0.25;laser.tick()
                case "uptime":now+=0.25;laser.tick()
                case "freeze":camera=false;game.pollN11()
                case "fault":try driver("fault")
                case "timeout":now+=30;wall+=30;laser.tick()
                default:
                    precondition(replay[test] != nil)
                    try driver("adequate")
                    check(laser.n11Result=="Driver reported optical confirmation","simulated cue after recorded observation")
                }
            }
            game.pollN11()
            check(req().action=="off" && laser.target==nil && laser.playSession==nil && !laser.observingN11,"targetless OFF")
            check(game.phase == .paused && game.testingN11,"await hardware OFF")
            try driver(revision:req().sequence-1);game.pollN11()
            check(game.testingN11,"predecessor OFF rejected")
            try driver();game.pollN11()
            check(!game.testingN11,"matched OFF acknowledged")
            if test=="fault" {check(laser.gameFaultNeedsRecheck,"fault remains latched")}
            exposure();laser.tick()
            check(req().action=="off" && !laser.observingN11,"no return")
            check(game.phase == .paused && game.timing==clocks && game.pendingPoint==238,"frozen game")
            let final=try Data(contentsOf:save),finalSGF=try Data(contentsOf:export)
            check(input==final && sgf==finalSGF,"save and SGF unchanged")
            print("Passed",test)
        }
    }
}
