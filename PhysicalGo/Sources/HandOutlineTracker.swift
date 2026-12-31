import Foundation

struct HandOutlineFrame:Codable {
    struct WhiteStone:Codable {
        let x:Double,y:Double,radiusX:Double,radiusY:Double
        func contains(x:Double,y:Double)->Bool {
            // Mask only the fitted stone itself. Expanding into its shadow
            // can erase a narrow fingertip beside an otherwise visible stone.
            pow((x-self.x)/radiusX,2)+pow((y-self.y)/radiusY,2)<=1
        }
    }
    struct Pixel:Codable {
        var red:Float,green:Float,light:Float
        static let invalid=Pixel(red:0,green:0,light:-1)
        var valid:Bool {light>=0}
    }
    let width:Int
    let cells:Int
    let pixels:[Pixel]
    var whiteStones:[WhiteStone]=[]
    var boundary:HandBoardBoundary?=nil
    // An available, very dark raw patch can have no reliable chroma.
    // Keep it invalid for recognition and tracking. Direct brightness
    // can be consulted for visibility and for local contrast only.
    var darkLight:[Int:Float]?=nil
    // Separate from stationary visibility and never a valid color sample.
    var outlineDark:[Int:Float]?=nil
    static let scale=10.0,margin=2.0
    func grid(_ index:Int)->(Double,Double) {
        (Double(index%width)/Self.scale-Self.margin,Double(index/width)/Self.scale-Self.margin)
    }
    func index(x:Double,y:Double)->Int? {
        let col=Int(((x+Self.margin)*Self.scale).rounded()),row=Int(((y+Self.margin)*Self.scale).rounded())
        guard col>=0,row>=0,col<width,row<width else {return nil};return row*width+col
    }
    var verifiedWhiteStones:[WhiteStone] {
        whiteStones.filter {stone in
            guard (0.32...0.60).contains(stone.radiusX),(0.32...0.65).contains(stone.radiusY) else {return false}
            // Current round-shape evidence also needs a bright, neutral core.
            // A saved stone or a skin-colored fingertip is not clearance.
            return (0...8).allSatisfy {step in
                let angle=Double(step)*Double.pi/4,r=step==8 ? 0.0:0.5
                guard let i=index(x:stone.x+cos(angle)*stone.radiusX*r,y:stone.y+sin(angle)*stone.radiusY*r) else {return false}
                let p=pixels[i],red=Double(p.red),green=Double(p.green)
                return p.valid && p.light>=0.65 && sqrt(red*red+green*green+(red+green)*(red+green))<=0.12
            }
        }
    }
}

/// A pose seeds a foreground appearance and location; subsequent tracking uses
/// image changes against a frozen clear view, not skin-color assumptions.
/// Missing joints never constitute clearance. Two visual clear views confirm
/// an exit while the original first-clear time remains available for the clock.
struct HandOutlineTracker {
    /// Saved at recording start and on a prolonged pose/outline disagreement.
    /// Captures the frozen background so a stuck track can be replayed offline.
    struct Checkpoint:Codable {
        var background:HandOutlineFrame?
        var active:Bool
        var edge:Int
        var center:[Double]
        var direction:[Double]?
        var appearance:[Double]?
        // Absent in historical snapshots: those restore only spatial state.
        var temporal:TemporalCheckpoint?=nil
    }
    struct Reference:Codable {
        let time:Double
        let frame:HandOutlineFrame
    }
    struct TemporalCheckpoint:Codable {
        let references:[Reference]
        let lastTime:Double?
        let source:String?
        let clearTimes:[Double]
        let timing:HandOutlineTiming
        let initialization:Int
        let clearPoseSince:Double?
        let clearPoseSamples:Int
        let stallReported:Bool
        var removal:RemovalWitness?=nil
        var lighting:LightingWitness?=nil
    }
    var checkpoint:Checkpoint {
        .init(background:baseline,active:active,edge:edge,center:[center.x,center.y],
              direction:direction.map{[$0.0,$0.1,$0.2]},appearance:appearance.map{[$0.0,$0.1]},
              temporal:.init(references:references,lastTime:lastTime,source:source,clearTimes:clearTimes,
                  timing:timing,initialization:initialization,clearPoseSince:clearPoseSince,
                  clearPoseSamples:clearPoseSamples,stallReported:stallReported,removal:removal,lighting:lighting))
    }
    init() {}
    init(checkpoint c:Checkpoint) {
        baseline=c.background;active=c.active;edge=c.edge
        if c.center.count==2 {center=(c.center[0],c.center[1])}
        if let d=c.direction,d.count==3 {direction=(d[0],d[1],d[2])}
        if let a=c.appearance,a.count==2 {appearance=(a[0],a[1])}
        if let t=c.temporal {
            references=t.references;lastTime=t.lastTime;source=t.source;clearTimes=t.clearTimes
            timing=t.timing;initialization=t.initialization;clearPoseSince=t.clearPoseSince
            clearPoseSamples=t.clearPoseSamples;stallReported=t.stallReported;removal=t.removal;lighting=t.lighting
        }
    }
    struct Result:Codable {
        var obstructed:Bool?
        var depth:Double?
        var edge:Int?
        var poseLost=false
        var estimate:ClockPressEstimate?
        var reason:String
        var clearanceDelayed=false
        var buildingReference:Bool?
    }
    /// A suspected stall is a diagnostic condition, never proof of clearance.
    /// Store the exact sampled view and pre-observation state for offline replay.
    struct StallEvidence:Codable {
        let checkpoint:Checkpoint
        let frame:HandOutlineFrame
        let pose:HandMotionPose?
        let result:Result
        let time:Double
        let source:String
        let disagreementSeconds:Double
    }
    private(set) var stallEvidence:StallEvidence?
    private var clearPoseSince:Double?
    private var clearPoseSamples=0
    private var stallReported=false
    private var removal:RemovalWitness?
    private var lighting:LightingWitness?
    private struct Component {var indices:[Int];var x:Double;var y:Double;var minimum:Double;var maximum:Double;var coreInside=false}
    private var baseline:HandOutlineFrame?
    private var references=[Reference]()
    private var lastTime:Double?
    private var source:String?
    private var active=false
    var departureReview=DepartureReview()
    private var edge=0 // top, right, bottom, left
    private var center=(x:0.0,y:0.0)
    private var direction:(Double,Double,Double)?
    private var appearance:(Double,Double)?
    private var clearTimes=[Double]()
    private var timing=HandOutlineTiming()
    private var initialization=0
    enum StoneMaskAssessment:Equatable {
        case unnecessary, verifiedTexture, required
    }
    struct TextureRecheck {
        let capturedAt:Double
        let pose:()->HandMotionPose?
        let withinBudget:(_ previousClearCapture:Double)->Bool
        var detail:(([Int])->Bool)?=nil
        var darkDetail:(([Int])->Bool)?=nil
        var report:((String)->Void)?=nil
        var inspectEntry:(([[Int]])->Bool)?=nil
    }
    // A solid crossing of the physical rim usually needs current fitted stone
    // masks. During a stationary cue we can instead inspect the original wood
    // texture in each changed component on this exposure. This cannot finish a
    // withdrawal or supply clearance when Vision or the board is unavailable.
    func assessStoneMasks(_ frame:HandOutlineFrame,recheck:TextureRecheck?=nil)->StoneMaskAssessment {
        guard !active,let boundary=frame.boundary,boundary.size==frame.cells else {return .required}
        guard let background=baseline else {return .unnecessary}
        guard background.width==frame.width,background.boundary==boundary,
              background.pixels.count==frame.pixels.count else {return .required}
        let unmasked=foreground(frame,background:background,direction:nil,whiteStones:[])
        let interior=components(unmasked.core,core:unmasked.core,frame:frame).filter(\.coreInside)
        let crossings=interior.filter {component in
            (0..<4).contains {hasSolidExteriorCore(component,frame:frame,edge:$0)} &&
                entryFootprint(component,raw:unmasked.raw,frame:frame,background:background) == .substantial
        }
        guard !crossings.isEmpty else {return .unnecessary}
        guard let recheck else {return .required}
        func refuse(_ reason:String)->StoneMaskAssessment {recheck.report?(reason);return .required}
        guard let lastTime,source=="cameraPresentation",lastTime==references.last?.time,
              recheck.capturedAt>lastTime else {return refuse("history")}
        guard recheck.withinBudget(lastTime) else {return refuse("prior_age")}
        guard let pose=recheck.pose(),pose.reliable,pose.hands.isEmpty else {return refuse("pose")}
        guard recheck.withinBudget(lastTime) else {return refuse("pose_age")}
        var failure="visibility"
        guard visibleAsBefore(frame,background:background,boundary:boundary,
            stationaryCore:recheck.detail == nil ? nil:unmasked.core,darkDetail:recheck.darkDetail,
            report:{failure=$0}) else {return refuse(failure)}
        guard !darkRimCrossing(frame,background:background) else {return refuse("dark_rim")}
        // The fixed, registered camera pair can resolve the entire perimeter
        // on this exposure. Only crossing groups may be marked reviewed.
        // An independent change still goes through the scene and stone paths.
        if let inspect=recheck.inspectEntry {
            guard inspect(crossings.map { $0.indices }) else {return refuse("entry")}
            return recheck.withinBudget(lastTime) ? .verifiedTexture : refuse("expired")
        }
        // Legacy sampling without a registered camera pair.
        // Also check disconnected interior change. A separate component must
        // not borrow proof of visible wood from the first crossing.
        for component in interior {
            guard recheck.withinBudget(lastTime) else {return refuse("component_age")}
            if entryPreservesTexture(component,frame:frame,background:background) {continue}
            guard let detail=recheck.detail else {return refuse("texture")}
            // Only color variation with little absolute brightness change
            // qualifies for closer inspection. Every component must pass.
            guard component.indices.allSatisfy({i in
                let a=background.pixels[i],b=frame.pixels[i]
                return a.valid && b.valid && abs(a.light-b.light)<=0.06
            }) else {return refuse("brightness")}
            guard detail(component.indices) else {return refuse("detail")}
        }
        return recheck.withinBudget(lastTime) ? .verifiedTexture : refuse("expired")
    }

    /// Startup can wait on pose alone only with an established, currently
    /// visible outline and no unmasked foreground core. This does not update
    /// the outline or establish hand clearance.
    func quietForPoseWait(_ frame:HandOutlineFrame,at time:Double,source:String)->Bool {
        guard !active,let background=baseline,let lastTime,time>lastTime,time-lastTime<=0.65,
              self.source==source,let boundary=frame.boundary,boundary.size==frame.cells,
              background.width==frame.width,background.boundary==boundary,
              background.pixels.count==frame.pixels.count else {return false}
        return visibleAsBefore(frame,background:background,boundary:boundary) &&
            !foreground(frame,background:background,direction:nil,whiteStones:[]).core.contains(true)
    }

