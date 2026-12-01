import Foundation

private struct Frame: Decodable {
    let event:String?
    let uptime:Double?
    let captureUptime:Double?
    let position:String?
    let handObstructed:Bool?
    let lightingBlocked:Bool?
}

@main struct RecorderOrderProbe {
    @MainActor static func main() throws {
        let recorder=GameRecorder(storage:nil),decoder=JSONDecoder()
        var frames=0,trace=[[String:Any]](),diagnostics=[[String:Any]]()
        recorder.onDiagnosticEvent={entry in
            let name=entry["event"] as? String ?? ""
            if ["hand obstruction began","accepted move","accepted two-move catch-up","accepted observed sequence"].contains(name) {
                diagnostics.append(["event":name,"moveCount":entry["moveCount"] ?? 0,
                                    "uptime":entry["uptime"] ?? 0,"pending":entry["unconfirmedMoves"] ?? 0])
            }
        }
        while let line=readLine() {
            guard let data=line.data(using:.utf8),let frame=try? decoder.decode(Frame.self,from:data),
                  frame.event=="observation",let now=frame.uptime,let signature=frame.position,
                  signature.utf8.count==361 else {continue}
            if frames==0 {recorder.start(size:19,now:now)}
            frames += 1
            let readings=signature.utf8.enumerated().map { i,ch -> IntersectionReading in
                let value:Occupancy
                switch ch {case 66:value = .black;case 87:value = .white;case 46:value = .empty;default:value = .uncertain}
                return IntersectionReading(row:i/19,col:i%19,occupancy:value,confidence:value == .uncertain ? 0:1,delta:0)
            }
            var observation=BoardObservation(readings:readings,size:19)
            observation.capturedAt=frame.captureUptime ?? now
            observation.handObstructed=frame.handObstructed
            observation.lightingBlocked=frame.lightingBlocked ?? false
            let before=recorder.moveCount
            recorder.consume(observation,now:now)
            if before != recorder.moveCount {trace.append(["frame":frames,"uptime":now,"from":before,"to":recorder.moveCount])}
        }
        let moves=recorder.game.moves.map { color,position -> [String:Any] in
            ["color":color == .black ? "black":"white","point":position.map{$0.1*19+$0.0} as Any]
        }
        let result:[String:Any]=["observations":frames,"moves":moves,"events":trace,"diagnostics":diagnostics,
            "status":recorder.status,"needsAttention":recorder.needsAttention,
            "pendingMoveCount":recorder.pendingMoveCount,"hasDeferredMoves":recorder.hasDeferredMoves,
            "tentativeSequenceLengths":recorder.tentativeHistory.tentativeSequences.map{$0.count}]
        let data=try JSONSerialization.data(withJSONObject:result,options:[.sortedKeys])
        FileHandle.standardOutput.write(data);FileHandle.standardOutput.write(Data([10]))
    }
}
