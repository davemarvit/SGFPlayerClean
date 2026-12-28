@testable import PhysicalGoTestRuntime
import Foundation
import ImageIO

extension Replay {
    static func image(_ data:Data)->CGImage {
        precondition(data.count==1920*1080*4)
        let flags=CGBitmapInfo.byteOrder32Little.union(CGBitmapInfo(rawValue:CGImageAlphaInfo.premultipliedFirst.rawValue))
        return CGImage(width:1920,height:1080,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:7680,
            space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:flags,provider:CGDataProvider(data:data as CFData)!,
            decode:nil,shouldInterpolate:false,intent:.defaultIntent)!
    }
    static func delayed(_ photo:CGImage,_ grid:BoardCalibration,_ name:String,_ delay:Double) {
        let now={ProcessInfo.processInfo.systemUptime}
        let t=now(),wall=Date().timeIntervalSince1970
        let frame=PhysicalLaserFrameBroker.Frame(streamEpoch:UUID(),frameID:1,capturedAtUptime:t,arrivedAtUptime:t,
            capturedAtUnix:wall,timestampSource:"cameraPresentation",presentationSeconds:t)
        var input=CameraAnalysisPipeline.Input(target:photo,calibration:grid,threshold:0.13,reference:nil,
            referenceCalibration:grid,straighten:false,longAxisRows:false,checkStoneAspect:false,
            previousStoneCount:0,pendingAxis:nil,trackingAnchor:nil,alignmentExpected:[],
            checkAlignment:true,trackingState:EstablishedStoneTracker(),trackingExpected:[],
            trackingContext:"offline",trackingManualPoints:[],trackingFresh:true,trackingTime:t,
            checkHands:true,handTimestampSource:"cameraPresentation",originalCaptureUptime:t)
        input.stationaryHandCapture=frame
        input.aiming=true
        let slot=DispatchSemaphore(value:1)
        var actual:HandMotionPose?
        let job=CameraAnalysisPipeline.ImagePose(input:input,capture:t,slot:slot) { raw in
            let value=BoardHandDetector.imageHands(raw)
            actual=value?.project(grid)
            Thread.sleep(forTimeInterval:delay)
            return value
        }!
        var reason:CameraAnalysisPipeline.AnalysisUnavailable?
        let response=job.read(photo,capture:t,calibration:grid,until:.now()+max(0,job.deadline!-now()),
                              validBefore:t+0.246,unavailable:&reason)
        let returned=now()-t
        precondition(slot.wait(timeout:.now()+10) == .success)
        slot.signal()
        precondition(actual != nil)
        if delay>=0.1 {precondition(response==nil && reason == .poseTimeout)}
        print("Vision",name,"added-ms",Int(delay*1000),"returned-ms",Int(returned*1000),
              "on-time",response != nil,"eventual hands",actual!.hands.count)
    }
    static func photos() throws {
        let path=root.appendingPathComponent("A18HandOutline")
        struct Meta:Decodable {let calibration:BoardCalibration}
        let grid=try JSONDecoder().decode(Meta.self,from:Data(contentsOf:path.appendingPathComponent("sample.json"))).calibration
        for name in ["before","hand","after"] {
            let src=CGImageSourceCreateWithURL(path.appendingPathComponent(name+".png") as CFURL,nil)!
            let photo=CGImageSourceCreateImageAtIndex(src,0,nil)!
            for delay in [0.0,0.115,0.840] {delayed(photo,grid,name,delay)}
        }
        for path in CommandLine.arguments.dropFirst() {
            let d=try PropertyListDecoder().decode(StationaryScene.Incident.self,from:Data(contentsOf:URL(fileURLWithPath:path)))
            let a=image(d.referencePixels),b=image(d.currentPixels)
            let baseline=GrayFrame(image:a,retainCameraSource:true)!
            let scene=StationaryScene(image:baseline,grid:d.grid,epoch:d.current.streamEpoch,frameID:d.referenceID,
                captured:d.referenceTime,revision:2,sequence:d.sequence)!
            let reading=scene.inspect(StationaryPixels(b)!,boundary:d.boundary)!
            let ref=HandOutlineSampling.sample(baseline,calibration:d.grid,boundary:d.boundary)
            let current=HandOutlineSampling.sample(GrayFrame(image:b,retainCameraSource:true)!,calibration:d.grid,boundary:d.boundary)
            let pose=BoardHandDetector.imageHands(a)!.project(d.grid)
            var tracker=Outline()
            for i in 0...3 {_=tracker.observe(ref,pose:pose,at:Double(i)*0.1,source:"cameraPresentation",requireResolvedPose:true)}
            let quiet=tracker.quietForPoseWait(current,at:0.4,source:"cameraPresentation")
            print("pair",d.current.frameID,"age",d.current.capturedAtUptime-d.referenceTime,"stable",reading.stable,reading.reason,
                "quiet",quiet,Delta(ref,current).text,"refHands",pose.hands.count)
            delayed(b,d.grid,"pair-\(d.current.frameID)",0.115)
        }
    }
}
