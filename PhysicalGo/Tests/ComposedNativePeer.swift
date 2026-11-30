import Foundation
import AppKit
import CryptoKit

/// Opt-in JSONL peer for the continuous native/host offline campaign. The real
/// AI and guidance objects persist for this process; no host receipt is invented.
/// Sensor inputs are synthetic observations/2x2 pixels, not vision validation.
@main struct ComposedNativePeer {
    struct Position:Decodable {let points:[Int];let pendingPoint:Int;let blackSeconds:Double;let whiteSeconds:Double}
    final class Clock {
        private let lock=NSLock()
        private var values=(now:1000.0,wall:1800000000.0)
        private var publications=[[String:Any]]()
        var now:Double {lock.lock();defer{lock.unlock()};return values.now}
        var wall:Double {lock.lock();defer{lock.unlock()};return values.wall}
        func set(now:Double,wall:Double) {lock.lock();values=(now,wall);lock.unlock()}
        func record(_ value:[String:Any]) {lock.lock();publications.append(value);lock.unlock()}
        func takePublications()->[[String:Any]] {lock.lock();defer{lock.unlock()};let result=publications;publications=[];return result}
    }
    @MainActor final class Peer {
        final class Activity {var engineRequests=0}
        let root:URL,game:URL,bridge:URL,clock:Clock,ai:PhysicalAI
        let activity:Activity
        let image:CGImage,calibration:BoardCalibration
        var context="composed-board",lastFrame:PhysicalLaserFrameBroker.Frame?
        var held:(frame:PhysicalLaserFrameBroker.Frame,context:String,hand:Bool?,aligned:Bool)?
        var cueTargets=[String](),cueEvents=[[String:Any]](),publishedRequests=0
        private var requestPublications=[[String:Any]]()
        static func object<T:Encodable>(_ value:T)throws->Any {try JSONSerialization.jsonObject(with:JSONEncoder().encode(value),options:.fragmentsAllowed)}
        static func text(_ url:URL)->String? {try? String(contentsOf:url,encoding:.utf8)}
        /// Narrow read-only test reflection. Disk snapshots can race a writer;
        /// this is the exact status payload the real guidance adapter consumed.
        static func consumedStatus(_ laser:PhysicalLaserGuidance)->String? {
            guard let field=Mirror(reflecting:laser).children.first(where:{$0.label=="lastStatusBytes"}) else {
                preconditionFailure("Guidance consumed-status field changed; update the test peer")
            }
            let optional=Mirror(reflecting:field.value)
            precondition(optional.displayStyle == .optional,"Guidance status field type changed")
            guard let value=optional.children.first else {return nil}
            guard let data=value.value as? Data,let text=String(data:data,encoding:.utf8) else {
                preconditionFailure("Guidance consumed invalid status bytes")
            }
            return text
        }
        init(_ command:[String:Any])throws {
            clock=Clock()
            let now=command["now"] as? Double ?? 1000,wall=command["wall"] as? Double ?? 1800000000
            guard now.isFinite,wall.isFinite else {throw Failure("Clock must be finite")}
            clock.set(now:now,wall:wall)
            // No caller-specified live path can enter the peer. Fail if the
            // freshly chosen namespace somehow already exists.
            root=FileManager.default.temporaryDirectory.appendingPathComponent("physical-go-composed-"+UUID().uuidString)
            guard !FileManager.default.fileExists(atPath:root.path) else {throw Failure("Temporary namespace already exists")}
            try FileManager.default.createDirectory(at:root,withIntermediateDirectories:false)
            game=root.appendingPathComponent("game");bridge=root.appendingPathComponent("bridge")
            try FileManager.default.createDirectory(at:game,withIntermediateDirectories:false)
            let fixture=URL(fileURLWithPath:#filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/O15Synthetic/position.json")
            let position=try JSONDecoder().decode(Position.self,from:Data(contentsOf:fixture))
            guard position.points.count==14,position.pendingPoint==99,position.points.last==99 else {throw Failure("O15 fixture mismatch")}
            var saved=PhysicalAI.Snapshot(id:UUID(),settings:PhysicalAISettings(),moves:position.points.enumerated().map {
                .init(point:$0.element,decisionReceivedAtUnix:$0.offset%2==1 ? wall-60:nil)
            },pendingPlacement:true)
            saved.timing=PhysicalAITiming(blackSeconds:position.blackSeconds,whiteSeconds:position.whiteSeconds,blackToPlay:true)
            let player=SGFPlayer();player.load(game:PhysicalAI.game(saved));player.seek(to:13)
            saved.verifiedPosition = .init(cells:player.board.grid.flatMap{$0}.map{$0?.rawValue ?? "empty"},cameraContext:"composed-board")
            try JSONEncoder().encode(saved).write(to:game.appendingPathComponent("current.json"))
            calibration=BoardCalibration(size:19,corners:[.init(x:0.1,y:0.1),.init(x:0.9,y:0.1),.init(x:0.9,y:0.9),.init(x:0.1,y:0.9)])!
            let bitmap=CGContext(data:nil,width:2,height:2,bitsPerComponent:8,bytesPerRow:8,
                space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
            bitmap.setFillColor(CGColor(red:0.6,green:0.5,blue:0.35,alpha:1));bitmap.fill(CGRect(x:0,y:0,width:2,height:2))
            image=bitmap.makeImage()!
            let c=clock
            let frames=PhysicalLaserFrameBroker(directory:bridge.appendingPathComponent("frames"),writeFile:{data,url in
                var output=data
                if ["safety.json","latest.json"].contains(url.lastPathComponent),
                   var payload=try JSONSerialization.jsonObject(with:data) as? [String:Any],
                   let original=payload["publishedAtUnix"] as? Double {
                    let injected=c.wall
                    let before=payload.filter{$0.key != "publishedAtUnix"}
                    payload["publishedAtUnix"]=injected
                    let after=payload.filter{$0.key != "publishedAtUnix"}
                    let beforeBytes=try JSONSerialization.data(withJSONObject:before,options:.sortedKeys)
                    let afterBytes=try JSONSerialization.data(withJSONObject:after,options:.sortedKeys)
                    precondition(beforeBytes==afterBytes,"Synthetic clock adapter changed authority or capture evidence")
                    output=try JSONSerialization.data(withJSONObject:payload,options:.sortedKeys)
                    c.record(["file":url.lastPathComponent,"originalPublishedAtUnix":original,"injectedPublishedAtUnix":injected,"changedFields":["publishedAtUnix"]])
                }
                try EphemeralAtomicFile.write(output,to:url)
            })
            let laser=PhysicalLaserGuidance(directory:bridge,automatic:false,frameBroker:frames,wallTime:{c.wall},uptime:{c.now})
            let activity=Activity();self.activity=activity
            ai=PhysicalAI(directory:game,generate:{_,_ in
                activity.engineRequests+=1
                throw Failure("Synthetic peer does not start another AI move")
            },laser:laser,uptime:{c.now},wallTime:{c.wall})
            laser.onTargetIndicated={ [weak self] target in
                guard let self else {return}
                self.cueTargets.append(target.id)
                self.cueEvents.append(["targetID":target.id,"target":(try? Self.object(target)) ?? NSNull(),
                    "statusJSON":Self.consumedStatus(self.ai.laser) as Any? ?? NSNull(),
                    "now":self.clock.now,"wall":self.clock.wall])
            }
            laser.onRequestPublished={ [weak self] request in
                guard let self else {return}
                self.publishedRequests+=1
                guard let object=(try? Self.object(request)) as? [String:Any] else {
                    preconditionFailure("Published native request could not be encoded")
                }
                self.requestPublications.append(object)
            }
            // Start paused. The orchestrator's enable command begins native
            // OFF/capability negotiation before it resumes this temporary game.
            laser.tick()
        }
        func updateClock(_ command:[String:Any])throws {
            guard let now=command["now"] as? Double,let wall=command["wall"] as? Double,now.isFinite,wall.isFinite else {throw Failure("Every command requires finite now and wall")}
            clock.set(now:now,wall:wall)
        }
        func hand(_ command:[String:Any])->Bool? {command["hand"] is NSNull ? nil:command["hand"] as? Bool ?? false}
        func makeFrame(_ command:[String:Any])->PhysicalLaserFrameBroker.Frame {
            let capture=command["captureAt"] as? Double ?? clock.now,arrival=command["arrivalAt"] as? Double ?? clock.now
            return ai.laser.frames.frame(capturedAt:capture,timestamp:.init(capturedAt:capture,arrivedAt:arrival,source:"cameraPresentation",presentationSeconds:capture),now:clock.now,wall:clock.wall)
        }
        func camera(_ command:[String:Any],publish:Bool=true)throws {
            if let new=command["cameraContext"] as? String,new != context {ai.laser.invalidateCamera();context=new}
            let frame=makeFrame(command),hand=hand(command)
            let aligned=(command["aligned"] as? Bool ?? true) && !(command["lighting"] as? Bool ?? false)
            lastFrame=frame
            if !publish {held=(frame,context,hand,aligned);return}
            ai.laser.noteFrame(frame)
            // Explicit synthetic camera verdict; this exercises the production
            // broker's identity/order fence, publication and PNG transport.
            ai.laser.frames.offer(image,frame:frame,cameraID:"composed-camera",context:context,
                reference:calibration,current:aligned ? calibration:nil,hand:hand,aligned:aligned)
            ai.laser.frames.flushForTesting()
            // Match the worker path: same-frame safety reaches transport before
            // main-owner camera clearance can authorize a new point request.
            ai.laser.observeCamera(hand:hand,valid:aligned,capturedAt:frame.capturedAtUptime,now:clock.now,context:context)
        }
        func observe(_ command:[String:Any])throws {
            if command["newFrame"] as? Bool != false {try camera(command)}
            var cells=command["cells"] as? [String] ?? ai.cells
            if command["cells"]==nil,ai.snapshot?.pendingPlacement==true,command["placed"] as? Bool != true {cells[99]="empty"}
            guard cells.count==361,cells.allSatisfy({Occupancy(rawValue:$0) != nil}) else {throw Failure("Expected361 valid occupancy labels")}
            var o=BoardObservation(readings:cells.enumerated().map{
                .init(row:$0.offset/19,col:$0.offset%19,occupancy:Occupancy(rawValue:$0.element)!,confidence:$0.offset==99 ? command["confidence"] as? Double ?? 1:1,delta:0)
            },size:19)
            if let overrides=command["readings"] as? [[String:Any]] {
                for r in overrides {
                    guard let p=r["point"] as? Int,(0..<361).contains(p),let value=r["occupancy"] as? String,let occupancy=Occupancy(rawValue:value) else {throw Failure("Invalid reading override")}
                    o.readings[p] = .init(row:p/19,col:p%19,occupancy:occupancy,confidence:r["confidence"] as? Double ?? 1,delta:0)
                }
            }
            o.handObstructed=hand(command);o.lightingBlocked=command["lighting"] as? Bool ?? false
            o.capturedAt=command["captureAt"] as? Double ?? lastFrame?.capturedAtUptime ?? clock.now
            o.coveredGridPoints=Set(command["coveredGridPoints"] as? [Int] ?? [])
            ai.consume(o,now:clock.now)
        }
        func execute(_ command:[String:Any])throws {
            try updateClock(command)
            switch command["op"] as? String {
            case "camera":try camera(command)
            case "observe":try observe(command)
            case "hold_frame":try camera(command,publish:false)
            case "late_offer":
                guard let held else {throw Failure("No held frame")}
                ai.laser.frames.offer(image,frame:held.frame,cameraID:"composed-camera",context:held.context,reference:calibration,current:held.aligned ? calibration:nil,hand:held.hand,aligned:held.aligned)
                ai.laser.frames.flushForTesting()
            case "camera_reset":ai.laser.invalidateCamera()
            case "tick":ai.laser.tick() // onHardFault remains the actual AI's installed callback.
            case "enable":ai.laser.setEnabled(command["enabled"] as? Bool ?? true)
            case "standby":ai.laser.setStandbyEnabled(command["enabled"] as? Bool ?? true)
            case "show_again":ai.laser.showAgain()
            case "pause":ai.pause()
            case "resume":ai.resume()
            case "state":break
            case "quit":ai.shutdown();ai.laser.setEnabled(false);ai.laser.frames.flushForTesting()
            default:throw Failure("Unknown operation")
            }
        }
        func reply(_ command:[String:Any],statusBefore:String?)throws->[String:Any] {
            let laser=ai.laser,requestJSON=Self.text(bridge.appendingPathComponent("request.json"))
            let statusAfter=Self.text(bridge.appendingPathComponent("status.json"))
            let brokerSafetyJSON=Self.text(laser.frames.directory.appendingPathComponent("safety.json"))
            let request=requestJSON.flatMap{$0.data(using:.utf8)}.flatMap{try? JSONSerialization.jsonObject(with:$0)}
            var state:[String:Any] = ["producer":laser.producer.uuidString,"sequence":laser.sequence,
                "streamEpoch":laser.frames.streamEpoch.uuidString,"phase":ai.phase.rawValue,"active":ai.active,
                "pendingPlacement":ai.snapshot?.pendingPlacement ?? false,"moveCount":ai.snapshot?.moves.count ?? 0,
                "movePoints":ai.snapshot?.moves.map{$0.point as Any? ?? NSNull()} ?? [],
                "pendingPoint":ai.pendingPoint as Any? ?? NSNull(),"timing":try Self.object(ai.timing),
                "blackElapsed":ai.timing.elapsed(black:true,at:clock.now),"whiteElapsed":ai.timing.elapsed(black:false,at:clock.now),
                "cameraContext":laser.cameraContext as Any? ?? NSNull(),"lifecycle":String(describing:laser.lifecyclePhase),
                "enabled":laser.enabled,"suppressed":laser.suppressed,"standbyEnabled":laser.standbyEnabled,
                "recoveringCamera":laser.recoveringCamera,"gameFaultNeedsRecheck":laser.gameFaultNeedsRecheck,
                "controllerResetRequired":laser.controllerResetRequired,"guidanceInterruption":ai.snapshot?.guidanceInterruption as Any? ?? NSNull(),
                "status":ai.status,"laserMessage":laser.message,"cueCount":cueTargets.count,"cueTargets":cueTargets,
                "cueEvents":cueEvents,
                "engineRequests":activity.engineRequests,
                "publishedRequests":publishedRequests,"now":clock.now,"wall":clock.wall]
            state["frame"]=try lastFrame.map{try Self.object($0)} ?? NSNull()
            state["target"]=try laser.target.map{try Self.object($0)} ?? NSNull()
            state["session"]=ai.snapshot?.id.uuidString ?? ""
            state["gameID"]=ai.snapshot?.id.uuidString ?? ""
            state["moves"]=ai.snapshot?.moves.map{$0.point as Any? ?? NSNull()} ?? []
            let publications=requestPublications;requestPublications=[]
            return ["id":command["id"] ?? NSNull(),"ok":true,"protocolVersion":1,"command":command,"state":state,
                "requestPublications":publications,
                "root":root.path,"bridge":bridge.path,"game":game.path,"cameraID":"composed-camera","width":2,"height":2,
                "calibration":try Self.object(calibration),"request":request ?? NSNull(),"requestJSON":requestJSON as Any? ?? NSNull(),
                "statusJSON":statusBefore as Any? ?? NSNull(),"statusAfterJSON":statusAfter as Any? ?? NSNull(),
                "consumedStatusJSON":Self.consumedStatus(laser) as Any? ?? NSNull(),
                "brokerSafetyJSON":brokerSafetyJSON as Any? ?? NSNull(),
                "brokerSafetySHA256":brokerSafetyJSON.map{SHA256.hash(data:Data($0.utf8)).map{String(format:"%02x",$0)}.joined()} as Any? ?? NSNull(),
                "statusSHA256":statusBefore.map{SHA256.hash(data:Data($0.utf8)).map{String(format:"%02x",$0)}.joined()} as Any? ?? NSNull(),
                "syntheticCameraPublicationClockAdapter":true,"publicationClockAdapters":clock.takePublications()]
        }
    }
    struct Failure:Error,CustomStringConvertible {let description:String;init(_ description:String){self.description=description}}
    @MainActor static func main()throws {
        guard ProcessInfo.processInfo.environment["PHYSICAL_GO_COMPOSED_PEER"]=="1" else {
            print("ComposedNativePeer compiled; JSONL protocol requires PHYSICAL_GO_COMPOSED_PEER=1");return
        }
        NSApplication.shared.setActivationPolicy(.accessory);setbuf(stdout,nil)
        var peer:Peer?
        while let line=readLine() {
            var command=[String:Any]()
            do {
                guard let parsed=try JSONSerialization.jsonObject(with:Data(line.utf8)) as? [String:Any] else {throw Failure("Expected JSON object")}
                command=parsed
                let before=peer.flatMap{Peer.text($0.bridge.appendingPathComponent("status.json"))}
                if command["op"] as? String=="init" {guard peer==nil else {throw Failure("Peer already initialized")};peer=try Peer(command)}
                else {guard let peer else {throw Failure("Initialize first")};try peer.execute(command)}
                // Let actual MainActor tasks (including an unwanted engine
                // request) execute instead of hiding them behind stdin blocking.
                RunLoop.main.run(until:Date().addingTimeInterval(0.001))
                let response=try peer!.reply(command,statusBefore:before)
                print(String(data:try JSONSerialization.data(withJSONObject:response,options:.sortedKeys),encoding:.utf8)!)
                if command["op"] as? String=="quit" {break}
            } catch {
                let response:[String:Any]=["id":command["id"] ?? NSNull(),"ok":false,"error":String(describing:error)]
                print(String(data:try JSONSerialization.data(withJSONObject:response,options:.sortedKeys),encoding:.utf8)!)
            }
        }
    }
}