    // The color ratio can become undefined while both luminance samples
    // still show a dark surface. Use the outline's existing low-light band
    // and the same absolute difference allowed for a texture inspection.
    static func measuredDarkPair(_ old:Float,_ now:Float)->Bool {
        (0.01...0.08).contains(old) && (0.01...0.08).contains(now) && abs(old-now)<=0.06
    }

    private func stableDarkEdge(_ i:Int,frame:HandOutlineFrame,background:HandOutlineFrame,
                                boundary:HandBoardBoundary,core:[Bool],measuredDark:Bool,detail:(([Int])->Bool)?)->Bool {
        let point=frame.grid(i)
        let width=frame.width
        guard boundary.minimumDepth(x:point.0,y:point.1)>0.30,
              i%width>=2,i%width+2<width,i>=2*width,i+2*width<frame.pixels.count else {return false}
        var sx=0.0,sy=0.0,xx=0.0,yy=0.0,xy=0.0,change=0.0
        var dark=0,needsPixels=false,neighborChange=false
        for row in -2...2 {for col in -2...2 {
            let k=i+row*width+col
            if core[k] {needsPixels=true}
            if k==i {continue}
            let a=background.pixels[k],b=frame.pixels[k]
            guard let old=a.valid ? a.light:background.darkLight?[k],
                  let now=b.valid ? b.light:frame.darkLight?[k],
                  (0...1).contains(old),(0...1).contains(now) else {return false}
            let x=Double(old),y=Double(now)
            let delta=abs(x-y)
            guard delta<=0.13 else {return false}
            if delta>0.10 {needsPixels=true;neighborChange=true}
            if max(x,y)<=0.14 {dark+=1}
            sx+=x;sy+=y;xx+=x*x;yy+=y*y;xy+=x*y;change+=delta
        }}
        let vx=xx-sx*sx/24,vy=yy-sy*sy/24,cov=xy-sx*sy/24
        guard dark>=3,change<=24*0.025,min(vx,vy)>=24*0.03*0.03,
              cov>0.96*sqrt(vx*vy),cov>=0.8*vx,cov<=1.2*vx else {return false}
        if !needsPixels && dark>=4 {return true}
        // Visibility and foreground are independent. A nearby color core
        // still needs its own full component test below assessStoneMasks.
        // Only an isolated, measured dark-to-dark transition can use the
        // stable 24-neighbor luminance proof without that second color test.
        if measuredDark && !neighborChange && dark>=4 {
            var isolated=true
            for row in -2...2 {for col in -2...2 {
                let k=i+row*width+col
                if k != i && background.pixels[k].valid != frame.pixels[k].valid {
                    isolated=false
                }
            }}
            if isolated {return true}
        }
        // A neighboring chroma change can be noise on a dark stone.
        // Require the entire neighborhood to match the fixed lit view.
        // This evidence never excuses a foreground component or rim entry.
        guard let detail else {return false}
        var indices=[Int]()
        for row in -2...2 {for col in -2...2 {indices.append(i+row*width+col)}}
        return detail(indices)
    }

    private func visibleAsBefore(_ frame:HandOutlineFrame,background:HandOutlineFrame,boundary:HandBoardBoundary,stationaryCore:[Bool]?=nil,darkDetail:(([Int])->Bool)?=nil,report:((String)->Void)?=nil)->Bool {
        // Boundary-clipped patches may be missing even in a complete view.
        // The visibility mask must still match the established outline.
        var total=0,visible=0,edges=0
        for i in frame.pixels.indices {
            let p=frame.grid(i)
            guard boundary.contains(x:p.0,y:p.1) else {continue}
            let valid=frame.pixels[i].valid
            if valid != background.pixels[i].valid {
                guard let core=stationaryCore,
                      let a=valid ? frame.pixels[i].light:frame.darkLight?[i],
                      let b=background.pixels[i].valid ? background.pixels[i].light:background.darkLight?[i],
                      (0...1).contains(a),(0...1).contains(b)
                      else {report?("missing_patch_\(i)");return false}
                if max(a,b)>0.08 || abs(a-b)>0.035 {
                    edges+=1
                    guard edges<=8,min(a,b)>=0.01,max(a,b)<=0.13,abs(a-b)<=0.09,
                          stableDarkEdge(i,frame:frame,background:background,boundary:boundary,core:core,measuredDark:Self.measuredDarkPair(a,b),detail:darkDetail)
                    else {report?("unstable_patch_\(i)_\(Int(a*255))_\(Int(b*255))_count_\(edges)");return false}
                }
            }
            total+=1
            if valid {visible+=1}
        }
        if visible<=total*3/5 {report?("coverage_\(visible)_\(total)");return false}
        return true
    }

    // A missing direct inference cannot start or finish a withdrawal,
    // train the background, or contribute time to a later clock estimate.
    // Retain the spatial track. The next real observation still checks
    // the gap against the last usable capture.
    mutating func interruptWithdrawal() -> Result {
        departureReview.interrupt()
        clearTimes=[];timing.reset();initialization=0;references=[]
        clearPoseSince=nil;clearPoseSamples=0;stallReported=false
        removal=nil;lighting=nil;stallEvidence=nil
        return .init(obstructed:nil,poseLost:true,reason:"Hand detector unavailable")
    }

    /// A tentative outline exit may still fail independent rim review.
    /// Do not learn the rejected exposure as the next clear reference.
    mutating func reviewDeparture(_ outline:Result,previous:Self,pose:HandMotionPose?,time:Double,
                                  scope:String,boundary:HandBoardBoundary,strip:()->DepartureReview.Strip?)->Result {
        let result=departureReview.check(outline,pose:pose,time:time,scope:scope,boundary:boundary,strip:strip)
        if outline.obstructed==false,result.obstructed != false {
            baseline=previous.baseline
            references=[]
        }
        return result
    }

