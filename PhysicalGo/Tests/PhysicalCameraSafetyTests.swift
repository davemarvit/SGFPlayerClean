import Foundation
import CoreGraphics

@main struct PhysicalCameraSafetyTests {
    static func main() throws {
        let root=FileManager.default.temporaryDirectory.appendingPathComponent("PhysicalGoSafety-"+UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:root)}
        let bytes=Data(repeating:255,count:4)
        let image=CGImage(width:2,height:2,bitsPerComponent:8,bitsPerPixel:8,bytesPerRow:2,
            space:CGColorSpaceCreateDeviceGray(),bitmapInfo:CGBitmapInfo(rawValue:0),
            provider:CGDataProvider(data:bytes as CFData)!,decode:nil,shouldInterpolate:false,intent:.defaultIntent)!
        var checks=0
        func check(_ condition:Bool,_ label:String) {checks+=1;precondition(condition,label)}
        do {
            var work=LatestSafetyWork<Int>()
            var active=work.offer(0,capturedAt:0)!
            var completed=[Int]()
            // At 30 Hz a 50 ms job must finish even when one or two
            // replacements arrive. The next job starts at completion.
            for tick in 1...60 {
                if tick%2==0 {
                    check(work.offer(tick/2,capturedAt:Double(tick)/60)==nil,"Preempted active check")
                }
                if tick%3==0 {
                    completed.append(active.1)
                    let previous=active.0
                    active=work.finished(previous)!
                    check(active.1==tick/2,"Did not consume newest pending exposure")
                    check(work.finished(previous)==nil,"Repeated completion advanced capture")
                }
            }
            check(completed.count==20 && completed.prefix(4)==[0,1,3,4],"Starvation or backlog")
            check(work.offer(-1,capturedAt:0.5)==nil,"Time reversal")
            check(work.offer(-1,capturedAt:.nan)==nil,"Invalid capture")
            work.reset()
            let next=work.offer(31,capturedAt:0)!
            check(work.offer(32,capturedAt:1)==nil && work.finished(active.0)==nil,"Prior scope released new job")
            check(work.finished(next.0)?.1==32,"Prior scope displaced new job")
            let stamp=CameraFrameTimestamp(capturedAt:0,arrivedAt:0.05,source:"cameraPresentation",
                                           presentationSeconds:0,capturedAtUnix:0)
            check(CameraCapture.freshStationary(stamp,now:0.249,wall:0.249),"Fresh dual clock")
            for (mono,wall) in [(0.250,0.249),(0.249,0.250),(-0.01,0.1),(0.1,-0.01)] {
                check(!CameraCapture.freshStationary(stamp,now:mono,wall:wall),"Invalid age accepted")
            }
            let blank=CGContext(data:nil,width:1920,height:1080,bitsPerComponent:8,bytesPerRow:1920,
                                space:CGColorSpaceCreateDeviceGray(),bitmapInfo:0)!
            blank.clear(CGRect(x:0,y:0,width:1920,height:1080))
            for index in 0...2 {
                if index>0 {
                    blank.setFillColor(gray:1,alpha:1)
                    for x in stride(from:0,to:1920,by:24) {
                        blank.fill(CGRect(x:x,y:index==1 ? 100:480,width:12,height:120))
                    }
                }
                let photo=blank.makeImage()!
                let original=CameraFeedHealth.Sample.measure(photo)!
                let fast=CameraFeedHealth.Sample.measure(photo,allowPartialProof:true)!
                check(original.fingerprint==fast.fingerprint && original.severelyBlurred==fast.severelyBlurred &&
                      fast.severelyBlurred==(index==0),"Detail proof changed feed decision")
                var baseline=CameraFeedHealth(),approach=CameraFeedHealth()
                for step in 0...20 {
                    let a=baseline.observe(original,at:Double(step)/10)
                    let b=approach.observe(fast,at:Double(step)/10)
                    check(a.usable==b.usable && a.reconnectReason==b.reconnectReason && a.distinct==b.distinct,
                          "Approach changed frozen/blur supervision")
                }
                check(index==2 ? fast.edgeFraction<original.edgeFraction : fast.edgeFraction==original.edgeFraction,
                      "Detail fallback or lower bound missing")
            }
        }
        do {
            let gate=PlacementRecognition(),epoch=UUID(),game=UUID()
            let context=PlacementRecognition.Context(game:game,setup:"test",revision:1,reference:UUID(),
                cells:Array(repeating:Occupancy.empty,count:361))
            let grid=BoardCalibration(size:19,corners:[.init(x:0.1,y:0.1),.init(x:0.9,y:0.1),
                .init(x:0.9,y:0.9),.init(x:0.1,y:0.9)])!
            let scope=VerifiedDotMonitor.Scope(target:.init(source:"ai",session:game,moveNumber:177,
                size:19,row:12,col:10,black:true,decisionReceivedAtUnix:1797761488.337195),
                sequence:7,epoch:epoch,context:"board")
            func input(_ id:Int,changed:Bool=false,hand:Bool=false,standby:Bool=false,proof:Int?=2,
                       age:Double=0.06,timeout:Bool=false,shift:Bool=false,busy:Bool=false)->Bool {
                let t=Double(id)/10
                let f=PhysicalLaserFrameBroker.Frame(streamEpoch:epoch,frameID:UInt64(id),capturedAtUptime:t,
                    arrivedAtUptime:t+0.03,capturedAtUnix:100+t,timestampSource:"cameraPresentation",presentationSeconds:t)
                var px=Array(repeating:UInt8(120),count:320*240)
                if !standby {for y in 148..<156 {for x in 170..<178 {px[320*y+x]=255}}}
                if changed {for y in 32..<48 {for x in 32..<48 {px[320*y+x]=156}}}
                var evidence=CameraAnalysisPipeline.CameraSafety(aligned:grid,handObstructed:timeout || busy ? nil:hand,exposureFailure:false,lightingBlocked:false)
                evidence.lightweightHeartbeat=true;evidence.heartbeatDetail="stationary_scene"
                evidence.possibleBoardShift=shift
                if timeout {evidence.poseUnavailable = .poseTimeout}
                if busy {evidence.poseUnavailable = .poseSlotBusy}
                gate.observe(f,context:context,image:GrayFrame(width:320,height:240,pixels:px),safety:evidence)
                var ticket=PhysicalLaserFrameBroker.WorkerTicket(frame:f,cameraID:"board",context:"board",
                    reference:grid,alignmentNeedsRecovery:false,capturedAfterUptime:0)
                ticket.darkStandby=standby
                if !standby {
                    ticket.placementScope=scope;ticket.stationaryCueSequence=7
                    ticket.placementProof=proof.map{.init(id:UInt64($0),capturedAt:Double($0)/10)}
                }
                return gate.quiet(ticket,context:context,point:238,now:t+age,wall:100+t+age)
            }
            check(!input(1,standby:true),"Standby needs recognition")
            check(!input(2,proof:nil),"Await exact optical proof")
            check(input(3),"Two fixed references did not suppress a quiet full job")
            check(!input(4,changed:true),"Missed off-target addition")
            check(!input(5,changed:true,proof:4),"Renewal learned a changed board")
            check(input(6),"Fixed original lit reference lost")
            check(!input(7,hand:true),"Hand retained omission")
            check(!input(8),"Interrupted reference reused")
            check(!input(9,standby:true) && !input(10,proof:nil),"Dark and lit setup")
            check(!input(11,proof:10,age:0.25),"Stale frame skipped recognition")
            gate.invalidate()
            check(!input(12,proof:10),"Retired originals accepted")
            check(!input(13,standby:true) && !input(14,proof:nil) && input(15,proof:14),"Missing second pair")
            check(!input(16,proof:14,timeout:true),"Timeout provided a current sample")
            check(input(17,proof:14),"Timeout destroyed both fixed references")
            check(!input(18,proof:14,timeout:true) && !input(19,proof:14,busy:true),"Repeated unknown skipped recognition")
            check(!input(20,changed:true,proof:14),"Changed scene hidden after timeout")
            check(input(21,proof:14),"Recovery moved the reference")
            check(!input(22,proof:14,timeout:true,shift:true) && !input(23,proof:14),"Shift survived as timeout")
            check(!input(24,standby:true) && !input(25,proof:nil) && input(26,proof:25),"Missing third pair")
            check(!input(27,proof:nil,timeout:true) && !input(28,proof:25),"Missing proof preserved quiet authority")
        }
        func frame(_ broker:PhysicalLaserFrameBroker)->PhysicalLaserFrameBroker.Frame {
            let now=ProcessInfo.processInfo.systemUptime
            let timestamp=CameraFrameTimestamp(capturedAt:now,arrivedAt:now,source:"cameraPresentation",presentationSeconds:now)
            return broker.frame(capturedAt:now,timestamp:timestamp,now:now,wall:Date().timeIntervalSince1970)
        }
        func offer(_ broker:PhysicalLaserFrameBroker,_ f:PhysicalLaserFrameBroker.Frame,hand:Bool?=false,aligned:Bool=true) {
            broker.offer(image,frame:f,cameraID:"test",context:"test-context",reference:nil,current:nil,hand:hand,aligned:aligned)
        }
        func safety(_ folder:URL)throws->PhysicalLaserFrameBroker.SafetyManifest {
            try JSONDecoder().decode(PhysicalLaserFrameBroker.SafetyManifest.self,from:Data(contentsOf:folder.appendingPathComponent("safety.json")))
        }
        // Neither compression nor pixel writes may hold up new clearance or
        // obstruction evidence. The optical manifest still waits for its pixels.
        for stage in ["encode","pixels"] {
            let folder=root.appendingPathComponent(stage)
            let blocked=DispatchSemaphore(value:0),release=DispatchSemaphore(value:0)
            var blockedOnce=false
            func block() {
                if !blockedOnce {blockedOnce=true;blocked.signal();precondition(release.wait(timeout:.now()+10) == .success)}
            }
            let broker=PhysicalLaserFrameBroker(directory:folder,encodeImage:{_ in
                if stage=="encode" {block()};return Data("pixels".utf8)
            },writeFile:{data,url in
                if stage=="pixels" && url.pathExtension=="png" {block()}
                try EphemeralAtomicFile.write(data,to:url)
            })
            let first=frame(broker)
            let receipt=PhysicalLaserFrameBroker.StationaryDot(sequence:15,referenceFrame:first.frameID,
                referenceUptime:first.capturedAtUptime)
            broker.setDotLookup { _,_,_ in receipt }
            offer(broker,first)
            check(blocked.wait(timeout:.now()+5) == .success,"missing image stall")
            broker.flushSafetyForTesting()
            check(try safety(folder).frame==first,"safety waits for image")
            check(try safety(folder).stationaryDot==nil,"Clear frames must not carry a wait exception")
            check(!FileManager.default.fileExists(atPath:folder.appendingPathComponent("latest.json").path),"image published without pixels")
            Thread.sleep(forTimeInterval:0.7) // Image stall outlasts gameplay's 600 ms budget.
            let hand=frame(broker);offer(broker,hand,hand:true);broker.flushSafetyForTesting()
            let current=try safety(folder)
            check(current.frame==hand && current.handObstructed==true,"fresh hand blocked by image IO")
            check(current.frame.capturedAtUptime==hand.capturedAtUptime,"capture time renewed")
            release.signal();broker.flushForTesting()
            let optical=try JSONDecoder().decode(PhysicalLaserFrameBroker.Manifest.self,from:Data(contentsOf:folder.appendingPathComponent("latest.json")))
            check(optical.frame==hand && optical.handObstructed==true,"optical verdict borrowed from another frame")
            check(current.stationaryDot==receipt && optical.stationaryDot==receipt,"Same scoped wait in both manifests")
            for verdict in [true,nil] as [Bool?] {
                offer(broker,frame(broker),hand:verdict,aligned:verdict==nil)
                broker.flushSafetyForTesting()
                check(try safety(folder).stationaryDot==nil,"Invalid alignment or hand unknown cannot enter wait")
            }
            broker.flushForTesting()
        }
        // A blocked safety write permits only one newest pending message. A
        // reset fences queued observations; it does not wait on the filesystem.
        let coalesced=root.appendingPathComponent("coalesced")
        let blocked=DispatchSemaphore(value:0),release=DispatchSemaphore(value:0)
        var safetyWrites=0
        let broker=PhysicalLaserFrameBroker(directory:coalesced,encodeImage:{_ in Data("pixels".utf8)},writeFile:{data,url in
            if url.lastPathComponent=="safety.json" {
                safetyWrites+=1
                if safetyWrites==1 {blocked.signal();precondition(release.wait(timeout:.now()+10) == .success)}
            }
            try EphemeralAtomicFile.write(data,to:url)
        })
        let clearLive=DispatchSemaphore(value:0),handLive=DispatchSemaphore(value:0)
        let resetLive=DispatchSemaphore(value:0)
        var liveHand:PhysicalLaserFrameBroker.SafetyManifest?
        var resetBytes:Data?
        broker.setLiveSafetyPublisher { bytes in
            let observation=try! JSONDecoder().decode(PhysicalLaserFrameBroker.SafetyManifest.self,from:bytes)
            if observation.frame.frameID==2 && observation.handObstructed==false {clearLive.signal()}
            if observation.handObstructed==true {
                liveHand=observation
                handLive.signal()
            }
            if !observation.alignmentValid {
                resetBytes=bytes
                resetLive.signal()
            }
        }
        let old=frame(broker);offer(broker,old)
        check(blocked.wait(timeout:.now()+5) == .success,"safety stall not reached")
        offer(broker,frame(broker))
        check(clearLive.wait(timeout:.now()+2) == .success,"live clearance waited for safety.json")
        let obstructed=frame(broker)
        offer(broker,obstructed,hand:true)
        check(handLive.wait(timeout:.now()+2) == .success,"live hand waited for safety.json")
        check(liveHand?.frame==obstructed,"live hand lost original capture clocks")
        for _ in 0..<100 {offer(broker,frame(broker))}
        broker.resetStream()
        let newest=frame(broker);offer(broker,newest,hand:nil,aligned:false)
        offer(broker,old) // A late callback from the old epoch cannot replace it.
        check(resetLive.wait(timeout:.now()+2) == .success,"new epoch waited for retired mirror")
        release.signal();broker.flushForTesting()
        let final=try safety(coalesced)
        check(safetyWrites==2,"unbounded safety write backlog")
        check(final.frame==newest && final.handObstructed==nil && !final.alignmentValid,"reset or unknown verdict lost")
        let original=try Data(contentsOf:coalesced.appendingPathComponent("safety.json"))
        check(original==resetBytes,"disk copy changed live observation or publication time")
        offer(broker,newest,hand:false,aligned:true);broker.flushForTesting()
        check(try Data(contentsOf:coalesced.appendingPathComponent("safety.json"))==original,"duplicate mutated immutable observation")
        // Failed new safety writes leave original timestamps; fresh optical
        // publication is deliberately NOT fallback authority for the host.
        let failure=root.appendingPathComponent("failure")
        var fail=false
        let failing=PhysicalLaserFrameBroker(directory:failure,writeFile:{data,url in
            if fail && url.lastPathComponent=="safety.json" {throw CocoaError(.fileWriteOutOfSpace)}
            try EphemeralAtomicFile.write(data,to:url)
        })
        offer(failing,frame(failing));failing.flushForTesting()
        let before=try Data(contentsOf:failure.appendingPathComponent("safety.json"))
        fail=true;let rejected=frame(failing);offer(failing,rejected,hand:true);failing.flushForTesting()
        check(try Data(contentsOf:failure.appendingPathComponent("safety.json"))==before,"failed write renewed safety")
        let latest=try JSONDecoder().decode(PhysicalLaserFrameBroker.Manifest.self,from:Data(contentsOf:failure.appendingPathComponent("latest.json")))
        check(latest.frame==rejected,"safety writer blocked independent pixels")
        // Export literal production Swift messages for Python contract checks.
        if let path=ProcessInfo.processInfo.environment["PHYSICAL_GO_SAFETY_FIXTURES"] {
            let exports=URL(fileURLWithPath:path,isDirectory:true)
            for (name,hand,aligned) in [("clear",false as Bool?,true),("hand",true as Bool?,true),
                                       ("unknown",nil as Bool?,true),("misaligned",false as Bool?,false),
                                       ("stationary",true as Bool?,true)] {
                let folder=exports.appendingPathComponent(name)
                let exporting=PhysicalLaserFrameBroker(directory:folder)
                if name=="stationary" {
                    let prior=frame(exporting)
                    exporting.setDotLookup { _,_,_ in .init(sequence:17,referenceFrame:prior.frameID,
                                                         referenceUptime:prior.capturedAtUptime) }
                }
                let f=frame(exporting);offer(exporting,f,hand:hand,aligned:aligned);exporting.flushForTesting()
                let m=try safety(folder)
                check(m.frame==f && m.schemaVersion==2 && m.kind=="cameraSafety","bad production wire export")
                let raw=try JSONSerialization.jsonObject(with:Data(contentsOf:folder.appendingPathComponent("safety.json"))) as! [String:Any]
                check(raw["imageFile"]==nil && raw["encoding"]==nil,"safety message pretends to contain pixels")
            }
        }
        print("PASS",checks,"independent camera safety delivery checks")
    }
}
