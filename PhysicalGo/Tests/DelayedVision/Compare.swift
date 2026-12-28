@testable import PhysicalGoTestRuntime
import Foundation
import ImageIO
import CryptoKit

extension Replay {
    struct Photo:Decodable {
        let frameID:Int,calibration:BoardCalibration,image:String,sha256:String,captureUptime:Double?
        func load() throws -> CGImage {
            let bytes=try Data(contentsOf:URL(fileURLWithPath:image))
            precondition(SHA256.hash(data:bytes).map{String(format:"%02x",$0)}.joined()==sha256)
            let raw=CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithData(bytes as CFData,nil)!,0,nil)!
            let ctx=CGContext(data:nil,width:raw.width,height:raw.height,bitsPerComponent:8,bytesPerRow:raw.width*4,
                space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
            ctx.draw(raw,in:CGRect(x:0,y:0,width:raw.width,height:raw.height))
            return ctx.makeImage()!
        }
    }
    struct Case:Decodable {let row:Photo,label:String}
    struct SetOfPhotos:Decodable {let name:String,base:Photo,images:[Case]}
    static func compare() throws {
        let file=URL(fileURLWithPath:ProcessInfo.processInfo.environment["REPLAY_INPUT"]!)
        let sets=try JSONDecoder().decode([SetOfPhotos].self,from:Data(contentsOf:file))
        try edgeEntries(sets)
        for batch in sets {
            let im=try batch.base.load(),g=batch.base.calibration
            let old=GrayFrame(image:im,includeColor:true,retainCameraSource:true)!
            let anchor=HandOutlineSampling.sample(old,calibration:g,boundary:measured)
            let reference=StationaryScene(image:old,grid:g,epoch:UUID(),frameID:1,captured:0,revision:1,sequence:1)
            let basePose=BoardHandDetector.imageHands(im)!.project(g)
            var tracker=Outline()
            // Isolate image comparability. Repeated reference with synthetic times.
            for i in 0...3 {_=tracker.observe(anchor,pose:basePose,at:Double(i)*0.1,source:"cameraPresentation",requireResolvedPose:true)}
            print("base",batch.name,batch.base.frameID,im.width,im.height,basePose.hands.count,tracker.checkpoint.active,tracker.checkpoint.background != nil)
            let rim=StationaryPixels(im)?.departureStrip(g,measured)
            var history=Outline()
            var intervals=[(Double,Double)]()
            for item in batch.images where item.label=="lastHand" {
                let start=item.row.captureUptime!
                intervals.append((start,start+0.115))
            }
            var delayedHistory=Outline()
            // Each interval holds exactly the tracker from before its first
            // withheld frame. Drop on first change. Never train on a masked pose.
            var trials=[(start:Double,first:Int,prior:Outline)]()
            var priorEligible=false
            for view in batch.images {
                try autoreleasepool {
                    let photo=try view.row.load()
                    let frame=GrayFrame(image:photo,includeColor:true,retainCameraSource:true)!
                    let sample=HandOutlineSampling.sample(frame,calibration:view.row.calibration,boundary:measured)
                    let start=ProcessInfo.processInfo.systemUptime
                    let q=tracker.quietForPoseWait(sample,at:0.4,source:"cameraPresentation")
                    let pixels=StationaryPixels(photo)
                    let scene=pixels.flatMap{reference?.inspect($0,boundary:measured)}
                    let sceneTime=ProcessInfo.processInfo.systemUptime
                    let strip=pixels?.departureStrip(g,measured)
                    let intact=rim.flatMap{base in strip.map{!$0.broken(since:base)}} ?? false
                    let checked=pixels.flatMap { reference?.intactForVisionWait($0,boundary:measured) } ?? false
                    precondition(checked==(intact && reference?.supportsDirect==true))
                    // Also inspect the actual, unmasked foreground crossing before
                    // the current pose is available. No simulated clear pose.
                    func crossingFree(_ state:Outline) -> Bool {
                        let c=state.checkpoint
                        return !c.active && c.background != nil && !state.departureReview.pending &&
                            state.assessStoneMasks(sample) == .unnecessary
                    }
                    let fixedFree=crossingFree(tracker)
                    let elapsed=ProcessInfo.processInfo.systemUptime-start
                    let priorFree=crossingFree(history)
                    if batch.name.hasPrefix("fulllab"),let time=view.row.captureUptime {
                        if priorEligible {trials.append((time,view.row.frameID,history))}
                        trials.removeAll {time-$0.start>=0.840}
                        let attempted=trials.map{$0.first}
                        if scene?.stable==true && intact {
                            trials.removeAll {!crossingFree($0.prior)}
                        } else {trials.removeAll()}
                        print("window",batch.name,view.row.frameID,attempted.map(String.init).joined(separator:","),
                              trials.map{String($0.first)}.joined(separator:","),separator:"\t")
                    }
                    let d=Delta(anchor,sample)
                    // No access to this frame's Vision verdict until after the image decision.
                    let pose=BoardHandDetector.imageHands(photo)?.project(view.row.calibration)
                    let hand=pose?.obstructed(size:19,boundary:measured)
                    var regular="na",stalled="na"
                    if batch.name.hasPrefix("fulllab"),let t=view.row.captureUptime {
                        func classify(_ state:inout Outline,_ missing:Bool) -> String {
                            if missing {
                                let unknown=state.interruptWithdrawal()
                                precondition(unknown.obstructed==nil && unknown.estimate==nil)
                                return "waiting"
                            }
                            let previous=state
                            let outline=state.observe(sample,pose:pose,at:t,source:"cameraPresentation",requireResolvedPose:true)
                            let result=state.reviewDeparture(outline,previous:previous,pose:pose,time:t,scope:batch.name,boundary:measured){strip}
                            return result.obstructed==nil ? "?":result.obstructed==true ? "hand":"clear"
                        }
                        regular=classify(&history,false)
                        priorEligible=regular=="clear" && hand==false && scene?.stable==true && intact
                        stalled=classify(&delayedHistory,intervals.contains{$0.0<=t && t<$0.1})
                    }
                    print("photo",batch.name,view.row.frameID,view.label,scene?.reason ?? "unavailable",q ? 1:0,
                        d.missing,d.insideCore,d.outsideCore,d.changed,d.joint,Int(elapsed*1e6),hand==nil ? "?":hand==true ? "hand":"clear",
                        intact ? 1:0,regular,stalled,Int((sceneTime-start)*1e6),fixedFree ? 1:0,priorFree ? 1:0,separator:"\t")
                }
            }
        }
    }
}