    mutating func reset() {self=Self()}
    mutating func observe(_ frame:HandOutlineFrame,pose:HandMotionPose?,at time:Double,source:String,emptyReference:EmptyReference?=nil,requireResolvedPose:Bool=false,verifiedDetail:[[Int]]=[])->Result {
        stallEvidence=nil
        let before=checkpoint,previousTime=lastTime
        var result=observeFrame(frame,pose:pose,at:time,source:source,emptyReference:emptyReference,requireResolvedPose:requireResolvedPose,verifiedDetail:verifiedDetail)
        // Gaps/source changes reset this state inside observeFrame. Duplicates
        // cannot build a duration or provide additional independent evidence.
        guard time.isFinite,previousTime.map({time>$0}) ?? true else {return result}
        guard active,result.obstructed==true,pose?.obstructed(size:frame.cells,boundary:frame.boundary)==false else {
            clearPoseSince=nil;clearPoseSamples=0;stallReported=false
            return result
        }
        if clearPoseSince==nil {clearPoseSince=time}
        clearPoseSamples+=1
        let elapsed=time-clearPoseSince!
        if elapsed>=5,clearPoseSamples>=10 {
            result.clearanceDelayed=true
            if !stallReported {
                stallReported=true
                stallEvidence = .init(checkpoint:before,frame:frame,pose:pose,result:result,
                    time:time,source:source,disagreementSeconds:elapsed)
            }
        }
        return result
    }
    private mutating func observeFrame(_ frame:HandOutlineFrame,pose:HandMotionPose?,at time:Double,source:String,emptyReference:EmptyReference?,requireResolvedPose:Bool,verifiedDetail:[[Int]])->Result {
        guard time.isFinite else {return .init(reason:"Invalid frame time")}
        if let lastTime,time<=lastTime {return .init(obstructed:active ? true:nil,reason:"Duplicate frame")}
        if let lastTime,time-lastTime>0.65 || self.source != source {reset()}
        let priorRemoval=removal,priorLighting=lighting
        removal=nil;lighting=nil
        lastTime=time;self.source=source
        if let boundary=frame.boundary,boundary.size != frame.cells {reset();return .init(reason:"Physical board perimeter size changed")}
        let relevant=frame.pixels.indices.filter {i in
            let p=frame.grid(i);return frame.boundary?.contains(x:p.0,y:p.1) ?? true
        }
        guard !relevant.isEmpty,relevant.filter({frame.pixels[$0].valid}).count>relevant.count*3/5 else {
            reset();return .init(reason:"Insufficient visible image; clearance is unknown")
        }
        var hand=pose?.obstructed(size:frame.cells,boundary:frame.boundary)
        // Hands beside the board must not seed the active hand's location or
        // prevent visual clearance. Keep the existing rim allowance; filtering
        // pose joints alone is never proof that the visible hand has left.
        var boardHands=pose?.obstructingHands(size:frame.cells,boundary:frame.boundary) ?? []
        if let baseline,baseline.width != frame.width || baseline.boundary != frame.boundary {self.baseline=nil;references=[];initialization=0;active=false;timing.reset()}
        guard let background=baseline else {
            if hand==false {initialization+=1;if initialization>=3 {baseline=frame}}
            else {initialization=0}
            return .init(obstructed:hand==true ? true:nil,reason:"Establishing a clear visual reference",buildingReference:true)
        }
        if let boundary=frame.boundary,let pose,!pose.reliable,!pose.hands.isEmpty,
           pose.hands.allSatisfy({points in
               let confident=points.filter{$0.confidence>=0.25 && $0.x.isFinite && $0.y.isFinite}
               return !confident.isEmpty && confident.allSatisfy{!boundary.contains(x:$0.x,y:$0.y)} &&
                   unchangedRim(confident.map{($0.x,$0.y)},frame:frame,background:background)
           }) {
            // An incomplete off-board pose is not independent authority to
            // pause play. Fresh unchanged interior pixels establish that its
            // adjacent wooden-board edge remains visible. No such proof means
            // the existing unknown-hand inhibition remains in force.
            hand=false;boardHands=[]
        } else if pose?.reliable==true {
            boardHands.removeAll {points in
                let confident=points.filter{$0.confidence>=0.25}
                return unchangedRim(confident.map{($0.x,$0.y)},frame:frame,background:background)
            }
            hand = !boardHands.isEmpty
        }
        if !active {
            guard hand==true else {
                if hand==false {
                    var train=true
                    if let boundary=frame.boundary {
                        // A fingertip can cross the physical wood edge before
                        // Vision supplies a complete pose. Seed only from a
                        // solid changed component that genuinely crosses that
                        // edge; an outside object or an isolated new stone is
                        // insufficient. These are unmasked camera pixels.
                        let foreground=foreground(frame,background:background,direction:nil,
                            whiteStones:frame.verifiedWhiteStones)
                        for component in components(foreground.core,core:foreground.core,frame:frame) where component.coreInside {
                            let entries=(0..<4).filter {side in
                                hasSolidExteriorCore(component,frame:frame,edge:side)
                            }
                            guard !entries.isEmpty else {continue}
                            let footprint=entryFootprint(component,raw:foreground.raw,frame:frame,background:background,
                                checkLighting:pose?.reliable==true && pose?.hands.isEmpty==true)
                            // Do not learn a sweeping shadow. Its disappearance
                            // would look like a second crossing half a second later.
                            if footprint == .lighting {train=false}
                            guard footprint == .substantial else {continue}
                            // Same frame, same unmasked components, same tracker.
                            // The direct recheck has already examined every one.
                            if verifiedDetail.contains(component.indices) && frame.whiteStones.isEmpty && pose?.reliable==true &&
                                pose?.hands.isEmpty==true {continue}
                            active=true;edge=entries.min{boundary.depth(x:component.x,y:component.y,edge:$0)<boundary.depth(x:component.x,y:component.y,edge:$1)}!
                            center=(component.x,component.y);direction=nil;appearance=nil;clearTimes=[];timing.reset()
                            timing.observe(depth:max(0.01,component.maximum),at:time)
                            return .init(obstructed:true,depth:component.maximum,edge:edge,poseLost:true,
                                         reason:"Changed physical board edge; waiting for visual clearance")
                        }
                    }
                    // Pose recognition can lag entry too. Never learn the
                    // immediately preceding (possibly already covered) image
                    // as the background for a newly recognized hand.
                    if train {
                        references.append(.init(time:time,frame:frame))
                        if let safe=references.last(where:{time-$0.time>=0.5}) {baseline=safe.frame}
                    } else {references=[]}
                    references.removeAll{time-$0.time>0.8}
                    if references.count>90 {references.removeFirst(references.count-90)}
                }
                return .init(obstructed:hand,reason:hand==false ? "Clear visual reference":"Hand detector unavailable")
            }
            active=true;timing.reset();clearTimes=[];direction=nil;appearance=nil
            let points=boardHands.flatMap{$0}.filter{$0.confidence>=0.5}
            let wrist=points.first{$0.id=="VNHLKWRI"} ?? points.first
            if let wrist {
                let n=Double(frame.cells-1)
                edge=frame.boundary?.closestEdge(x:wrist.x,y:wrist.y) ??
                    [wrist.y,n-wrist.x,n-wrist.y,wrist.x].enumerated().min{$0.element<$1.element}!.offset
            }
            center=(points.map(\.x).reduce(0,+)/Double(max(1,points.count)),points.map(\.y).reduce(0,+)/Double(max(1,points.count)))
        }
        guard boardHands.count<=1 else {
            clearTimes=[];timing.reset();return .init(obstructed:true,edge:edge,reason:"Multiple hands; waiting for a clear view")
        }
        let points=boardHands.first?.filter{$0.confidence>=0.5} ?? []
        if points.count>=8,points.contains(where:{depth(x:$0.x,y:$0.y,frame:frame)>1}) {
            var changes=[(Double,Double,Double)](),colors=[(Double,Double)]()
            for p in points where p.x>=0 && p.y>=0 && p.x<Double(frame.cells) && p.y<Double(frame.cells) {
                guard let i=frame.index(x:p.x,y:p.y),frame.pixels[i].valid,background.pixels[i].valid,
                      frame.pixels[i].light>0.12,background.pixels[i].light>0.12 else {continue}
                let r=Double(frame.pixels[i].red-background.pixels[i].red),g=Double(frame.pixels[i].green-background.pixels[i].green)
                changes.append((r,g,-r-g))
                colors.append((Double(frame.pixels[i].red),Double(frame.pixels[i].green)))
            }
            if changes.count>=5 {
                func median(_ values:[Double])->Double {values.sorted()[values.count/2]}
                let r=median(changes.map{$0.0}),g=median(changes.map{$0.1}),b=median(changes.map{$0.2}),norm=sqrt(r*r+g*g+b*b)
                if norm>=0.02 {
                    if let d=direction {direction=(0.8*d.0+0.2*r/norm,0.8*d.1+0.2*g/norm,0.8*d.2+0.2*b/norm)}
                    else {direction=(r/norm,g/norm,b/norm)}
                    let color=(median(colors.map{$0.0}),median(colors.map{$0.1}))
                    if let old=appearance {appearance=(0.8*old.0+0.2*color.0,0.8*old.1+0.2*color.1)} else {appearance=color}
                }
            }
        }
        let mask=foreground(frame,background:background,direction:direction,
                            whiteStones:hand==false ? frame.verifiedWhiteStones:[])
        var solidComponents=hand==false ? components(mask.core,core:mask.core,frame:frame):[]
        // Outside changes can join a shallow color shift at the rim to
        // unrelated interior pixels when the mask closes small gaps. Check
        // the actual solid crossing before using it to support that outline.
        if direction==nil,appearance==nil,pose?.reliable==true,pose?.hands.isEmpty==true,
           clearPoseSamples>=2,source=="cameraPresentation" {
            solidComponents.removeAll { crossing in
                shallowRimTextureVisible(crossing,frame:frame,background:background)
            }
        }
        let crossingCore=Set(solidComponents.filter {c in
            guard c.minimum<0,hasSolidExteriorCore(c,frame:frame,edge:edge) else {return false}
            return hasInteriorSupport(c,frame:frame)
        }.flatMap(\.indices))
        // A hand can merge with a large illumination change. Its centroid
        // then jumps away even while the original rim crossing is visible.
        // Keep that local crossing as the anchor until the shapes separate.
        func stillCrossingNearEntry(_ c:Component)->Bool {
            guard let boundary=frame.boundary,hand==false,direction==nil else {return false}
            return c.indices.contains {i in
                guard crossingCore.contains(i) else {return false}
                let (x,y)=frame.grid(i)
                let d=boundary.depth(x:x,y:y,edge:edge)
                return d>=0 && d<=0.5 && abs(edge%2==0 ? x-center.x:y-center.y)<1
            }
        }
        let components=components(mask.closed,core:mask.core,frame:frame)
        let candidates=components.filter {c in
            if frame.boundary != nil,hand==false,!c.coreInside {return false}
            let lateral=edge%2==0 ? abs(c.x-center.x):abs(c.y-center.y)
            guard (lateral<3.5 || stillCrossingNearEntry(c)) && (c.minimum<0 || points.contains{p in hypot(p.x-c.x,p.y-c.y)<2}) else {return false}
            // Off-board clutter must not lend its solid-core evidence to
            // thin changes on the board after the actual hand has withdrawn.
            if hand==false,c.maximum>0,!c.indices.contains(where:{crossingCore.contains($0)}) {return false}
            // A resting hand can touch the outer safety rim without covering
            // any stone. Require its whole visible component to stay outside
            // a stone-sized guard AND unchanged pixels along the nearby board
            // edge. Never clear a fingertip from pose loss or elapsed time.
            if hand==false,c.maximum>0,c.maximum<=0.1,
               unchangedRim(c.indices.map{frame.grid($0)},frame:frame,background:background) {return false}
            // Moving light/shadow can have the learned hand color even after
            // withdrawal. Reject it only when the underlying texture remains
            // strongly visible throughout the component, with no detected hand.
            return hand != false || !(preservesBackground(c,frame:frame,background:background) ||
                                     preservesEntryRim(c,frame:frame,background:background))
        }
        let component=candidates.min{hypot($0.x-center.x,$0.y-center.y)<hypot($1.x-center.x,$1.y-center.y)}
        if let component,hand==false,pose?.reliable==true,pose?.hands.isEmpty==true,
           direction==nil,appearance==nil,clearPoseSamples>=2,source=="cameraPresentation",
           let reference=emptyReference,
           let proof=liftedShadow(component,relevant:relevant,frame:frame,background:background,
                                  reference:reference,time:time) {
            clearTimes=[];timing.reset()
            if let priorLighting,proof.agrees(with:priorLighting) {
                active=false;baseline=frame;references=[]
                return .init(obstructed:false,edge:edge,poseLost:true,reason:"Board texture verified after lighting change")
            }
            lighting=proof
            return .init(obstructed:true,edge:edge,poseLost:true,reason:"Confirming board texture after lighting change")
        }
        // A hand can cast a shadow before the frozen view is selected.
        // Its removal may resemble the learned color, even with no occlusion.
        // Check the whole rim, including edges away from the old track. This path never initiates a track or dates a press.
        if hand==false,pose?.reliable==true,pose?.hands.isEmpty==true,
           clearPoseSamples>=2,source=="cameraPresentation",let reference=emptyReference,
           let proof=exposedPerimeter(frame,background:background,reference:reference,time:time) {
            clearTimes=[];timing.reset()
            if let priorLighting,proof.agrees(with:priorLighting) {
                active=false;baseline=frame;references=[]
                return .init(obstructed:false,edge:edge,poseLost:true,reason:"Exposed wood and printed border verified")
            }
            lighting=proof
            return .init(obstructed:true,edge:edge,poseLost:true,reason:"Confirming exposed wood and printed border")
        }
        // A fast withdrawal can leave the learned color/location before the
        // pose detector reacquires it. Require independent boundary clearance
        // before allowing that lost track to disappear.
        if hand==false,component == nil || component!.maximum<=0 {
            if darkRimCrossing(frame,background:background) {
                clearTimes=[];timing.reset()
                return .init(obstructed:true,edge:edge,poseLost:true,
                             reason:"Dark surface crosses the board rim; waiting for visual clearance")
            }
            // Reacquisition after losing a learned color uses the original
            // fully supported core. A diagonal fringe can join an unrelated
            // shadow to the two-stone silhouette used for removal evidence.
            let broad=direction==nil ? mask:foreground(frame,background:background,direction:nil,
                whiteStones:frame.verifiedWhiteStones,retainDiagonal:false)
            let solids=(direction==nil ? solidComponents:self.components(broad.core,core:broad.core,frame:frame)).filter(\.coreInside)
            for c in solids {
                // Only a continuous solid path from outside the rim into the
                // grid, beyond the footprint of a single edge stone, can override
                // a lost color/location track. Thin links
                // to an interior stone or a nearby bowl do not qualify.
                let interior=c.indices.lazy.filter {i in
                    let p=frame.grid(i),last=Double(frame.cells-1)
                    return p.0>0.65 && p.1>0.65 && p.0<last-0.65 && p.1<last-0.65
                }.prefix(9).count
                guard interior>=9 else {continue}
                let entries=(0..<4).filter {side in
                    hasSolidExteriorCore(c,frame:frame,edge:side)
                }
                guard !entries.isEmpty,!preservesBackground(c,frame:frame,background:background),
                      !entries.allSatisfy({preservesEntryRim(c,frame:frame,background:background,entryEdge:$0)}) else {continue}
                // A pose miss alone cannot clear the board. Require a single
                // explained edge change, no other entry and two fresh views.
                if component==nil,pose?.reliable==true,pose?.hands.isEmpty==true,
                   clearPoseSamples>=2,entries.count==1,let reference=emptyReference,
                   let proof=restoredPair(c,side:entries[0],frame:frame,background:background,
                                          reference:reference,time:time),
                   !solids.contains(where:{other in
                       other.indices.first != c.indices.first &&
                       (0..<4).contains(where:{hasSolidExteriorCore(other,frame:frame,edge:$0)})
                   }) {
                    clearTimes=[]
                    if let priorRemoval,proof.agrees(with:priorRemoval) {
                        let estimate=direction==nil ? nil:timing.estimate(firstClear:priorRemoval.time,source:source)
                        active=false;baseline=frame;references=[];timing.reset()
                        return .init(obstructed:false,edge:edge,poseLost:true,estimate:estimate,
                                     reason:"Exposed grid and rim verified after stone removal")
                    }
                    removal=proof
                    return .init(obstructed:true,edge:edge,poseLost:true,reason:"Confirming exposed grid after stone removal")
                }
                clearTimes=[];center=(c.x,c.y)
                // Cross-edge reacquisition cannot extend the old velocity fit.
                // Retain an observed interval for the clock instead.
                timing.reset();timing.observe(depth:max(0.01,c.maximum),at:time)
                return .init(obstructed:true,depth:c.maximum,edge:edge,poseLost:true,
                             reason:"Changed board edge; waiting for visual clearance")
            }
        }
        if let component {
            if !stillCrossingNearEntry(component) {center=(component.x,component.y)}
            let depth=component.maximum
            timing.observe(depth:depth,at:time)
            if depth>0 || hand==true {
                clearTimes=[]
                return .init(obstructed:true,depth:depth,edge:edge,poseLost:hand != true,reason:"Tracking the visible hand outline")
            }
        } else if hand==true || hand==nil {
            clearTimes=[]
            return .init(obstructed:true,edge:edge,poseLost:hand != true,reason:"Hand outline uncertain; waiting for visual clearance")
        }
        // No pose is insufficient on its own: foreground in the last tracked
        // neighborhood must also have cleared the rim. Detached interior changes
        // are left to the independent legal-board/capture verification.
        // Unreliable joints that could not be resolved against the
        // current wood must not seed a later live withdrawal either.
        if requireResolvedPose,hand==nil {return interruptWithdrawal()}
        clearTimes.append(time)
        guard clearTimes.count>=2,let firstClear=clearTimes.first else {
            return .init(obstructed:true,depth:component?.maximum,edge:edge,poseLost:true,reason:"Confirming visual clearance")
        }
        let estimate=direction==nil ? nil:timing.estimate(firstClear:firstClear,source:source)
        active=false;baseline=frame;references=[];clearTimes=[];timing.reset()
        return .init(obstructed:false,depth:component?.maximum,edge:edge,poseLost:true,estimate:estimate,reason:"Visible hand exit verified")
    }
    // Dark fabric over a Black stone may match it closely enough to
    // disconnect the difference mask. Test continuity in the current image
    // across the wood and beyond a single stone. Require new dark material
    // outside and evidence of coverage inside, so a bowl beside an unchanged
    // stone cannot establish a crossing on its own.
    private func darkRimCrossing(_ frame:HandOutlineFrame,background:HandOutlineFrame)->Bool {
        guard let boundary=frame.boundary else {return false}
        let last=(frame.cells-1)*10
        for side in 0..<4 {
            var run=0,insideChanges=0
            for u in 0...last {
                var outside=0,inside=0,changed=0
                for v in -15 ... -3 {
                    let a=Double(u)/10,b=Double(v)/10,end=Double(frame.cells-1)
                    let point:(Double,Double)
                    switch side {
                    case 0:point=(a,b)
                    case 1:point=(end-b,a)
                    case 2:point=(a,end-b)
                    default:point=(b,a)
                    }
                    guard let i=frame.index(x:point.0,y:point.1) else {break}
                    let p=frame.pixels[i],old=background.pixels[i]
                    // A clipped highlight in the frozen stone contributes
                    // no change evidence. Only current pixels must connect.
                    guard p.valid,p.light<0.22 else {break}
                    let depth=boundary.depth(x:point.0,y:point.1,edge:side)
                    if depth < -0.1,old.valid,old.light-p.light>0.12 {outside+=1}
                    if depth>0,boundary.contains(x:point.0,y:point.1) {
                        inside+=1
                        if old.valid,abs(old.light-p.light)>0.04 {changed+=1}
                    }
                }
                guard outside>=2,inside>=3 else {run=0;insideChanges=0;continue}
                run+=1;insideChanges+=changed
                if run>=3,insideChanges>=3 {return true}
            }
        }
        return false
    }
    struct EmptyReference {
        let id:UUID
        let sample:(Double,Double)->HandOutlineFrame.Pixel?
    }
    struct LightingWitness:Codable {
        let reference:UUID
        let time:Double
        let levels:[Float]
        var perimeter:Bool?=nil
        func agrees(with prior:Self)->Bool {
            guard perimeter==prior.perimeter,reference==prior.reference,time>prior.time,time-prior.time<=0.65,
                  !levels.isEmpty,levels.count==prior.levels.count else {return false}
            var total:Float=0
            for (a,b) in zip(levels,prior.levels) {
                let delta=abs(a-b)
                guard delta<=12 else {return false}
                total+=delta
            }
            return total<=3*Float(levels.count)
        }
    }

