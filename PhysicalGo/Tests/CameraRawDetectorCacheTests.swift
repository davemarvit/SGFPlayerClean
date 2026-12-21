import Foundation
import CoreGraphics
import ImageIO

/// Synthetic queue pairs and one checked-in board fixture. No camera,
/// application window or controller is opened.
@main struct CameraRawDetectorCacheTests {
    @MainActor static func main() async throws {
        setbuf(stdout,nil)
        var checks=0
        func check(_ value:Bool,_ message:String) {checks+=1;if !value {print("FAIL \(checks): \(message)")};precondition(value,message)}
        func waitSignal(_ semaphore:DispatchSemaphore,seconds:Double)->Bool {
            semaphore.wait(timeout:.now()+seconds) == .success
        }
        func image(_ level:CGFloat=0.6)->CGImage {
            let context=CGContext(data:nil,width:160,height:160,bitsPerComponent:8,bytesPerRow:640,
                space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
            context.setFillColor(CGColor(red:level,green:0.5,blue:0.35,alpha:1))
            context.fill(CGRect(x:0,y:0,width:160,height:160))
            return context.makeImage()!
        }
        let calibration=BoardCalibration(size:19,corners:[.init(x:0.1,y:0.1),.init(x:0.9,y:0.1),
            .init(x:0.9,y:0.9),.init(x:0.1,y:0.9)])!
        let shiftedCalibration=BoardCalibration(size:19,corners:[.init(x:0.102,y:0.1),.init(x:0.902,y:0.1),
            .init(x:0.902,y:0.9),.init(x:0.102,y:0.9)])!
        func input(_ target:CGImage,_ capture:Double,cal:BoardCalibration=calibration,threshold:Double=0.2,
                   reference:GrayFrame?=nil,referenceCal:BoardCalibration?=calibration,
                   checkHands:Bool=false,trackingFresh:Bool=true,perimeter:WoodenBoardPerimeter.Snapshot = .absent,
                   lighting:KnownEmptyLighting=KnownEmptyLighting(),trackingContext:String="cache-test")
            ->CameraAnalysisPipeline.Input {
            .init(target:target,calibration:cal,threshold:threshold,reference:reference,referenceCalibration:referenceCal,
                straighten:false,longAxisRows:false,checkStoneAspect:false,previousStoneCount:0,pendingAxis:nil,
                trackingAnchor:nil,alignmentExpected:[],checkAlignment:false,trackingState:EstablishedStoneTracker(),
                trackingExpected:Array(repeating:.empty,count:cal.size*cal.size),trackingContext:trackingContext,
                trackingManualPoints:[],trackingFresh:trackingFresh,trackingTime:capture,checkHands:checkHands,
                emptyLighting:lighting,perimeter:perimeter,originalCaptureUptime:capture)
        }
        func fullOutput(_ pipeline:CameraAnalysisPipeline,_ input:CameraAnalysisPipeline.Input,
                        scope:String?=nil,current:(()->Bool)?=nil,
                        workerSafety:((CameraAnalysisPipeline.CameraSafety)->Void)?=nil) async ->CameraAnalysisPipeline.Output {
            await withCheckedContinuation { continuation in
                pipeline.submit(input,safetyScope:scope,safetyCurrent:current,workerSafety:workerSafety) {
                    continuation.resume(returning:$0)
                }
            }
        }
        // A fast clear report is live safety evidence only. Full recognition
        // of those same pixels still has to detect every intersection.
        do {
            let folder=URL(fileURLWithPath:"PhysicalGo/Tests/Fixtures/EdgeStones")
            struct Meta:Decodable {let calibration:BoardCalibration}
            let grid=try JSONDecoder().decode(Meta.self,from:Data(contentsOf:folder.appendingPathComponent("sample.json"))).calibration
            let source=CGImageSourceCreateWithURL(folder.appendingPathComponent("empty-reference.png") as CFURL,nil)!
            let target=CGImageSourceCreateImageAtIndex(source,0,nil)!
            let ref=GrayFrame(image:target)!
            let anchor=AutoGridDetector.trackingAnchor(frame:ref,calibration:grid)!
            let rim=HandBoardBoundary(size:19,vertices:[.init(x:-0.3,y:-0.3),.init(x:18.3,y:-0.3),
                .init(x:18.3,y:18.3),.init(x:-0.3,y:18.3)])!
            let expected=Array(repeating:Occupancy.empty,count:361)
            var joints:HandMotionPose? = .init(hands:[])
            let pipeline=CameraAnalysisPipeline(handPose:{_,_ in joints})
            func direct(_ source:String="cameraPresentation")->(CameraAnalysisPipeline.Input,CameraAnalysisPipeline.CameraSafety) {
                let t=ProcessInfo.processInfo.systemUptime
                let value=CameraAnalysisPipeline.Input(target:target,calibration:grid,threshold:0.13,reference:ref,
                    referenceCalibration:grid,straighten:false,longAxisRows:false,checkStoneAspect:false,previousStoneCount:0,
                    pendingAxis:nil,trackingAnchor:anchor,alignmentExpected:expected,checkAlignment:true,
                    trackingState:EstablishedStoneTracker(),trackingExpected:expected,trackingContext:"heartbeat",
                    trackingManualPoints:[],trackingFresh:true,trackingTime:t,checkHands:true,
                    handTimestampSource:source,perimeter:.verified(rim),originalCaptureUptime:t)
                let sem=DispatchSemaphore(value:0)
                var verdict:CameraAnalysisPipeline.CameraSafety?
                pipeline.submitPendingSafety(value,scope:"heartbeat",current:{true}) {verdict=$0;sem.signal()}
                check(waitSignal(sem,seconds:5),"Missing direct camera report")
                return (value,verdict!)
            }
            joints=nil
            let initializing=direct().1
            check(initializing.poseUnavailable == .poseFailed && !initializing.quietOutlineForPoseWait,
                  "Missing pose gained a retry class before establishing the visual outline")
            joints = .init(hands:[])
            check(direct().1.handObstructed==nil,"Fast check skipped initial visual reference")
            _=direct();_=direct()
            let (capture,verdict)=direct()
            check(verdict.lightweightHeartbeat && verdict.brokerCalibration != nil &&
                verdict.handObstructed==false && verdict.lightingBlocked==false,"Clear current view missed heartbeat")
            check(pipeline.rawDetectorCacheSnapshotForTesting().entries==0,"Heartbeat supplied synthetic occupancy")
            joints=nil
            let unknown=direct().1
            check(unknown.lightweightHeartbeat && unknown.handObstructed==nil,"Absent pose granted clearance")
            check(unknown.poseUnavailable == .poseFailed && unknown.quietOutlineForPoseWait,
                  "Missing inference on a quiet established outline lost its failure type: \(unknown.handTraceFields)")
            check(unknown.handTraceFields["poseUnavailableReason"]=="pose_failed","Missing pose trace")
            joints = .init(hands:[])
            let full=await fullOutput(pipeline,capture,scope:"heartbeat")
            check(full.rawResult?.readings.count==361,"Heartbeat replaced full recognition")
            joints = .init(hands:[],reliable:false)
            let unreliable=direct().1
            check(unreliable.handObstructed==nil && unreliable.poseUnavailable==nil,
                  "Unreliable pose became clearance or an unavailable detector")
            joints = .init(hands:[Array(repeating:.init(id:"wrist",x:9,y:9,confidence:1),count:8)])
            let occupied=direct().1
            check(occupied.handObstructed==true && occupied.poseUnavailable==nil,
                  "Visible hand bypassed the fast check")
            let tracked=direct().1
            check(tracked.lightweightHeartbeat && tracked.handObstructed==true,
                  "A confirmed hand should retain obstruction without a redundant board fit")
            check(pipeline.rawDetectorCacheSnapshotForTesting().entries==0,"Hand hold supplied occupancy")
            joints=nil
            for _ in 0..<2 {
                let missing=direct().1
                check(missing.lightweightHeartbeat && missing.handObstructed==nil && missing.handExit==nil,
                      "Unavailable pose changed the active track or estimated an exit")
                check(missing.poseUnavailable == .poseFailed && !missing.quietOutlineForPoseWait,
                      "Unavailable pose mislabeled an active hand as quiet")
            }
            joints = .init(hands:[])
            check(!direct().1.lightweightHeartbeat,"Active hand skipped visual exit checks")
            check(!direct("callback").1.lightweightHeartbeat,"Fallback timestamp used a lightweight check")
        }
        // An inference that outlives its own image gets no callback and
        // occupies only one slot. The following image gets its own verdict.
        do {
            let entered=DispatchSemaphore(value:0),release=DispatchSemaphore(value:0)
            let completed=DispatchSemaphore(value:0),reports=DispatchSemaphore(value:0)
            let pipeline=CameraAnalysisPipeline(handPose:{_,_ in
                entered.signal()
                _=release.wait(timeout:.now()+3)
                completed.signal()
                return .init(hands:[])
            })
            var replies=[CameraAnalysisPipeline.CameraSafety]()
            func send() {
                let value=input(image(),ProcessInfo.processInfo.systemUptime,checkHands:true)
                pipeline.submitPendingSafety(value,scope:"blocked",current:{true}) {
                    replies.append($0)
                    reports.signal()
                }
            }
            send()
            check(waitSignal(entered,seconds:1),"No pose inference")
            check(waitSignal(reports,seconds:1),"In-flight Vision blocked safety publication")
            send()
            check(waitSignal(reports,seconds:1),"Next frame waited for stalled inference")
            check(!waitSignal(entered,seconds:0),"Unbounded inference backlog")
            check(replies.count==2 && replies.allSatisfy {$0.handObstructed != false},
                  "Without pose, a blocked frame authorized clearance")
            check(replies.map(\.poseUnavailable)==[.poseTimeout,.poseSlotBusy] &&
                  replies.allSatisfy {!$0.quietOutlineForPoseWait && $0.analysisUnavailable==nil},
                  "Pose join timeout and occupied slot were conflated with full analysis")
            release.signal()
            check(waitSignal(completed,seconds:1),"Blocked inference failed to finish")
            check(!waitSignal(reports,seconds:0.05),"Late inference issued another verdict")
            let old=input(image(),ProcessInfo.processInfo.systemUptime-0.26)
            check(!CameraAnalysisPipeline.freshForSafety(old),"Late full frame retained authority")
        }
        func pair(_ pendingInput:CameraAnalysisPipeline.Input,_ fullInput:CameraAnalysisPipeline.Input,
                  pendingScope:String="same-scope",fullScope:String?=nil,unscopedFull:Bool=false)
            async ->(CameraAnalysisPipeline.Output,(hits:Int,misses:Int,keyMisses:Int,entries:Int),
               (hits:Int,misses:Int,keyMisses:Int,entries:Int),CameraAnalysisPipeline.Input) {
            FileHandle.standardError.write(Data("pair start scope=\(pendingScope)\n".utf8))
            var pendingWork=pendingInput,fullWork=fullInput
            if let oldPending=pendingInput.originalCaptureUptime,let oldFull=fullInput.originalCaptureUptime {
                let fresh=ProcessInfo.processInfo.systemUptime-0.01
                pendingWork.originalCaptureUptime=fresh
                pendingWork.trackingTime=fresh+(pendingInput.trackingTime-oldPending)
                fullWork.originalCaptureUptime=fresh+(oldFull-oldPending)
                fullWork.trackingTime=fresh+(fullInput.trackingTime-oldPending)
            }
            let pipeline=CameraAnalysisPipeline(),published=DispatchSemaphore(value:0)
            pipeline.submitPendingSafety(pendingWork,scope:pendingScope,current:{true},publish:{_ in published.signal()})
            check(waitSignal(published,seconds:5),"Pending safety did not publish")
            FileHandle.standardError.write(Data("pair pending published scope=\(pendingScope)\n".utf8))
            let seeded=pipeline.rawDetectorCacheSnapshotForTesting()
            check(seeded.entries==1,"Valid pending frame did not seed one raw detector entry")
            let output=await fullOutput(pipeline,fullWork,scope:unscopedFull ? nil:(fullScope ?? pendingScope),current:{true})
            FileHandle.standardError.write(Data("pair full completed scope=\(pendingScope)\n".utf8))
            return (output,seeded,pipeline.rawDetectorCacheSnapshotForTesting(),fullWork)
        }
        func sameDetectorSemantics(_ a:BoardObservation?,_ b:BoardObservation?)->Bool {
            guard let a,let b else {return a == nil && b == nil}
            let ae=a.emptyCrossingEvidence.values.sorted {$0.reading.row == $1.reading.row ? $0.reading.col<$1.reading.col:$0.reading.row<$1.reading.row}
            let be=b.emptyCrossingEvidence.values.sorted {$0.reading.row == $1.reading.row ? $0.reading.col<$1.reading.col:$0.reading.row<$1.reading.row}
            guard a.size==b.size,a.readings==b.readings,a.notice==b.notice,
                  a.lightingBlocked==b.lightingBlocked,a.lightingAdjusted==b.lightingAdjusted,
                  a.capturedAt==b.capturedAt,a.footprints==b.footprints,
                  a.placementFits==b.placementFits,a.coveredGridPoints==b.coveredGridPoints,
                  a.manualPoints==b.manualPoints,a.trackedAssignments==b.trackedAssignments,
                  a.fitAttempts.count==b.fitAttempts.count,a.centeringEvidence.count==b.centeringEvidence.count,
                  ae.count==be.count else {return false}
            let lightingFieldMatches:Bool
            switch (a.lightingField,b.lightingField) {
            case (nil,nil):lightingFieldMatches=true
            case let (lhs?,rhs?):lightingFieldMatches=lhs.constant==rhs.constant && lhs.x==rhs.x &&
                lhs.y==rhs.y && lhs.residual==rhs.residual
            default:lightingFieldMatches=false
            }
            let attemptsMatch=zip(a.fitAttempts,b.fitAttempts).allSatisfy {lhs,rhs in
                lhs.row==rhs.row && lhs.col==rhs.col && lhs.stage==rhs.stage && lhs.reason==rhs.reason &&
                lhs.minimumQuality==rhs.minimumQuality && lhs.maskCount==rhs.maskCount &&
                lhs.best==rhs.best && lhs.maxAxisOffset==rhs.maxAxisOffset
            }
            let centeringMatches=zip(a.centeringEvidence,b.centeringEvidence).allSatisfy {
                $0.color==$1.color && $0.shape==$1.shape
            }
            return lightingFieldMatches && attemptsMatch && centeringMatches && ae.map(\.reading)==be.map(\.reading) &&
                ae.map(\.support)==be.map(\.support) && ae.map(\.capturedAt)==be.map(\.capturedAt) &&
                ae.map(\.whiteOccluders)==be.map(\.whiteOccluders)
        }
        func trainedLighting(_ target:CGImage)->KnownEmptyLighting {
            let frame=GrayFrame(image:target)!
            let readings=(0..<calibration.size*calibration.size).map {
                IntersectionReading(row:$0/calibration.size,col:$0%calibration.size,occupancy:.empty,confidence:1,delta:0)
            }
            let raw=BoardObservation(readings:readings,size:calibration.size)
            let expected=Array(repeating:Occupancy.empty,count:readings.count)
            var value=KnownEmptyLighting();let start=ProcessInfo.processInfo.systemUptime-2
            for index in 0..<8 {
                _=value.observe(raw,frame:frame,calibration:calibration,expected:expected,context:"known-empty",
                    now:start+Double(index)*0.21,valid:true)
            }
            return value
        }

        // Reuse same immutable image/reference and compare the cached detector
        // output with an uncached run, while keeping evidence IDs paired to each
        // run's exact GrayFrame identity.
        let target=image(),reference=GrayFrame(image:image())!,capture=ProcessInfo.processInfo.systemUptime-0.01
        let base=input(target,capture,reference:reference)
        let cached=await pair(base,base)
        let uncached=CameraAnalysisPipeline.process(cached.3)
        check(cached.2.hits-cached.1.hits==1 && cached.2.entries==0,
            "Pending-to-full pair did not consume exactly one cached detector result")
        check(sameDetectorSemantics(cached.0.rawResult,uncached.rawResult),"Cached detector result changed semantic fields")
        check(cached.0.rawResult?.capturedAt==cached.3.originalCaptureUptime,
            "Cached result renewed or lost its original capture time")
        check(cached.0.rawResult?.evidenceFrameID==cached.0.frame?.patchIdentity,
            "Cached evidence is not paired with the full pass's retained GrayFrame")
        check(cached.0.rawResult?.evidenceReferenceID==reference.patchIdentity,
            "Cached evidence is not paired with its exact reference identity")
        if let evidenceRows=cached.0.rawResult?.emptyCrossingEvidence.values {
            for evidence in evidenceRows {
                check(evidence.frameID==cached.0.frame?.patchIdentity && evidence.referenceID==reference.patchIdentity,
                    "Cached empty-crossing proof changed image/reference provenance")
            }
        }

        let boardCalibration=BoardCalibration(size:9,corners:[.init(x:0.1,y:0.1),.init(x:0.9,y:0.1),
            .init(x:0.9,y:0.9),.init(x:0.1,y:0.9)])!
        func boardImage(_ stones:[Int:Occupancy])->CGImage {
            let side=360
            let context=CGContext(data:nil,width:side,height:side,bitsPerComponent:8,bytesPerRow:0,
                space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
            context.setFillColor(CGColor(red:0.78,green:0.65,blue:0.45,alpha:1))
            context.fill(CGRect(x:0,y:0,width:side,height:side))
            context.setStrokeColor(CGColor(gray:0.1,alpha:1));context.setLineWidth(1.5)
            for index in 0..<9 {
                let coordinate=36+Double(index)*36
                context.move(to:.init(x:36,y:coordinate));context.addLine(to:.init(x:324,y:coordinate))
                context.move(to:.init(x:coordinate,y:36));context.addLine(to:.init(x:coordinate,y:324))
            }
            context.strokePath()
            for (point,label) in stones {
                let center=boardCalibration.point(col:Double(point%9),row:Double(point/9))
                context.setFillColor(CGColor(gray:label == .black ? 0.06:0.97,alpha:1))
                context.fillEllipse(in:CGRect(x:center.x*Double(side)-14,y:Double(side)-center.y*Double(side)-14,width:28,height:28))
            }
            return context.makeImage()!
        }
        let boardTarget=boardImage([4*9+4:.black,4*9+5:.white])
        let boardReference=GrayFrame(image:boardImage([:]))!
        let boardCapture=ProcessInfo.processInfo.systemUptime-0.005
        let boardInput=input(boardTarget,boardCapture,cal:boardCalibration,reference:boardReference,referenceCal:boardCalibration)
        let boardPair=await pair(boardInput,boardInput,pendingScope:"nontrivial-board")
        let boardUncached=CameraAnalysisPipeline.process(boardPair.3)
        check(!(boardPair.0.rawResult?.footprints.isEmpty ?? true) ||
              !(boardPair.0.rawResult?.placementFits.isEmpty ?? true) ||
              !(boardPair.0.rawResult?.emptyCrossingEvidence.isEmpty ?? true),
            "Synthetic board did not produce nontrivial raw detector evidence")
        check(sameDetectorSemantics(boardPair.0.rawResult,boardUncached.rawResult),
            "Nontrivial cached board changed raw readings, geometry, or proof semantics")
        if let boardProof=boardPair.0.rawResult?.emptyCrossingEvidence.values.first {
            check(boardProof.frameID==boardPair.0.frame?.patchIdentity &&
                  boardProof.referenceID==boardReference.patchIdentity,
                "Nontrivial cached proof lost exact GrayFrame/reference provenance")
        }

        // In the live path, submit() may already have prepared the reference
        // before a later pending-safety/full pair arrives. Pending safety must
        // adopt that same prepared representation when its exact patch identity
        // matches, or the conservative prepared-bytes key correctly misses.
        let preparedPipeline=CameraAnalysisPipeline(),primeTarget=image(),primeCapture=ProcessInfo.processInfo.systemUptime-0.01
        _=await fullOutput(preparedPipeline,input(primeTarget,primeCapture,reference:reference),current:{false})
        let prepDeadline=Date().addingTimeInterval(5)
        while !preparedPipeline.referencePreparedForTesting(reference.patchIdentity) && Date()<prepDeadline {
            try await Task.sleep(nanoseconds:10_000_000)
        }
        check(preparedPipeline.referencePreparedForTesting(reference.patchIdentity),
            "Reference preparation did not become ready for the steady-state cache case")
        let preparedTarget=image()
        var preparedInput=input(preparedTarget,ProcessInfo.processInfo.systemUptime,reference:reference)
        let preparedCapture=ProcessInfo.processInfo.systemUptime-0.01
        preparedInput.originalCaptureUptime=preparedCapture;preparedInput.trackingTime=preparedCapture
        let preparedPublished=DispatchSemaphore(value:0)
        preparedPipeline.submitPendingSafety(preparedInput,scope:"prepared-scope",current:{true},publish:{_ in preparedPublished.signal()})
        check(waitSignal(preparedPublished,seconds:5),"Prepared-reference pending safety did not publish")
        let preparedSeed=preparedPipeline.rawDetectorCacheSnapshotForTesting()
        let preparedOutput=await fullOutput(preparedPipeline,preparedInput,scope:"prepared-scope",current:{true})
        check(preparedPipeline.rawDetectorCacheSnapshotForTesting().hits-preparedSeed.hits==1,
            "Prepared-reference steady-state pair did not reuse its exact raw observation")
        check(preparedOutput.preparedReferenceBytes>0,
            "Prepared-reference full pass did not retain prepared sampling state")
        check(sameDetectorSemantics(preparedOutput.rawResult,CameraAnalysisPipeline.process(preparedInput).rawResult),
            "Prepared-reference cache hit changed raw detector semantics")

        // Raw reuse must not reuse hand or KnownEmptyLighting state. The
        // pending pass has an invalid perimeter and a trained/valid light
        // history; the full pass has a new perimeter/freshness decision.
        let stateTarget=image(),stateReference=GrayFrame(image:image())!
        let trained=trainedLighting(stateTarget)
        check(trained.report.learned>0,"Synthetic independent empty-light baseline did not train")
        let initialStateCapture=ProcessInfo.processInfo.systemUptime-0.01
        var pendingState=input(stateTarget,initialStateCapture,reference:stateReference,checkHands:true,trackingFresh:true,
            perimeter:.invalid("pending perimeter invalid"),lighting:trained,trackingContext:"known-empty")
        var fullState=input(stateTarget,initialStateCapture,reference:stateReference,checkHands:true,trackingFresh:true,
            perimeter:.absent,lighting:trained,trackingContext:"current-light-context")
        check(CameraAnalysisPipeline.process(pendingState).emptyLighting.report.learned>0,
            "Pending known-empty context did not retain its current learned-light state")
        let stateCapture=ProcessInfo.processInfo.systemUptime-0.01
        pendingState.originalCaptureUptime=stateCapture;pendingState.trackingTime=stateCapture
        fullState.originalCaptureUptime=stateCapture;fullState.trackingTime=stateCapture
        let statePipeline=CameraAnalysisPipeline(),statePublished=DispatchSemaphore(value:0)
        statePipeline.submitPendingSafety(pendingState,scope:"same-scope",current:{true},publish:{_ in statePublished.signal()})
        check(waitSignal(statePublished,seconds:5),"State-change pending safety did not publish")
        let stateSeed=statePipeline.rawDetectorCacheSnapshotForTesting()
        var currentSafety:CameraAnalysisPipeline.CameraSafety?
        let stateOutput=await fullOutput(statePipeline,fullState,scope:"same-scope",current:{true},workerSafety:{currentSafety=$0})
        let stateAfter=statePipeline.rawDetectorCacheSnapshotForTesting()
        let stateUncached=CameraAnalysisPipeline.process(fullState)
        check(stateAfter.hits-stateSeed.hits==1,"State-change control did not exercise a raw cache hit")
        check(stateOutput.handOutline?.reason != "pending perimeter invalid",
            "Full pass reused pending hand/perimeter verdict")
        check(stateOutput.emptyLighting.report.learned==0 &&
              stateOutput.emptyLighting.report.learned==stateUncached.emptyLighting.report.learned,
            "Full pass reused pending KnownEmptyLighting state instead of current context")
        check(currentSafety?.aligned==stateUncached.aligned && currentSafety?.handObstructed==stateUncached.handObstructed &&
              currentSafety?.exposureFailure==stateUncached.exposureFailure &&
              currentSafety?.lightingBlocked==stateUncached.result?.lightingBlocked,
            "Raw cache hit reused pending safety authority instead of publishing current checks")
        check(sameDetectorSemantics(stateOutput.rawResult,stateUncached.rawResult),
            "Current hand/light state changed the cached raw detector result")

        // Exact post-alignment detector-key changes must recompute the raw
        // result even when image identity, scope, and capture timestamp match.
        func keyMiss(_ name:String,_ change:(CGImage,Double,GrayFrame)->CameraAnalysisPipeline.Input) async {
            let target=image(),reference=GrayFrame(image:image())!,capture=ProcessInfo.processInfo.systemUptime-0.005
            let pending=input(target,capture,reference:reference)
            let changed=change(target,capture,reference)
            let result=await pair(pending,changed,pendingScope:name)
            check(result.2.hits-result.1.hits==0 && result.2.keyMisses-result.1.keyMisses==1 && result.2.entries==0,
                "Detector key did not reject changed \(name)")
        }
        await keyMiss("aligned calibration",{target,capture,reference in input(target,capture,cal:shiftedCalibration,reference:reference)})
        await keyMiss("threshold",{target,capture,reference in input(target,capture,threshold:0.201,reference:reference)})
        await keyMiss("reference patch identity",{target,capture,_ in input(target,capture,reference:GrayFrame(image:image())!)})
        await keyMiss("reference calibration",{target,capture,reference in input(target,capture,reference:reference,referenceCal:shiftedCalibration)})
        await keyMiss("prepared reference state",{target,capture,reference in input(target,capture,reference:reference.preparingPatchSamples())})
        await keyMiss("detector mode",{target,capture,_ in input(target,capture,reference:nil)})

        // Image/scope/capture mismatches fail the strong-identity precheck.
        func missByIdentity(_ name:String,_ full:(CGImage,Double,GrayFrame)->CameraAnalysisPipeline.Input,
                            fullScope:String?=nil,unscoped:Bool=false) async {
            let target=image(),reference=GrayFrame(image:image())!,capture=ProcessInfo.processInfo.systemUptime-0.005
            let pending=input(target,capture,reference:reference),changed=full(target,capture,reference)
            let result=await pair(pending,changed,pendingScope:name,fullScope:fullScope,unscopedFull:unscoped)
            check(result.2.hits-result.1.hits==0 && result.2.misses-result.1.misses==(unscoped ? 0:1),
                "Changed \(name) reused pending detector data")
            if unscoped {check(result.2.entries==0,"Unscoped full analysis retained the prior one-entry cache")}
        }
        await missByIdentity("CGImage object identity",{_,capture,reference in input(image(),capture,reference:reference)})
        await missByIdentity("capture time",{target,capture,reference in input(target,capture-0.001,reference:reference)})
        await missByIdentity("work scope",{target,capture,reference in input(target,capture,reference:reference)},fullScope:"changed-scope")
        await missByIdentity("unscoped work",{target,capture,reference in input(target,capture,reference:reference)},unscoped:true)

        // Replacement is bounded to one image; stale pending work is rejected
        // before it can seed the cache.
        let bounded=CameraAnalysisPipeline(),firstDone=DispatchSemaphore(value:0)
        let firstTarget=image()
        var firstInput=input(firstTarget,ProcessInfo.processInfo.systemUptime,reference:reference)
        let firstCapture=ProcessInfo.processInfo.systemUptime-0.01
        firstInput.originalCaptureUptime=firstCapture;firstInput.trackingTime=firstCapture
        bounded.submitPendingSafety(firstInput,scope:"bounded",current:{true},publish:{_ in firstDone.signal()})
        check(waitSignal(firstDone,seconds:5),"First bounded cache seed failed")
        check(bounded.rawDetectorCacheSnapshotForTesting().entries==1,"Cache retained more than one or no image")
        let secondTarget=image(0.61)
        var secondInput=input(secondTarget,ProcessInfo.processInfo.systemUptime,reference:reference)
        let secondCapture=ProcessInfo.processInfo.systemUptime-0.01
        secondInput.originalCaptureUptime=secondCapture;secondInput.trackingTime=secondCapture
        let secondDone=DispatchSemaphore(value:0)
        bounded.submitPendingSafety(secondInput,scope:"bounded",current:{true},publish:{_ in secondDone.signal()})
        check(waitSignal(secondDone,seconds:5),"Replacement cache seed failed")
        check(bounded.rawDetectorCacheSnapshotForTesting().entries==1,"Image replacement exceeded the one-entry bound")
        _=await fullOutput(bounded,secondInput,scope:"bounded",current:{true})
        check(bounded.rawDetectorCacheSnapshotForTesting().hits==1 && bounded.rawDetectorCacheSnapshotForTesting().entries==0,
            "Replacement entry was not consumed exactly once")
        let stalePipeline=CameraAnalysisPipeline(),staleInput=input(image(),ProcessInfo.processInfo.systemUptime-0.26,reference:nil)
        stalePipeline.submitPendingSafety(staleInput,scope:"stale",current:{true},publish:{_ in})
        check(stalePipeline.rawDetectorCacheSnapshotForTesting().entries==0,
            "Stale pending input seeded/reused a detector-cache entry")
        let revokedPipeline=CameraAnalysisPipeline(),revokedTarget=image()
        var revokedInput=input(revokedTarget,ProcessInfo.processInfo.systemUptime,reference:nil)
        let revokedCapture=ProcessInfo.processInfo.systemUptime-0.01
        revokedInput.originalCaptureUptime=revokedCapture;revokedInput.trackingTime=revokedCapture
        revokedPipeline.submitPendingSafety(revokedInput,scope:"revoked",current:{false},publish:{_ in})
        check(revokedPipeline.rawDetectorCacheSnapshotForTesting().entries==0,
            "Revoked pending input seeded/reused a detector-cache entry")

        // Revocation before publication short-circuits the cache path.
        // Separately revoke after delivery to exercise the cache fence.
        for revokeAt in [2,3] {
            let pipeline=CameraAnalysisPipeline(),target=image()
            let capture=ProcessInfo.processInfo.systemUptime-0.01
            let work=input(target,capture,reference:reference)
            let lock=NSLock()
            var currentCalls=0
            let published=DispatchSemaphore(value:0)
            pipeline.submitPendingSafety(work,scope:"midflight-revoke",current:{
                lock.lock();defer {lock.unlock()}
                currentCalls+=1
                return currentCalls<revokeAt
            },publish:{_ in published.signal()})
            let snapshot=pipeline.rawDetectorCacheSnapshotForTesting()
            check(currentCalls>=revokeAt,"Revocation point was never reached")
            check(waitSignal(published,seconds:0)==(revokeAt==3),"Publication crossed the revocation fence")
            check(snapshot.entries==0,"Revoked work retained cache authority")
        }

        print("PASS \(checks) raw detector cache checks")
    }
}
