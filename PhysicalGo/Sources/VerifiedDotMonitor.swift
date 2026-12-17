import Foundation
import CoreGraphics

/// Compare each ordinary AI placement with the host's exact verified image.
/// A steady result only supports waiting at the current stationary cue. It
/// cannot authorize movement, illumination, a new proof or a move.
final class VerifiedDotMonitor: @unchecked Sendable {
    typealias Frame = PhysicalLaserFrameBroker.Frame
    typealias Target = PhysicalGuidanceContract.Target
    struct Scope: Equatable {
        let target:Target
        let sequence:Int
        let epoch:UUID
        let context:String
    }
    struct Proof: Equatable {
        let id:UInt64
        let capturedAt:Double
    }
    struct Change {
        let scope:Scope
        let proof:Proof
        let frame:Frame
        let scores:Patch.Scores
    }
    private struct Sample {
        let frame:Frame
        let patch:Patch
    }
    private let lock=NSLock()
    private var scope:Scope?
    private var proof:Proof?
    private var grid:BoardCalibration?
    private var samples=[Sample]()
    private var reference:Sample?
    typealias Receipt=PhysicalLaserFrameBroker.StationaryDot
    private var steady=[Frame]()
    private let localHold:Bool
    let enabled:Bool
    init(enabled:Bool = !UserDefaults.standard.bool(forKey:"DisableVerifiedDotMonitor"),
         localHold:Bool = !UserDefaults.standard.bool(forKey:"DisableStationaryDotHold")) {
        self.enabled=enabled
        self.localHold=localHold
    }

    // Only the serialized control owner can nominate the driver's exact optical
    // frame. Never learn a baseline from the next (possibly covered) picture.
    func configure(_ next:Scope?,proof verified:Proof?) {
        guard enabled else {return}
        lock.lock();defer {lock.unlock()}
        guard scope != next || verified != proof else {return}
        let previous=proof
        let pending=steady
        steady.removeAll(keepingCapacity:true)
        if scope != next {
            scope=next
            samples.removeAll(keepingCapacity:true)
            reference=nil;grid=nil
        }
        proof=verified
        reference=verified.flatMap { p in samples.last {
            $0.frame.frameID==p.id && abs($0.frame.capturedAtUptime-p.capturedAt)<0.000001
        }}
        // A newer host result can arrive while the hand detector is working.
        // Recompare only still-steady captures against its exact stored crop.
        // A later local change has already revoked all earlier candidates.
        guard localHold,let previous,let verified,let reference,
              verified.id>previous.id,verified.capturedAt>previous.capturedAt else {return}
        for frame in pending where frame.frameID>verified.id &&
            frame.capturedAtUptime>verified.capturedAt && frame.capturedAtUptime-verified.capturedAt<=5 {
            guard let sample=samples.last(where:{$0.frame==frame}),
                  let scores=reference.patch.compare(sample.patch),!scores.changed else {
                steady.removeAll(keepingCapacity:true)
                return
            }
            steady.append(frame)
        }
    }

    func observe(_ image:CGImage,frame:Frame,context:String,calibration:BoardCalibration)->Change? {
        guard enabled else {return nil}
        lock.lock()
        guard let current=scope,current.context==context,current.epoch==frame.streamEpoch,
              calibration.size==current.target.size else {lock.unlock();return nil}
        // Fix the crop in camera pixels for this one indication. Subpixel grid
        // refinements must not shift the image under the comparison.
        let frozen=grid ?? calibration
        grid=frozen
        lock.unlock()
        guard let patch=Patch(image,calibration:frozen,target:current.target) else {return nil}
        lock.lock()
        guard scope==current, samples.last.map({$0.frame.frameID<frame.frameID &&
              $0.frame.capturedAtUptime<frame.capturedAtUptime}) ?? true else {lock.unlock();return nil}
        let sample=Sample(frame:frame,patch:patch)
        samples.append(sample)
        if samples.count>64 {samples.removeFirst()}
        let verified=proof,base=reference
        lock.unlock()
        guard let verified,let base,frame.frameID>verified.id,
              (0...5).contains(frame.capturedAtUptime-verified.capturedAt),
              let scores=base.patch.compare(patch) else {return nil}
        PhysicalLatencyTrace.shared?.record("verified_dot_comparison",fields:[
            "sequence":String(current.sequence),"streamEpoch":current.epoch.uuidString,
            "referenceFrame":String(verified.id),"frameID":String(frame.frameID),
            "changed":String(scores.changed)],metrics:["captureUptime":frame.capturedAtUptime,
            "local":Double(scores.local),"broad":Double(scores.broad),"noise":Double(scores.noise)])
        if localHold {
            lock.lock()
            if scope==current,proof==verified {
                if scores.changed {steady.removeAll(keepingCapacity:true)}
                else if frame.timestampSource=="cameraPresentation" {
                    steady.append(frame)
                    if steady.count>16 {steady.removeFirst()}
                }
            }
            lock.unlock()
        }
        guard scores.changed else {return nil}
        return Change(scope:current,proof:verified,frame:frame,scores:scores)
    }