    // Require a continuous band of bare wood and the actual outer printed
    // line on all four sides. Only a broad return to the independently
    // calibrated surface qualifies. Edge stones or weak detail defer to
    // ordinary tracking. Never treat a visible line alone as a clear margin.
    private func exposedPerimeter(_ frame:HandOutlineFrame,background:HandOutlineFrame,
                                  reference:EmptyReference,time:Double)->LightingWitness? {
        guard let boundary=frame.boundary,frame.boundary==background.boundary,
              frame.width==background.width,frame.cells==background.cells else {return nil}
        let last=Double(frame.cells-1),end=(frame.cells-1)*10
        var brighter=0
        for i in stride(from:0,to:frame.pixels.count,by:4) {
            let a=background.pixels[i],b=frame.pixels[i]
            guard a.valid,b.valid,(b.light-a.light)*255>=24 else {continue}
            let (x,y)=frame.grid(i)
            if boundary.contains(x:x,y:y) {brighter+=1}
        }
        guard brighter>=200,!darkRimCrossing(frame,background:background) else {return nil}
        var levels=[Float](),restored=0
        for side in 0..<4 {
            func location(_ u:Int,_ v:Int)->(Double,Double) {
                let a=Double(u)/10,b=Double(v)/10
                switch side {
                case 0:return (a,b)
                case 1:return (last-b,a)
                case 2:return (a,last-b)
                default:return (b,a)
                }
            }
            var hits=0,history=0
            var previousPair:Float?,flat=0
            for u in -3...end+3 {
                let (x,y)=location(u,-3)
                guard boundary.contains(x:x,y:y),let wood=reference.sample(x,y),wood.valid,
                      (0.35...0.90).contains(wood.light) else {return nil}
                var outside:Float=1,high:Float=0
                for v in stride(from:-2,through:-19,by:-1) {
                    let (a,b)=location(u,v)
                    let depth=boundary.minimumDepth(x:a,y:b)
                    if depth<0 {break}
                    guard let i=frame.index(x:a,y:b) else {return nil}
                    let p=frame.pixels[i],old=background.pixels[i]
                    // The last partial sample can straddle the silhouette.
                    // A new dark or strongly colored intrusion still vetoes it.
                    let r=p.red-wood.red,g=p.green-wood.green
                    let color=r*r+g*g+(r+g)*(r+g)
                    if v < -3 && depth<0.1 {
                        if !p.valid {
                            if old.valid {return nil}
                        } else if abs(p.light-wood.light)*255>40 || color>0.05*0.05 {return nil}
                        continue
                    }
                    guard p.valid,abs(p.light-wood.light)*255 <= (v < -3 ? 34:20),
                          color<=0.035*0.035 else {return nil}
                    if v >= -3 {
                        if old.valid && (p.light-old.light)*255>=24 {restored+=1}
                        outside=min(outside,p.light);high=max(high,p.light)
                        levels.append(p.light*255)
                    }
                }
                // An exactly flat strip cannot establish exposed wood.
                if high-outside<0.05/255 {
                    flat = previousPair.map {abs($0-outside)<0.05/255} == true ? flat+1:1
                    previousPair=outside
                    if flat>=4 {return nil}
                } else {flat=0;previousPair=nil}
                guard u>=0,u<=end else {continue}
                var ink:Float=1,inside:Float=0
                for v in -1...3 {
                    let (a,b)=location(u,v)
                    guard let i=frame.index(x:a,y:b),frame.pixels[i].valid else {return nil}
                    let level=frame.pixels[i].light
                    if v<=1 {ink=min(ink,level)} else {inside=max(inside,level)}
                }
                // In each overlapping half spacing, require multiple narrow
                // dark strokes with exposed surface on both sides.
                let hit=(min(inside,outside)-ink)*255>=12
                hits += (hit ? 1:0) - ((history>>4)&1)
                history=((history<<1)&31) | (hit ? 1:0)
                if u>=4 && hits<2 {return nil}
            }
        }
        guard restored>=50 else {return nil}
        // A second obstruction must not hide inside an intact border.
        // Check wood between intersections, leaving stone centers to the
        // independent move recognizer. Crowded or occluded gaps may abstain.
        for row in 0..<(frame.cells-1) {for col in 0..<(frame.cells-1) {
            let x=Double(col)+0.5,y=Double(row)+0.5
            guard let wood=reference.sample(x,y),wood.valid,
                  let i=frame.index(x:x,y:y) else {return nil}
            var matches=0
            for dy in -2...2 {for dx in -2...2 {
                let p=frame.pixels[i+dy*frame.width+dx]
                let r=p.red-wood.red,g=p.green-wood.green
                if p.valid && abs(p.light-wood.light)*255<=22 &&
                    r*r+g*g+(r+g)*(r+g)<=0.04*0.04 {matches+=1}
            }}
            if matches<6 {return nil}
        }}
        return .init(reference:reference.id,time:time,levels:levels,perimeter:true)
    }

