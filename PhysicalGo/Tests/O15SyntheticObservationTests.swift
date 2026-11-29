import Foundation
import AppKit

/// Generated downstream observations, not simulated camera pixels. Each case
/// owns temporary game/bridge storage and a virtual clock; no engine or device.
@main struct O15SyntheticObservationTests {
    struct Position:Decodable {let points:[Int];let pendingPoint:Int;let blackSeconds:Double;let whiteSeconds:Double}
    /// Independent contract oracle, with no runtime witness/state inspection.
    /// Invalid evidence clears the streak; duplicate valid captures add nothing.
    struct Oracle {
        var generation=0,accepted=false,count=0
        var last:Double?,first:Double?
        mutating func reset() {count=0;last=nil;first=nil}
        mutating func observe(now:Double,stamp:Double,valid:Bool,confident:Bool,generation:Int) {
            if accepted {return}
            if generation != self.generation {reset();self.generation=generation}
            guard valid,now>=stamp,now-stamp<1.5 else {reset();return}
            if let last,stamp<=last {return}
            if let last,stamp-last>0.6 {reset()}
            last=stamp
            guard confident else {reset();return}
            if first==nil {first=stamp}
            count+=1;accepted=count>=3 && stamp-first!>=0.45
        }
    }
    @MainActor final class Scenario {
        final class Clock {var now=100.0}
        let clock=Clock(),ai:PhysicalAI,folder:URL
        let points:[Int],pending:Int
        init(_ root:URL,_ position:Position,verified:Bool=true)throws {
            points=position.points;pending=position.pendingPoint
            folder=root.appendingPathComponent(UUID().uuidString)
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            var saved=PhysicalAI.Snapshot(id:UUID(),settings:PhysicalAISettings(),
                moves:points.map{.init(point:$0)},pendingPlacement:true)
            saved.timing=PhysicalAITiming(blackSeconds:position.blackSeconds,whiteSeconds:position.whiteSeconds,blackToPlay:true)
            let player=SGFPlayer();player.load(game:PhysicalAI.game(saved));player.seek(to:points.count-1)
            if verified {saved.verifiedPosition = .init(cells:player.board.grid.flatMap{$0}.map{$0?.rawValue ?? "empty"},cameraContext:"synthetic-O15")}
            try JSONEncoder().encode(saved).write(to:folder.appendingPathComponent("current.json"))
            let c=clock
            let laser=PhysicalLaserGuidance(directory:folder.appendingPathComponent("bridge"),automatic:false,uptime:{c.now})
            ai=PhysicalAI(directory:folder,generate:{_,_ in preconditionFailure("Unexpected engine request")},laser:laser,uptime:{c.now})
            laser.observeCamera(hand:false,valid:true,capturedAt:c.now,now:c.now,context:"synthetic-O15")
            ai.resume()
        }
        func observation(confidence:Double=1,color:Occupancy = .white,hand:Bool?=false,lighting:Bool=false)->BoardObservation {
            var o=BoardObservation(readings:ai.cells.enumerated().map{
                .init(row:$0.offset/19,col:$0.offset%19,occupancy:Occupancy(rawValue:$0.element)!,confidence:1,delta:0)
            },size:19)
            o.readings[pending] = .init(row:pending/19,col:pending%19,occupancy:color,confidence:confidence,delta:0)
            o.handObstructed=hand;o.lightingBlocked=lighting
            return o
        }
        func feed(_ observation:BoardObservation,step:Double=0.25,age:Double=0,stamp:Double?=nil) {
            clock.now+=step;var o=observation;o.capturedAt=stamp ?? clock.now-age
            ai.consume(o,now:clock.now)
        }
        func feed(_ observation:BoardObservation,count:Int) {for _ in 0..<count {feed(observation)}}
        func revokeCamera() {
            let old=ai.laser.frames.streamEpoch,now=clock.now
            // Real camera authority has an issued frame. This synthetic frame
            // exists only in memory; without it revocation may coalesce away.
            _=ai.laser.frames.frame(capturedAt:now,timestamp:nil,now:now,wall:1000)
            ai.laser.invalidateCamera()
            precondition(ai.laser.frames.streamEpoch != old,"Synthetic camera revocation did not change authority")
        }
        var pendingPreserved:Bool {ai.snapshot?.pendingPlacement==true && ai.pendingPoint==pending && ai.snapshot?.moves.map(\.point)==points.map{Optional($0)}}
    }
    @MainActor static func main()throws {
        NSApplication.shared.setActivationPolicy(.accessory);setbuf(stdout,nil)
        let root=FileManager.default.temporaryDirectory.appendingPathComponent("synthetic-o15-"+UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:root)}
        let fixture=URL(fileURLWithPath:#filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/O15Synthetic/position.json")
        let position=try JSONDecoder().decode(Position.self,from:Data(contentsOf:fixture))
        var checks=0,failures=[String]()
        func check(_ value:Bool,_ message:String) {checks+=1;if !value {failures.append(message);print("FAIL: "+message)}}
        func preserved(_ h:Scenario,_ anchor:Double?,_ label:String) {
            check(h.pendingPreserved,label+": pending O15/history changed")
            check(h.ai.timing.anchor==anchor && h.ai.timing.blackToPlay,label+": clock turn/anchor changed")
        }
        func finish(_ h:Scenario,_ label:String) {
            h.feed(h.observation(),count:3)
            check(h.ai.snapshot?.pendingPlacement==false && h.ai.snapshot?.moves.count==14,label+": fresh witnesses did not confirm only O15")
            let anchor=h.ai.timing.anchor
            h.feed(h.observation(),count:5)
            check(h.ai.snapshot?.moves.count==14 && h.ai.timing.anchor==anchor,label+": repeated placement switched turn or duplicated move")
            h.ai.pause()
        }
        check(position.points.count==14 && position.points.last==99,"Fixture lost pending O15 identity")
        for confidence in [0.0,0.5,0.799999,0.8,0.95,1] {
            let h=try Scenario(root,position),anchor=h.ai.timing.anchor
            let candidate=h.observation(confidence:confidence)
            h.feed(candidate,count:6)
            if confidence<0.8 {preserved(h,anchor,"confidence \(confidence)");finish(h,"confidence recovery")}
            else {check(h.ai.snapshot?.pendingPlacement==false,"confidence \(confidence) blocked valid O15");h.ai.pause()}
        }
        for label in ["hand","unknown hand","lighting","wrong color","empty target","neighbor ambiguity"] {
            let h=try Scenario(root,position),anchor=h.ai.timing.anchor
            var bad=h.observation()
            switch label {
            case "hand":bad.handObstructed=true
            case "unknown hand":bad.handObstructed=nil
            case "lighting":bad.lightingBlocked=true
            case "wrong color":bad=h.observation(color:.black)
            case "empty target":bad=h.observation(color:.empty)
            default:
                bad.readings[100] = .init(row:5,col:5,occupancy:.uncertain,confidence:0.79,delta:0)
                bad.coveredGridPoints=[100]
            }
            h.feed(bad,count:6);preserved(h,anchor,label)
            h.feed(h.observation(),count:2);h.feed(bad);h.feed(h.observation())
            preserved(h,anchor,label+" interrupted witnesses")
            finish(h,label+" recovery")
        }
        for label in ["duplicate","reversed","future","stale","gap"] {
            let h=try Scenario(root,position),anchor=h.ai.timing.anchor,o=h.observation()
            h.feed(o)
            let stamp=h.clock.now
            switch label {
            case "duplicate":for _ in 0..<5 {h.feed(o,step:0.05,stamp:stamp)}
            case "reversed":for _ in 0..<5 {h.feed(o,step:0.05,stamp:stamp-0.01)}
            case "future":for _ in 0..<5 {h.feed(o,age:-0.01)}
            case "stale":for _ in 0..<5 {h.feed(o,age:1.5)}
            default:for _ in 0..<5 {h.feed(o,step:0.61)}
            }
            preserved(h,anchor,label);finish(h,label+" recovery")
        }
        // A new camera context must acquire its own placement witnesses. The
        // board position is identical, making accidental cross-context reuse visible.
        for verified in [true,false] {
            let changed=try Scenario(root,position,verified:verified),changedAnchor=changed.ai.timing.anchor
            changed.feed(changed.observation(),count:2)
            for context in ["replacement-camera-B","replacement-camera-C"] {
                changed.ai.laser.observeCamera(hand:false,valid:true,capturedAt:changed.clock.now,now:changed.clock.now,context:context)
                changed.feed(changed.observation())
                preserved(changed,changedAnchor,"camera context \(context), saved verification \(verified)")
                changed.feed(changed.observation())
                preserved(changed,changedAnchor,"two new-context witnesses, saved verification \(verified)")
            }
            finish(changed,"new context recovery")
            let revoked=try Scenario(root,position,verified:verified),revokedAnchor=revoked.ai.timing.anchor
            revoked.feed(revoked.observation(),count:2)
            let before=revoked.ai.laser.frames.streamEpoch
            revoked.revokeCamera()
            revoked.ai.laser.observeCamera(hand:false,valid:true,capturedAt:revoked.clock.now,now:revoked.clock.now,context:"synthetic-O15")
            check(revoked.ai.laser.frames.streamEpoch != before,"Epoch control did not revoke camera authority")
            revoked.feed(revoked.observation())
            preserved(revoked,revokedAnchor,"same-context new epoch, saved verification \(verified)")
            finish(revoked,"same-context epoch recovery")
        }
        let paused=try Scenario(root,position)
        paused.feed(paused.observation(),count:2);paused.ai.pause();paused.ai.resume()
        let resumedAnchor=paused.ai.timing.anchor
        paused.feed(paused.observation());preserved(paused,resumedAnchor,"pause/resume between witnesses")
        finish(paused,"resume recovery")
        // Bounded deterministic combinations test ordering interactions. Seeds
        // reproduce every schedule; the oracle has no access to controller internals.
        for seed in 1...64 {
            let h=try Scenario(root,position,verified:seed%2==0),anchor=h.ai.timing.anchor
            var random=UInt64(seed),generation=0,context="synthetic-O15",oracle=Oracle()
            var lastStamp:Double?
            for stepIndex in 0..<40 {
                random=random &* 6364136223846793005 &+ 1442695040888963407
                let action=stepIndex<2 ? 0:stepIndex==2 ? 15:Int((random>>32)%16)
                var o=h.observation(confidence:[0.8,0.95,1][Int(random%3)])
                var step=0.25,age=0.0,stamp:Double?,valid=true,confident=true
                switch action {
                case 7:o=h.observation(confidence:0.799999);confident=false
                case 8:o.handObstructed=true;valid=false
                case 9:o.handObstructed=nil;valid=false
                case 10:o.lightingBlocked=true;valid=false
                case 11:age = -0.01
                case 12:age=1.5
                case 13:stamp=lastStamp.map{$0-(random%2==0 ? 0:0.01)};step=0.05
                case 14:step=0.61
                case 15:
                    generation+=1
                    if (seed+generation)%2==0 {context="generated-context-\(generation)"}
                    else {h.revokeCamera()}
                    h.ai.laser.observeCamera(hand:false,valid:true,capturedAt:h.clock.now,now:h.clock.now,context:context)
                default:break
                }
                let now=h.clock.now+step,captured=stamp ?? now-age
                oracle.observe(now:now,stamp:captured,valid:valid,confident:confident,generation:generation)
                h.feed(o,step:step,stamp:captured);lastStamp=captured
                check((h.ai.snapshot?.pendingPlacement==false)==oracle.accepted,"seed\(seed) step\(stepIndex) action\(action): acceptance disagrees with independent fresh-witness oracle")
                check(h.ai.snapshot?.moves.map(\.point)==position.points.map{Optional($0)} && h.ai.timing.anchor==anchor && h.ai.timing.blackToPlay,
                      "seed\(seed) step\(stepIndex): observation changed history/clock")
                if oracle.accepted {break}
            }
            // Every rejecting schedule must also retain a route to confirmation.
            for _ in 0..<3 {
                let now=h.clock.now+0.25
                oracle.observe(now:now,stamp:now,valid:true,confident:true,generation:generation)
                h.feed(h.observation())
                check((h.ai.snapshot?.pendingPlacement==false)==oracle.accepted,"seed\(seed): clean recovery disagrees with oracle")
            }
            check(oracle.accepted && h.ai.snapshot?.moves.count==14,"seed\(seed): clean recovery failed")
            h.ai.pause()
        }
        print("\(failures.isEmpty ? "PASS":"FAIL") \(checks) generated O15 controller observation checks; \(failures.count) failures")
        if !failures.isEmpty {exit(1)}
    }
}
