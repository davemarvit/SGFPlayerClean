import Foundation

@main struct LocalTakeBackTests {
    @MainActor static func main() throws {
        let root=FileManager.default.temporaryDirectory.appendingPathComponent("local-take-back-"+UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer {try? FileManager.default.removeItem(at:root)}
        var checks=0
        func check(_ value:Bool,_ message:String) {precondition(value,message);checks+=1}
        var now=ProcessInfo.processInfo.systemUptime
        func observation(_ cells:[Occupancy],hand:Bool=false,blocked:Bool=false)->BoardObservation {
            let size=cells.count==81 ? 9:19
            return BoardObservation(readings:cells.enumerated().map{
                .init(row:$0.offset/size,col:$0.offset%size,occupancy:$0.element,confidence:1,delta:0)
            },size:size,lightingBlocked:blocked,capturedAt:now,handObstructed:hand)
        }
        func feed(_ recorder:GameRecorder,_ cells:[Occupancy],count:Int=5) {
            for _ in 0..<count {now+=0.21;recorder.consume(observation(cells),now:now)}
        }

        // The latest move captures three stones and the preceding move is White.
        let fixture=URL(fileURLWithPath:#filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/IncompleteCapture/before.sgf")
        let file=root.appendingPathComponent("capture.sgf")
        try FileManager.default.copyItem(at:fixture,to:file)
        let recorder=GameRecorder(storage:root,deferredLocations:true);recorder.clock.audible=false
        try recorder.restoreSavedGame(from:file)
        recorder.attachClock(.init(kind:.absolute,mainSeconds:300))
        recorder.manualMove(at:BoardPosition(16,10))
        let old=DeferredMoveHistory.states(recorder.positions.last!)
        let target=DeferredMoveHistory.states(recorder.positions[45])
        let black=recorder.clock.engine.black,white=recorder.clock.engine.white
        check(recorder.takeBack(now:now)==nil,"Take Back failed while the original physical board remained")
        check(recorder.moveCount==45 && recorder.nextPlayer == .black && recorder.state == .paused,"First click did not remove exactly Black's move")
        check(recorder.clock.engine.black==black && recorder.clock.engine.white==white && !recorder.clock.running,"Take Back changed the clock balances or resumed them")
        check(recorder.takeBackVerification?.target==target,"Target did not restore the prisoners")
        feed(recorder,old)
        check(recorder.takeBackVerification?.status(now:now) == .different([294,312,313,314]),"Capture mismatches were not identified")
        check(recorder.resume(now:now) == .unavailable,"Physical mismatch allowed Resume")
        check(!recorder.canPass && !recorder.canEdit,"Physical restoration allowed other moves to be entered")
        check(recorder.takeBack(now:now)==nil,"Second click was blocked by the board mismatch")
        check(recorder.moveCount==44 && recorder.nextPlayer == .white && !recorder.clock.engine.blackToPlay,"Second click did not remove exactly White's move")
        check(recorder.takeBackVerification?.camera==nil,"A prior camera reading survived a change of target")
        feed(recorder,target)
        check(recorder.resume(now:now) == .unavailable,"The previous target enabled Resume")
        try recorder.flushStorage()
        let reopened=GameRecorder(storage:root,deferredLocations:true);reopened.clock.audible=false
        try reopened.restoreSavedGame(from:file)
        check(reopened.isCheckingTakeBack && reopened.moveCount==44 && reopened.nextPlayer == .white,"Shortened game or paused gate failed to persist")
        check(reopened.clock.engine.black==black && reopened.clock.engine.white==white,"Restart changed the saved clock balances")
        check(reopened.resume(now:now) == .unavailable,"Restart resumed without new camera evidence")
        let latestTarget=DeferredMoveHistory.states(reopened.positions.last!)
        var unclear=latestTarget;unclear[0] = .uncertain
        feed(reopened,unclear)
        check(reopened.takeBackVerification?.status(now:now) == .unclear([0]),"An unreadable point appeared to match the target")
        check(reopened.resume(now:now) == .unavailable,"An unreadable point allowed Resume")
        feed(reopened,latestTarget,count:4)
        check(!reopened.takeBackResumeReady(now:now),"Too few observations allowed Resume")
        for _ in 0..<5 {reopened.consume(observation(latestTarget),now:now)}
        check(!reopened.takeBackResumeReady(now:now),"A repeated frame counted as a match")
        feed(reopened,latestTarget,count:1)
        check(reopened.takeBackResumeReady(now:now),"Five fresh full-board matches did not enable Resume")
        check(reopened.resume(now:now+1) == .unavailable,"A stale board enabled Resume")
        now+=0.05;reopened.consume(observation(latestTarget,hand:true),now:now)
        check(!reopened.takeBackResumeReady(now:now),"An obstructed board kept its Resume evidence")
        feed(reopened,latestTarget)
        now+=0.05;reopened.noteHandObstruction(now:now,capturedAt:now)
        check(!reopened.takeBackResumeReady(now:now),"An interrupted camera frame kept its Resume evidence")
        feed(reopened,latestTarget)
        now+=0.05;reopened.consume(observation(latestTarget,blocked:true),now:now)
        check(!reopened.takeBackResumeReady(now:now),"A lighting failure kept its Resume evidence")
        feed(reopened,latestTarget)
        check(reopened.resume(now:now) == .clockReview,"Existing clock correction was bypassed")
        check(reopened.confirmClockReview(black:black,white:white,resume:false),"Could not confirm the existing clock correction")
        check(reopened.resume(now:now) == .checking && reopened.state == .recording && reopened.synchronized,"Verified target did not resume recording")
        check(reopened.clock.running && !reopened.clock.engine.blackToPlay,"The restored player did not get the running clock")
        reopened.pause();try reopened.flushStorage()
        let afterResume=GameRecorder(storage:root);afterResume.clock.audible=false
        try afterResume.restoreSavedGame(from:file)
        check(!afterResume.isCheckingTakeBack && afterResume.moveCount==44,"Completed restoration gate survived a successful Resume")

        let timed=GameRecorder(storage:root);timed.clock.audible=false
        let empty=Array(repeating:Occupancy.empty,count:81)
        timed.start(size:9,now:now,clockSettings:.init(kind:.absolute,mainSeconds:60))
        feed(timed,empty,count:8)
        var firstMove=empty;firstMove[40] = .black
        feed(timed,firstMove,count:8)
        check(timed.moveCount==1 && timed.clock.moves.count==1,"Timed placement fixture did not record a real clock press")
        timed.pause()
        let timedBlack=timed.clock.engine.black,timedWhite=timed.clock.engine.white
        check(timed.takeBack(now:now)==nil,"Take Back failed for a timed move")
        check(timed.clock.engine.black==timedBlack && timed.clock.engine.white==timedWhite && !timed.clock.requiresReview,
              "Take Back refunded time from a known real press or required new clock review")
        check(timed.moveCount==0 && timed.nextPlayer == .black && timed.takeBackUnavailableReason != nil,"Taking back the first move lost the empty target or allowed another removal")
        check(timed.resume(now:now) == .unavailable,"Empty history released the match gate")
        feed(timed,empty)
        check(timed.resume(now:now) == .checking && timed.clock.running,"Verified empty target did not resume a timed game")
        let beforePass=DeferredMoveHistory.states(timed.positions.last!)
        timed.pass()
        check(timed.moveCount==1 && timed.nextPlayer == .white,"Pass fixture could not be saved")
        check(timed.takeBack(now:now)==nil && timed.moveCount==0 && timed.nextPlayer == .black,"Take Back did not remove one pass and restore the turn")
        check(timed.takeBackVerification?.target==beforePass && !timed.takeBackResumeReady(now:now),"Pass Take Back changed stones or bypassed fresh camera verification")
        feed(timed,beforePass)
        check(timed.takeBackResumeReady(now:now),"Unchanged board failed to verify a pass")
        print("PASS: \(checks) local Take Back checks")
    }
}
