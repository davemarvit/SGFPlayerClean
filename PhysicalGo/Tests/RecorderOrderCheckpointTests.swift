import Foundation

@main struct RecorderOrderCheckpointTests {
    @MainActor static func main() throws {
        guard CommandLine.arguments.count==2 else {fatalError("Pass an isolated temporary recording directory")}
        let root=URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        let recorder=GameRecorder(storage:root)
        var now=0.0
        recorder.start(size:9,now:now)
        let empty=BoardSnapshot(size:9,grid:Array(repeating:Array(repeating:nil,count:9),count:9),stones:[:])
        func observation(_ board:BoardSnapshot,hand:Bool=false)->BoardObservation {
            var value=BoardObservation(readings:(0..<81).map{i in
                let stone=board.grid[i/9][i%9]
                return IntersectionReading(row:i/9,col:i%9,occupancy:stone == .black ? .black:stone == .white ? .white:.empty,confidence:1,delta:0)
            },size:9)
            value.handObstructed=hand
            return value
        }
        for _ in 0..<6 {now += 0.21;recorder.consume(observation(empty),now:now)}
        guard recorder.state == .recording else {fatalError("Recorder did not leave empty-board verification")}
        let engine=SGFPlayer();engine.load(game:recorder.game);engine.seek(to:0)
        guard engine.tryPlayMove(color:.black,x:4,y:4)==nil else {fatalError("Could not create hand-obstructed move")}
        now += 0.21;recorder.noteHandObstruction(now:now,capturedAt:now)
        guard recorder.flushForExit() else {fatalError("Could not persist hand-gap session")}
        let gameURL=try FileManager.default.contentsOfDirectory(at:root,includingPropertiesForKeys:nil)
            .filter{$0.pathExtension=="sgf"}.max{lhs,rhs in
                let l=(try? lhs.resourceValues(forKeys:[.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                let r=(try? rhs.resourceValues(forKeys:[.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                return l<r
            }!
        let pendingURL=gameURL.deletingPathExtension().appendingPathExtension("pending.json")
        func gapMarker(_ url:URL)throws->Bool {
            let value=try JSONDecoder().decode(RecordingStore.PendingCheckpoint.self,from:Data(contentsOf:url))
            return value.handInterruptedOrder == true
        }
        guard try gapMarker(pendingURL) else {fatalError("Hand-gap marker was not written to pending checkpoint")}
        let restored=GameRecorder(storage:root)
        try restored.restoreSavedGame(from:gameURL)
        try restored.savePendingCheckpoint(wait:true)
        guard try gapMarker(pendingURL) else {fatalError("Restored session lost the hand-gap marker")}
        let fresh=GameRecorder(storage:root)
        fresh.start(size:9,now:now+1)
        try fresh.savePendingCheckpoint(wait:true)
        let newPending=try FileManager.default.contentsOfDirectory(at:root,includingPropertiesForKeys:nil)
            .filter{$0.pathExtension=="json" && $0.lastPathComponent.hasSuffix(".pending.json")}
            .max{lhs,rhs in
                let l=(try? lhs.resourceValues(forKeys:[.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                let r=(try? rhs.resourceValues(forKeys:[.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                return l<r
            }!
        guard try !gapMarker(newPending) else {
            fatalError("Starting a new game carried an old hand-gap marker")
        }
        print("PASS pending checkpoint preserves hand gap across reload and clears it for a new game")
    }
}
