import Foundation
import ImageIO

@main struct ReferencePreparationTests {
    @MainActor static func main() async throws {
        var checks=0
        func check(_ ok:Bool,_ why:String) {checks+=1;precondition(ok,why)}
        func same(_ a:BoardChroma?,_ b:BoardChroma?)->Bool {a?.red==b?.red && a?.green==b?.green}
        var seed:UInt64=123456789
        func byte()->UInt8 {seed=seed &* 6364136223846793005 &+ 1;return UInt8(truncatingIfNeeded:seed>>32)}
        for (width,height) in [(1,1),(1,11),(13,1),(2,2),(3,3),(17,23),(64,45)] {
            for color in [false,true] {
                let pixels=(0..<width*height).map{_ in byte()}
                let rgba=color ? (0..<width*height*4).map{_ in byte()}:nil
                let raw=GrayFrame(width:width,height:height,pixels:pixels,colorBytes:rgba)
                let prepared=raw.preparingPatchSamples()
                check(raw.preparedPatchBytes==0 && prepared.patchIdentity==raw.patchIdentity,"Preparation mutated the source or lost its identity")
                check(prepared.preparedPatchBytes==width*height*(color ? 8:2),"Reference cache size is wrong")
                var points=[ImagePoint(x:0,y:0),.init(x:1,y:1),.init(x:-0.01,y:0),.init(x:1.01,y:1),.init(x:.nan,y:0),.init(x:0,y:.infinity)]
                for y in 0..<height {for x in 0..<width {points.append(.init(x:Double(x)/Double(max(1,width-1)),y:Double(y)/Double(max(1,height-1))))}}
                for _ in 0..<500 {points.append(.init(x:Double(byte())/255,y:Double(byte())/255))}
                for point in points {
                    check(raw.patchMean(point)==prepared.patchMean(point),"Prepared luminance differs at a pixel, edge, or invalid coordinate")
                    check(same(raw.patchColor(point),prepared.patchColor(point)),"Prepared chroma differs at a pixel, edge, or invalid coordinate")
                }
                let scaled=prepared.scaledLuminance(by:0.8),adjusted=prepared.adjustedLuminance(.init(constant:1.05,x:0.02,y:-0.01,residual:0))
                check(scaled.patchIdentity != raw.patchIdentity && scaled.preparedPatchBytes==0,"Luminance scaling reused stale reference sums")
                check(adjusted.patchIdentity != raw.patchIdentity && adjusted.preparedPatchBytes==0,"Lighting adjustment reused stale reference sums")
                check(raw.preparingPatchSamples().preparingPatchSamples().preparedPatchBytes==prepared.preparedPatchBytes,"Repeated preparation duplicated cache storage")
            }
        }
        for level in [UInt8(0),10,30,31,255] {
            let raw=GrayFrame(width:3,height:3,pixels:Array(repeating:level,count:9),colorBytes:Array(repeating:level,count:36))
            let prepared=raw.preparingPatchSamples()
            check(same(raw.patchColor(.init(x:0.5,y:0.5)),prepared.patchColor(.init(x:0.5,y:0.5))),"Dark-color rejection boundary changed")
        }
        let large=GrayFrame(width:4_194_305,height:1,pixels:Array(repeating:127,count:4_194_305))
        check(large.preparingPatchSamples().preparedPatchBytes==0,"Optional reference cache exceeded its memory limit")
        let wide=GrayFrame(width:4097,height:1,pixels:(0..<4097).map{UInt8(truncatingIfNeeded:$0)})
        var checkpoints=0
        let cancelled=wide.preparingPatchSamples(while:{
            checkpoints+=1
            return checkpoints<4
        })
        check(cancelled==nil && checkpoints==4 && wide.preparedPatchBytes==0,
              "Preparation ignored cancellation within a wide scanline or exposed incomplete sums")
        let preparedWide=wide.preparingPatchSamples()
        for x in [0,1023,1024,1025,4095,4096] {
            let point=ImagePoint(x:Double(x)/4096,y:0)
            check(wide.patchMean(point)==preparedWide.patchMean(point),"Preparation changed a sum across scanline chunks")
        }

        struct Meta:Decodable {let calibration:BoardCalibration,referenceCalibration:BoardCalibration;let threshold:Double}
        let fixture=URL(fileURLWithPath:"PhysicalGo/Tests/Fixtures/A18HandOutline")
        let meta=try JSONDecoder().decode(Meta.self,from:Data(contentsOf:fixture.appendingPathComponent("sample.json")))
        func photo(_ name:String)->CGImage {CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(fixture.appendingPathComponent(name) as CFURL,nil)!,0,nil)!}
        let target=photo("after.png"),reference=GrayFrame(image:photo("reference.png"))!
        let pipeline=CameraAnalysisPipeline()
        func input(_ reference:GrayFrame?)->CameraAnalysisPipeline.Input {
            .init(target:target,calibration:meta.calibration,threshold:meta.threshold,reference:reference,
                referenceCalibration:meta.referenceCalibration,straighten:false,longAxisRows:false,checkStoneAspect:false,
                previousStoneCount:0,pendingAxis:nil,trackingAnchor:nil,alignmentExpected:[],checkAlignment:false,
                trackingState:EstablishedStoneTracker(),trackingExpected:[],trackingContext:"prepared reference test",
                trackingManualPoints:[],trackingFresh:true,trackingTime:ProcessInfo.processInfo.systemUptime)
        }
        func submit(_ ref:GrayFrame?,using worker:CameraAnalysisPipeline?=nil) async -> CameraAnalysisPipeline.Output {
            await withCheckedContinuation { continuation in
                (worker ?? pipeline).submit(input(ref)) {continuation.resume(returning:$0)}
            }
        }
        func waitUntilPrepared(_ worker:CameraAnalysisPipeline,_ ref:GrayFrame) async throws ->Bool {
            for _ in 0..<100 {
                if worker.referencePreparedForTesting(ref.patchIdentity) {return true}
                try await Task.sleep(nanoseconds:20_000_000)
            }
            return false
        }
        func evidence(_ view:BoardObservation?)throws->Data {
            let view=view!,encoder=JSONEncoder();encoder.outputFormatting=[.sortedKeys]
            return try encoder.encode(view.readings)+encoder.encode(view.footprints)+encoder.encode(view.placementFits)+encoder.encode(view.centeringEvidence)
        }
        let direct=try evidence(CameraAnalysisPipeline.process(input(reference)).result)
        let first=await submit(reference)
        check(try first.preparedReferenceBytes==0 && (evidence(first.result))==direct,"Cold reference preparation delayed or changed the first result")
        var warm=first
        for _ in 0..<40 where warm.preparedReferenceBytes==0 {
            try await Task.sleep(nanoseconds:20_000_000);warm=await submit(reference)
        }
        check(try warm.preparedReferenceBytes>0 && (evidence(warm.result))==direct,"Background-prepared reference was unavailable or changed recognition")
        let changed=reference.scaledLuminance(by:0.9)
        let expectedChanged=try evidence(CameraAnalysisPipeline.process(input(changed)).result)
        var replacement=await submit(changed)
        check(try replacement.preparedReferenceBytes==0 && (evidence(replacement.result))==expectedChanged,"A replacement reference reused stale cached pixels")
        for _ in 0..<40 where replacement.preparedReferenceBytes==0 {
            try await Task.sleep(nanoseconds:20_000_000);replacement=await submit(changed)
        }
        check(try replacement.preparedReferenceBytes>0 && (evidence(replacement.result))==expectedChanged,"Replacement reference did not prepare correctly")
        _=await submit(nil)
        let restored=await submit(reference)
        check(try restored.preparedReferenceBytes==0 && (evidence(restored.result))==direct,"Clearing the reference retained an obsolete cache")