    // A broad shadow lifting can leave a solid difference connected to the
    // edge. Require the newly exposed rim to match the independent wood view.
    // Check overlapping half-cell patches over the entire unmasked board so a
    // simultaneous finger, cuff or stone change cannot hide in the average.
    private func liftedShadow(_ component:Component,relevant:[Int],frame:HandOutlineFrame,
                              background:HandOutlineFrame,reference:EmptyReference,time:Double)->LightingWitness? {
        guard let boundary=frame.boundary,component.minimum<0,component.maximum>=2,
              component.indices.count>=500,!darkRimCrossing(frame,background:background) else {return nil}
        typealias Pixel=HandOutlineFrame.Pixel
        func different(_ a:Pixel,_ b:Pixel)->Bool {
            let r=a.red-b.red,g=a.green-b.green
            return r*r+g*g+(r+g)*(r+g)>0.034*0.034
        }
        let n=frame.width
        var inside=Array(repeating:false,count:frame.pixels.count),unexplained=inside
        var exposed=0,brightened=0
        for i in relevant {
            inside[i]=true
            let a=background.pixels[i],b=frame.pixels[i]
            guard a.valid,b.valid else {continue}
            let brighter=(b.light-a.light)*255>=24
            if brighter {brightened+=1}
            guard min(a.light,b.light)*255>95 else {continue}
            let changedColor=different(a,b)
            guard brighter || changedColor else {continue}
            let (x,y)=frame.grid(i)
            let rim=brighter && boundary.depth(x:x,y:y,edge:edge)<0.65
            guard rim || changedColor else {continue}
            guard let wood=reference.sample(x,y),wood.valid else {return nil}
            unexplained[i]=different(wood,b) || (rim && abs(wood.light-b.light)*255>20)
            if rim && !unexplained[i] {exposed+=1}
        }
        guard brightened>=800,exposed>=200 else {return nil}
        // A narrow obstruction can leave enough surrounding grain for a
        // half-cell average. Reject flat strips of two by four samples in
        // either orientation on the wood, including the outermost row.
        for i in relevant where frame.pixels[i].light>0.35 {
            let (x,y)=frame.grid(i)
            guard boundary.minimumDepth(x:x,y:y)<1 else {continue}
            for (width,height) in [(2,4),(4,2)] where i%n+width<=n && i/n+height<=n {
                let level=frame.pixels[i].light
                var flat=true
                for r in 0..<height {
                    for c in 0..<width {
                        let j=i+r*n+c
                        if !inside[j] || abs(frame.pixels[j].light-level)*255>0.05 {flat=false;break}
                    }
                    if !flat {break}
                }
                if flat {return nil}
            }
        }
        var levels=[Float](),features=0
        for row in stride(from:1,to:n-1,by:2) {for col in stride(from:1,to:n-1,by:2) {
            guard inside[row*n+col] else {continue}
            var possible=0,count=0,darker=0,lostBlack=0,newWhite=0,unknown=0
            var x=0.0,y=0.0,xx=0.0,yy=0.0,xy=0.0
            for r in max(0,row-2)...min(n-1,row+2) {for c in max(0,col-2)...min(n-1,col+2) {
                let i=r*n+c
                guard inside[i] else {continue}
                possible+=1
                let a=background.pixels[i],b=frame.pixels[i]
                guard a.valid,b.valid else {continue}
                let u=Double(a.light)*255,v=Double(b.light)*255
                if u-v>16 {darker+=1}
                if u<80 && v>110 {lostBlack+=1}
                if u<175 && v>210 {newWhite+=1}
                if unexplained[i] {unknown+=1}
                count+=1;x+=u;y+=v;xx+=u*u;yy+=v*v;xy+=u*v
            }}
            guard count>=8,3*count>=2*possible,darker<4,lostBlack<6,newWhite<6,unknown<7 else {return nil}
            let m=Double(count),vx=xx-x*x/m,vy=yy-y*y/m
            guard x-y<=5*m,count<25 || vy>0.1*m else {return nil}
            if vx>900*m {
                guard vy>=0.35*vx,xy-x*y/m>=0.75*sqrt(vx*vy) else {return nil}
                features+=1
            } else if vx>400*m {
                let (u,v)=frame.grid(row*n+col)
                if boundary.minimumDepth(x:u,y:v)<0.75 {
                    if vy<0.25*vx || xy-x*y/m<0.7*sqrt(vx*vy) {
                        // A missed finger can be part of the frozen background.
                        // Require independent evidence of a complete printed
                        // patch at the rim. Keep all other vetoes in effect.
                        guard count==25,unknown==0,y>x,
                              matchesPrintedPatch(row:row,col:col,frame:frame,reference:reference)
                        else {return nil}
                    }
                }
            }
            if row%6==1 && col%6==1 {levels.append(Float(y/m))}
        }}
        guard features>=50 else {return nil}
        return .init(reference:reference.id,time:time,levels:levels)
    }

    private func matchesPrintedPatch(row:Int,col:Int,frame:HandOutlineFrame,reference:EmptyReference)->Bool {
        var x=0.0,y=0.0,xx=0.0,yy=0.0,xy=0.0
        for r in row-2...row+2 {for c in col-2...col+2 {
            let i=r*frame.width+c
            let p=frame.grid(i)
            guard let wood=reference.sample(p.0,p.1),wood.valid else {return false}
            let u=Double(wood.light)*255,v=Double(frame.pixels[i].light)*255
            guard abs(u-v)<=20 else {return false}
            x+=u;y+=v;xx+=u*u;yy+=v*v;xy+=u*v
        }}
        let vx=xx-x*x/25,vy=yy-y*y/25
        return vx>=64*25 && vy>=0.5*vx && vy<=2*vx && xy-x*y/25>=0.85*sqrt(vx*vy)
    }

    // A removed pair at the far edge can leave a single dark-to-wood
    // difference that crosses the physical rim. This proof applies only to
    // the broad reacquisition search, never to a tracked hand or new entry.
    struct RemovalWitness:Codable {
        let reference:UUID
        let edge:Int
        let column:Int
        let time:Double
        let pixels:[HandOutlineFrame.Pixel]

        func agrees(with prior:Self)->Bool {
            guard reference==prior.reference,edge==prior.edge,column==prior.column,
                  time>prior.time,time-prior.time<=0.65,pixels.count==prior.pixels.count else {return false}
            var total=0.0
            for (a,b) in zip(pixels,prior.pixels) {
                let delta=abs(Double(a.light-b.light))
                guard delta<=0.075,abs(a.red-b.red)<=0.015,abs(a.green-b.green)<=0.015 else {return false}
                total+=delta
            }
            return total/Double(pixels.count)<=0.025
        }
    }

    private func restoredPair(_ c:Component,side:Int,frame:HandOutlineFrame,background:HandOutlineFrame,
                              reference:EmptyReference,time:Double)->RemovalWitness? {
        guard let boundary=frame.boundary,side==edge,(70...200).contains(c.indices.count),
              (1.55...2.35).contains(c.maximum) else {return nil}
        let lateral=side%2==0 ? c.x:c.y
        let column=Int(lateral.rounded()),last=Double(frame.cells-1)
        guard column>0,column<frame.cells-1,abs(lateral-Double(column))<=0.20 else {return nil}
        // Require the whole core to fit the projected pair, including the
        // overhang outside the wood. A larger connected hand cannot qualify.
        for i in c.indices {
            let (x,y)=frame.grid(i)
            guard abs((side%2==0 ? x:y)-Double(column))<=0.55,
                  boundary.depth(x:x,y:y,edge:side) >= -0.55 else {return nil}
        }
        func point(_ u:Int,_ v:Int)->(Double,Double) {
            let a=Double(column)+Double(u)/10,b=Double(v)/10
            switch side {case 0:return (a,b);case 1:return (last-b,a);case 2:return (a,last-b);default:return (b,a)}
        }
        // The frozen view must show two broad dark bodies separated by a
        // waist. Ignore invalid samples, including clipped black highlights.
        func darkWidth(_ v:Int)->Int {
            (-4...4).filter {u in
                let (x,y)=point(u,v)
                guard let i=background.index(x:x,y:y) else {return false}
                let p=background.pixels[i]
                return p.valid && p.light<0.40
            }.count
        }
        let waist=darkWidth(1)
        guard (3...7).contains(waist),darkWidth(-4)>waist,darkWidth(6)>waist,
              darkWidth(-4)>=7,darkWidth(6)>=7,darkWidth(10)>=3,darkWidth(14)<=2 else {return nil}

        // Register the full strip against an independent empty-board image.
        // Include every in-board sample out to the measured wooden perimeter.
        let width=13
        var pixels=[HandOutlineFrame.Pixel](),wood=[Double](),ink=[Double]()
        for v in -10...14 {
            for u in -6...6 {
                let (x,y)=point(u,v)
                guard let i=frame.index(x:x,y:y) else {return nil}
                let p=frame.pixels[i]
                if !boundary.contains(x:x,y:y) {
                    guard v < -4 else {return nil}
                    pixels.append(.invalid)
                    continue
                }
                guard v > -10,p.valid,let ref=reference.sample(x,y),ref.valid,
                      (0.36...0.83).contains(p.light),(0.36...0.83).contains(ref.light),
                      abs(p.red-ref.red)<=0.022,abs(p.green-ref.green)<=0.018 else {return nil}
                let delta=Double(p.light-ref.light)
                if v==0 || v==10 || (v>0 && u==0) {ink.append(delta)} else {wood.append(delta)}
                pixels.append(p)
            }
        }
        guard !wood.isEmpty else {return nil}
        let bias=wood.sorted()[wood.count/2]
        guard abs(bias)<0.08,wood.allSatisfy({abs($0-bias)<0.072}),
              ink.allSatisfy({abs($0-bias)<0.145}) else {return nil}
        func light(_ u:Int,_ v:Int)->Double {Double(pixels[(v+10)*width+u+6].light)*255}
        // Verify both transverse rails and the connecting ink. Current wood
        // cannot be inferred from the disappearance of a dark surface.
        for v in [0,10] {
            let contrast=(-4...4).map {u in min(light(u,v-2),light(u,v+2))-light(u,v)}
            guard contrast.filter({$0>4}).count>=8,contrast.sorted()[4]>9 else {return nil}
        }
        let stem=(2...8).map {v in (light(-2,v)+light(2,v))/2-light(0,v)}
        guard stem.sorted()[3]>3,let low=stem.min(),let high=stem.max(),low>0,high-low<15 else {return nil}
        // A fingertip can stop on bare wood. Require a visible gradient
        // on every adjacent pair of paths from the rim toward the grid.
        // Pairing suppresses one-sample noise without averaging across a hand.
        for u in -4..<4 {
            func level(_ v:Int)->Double {(light(u,v)+light(u+1,v))/2}
            guard light(u,-5)>=0,light(u+1,-5)>=0,
                  level(-2)-level(-5)>2,level(-1)-level(-5)>2 else {return nil}
        }
        // A flat patch can match the average wood brightness while hiding
        // local texture. Test overlapping tiles including the shoulders.
        for u in -6..<6 {
            for v in -9...12 {
                let tile=[light(u,v),light(u+1,v),light(u,v+1),light(u+1,v+1),light(u,v+2),light(u+1,v+2)]
                guard let lo=tile.min(),let hi=tile.max(),lo>=0 else {continue}
                // Bare wood outside the first line must retain variation.
                // Inside, allow low-contrast grain but never a flat patch.
                guard hi-lo>(v<0 ? 0.8:0.25) else {return nil}
            }
        }
        return .init(reference:reference.id,edge:side,column:column,time:time,pixels:pixels)
    }