    // A missing reference, failed crop, retired request or stale comparison
    // must never look like a steady measurement. Match original camera time.
    func receipt(frame:Frame,context:String,now:Double)->Receipt? {
        lock.lock();defer {lock.unlock()}
        guard let scope,scope.context==context,scope.epoch==frame.streamEpoch,
              let proof,reference != nil,frame.frameID>proof.id,
              frame.capturedAtUptime>proof.capturedAt,(0..<0.2).contains(now-frame.capturedAtUptime),
              steady.contains(frame) else {return nil}
        return .init(sequence:scope.sequence,referenceFrame:proof.id,referenceUptime:proof.capturedAt)
    }

    func matches(capturedAt:Double,scope expected:Scope?,proof verified:Proof?)->Bool {
        lock.lock();defer {lock.unlock()}
        return expected != nil && scope==expected && verified != nil && verified==proof &&
            steady.contains {$0.capturedAtUptime==capturedAt}
    }

    /// A fixed sampling density in local grid units makes the comparison
    /// independent of camera resolution. Keep only this small crop per frame.
    struct Patch {
        typealias RGB=SIMD3<Float>
        static let side=65 // 40 samples per grid interval, 0.8 cells either side
        let bytes:[UInt8]
        let width:Int,height:Int
        let rect:CGRect
        init?(_ image:CGImage,calibration:BoardCalibration,target:Target) {
            guard target.purpose==nil,target.source=="ai",target.size==calibration.size,
                  (0..<target.size).contains(target.row),(0..<target.size).contains(target.col) else {return nil}
            width=image.width;height=image.height
            let col=Double(target.col),row=Double(target.row)
            let center=calibration.point(col:col,row:row)
            let dx=calibration.point(col:col+1,row:row),dy=calibration.point(col:col,row:row+1)
            let w=Double(image.width-1),h=Double(image.height-1)
            let scale=min(hypot((dx.x-center.x)*w,(dx.y-center.y)*h),
                          hypot((dy.x-center.x)*w,(dy.y-center.y)*h))
            guard scale.isFinite,scale>=16,center.x.isFinite,center.y.isFinite else {return nil}
            let radius=(scale*0.8).rounded()
            let box=CGRect(x:(center.x*w).rounded()-radius,y:(center.y*h).rounded()-radius,
                           width:2*radius+1,height:2*radius+1)
            guard CGRect(x:0,y:0,width:width,height:height).contains(box),
                  let crop=image.cropping(to:box) else {return nil}
            rect=box
            let n=Self.side
            var pixels=[UInt8](repeating:0,count:n*n*4)
            let ok=pixels.withUnsafeMutableBytes { raw -> Bool in
                guard let ctx=CGContext(data:raw.baseAddress,width:n,height:n,bitsPerComponent:8,
                    bytesPerRow:n*4,space:CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else {return false}
                ctx.interpolationQuality = .low
                ctx.draw(crop,in:CGRect(x:0,y:0,width:n,height:n))
                return true
            }
            guard ok else {return nil}
            bytes=pixels
        }

        private func rgb(_ x:Int,_ y:Int)->RGB {
            let i=((32+y)*Self.side+32+x)*4
            return RGB(Float(bytes[i]),Float(bytes[i+1]),Float(bytes[i+2]))
        }
        private func mean(_ x:Int,_ y:Int)->RGB {
            var total=RGB.zero
            for j in -1...1 {for i in -1...1 {total += rgb(x+i,y+j)}}
            return total/9
        }

        private static func magnitude(_ c:RGB)->Float {max(abs(c.x),abs(c.y),abs(c.z))}
        struct Scores {
            let local:Float,broad:Float,noise:Float
            // These are changes in channel levels after compensating for light.
            // Require a substantial local difference above ordinary variation.
            var changed:Bool {local>=max(38,noise*5) || broad>=max(25,noise*4)}
        }
        func compare(_ next:Patch)->Scores? {
            guard width==next.width,height==next.height,rect==next.rect else {return nil}
            // Estimate ambient RGB drift and noise away from the intersection.
            // No required spot color, brightness, shape, or sub-cell location.
            var outside=[RGB]()
            for k in stride(from:-24,through:24,by:8) {
                for (x,y) in [(k,-29),(k,29),(-29,k),(29,k)] {
                    outside.append(next.mean(x,y)-mean(x,y))
                }
            }
            var light=RGB.zero
            for channel in 0..<3 {light[channel]=outside.map{$0[channel]}.sorted()[outside.count/2]}
            let noise=outside.map {Self.magnitude($0-light)}.sorted()[outside.count/2]
            var local:Float=0
            var changes=[Float]()
            // A compact change (covered or displaced light) and a broader one
            // (a different reflecting surface) are independent reasons to stop.
            for y in stride(from:-18,through:18,by:2) {
                for x in stride(from:-18,through:18,by:2) where x*x+y*y<=324 {
                    var delta=RGB.zero
                    for j in -2...2 {for i in -2...2 {
                        delta += next.rgb(x+i,y+j)-rgb(x+i,y+j)
                    }}
                    let change=Self.magnitude(delta/25-light)
                    local=max(local,change)
                    changes.append(change)
                }
            }
            return Scores(local:local,broad:changes.sorted()[changes.count/2],noise:noise)
        }
    }
}