        func signalled(_ semaphore:DispatchSemaphore, timeout:Double=5) async -> Bool {
            await withCheckedContinuation { continuation in
                DispatchQueue.global().async {
                    continuation.resume(returning:semaphore.wait(timeout:.now()+timeout) == .success)
                }
            }
        }
        let preparationStarted=DispatchSemaphore(value:0),continuePreparation=DispatchSemaphore(value:0)
        let checkingForeground=DispatchSemaphore(value:0),preparationResumed=DispatchSemaphore(value:0)
        let yielding=CameraAnalysisPipeline(prepareReference:{ frame,checkpoint in
            guard checkpoint() else {return nil}
            preparationStarted.signal()
            continuePreparation.wait()
            checkingForeground.signal()
            guard checkpoint() else {return nil}
            preparationResumed.signal()
            return frame.preparingPatchSamples(while:checkpoint)
        })
        _=await submit(reference,using:yielding)
        check(await signalled(preparationStarted),"Initial preparation never started")
        let foregroundStarted=DispatchSemaphore(value:0),finishForeground=DispatchSemaphore(value:0)
        let duringYield:CameraAnalysisPipeline.Output=await withCheckedContinuation { continuation in
            yielding.submit(input(reference),workerSafety:{ _ in
                foregroundStarted.signal()
                finishForeground.wait()
            }) {continuation.resume(returning:$0)}
            check(foregroundStarted.wait(timeout:.now()+5) == .success,"Foreground analysis waited for preparation")
            continuePreparation.signal()
            check(checkingForeground.wait(timeout:.now()+5) == .success,"Preparation did not reach the foreground checkpoint")
            check(preparationResumed.wait(timeout:.now()+0.05) == .timedOut,"Preparation ran during foreground analysis")
            finishForeground.signal()
        }
        check(try duringYield.preparedReferenceBytes==0 && evidence(duringYield.result)==direct,
              "Foreground analysis lost cold-reference evidence while preparation yielded")
        check(await signalled(preparationResumed),"The same attempt did not resume after foreground analysis")
        check(try await waitUntilPrepared(yielding,reference),"Preparation needed another frame to finish after yielding")
        check(await signalled(preparationStarted, timeout:0) == false,"Same-reference foreground work restarted preparation")

