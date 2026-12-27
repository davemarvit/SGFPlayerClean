import Foundation
import CryptoKit
import CoreGraphics

@main struct EpochCacheTests {
    static func main() throws {
        let root=FileManager.default.temporaryDirectory.appendingPathComponent("PhysicalGoEpoch-"+UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:root)}
        let output=root.appendingPathComponent("frames")
        let bytes=Data(repeating:255,count:4)
        let oldImage=CGImage(width:2,height:2,bitsPerComponent:8,bitsPerPixel:8,bytesPerRow:2,space:CGColorSpaceCreateDeviceGray(),bitmapInfo:CGBitmapInfo(rawValue:0),provider:CGDataProvider(data:bytes as CFData)!,decode:nil,shouldInterpolate:false,intent:.defaultIntent)!
        let newImage=CGImage(width:2,height:2,bitsPerComponent:8,bitsPerPixel:8,bytesPerRow:2,space:CGColorSpaceCreateDeviceGray(),bitmapInfo:CGBitmapInfo(rawValue:0),provider:CGDataProvider(data:bytes as CFData)!,decode:nil,shouldInterpolate:false,intent:.defaultIntent)!
        let oldBytes=Data("FAKE_ENCODER_OLD_EPOCH".utf8),newBytes=Data("FAKE_ENCODER_NEW_EPOCH".utf8)
        let blocked=DispatchSemaphore(value:0),release=DispatchSemaphore(value:0)
        var encodes=0,checks=0
        func check(_ value:Bool,_ text:String){checks+=1;precondition(value,text)}
        let broker=PhysicalLaserFrameBroker(directory:output,encodeImage:{image in
            encodes+=1
            if encodes==2 {blocked.signal();precondition(release.wait(timeout:.now()+5) == .success,"Test release timed out")}
            return image === oldImage ? oldBytes:newBytes
        })
        let frame1=broker.frame(capturedAt:1,timestamp:nil,now:1,wall:1001)
        broker.prepare(oldImage,frame:frame1);broker.flushForTesting()
        check(encodes==1,"First old-epoch pixels not cached")
        let frame2=broker.frame(capturedAt:2,timestamp:nil,now:2,wall:1002)
        broker.prepare(oldImage,frame:frame2)
        check(blocked.wait(timeout:.now()+5) == .success,"Encoder did not block")
        broker.resetStream() // Cache clear queues behind the currently running drain.
        let fresh=broker.frame(capturedAt:3,timestamp:nil,now:3,wall:1003)
        check(fresh.frameID==frame1.frameID && fresh.streamEpoch != frame1.streamEpoch,"Did not reproduce reused ID after reset")
        broker.offer(newImage,frame:fresh,cameraID:"test",context:"new",reference:nil,current:nil,hand:true,aligned:false)
        release.signal();broker.flushForTesting()
        let path=output.appendingPathComponent("latest.json")
        let manifest=try JSONDecoder().decode(PhysicalLaserFrameBroker.Manifest.self,from:Data(contentsOf:path))
        let published=try Data(contentsOf:output.appendingPathComponent(manifest.imageFile))
        check(manifest.frame==fresh && manifest.handObstructed==true && !manifest.alignmentValid,"New-frame metadata mismatched")
        check(published==newBytes,"New-epoch verdict was attached to old-epoch pixels")
        check(encodes==3,"Expected cache miss/re-encode behavior differs")
        // Existing same-epoch prepared reuse still works.
        let next=broker.frame(capturedAt:4,timestamp:nil,now:4,wall:1004)
        broker.prepare(newImage,frame:next);broker.flushForTesting();let beforeOffer=encodes
        broker.offer(newImage,frame:next,cameraID:"test",context:"new",reference:nil,current:nil,hand:false,aligned:true);broker.flushForTesting()
        check(encodes==beforeOffer,"Same-epoch preparation was not reused")
        let final=try JSONDecoder().decode(PhysicalLaserFrameBroker.Manifest.self,from:Data(contentsOf:path))
        check(final.frame==next && final.handObstructed==false && final.alignmentValid,"Same-frame safety pairing regressed")
        // Startup orphan cleanup happens once, then queue-owned retention
        // keeps four protocol images across subsequent frames and stream resets.
        let retainedRoot=root.appendingPathComponent("retention")
        try FileManager.default.createDirectory(at:retainedRoot,withIntermediateDirectories:true)
        for id in 1...9 {try oldBytes.write(to:retainedRoot.appendingPathComponent("\(UUID())-\(id).png"))}
        let unrelated=retainedRoot.appendingPathComponent("holiday.png")
        try oldBytes.write(to:unrelated)
        let retention=PhysicalLaserFrameBroker(directory:retainedRoot,encodeImage:{_ in newBytes})
        for i in 1...12 {
            if i==7 {retention.resetStream()}
            let f=retention.frame(capturedAt:Double(i),timestamp:nil,now:Double(i),wall:1000+Double(i))
            retention.offer(newImage,frame:f,cameraID:"test",context:"retention",reference:nil,current:nil,hand:false,aligned:true)
            retention.flushForTesting()
            let files=try FileManager.default.contentsOfDirectory(at:retainedRoot,includingPropertiesForKeys:nil)
            check(files.filter{$0.pathExtension=="png" && $0.lastPathComponent != unrelated.lastPathComponent}.count==4,"protocol image retention grew or ignored startup orphans")
            check(FileManager.default.fileExists(atPath:unrelated.path),"cleanup deleted unrelated image")
            let latest=try JSONDecoder().decode(PhysicalLaserFrameBroker.Manifest.self,from:Data(contentsOf:retainedRoot.appendingPathComponent("latest.json")))
            check(latest.frame==f && FileManager.default.fileExists(atPath:retainedRoot.appendingPathComponent(latest.imageFile).path),"manifest references pruned or wrong-epoch pixels")
        }
        // A failed manifest write must leave the old manifest AND its pixels
        // usable. The new image is an orphan and must be removed even though
        // directory-wide cleanup is no longer repeated on every frame.
        let failureRoot=root.appendingPathComponent("failure")
        var failManifest=false
        let failing=PhysicalLaserFrameBroker(directory:failureRoot,encodeImage:{_ in newBytes},writeFile:{data,url in
            if failManifest && url.lastPathComponent=="latest.json" {throw CocoaError(.fileWriteOutOfSpace)}
            try EphemeralAtomicFile.write(data,to:url)
        })
        let firstFrame=failing.frame(capturedAt:1,timestamp:nil,now:1,wall:1001)
        failing.offer(newImage,frame:firstFrame,cameraID:"test",context:"failure",reference:nil,current:nil,hand:false,aligned:true)
        failing.flushForTesting()
        let originalManifest=try Data(contentsOf:failureRoot.appendingPathComponent("latest.json"))
        failManifest=true
        let rejected=failing.frame(capturedAt:2,timestamp:nil,now:2,wall:1002)
        failing.offer(newImage,frame:rejected,cameraID:"test",context:"failure",reference:nil,current:nil,hand:true,aligned:false)
        failing.flushForTesting()
        let remainingManifest=try Data(contentsOf:failureRoot.appendingPathComponent("latest.json"))
        check(remainingManifest==originalManifest,"failed publication changed previous manifest")
        let files=try FileManager.default.contentsOfDirectory(at:failureRoot,includingPropertiesForKeys:nil)
        check(files.filter{$0.pathExtension=="png"}.count==1,"failed manifest left unbounded orphan PNG")
        // A stream reset during an already-written PNG cannot publish its old
        // metadata or leave that cancelled PNG behind.
        let ioRoot=root.appendingPathComponent("io-reset")
        let ioBlocked=DispatchSemaphore(value:0),ioRelease=DispatchSemaphore(value:0)
        var firstPixelWrite=true
        let ioBroker=PhysicalLaserFrameBroker(directory:ioRoot,encodeImage:{_ in newBytes},writeFile:{data,url in
            try EphemeralAtomicFile.write(data,to:url)
            if url.pathExtension=="png",firstPixelWrite {
                firstPixelWrite=false;ioBlocked.signal()
                precondition(ioRelease.wait(timeout:.now()+5) == .success)
            }
        })
        let obsolete=ioBroker.frame(capturedAt:1,timestamp:nil,now:1,wall:1001)
        ioBroker.offer(oldImage,frame:obsolete,cameraID:"test",context:"io-reset",reference:nil,current:nil,hand:false,aligned:true)
        check(ioBlocked.wait(timeout:.now()+5) == .success,"pixel IO barrier not reached")
        let priorImage=ioBroker.fullImageSnapshot()
        check(priorImage?.1==newBytes && priorImage?.2()==true,"Pixels were queued behind their mirror")
        ioBroker.resetStream()
        check(priorImage?.2()==false && ioBroker.fullImageSnapshot()==nil,"Old epoch survived reset")
        let replacement=ioBroker.frame(capturedAt:2,timestamp:nil,now:2,wall:1002)
        ioBroker.offer(newImage,frame:replacement,cameraID:"test",context:"io-reset",reference:nil,current:nil,hand:true,aligned:false)
        let until=ProcessInfo.processInfo.systemUptime+2
        while ioBroker.fullImageSnapshot()==nil && ProcessInfo.processInfo.systemUptime<until {
            Thread.sleep(forTimeInterval:0.001)
        }
        guard let (snapshotBytes,_,valid)=ioBroker.fullImageSnapshot() else {fatalError("Awaited disk after reset")}
        let immediate=try JSONDecoder().decode(PhysicalLaserFrameBroker.Manifest.self,from:snapshotBytes)
        check(immediate.frame==replacement && immediate.handObstructed==true && !immediate.alignmentValid,
              "Latest full image lost its verdict")
        ioRelease.signal();ioBroker.flushForTesting()
        let mirrored=try Data(contentsOf:ioRoot.appendingPathComponent("latest.json"))
        check(snapshotBytes==mirrored,"The mirror retimed an exposure")
        ioBroker.setBulkImagePublication(false,capturedAfterUptime:0)
        ioBroker.setBulkImagePublication(true,capturedAfterUptime:3)
        check(!valid() && ioBroker.fullImageSnapshot()==nil,"Old image survived re-enable")
        let current=try JSONDecoder().decode(PhysicalLaserFrameBroker.Manifest.self,from:Data(contentsOf:ioRoot.appendingPathComponent("latest.json")))
        check(current.frame==replacement && current.handObstructed==true,"reset during pixel IO published obsolete verdict")
        check(!FileManager.default.fileExists(atPath:ioRoot.appendingPathComponent("\(obsolete.streamEpoch)-\(obsolete.frameID).png").path),"cancelled PNG leaked")
        let boardDir = root.appendingPathComponent("board")
        var boardTime = 42.5, dropManifest = false
        let boardBroker = PhysicalLaserFrameBroker(directory:boardDir,qualificationLoss:nil,boardNow:{boardTime},
            writeFile:{data,url in
                if dropManifest && url.lastPathComponent == "board.json" {throw CocoaError(.fileWriteOutOfSpace)}
                try EphemeralAtomicFile.write(data,to:url)
            })
        let grid = BoardCalibration(size:9,corners:[.init(x:0.1,y:0.1),.init(x:0.9,y:0.1),
            .init(x:0.9,y:0.9),.init(x:0.1,y:0.9)])!
        var raw = BoardObservation(readings:(0..<81).map {
            .init(row:$0/9,col:$0%9,occupancy:$0==0 ? .white:.empty,confidence:0.93,delta:0.24)
        },size:9)
        let shape = StoneFootprint(row:0,col:0,center:.init(x:0.03,y:0.07),radiusCol:0.48,radiusRow:0.49,quality:0.97)
        raw.footprints = [shape];raw.placementFits = [shape]
        var adapted = raw;adapted.readings[0] = .init(row:0,col:0,occupancy:.uncertain,confidence:0,delta:0)
        func capture(_ age:Double = 0.4, recovering:Bool = false)->PhysicalLaserFrameBroker.WorkerTicket {
            let t=boardTime-age
            let stamp=CameraFrameTimestamp(capturedAt:t,arrivedAt:t+0.01,source:"cameraPresentation",presentationSeconds:t)
            let f=boardBroker.frame(capturedAt:t,timestamp:stamp,now:boardTime,wall:1_000+boardTime)
            return boardBroker.workerTicket(frame:f,cameraID:"synthetic",context:"grid",reference:grid,alignmentNeedsRecovery:recovering)!
        }
        func emit(_ ticket:PhysicalLaserFrameBroker.WorkerTicket, hand:Bool? = false, shifted:Bool = false,
                  aligned:Bool = true, litFailure:Bool = false, timestampOffset:Double = 0,
                  printed:CameraAnalysisPipeline.PrintedGridCheck = .optional) {
            let t=ticket.frame.capturedAtUptime+timestampOffset
            let input=CameraAnalysisPipeline.Input(target:newImage,calibration:grid,threshold:0.13,reference:nil,
                referenceCalibration:grid,straighten:false,longAxisRows:false,checkStoneAspect:false,previousStoneCount:0,
                pendingAxis:nil,trackingAnchor:nil,alignmentExpected:[],checkAlignment:true,trackingState:EstablishedStoneTracker(),
                trackingExpected:[],trackingContext:"grid",trackingManualPoints:[],trackingFresh:true,trackingTime:t,
                checkHands:true,printedGridCheck:printed,originalCaptureUptime:t)
            let output=CameraAnalysisPipeline.Output(handPose:nil,handObstructed:hand,handOutline:nil,handTracking:HandOutlineTracker(),
                frame:nil,exposureFailure:litFailure,alignmentReport:[:],aligned:aligned ? grid:nil,result:adapted,
                trackedObservation:adapted,trackingResult:EstablishedStoneTracker(),stoneAspect:nil,applyAspect:false,
                geometry:nil,corrected:nil,emptyLighting:KnownEmptyLighting(),rawResult:raw,preparedReferenceBytes:0,
                safetyMovementDetected:shifted)
            boardBroker.offerBoard(input,ticket:ticket,analysis:output)
            boardBroker.flushForTesting()
        }
        let boardFile=boardDir.appendingPathComponent("board.json")
        func readBoard() throws -> PhysicalLaserFrameBroker.Manifest {
            try JSONDecoder().decode(PhysicalLaserFrameBroker.Manifest.self,from:Data(contentsOf:boardFile))
        }
        let ticket = capture()
        // The optical lane has advanced beyond this full worker. Publishing
        // its original 400 ms-old analysis must never renew either safety lane.
        let fast = capture(0.02)
        boardBroker.offer(oldImage,frame:fast.frame,cameraID:"synthetic",context:"grid",reference:grid,current:grid,hand:false,aligned:true)
        boardBroker.flushForTesting()
        let safetyURL=boardDir.appendingPathComponent("safety.json"),latestURL=boardDir.appendingPathComponent("latest.json")
        let safetyBytes=try Data(contentsOf:safetyURL),latestBytes=try Data(contentsOf:latestURL)
        emit(ticket)
        let board=try readBoard(),analysis=board.boardAnalysis!
        let pixels=try Data(contentsOf:boardDir.appendingPathComponent(board.imageFile))
        check(board.frame == ticket.frame && analysis.frame == ticket.frame && board.currentCalibration == grid &&
              board.referenceCalibration == grid && board.cameraID == "synthetic" && board.cameraContext == "grid",
              "Original capture identity or calibration changed")
        check(analysis.schemaVersion == 1 && analysis.readings == raw.readings && analysis.footprints == [shape] &&
              analysis.placementFits == [shape],"Did not publish original raw detector output")
        check(board.imageFile == "board-\(ticket.frame.streamEpoch)-\(ticket.frame.frameID).png" &&
              pixels.starts(with:[137,80,78,71,13,10,26,10]) &&
              analysis.imageSHA256 == SHA256.hash(data:pixels).map {String(format:"%02x",$0)}.joined(),
              "Analysis not bound to exact published PNG bytes")
        let firstBoardBytes=try Data(contentsOf:boardFile)
        emit(capture(),hand:true);emit(capture(),hand:nil);emit(capture(),shifted:true);emit(capture(),aligned:false)
        emit(capture(),litFailure:true);emit(capture(),timestampOffset:0.1);emit(capture(),printed:.required)
        emit(capture(1.5));emit(capture(-0.1));emit(capture(recovering:true))
        adapted.lightingBlocked=true;emit(capture());adapted.lightingBlocked=false
        raw.lightingBlocked=true;emit(capture());raw.lightingBlocked=false
        dropManifest=true;emit(capture());dropManifest=false
        check(try Data(contentsOf:latestURL)==latestBytes,"Board publication replaced independent fast optics")
        let obsoleteBoard = capture()
        boardBroker.resetStream();emit(obsoleteBoard)
        check(try Data(contentsOf:boardFile)==firstBoardBytes && Data(contentsOf:boardDir.appendingPathComponent(board.imageFile))==pixels,
              "Invalid evidence or a manifest failure replaced the usable pair")
        check(try Data(contentsOf:safetyURL)==safetyBytes,"Board publication altered independent safety")
        // The ordinary broker retires latest.json on reset; before resetting it
        // contained only the independent fast exposure and no board data.
        let fastMetadata=try JSONDecoder().decode(PhysicalLaserFrameBroker.Manifest.self,from:latestBytes)
        check(fastMetadata.frame == fast.frame && fastMetadata.boardAnalysis == nil,"Board payload leaked into fast optical IPC")
        for _ in 0..<5 {boardTime+=0.1;emit(capture())}
        let currentBoard=try readBoard(),boardFiles=try FileManager.default.contentsOfDirectory(at:boardDir,includingPropertiesForKeys:nil)
        check(currentBoard.frame.streamEpoch == boardBroker.streamEpoch && boardFiles.filter {
            $0.pathExtension == "png" && $0.lastPathComponent.hasPrefix("board-")
        }.count == 3,"Board retention or epoch reset failed")
        print("PASS",checks,"broker epoch/cache checks with actual app types")
    }
}