    // Evidence belongs to one connected on-wood change. A measured
    // obstruction vetoes a shadow regardless of votes elsewhere. Only
    // uncertainty with local corroboration can be tolerated.
    private struct ShadowEvidence {
        var sign:Float=0
        var contrasts=0
        var preserved=Set<Int>()
        var uncertain=Set<Int>()
        var steep=Set<Int>()

        mutating func observe(_ i:Int,delta:SIMD3<Float>,frame:HandOutlineFrame,
                              background:HandOutlineFrame,boundary:HandBoardBoundary)->Bool {
            let here=frame.pixels[i].light,old=background.pixels[i].light
            let shift=here-old
            if sign==0 {sign=shift>0 ? 1:-1}
            guard (delta*sign).min()>0,shift>=(-0.26),shift<=0.20 else {return false}
            if shift < -0.20 {steep.insert(i)}
            for j in [i-1,i+1,i-frame.width,i+frame.width] {
                let (x,y)=frame.grid(j)
                guard boundary.minimumDepth(x:x,y:y)>0 else {continue}
                let before=background.pixels[j],after=frame.pixels[j]
                guard before.valid else {return false}
                let contrast=before.light-old
                let now:Float
                if after.valid {
                    now=after.light-here
                } else {
                    // Only a measured darkening of an already dark neighbor.
                    // A camera hole or an obscured bright patch still vetoes.
                    guard sign<0, before.light<=0.20,
                          let light=frame.outlineDark?[j] ?? frame.darkLight?[j],
                          (0...0.06).contains(light),light<before.light else {return false}
                    uncertain.insert(j)
                    now=light-here
                }
                if abs(contrast)>=0.15 {
                    guard now/contrast>=0.25 else {return false}
                } else if abs(contrast)<0.10 || abs(now-contrast)>0.025 {continue}
                // Retain the original density test on directional
                // contrasts. Count unique sites for spatial support.
                // Uncertain color can contradict but never support a vote.
                if after.valid {
                    contrasts+=1
                    preserved.insert(i)
                }
            }
            return true
        }

        func explains(_ area:Int,width:Int)->Bool {
            guard contrasts>=max(8,area/10),preserved.count>=max(6,area/20),
                  uncertain.count*10<=area,steep.count*20<=area else {return false}
            // Each uncertain site must have multiple intact contrasts
            // within half a grid interval. Distant edges cannot outvote
            // a local hole, even across a large shadow.
            func supported(_ i:Int)->Bool {
                var count=0
                for dy in -5...5 {for dx in -5...5 where dx*dx+dy*dy<=25 {
                    if preserved.contains(i+dy*width+dx) {
                        count+=1
                        if count>=2 {return true}
                    }
                }}
                return false
            }
            return uncertain.allSatisfy(supported) && steep.allSatisfy(supported)
        }
    }

    // Require a solid crossing, then follow the connected change on the
    // wood BEFORE erosion. At 10 samples per interval a fingertip reaching
    // across the margin occupies roughly half a cell. Allow a sampling
    // fringe. Neither printed-line loss nor growth over time is required.
    // Never use this new-entry rule on a pose, withdrawal or visibility.
    private enum EntryFootprint {case small,lighting,substantial}
    private func entryFootprint(_ component:Component,raw:[Bool],frame:HandOutlineFrame,
                                   background:HandOutlineFrame,checkLighting:Bool=false)->EntryFootprint {
        guard let boundary=frame.boundary else {return .substantial}
        let scale=HandOutlineFrame.scale
        // Keep a narrow, deep reach (three samples across by twelve
        // inside) eligible as well as the rounded fingertip at the margin.
        let minimumArea=Int((0.36*scale*scale).rounded())
        let minimumStrong=Int((0.06*scale*scale).rounded())
        let minimumDepth=0.5-0.5/scale
        // Recover approximate channel means from normalized chroma and
        // luma. A change in color ratio on black can represent very few
        // levels of absolute change. No extra image decode or camera work.
        func rgb(_ p:HandOutlineFrame.Pixel)->SIMD3<Float> {
            let r=p.red+1/3,g=p.green+1/3,b=1-r-g
            let luma=(77*r+150*g+29*b)/256
            return SIMD3(r,g,b)*(p.light*255/luma)
        }
        // Seed only at this crossing. Split disconnected interior lobes
        // even if they belong to the same exterior object. No gap closing.
        let w=frame.width
        let steps=[-w-1,-w,-w+1,-1,1,w-1,w,w+1]
        var seen=Set<Int>()
        var verdict=EntryFootprint.small
        for start in component.indices {
            let (x,y)=frame.grid(start)
            let d=boundary.minimumDepth(x:x,y:y)
            guard d>0,d<=sqrt(2)/scale+1e-9,seen.insert(start).inserted else {continue}
            var queue=[start],cursor=0,area=0,strong=0,deep=false
            // Only a reliable empty pose can corroborate a lighting change.
            // While Vision is pending the unmasked comparison stays strict.
            var lighting=checkLighting,evidence=ShadowEvidence()
            while cursor<queue.count {
                let i=queue[cursor];cursor+=1
                let (u,v)=frame.grid(i)
                let depth=boundary.minimumDepth(x:u,y:v)
                guard depth>0 else {continue}
                let delta=rgb(frame.pixels[i])-rgb(background.pixels[i])
                let sum=abs(delta.x)+abs(delta.y)+abs(delta.z)
                guard sum>=30 else {continue}
                area+=1
                if sum>=60 {strong+=1}
                if depth>=minimumDepth-1e-9 {deep=true}
                if lighting {
                    lighting=evidence.observe(i,delta:delta,frame:frame,
                        background:background,boundary:boundary)
                }
                if !lighting && deep && area>=minimumArea && strong>=minimumStrong {return .substantial}
                for step in steps {
                    let j=i+step
                    if raw.indices.contains(j),raw[j],seen.insert(j).inserted {queue.append(j)}
                }
            }
            // Flat wood or sparse detail gives no lighting exemption.
            if deep && area>=minimumArea && strong>=minimumStrong {
                guard lighting else {return .substantial}
                if area>2048 || !evidence.explains(area,width:w) {
                    // A smooth gain change can preserve texture even on
                    // wood without sharp edges. This fit is available only
                    // after every local check passes without uncertainty.
                    guard evidence.uncertain.isEmpty,evidence.steep.isEmpty,
                          entryPreservesTexture(component,frame:frame,background:background)
                    else {return .substantial}
                }
                verdict = .lighting
            }
        }
        return verdict
    }

    private func hasInteriorSupport(_ component:Component,frame:HandOutlineFrame)->Bool {
        var inside=0
        for i in component.indices {
            let p=frame.grid(i),high=Double(frame.cells)-0.25
            let depth=frame.boundary?.minimumDepth(x:p.0,y:p.1) ?? min(p.0+0.75,p.1+0.75,high-p.0,high-p.1)
            if depth>=1/HandOutlineFrame.scale-(frame.boundary == nil ? 0:1e-9) {return true}
            guard depth>0 else {continue}
            inside+=1
            if inside>=9 {return true}
        }
        return false
    }

