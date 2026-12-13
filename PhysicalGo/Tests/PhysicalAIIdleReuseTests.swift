import Foundation
import AppKit

@main struct PhysicalAIIdleReuseTests {
    @MainActor final class Backend:PhysicalAITestBackend {
        var isRunning=false
        var configurationValid=true
        var reusableConfiguration:Bool {isRunning && configurationValid}
        var moves=0,stops=0,idlePreparations=0
        var preparations=0
        var suspended=false
        var pending:CheckedContinuation<String,Error>?
        func prepare() async throws {preparations+=1;isRunning=true}
        func prepareForIdle() async throws {idlePreparations+=1;try await prepare()}
        func move(_ game:SGFGame) async throws -> String {
            moves+=1;isRunning=true
            if suspended {return try await withCheckedThrowingContinuation {pending=$0}}
            return "D4"
        }
        func stop() {stops+=1;isRunning=false}
        func complete(_ value:String="D4") {let p=pending;pending=nil;p?.resume(returning:value)}
    }
    @MainActor static func main() async throws {
        NSApplication.shared.setActivationPolicy(.accessory)
        var checks=0
        func check(_ result:Bool,_ message:String) {precondition(result,message);checks+=1}
        func settled(_ predicate:()->Bool) async {
            for _ in 0..<1000 {if predicate() {return};await Task.yield()}
            preconditionFailure("Async fake did not reach expected state")
        }
        let root=FileManager.default.temporaryDirectory.appendingPathComponent("physical-ai-idle-reuse-"+UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:root)}
        let backend=Backend();var made=0
        let worker=PhysicalAI.TestWorker(makeEngine:{made+=1;return backend})
        worker.prewarm();await settled {backend.idlePreparations==1}
        check(worker.isRunning && backend.moves==0,"Prewarm dispatches to the idle-only preparation hook and submits no move")
        var game=SGFGame();game.boardSize=9
        _ = try await worker.move(game)
        worker.cancelKeepingIdle();worker.cancelKeepingIdle()
        check(worker.isRunning && backend.stops==0,"Idle pause must retain completed worker")
        _ = try await worker.move(game)
        check(made==1 && backend.moves==2,"Warm resume must reuse same worker")
        backend.configurationValid=false
        _ = try await worker.move(game)
        check(made==2 && backend.stops==1,"Changed configuration must replace worker before search")
        worker.stop();check(!worker.isRunning,"Explicit shutdown releases worker")

        var time=100.0
        let liveBackend=Backend();var liveMade=0
        let liveWorker=PhysicalAI.TestWorker(makeEngine:{liveMade+=1;return liveBackend})
        let liveDirectory=root.appendingPathComponent("idle")
        let ai=PhysicalAI(directory:liveDirectory,laser:PhysicalLaserGuidance(directory:root.appendingPathComponent("laser-idle"),automatic:false),testWorker:liveWorker,uptime:{time},wallTime:{1000+time})
        ai.draft.size=9;ai.draft.humanBlack=false;ai.setFastTestMode(true)
        check(ai.start(),"Test game starts")
        let savedBeforeWarm=try Data(contentsOf:liveDirectory.appendingPathComponent("current.json"))
        await settled {liveBackend.preparations>0}
        let savedAfterWarm=try Data(contentsOf:liveDirectory.appendingPathComponent("current.json"))
        check(ai.phase == .checking && ai.snapshot!.moves.isEmpty && liveBackend.moves==0 && savedBeforeWarm==savedAfterWarm,
              "Fast-test engine prewarms during initial board check without a game move or game-file write")
        check(liveBackend.idlePreparations>0,"Fast-test startup uses idle preparation through the backend protocol")
        func feed(_ ai:PhysicalAI,_ cells:[String]) {
            for _ in 0..<4 {
                time+=0.2
                var observation=BoardObservation(readings:cells.enumerated().map {i,c in
                    IntersectionReading(row:i/9,col:i%9,occupancy:Occupancy(rawValue:c)!,confidence:1,delta:0)},size:9)
                observation.capturedAt=time;observation.handObstructed=false
                ai.consume(observation,now:time)
            }
        }
        feed(ai,Array(repeating:"empty",count:81));await settled {ai.phase == .placing}
        let identity=ai.snapshot!.id,history=ai.snapshot!.moves.map(\.point),receipt=ai.snapshot!.moves.last!.decisionReceivedAtUnix
        ai.pause();let pausedClock=ai.snapshot!.timing
        check(ai.phase == .paused && liveWorker.isRunning,"Ordinary paused test game keeps idle process")
        time+=30;ai.resume()
        check(ai.snapshot!.id==identity && ai.snapshot!.moves.map(\.point)==history,"Resume preserves game identity/history")
        check(ai.snapshot!.moves.last!.decisionReceivedAtUnix==receipt,"Resume preserves original decision receipt")
        check(ai.snapshot!.timing==pausedClock,"Resume does not charge paused time")
        check(liveMade==1 && liveBackend.moves==1,"Resume itself never starts a search")
        ai.pause()
        ai.shutdown()
        let resumedBackend=Backend();let resumedWorker=PhysicalAI.TestWorker(makeEngine:{resumedBackend})
        let resumed=PhysicalAI(directory:liveDirectory,laser:PhysicalLaserGuidance(directory:root.appendingPathComponent("laser-resume"),automatic:false),testWorker:resumedWorker,uptime:{time},wallTime:{1000+time})
        let resumedIdentity=resumed.snapshot!.id,resumedHistory=resumed.snapshot!.moves.map(\.point),resumedReceipt=resumed.snapshot!.moves.last!.decisionReceivedAtUnix
        resumed.resume();await settled {resumedBackend.preparations>0}
        check(resumed.phase == .placing && resumed.snapshot!.id==resumedIdentity && resumed.snapshot!.moves.map(\.point)==resumedHistory &&
              resumed.snapshot!.moves.last!.decisionReceivedAtUnix==resumedReceipt && resumedBackend.moves==0,
              "Restored pending placement warms on Resume without generating or changing its saved decision")
        resumed.shutdown()
        ai.setFastTestMode(false)
        check(!liveWorker.isRunning && liveBackend.stops==1,"Changing mode while paused releases model")
        check(ai.snapshot!.moves.map(\.point)==history,"Mode change preserves history")
        ai.setFastTestMode(true);ai.resume();ai.shutdown()
        check(ai.phase == .paused && !liveWorker.isRunning,"Shutdown stops even from pause")

