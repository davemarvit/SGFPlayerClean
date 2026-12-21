import Foundation
import Vision
import CoreGraphics

/// A hand pose is an obstruction cue, not evidence that a legal move occurred.
/// Vision uses bottom-left coordinates; board calibration uses top-left.
enum BoardHandDetector {
    // Owned by CameraCapture's serial queue. A reconnect during a slow
    // warmup shares that initialization. It never queues another request.
    final class Warmup {
        private var latest:Int?
        private let available=DispatchSemaphore(value:1)
        private let perform:()->Bool
        init(perform:@escaping ()->Bool=BoardHandDetector.initializeVision) {
            self.perform=perform
        }
        @discardableResult func start(stream:Int)->Bool {
            guard latest.map({stream>$0}) ?? true else {return false}
            latest=stream
            guard available.wait(timeout:.now()) == .success else {return false}
            DispatchQueue.global(qos:.userInitiated).async { [available,perform] in
                defer {available.signal()}
                let start=ProcessInfo.processInfo.systemUptime
                let success=autoreleasepool {perform()}
                if CameraStageTiming.enabled {
                    PhysicalLatencyTrace.shared?.record("camera_vision_warmup",
                        fields:["cameraStream":String(stream),"outcome":success ? "completed":"failed"],
                        metrics:["startUptime":start,"durationSeconds":ProcessInfo.processInfo.systemUptime-start])
                }
            }
            return true
        }
    }

    private static func request()->VNDetectHumanHandPoseRequest {
        let value=VNDetectHumanHandPoseRequest()
        value.maximumHandCount=4
        return value
    }

    // Use a neutral image so loading Vision need not wait for the camera's
    // first exposure. No game, calibration, frame identity or result escapes.
    private static func initializeVision()->Bool {
        let flags=CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        guard let canvas=CGContext(data:nil,width:1920,height:1080,bitsPerComponent:8,
            bytesPerRow:1920*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:flags) else {return false}
        canvas.setFillColor(gray:0.5,alpha:1)
        canvas.fill(CGRect(x:0,y:0,width:1920,height:1080))
        guard let image=canvas.makeImage() else {return false}
        do {
            try VNImageRequestHandler(cgImage:image,options:[:]).perform([request()])
            return true
        } catch {return false}
    }

    static func obstructed(image:CGImage,calibration:BoardCalibration,boundary:HandBoardBoundary?=nil)->Bool? {
        pose(image:image,calibration:calibration)?.obstructed(size:calibration.size,boundary:boundary)
    }
    static func pose(image:CGImage,calibration:BoardCalibration)->HandMotionPose? {
        let request=Self.request()
        do {
            try VNImageRequestHandler(cgImage:image,options:[:]).perform([request])
            var hands=[[HandMotionPose.Point]]()
            for hand in request.results ?? [] {
                let points=try hand.recognizedPoints(.all)
                var joints=[HandMotionPose.Point]()
                for (name,point) in points where point.confidence>=0.25 {
                    guard let grid=calibration.gridPoint(for:.init(x:point.location.x,y:1-point.location.y)) else {continue}
                    joints.append(.init(id:name.rawValue.rawValue,x:grid.x,y:grid.y,confidence:Double(point.confidence)))
                }
                hands.append(joints)
            }
            return HandMotionPose(hands:hands,reliable:hands.allSatisfy{$0.count>=8})
        } catch {return nil}
    }
}