    /// A solid interior stone cannot borrow a sub-sample exterior sliver to
    /// become a hand crossing. Match the existing interior core evidence rule
    /// at the calibrated physical edge; never infer clearance from elapsed time.
    private func hasSolidExteriorCore(_ component:Component,frame:HandOutlineFrame,edge:Int)->Bool {
        let high=Double(frame.cells)-0.25
        guard let boundary=frame.boundary else {
            return component.indices.contains {i in
                let p=frame.grid(i)
                return [p.1+0.75,high-p.0,high-p.1,p.0+0.75][edge]<0
            }
        }
        var shallow=0
        for i in component.indices {
            let p=frame.grid(i),d=boundary.depth(x:p.0,y:p.1,edge:edge)
            if d <= -1/HandOutlineFrame.scale+1e-9 {return true}
            if d<0 {shallow+=1;if shallow>=9 {return true}}
        }
        return false
    }
    private func depth(x:Double,y:Double,frame:HandOutlineFrame)->Double {
        if let boundary=frame.boundary {return boundary.depth(x:x,y:y,edge:edge)}
        let high=Double(frame.cells)-0.25
        return [y+0.75,high-x,high-y,x+0.75][edge]
    }
    private func unchangedRim(_ points:[(Double,Double)],frame:HandOutlineFrame,background:HandOutlineFrame)->Bool {
        guard !points.isEmpty,points.allSatisfy({$0.0.isFinite && $0.1.isFinite}) else {return false}
        if let boundary=frame.boundary {
            guard let side=(0..<4).first(where:{edge in points.allSatisfy{boundary.depth(x:$0.0,y:$0.1,edge:edge)<0}}) else {return false}
            let along=points.map{boundary.along(x:$0.0,y:$0.1,edge:side)}
            let low=along.min()!-1,high=along.max()!+1
            var count=0
            for i in frame.pixels.indices {
                let (x,y)=frame.grid(i)
                guard boundary.contains(x:x,y:y),boundary.depth(x:x,y:y,edge:side)<=1.5,
                      (low...high).contains(boundary.along(x:x,y:y,edge:side)) else {continue}
                let p=frame.pixels[i],b=background.pixels[i]
                guard p.valid,b.valid,abs(p.light-b.light)<=0.06 else {return false}
                let r=p.red-b.red,g=p.green-b.green
                guard r*r+g*g+(r+g)*(r+g)<=0.035*0.035 else {return false}
                count+=1
            }
            return count>=50
        }
        let minX=points.map{$0.0}.min()!,maxX=points.map{$0.0}.max()!
        let minY=points.map{$0.1}.min()!,maxY=points.map{$0.1}.max()!
        let high=Double(frame.cells-1)
        // Joints must all be beyond one outer line. A pose inside the grid
        // always blocks, even if its color happens to resemble the background.
        let side=maxY<0 ? 0:minX>high ? 1:minY>high ? 2:maxX<0 ? 3:nil
        guard let side else {return false}
        var count=0
        for i in frame.pixels.indices {
            let (x,y)=frame.grid(i)
            // Covers a full edge stone plus fringe; the extra lateral cell
            // includes fingers extending beyond their recognized joints.
            guard x>=(-0.65),y>=(-0.65),x<=high+0.65,y<=high+0.65 else {continue}
            let near:Bool
            switch side {
            case 0:near=y<=0.75 && x>=minX-1 && x<=maxX+1
            case 1:near=x>=high-0.75 && y>=minY-1 && y<=maxY+1
            case 2:near=y>=high-0.75 && x>=minX-1 && x<=maxX+1
            default:near=x<=0.75 && y>=minY-1 && y<=maxY+1
            }
            guard near else {continue}
            let p=frame.pixels[i],b=background.pixels[i]
            guard p.valid,b.valid,abs(p.light-b.light)<=0.06 else {return false}
            let r=p.red-b.red,g=p.green-b.green
            guard r*r+g*g+(r+g)*(r+g)<=0.035*0.035 else {return false}
            count+=1
        }
        return count>=50
    }
    private func preservesBackground(_ component:Component,frame:HandOutlineFrame,background:HandOutlineFrame)->Bool {
        if let boundary=frame.boundary {
            let inside=component.indices.filter {i in let p=frame.grid(i);return boundary.contains(x:p.0,y:p.1)}
            if inside.count != component.indices.count {
                let limited=Component(indices:inside,x:component.x,y:component.y,minimum:component.minimum,
                    maximum:component.maximum,coreInside:component.coreInside)
                return preservesBackground(limited,frame:frame,background:background)
            }
        }
        guard component.indices.count>=100 else {return false}
        let n=Double(component.indices.count)
        var sx=0.0,sy=0.0,sxx=0.0,syy=0.0,sxy=0.0
        for i in component.indices {
            let x=Double(background.pixels[i].light),y=Double(frame.pixels[i].light)
            sx+=x;sy+=y;sxx+=x*x;syy+=y*y;sxy+=x*y
        }
        let vx=sxx-sx*sx/n,vy=syy-sy*sy/n,cov=sxy-sx*sy/n
        // Flat wood cannot prove clearance. Texture must survive a modest
        // brightness/contrast change; a skin-colored region alone never does.
        var slope:Double,offset:Double,residualLimit=0.08,tileLimit=0.0016
        if vx/n>0.0016,vy/n>0.0016,cov/sqrt(vx*vy)>0.98 {
            slope=cov/vx;offset=(sy-slope*sx)/n
        } else {
            // Low-contrast rim grain is easily buried in camera noise. Compare
            // small spatial averages, but still test EVERY original pixel below
            // with tighter residual limits so a fingertip cannot be averaged away.
            guard component.maximum<=0.5 else {return false}
            let members=Set(component.indices),width=frame.width
            var pairs=[(Double,Double)]()
            for i in component.indices {
                var x=0.0,y=0.0,count=0
                for dy in -2...2 {for dx in -2...2 {
                    let col=i%width+dx,row=i/width+dy
                    guard col>=0,col<width,row>=0,row<width else {continue}
                    let j=row*width+col
                    if members.contains(j),background.pixels[j].valid,frame.pixels[j].valid {
                        x+=Double(background.pixels[j].light);y+=Double(frame.pixels[j].light);count+=1
                    }
                }}
                if count>=15 {pairs.append((x/Double(count),y/Double(count)))}
            }
            guard pairs.count>=100 else {return false}
            let count=Double(pairs.count),mx=pairs.map{$0.0}.reduce(0,+)/count,my=pairs.map{$0.1}.reduce(0,+)/count
            let xx=pairs.map{pow($0.0-mx,2)}.reduce(0,+),yy=pairs.map{pow($0.1-my,2)}.reduce(0,+)
            let xy=pairs.map{($0.0-mx)*($0.1-my)}.reduce(0,+)
            guard xx/count>0.0001,yy/count>0.0001,xy/sqrt(xx*yy)>0.985 else {return false}
            slope=xy/xx;offset=my-slope*mx;residualLimit=0.04;tileLimit=0.0004
        }
        guard (0.6...1.4).contains(slope) else {return false}
        var tiles=[Int:(squared:Double,count:Int)]()
        let tileWidth=(frame.width+9)/10
        for i in component.indices {
            let error=Double(frame.pixels[i].light)-slope*Double(background.pixels[i].light)-offset
            // A small remaining fingertip must not disappear into a good
            // whole-component average. Check individual residuals and cells.
            guard background.pixels[i].valid,frame.pixels[i].valid,abs(error)<=residualLimit else {return false}
            let key=(i/frame.width/10)*tileWidth+(i%frame.width/10)
            let previous=tiles[key] ?? (0,0)
            tiles[key]=(previous.squared+error*error,previous.count+1)
        }
        return tiles.values.allSatisfy{$0.count<12 || $0.squared/Double($0.count)<=tileLimit}
    }
    /// A new candidate must not turn a local exposure change into hand entry.
    /// Contrast is judged against the original texture and fitted exposure, not
    /// an absolute current-contrast cutoff that dims along with the shadow.
    /// This does not clear an already tracked hand or accept a stone.
    private func entryPreservesTexture(_ component:Component,frame:HandOutlineFrame,background:HandOutlineFrame)->Bool {
        guard let boundary=frame.boundary else {return false}
        let indices=component.indices.filter {i in let p=frame.grid(i);return boundary.contains(x:p.0,y:p.1)}
        // The shallow strip can be small; it still needs measured texture in
        // its own pixels. External wood/table texture contributes nothing.
        guard indices.count>=12 else {return false}
        let n=Double(indices.count)
        let x=indices.map{Double(background.pixels[$0].light)},y=indices.map{Double(frame.pixels[$0].light)}
        let mx=x.reduce(0,+)/n,my=y.reduce(0,+)/n
        let vx=x.map{pow($0-mx,2)}.reduce(0,+),vy=y.map{pow($0-my,2)}.reduce(0,+)
        let covariance=zip(x,y).map{($0-mx)*($1-my)}.reduce(0,+)
        guard vx/n>0.0001,vy>0,covariance/sqrt(vx*vy)>0.99 else {return false}
        let slope=covariance/vx,offset=my-slope*mx
        guard (0.6...1.4).contains(slope) else {return false}
        // Fit on the solid core but verify the original footprint.
        // Erosion can otherwise hide a locally lost edge from the fit.
        for i in indices {
            for row in [i-frame.width,i,i+frame.width] {
                for j in (row-1)...(row+1) {
                    let (u,v)=frame.grid(j)
                    guard boundary.contains(x:u,y:v) else {continue}
                    let a=background.pixels[j],b=frame.pixels[j]
                    let r=b.red-a.red,g=b.green-a.green
                    guard a.valid,b.valid,abs(Double(b.light)-slope*Double(a.light)-offset)<=0.025,
                          r*r+g*g+(r+g)*(r+g)<=0.025*0.025 else {return false}
                }
            }
        }
        return true
    }
    /// A weak color change over visible wood may touch a much larger
    /// exterior change. Prove that the original texture survives locally.
    /// This never clears a pose or bypasses the two-view withdrawal check.
    private func shallowRimTextureVisible(_ crossing:Component,frame:HandOutlineFrame,
                                          background:HandOutlineFrame)->Bool {
        guard crossing.coreInside,crossing.minimum<0,crossing.maximum<=0.35,
              let boundary=frame.boundary,hasSolidExteriorCore(crossing,frame:frame,edge:edge) else {return false}
        var lo=Double.infinity,hi = -Double.infinity
        for i in crossing.indices {
            let (x,y)=frame.grid(i)
            guard boundary.contains(x:x,y:y) else {continue}
            guard boundary.depth(x:x,y:y,edge:edge)<=0.35 else {return false}
            let along=boundary.along(x:x,y:y,edge:edge)
            lo=min(lo,along);hi=max(hi,along)
        }
        guard lo<=hi else {return false}
        // Include neighboring wood and the outer grid line. Exterior samples
        // contribute neither contrast nor evidence of clearance.
        var patch=[Int](),rim=[Int]()
        var light:Float=0,red:Float=0,green:Float=0
        for i in frame.pixels.indices {
            let (x,y)=frame.grid(i)
            guard boundary.depth(x:x,y:y,edge:edge)<=0.6,
                  (lo-1.5...hi+1.5).contains(boundary.along(x:x,y:y,edge:edge)),
                  boundary.contains(x:x,y:y) else {continue}
            let p=frame.pixels[i],b=background.pixels[i]
            guard p.valid,b.valid else {return false}
            if boundary.depth(x:x,y:y,edge:edge)<=0.5 {
                let r=p.red-b.red,g=p.green-b.green
                guard abs(p.light-b.light)<=0.10,r*r+g*g+(r+g)*(r+g)<=0.04*0.04 else {return false}
                rim.append(i);light+=p.light-b.light;red+=r;green+=g
            }
            patch.append(i)
        }
        // A local fingertip must not borrow unchanged texture from the
        // neighboring grid. Require one consistent lighting shift across
        // the wood, down to each individual sample of the inner rim.
        guard rim.count>=50 else {return false}
        let count=Float(rim.count)
        for i in rim {
            let p=frame.pixels[i],b=background.pixels[i]
            let r=p.red-b.red-red/count,g=p.green-b.green-green/count
            guard abs(p.light-b.light-light/count)<=0.04,
                  r*r+g*g+(r+g)*(r+g)<=0.025*0.025 else {return false}
        }
        let strip=Component(indices:patch,x:crossing.x,y:crossing.y,minimum:0,maximum:0.6)
        return preservesBackground(strip,frame:frame,background:background)
    }
    private func preservesEntryRim(_ component:Component,frame:HandOutlineFrame,background:HandOutlineFrame,entryEdge:Int?=nil)->Bool {
        // An interior stone can change while a hand's shadow remains connected
        // to the rim in the color mask. Prove clearance on the entire entry
        // strip, independently of interior stone changes. Missing poses alone
        // never qualify, and the existing pixel/texture checks retain fingers.
        let sideIndex=entryEdge ?? edge
        guard entryEdge != nil || component.minimum<0 && component.maximum>0.5 else {return false}
        let lateral=component.indices.map {i -> Double in
            let p=frame.grid(i);return sideIndex%2==0 ? p.0:p.1
        }
        guard let lo=lateral.min(),let hi=lateral.max() else {return false}
        var indices=[Int]()
        for i in frame.pixels.indices {
            let p=frame.grid(i),d=frame.boundary?.depth(x:p.0,y:p.1,edge:sideIndex) ??
                [p.1+0.75,Double(frame.cells)-0.25-p.0,Double(frame.cells)-0.25-p.1,p.0+0.75][sideIndex]
            let side=sideIndex%2==0 ? p.0:p.1
            let inside=frame.boundary?.contains(x:p.0,y:p.1) ?? true
            if inside,(-0.4...0.5).contains(d),side>=lo-0.3,side<=hi+0.3 {
                guard frame.pixels[i].valid,background.pixels[i].valid else {return false}
                indices.append(i)
            }
        }
        let rim=Component(indices:indices,x:component.x,y:component.y,minimum:-0.4,maximum:0.5)
        return preservesBackground(rim,frame:frame,background:background)
    }
    private func foreground(_ frame:HandOutlineFrame,background:HandOutlineFrame,direction:(Double,Double,Double)?,whiteStones:[HandOutlineFrame.WhiteStone],retainDiagonal:Bool=true)->(closed:[Bool],core:[Bool],raw:[Bool]) {
        let raw=frame.pixels.indices.map {i->Bool in
            let p=frame.pixels[i],b=background.pixels[i]
            guard p.valid,b.valid else {return false}
            let point=frame.grid(i)
            let neutral=sqrt(p.red*p.red+p.green*p.green+(p.red+p.green)*(p.red+p.green))<=0.12
            if p.light>=0.65,neutral,whiteStones.contains(where:{$0.contains(x:point.0,y:point.1)}) {return false}
            // Chroma is unreliable near black, but a hand covering a black
            // stone (or a dark sleeve over wood) still changes luminance.
            // During broad reacquisition a dark sleeve can cover an already
            // dark stone. A large relative drop can fall below the normal
            // absolute threshold. Keep a noise floor and require the same
            // solid crossing as every other foreground change.
            if active,direction==nil,p.light<=0.16,p.light<=0.60*b.light,b.light-p.light>0.05 {return true}
            if p.light<=0.08 || b.light<=0.08 {return abs(p.light-b.light)>0.10}
            let r=Double(p.red-b.red),g=Double(p.green-b.green)
            if let d=direction {
                if let appearance {
                    let a=Double(p.red)-appearance.0,b=Double(p.green)-appearance.1
                    guard sqrt(a*a+b*b+(a+b)*(a+b))<0.065 else {return false}
                }
                return r*d.0+g*d.1+(-r-g)*d.2>0.018
            }
            // At the physical edge a low-contrast fingertip can disappear
            // between two stronger regions. Include the diagonal band plus
            // one sample of support, only in the ordinary unlearned mask.
            // The solid crossing and separate learned-color search stay intact.
            let delta=sqrt(r*r+g*g+(r+g)*(r+g))
            if retainDiagonal,delta>0.020,let boundary=frame.boundary,
               abs(boundary.minimumDepth(x:point.0,y:point.1))<=0.45 {return true}
            return abs(p.light-b.light)>0.10 || delta>0.035
        }
        // Close one-pixel gaps from grid texture/compression without assuming
        // that disconnected stones belong to the hand.
        let n=frame.width
        var expanded=raw,result=raw,core=Array(repeating:false,count:raw.count)
        for y in 1..<n-1 {for x in 1..<n-1 {
            let i=y*n+x
            expanded[i]=(-1...1).contains{dy in (-1...1).contains{dx in raw[i+dy*n+dx]}}
            guard raw[i],raw[i-1],raw[i+1],raw[i-n],raw[i+n] else {continue}
            let corners=(raw[i-n-1] ? 1:0)+(raw[i-n+1] ? 1:0)+(raw[i+n-1] ? 1:0)+(raw[i+n+1] ? 1:0)
            core[i]=corners==4
            // A diagonal fingertip can lose one corner of a 3x3 patch
            // exactly at the measured wood edge. Keep all four axial
            // neighbors mandatory so a narrow noise bridge cannot qualify.
            if retainDiagonal,corners==3,let boundary=frame.boundary {
                let p=frame.grid(i)
                core[i]=abs(boundary.minimumDepth(x:p.0,y:p.1))<=0.35
            }
        }}
        for y in 1..<n-1 {for x in 1..<n-1 {
            let i=y*n+x
            result[i]=(-1...1).allSatisfy{dy in (-1...1).allSatisfy{dx in expanded[i+dy*n+dx]}}
        }}
        return (result,core,raw)
    }
    private func components(_ mask:[Bool],core:[Bool],frame:HandOutlineFrame)->[Component] {
        let n=frame.width
        var seen=Array(repeating:false,count:mask.count),result=[Component]()
        for start in mask.indices where mask[start] && !seen[start] {
            var indices=[start],cursor=0,sx=0.0,sy=0.0,lo=Double.infinity,hi = -Double.infinity,coreInside=false
            seen[start]=true
            while cursor<indices.count {
                let i=indices[cursor];cursor+=1
                let (x,y)=frame.grid(i),d=depth(x:x,y:y,frame:frame)
                // Crossing the tracked edge's infinite line is not enough:
                // a patch beyond either corner is outside the board too.
                let boardDepth=frame.boundary?.minimumDepth(x:x,y:y) ?? min(x+0.75,y+0.75,Double(frame.cells)-0.25-x,Double(frame.cells)-0.25-y)
                if core[i],boardDepth>0 {coreInside=true}
                sx+=x;sy+=y;lo=min(lo,d);hi=max(hi,boardDepth)
                for dy in -1...1 {for dx in -1...1 where dy != 0 || dx != 0 {
                    let xx=i%n+dx,yy=i/n+dy
                    if xx>=0,xx<n,yy>=0,yy<n {
                        let j=yy*n+xx
                        if mask[j],!seen[j] {seen[j]=true;indices.append(j)}
                    }
                }}
            }
            // Require a solid core to reject thin grid/shadow remnants, while
            // retaining the original boundary pixels of a real component.
            if indices.count>=10,indices.filter({core[$0]}).count>=9 {result.append(.init(indices:indices,x:sx/Double(indices.count),y:sy/Double(indices.count),minimum:lo,maximum:hi,coreInside:coreInside))}
        }
        return result
    }
}