        let injectedBackend=Backend(),injectedWorker=PhysicalAI.TestWorker(makeEngine:{injectedBackend})
        let injected=PhysicalAI(directory:root.appendingPathComponent("injected"),
            generate:{_,_ in "D4"},laser:PhysicalLaserGuidance(directory:root.appendingPathComponent("laser-injected"),automatic:false),
            testWorker:injectedWorker,uptime:{time},wallTime:{1000+time})
        injected.draft.size=9;injected.draft.humanBlack=false;injected.setFastTestMode(true)
        check(injected.start(),"Injected-generator fixture starts")
        feed(injected,Array(repeating:"empty",count:81));await settled {injected.phase == .placing}
        check(injectedBackend.preparations==0 && injectedBackend.moves==0 && !injectedWorker.isRunning,
              "Injected generators never start the default KataGo worker")
        injected.shutdown()

        // Reusing an idle process must not permit stale search results after pause.
        var engines=[Backend(),Backend()];engines.forEach {$0.suspended=true}
        var index=0
        let searchingWorker=PhysicalAI.TestWorker(makeEngine:{defer {index+=1};return engines[index]})
        let searching=PhysicalAI(directory:root.appendingPathComponent("cancel"),laser:PhysicalLaserGuidance(directory:root.appendingPathComponent("laser-cancel"),automatic:false),testWorker:searchingWorker,uptime:{time})
        searching.draft.size=9;searching.draft.humanBlack=false;searching.setFastTestMode(true)
        check(searching.start(),"Cancellation game starts")
        feed(searching,Array(repeating:"empty",count:81));await settled {engines[0].pending != nil}
        searching.pause();check(engines[0].stops==1,"Pause during search stops engine")
        searching.resume();feed(searching,Array(repeating:"empty",count:81));await settled {engines[1].pending != nil}
        engines[0].complete("A9");for _ in 0..<10 {await Task.yield()}
        check(searching.snapshot!.moves.isEmpty && searching.phase == .thinking,"Late cancelled decision cannot enter history")
        check(engines[1].stops==0,"Stale completion cannot stop replacement")
        engines[1].complete("D4");await settled {searching.phase == .placing}
        check(searching.snapshot!.moves.count==1 && searching.snapshot!.moves[0].point==48,"Only current request commits")
        searching.finish()
        check(!searchingWorker.isRunning && searching.phase == .finished,"End game releases idle engine")
        checks += try await PhysicalAIIdleReuseReviewTests.run()
        print("PASS: \(checks) deterministic fast-test idle reuse checks")
    }
}