        let obsoleteReady=DispatchSemaphore(value:0),releaseObsolete=DispatchSemaphore(value:0)
        let obsoleteCancelled=DispatchSemaphore(value:0),replacementStarted=DispatchSemaphore(value:0)
        let finishReplacement=DispatchSemaphore(value:0)
        var firstAttempt=true // Accessed only on the worker's serial preparation queue.
        let replacing=CameraAnalysisPipeline(prepareReference:{ frame,checkpoint in
            if firstAttempt {
                firstAttempt=false
                let obsolete=frame.preparingPatchSamples(while:checkpoint)
                obsoleteReady.signal()
                releaseObsolete.wait()
                if !checkpoint() {obsoleteCancelled.signal()}
                // Simulate a result that was already computed before invalidation.
                return obsolete
            }
            replacementStarted.signal()
            finishReplacement.wait()
            return frame.preparingPatchSamples(while:checkpoint)
        })
        _=await submit(reference,using:replacing)
        check(await signalled(obsoleteReady),"First preparation did not reach publication")
        _=await submit(nil,using:replacing)
        let coldAgain=await submit(reference,using:replacing)
        check(coldAgain.preparedReferenceBytes==0,"Restoring a cleared reference reused obsolete work")
        releaseObsolete.signal()
        check(await signalled(obsoleteCancelled),"Clear and restore did not cancel the first preparation")
        check(await signalled(replacementStarted),"Restored reference did not start a new preparation")
        check(!replacing.referencePreparedForTesting(reference.patchIdentity),"Superseded preparation published against the restored identity")
        finishReplacement.signal()
        check(try await waitUntilPrepared(replacing,reference),"The last reference did not finish preparing")
        print("PASS: \(checks) exact reference sampling, invalidation, memory-bound and asynchronous pipeline checks")
    }
}
