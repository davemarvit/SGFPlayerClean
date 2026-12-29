import Foundation
import CoreGraphics

/// Compare each ordinary AI placement with the host's exact verified image.
/// A steady comparison can only spend existing time. A separate positive core
/// measurement with a distant Vision hand can maintain this stationary cue.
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
    private var comparisonOnly=false
    private var handUntil:Double?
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
    func configure(_ next:Scope?,proof verified:Proof?,comparisonOnly:Bool=false,handUntil:Double?=nil) {
        guard enabled else {return}
        lock.lock();defer {lock.unlock()}
        self.comparisonOnly=comparisonOnly
        self.handUntil=comparisonOnly ? nil:handUntil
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
                  let scores=reference.patch.compare(sample.patch),scores.confirmsSteady else {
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
        let verified=proof,base=reference,until=handUntil
        lock.unlock()
        guard let verified,let base,frame.frameID>verified.id,
              frame.capturedAtUptime>=verified.capturedAt,
              frame.capturedAtUptime<=verified.capturedAt+5 || frame.capturedAtUptime<(until ?? 0),
              let scores=base.patch.compare(patch) else {return nil}
        // The optional recorder receives only the already sampled pair. No
        // compression or file access on the camera or guidance queues.
        if scores.changed || scores.isolatedChroma || scores.peripheralReview || scores.sharedEdgeSpan != nil {
            Self.saveComparison(base, sample, scope:current, scores:scores)
        }
        PhysicalLatencyTrace.shared?.record("verified_dot_comparison",fields:[
            "centroidShift":String(scores.centroidShift),"surfaceLuma":String(scores.surfaceLuma),
            "requiresClearHand":String(scores.requiresClearHand),"weakSurfaceSpan":String(scores.weakSurfaceSpan ?? -1),"peripheralSpan":String(scores.peripheralSpan ?? -1),"sharedEdgeSpan":String(scores.sharedEdgeSpan ?? -1),"coreResult":scores.coreResult,"isolatedChroma":String(scores.isolatedChroma),
            "sequence":String(current.sequence),"streamEpoch":current.epoch.uuidString,
            "referenceFrame":String(verified.id),"frameID":String(frame.frameID),
            "blueDecision":scores.decision,"changed":String(scores.independentStop),"changeSignal":String(scores.changed),"isolatedBlue":String(scores.isolatedBlue),
            "edgePolicy":"outlineOrBoundary","supportedOld":String(scores.supportedOld),
            "supportedNew":String(scores.supportedNew),"missingOld":String(scores.missingOld),
            "missingNew":String(scores.missingNew),"lostEdges":String(scores.lostEdges),
            "addedEdges":String(scores.addedEdges)],metrics:["captureUptime":frame.capturedAtUptime,
            "local":Double(scores.local),"broad":Double(scores.broad),"noise":Double(scores.noise),
            "crossings":Double(scores.crossings),"maxRG":Double(scores.maxRG),"ambient":Double(scores.ambient),
            "coreOverlap":Double(scores.overlap),"shapeOverlap":Double(scores.shape),"fringeMass":Double(scores.fringe),
            "fringeRadius":Double(scores.radius),"fringePeak":Double(scores.fringePeak),
            "fringeCount":Double(scores.fringeCount),"fringeFraction":Double(scores.fringeFraction),
            "fringeDelta":Double(scores.fringeDelta),"coreRatio":Double(scores.ratio),
            "coreDelta":Double(scores.delta),"coreOutliers":Double(scores.outliers),
            "peakX":Double(scores.peakX),"peakY":Double(scores.peakY),
            "peakR":Double(scores.peak.x),"peakG":Double(scores.peak.y),"peakB":Double(scores.peak.z)])
        if localHold {
            lock.lock()
            if scope==current,proof==verified {
                if !scores.confirmsSteady {steady.removeAll(keepingCapacity:true)}
                else if frame.timestampSource=="cameraPresentation" {
                    steady.append(frame)
                    if steady.count>16 {steady.removeFirst()}
                }
            }
            lock.unlock()
        }
        guard scores.independentStop else {return nil}
        return Change(scope:current,proof:verified,frame:frame,scores:scores)
    }

    // A missing reference, failed crop, retired request or stale comparison
    // must never look like a steady measurement. Match original camera time.
    func receipt(frame:Frame,context:String,now:Double,forRenewal:Bool=false,pose:HandMotionPose?=nil)->Receipt? {
        lock.lock();defer {lock.unlock()}
        guard (!comparisonOnly || forRenewal),
              let scope,scope.context==context,scope.epoch==frame.streamEpoch,
              let proof,reference != nil,frame.frameID>proof.id,
              frame.capturedAtUptime>proof.capturedAt,(0..<0.2).contains(now-frame.capturedAtUptime),
              steady.contains(frame) else {return nil}
        var receipt=Receipt(sequence:scope.sequence,referenceFrame:proof.id,referenceUptime:proof.capturedAt)
        // A steady comparison alone may spend existing time but never add time.
        // Remeasure against the ORIGINAL approved footprint, never the last renewal.
        if !forRenewal,let pose,let distance=Self.clearance(pose,scope.target),
           let base=reference,let fresh=samples.last(where:{$0.frame==frame}),
           let core=base.patch.measuredCore(fresh.patch) {
            receipt.measurement = .init(frameID:frame.frameID,capturedAtUptime:frame.capturedAtUptime,
                offsetCells:core.offset,shiftCells:core.shift,clearanceCells:distance)
        }
        return receipt
    }

    // Bound the entire projected hand, including gaps between joint samples.
    // Ambiguous, multiple or sparse hands do not supply a new measurement.
    private static func clearance(_ pose:HandMotionPose,_ target:Target)->Double? {
        guard pose.reliable,pose.hands.count==1,let joints=pose.hands.first,
              joints.allSatisfy({$0.x.isFinite && $0.y.isFinite && (0.25...1).contains($0.confidence)}),
              Set(joints.filter{$0.confidence>=0.5}.map{$0.id}).count>=8,
              pose.obstructed(size:target.size)==true else {return nil}
        let x=joints.map{$0.x-Double(target.col)},y=joints.map{$0.y-Double(target.row)}
        let distance=hypot(max(0,x.min()!,-x.max()!),max(0,y.min()!,-y.max()!))
        return distance>=2 ? distance:nil
    }

    func matches(capturedAt:Double,scope expected:Scope?,proof verified:Proof?)->Bool {
        lock.lock();defer {lock.unlock()}
        return !comparisonOnly && expected != nil && scope==expected && verified != nil && verified==proof &&
            steady.contains {$0.capturedAtUptime==capturedAt}
    }

    // Only explicitly instrumented sessions save crops. Never use this
    // directory as an input to a safety decision. Bound work and file count.
    private static let pairWriter=DispatchQueue(label:"PhysicalGo.DotEvidence",qos:.utility)
    private static let pairSlot=DispatchSemaphore(value:2)
    private static var savedStops=0, savedSteady=0 // pairWriter only
    private static let savePairs=ProcessInfo.processInfo.environment["PHYSICAL_GO_SAVE_DOT_PAIRS"]=="1"
    private static func saveComparison(_ a:Sample,_ b:Sample,scope:Scope,scores:Patch.Scores) {
        guard savePairs,pairSlot.wait(timeout:.now()) == .success else{return}
        pairWriter.async {
            defer {pairSlot.signal()}
            guard scores.independentStop ? savedStops<8 : savedSteady<8 else{return}
            let directory=CaptureFolders.root.appendingPathComponent("Calibration",isDirectory:true)
            let name="DotPair-\(scope.epoch.uuidString)-\(scope.sequence)-\(a.frame.frameID)-\(b.frame.frameID).json"
            do {
                try CaptureFolders.prepareDirectory(directory)
                let entry:[String:Any]=["schema":1,"format":"RGBA8","side":Patch.side,
                    "epoch":scope.epoch.uuidString,"sequence":scope.sequence,"reference":a.frame.frameID,
                    "current":b.frame.frameID,"referenceTime":a.frame.capturedAtUptime,"currentTime":b.frame.capturedAtUptime,
                    "old":Data(a.patch.bytes).base64EncodedString(),"new":Data(b.patch.bytes).base64EncodedString(),
                    "changed":scores.independentStop,"changeSignal":scores.changed,"reason":scores.decision,"core":scores.coreResult,
                    "centroidShift":scores.centroidShift,"surfaceLuma":scores.surfaceLuma,
                    "peakX":scores.peakX,"peakY":scores.peakY,
                    "lostEdges":scores.lostEdges,"addedEdges":scores.addedEdges]
                let data=try JSONSerialization.data(withJSONObject:entry,options:[.sortedKeys])
                try data.write(to:directory.appendingPathComponent(name),options:.withoutOverwriting)
                if scores.independentStop {savedStops+=1} else {savedSteady+=1}
            } catch {
                PhysicalLatencyTrace.shared?.record("dot_pair_write_failed")
            }
        }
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
        // Extra veto for buffered pixels in the timed-only return. Even
        // one bright white core sample or strong blue return blocks it.
        private static func brightBlue(_ p:RGB)->Bool {
            p.z>185 && p.z>max(p.x,p.y)
        }
        var noResidualCore:Bool {
            for y in -20...20 {for x in -20...20 where x*x+y*y<=400 {
                let p=rgb(x,y)
                if min(p.x,p.y,p.z)>185 || Self.brightBlue(p) {return false}
            }}
            return true
        }
        private func mean(_ x:Int,_ y:Int)->RGB {
            var total=RGB.zero
            for j in -1...1 {for i in -1...1 {total += rgb(x+i,y+j)}}
            return total/9
        }

        private static func magnitude(_ c:RGB)->Float {max(abs(c.x),abs(c.y),abs(c.z))}
        struct Scores {
            let local:Float,broad:Float,noise:Float
            var peakX=0,peakY=0
            var peak=RGB.zero
            var lostEdges=0,addedEdges=0,missingOld=0,missingNew=0,confirmedContinuity=false
            var supportedOld=0,supportedNew=0
            // Only a weak, isolated feature away from a directly verified
            // core reaches this classification. A short one is steady even
            // with a hand elsewhere. A longer one cannot clear a hand.
            var sharedEdgeSpan:Int?
            var peripheralSpan:Int?
            var peripheralReview:Bool {peripheralSpan != nil}
            // A measured difference is distinct from an independent veto.
            // A nil span means the complete weak-surface review did not
            // pass. Never infer harmless variation from missing evidence.
            var weakSurfaceSpan:Int?
            // A strong peripheral color signal can never supply a steady
            // receipt for a hand, a late Vision result or a renewal gap.
            fileprivate(set) var reviewedBlue=false
            // All consumers (new comparison, proof rollover, hand receipt
            // and coordinator) must agree. Diagnostic color classifications
            // can neither create a stop nor erase an unresolved hand check.
            enum Verdict { case steady, needsClearHand, stop }
            var verdict:Verdict {
                if changed {
                    if reviewedBlue {return .needsClearHand}
                    guard weakSurfaceSpan != nil, coreResult=="steady",
                          max(supportedOld,supportedNew)<=8, local<52,
                          broad<9, noise<8, ambient<12 else {return .stop}
                }
                let extent=max(weakSurfaceSpan ?? 0,peripheralSpan ?? 0,sharedEdgeSpan ?? 0)
                return extent>=Patch.boundarySpan ? .needsClearHand : .steady
            }
            var independentStop:Bool {verdict == .stop}
            var requiresClearHand:Bool {verdict == .needsClearHand}
            var confirmsSteady:Bool {verdict == .steady}
            var unsupportedResponse=false
            var contourChanged:Bool {(lostEdges>8 || addedEdges>8) && !confirmedContinuity && !unsupportedResponse}
            var isolatedChroma=false
            var isolatedBlue:Bool {isolatedChroma && maxRG<22} // historical trace
            var centroidShift:Float = -1, surfaceLuma:Float = -1, centerOffset:Float = -1
            var coreResult="unmeasured"
            var decision="belowThreshold"
            var crossings=0
            var maxRG:Float=0, ambient:Float=0, overlap:Float=0, shape:Float=0, fringe:Float=0
            var radius:Float=0,fringePeak:Float=0,fringeDelta:Float=0,ratio:Float=0,delta:Float=0
            var outliers=0,fringeCount=0,fringeFraction:Float=0
            var changed:Bool {contourChanged || broad>=max(25,noise*4) || (local>=max(38,noise*5) && !isolatedChroma)}
        }

        // Compare the existing bright return at its fixed location with all
        // eight one-sample offsets. The two energies are invariant under
        // translation with zero padding, so maximum dot product is exactly
        // minimum squared error. Integer samples keep ties symmetric.
        private static func registeredCore(_ support:[Int:Int32],_ next:[Int:Int32])->Bool {
            func correlation(_ offset:Int)->Int32 {
                var sum:Int32=0
                for (k,w) in support {sum += w*(next[k+offset] ?? 0)}
                return sum
            }
            let fixed=correlation(0)
            guard fixed>0 else {return false}
            for dy in -1...1 {for dx in -1...1 where dx != 0 || dy != 0 {
                if correlation(dy*side+dx)>=fixed {return false}
            }}
            return true
        }

        // This is a veto check on an already verified lit pair, never a way
        // to find a target. Only a strong, compact white core in BOTH crops
        // can explain a remote color fluctuation. Dim and colored returns
        // retain the ordinary stop. All coordinates use the same frozen grid.
        func measuredCore(_ next:Patch)->(offset:Double,shift:Double)? {
            var s=Scores(local:0,broad:0,noise:0)
            // Extending authority during a distant reach has a separate
            // one-sample contract with the driver. Do not extend that limit.
            guard sameCore(next,changes:[],scores:&s),s.centroidShift<1,s.fringeCount==0,
                  s.overlap>=0.75,s.shape>=0.8 else {return nil}
            return (Double(s.centerOffset)/40,Double(s.centroidShift)/40)
        }

        // Compare with the approved reference in the frozen 40-sample grid.
        // This is a bound on position alone. A displaced footprint, loss of
        // support or a changed surface can fail independently inside it.
        static func withinHoldTolerance(_ shift:SIMD2<Float>)->Bool {
            let limit:Float=40 * 0.25
            return shift.x*shift.x+shift.y*shift.y < limit*limit
        }

        private func sameCore(_ next:Patch,changes:[SIMD2<Int>],scores:inout Scores)->Bool {
            var a=RGB.zero,b=RGB.zero
            var shared:Float=0
            var points=[(pt:SIMD2<Float>,u:Float,v:Float,peak:Float,delta:Float)]()
            var contact=false
            var blueSites=[SIMD2<Float>]()
            for j in -20...20 {for i in -20...20 where i*i+j*j<=400 {
                let old=rgb(i,j),new=next.rgb(i,j)
                let u=max(0,min(old.x,old.y,old.z)-185)
                let v=max(0,min(new.x,new.y,new.z)-185)
                // A rival can disappear in a window mean. Classify each
                // candidate against both lit cores after locating them.
                if Self.brightBlue(old) || Self.brightBlue(new) {
                    // A new or lost blue peak outside the shared white
                    // support can REDUCE the residual of an overlapping
                    // window. Apply the individual-sample check on every
                    // core review before choosing a surface explanation.
                    if min(u,v)==0 && abs(old.z-new.z)>=38 {
                        scores.decision="blueReturn"
                        return false
                    }
                    blueSites.append(SIMD2(Float(i),Float(j)))
                }
                if u==0 && v==0 {continue}
                if changes.contains(where:{abs(i-$0.x)<=3 && abs(j-$0.y)<=3}) {contact=true}
                let pt=RGB(Float(i),Float(j),1)
                a+=pt*u;b+=pt*v;shared+=min(u,v)
                points.append((SIMD2(pt.x,pt.y),u,v,max(Self.magnitude(old),Self.magnitude(new)),Self.magnitude(old-new)))
                if points.count>100 {scores.decision="coreArea";return false}
            }}
            scores.decision="weakCore"
            guard min(a.z,b.z)>=900 else {return false}
            let old=SIMD2(a.x,a.y)/a.z,new=SIMD2(b.x,b.y)/b.z
            func square(_ v:SIMD2<Float>)->Float {v.x*v.x+v.y*v.y}
            scores.centroidShift=sqrt(square(old-new))
            scores.centerOffset=sqrt(square(new))
            if contact {scores.decision="coreContact";return false}
            let displacement=square(old-new)
            if displacement>=1 || scores.local>=52 {
                // A channel winning by a single count inside the shared
                // white center is not evidence of a second return. Require
                // the same bright, near-neutral sample in BOTH views.
                // Any unsupported site still vetoes the entire explanation.
                for site in blueSites {
                    let x=Int(site.x),y=Int(site.y)
                    let a=rgb(x,y),b=next.rgb(x,y)
                    guard displacement<1, max(square(site-old),square(site-new))<=9,
                          min(a.min(),b.min())>=220, max(a.max()-a.min(),b.max()-b.min())<22,
                          Self.magnitude(a-b)<9 else {
                        scores.decision="blueReturn"
                        return false
                    }
                }
            }
            scores.decision="corePosition"
            guard square(old)<=144,square(new)<=144,Self.withinHoldTolerance(old-new) else {return false}
            // For shifts of a sample or more, explain the variation only by
            // reweighting the same compact, continuously illuminated support.
            // A cut, new peak or translated pattern is independent evidence.
            if displacement>=1 {
                guard points.allSatisfy({$0.u>0 && $0.v>0 &&
                        max(square($0.pt-old),square($0.pt-new))<=36}) else {return false}
            }
            // This threshold is HALF A SAMPLE squared, in sample units.
            // It selects a registration check, never the grid tolerance.
            if displacement>0.5*0.5 || scores.local>=52 {
                var first=[Int:Int32](),second=[Int:Int32]()
                var rim=[Int]()
                var brightening=false
                for p in points {
                    let x=Int(p.pt.x),y=Int(p.pt.y)
                    let k=y*Self.side+x
                    if scores.local>=52 {
                        // A bright spot can lose a small part of its center
                        // without noticeably moving the centroid.
                        guard p.delta<52, min(rgb(x,y).min(),next.rgb(x,y).min())>=185-35.0/2
                            else {return false}
                    }
                    if abs(p.u-p.v)>=35 {
                        // A threshold crossing along the bright boundary can
                        // change the white weight without adding a new peak.
                        // Require one contiguous one- or two-sample excursion
                        // on just one side, bright in both views. A dark cut,
                        // an isolated peak or opposing edges still veto.
                        guard rim.count<2, min(p.u,p.v)==0 else {return false}
                        let a=rgb(x,y),b=next.rgb(x,y)
                        guard min(a.min(),b.min())>=185-35.0/2,
                              min(a.max(),b.max())>=185+35,
                              abs(a.max()-b.max())<35 else {return false}
                        if let prior=rim.first {
                            let step=abs(k-prior)
                            guard (step==1 || step==Self.side),brightening==(p.v>p.u) else {return false}
                        }
                        brightening=p.v>p.u
                        rim.append(k)
                    }
                    if p.u>0 {first[k]=Int32(p.u)}
                    if p.v>0 {second[k]=Int32(p.v)}
                }
                for k in rim {
                    // Each crossing must touch the same strong sample in
                    // both exposures. Use all original weights for alignment.
                    guard [k-1,k+1,k-Self.side,k+Self.side].contains(where:{
                        (first[$0] ?? 0)>=35 && (second[$0] ?? 0)>=35
                    }) else {return false}
                }
                guard Self.registeredCore(first,second) else {return false}
            }
            // Keep the two overlap statistics solely for replay. Neither
            // the footprint intersection nor its normalization gates light.
            scores.overlap=shared/max(a.z,b.z)
            scores.ratio=min(a.z,b.z)/max(a.z,b.z)
            // In a verified stationary hold, changes in edge brightness
            // and relative gain do not by themselves change the indicated
            // intersection. Record them without creating a second veto.
            for p in points {
                scores.shape+=min(p.u/a.z,p.v/b.z)
                scores.delta+=p.delta
                let radius2=max(square(p.pt-old),square(p.pt-new))
                if p.delta>=38 {scores.outliers+=1}
                if radius2<=36 {continue}
                scores.fringeCount+=1
                scores.radius=max(scores.radius,sqrt(radius2))
                scores.fringePeak=max(scores.fringePeak,p.peak)
                scores.fringeDelta=max(scores.fringeDelta,p.delta)
                scores.fringe+=max(p.u,p.v)
            }
            scores.delta/=Float(points.count)
            scores.fringeFraction=scores.fringe/min(a.z,b.z)
            // A centroid can fall in a dark gap. Require a bright sample
            // at its center or an immediate axial neighbor in each view.
            func supported(_ center:SIMD2<Float>,_ first:Bool)->Bool {
                points.contains {p in
                    let weight=first ? p.u:p.v
                    return weight>=35 && square(p.pt-center)<=1.25
                }
            }
            scores.decision="coreCenter"
            return supported(old,true) && supported(new,false)
        }
        // Neighbouring 5x5 samples share pixels. Count one contiguous
        // excursion once, with a fixed diameter and no other affected area.
        private static func oneRegion(_ sites:[SIMD2<Int>])->Bool {
            guard let first=sites.first,sites.count<=9 else {return false}
            var region=[first]
            for site in sites {
                if sites.contains(where:{abs($0.x-site.x)>8 || abs($0.y-site.y)>8}) {return false}
            }
            var i=0
            while i<region.count {
                let p=region[i]
                for q in sites where abs(p.x-q.x)<=2 && abs(p.y-q.y)<=2 && !region.contains(q) {
                    region.append(q)
                }
                i+=1
            }
            return region.count==sites.count
        }
        // Use the entire 41x41 surface sampled by the dot monitor, including
        // on frames with no color alarm. The rest of the patch supplies the
        // filter margin and existing ambient reference. No board coordinates.
        private static func gradients(_ bytes:[UInt8])->[SIMD2<Int>] {
            var l=[Int](repeating:0,count:45*45)
            for j in 0..<45 {for i in 0..<45 {
                let k=((j+10)*Self.side+i+10)*4
                l[j*45+i]=(77*Int(bytes[k])+150*Int(bytes[k+1])+29*Int(bytes[k+2])+128)>>8
            }}
            var g=[SIMD2<Int>](repeating:.zero,count:43*43)
            for j in 0..<43 {for i in 0..<43 {
                let k=(j+1)*45+i+1
                let a=l[k-46],b=l[k-44],c=l[k+44],d=l[k+46]
                g[j*43+i]=SIMD2(b-a+d-c+2*(l[k+1]-l[k-1]),c-a+d-b+2*(l[k+45]-l[k-45]))
            }}
            return g
        }
        // Directed Sobel matching within one sample and 45 degrees. Look
        // separately for lost and added contours. Lower contrast pairs
        // use hysteresis on this resampled view. A lone changed sample can
        // affect eight Sobel neighbors, so require more in one connected contour.
        private static func peakMissing(_ a:[SIMD2<Int>],_ b:[SIMD2<Int>],continuity:Bool=false,supported:Bool=false,
                                        component:(([Int])->Void)?=nil)->Int {
            // Scattered mismatches in the same window need not be part of
            // one contour. Count only connected edge samples. Leave the
            // one-sample border unmarked so every neighbor is in bounds.
            var mask=[Bool](repeating:false,count:43*43)
            @inline(__always) func lost(_ k:Int)->Int {
                let v=a[k],strength=abs(v.x)+abs(v.y)
                guard strength>=80 else {return 0}
                // On review ask whether the directed edge is still present
                // at the existing weak support floor, regardless of its
                // original contrast. Never change the search radius or angle.
                let minimum = !continuity && strength>=140 ? 100 : 55
                for y in -1...1 {for x in -1...1 {
                    let w=b[k+y*43+x]
                    guard abs(w.x)+abs(w.y)>=minimum else {continue}
                    let dot=v.x*w.x+v.y*w.y
                    if dot>0 && abs(v.x*w.y-v.y*w.x)<=dot {return 0}
                }}
                return 1
            }
            var count=0
            for j in 1...41 {for i in 1...41 {
                let k=j*43+i
                if lost(k)>0 {mask[k]=true;count+=1}
            }}
            guard count>0 else {return 0}
            var peak=0,queue=[Int]()
            for k in mask.indices where mask[k] {
                mask[k]=false
                queue.removeAll(keepingCapacity:true)
                queue.append(k)
                var cursor=0
                while cursor<queue.count {
                    let site=queue[cursor]
                    cursor+=1
                    for j in -1...1 {for i in -1...1 {
                        let n=site+j*43+i
                        if mask[n] {mask[n]=false;queue.append(n)}
                    }}
                }
                if queue.count>8 {component?(queue)}
                if !supported || structuralSupport(queue,a) {peak=max(peak,queue.count)}
            }
            return peak
        }
        // The sensitive map requests review. An edge-only change on a
        // directly steady, otherwise quiet pair needs object-scale support.
        // Two nearby opposite responses can be a thin line. Look for
        // opposite faces on BOTH axes spanning at least the 5x5 sampling
        // window, with consistent polarity (bright inside or dark inside).
        // An open boundary can independently qualify using only the strong
        // band, over at least a quarter of the 40-sample intersection pitch.
        private static let boundarySpan=10 // a quarter of the normalized grid pitch
        private static func structuralSupport(_ sites:[Int],_ field:[SIMD2<Int>])->Bool {
            guard sites.count>8 else {return false}
            var lo=SIMD4<Int>(repeating:43),hi=SIMD4<Int>(repeating:-1)
            var strong=0,left=43,right = -1,top=43,bottom = -1
            for k in sites {
                let g=field[k],x=k%43,y=k/43
                let horizontal=abs(g.x)>=abs(g.y)
                let face=horizontal ? (g.x>0 ? 0:1):(g.y>0 ? 2:3)
                let location=horizontal ? x:y
                lo[face]=min(lo[face],location)
                hi[face]=max(hi[face],location)
                if abs(g.x)+abs(g.y)>=140 {
                    strong+=1
                    left=min(left,x);right=max(right,x)
                    top=min(top,y);bottom=max(bottom,y)
                }
            }
            let bright=hi[1]-lo[0]>=4 && hi[3]-lo[2]>=4
            let dark=hi[0]-lo[1]>=4 && hi[2]-lo[3]>=4
            return bright || dark || (strong>8 && max(right-left,bottom-top)>=boundarySpan)
        }
        // A secondary channel excursion isn't a second witness when its
        // own pixels are needed to form a weak, unsupported edge. Require
        // both tests below on the original pair. Neither creates a reference
        // or changes the samples used by any independent detector.
        private func sharedWeakEdgeSpan(_ other:Patch, sites:[SIMD2<Int>],channel:Int,
                                    edge:[SIMD2<Int>],reference:[SIMD2<Int>])->Int? {
            var groups=[[Int]]()
            _=Self.peakMissing(edge,reference,continuity:true) {groups.append($0)}
            guard groups.count==1 else {return nil}
            let group=groups[0]
            // Reject any strong sample or contact with either bright core.
            func remote(_ x:Int,_ y:Int)->Bool {
                for j in y-1...y+1 {for i in x-1...x+1 {
                    let a=rgb(i,j),b=other.rgb(i,j)
                    if min(a.x,a.y,a.z)>185 || min(b.x,b.y,b.z)>185 {return false}
                }}
                return true
            }
            guard group.allSatisfy({k in
                abs(edge[k].x)+abs(edge[k].y)<140 && remote(k%43-21,k/43-21)
            }) else {return nil}

            func covers(_ site:SIMD2<Int>,_ k:Int)->Bool {
                abs(k%43-21-site.x)<=2 && abs(k/43-21-site.y)<=2
            }
            // A flat color offset can join the ends of an unrelated
            // near-threshold contour. Require an aligned gradient in the
            // channel difference itself, using a complete interior stencil.
            func contributes(_ k:Int)->Bool {
                for j in -1...1 {for i in -1...1 {
                    guard sites.contains(where:{covers($0,k+43*j+i)}) else {return false}
                }}
                let x=k%43-21,y=k/43-21
                let center=((32+y)*Self.side+32+x)*4+channel
                func delta(_ i:Int,_ j:Int)->Int {
                    let n=center+4*(i+j*Self.side)
                    return Int(bytes[n])-Int(other.bytes[n])
                }
                let a=delta(-1,-1),b=delta(1,-1),c=delta(-1,1),d=delta(1,1)
                let u=b-a+d-c+2*(delta(1,0)-delta(-1,0))
                let v=c-a+d-b+2*(delta(0,1)-delta(0,-1))
                let w=edge[k],dot=u*w.x+v*w.y
                return abs(u)+abs(v)>=80 && dot>0 && abs(u*w.y-v*w.x)<=dot
            }
            // Every flagged window must see the same component. Restore
            // just the shared channel on the union of the actual samples.
            var restored=bytes
            for site in sites {
                guard group.contains(where:{k in
                    covers(site,k) && contributes(k)
                }) else {return nil}
                for y in site.y-2...site.y+2 {for x in site.x-2...site.x+2 {
                    guard remote(x,y) else {return nil}
                    let index=((32+y)*Self.side+32+x)*4+channel
                    restored[index]=other.bytes[index]
                }}
            }
            guard Self.peakMissing(Self.gradients(restored),reference,continuity:true)<=8 else {return nil}

            // A patch boundary could itself split an edge. Independently
            // restore the complete Sobel stencils and discount only samples
            // centered INSIDE the color window that lose candidate strength.
            // Keep all other gradients, including unrelated edges, untouched.
            for site in sites {
                for y in site.y-3...site.y+3 {for x in site.x-3...site.x+3 {
                    let index=((32+y)*Self.side+32+x)*4+channel
                    restored[index]=other.bytes[index]
                }}
            }
            let full=Self.gradients(restored)
            var remaining=edge
            for k in group where sites.contains(where:{covers($0,k)}) {
                if abs(full[k].x)+abs(full[k].y)<80 {remaining[k] = .zero}
            }
            guard Self.peakMissing(remaining,reference,continuity:true)<=8 else {return nil}
            var left=43,right=0,top=43,bottom=0
            for k in group {
                left=min(left,k%43);right=max(right,k%43)
                top=min(top,k/43);bottom=max(bottom,k/43)
            }
            return max(right-left,bottom-top)
        }

        // Each center must lie inside every other 5x5 window. At the
        // two-sample stride this permits at most a 2x2 cluster. Require
        // one channel, one polarity, quiet mean luma and no target contact.
        private static func sharedChannel(_ sites:[SIMD2<Int>],
                                          excursions:[(SIMD2<Int>,RGB)])->Int? {
            guard let first=sites.first,sites.count<=4,
                  let delta=excursions.first(where:{$0.0==first})?.1 else {return nil}
            let channel=abs(delta.x)>=22 ? 0:1
            guard abs(delta[channel])>=22 else {return nil}
            for site in sites {
                guard site.x*site.x+site.y*site.y>=100,
                      sites.allSatisfy({abs(site.x-$0.x)<=2 && abs(site.y-$0.y)<=2}) else {return nil}
            }
            // Every secondary site necessarily exceeds the RMS floor.
            // Even subthreshold excursions must overlap the same region.
            for (site,value) in excursions {
                guard abs(value[1-channel])<22,abs(value[channel])==magnitude(value),
                      delta[channel]*value[channel]>0,
                      sites.allSatisfy({abs(site.x-$0.x)<=4 && abs(site.y-$0.y)<=4}) else {return nil}
            }
            return channel
        }
        // The square edge map extends beyond the circular target area.
        // Measure separate peripheral tint and unsupported edge only
        // after the core, proximity, structure and contrast checks pass.
        private func quietCornerSpan(_ other:Patch, light:RGB, sites:[SIMD2<Int>],
                                 excursions:[(SIMD2<Int>,RGB)], edge:[SIMD2<Int>],
                                 reference:[SIMD2<Int>])->Int? {
            let alarms=excursions.filter { sites.contains($0.0) }
            guard Self.sharedChannel(sites,excursions:alarms) != nil,
                  excursions.count<=25,let start=sites.first else {return nil}
            // All detectable tint must be contiguous, outside the core
            // neighborhood and under half a pitch across.
            var region=[start]
            for (site,_) in excursions {
                guard site.x*site.x+site.y*site.y>=100,
                      excursions.allSatisfy({abs(site.x-$0.0.x)<20 && abs(site.y-$0.0.y)<20}) else {return nil}
            }
            var i=0
            while i<region.count {
                let p=region[i]
                for (q,_) in excursions where abs(q.x-p.x)<=2 && abs(q.y-p.y)<=2 && !region.contains(q) {
                    region.append(q)
                }
                i+=1
            }
            guard region.count==excursions.count else {return nil}
            var groups=[[Int]]()
            _=Self.peakMissing(edge,reference,continuity:true) {groups.append($0)}
            guard groups.count==1,let group=groups.first,
                  group.count<2*Self.boundarySpan,!Self.structuralSupport(group,edge) else {return nil}
            var strong=0
            for k in group {
                let x=k%43-21,y=k/43-21
                guard x*x+y*y>400,
                      group.allSatisfy({abs(k%43-$0%43)<Self.boundarySpan && abs(k/43-$0/43)<Self.boundarySpan}),
                      region.allSatisfy({abs(x-$0.x)>4 || abs(y-$0.y)>4}) else {return nil}
                if abs(edge[k].x)+abs(edge[k].y)>=140 {strong+=1}
                // A single strong sample is not a boundary. Check for
                // additional color or luminance changes at the edge itself.
                var total=RGB.zero
                for j in y-2...y+2 {for i in x-2...x+2 {
                    let a=rgb(i,j),b=other.rgb(i,j)
                    guard min(a.x,a.y,a.z)<=185,min(b.x,b.y,b.z)<=185 else {return nil}
                    total+=b-a
                }}
                let v=total/25-light
                guard strong<=1,Self.magnitude(v)<22,
                      abs(0.299*v.x+0.587*v.y+0.114*v.z)<9 else {return nil}
            }
            // The features have been independently bounded. Measure each
            // in the same normalized units as a shared weak edge. The gap
            // between disconnected changes contributes no physical extent.
            func span(_ points:[SIMD2<Int>])->Int {
                var lo=points[0],hi=lo
                for p in points.dropFirst() {
                    lo=SIMD2(min(lo.x,p.x),min(lo.y,p.y))
                    hi=SIMD2(max(hi.x,p.x),max(hi.y,p.y))
                }
                return max(hi.x-lo.x,hi.y-lo.y)
            }
            // The RMS floor also picks up neighboring tint of another
            // color. Count each channel and polarity separately for extent.
            // A tie belongs to both. Preserve the combined envelope above,
            // and keep the entire span of any coherent response, even when
            // its strongest sites are disconnected in this sample.
            var extent=span(group.map {SIMD2($0%43-21,$0/43-21)})
            for channel in 0..<3 {
                for sign:Float in [-1,1] {
                    var sites=[SIMD2<Int>]()
                    for (point,delta) in excursions where sign*delta[channel]==Self.magnitude(delta) {
                        sites.append(point)
                    }
                    if !sites.isEmpty {extent=max(extent,span(sites))}
                }
            }
            return extent
        }
        // Review a strong blue peak only on the original lit pair. The
        // reference footprint, all secondary windows and their margins must
        // agree. A single maximum cannot describe contact or surface extent.
        private func sharedBrightNeighbor(_ next:Patch,_ x:Int,_ y:Int)->Bool {
            for (dx,dy) in [(0,1),(0,-1),(1,0),(-1,0)] {
                let i=x+dx,j=y+dy
                if i*i+j*j<=400 && min(rgb(i,j).min(),next.rgb(i,j).min())>=220 {return true}
            }
            return false
        }

        private func remoteBlue(_ next:Patch,light:RGB,sites:[SIMD2<Int>],
                                crossings:[SIMD2<Int>],scores:Scores)->Bool {
            guard scores.coreResult=="steady",scores.fringeCount==0,
                  scores.overlap>=0.75,scores.shape>=0.8,
                  !scores.contourChanged,scores.broad<9,scores.noise<8,
                  scores.ambient<12,scores.maxRG<22,Self.oneRegion(crossings),
                  !sites.isEmpty else {return false}
            for site in sites {
                guard site.x*site.x+site.y*site.y>=100,
                      crossings.contains(where:{abs(site.x-$0.x)<=4 && abs(site.y-$0.y)<=4})
                      else {return false}
                var luma:Float=0,blue:Float=0
                for j in -3...3 {for i in -3...3 {
                    let a=rgb(site.x+i,site.y+j),b=next.rgb(site.x+i,site.y+j)
                    // The 5x5 change window must be separate from the spot.
                    // Its one-sample guard can touch the dim shoulder of
                    // that same registered spot. Require an axial neighbor
                    // in the shared white support, with no white or blue
                    // return at the guard pixel in either exposure.
                    if abs(i)>2 || abs(j)>2 {
                        if max(a.z,b.z)>185 {
                            guard a.x>a.z, b.x>b.z, max(a.min(),b.min())<=185,
                                  Self.magnitude(a-b)<22,
                                  sharedBrightNeighbor(next,site.x+i,site.y+j) else {return false}
                        }
                        continue
                    }
                    guard max(a.z,b.z)<=185 else {return false}
                    let c=b-a-light
                    // Prevent color cancellation from masking a large
                    // single-channel excursion in a low-luma window.
                    guard max(abs(c.x),abs(c.y))<38,0.114*abs(c.z)<9 else {return false}
                    blue+=c.z
                    luma+=abs(0.299*c.x+0.587*c.y+0.114*c.z)
                }}
                guard blue*scores.peak.z>0,luma/25<9 else {return false}
            }
            return true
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
            var peak=RGB.zero,peakX=0,peakY=0
            var maxRG:Float=0
            var crossings=[SIMD2<Int>]()
            var firstColor=RGB.zero,consistentColor=true
            var secondary=[SIMD2<Int>]()
            // All sites count for spatial extent. Only the legacy compact
            // pattern classifier below may use a truncated shortlist.
            var surfaceSites=[SIMD2<Int>]()
            var peakLuma:Float=0
            var excursions=[(SIMD2<Int>,RGB)]()
            var channelAlarm=false
            var changes=[Float]()
            // A compact change (covered or displaced light) and a broader one
            // (a different reflecting surface) are independent reasons to stop.
            for y in stride(from:-18,through:18,by:2) {
                for x in stride(from:-18,through:18,by:2) where x*x+y*y<=324 {
                    var delta=RGB.zero
                    for j in -2...2 {for i in -2...2 {
                        delta += next.rgb(x+i,y+j)-rgb(x+i,y+j)
                    }}
                    let residual=delta/25-light
                    let change=Self.magnitude(residual)
                    maxRG=max(maxRG,abs(residual.x),abs(residual.y))
                    peakLuma=max(peakLuma,abs(0.299*residual.x+0.587*residual.y+0.114*residual.z))
                    // Require quiet surroundings for a joint explanation.
                    // A second low-contrast patch can stay below every
                    // single-channel threshold. Check RMS over all channels.
                    // Only 25 centers on this grid can overlap a 5x5
                    // window. Keep one more to force rejection beyond that.
                    if excursions.count<=25,
                       residual.x*residual.x+residual.y*residual.y+residual.z*residual.z>=3*9*9 {
                        excursions.append((SIMD2(x,y),residual))
                    }
                    // Retain independent red/green alarms elsewhere. A
                    // material color change can be explained only locally.
                    if change>=22 {surfaceSites.append(SIMD2(x,y))}
                    if change>=38 || max(abs(residual.x),abs(residual.y))>=22 {
                        secondary.append(SIMD2(x,y))
                    }
                    if change>=38 {
                        if max(abs(residual.x),abs(residual.y))>=22 {channelAlarm=true}
                        if crossings.isEmpty {firstColor=residual}
                        let product=firstColor*residual
                        if product.x+product.y+product.z<=0 {consistentColor=false}
                        crossings.append(SIMD2(x,y))
                    }
                    if change>local {local=change;peak=residual;peakX=x;peakY=y}
                    changes.append(change)
                }
            }
            var scores=Scores(local:local,broad:changes.sorted()[changes.count/2],noise:noise,
                              peakX:peakX,peakY:peakY,peak:peak)
            // The maximum over overlapping windows and channels can select
            // one chroma outlier on a quiet edge. Never wait for another
            // frame. Require every crossing to be the same isolated event.
            scores.crossings=crossings.count
            scores.maxRG=maxRG
            scores.ambient=Self.magnitude(light)
            let before=Self.gradients(bytes),after=Self.gradients(next.bytes)
            scores.lostEdges=Self.peakMissing(before,after)
            scores.addedEdges=Self.peakMissing(after,before)
            guard scores.changed else {return scores}
            // Separate two questions on the same exposure. Did the
            // verified spot stay put? Did the surrounding surface change?
            // Never infer stability from a centroid alone: a symmetric
            // eclipse or a split can leave its first moment unchanged.
            let stable=sameCore(next,changes:crossings,scores:&scores)
            scores.coreResult=stable ? "steady":scores.decision
            if local>=52 {
                scores.reviewedBlue = peakLuma<9 && remoteBlue(next,light:light,sites:surfaceSites,
                                                              crossings:crossings,scores:scores)
                scores.decision=scores.reviewedBlue ? "remoteBlueNeedsClearHand":"strong"
                return scores
            }
            guard stable else {return scores}
            // Review the physical evidence before *any* interpretation of
            // hue, sign, proximity, disconnected sites or edge continuity.
            // The same limits apply when both raw detectors fired.
            if scores.broad<9 && noise<8 && scores.ambient<12 {
                var extent=0
                func measure(_ group:[Int]) {
                    var left=43,right=0,top=43,bottom=0
                    for k in group {
                        left=min(left,k%43);right=max(right,k%43)
                        top=min(top,k/43);bottom=max(bottom,k/43)
                    }
                    extent=max(extent,max(right-left,bottom-top))
                }
                if scores.contourChanged {
                    scores.decision="surfaceEdges"
                    scores.missingOld=Self.peakMissing(before,after,continuity:true)
                    scores.missingNew=Self.peakMissing(after,before,continuity:true)
                    scores.supportedOld=Self.peakMissing(before,after,continuity:true,supported:true,component:measure)
                    scores.supportedNew=Self.peakMissing(after,before,continuity:true,supported:true,component:measure)
                    guard scores.supportedOld<=8 && scores.supportedNew<=8 else {return scores}
                }
                // Measure connected windows at the existing secondary
                // threshold in every channel. Empty space between unrelated
                // responses never contributes to the span of either one.
                var remaining=surfaceSites
                while let first=remaining.popLast(),extent<Self.boundarySpan {
                    var group=[first],index=0
                    while index<group.count {
                        let point=group[index]
                        remaining.removeAll { other in
                            guard abs(other.x-point.x)<=2 && abs(other.y-point.y)<=2 else {return false}
                            group.append(other)
                            return true
                        }
                        index+=1
                    }
                    measure(group.map {($0.y+21)*43+$0.x+21})
                }
                scores.weakSurfaceSpan=extent
            }
            if scores.contourChanged {
                scores.decision="surfaceEdges"
                guard local<38,scores.weakSurfaceSpan != nil else {return scores}
                // Finalize the edge verdict before combining signals. A
                // directed match at lower contrast resolves the raw alarm.
                // A single compact peripheral sub-alarm tint then carries
                // exactly the same weight as on a frame without that alarm.
                if scores.missingOld<=8 && scores.missingNew<=8 {
                    if !secondary.isEmpty {
                        let alarms=excursions.filter {secondary.contains($0.0)}
                        guard excursions.count<=25,
                              excursions.allSatisfy({$0.0.x*$0.0.x+$0.0.y*$0.0.y>=100}),
                              Self.sharedChannel(secondary,excursions:alarms) != nil else {return scores}
                    }
                    scores.confirmedContinuity=true
                    scores.decision="continuousEdges"
                    return scores
                }
                var sharedSpan:Int?
                if !secondary.isEmpty {
                    guard peakLuma<9,(scores.lostEdges>8) != (scores.addedEdges>8) else {return scores}
                    let added=scores.addedEdges>8
                    let source=added ? next:self,other=added ? self:next
                    let edge=added ? after:before,reference=added ? before:after
                    if let channel=Self.sharedChannel(secondary,excursions:excursions) {
                        sharedSpan=source.sharedWeakEdgeSpan(other,sites:secondary,channel:channel,
                                edge:edge,reference:reference)
                    }
                    if sharedSpan == nil {
                        guard let extent=source.quietCornerSpan(other,light:added ? -light:light,sites:secondary,
                                excursions:excursions,edge:edge,reference:reference) else {return scores}
                        scores.peripheralSpan=extent
                    }
                }
                scores.unsupportedResponse=true
                scores.sharedEdgeSpan=sharedSpan
                scores.decision=scores.peripheralReview ? "quietCorner":(sharedSpan == nil ? "unsupportedEdges":"sharedWeakEdge")
            }
            else if scores.broad>=9 {scores.decision="broad"}
            else if noise>=8 {scores.decision="noise"}
            else if scores.ambient>=12 {scores.decision="ambient"}
            else if !consistentColor {scores.decision="mixedSign"}
            else if !Self.oneRegion(crossings) {scores.decision="region"}
            else if crossings.contains(where:{$0.x*$0.x+$0.y*$0.y<100}) {scores.decision="nearTarget"}
            else {
                guard !channelAlarm else {scores.decision="color";return scores}
                // Diagnostic only. Neither surface brightness nor a stable
                // edge map can establish an optical return.
                scores.surfaceLuma=0
                for site in secondary {
                    guard crossings.contains(where:{abs(site.x-$0.x)<=4 && abs(site.y-$0.y)<=4}) else {
                        scores.decision="separateChange";return scores
                    }
                    var total:Float=0
                    for y in (site.y-2)...(site.y+2) {for x in (site.x-2)...(site.x+2) {
                        let c=next.rgb(x,y)-rgb(x,y)-light
                        total+=abs(0.299*c.x + 0.587*c.y + 0.114*c.z)
                    }}
                    scores.surfaceLuma=max(scores.surfaceLuma,total/25)
                }
                scores.isolatedChroma=true
                scores.decision=scores.fringe>0 ? "steadyFringe":(scores.overlap<0.90 ? "steadyShape":"steadyCore")
            }
            return scores
        }
    }
}
