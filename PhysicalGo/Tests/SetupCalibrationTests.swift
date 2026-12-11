import AppKit
import CryptoKit

/// Synthetic frames and temporary settings, saves, IPC and measurement evidence.
@main struct SetupCalibrationTests {
    @MainActor static func main() throws {
        setbuf(stdout,nil)
        let root=FileManager.default.temporaryDirectory.appendingPathComponent("setup-calibration-test-"+UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer {try? FileManager.default.removeItem(at:root)}
        var checks=0, failures=0
        func check(_ value:Bool,_ message:String) {
            checks+=1
            if !value {failures+=1;print("FAIL "+message)}
        }
        func settle(_ time:Double=0.28) {RunLoop.main.run(until:Date().addingTimeInterval(time))}
        let board=BoardCalibration(size:9,corners:[
            .init(x:0.16,y:0.16),.init(x:0.84,y:0.16),.init(x:0.84,y:0.84),.init(x:0.16,y:0.84)
        ])!
        let wood=[(-0.7,-0.7),(8.7,-0.7),(8.7,8.7),(-0.7,8.7)].map {board.point(col:$0.0,row:$0.1)}
        let played=[11,15,31,65,66,50]
        let empty=image(board,stones:[]), occupied=image(board,stones:played)
        let refreshedEmpty=image(board,stones:[],woodRed:0.84)
        let handFrame=image(board,stones:[],woodRed:0.83)
        let timing=PhysicalAITiming(blackSeconds:123,whiteSeconds:45)
        let testSnapshot=PhysicalAI.Snapshot(id:UUID(),settings:{
            var s=PhysicalAISettings();s.size=9;return s
        }(),moves:played.map {.init(point:$0)},timing:timing)

        func build(_ folder:URL,automaticGridDetection:Bool=false,boardSize:Int=9) throws -> ExperimentModel {
            let aiDirectory=folder.appendingPathComponent("AI")
            let laser=PhysicalLaserGuidance(directory:folder.appendingPathComponent("Bridge"),automatic:false)
            let ai=PhysicalAI(directory:aiDirectory,generate:{_,_ in
                preconditionFailure("Calibration reset must not start the engine")
            },laser:laser)
            let key="PhysicalGo.SetupTests."+folder.lastPathComponent+"."+root.lastPathComponent
            let settings=UserDefaults(suiteName:key)!
            settings.removePersistentDomain(forName:key)
            settings.set("ai",forKey:"PhysicalGo.playMode")
            settings.set("fixture-camera",forKey:"PhysicalGo.lastCameraID")
            settings.set(true,forKey:WoodenBoardPerimeter.requiredSettingKey)
            let model=ExperimentModel(discoverCameras:false,automaticGridDetection:automaticGridDetection,restoreViewSettings:true,
                referenceArchive:ReferenceArchive(url:folder.appendingPathComponent("EmptyBoardReference.plist")),
                recordingStorage:folder.appendingPathComponent("Local"),settings:settings,
                diagnosticRoot:folder.appendingPathComponent("Diagnostics"),moveEvidenceRoot:folder.appendingPathComponent("Moves"),
                stoneSetLibraryURL:folder.appendingPathComponent("Stone Sets.json"),ai:ai,
                onlineBoard:PhysicalOnlineBoard(directory:folder.appendingPathComponent("Online"),announceOpponent:{},announceCorrection:{}),
                woodenBoardPerimeterURL:folder.appendingPathComponent("wooden-board-perimeter.json"),
                stoneCalibrationArchiveRoot:folder.appendingPathComponent("Stone Calibration"),
                occupiedReferenceRoot:folder.appendingPathComponent("Occupied References"),
                cameraAnalysis:CameraAnalysisPipeline(handPose:{image,_ in
                    let hand=(0..<8).map {HandMotionPose.Point(id:String($0),x:4,y:4,confidence:1)}
                    return .init(hands:image === handFrame ? [hand]:[],reliable:true)
                }),
                boardOutlineEvidenceRoot:folder.appendingPathComponent("Measurements"))
            model.recoverySpeechEnabled=false;model.soundMode = .off;model.cameraID="fixture-camera"
            model.size=boardSize;model.straightenBoard=false
            return model
        }

        func seeded(_ name:String) throws -> (ExperimentModel,URL,URL,Data) {
            let folder=root.appendingPathComponent(name)
            try FileManager.default.createDirectory(at:folder.appendingPathComponent("AI"),withIntermediateDirectories:true)
            let current=folder.appendingPathComponent("AI/current.json")
            let original=try JSONEncoder().encode(testSnapshot)
            try original.write(to:current)
            let legacy=ReferenceArchive(url:folder.appendingPathComponent("EmptyBoardReference.plist"))
            try legacy.save(image:empty,referenceCalibration:board,calibration:board,cameraID:"fixture-camera",cameraName:"Fixture")
            let boundary=HandBoardBoundary(size:9,vertices:[(-0.7,-0.7),(8.7,-0.7),(8.7,8.7),(-0.7,8.7)].map {
                .init(x:$0.0,y:$0.1)
            })!
            let profile=WoodenBoardPerimeter(schemaVersion:1,cameraID:"fixture-camera",
                referenceCalibrationSHA256:WoodenBoardPerimeter.calibrationSHA256(board)!,referenceImageSHA256:String(repeating:"0",count:64),
                imageWidth:empty.width,imageHeight:empty.height,boundary:boundary)
            try profile.save(to:folder.appendingPathComponent("wooden-board-perimeter.json"))
            return (try build(folder),folder,current,original)
        }

        func feed(_ model:ExperimentModel,_ frame:CGImage,stamp suppliedStamp:Double?=nil,source:String="cameraPresentation") {
            let stamp=suppliedStamp ?? ProcessInfo.processInfo.systemUptime
            model.receiveCameraFrame(frame,capturedAt:stamp,
                frameTimestamp:.init(capturedAt:stamp,arrivedAt:stamp,source:source,presentationSeconds:stamp))
            settle()
        }
        func wait(_ model:ExperimentModel,_ frame:CGImage,limit:Int=42,_ condition:()->Bool) -> Bool {
            for _ in 0..<limit {
                if condition() {return true}
                feed(model,frame)
            }
            return condition()
        }
        func setPrintedCorners(_ model:ExperimentModel,_ frame:CGImage) {
            model.handleCameraStatus("Synthetic camera",state:.live)
            feed(model,frame)
            for point in model.orientation.displayedCorners(board.corners) {model.addCorner(point)}
        }
        func selectWood(_ model:ExperimentModel) {
            for point in model.orientation.displayedCorners(wood) {model.addBoardOutlineCorner(point)}
        }
        func setupURL(_ folder:URL)->URL {folder.appendingPathComponent("Calibration Setup.json")}

        let (continuing,continueFolder,current,original)=try seeded("continue")
        let oldReferenceURL=continueFolder.appendingPathComponent("EmptyBoardReference.plist")
        let oldReference=try Data(contentsOf:oldReferenceURL)
        let oldProfileURL=continueFolder.appendingPathComponent("wooden-board-perimeter.json")
        let oldProfile=try Data(contentsOf:oldProfileURL)
        let initialEpoch=continuing.ai.laser.frames.streamEpoch
        check(continuing.calibrationSetupBlocker(.continueGame)==nil,"Paused game did not offer recalibration")
        check(try Data(contentsOf:current)==original && continuing.ai.laser.frames.streamEpoch==initialEpoch &&
              !FileManager.default.fileExists(atPath:setupURL(continueFolder).path),"Examining/canceling the choice changed authority")

        continuing.ai.resume()
        check(!continuing.applyCalibrationSetup(.continueGame),"Reset accepted an active game")
        continuing.ai.pause()
        continuing.ai.laser.setEnabled(true)
        check(!continuing.applyCalibrationSetup(.continueGame),"Reset accepted an enabled laser bridge")
        continuing.ai.laser.setEnabled(false)
        let requestURL=continuing.ai.laser.directory.appendingPathComponent("request.json")
        let beforeRequest=try? Data(contentsOf:requestURL)
        let beforeReset=try Data(contentsOf:current)
        check(continuing.applyCalibrationSetup(.continueGame),"Paused occupied reset failed")
        check(try Data(contentsOf:current)==beforeReset && continuing.ai.timing==timing,"Reset rewrote current game or clocks")
        check(continuing.calibration==nil && !continuing.hasReference && continuing.recoveryExpected.isEmpty,"Old calibration/reference/stone landmarks survived")
        check(continuing.ai.laser.frames.streamEpoch != initialEpoch && !continuing.ai.laser.enabled,"Reset retained broker or connected laser")
        let reset=try SetupCalibration.read(at:setupURL(continueFolder))!
        let resetDirectory=reset.directory(nextTo:setupURL(continueFolder))
        check(try Data(contentsOf:oldReferenceURL)==oldReference && Data(contentsOf:oldProfileURL)==oldProfile,"Reset overwrote historical setup")
        check(try build(continueFolder).calibration==nil,"A relaunched reset reloaded old reference")
        setPrintedCorners(continuing,occupied)
        check(wait(continuing,occupied,{continuing.canMeasureBoardOutline}),"Occupied camera never qualified enough to measure the outline")
        check(!continuing.hasReference && continuing.setupPlayBlocker != nil,"Occupied board became an empty reference or bypassed required outline")
        continuing.rotateView()
        continuing.beginBoardOutline()
        let outline=continuing.boardOutline!
        let rotated=BoardOrientation(outline.displayedTurns)
        let canvas=CameraCanvas(model:continuing)
        let portraitPreview=CGRect(x:25,y:12,width:213,height:280)
        let orderedWood=rotated.displayedCorners(wood)
        func clickCorner(_ source:ImagePoint) {
            let displayed=rotated.display(source)
            canvas.selectCorner(at:CGPoint(x:portraitPreview.minX+displayed.x*portraitPreview.width,
                y:portraitPreview.minY+displayed.y*portraitPreview.height),imageRect:portraitPreview,rectification:nil)
        }

        for _ in 0..<4 {clickCorner(orderedWood[0])}
        check(continuing.boardOutline?.points.count==4 && continuing.boardOutline?.nextCornerName==nil &&
              !continuing.canSaveBoardOutline,"Four overlapping canvas marks did not show as a complete invalid outline")
        let oldGrid=continuing.calibration,oldEpoch=continuing.ai.laser.frames.streamEpoch
        continuing.resetBoardOutlineCorners()
        let cleared=continuing.boardOutline!
        check(cleared.points.isEmpty && cleared.nextCornerName=="Top-left" && !continuing.canSaveBoardOutline,
              "Reset marks did not return selection to the top-left wood corner")
        check(cleared.image === outline.image && cleared.grid==outline.grid && cleared.frameCalibration==outline.frameCalibration &&
              cleared.revision==outline.revision && cleared.capturedAt==outline.capturedAt &&
              cleared.timestamp?.capturedAt==outline.timestamp?.capturedAt && cleared.displayedTurns==outline.displayedTurns &&
              continuing.calibration==oldGrid && continuing.ai.laser.frames.streamEpoch==oldEpoch,
              "Reset marks changed the frozen frame, grid, orientation, capture metadata or authority")
        clickCorner(orderedWood[0])
        let picked=continuing.boardOutline?.points.first
        check(continuing.boardOutline?.points.count==1 && continuing.boardOutline?.nextCornerName=="Top-right" &&
              picked.map{hypot($0.x-orderedWood[0].x,$0.y-orderedWood[0].y)<1e-9}==true,
              "First canvas click after reset did not visibly advance the rotated draft")
        for corner in orderedWood.dropFirst() {clickCorner(corner)}
        settle(1.15)
        check(continuing.canSaveBoardOutline,"Draft expired during ordinary selection time")
        check(continuing.saveBoardOutline(),"Reviewed camera outline could not be saved")
        check(continuing.setupPlayBlocker != nil,"Outline save reused a pre-save clear-hand verdict")
        check(wait(continuing,occupied,limit:20,{continuing.setupPlayBlocker==nil}),"Fresh hand-clear and grid qualification never arrived")
        check(try Data(contentsOf:current)==beforeReset && continuing.ai.phase == .paused,"Camera setup changed or resumed the paused game")
        let profile=try JSONDecoder().decode(WoodenBoardPerimeter.self,
            from:Data(contentsOf:resetDirectory.appendingPathComponent("wooden-board-perimeter.json")))
        let evidenceRoot=continueFolder.appendingPathComponent("Measurements").appendingPathComponent(reset.id.uuidString)
        let evidence=try FileManager.default.contentsOfDirectory(at:evidenceRoot,includingPropertiesForKeys:nil).first!
        let png=try Data(contentsOf:evidence.appendingPathComponent("camera.png"))
        check(profile.setupGeneration==reset.id &&
              profile.referenceImageSHA256==SHA256.hash(data:png).map{String(format:"%02x",$0)}.joined(),"Saved outline lacks exact setup and PNG binding")

        let restarted=try build(continueFolder,automaticGridDetection:true)
        restarted.prepareCameraStart()
        check(restarted.calibration==nil && restarted.setupPlayBlocker != nil,
              "Restart treated the retained occupied grid as current evidence")
        restarted.handleCameraStatus("Fresh synthetic camera stream",state:.live)
        check(wait(restarted,occupied,limit:40,{restarted.setupPlayBlocker==nil}),
              "Restart could not acquire a fresh occupied grid and hand baseline")
        check(!restarted.hasReference && restarted.ai.phase == .paused && restarted.calibration != nil,
              "Restart treated the occupied board as empty or resumed the game")

        // Reuse the same camera setup after the game position changes to two
        // stones. A restart must also find printed lines below the landmark quota.
        let (_,fewFolder,fewCurrent,_)=try seeded("few-stone-restart")
        var fewSnapshot=testSnapshot
        fewSnapshot.moves=Array(fewSnapshot.moves.prefix(2))
        try JSONEncoder().encode(fewSnapshot).write(to:fewCurrent,options:.atomic)
        try SetupCalibration.save(reset,at:setupURL(fewFolder))
        let fewDirectory=reset.directory(nextTo:setupURL(fewFolder))
        try FileManager.default.createDirectory(at:fewDirectory.deletingLastPathComponent(),withIntermediateDirectories:true)
        try FileManager.default.copyItem(at:resetDirectory,to:fewDirectory)
        let few=try build(fewFolder,automaticGridDetection:true)
        few.prepareCameraStart()
        few.handleCameraStatus("Fresh synthetic camera stream",state:.live)
        check(wait(few,image(board,stones:Array(played.prefix(2))),limit:40,{few.setupPlayBlocker==nil})
              && !few.hasReference && few.ai.phase == .paused,
              "Restart could not qualify an occupied board below the landmark quota")

        let legacyContext=SetupCalibration.cameraContext(cameraID:"fixture-camera",calibration:board,setup:nil)
        let newContext=SetupCalibration.cameraContext(cameraID:"fixture-camera",calibration:board,setup:reset)
        check(newContext==legacyContext+"."+reset.id.uuidString.lowercased(),"Context changed the legacy grid representation")
        check(continuing.applyCalibrationSetup(.continueGame),"Second reset failed")
        let second=try SetupCalibration.read(at:setupURL(continueFolder))!
        check(second.id != reset.id && !continuing.hasReference && continuing.needsBoardOutline,"Repeat reset retained old qualification")
        check(try Data(contentsOf:current)==beforeReset && FileManager.default.fileExists(atPath:evidence.path),"Repeat reset discarded evidence or game")

        let (same,sameFolder,_,_)=try seeded("same")
        let retainedGrid=same.calibration
        let retainedReference=try Data(contentsOf:sameFolder.appendingPathComponent("EmptyBoardReference.plist"))
        check(same.applyCalibrationSetup(.newGameSameSetup) && same.ai.phase == .finished,"Same-setup rollover failed to end current game")
        check(try same.calibration==retainedGrid && same.hasReference &&
              Data(contentsOf:sameFolder.appendingPathComponent("EmptyBoardReference.plist"))==retainedReference &&
              !FileManager.default.fileExists(atPath:setupURL(sameFolder).path),"Same-setup rollover reset camera authority")
        let archived=try JSONDecoder().decode(PhysicalAI.Snapshot.self,
            from:Data(contentsOf:sameFolder.appendingPathComponent("AI/"+testSnapshot.id.uuidString+".json")))
        check(archived.ended && archived.timing==timing && archived.moves.map(\.point)==testSnapshot.moves.map(\.point),"Archived game lost history or clocks")

        check(!same.ai.start(),"A new game started before fresh empty-reference capture")
        same.ai.laser.setEnabled(true)
        check(!same.ai.laser.enabled,"Laser connected while same-setup reference refresh was pending")
        same.prepareCameraStart()
        same.handleCameraStatus("Synthetic same-setup camera",state:.live)
        for _ in 0..<7 {feed(same,occupied)}
        check(!same.automaticReference && same.setupPlayBlocker != nil,
              "Same-setup refresh accepted occupied frames")
        for _ in 0..<7 {feed(same,handFrame)}
        check(!same.automaticReference && same.setupPlayBlocker != nil,
              "Same-setup refresh accepted frames with a hand over the board")
        check(wait(same,refreshedEmpty,{same.automaticReference && same.referenceImage === refreshedEmpty}),
              "Same-setup rollover did not recapture a verified empty reference")
        let refreshedArchive=ReferenceArchive(url:sameFolder.appendingPathComponent("EmptyBoardReference.plist"))
        let refreshedReference=try refreshedArchive.load()!
        check(refreshedReference.bindingCalibration==board && refreshedReference.referenceCalibration==same.referenceCalibration &&
              SetupCalibration.cameraContext(cameraID:"fixture-camera",calibration:refreshedReference.bindingCalibration!,setup:nil)==legacyContext,
              "Recapture changed the existing laser/perimeter binding or lost the actual reference calibration")
        let reopenedSame=try build(sameFolder)
        check(reopenedSame.hasReference && reopenedSame.referenceCalibration==refreshedReference.referenceCalibration,
              "Relaunch lost the same-setup refreshed reference")

        let (fresh,freshFolder,_,_)=try seeded("fresh")
        check(fresh.applyCalibrationSetup(.newGameNewSetup) && fresh.ai.phase == .finished,"New-setup rollover did not archive the prior game")
        setPrintedCorners(fresh,empty)
        check(wait(fresh,empty,{fresh.canMeasureBoardOutline}) && !fresh.hasReference,
              "New setup captured a reference before its outline could verify hand clearance")
        let unfinishedGeneration=try SetupCalibration.read(at:setupURL(freshFolder))!
        let unfinishedGrid=unfinishedGeneration.directory(nextTo:setupURL(freshFolder)).appendingPathComponent("Grid.json")
        let gridBeforeRestart=try Data(contentsOf:unfinishedGrid)
        let reopenedUnfinished=try build(freshFolder,automaticGridDetection:true)
        reopenedUnfinished.prepareCameraStart()
        reopenedUnfinished.handleCameraStatus("Synthetic unfinished setup restart",state:.live)
        check(wait(reopenedUnfinished,empty,{reopenedUnfinished.canMeasureBoardOutline}) &&
              !reopenedUnfinished.hasReference && reopenedUnfinished.needsBoardOutline,
              "Unfinished new setup could not resume board outline measurement after restart")
        check(try SetupCalibration.read(at:setupURL(freshFolder))==unfinishedGeneration &&
              Data(contentsOf:unfinishedGrid)==gridBeforeRestart,
              "Relaunch replaced the unfinished setup generation or its saved grid")
        fresh.beginBoardOutline()
        selectWood(fresh)
        fresh.cameraID="changed-camera"
        check(!fresh.saveBoardOutline(),"Changed camera authorized an old outline draft")
        fresh.cancelBoardOutline()
        fresh.cameraID="fixture-camera"
        check(wait(fresh,empty,{fresh.canMeasureBoardOutline}),"Fresh camera recovery never restored outline selection")
        fresh.beginBoardOutline()
        selectWood(fresh)
        let blockedEvidence=freshFolder.appendingPathComponent("Measurements")
        try Data("storage conflict".utf8).write(to:blockedEvidence)
        check(!fresh.saveBoardOutline() && fresh.needsBoardOutline && fresh.setupPlayBlocker != nil,
              "Failed outline evidence write published a new perimeter")
        try FileManager.default.removeItem(at:blockedEvidence)
        check(fresh.saveBoardOutline(),"New-setup outline could not be saved after evidence storage recovered")
        for _ in 0..<7 {feed(fresh,handFrame)}
        check(!fresh.hasReference,"New setup saved a reference while a hand was present")
        check(wait(fresh,empty,{fresh.hasReference && fresh.setupPlayBlocker==nil}),"New setup never saved a fresh hand-clear empty reference")
        check(fresh.ai.phase == .finished && !fresh.ai.laser.enabled && FileManager.default.fileExists(atPath:setupURL(freshFolder).path),
              "New setup auto-started play or connected the laser")

        let freshGeneration=try SetupCalibration.read(at:setupURL(freshFolder))!
        let freshArchive=ReferenceArchive(url:freshGeneration.directory(nextTo:setupURL(freshFolder))
            .appendingPathComponent("EmptyBoardReference.plist"))
        let activeReference=try freshArchive.load()!
        let activeGrid=activeReference.referenceCalibration
        let relaunchedFresh=try build(freshFolder)
        check(relaunchedFresh.hasReference && activeReference.bindingCalibration != nil &&
              relaunchedFresh.referenceCalibration==activeGrid,"New-generation reference or exact binding did not survive relaunch")
        let historical=freshFolder.appendingPathComponent("historical-sample")
        try FileManager.default.createDirectory(at:historical,withIntermediateDirectories:true)
        try ExperimentModel.writePNG(occupied,to:historical.appendingPathComponent("empty-reference.png"))
        let sampleRecord:[String:Any]=["calibration":DiagnosticRecorder.value(activeGrid),
            "referenceCalibration":DiagnosticRecorder.value(activeGrid),"cameraID":"fixture-camera"]
        try JSONSerialization.data(withJSONObject:sampleRecord).write(to:historical.appendingPathComponent("sample.json"))
        try fresh.openSample(from:historical)
        check(fresh.hasReference && fresh.frozen,"Historical sample could not be viewed in replay")
        fresh.prepareCameraStart()
        check(!fresh.hasReference && fresh.setupPlayBlocker != nil,
              "A historical sample with identical corners qualified the live empty reference")

        let (practice,practiceFolder,practiceCurrent,_)=try seeded("practice")
        check(practice.ai.loadPracticePosition(.emptyHumanBlack),"Could not create isolated practice fixture")
        let beforePractice=try Data(contentsOf:practiceCurrent)
        check(!practice.applyCalibrationSetup(.newGameNewSetup) && !practice.applyCalibrationSetup(.newGameSameSetup) &&
              !FileManager.default.fileExists(atPath:setupURL(practiceFolder).path),"New game orphaned practice backup")
        check(try Data(contentsOf:practiceCurrent)==beforePractice && practice.ai.returnFromPracticePosition(),"Practice backup no longer returned the saved game")
        let (local,_,_,_)=try seeded("local")
        local.playMode = .local
        local.recorder.start(size:9,clockSettings:.init(kind:.absolute,mainSeconds:300),startPaused:true)
        try local.recorder.flushStorage()
        let localSGF=local.recorder.autosaveURL!
        let localClock=localSGF.deletingPathExtension().appendingPathExtension("clock.json")
        let localBytes=try Data(contentsOf:localSGF), clockBytes=try Data(contentsOf:localClock)
        let clockState=local.recorder.clock.engine
        check(local.applyCalibrationSetup(.continueGame),"Local paused game could not reset calibration")
        try local.recorder.flushStorage()
        check(try Data(contentsOf:localSGF)==localBytes && Data(contentsOf:localClock)==clockBytes &&
              local.recorder.clock.engine==clockState && local.recorder.state == .paused,
              "Local reset rewrote game history or paused clock state")

        let (untimed,_,_,_)=try seeded("untimed-local")
        untimed.playMode = .local
        check(untimed.applyCalibrationSetup(.newGameNewSetup),"Untimed local new setup was refused")
        setPrintedCorners(untimed,empty)
        check(wait(untimed,empty,{untimed.canMeasureBoardOutline}),"Untimed local could not measure a fresh outline")
        untimed.beginBoardOutline()
        selectWood(untimed)
        check(untimed.saveBoardOutline(),"Untimed local outline was not saved")
        check(wait(untimed,empty,{untimed.hasReference && untimed.setupPlayBlocker==nil}) && !untimed.recorder.clock.enabled,
              "Untimed local setup skipped hand evidence or never became ready")

        let (archiveFailure,archiveFailureFolder,archiveFailureCurrent,archiveFailureOriginal)=try seeded("archive-failure")
        try FileManager.default.createDirectory(at:archiveFailureFolder.appendingPathComponent("AI/"+testSnapshot.id.uuidString+".json"),
            withIntermediateDirectories:false)
        check(!archiveFailure.applyCalibrationSetup(.newGameNewSetup),"Setup reset ignored the failed archive")
        check(try Data(contentsOf:archiveFailureCurrent)==archiveFailureOriginal && archiveFailure.ai.phase == .paused &&
              !FileManager.default.fileExists(atPath:setupURL(archiveFailureFolder).path),
              "Archive failure changed the current save or setup")

        let (selectionFailure,selectionFailureFolder,selectionFailureCurrent,selectionFailureOriginal)=try seeded("selection-failure")
        try FileManager.default.createDirectory(at:setupURL(selectionFailureFolder),withIntermediateDirectories:false)
        let selectionEpoch=selectionFailure.ai.laser.frames.streamEpoch
        check(!selectionFailure.applyCalibrationSetup(.continueGame),"Reset accepted an unwritable selector")
        check(try Data(contentsOf:selectionFailureCurrent)==selectionFailureOriginal &&
              selectionFailure.ai.laser.frames.streamEpoch==selectionEpoch && selectionFailure.hasReference,
              "Failed reset retired live authority or changed the game")

        let (_,unreadableFolder,_,_)=try seeded("unreadable")
        try Data("corrupt marker".utf8).write(to:setupURL(unreadableFolder))
        let unreadable=try build(unreadableFolder)
        check(!unreadable.hasReference && unreadable.setupPlayBlocker != nil,
              "Unreadable selector restored stale calibration or allowed play")
        check(unreadable.applyCalibrationSetup(.continueGame) && unreadable.setupPlayBlocker != nil,
              "Could not recover a corrupt selector with a fresh reset")

        check((try? Data(contentsOf:requestURL))==beforeRequest,
              "Reset flow produced a bridge request after shutdown")
        check(!FileManager.default.fileExists(atPath:fresh.ai.laser.directory.appendingPathComponent("request.json").path),
              "New-setup flow performed unexpected bridge I/O")
        check(continuing.setupLaserBlocker?.contains("screen marker")==true,
              "Occupied setup advertised availability of laser guidance")

        let precisionFolder = root.appendingPathComponent("printed-precision")
        let selection = setupURL(precisionFolder)
        let setup = SetupCalibration(id: UUID(), purpose: .newGame)
        let directory = setup.directory(nextTo: selection)
        let gridURL = directory.appendingPathComponent("Grid.json")
        let referenceURL = directory.appendingPathComponent("EmptyBoardReference.plist")
        let perimeterURL = directory.appendingPathComponent("wooden-board-perimeter.json")
        let truth = BoardCalibration(size:19,corners:board.corners)!
        let nominal = BoardCalibration(size:19,corners:truth.corners.map { .init(x:$0.x+0.005,y:$0.y-0.004) })!
        let pixels = image(truth,stones:[])
        try SetupCalibration.save(setup,at:selection)
        try SetupCalibration.save(SetupCalibration.Grid(calibration:nominal,cameraID:"fixture-camera",
            width:pixels.width,height:pixels.height),at:gridURL)
        try ReferenceArchive(url:referenceURL).save(image:pixels,referenceCalibration:nominal,calibration:nominal,
            cameraID:"fixture-camera",cameraName:"Fixture",bindingCalibration:nominal)
        let perimeter = HandBoardBoundary(size:19,vertices:[(-1.0,-1.0),(19.0,-1.0),(19.0,19.0),(-1.0,19.0)].map {
            .init(x:$0.0,y:$0.1)
        })!
        try WoodenBoardPerimeter(schemaVersion:1,cameraID:"fixture-camera",
            referenceCalibrationSHA256:WoodenBoardPerimeter.calibrationSHA256(nominal)!,
            referenceImageSHA256:String(repeating:"0",count:64),imageWidth:pixels.width,imageHeight:pixels.height,
            boundary:perimeter, setupGeneration:setup.id).save(to:perimeterURL)
        let precise = try build(precisionFolder,boardSize:19)
        precise.prepareCameraStart()
        precise.handleCameraStatus("Synthetic precision camera",state:.live)
        let protected = [selection,gridURL,referenceURL,perimeterURL]
        let originals = try protected.map { try Data(contentsOf:$0) }
        check(precise.printedGridCheck == .required && wait(precise,pixels,{precise.alignmentCheck == .passed && precise.setupPlayBlocker == nil}),
              "Managed sparse setup did not automatically verify printed geometry")
        let capturedBeforeCheck = ProcessInfo.processInfo.systemUptime
        precise.detectGrid(reportCheck:true)
        feed(precise,pixels,stamp:capturedBeforeCheck)
        check(precise.alignmentCheck == .checking,"A pre-check capture passed the explicit printed-grid check")
        check(wait(precise,pixels,{precise.alignmentCheck == .passed}),"Fresh capture did not pass the explicit printed-grid check")
        precise.ai.laser.setEnabled(true)
        let broker = precise.ai.laser.frames
        let manifestURL = broker.directory.appendingPathComponent("latest.json")
        func manifest() -> PhysicalLaserFrameBroker.Manifest? {
            broker.flushForTesting()
            return try? JSONDecoder().decode(PhysicalLaserFrameBroker.Manifest.self,from:Data(contentsOf:manifestURL))
        }
        check(precise.ai.laser.enabled && wait(precise,pixels,{manifest()?.alignmentValid == true}),
              "The production camera path did not publish verified precision")
        let preciseFrame = manifest()
        check(preciseFrame?.currentCalibration != nominal && preciseFrame?.referenceCalibration == nominal &&
              precise.calibration == nominal && precise.referenceCalibration == nominal &&
              preciseFrame?.cameraContext == SetupCalibration.cameraContext(cameraID:"fixture-camera",calibration:nominal,setup:setup),
              "Printed precision changed nominal recognition, reference or setup scope")
        feed(precise,pixels,source:"callback")
        check(manifest()?.alignmentValid == false && manifest()?.currentCalibration == nil &&
              manifest()?.frame.frameID != preciseFrame?.frame.frameID && precise.alignmentCheck == .checking,
              "An unqualified capture reused earlier precise or nominal broker geometry")
        check(try protected.map { try Data(contentsOf:$0) } == originals,"Live precision rewrote saved setup, grid, reference or perimeter")
        let occupiedSave = precisionFolder.appendingPathComponent("AI/current.json")
        try SetupCalibration.save(PhysicalAI.Snapshot(id:UUID(),settings:{var s=PhysicalAISettings();s.size=19;return s}(),
            moves:[32,95,158,242].map { .init(point:$0) },timing:timing),at:occupiedSave)
        let preciseOccupied = try build(precisionFolder,boardSize:19)
        check(preciseOccupied.printedGridCheck == .optional && preciseOccupied.referenceCalibration == nominal,
              "Occupied game lost its established fallback alignment or saved reference")
        print("\(failures==0 ? "PASS":"FAIL") \(checks) setup reset checks (\(failures) failures)")
        if failures>0 {exit(1)}
    }

    static func image(_ board:BoardCalibration,stones:[Int],woodRed:Double=0.82)->CGImage {
        let width=600,height=600
        let context=CGContext(data:nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:0,
            space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
        context.translateBy(x:0,y:CGFloat(height));context.scaleBy(x:CGFloat(width),y:-CGFloat(height))
        context.setFillColor(CGColor(gray:0.15,alpha:1));context.fill(CGRect(x:0,y:0,width:1,height:1))
        context.setFillColor(CGColor(red:woodRed,green:0.70,blue:0.48,alpha:1))
        context.fill(CGRect(x:0.1005,y:0.1005,width:0.799,height:0.799))
        context.setStrokeColor(CGColor(gray:0.12,alpha:1));context.setLineWidth(0.003)
        for i in 0..<board.size {
            let p=board.point(col:Double(i),row:Double(i))
            context.move(to:CGPoint(x:p.x,y:0.16));context.addLine(to:CGPoint(x:p.x,y:0.84))
            context.move(to:CGPoint(x:0.16,y:p.y));context.addLine(to:CGPoint(x:0.84,y:p.y))
        }
        context.strokePath()
        for (i,stone) in stones.enumerated() {
            let p=board.point(col:Double(stone%board.size),row:Double(stone/board.size))
            context.setFillColor(CGColor(gray:i%2==0 ? 0.02 : 0.97,alpha:1))
            context.fillEllipse(in:CGRect(x:p.x-0.037,y:p.y-0.037,width:0.074,height:0.074))
        }
        return context.makeImage()!
    }
}
