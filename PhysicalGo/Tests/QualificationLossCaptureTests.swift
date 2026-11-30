import Foundation
import CoreGraphics
import ImageIO
import CryptoKit

#if QUALIFICATION_LOSS_STANDALONE
// Standalone runner compiles the actual broker, capture, timestamps and file writer.
// Only unrelated vision type definitions are stubs; full runtime uses real types.
struct ImagePoint:Codable,Equatable {var x:Double;var y:Double}
struct BoardCalibration:Codable,Equatable {
    let size:Int;let corners:[ImagePoint]
    init?(size:Int,corners:[ImagePoint]) {self.size=size;self.corners=corners}
}
struct CameraAnalysisPipeline {
    struct CameraSafety {
        let aligned:BoardCalibration?;let handObstructed:Bool?;let exposureFailure:Bool;let lightingBlocked:Bool?
        var alignmentOutcome:String?=nil;var alignmentRejection:String?=nil
    }
}
#endif

@main struct QualificationLossCaptureTests {
    static func main()throws {
        let fm=FileManager.default,root=fm.temporaryDirectory.appendingPathComponent("qualification-loss-tests-"+UUID().uuidString)
        try fm.createDirectory(at:root,withIntermediateDirectories:true)
        defer {try? fm.removeItem(at:root)}
        var checks=0
        func check(_ v:Bool,_ why:String) {checks+=1;precondition(v,why)}
        let calibration=BoardCalibration(size:19,corners:[.init(x:0.1,y:0.1),.init(x:0.9,y:0.1),.init(x:0.9,y:0.9),.init(x:0.1,y:0.9)])!
        func image(_ red:UInt8)->CGImage {
            let data=Data([red,20,30,255,red,20,30,255,red,20,30,255,red,20,30,255])
            return CGImage(width:2,height:2,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:8,
                space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.premultipliedLast.rawValue),
                provider:CGDataProvider(data:data as CFData)!,decode:nil,shouldInterpolate:false,intent:.defaultIntent)!
        }
        let good=image(40),bad=image(200)
        func broker(_ name:String,_ sink:QualificationLossCapture?)->PhysicalLaserFrameBroker {
            PhysicalLaserFrameBroker(directory:root.appendingPathComponent(name),qualificationLoss:sink)
        }
        func ticket(_ broker:PhysicalLaserFrameBroker,_ context:String="grid")->PhysicalLaserFrameBroker.WorkerTicket {
            let now=ProcessInfo.processInfo.systemUptime
            let frame=broker.frame(capturedAt:now,timestamp:nil,now:now,wall:Date().timeIntervalSince1970)
            return broker.workerTicket(frame:frame,cameraID:"synthetic-camera",context:context,reference:calibration,alignmentNeedsRecovery:false)!
        }
        func safety(_ aligned:Bool=true,_ hand:Bool?=false,_ light:Bool?=false,_ exposure:Bool=false)->CameraAnalysisPipeline.CameraSafety {
            .init(aligned:aligned ? calibration:nil,handObstructed:hand,exposureFailure:exposure,lightingBlocked:light,
                  alignmentOutcome:aligned ? "tracked":"rejected",alignmentRejection:aligned ? nil:"synthetic exact rejection")
        }
        @discardableResult func offer(_ b:PhysicalLaserFrameBroker,_ aligned:Bool=true,_ hand:Bool?=false,_ light:Bool?=false,_ exposure:Bool=false)->PhysicalLaserFrameBroker.WorkerTicket {
            let t=ticket(b);b.offerWorker(aligned ? good:bad,ticket:t,evidence:safety(aligned,hand,light,exposure),inputCalibration:calibration,caller:"test.worker");return t
        }
        func manifest(_ sink:QualificationLossCapture)throws->QualificationLossCapture.Manifest {
            check(sink.waitForTesting(),"capture writer did not finish")
            return try JSONDecoder().decode(QualificationLossCapture.Manifest.self,from:Data(contentsOf:sink.directory.appendingPathComponent("manifest.json")))
        }
        func absent(_ sink:QualificationLossCapture)->Bool { !fm.fileExists(atPath:sink.directory.path) }

        // Baseline gap: ordinary broker retention replaces the failing pixels.
        let legacy=broker("baseline",nil)
        let old=offer(legacy,false);legacy.flushForTesting()
        for _ in 0..<8 {offer(legacy);legacy.flushForTesting()}
        check(!fm.fileExists(atPath:legacy.directory.appendingPathComponent("\(old.frame.streamEpoch)-\(old.frame.frameID).png").path),"baseline did not demonstrate ephemeral image loss")