// Older diagnostic archives predate the delayed-clearance flag.
extension HandOutlineTracker.Result {
    init(from decoder:Decoder)throws {
        let values=try decoder.container(keyedBy:CodingKeys.self)
        obstructed=try values.decodeIfPresent(Bool.self,forKey:.obstructed)
        depth=try values.decodeIfPresent(Double.self,forKey:.depth)
        edge=try values.decodeIfPresent(Int.self,forKey:.edge)
        poseLost=try values.decodeIfPresent(Bool.self,forKey:.poseLost) ?? false
        estimate=try values.decodeIfPresent(ClockPressEstimate.self,forKey:.estimate)
        reason=try values.decode(String.self,forKey:.reason)
        clearanceDelayed=try values.decodeIfPresent(Bool.self,forKey:.clearanceDelayed) ?? false
    }
}

// A second, independent check only during AI hand withdrawal. A quiet rim
// never overrides an obstruction, unavailable pose or unconfirmed outline.
struct DepartureReview {
    struct Strip {
        static let positions=4096, stride=24
        let rgb:[UInt8] // at each position, four inner and four outer RGB samples
        func broken(since base:Strip)->Bool {
            let step=Self.stride
            guard rgb.count==Self.positions*step,base.rgb.count==rgb.count else{return true}
            var length=0
            // Include runs straddling the first corner.
            for n in 0..<(Self.positions+23) {
                let i=(n%Self.positions)*step
                var inside=0,outside=0
                for j in i..<(i+12) {
                    inside+=abs(Int(rgb[j])-Int(base.rgb[j]))
                    outside+=abs(Int(rgb[j+12])-Int(base.rgb[j+12]))
                }
                length = min(inside,outside)>=20*12 ? length+1:0
                if length>=24 {return true}
            }
            return false
        }
    }
    private var reference:Strip?
    private var context:String?
    private var edge:HandBoardBoundary?
    private var previous:Double?
    private var lastExcluded = -Double.infinity
    private(set) var pending=false
    private(set) var candidates=0
    mutating func interrupt() {candidates=0}
    mutating func check(_ outline:HandOutlineTracker.Result,pose:HandMotionPose?,time:Double,
                        scope:String,boundary:HandBoardBoundary,strip:()->Strip?)->HandOutlineTracker.Result {
        guard time.isFinite else{return .init(obstructed:outline.obstructed==true ? true:nil,reason:"Invalid departure time")}
        if context != scope || edge != boundary || previous.map({time-$0>0.65})==true {
            self=Self();context=scope;edge=boundary
        }
        guard previous.map({time>$0}) ?? true else {
            return .init(obstructed:pending || outline.obstructed==true ? true:nil,reason:"Repeated departure frame")
        }
        previous=time
        let hand=pose?.obstructed(size:boundary.size,boundary:boundary)
        if !pending {
            // Freeze the first clear rim. An approaching arm can already be
            // in the outer strip before either hand detector calls entry.
            if reference == nil,outline.obstructed==false,hand==false {
                reference=strip()
            }
            if outline.obstructed==true,reference != nil {pending=true}
            if !pending {return outline}
        }
        guard hand==false,outline.obstructed != nil,let base=reference,let current=strip() else {
            lastExcluded=time;interrupt()
            return outline.obstructed==false ? .init(obstructed:hand==true ? true:nil,reason:"Waiting for resolved departure evidence"):outline
        }
        if current.broken(since:base) {
            lastExcluded=time;interrupt()
            return outline.obstructed==false ? .init(obstructed:true,reason:"Waiting for the hand to clear the rim"):outline
        }
        candidates+=1
        if outline.obstructed==false {
            pending=false;interrupt()
            var confirmed=outline
            if let exit=confirmed.estimate,exit.time<=lastExcluded {confirmed.estimate=nil}
            return confirmed
        }
        // End the candidate without authorizing any transition on the limit.
        if candidates>=5 {lastExcluded=time;interrupt()}
        return outline
    }
}
