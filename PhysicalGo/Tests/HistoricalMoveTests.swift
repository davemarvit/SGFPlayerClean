import Foundation
@main struct HistoricalMoveTests {
    @MainActor static func main() throws {
        // Stateful sequence: old stones can be uncertain, but new placements need evidence.
        let n=9,empty=Array(repeating:"empty",count:81),confidence=Array(repeating:1.0,count:81)
        var h=HistoricalMoveEvidence(),board=empty
        board[0]="black";h.anchor(board)
        var seen=board;seen[0]="uncertain";seen[10]="black";seen[80]="uncertain"
        precondition(h.observe(seen,confidence:confidence,size:n,color:"black",myTurn:true) == .candidate(10))
        // Many scattered UNKNOWN points on historically verified empty cells
        // do not erase the baseline or weaken fresh target evidence.
        seen=board;seen[10]="black"
        for p in stride(from:2,to:81,by:4) where p != 10 {seen[p]="uncertain"}
        precondition(seen.filter{$0=="uncertain"}.count>12)
        precondition(h.observe(seen,confidence:confidence,size:n,color:"black",myTurn:true) == .candidate(10))
        seen=board
        for p in stride(from:2,to:81,by:4) where p != 10 {seen[p]="uncertain"}
        precondition(h.observe(seen,confidence:confidence,size:n,color:"black",myTurn:true) == .idle,
                     "Historical continuity invented a move in an unchanged view")
        seen=board;seen[0]="white";seen[10]="black"
        precondition(h.observe(seen,confidence:confidence,size:n,color:"black",myTurn:true) == .contradiction,
                     "Historical continuity hid a positive color contradiction")
        // A large contiguous occlusion remains a visibility failure even though
        // every covered crossing had a prior accepted label.
        seen=board;seen[10]="black"
        for p in 27..<57 {seen[p]="uncertain"}
        precondition(h.observe(seen,confidence:confidence,size:n,color:"black",myTurn:true) == .obscured)
        seen=board;seen[10]="black";seen[80]="uncertain"
        h.didSubmit(10,color:"black")
        h.advance(board,submitted:nil) // Turn-only update must not forget accepted evidence.
        board[10]="black";h.advance(board,submitted:nil)
        seen[10]="uncertain"
        precondition(h.observe(seen,confidence:confidence,size:n,color:"black",myTurn:false) == .idle)
        board[20]="white";h.advance(board,submitted:nil)
        seen[11]="black";seen[20]="uncertain"
        precondition(h.observe(seen,confidence:confidence,size:n,color:"black",myTurn:true) == .placementNeeded)
        seen[20]="white"
        precondition(h.observe(seen,confidence:confidence,size:n,color:"black",myTurn:true) == .candidate(11))
        // Captures arriving from the server must not turn a residual own stone into a move.
        board[0]="empty";h.advance(board,submitted:nil)
        seen=board;seen[0]="black"
        precondition(h.observe(seen,confidence:confidence,size:n,color:"black",myTurn:true) == .idle)
        seen[12]="black"
        precondition(h.observe(seen,confidence:confidence,size:n,color:"black",myTurn:true) == .candidate(12))
        seen[12]="empty";seen[0]="empty"
        _=h.observe(seen,confidence:confidence,size:n,color:"black",myTurn:true)
        seen[0]="black"
        precondition(h.observe(seen,confidence:confidence,size:n,color:"black",myTurn:true) == .candidate(0))
        // Evidence cannot come from weak classifications, ambiguous assignment, or a global obstruction.
        h.anchor(empty);seen=empty;seen[10]="black"
        var weak=confidence;weak[10]=0.79
        precondition(h.observe(seen,confidence:weak,size:n,color:"black",myTurn:true) == .ambiguous)
        precondition(h.observe(seen,confidence:confidence,size:n,color:"black",myTurn:true,ambiguous:[10]) == .ambiguous)
        for i in 30..<60 {seen[i]="uncertain"}
        precondition(h.observe(seen,confidence:confidence,size:n,color:"black",myTurn:true) == .obscured)
        seen=empty;seen[10]="black";seen[11]="black"
        precondition(h.observe(seen,confidence:confidence,size:n,color:"black",myTurn:true) != .candidate(10))
        // Integration checks actual transport isolation, time settlement, and missing opponent placement.
        let directory=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
        defer {try? FileManager.default.removeItem(at:directory)}
        let move=directory.appendingPathComponent("move.json")
        var revision=0
        func publish(_ cells:[String],turn:Bool=true) throws {
            revision += 1
            let state:[String:Any]=["token":"offline-only","game":123,"version":revision,"size":n,"cells":cells,"ready":true,"myTurn":turn,"color":"black","time":Date().timeIntervalSince1970]
            try JSONSerialization.data(withJSONObject:state).write(to:directory.appendingPathComponent("state.json"))
        }
        func observation(_ cells:[String])->BoardObservation {
            .init(readings:cells.indices.map{.init(row:$0/n,col:$0%n,occupancy:Occupancy(rawValue:cells[$0])!,confidence:1,delta:0)},size:n)
        }
        try publish(empty,turn:false)
        let bridge=PhysicalOnlineBoard(directory:directory,announceOpponent:{},announceCorrection:{})
        bridge.enabled=true;bridge.consume(observation(empty),now:1)
        board=empty;board[20]="white";try publish(board)
        seen=empty;seen[10]="black";seen[20]="uncertain";seen[80]="uncertain"
        for i in 0..<10 {bridge.consume(observation(seen),now:1.1+Double(i)*0.2)}
        precondition(!FileManager.default.fileExists(atPath:move.path),"Cannot skip opponent placement")
        seen[20]="white"
        for i in 0..<7 {bridge.consume(observation(seen),now:3.1+Double(i)*0.2)}
        let request=try JSONSerialization.jsonObject(with:Data(contentsOf:move)) as! [String:Any]
        precondition(request["x"] as? Int==1 && request["y"] as? Int==1)
        try FileManager.default.removeItem(at:move)
        for i in 0..<10 {bridge.consume(observation(seen),now:5+Double(i)*0.2)}
        precondition(!FileManager.default.fileExists(atPath:move.path))
        // Exercise the bridge entry point with more old UNKNOWN cells than its
        // previous fixed cutoff, then a genuinely broad occlusion.
        let continuity=directory.appendingPathComponent("continuity")
        try FileManager.default.createDirectory(at:continuity,withIntermediateDirectories:true)
        func publishContinuity(_ cells:[String]) throws {
            let state:[String:Any]=["token":"offline-continuity","game":124,"version":1,"size":n,
                "cells":cells,"ready":true,"myTurn":true,"color":"black","time":Date().timeIntervalSince1970]
            try JSONSerialization.data(withJSONObject:state).write(to:continuity.appendingPathComponent("state.json"))
        }
        let continuityMove=continuity.appendingPathComponent("move.json")
        let continuityBridge=PhysicalOnlineBoard(directory:continuity,announceOpponent:{},announceCorrection:{})
        continuityBridge.enabled=true;try publishContinuity(empty);continuityBridge.consume(observation(empty),now:10)
        var covered=empty;covered[10]="black"
        for p in stride(from:2,to:81,by:4) where p != 10 {covered[p]="uncertain"}
        for i in 0..<6 {continuityBridge.consume(observation(covered),now:10.1+Double(i)*0.2)}
        precondition(FileManager.default.fileExists(atPath:continuityMove.path),
                     "Online bridge demanded whole-board reproof for scattered historical uncertainty")
        try FileManager.default.removeItem(at:continuityMove)
        let broad=Array(27..<57)
        var hidden=covered
        for p in broad {hidden[p]="uncertain"}
        let broadDirectory=directory.appendingPathComponent("broad")
        try FileManager.default.createDirectory(at:broadDirectory,withIntermediateDirectories:true)
        let broadState:[String:Any]=["token":"offline-broad","game":125,"version":1,"size":n,
            "cells":empty,"ready":true,"myTurn":true,"color":"black","time":Date().timeIntervalSince1970]
        try JSONSerialization.data(withJSONObject:broadState).write(to:broadDirectory.appendingPathComponent("state.json"))
        let retry=PhysicalOnlineBoard(directory:broadDirectory,announceOpponent:{},announceCorrection:{})
        retry.enabled=true;retry.consume(observation(empty),now:20)
        let broadObservation=observation(hidden)
        for i in 0..<8 {retry.consume(broadObservation,now:20.1+Double(i)*0.2)}
        precondition(!FileManager.default.fileExists(atPath:broadDirectory.appendingPathComponent("move.json").path),
                     "Online bridge submitted under a broad occlusion")
        print("PASS: historical state, split acknowledgment, opponent placement, captured remnants and reuse, weak/ambiguous candidates, broad occlusion, competing moves, single local-evidence dispatch.")
    }
}