        let sink=QualificationLossCapture(directory:root),b=broker("candidate",sink)
        offer(b,false,false,nil) // initial unqualified, no prior acceptance
        check(absent(sink),"startup failure consumed evidence")
        let prior=offer(b)
        offer(b,false,true,nil);offer(b,false,nil,nil);offer(b,false,false,true);offer(b,false,false,nil,true)
        check(absent(sink),"hand/unknown/exposure/lighting interruption consumed alignment receipt")
        let failed=offer(b,false,false,nil)
        let m=try manifest(sink)
        check(m.previous.observation.frame==prior.frame && m.rejected.observation.frame==failed.frame,"identity/capture timestamps changed")
        check(m.rejected.observation.verdict.lightingBlocked==nil && m.rejected.observation.verdict.handObstructed==false,"unknown lighting or clear hand relabeled")
        check(m.rejected.observation.inputCalibration==calibration && m.previous.observation.currentCalibration==calibration && m.rejected.observation.currentCalibration==nil,"calibration provenance lost")
        check(m.rejected.observation.verdict.caller=="test.worker" && m.rejected.observation.verdict.alignmentRejection=="synthetic exact rejection","verdict/caller missing")
        for receipt in [m.previous,m.rejected] {
            let bytes=try Data(contentsOf:sink.directory.appendingPathComponent(receipt.file))
            check(SHA256.hash(data:bytes).map {String(format:"%02x",$0)}.joined()==receipt.sha256 && bytes.count==receipt.bytes,"hash/size receipt wrong")
            let decoded=CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithData(bytes as CFData,nil)!,0,nil)!
            check(decoded.dataProvider!.data! as Data == (receipt.file=="previous.png" ? good:bad).dataProvider!.data! as Data,"PNG pixels changed")
        }
        let original=try Data(contentsOf:sink.directory.appendingPathComponent("manifest.json"))
        let json=try JSONSerialization.jsonObject(with:original) as! [String:Any]
        let rejectedJSON=json["rejected"] as! [String:Any]
        let observationJSON=rejectedJSON["observation"] as! [String:Any]
        check((observationJSON["verdict"] as! [String:Any])["lightingBlocked"] is NSNull,"unknown lighting not explicitly null")
        check(m.previous.bytes+m.rejected.bytes+original.count<=32*1024*1024,"total output exceeds cap")
        for _ in 0..<16 {offer(b);offer(b,false,false,nil)}
        b.flushForTesting();check(sink.waitForTesting(),"one shot completion")
        check(try Data(contentsOf:sink.directory.appendingPathComponent("manifest.json"))==original,"churn replaced first loss")
        check(try fm.contentsOfDirectory(atPath:sink.directory.path).count==3,"unbounded tail")

        // Actual broker ordering and epoch fences precede diagnostic admission.
        let scopeSink=QualificationLossCapture(directory:root),scoped=broker("scope",scopeSink)
        let stale=offer(scoped);scoped.resetStream()
        scoped.offerWorker(bad,ticket:stale,evidence:safety(false),inputCalibration:calibration)
        offer(scoped,false,false,nil);check(absent(scopeSink),"old epoch supplied qualification")
        let one=offer(scoped),two=ticket(scoped)
        scoped.offerWorker(good,ticket:two,evidence:safety(),inputCalibration:calibration)
        scoped.offerWorker(bad,ticket:one,evidence:safety(false),inputCalibration:calibration)
        check(absent(scopeSink),"regressed/duplicate source captured")
        let foreign=ticket(scoped,"other-grid")
        scoped.offerWorker(bad,ticket:foreign,evidence:safety(false),inputCalibration:calibration)
        check(absent(scopeSink),"foreign camera context paired")
        let last=offer(scoped,false,false,nil);check(try manifest(scopeSink).rejected.observation.frame==last.frame,"fresh loss not retained after rejected old callbacks")

        let mainSink=QualificationLossCapture(directory:root),main=broker("main",mainSink)
        let before=offer(main),shift=ticket(main)
        main.offerWorker(bad,ticket:shift,evidence:safety(),inputCalibration:calibration)
        main.recordQualificationLoss(bad,ticket:shift,evidence:safety(),inputCalibration:calibration,caller:"analyze.possibleBoardShift",possibleBoardShift:true)
        let mainReceipt=try manifest(mainSink)
        check(mainReceipt.previous.observation.frame==before.frame && mainReceipt.rejected.observation.frame==shift.frame,"main completion paired rejected frame as previous valid")
        check(mainReceipt.rejected.observation.verdict.possibleBoardShift && mainReceipt.rejected.observation.verdict.caller=="analyze.possibleBoardShift","main verdict lost")

        let delayedSink=QualificationLossCapture(directory:root),delayed=broker("delayed-main",delayedSink)
        let oldMain=offer(delayed);offer(delayed)
        delayed.recordQualificationLoss(bad,ticket:oldMain,evidence:safety(),inputCalibration:calibration,caller:"analyze.possibleBoardShift",possibleBoardShift:true)
        check(absent(delayedSink),"old main completion borrowed newer qualification")
        delayed.resetStream()
        delayed.recordQualificationLoss(bad,ticket:oldMain,evidence:safety(),inputCalibration:calibration,caller:"analyze.possibleBoardShift",possibleBoardShift:true)
        check(absent(delayedSink),"revoked main completion retained as current")
        delayed.flushForTesting()

        let unicodeSink=QualificationLossCapture(directory:root),unicode=broker("unicode",unicodeSink)
        offer(unicode)
        let longReason="a"+String(repeating:"\u{301}",count:10000),unicodeTicket=ticket(unicode)
        var unicodeSafety=safety(false,false,nil)
        unicodeSafety.alignmentOutcome=longReason;unicodeSafety.alignmentRejection=longReason
        unicode.offerWorker(bad,ticket:unicodeTicket,evidence:unicodeSafety,inputCalibration:calibration)
        let unicodeReceipt=try manifest(unicodeSink)
        check(unicodeReceipt.rejected.observation.verdict.alignmentOutcome!.unicodeScalars.count==256 &&
              unicodeReceipt.rejected.observation.verdict.alignmentRejection!.unicodeScalars.count==512,"combining grapheme bypassed bounded diagnostic text")
        unicode.flushForTesting()

        // Actual accepted producer keeps publishing while the evidence writer is stalled.
        let entered=DispatchSemaphore(value:0),release=DispatchSemaphore(value:0)
        let blockedSink=QualificationLossCapture(directory:root,encode:{im in entered.signal();release.wait();return QualificationLossCapture.png(im)})
        let live=broker("blocked",blockedSink);offer(live);offer(live,false,false,nil)
        check(entered.wait(timeout:.now()+2) == .success,"writer barrier never entered")
        var latest=offer(live)
        for _ in 0..<100 {latest=offer(live,false,false,nil)}
        live.flushSafetyForTesting()
        let liveSafety=try JSONDecoder().decode(PhysicalLaserFrameBroker.SafetyManifest.self,from:Data(contentsOf:live.directory.appendingPathComponent("safety.json")))
        check(liveSafety.frame==latest.frame && !liveSafety.alignmentValid,"stalled diagnostics blocked/changed actual safety verdict")
        release.signal();release.signal();check(blockedSink.waitForTesting(),"writer barrier did not retire")

        for failure in ["encoder","ENOSPC","partial","budget"] {
            var writes=0,encodes=0
            let failedSink=QualificationLossCapture(directory:root,byteLimit:failure=="budget" ? 1:32*1024*1024,
                encode:{im in encodes+=1;return failure=="encoder" ? nil:QualificationLossCapture.png(im)},
                write:{data,url in writes+=1;if failure=="ENOSPC" || failure=="partial" && writes==2 {throw CocoaError(.fileWriteOutOfSpace)};try data.write(to:url)})
            let producer=broker(failure,failedSink);offer(producer);offer(producer,false,false,nil)
            check(failedSink.waitForTesting(),"failure path blocked")
            let attempted=encodes
            for _ in 0..<10 {offer(producer);offer(producer,false,false,nil)}
            producer.flushSafetyForTesting();check(failedSink.waitForTesting() && encodes==attempted,"failed sink retried unboundedly")
            check(!fm.fileExists(atPath:failedSink.directory.appendingPathComponent("manifest.json").path),"failed capture claimed complete")
            check(writes <= (failure=="partial" ? 2:1),"failed/budgeted capture continued IO")
            producer.flushForTesting()
        }
        for producer in [legacy,b,scoped,main,live] {producer.flushForTesting()}
        print("PASS \(checks) qualification-loss capture checks; actual broker producer, synthetic pixels, no devices")
    }
}
