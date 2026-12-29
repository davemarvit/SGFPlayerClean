import Foundation
import CoreGraphics

@main struct VerifiedDotMonitorTests {
    typealias M=VerifiedDotMonitor
    typealias Color=SIMD3<Int>
    static func main() {
        var count=0
        func check(_ ok:Bool,_ message:String) {precondition(ok,message);count+=1}
        let grid=BoardCalibration(size:19,corners:[.init(x:0.05,y:0.05),.init(x:0.95,y:0.05),
            .init(x:0.95,y:0.95),.init(x:0.05,y:0.95)])!
        let epoch=UUID(),session=UUID()
        func frame(_ id:UInt64,_ stream:UUID?=nil)->M.Frame {
            let t=100+Double(id)*0.04
            return .init(streamEpoch:stream ?? epoch,frameID:id,capturedAtUptime:t,arrivedAtUptime:t,
                         capturedAtUnix:t+1000,timestampSource:"cameraPresentation",presentationSeconds:t)
        }
        for (row,col,pitch) in [(9,9,40),(0,18,24),(18,0,58)] {
            let target=M.Target(source:"ai",session:session,moveNumber:87,size:19,row:row,col:col,
                black:true,decisionReceivedAtUnix:1090)
            let scope=M.Scope(target:target,sequence:7,epoch:epoch,context:"board")
            let proof=M.Proof(id:1,capturedAt:frame(1).capturedAtUptime)
            for (wood,light,offset) in [(Color(165,132,107),Color(255,248,240),0),
                                        (Color(70,63,58),Color(190,77,85),-10),
                                        (Color(198,187,163),Color(230,228,252),12)] {
                func picture(_ spot:Color?,surface:Color?=nil,shift:Int=0,ambient:Int=0,distant:Bool=false)->CGImage {
                    let n=20*pitch+1,cx=(col+1)*pitch,cy=(row+1)*pitch
                    var pixels=[UInt8](repeating:255,count:n*n*4)
                    for j in -pitch...pitch {for i in -pitch...pitch {
                        let x=i*40/pitch,y=j*40/pitch
                        var color=wood
                        if let surface,x*x+y*y<18*18 {color=surface}
                        if distant,x > 24 {color=Color(25,17,2)}
                        let dx=x-offset-shift
                        if let spot,dx*dx+y*y<=16 {color=spot}
                        let base=((cy+j)*n+cx+i)*4
                        for k in 0..<3 {pixels[base+k]=UInt8(clamping:color[k]+ambient)}
                    }}
                    let provider=CGDataProvider(data:Data(pixels) as CFData)!
                    return CGImage(width:n,height:n,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:n*4,
                        space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:.init(rawValue:CGImageAlphaInfo.premultipliedLast.rawValue),
                        provider:provider,decode:nil,shouldInterpolate:false,intent:.defaultIntent)!
                }
                let baseline=picture(light),covered=picture(nil)
                check(M.Patch(covered,calibration:grid,target:target)?.noResidualCore==true,"Bare wood")
                for residual in [Color(255,248,240),Color(110,112,240)] {
                    check(M.Patch(picture(residual),calibration:grid,target:target)?.noResidualCore==false,
                          "Residual bright dot blocks early return")
                }
                if row==9 && offset==0 {
                    let reach=M(enabled:true,localHold:true)
                    reach.configure(scope,proof:nil)
                    _=reach.observe(baseline,frame:frame(1),context:"board",calibration:grid)
                    reach.configure(scope,proof:proof)
                    func hand(_ x:Double,_ y:Double=9,count:Int=12)->HandMotionPose {
                        .init(hands:[(0..<count).map{.init(id:String($0),x:x,y:y,confidence:0.9)}])
                    }
                    for id in 2...152 {
                        let f=frame(UInt64(id))
                        _=reach.observe(baseline,frame:f,context:"board",calibration:grid)
                        let r=reach.receipt(frame:f,context:"board",now:f.capturedAtUptime+0.04,pose:hand(13))
                        check(r?.measurement?.frameID==f.frameID && r?.referenceFrame==1,"Keep original optical reference")
                        reach.configure(scope,proof:proof,handUntil:f.capturedAtUptime+5)
                    }
                    var unknown=hand(13);unknown.reliable=false
                    var crossed=hand(13);crossed.hands[0]+=hand(5).hands[0]
                    var multiple=hand(13);multiple.hands+=hand(6).hands
                    for pose in [nil,hand(10.9),hand(13,count:7),unknown,crossed,multiple] {
                        check(reach.receipt(frame:frame(152),context:"board",now:106.1,pose:pose)?.measurement==nil,
                              "No new optics for uncertain or nearby hand")
                    }
                    _=reach.observe(covered,frame:frame(153),context:"board",calibration:grid)
                    check(reach.receipt(frame:frame(153),context:"board",now:106.14,pose:hand(13))==nil,
                          "Cover veto remains after the original expiry")
                    let bare=M.Patch(covered,calibration:grid,target:target)!
                    check(bare.measuredCore(bare)==nil,"Unchanged wood alone cannot renew")
                    let lit=M.Patch(baseline,calibration:grid,target:target)!
                    let shifted=M.Patch(picture(light,shift:2),calibration:grid,target:target)!
                    check(lit.measuredCore(shifted)==nil,"Shifted core cannot renew")
                }
                let watch=M(enabled:true,localHold:true)
                func sample(_ image:CGImage,_ id:UInt64,_ ctx:String="board")->M.Change? {
                    watch.observe(image,frame:frame(id),context:ctx,calibration:grid)
                }
                watch.configure(scope,proof:nil)
                check(sample(baseline,1)==nil && sample(covered,2)==nil,"Acquisition is outside the rule")
                watch.configure(scope,proof:proof)
                check(sample(baseline,3)==nil,"Steady")
                check(sample(picture(light,ambient:22),4)==nil,"Room light")
                check(sample(picture(light,distant:true),5)==nil,"Unrelated motion")
                let t=frame(5).capturedAtUptime
                let steady=watch.receipt(frame:frame(5),context:"board",now:t+0.1)
                check(steady?.referenceFrame==1 && steady?.sequence==7 &&
                      steady?.referenceUptime==proof.capturedAt,"Same-frame independent steady signal")
                watch.configure(scope,proof:proof,comparisonOnly:true)
                check(watch.receipt(frame:frame(5),context:"board",now:t+0.1)==nil &&
                      !watch.matches(capturedAt:t,scope:scope,proof:proof),"No hand exception from retained reference")
                check(watch.receipt(frame:frame(5),context:"board",now:t+0.1,forRenewal:true)==steady &&
                      watch.receipt(frame:frame(5),context:"board",now:t+0.21,forRenewal:true)==nil,
                      "Comparison-only use never rebases capture age")
                watch.configure(scope,proof:proof)
                check(watch.receipt(frame:frame(5),context:"board",now:t+0.21)==nil,"Expired comparison")
                check(watch.receipt(frame:frame(5),context:"other",now:t)==nil,"Wrong context")
                check(watch.receipt(frame:frame(5,UUID()),context:"board",now:t)==nil,"Wrong camera epoch")
                check(watch.receipt(frame:frame(6),context:"board",now:t+0.05)==nil,"No result for next frame")
                for mode in ["renewed","different","missing","retired","changed after"] {
                    let m=M(enabled:true,localHold:true)
                    m.configure(scope,proof:nil)
                    _=m.observe(baseline,frame:frame(1),context:"board",calibration:grid)
                    if mode != "missing" {
                        _=m.observe(mode=="different" ? covered:baseline,frame:frame(3),context:"board",calibration:grid)
                    }
                    m.configure(scope,proof:proof)
                    _=m.observe(baseline,frame:frame(5),context:"board",calibration:grid)
                    if mode=="changed after" {_=m.observe(covered,frame:frame(6),context:"board",calibration:grid)}
                    if mode=="retired" {m.configure(nil,proof:nil)}
                    m.configure(scope,proof:.init(id:3,capturedAt:frame(3).capturedAtUptime))
                    let compared=m.receipt(frame:frame(5),context:"board",now:t+0.150690)
                    check((compared?.referenceFrame==3)==(mode=="renewed"),"Recompare pending crop "+mode)
                    check(m.receipt(frame:frame(5),context:"board",now:t+0.204293)==nil,"No stale rollover")
                }
                check(sample(covered,6) != nil,"Spot covered")
                check(watch.receipt(frame:frame(5),context:"board",now:t+0.1)==nil,"Change revokes earlier crops")
                let legacy=M(enabled:true,localHold:false)
                legacy.configure(scope,proof:nil)
                _=legacy.observe(baseline,frame:frame(1),context:"board",calibration:grid)
                legacy.configure(scope,proof:proof)
                _=legacy.observe(baseline,frame:frame(5),context:"board",calibration:grid)
                check(legacy.receipt(frame:frame(5),context:"board",now:t)==nil,"Rollback preserves independent hand stop")
                check(legacy.observe(covered,frame:frame(6),context:"board",calibration:grid) != nil,"Rollback retains dot stops")
                check(sample(picture(light,shift:offset>0 ? -10:10),7) != nil,"Spot displaced")
                for color in [Color(13,16,19),Color(237,236,231)] {
                    check(sample(picture(light,surface:color),color.x==13 ? 8:9) != nil,
                          "A stone can leave the same bright return")
                }
                check(sample(covered,9)==nil && sample(covered,3)==nil,"Old or duplicate capture")
                check(sample(covered,10,"other")==nil,"Wrong camera")
                check(watch.observe(covered,frame:frame(10,UUID()),context:"board",calibration:grid)==nil,"Old stream")
                watch.configure(scope,proof:.init(id:1,capturedAt:100.4))
                check(sample(covered,11)==nil,"A timestamp mismatch cannot select a reference")
                watch.configure(scope,proof:.init(id:99,capturedAt:frame(99).capturedAtUptime))
                check(sample(covered,12)==nil,"Missing reference")
                watch.configure(nil,proof:nil)
                watch.configure(scope,proof:proof)
                check(sample(covered,13)==nil,"No reuse after retirement")
                let disabled=M(enabled:false)
                disabled.configure(scope,proof:nil)
                _=disabled.observe(baseline,frame:frame(1),context:"board",calibration:grid)
                disabled.configure(scope,proof:proof)
                check(disabled.observe(covered,frame:frame(2),context:"board",calibration:grid)==nil,"Rollback")
            }
        }
        // One fixed capture reference, one fresh comparison. Nothing here
        // changes a detector deadline or supplies a grant.
        let target=M.Target(source:"ai",session:session,moveNumber:91,size:19,row:9,col:9,
                            black:true,decisionReceivedAtUnix:1090)
        func patch(_ change:Color = .zero, at x:Int=4, y:Int=16, shift:Int=0,
                   spot:Bool=true,shadow:Int=0,cut:Int=5,second:Bool=false,
                   surface:Int=0,extra:Bool=false,edge:Color?=nil,edgeX:Int=7,edgeY:Int=0,gain:Int=0,ramp:Int=0,vertical:Bool=false,band:Int=0,
                   sensor:((Int,Int)->Color)?=nil)->M.Patch {
            let n=801
            var pixels=[UInt8](repeating:255,count:n*n*4)
            for j in -32...32 {for i in -32...32 {
                let k=((j+400)*n+i+400)*4
                var rgb=Color(161,130,100)
                if surface>0 && i*i+j*j<=225 {rgb=Color(repeating:surface)}
                if spot && (i-shift)*(i-shift)+j*j<=16 && i<cut {rgb=Color(250,248,245)}
                if gain != 0 && i*i+j*j<=16 {
                    rgb=Color(repeating:gain>0 && i*i+j*j<=4 ? 255:245-abs(gain))
                }
                // A single step across the crop, with flat ambient margins.
                let t=vertical ? i:j
                if t>=12 && t<=24 {rgb &+= Color(repeating:ramp)}
                if t>=12 && t<15 {rgb &+= Color(repeating:band)}
                if let sensor {rgb &+= sensor(i,j)}
                if let edge,i==edgeX && j==edgeY {rgb=edge}
                if extra && (i+11)*(i+11)+(j-4)*(j-4)<=4 {rgb=Color(250,248,245)}
                if abs(j-y)<=2 && (abs(i-x)<=2 || (second && abs(i+4)<=2)) {rgb &+= change}
                for c in 0..<3 {pixels[k+c]=UInt8(clamping:rgb[c]+shadow*(i+32)/64)}
            }}
            let provider=CGDataProvider(data:Data(pixels) as CFData)!
            let im=CGImage(width:n,height:n,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:n*4,
                            space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:.init(rawValue:CGImageAlphaInfo.premultipliedLast.rawValue),
                            provider:provider,decode:nil,shouldInterpolate:false,intent:.defaultIntent)!
            return M.Patch(im,calibration:grid,target:target)!
        }
        let base=patch(),blue=Color(0,0,42)
        // Separate sub-alarm color and a short fragment fully outside
        // half a pitch are measured separately on the same exposure.
        for dx in [-1,1] {for dy in [-1,1] {
            func corner(_ offset:Int=34,_ gain:Int=21)->(Int,Int)->Color {
                { x,y in
                    dx*x+dy*y==offset && abs(x)<25 && abs(y)<25 ? Color(repeating:gain):.zero
                }
            }
            let tint=Color(24,0,0)
            let mild=patch(tint,at:4*dx,y:16*dy,sensor:corner())
            for score in [mild.compare(base)!,base.compare(mild)!] {
                check(!score.changed && !score.requiresClearHand && score.confirmsSteady &&
                      score.decision=="quietCorner","Two small peripheral changes permit a distant hand")
            }
            for span in [8,9,10,11] {
                var score=base.compare(mild)!
                score.peripheralSpan=span
                check(score.requiresClearHand==(span>=10) && score.confirmsSteady==(span<10)
                      && !score.changed,"Only a substantial peripheral change needs a clear hand")
            }
            for danger in [patch(tint,at:4*dx,y:16*dy,spot:false,sensor:corner()),
                           patch(tint,at:4*dx,y:16*dy,shift:3,cut:9,sensor:corner()),
                           patch(tint,at:4*dx,y:16*dy,sensor:corner(28)),
                           patch(tint,at:4*dx,y:16*dy,sensor:corner(34,40)),
                           patch(tint,at:6*dx,y:0,sensor:corner()),
                           patch(Color(42,0,0),at:4*dx,y:16*dy,sensor:corner())] {
                check(danger.compare(base)!.changed && base.compare(danger)!.changed,
                      "Disturbed core, near or strong change must stop")
            }
        }}
        // Two bands produce a weak edge and one secondary red excursion.
        // The same samples must explain both, regardless of position or order.
        func bands(_ x:Int,_ y:Int,vertical:Bool=false,sign:Int=1)->(Int,Int)->Color {
            { i,j in
                guard abs(i-x)<=2,abs(j-y)<=2 else {return .zero}
                return (vertical ? i<=x:j<=y) ? Color(sign*8,-sign*15,0):Color(sign*44,sign*6,0)
            }
        }
        for (x,y) in [(12,6),(-12,6),(6,12),(-6,-12),(0,14),(14,0)] {
            for vertical in [true,false] {
                let other=patch(sensor:bands(x,y,vertical:vertical))
                for s in [base.compare(other)!,other.compare(base)!] {
                    check(max(s.addedEdges,s.lostEdges)>8 && s.maxRG>=22 && s.local<38,
                          "Exercise both inputs")
                    check(!s.changed && s.confirmsSteady && !s.requiresClearHand && s.decision=="sharedWeakEdge" && s.coreResult=="steady",
                          "Only one weak feature")
                }
            }
        }
        let shared=bands(12,6)
        // Hold color, contrast and the bright core fixed. Vary only the
        // extent of the same weak feature across the quarter-pitch boundary.
        func extended(_ span:Int)->M.Patch {
            patch(sensor:{ x,y in
                if abs(x-12)>2 && x>=7 && x<=7+span && abs(y-6)<=2 {
                    return Color(repeating:y<=6 ? -12:10)
                }
                return shared(x,y)
            })
        }
        func cameraImage(_ patch:M.Patch)->CGImage {
            var data=[UInt8](repeating:255,count:801*801*4)
            for y in 0..<65 {
                let k=4*((368+y)*801+368)
                data.replaceSubrange(k..<(k+260),with:patch.bytes[(260*y)..<(260*y+260)])
            }
            return CGImage(width:801,height:801,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:3204,
                space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:.init(rawValue:CGImageAlphaInfo.premultipliedLast.rawValue),
                provider:CGDataProvider(data:Data(data) as CFData)!,decode:nil,shouldInterpolate:false,intent:.defaultIntent)!
        }
        // Hold tolerance is radial in the fixed grid, not per axis. Rounding
        // at a quarter grid interval must not qualify movement at the limit.
        for direction:SIMD2<Float> in [.init(1,0),.init(0,-1),.init(-0.6,0.8)] {
            for distance:Float in [0,0.344,1,5,9.99,10,10.01] {
                check(M.Patch.withinHoldTolerance(direction*distance)==(distance<10),
                      "Strict quarter-grid bound")
            }
        }
        // Reweight a stationary disk enough to move the centroid over the
        // former one-sample cutoff. No bright pixel entered or left it.
        for axis in [0,1] {
            func weighted(_ side:Int,_ tint:Color)->M.Patch {
                patch(tint,at:12,y:6,sensor:{ x,y in
                    x*x+y*y<=16 && side*(axis==0 ? x:y)>0 ? Color(repeating:-32):.zero
                })
            }
            let a=weighted(1,.zero),b=weighted(-1,blue)
            for s in [a.compare(b)!,b.compare(a)!] {
                check(s.centroidShift>=1 && s.centroidShift<10 && s.coreResult=="steady" &&
                      s.confirmsSteady,"Stable support permits in-tolerance uncertainty")
            }
            check(a.measuredCore(b)==nil,"A held comparison cannot extend distant-hand authority")
        }
        // A strong single blue residual away from an intact return requires
        // current hand clearance. A separate hand or uncertain Vision result
        // must never get a steady receipt from this frame or its predecessor.
        let remoteTint=Color(0,0,56)
        // A lit, registered white core can have a blue channel one count
        // above red. This grants no same-frame stationary or renewal credit.
        do {
            let white=Color(254,244,255)
            let a=patch(edge:white,edgeX:0,edgeY:0)
            let b=patch(remoteTint,edge:Color(254,242,254),edgeX:0,edgeY:0)
            for s in [a.compare(b)!,b.compare(a)!] {
                check(s.requiresClearHand && !s.confirmsSteady && !s.independentStop,
                      "White center remains part of the existing light")
            }
            check(!a.noResidualCore && !b.noResidualCore,"Neither lit crop can prove dark")
            for (x,y) in [(0,0),(4,0),(-10,0)] {
                let rival=patch(remoteTint,edge:Color(194,190,252),edgeX:x,edgeY:y)
                check(a.compare(rival)!.independentStop && rival.compare(a)!.independentStop,
                      "A rival or unsupported color is still an independent stop")
            }
            // One opposing peak can reduce the average below 52.
            let low=patch(Color(0,0,-52),edge:Color(180,160,255),edgeX:4,edgeY:16)
            let mixed=base.compare(low)!
            check(mixed.local>=38 && mixed.local<52 && mixed.independentStop,
                  "Window cancellation cannot hide a competing return")
            let clipped=patch(remoteTint,edge:Color(254,244,230),edgeX:0,edgeY:0)
            check(a.compare(clipped)!.independentStop,"Local change at the shared white sample")
        }

        for (x,y) in [(12,6),(-12,6),(6,12),(6,-12)] {
            for sign in [-1,1] {
                let other=patch(Color(0,0,56*sign),at:x,y:y)
                for s in [base.compare(other)!,other.compare(base)!] {
                    check(s.local>=52 && s.changed && s.requiresClearHand &&
                          !s.confirmsSteady && !s.independentStop,"Remote blue still requires clear Vision")
                }
            }
        }
        do {
            let m=M(enabled:true,localHold:true)
            let scope=M.Scope(target:target,sequence:7,epoch:epoch,context:"board")
            m.configure(scope,proof:nil)
            func observe(_ p:M.Patch,_ id:UInt64)->M.Change? {
                m.observe(cameraImage(p),frame:frame(id),context:"board",calibration:grid)
            }
            func receipt(_ id:UInt64,_ renewal:Bool=false)->Bool {
                m.receipt(frame:frame(id),context:"board",now:frame(id).capturedAtUptime+0.04,
                          forRenewal:renewal) != nil
            }
            check(observe(base,1)==nil,"Reference")
            m.configure(scope,proof:.init(id:1,capturedAt:frame(1).capturedAtUptime))
            check(observe(base,2)==nil && receipt(2),"Prior evidence")
            check(observe(patch(remoteTint),3)==nil && !receipt(3) && !receipt(3,true) && !receipt(2),
                  "No hand, delayed Vision or renewal credit from the strong residual")
            m.configure(scope,proof:.init(id:2,capturedAt:frame(2).capturedAtUptime))
            check(!receipt(3) && !receipt(3,true),"No credit across reference change")
            check(observe(base,4)==nil && receipt(4),"Fresh image restores the ordinary comparison")
        }
        for danger in [
            patch(remoteTint,spot:false),patch(remoteTint,extra:true),patch(remoteTint,cut:1),
            patch(remoteTint,second:true),patch(remoteTint,at:8,y:0),patch(remoteTint,shift:3,cut:9),
            patch(remoteTint,surface:14),patch(remoteTint,surface:232),patch(remoteTint,band:40),
            patch(remoteTint,edge:Color(162,130,190),edgeX:4,edgeY:14),
            patch(remoteTint,edge:Color(180,180,210),edgeX:-10,edgeY:0),
            patch(remoteTint,edge:Color(50,45,40),edgeX:0,edgeY:0),
            patch(Color(-10,-10,84)),patch(Color(0,0,90)),patch(Color(0,30,56)),patch(Color(40,0,56)),
            patch(remoteTint,sensor:{ x,y in x*x+y*y<10 ? Color(repeating:-170):.zero }),
            patch(remoteTint,sensor:{ x,y in abs(x)<2 && abs(y)<=4 ? Color(repeating:-165):.zero }),
            patch(remoteTint,sensor:{ x,y in abs(x+12)<=2 && abs(y-6)<=2 ? Color(0,0,-25):.zero })
        ] {
            for s in [base.compare(danger)!,danger.compare(base)!] {
                check(s.independentStop,"Lost, split, multiple, bright or obstructed returns still stop")
            }
        }
        // Near-white board: light can disappear in the blue channel alone,
        // without motion, a broad change or a luminance contour alarm.
        for drop in [42,53,65] {
            let cream=Color(89,118,145-drop)
            let lit=patch(sensor:{ x,y in x*x+y*y>16 ? cream:.zero })
            let dark=patch(spot:false,sensor:{ _,_ in cream })
            let score=lit.compare(dark)!
            check(score.maxRG==0 && score.broad==0 && !score.contourChanged && score.independentStop,
                  "Blue is the only loss signal on the bright fixture")
        }
        // Opposite brightness gradients can move a weighted center without
        // moving the return. Combine with several unrelated surface signals.
        for axis in [0,1] {for gain in [18,22,26] {
            func lit(_ delta:Color, _ side:Int, _ extra:Bool=false)->M.Patch {
                patch(delta,at:12,y:6,sensor:{ x,y in
                    if x*x+y*y<=16 && side*(axis==0 ? x:y)>0 {return Color(repeating:-gain)}
                    if extra && abs(x+12)<=2 && abs(y+6)<=2 {return Color(0,0,-41)}
                    return .zero
                })
            }
            let a=lit(.zero,1)
            for tint in [Color(0,0,42),Color(-42,0,0),Color(-42,43,-42)] {
                let b=lit(tint,-1,true)
                for reverse in [false,true] {
                    let u=reverse ? b:a,v=reverse ? a:b
                    let score=u.compare(v)!
                    check(score.centroidShift>0.5 && score.centroidShift<1 &&
                          score.confirmsSteady && score.coreResult=="steady",
                          "Brightness shifts and small mixed colors must stay steady")
                    let m=M(enabled:true,localHold:true)
                    let scope=M.Scope(target:target,sequence:7,epoch:epoch,context:"board")
                    m.configure(scope,proof:nil)
                    for id in UInt64(1)...3 {
                        let change=m.observe(cameraImage(id==3 ? v:u),frame:frame(id),context:"board",calibration:grid)
                        check(change==nil,"Combined variation issued a stop")
                        if id==1 {m.configure(scope,proof:.init(id:1,capturedAt:frame(1).capturedAtUptime))}
                    }
                    m.configure(scope,proof:.init(id:2,capturedAt:frame(2).capturedAtUptime))
                    let receipt=m.receipt(frame:frame(3),context:"board",now:frame(3).capturedAtUptime+0.05)
                    check(receipt?.referenceFrame==2,"Lost same-frame hand proof at reference rollover")
                }
            }
            // A hard green step on this flat fixture really does introduce
            // a complete high-contrast outline. Preserve that separate veto.
            let outline=lit(Color(0,43,0),-1,true)
            for z in [a.compare(outline)!,outline.compare(a)!] {
                check(z.coreResult=="steady" && max(z.supportedNew,z.supportedOld)>8 &&
                      z.independentStop,"A registered dot cannot clear a supported obstruction")
            }
            for hazard in [patch(blue,shift:1,cut:10),patch(blue,cut:2),patch(blue,spot:false),
                           patch(blue,extra:true),patch(blue,shift:3,cut:10)] {
                check(a.compare(hazard)!.independentStop && hazard.compare(a)!.independentStop,
                      "Real displacement or lost return with a color change")
            }
        }}
        // Adjacent edge samples stay bright but cross the white threshold.
        // Keep the remote tint, center motion and hand path in this test.
        for axis in [0,1] {
            func shoulder(_ current:Bool, x:Int = -4, visible:Bool=true)->M.Patch {
                patch(current ? blue:.zero,at:12,y:6,sensor:{ i,j in
                    let u=axis==0 ? i:j,v=axis==0 ? j:i
                    if u==x && (v==1 || v==2) {
                        let edge=current ? Color(254,230,230) : (visible ? Color(230,185,180):Color(80,70,65))
                        return edge &- Color(161,130,100)
                    }
                    if i*i+j*j<=16 && (current ? u>0 : u<0) {return Color(repeating:-18)}
                    return .zero
                })
            }
            for (x,visible) in [(-4,true),(-4,false),(-6,true)] {
                let a=shoulder(false,x:x,visible:visible),b=shoulder(true,x:x)
                for z in [a.compare(b)!,b.compare(a)!] {
                    check(z.centroidShift>0.5 && z.centroidShift<1,"Edge excursion challenges position")
                    if x == -4 && visible {
                        check(z.confirmsSteady && !z.independentStop,"Attached bright edge with fixed registration")
                    } else {
                        check(z.independentStop && !z.confirmsSteady,"Dark gap or disconnected new peak")
                    }
                }
            }
        }
        // A second tint changes the diagnostic label but cannot veto
        // a directly steady cue. Exercise both directions and the actual
        // receipt used to keep a hand elsewhere from interrupting it.
        for delta in [Color(0,0,42),Color(42,0,0),Color(0,23,42),Color(0,0,51)] {
            for second in [Color(-23,0,0),Color(0,0,-43),Color(0,0,43)] {
                let pair=patch(delta,at:12,y:6,sensor:{ x,y in
                    abs(x+12)<=2 && abs(y-6)<=2 ? second:.zero
                })
                for reverse in [false,true] {
                    let a=reverse ? pair:base,b=reverse ? base:pair
                    let score=a.compare(b)!
                    check(score.changed && score.coreResult=="steady" && score.confirmsSteady,
                          "Compact off-core signals are not independent evidence of coverage")
                    let monitor=M(enabled:true,localHold:true)
                    let scope=M.Scope(target:target,sequence:7,epoch:epoch,context:"board")
                    monitor.configure(scope,proof:nil)
                    _=monitor.observe(cameraImage(a),frame:frame(1),context:"board",calibration:grid)
                    monitor.configure(scope,proof:.init(id:1,capturedAt:frame(1).capturedAtUptime))
                    check(monitor.observe(cameraImage(b),frame:frame(2),context:"board",calibration:grid)==nil,
                          "No independent change event")
                    check(monitor.receipt(frame:frame(2),context:"board",now:frame(2).capturedAtUptime+0.05) != nil,
                          "Same-frame proof retained even for a hand elsewhere")
                }
            }
        }
        // More than 26 dim blue responses arrive before a material band
        // in scan order. The compact-pattern shortlist cannot bound it.
        for sign in [-1,1] {
            let band=patch(sensor:{ x,y in
                if (-17 ... -9).contains(y) && abs(x)<=13 {return Color(0,0,sign*20)}
                if (10...14).contains(y) && abs(x)<=7 {return Color(0,0,sign*42)}
                return .zero
            })
            for score in [base.compare(band)!,band.compare(base)!] {
                check(score.weakSurfaceSpan==12 && score.requiresClearHand && !score.independentStop,
                      "Review the full band even after many earlier weak samples")
            }
        }
        for value in [38,42,51,52] {
            var score=M.Patch.Scores(local:Float(value),broad:3,noise:4)
            score.coreResult="steady"
            score.weakSurfaceSpan=9
            check(value==52 ? score.independentStop:score.confirmsSteady,"Local strength boundary")
            score.weakSurfaceSpan=10
            check(value==52 ? score.independentStop:score.requiresClearHand,"Extent boundary")
            score.supportedNew=9
            check(score.independentStop,"Supported obstruction still stops")
            score.supportedNew=0
            score.coreResult="coreContact"
            check(score.independentStop,"Core contact still stops")
        }
        for span in [8,9,10,11] {for reverse in [false,true] {
            let altered=extended(span)
            let score=reverse ? altered.compare(base)!:base.compare(altered)!
            check(score.sharedEdgeSpan==span && score.requiresClearHand==(span>=10),
                  "Same weak variation, different extent")
            let monitor=M(enabled:true,localHold:true)
            let scope=M.Scope(target:target,sequence:7,epoch:epoch,context:"board")
            let plain=cameraImage(base),edge=cameraImage(altered)
            func observe(_ im:CGImage,_ id:UInt64)->M.Change? {
                monitor.observe(im,frame:frame(id),context:"board",calibration:grid)
            }
            func hasReceipt(_ id:UInt64)->Bool {
                monitor.receipt(frame:frame(id),context:"board",now:frame(id).capturedAtUptime+0.1) != nil
            }
            let reference=reverse ? edge:plain
            monitor.configure(scope,proof:nil)
            _=observe(reference,1)
            monitor.configure(scope,proof:.init(id:1,capturedAt:frame(1).capturedAtUptime))
            check(observe(reference,2)==nil && hasReceipt(2),"Steady crop permits distant hand")
            check(observe(reverse ? plain:edge,3)==nil,"No direct OFF from one peripheral variation")
            check(hasReceipt(3)==(span<10),"Only a small variation permits the same-frame hand")
            if span>=10 {check(!hasReceipt(2),"A larger change revokes older steady evidence")}
            monitor.configure(scope,proof:.init(id:2,capturedAt:frame(2).capturedAtUptime))
            check(hasReceipt(3)==(span<10),"Same rule after proof rollover")
            check(observe(reference,4)==nil && hasReceipt(4),"A fresh steady frame can qualify again")
            check(observe(cameraImage(patch(spot:false)),5) != nil,"Lost spot stops without a hand")
        }}
        // A weak surface signal still invalidates hand clearance, but is
        // never a standalone stop, including an unrecognized combination.
        for n in [9,12,32,64] {
            var weak=M.Patch.Scores(local:25,broad:4,noise:5)
            weak.lostEdges=n
            weak.coreResult="steady"
            check(weak.independentStop,"Unreviewed evidence cannot clear the view")
            weak.weakSurfaceSpan=10
            check(weak.changed && !weak.independentStop && weak.requiresClearHand && !weak.confirmsSteady,
                  "Weak secondary evidence requires same-frame hand")
            weak.supportedNew=9
            check(weak.independentStop,"A supported contour remains independent")
            weak.supportedNew=0
            weak.coreResult="weakCore"
            check(weak.independentStop,"No direct core proof")
        }
        // A flat red offset must not excuse a green edge, even if
        // the offset itself takes the connected sample count from 8 to 10.
        for green in [16,18] {
            let overlap=patch(sensor:{i,j in
                abs(i-12)<=2 && abs(j-6)<=2 ? Color(23,j<=6 ? -20:green,0):.zero
            })
            for s in [base.compare(overlap)!,overlap.compare(base)!] {
                check(max(s.addedEdges,s.lostEdges)>8 && s.maxRG>=22 && s.local<38 &&
                      s.coreResult=="steady" && s.changed,"Independent overlapping changes must veto")
            }
        }
        // A separate subtle change can evade both the channel and
        // luminance limits. The joint explanation still has to reject it.
        for offset in [Color(11,-17,-15),Color(0,16,0),Color(17,0,0)] {
            let faint=patch(offset,at:-12,y:6,sensor:shared)
            for s in [base.compare(faint)!,faint.compare(base)!] {
                check(s.local<38 && s.maxRG>=22 && s.changed && s.coreResult=="steady",
                      "Another faint patch must veto a shared explanation")
                check(!s.independentStop && !s.requiresClearHand && s.confirmsSteady,
                      "Small fluctuations have no effect with or without a hand")
            }
        }
        let separate=patch(Color(23,0,0),at:-12,y:6,sensor:shared)
        let nearby=patch(Color(23,0,0),at:6,y:6,sensor:shared)
        let independent=patch(Color(23,0,0),at:12,y:6,band:21)
        for danger in [separate,nearby,independent,
                       patch(sensor:bands(8,0)),patch(spot:false,sensor:shared),
                       patch(shift:3,cut:9,sensor:shared),patch(cut:1,sensor:shared),
                       patch(extra:true,sensor:shared),patch(surface:14,sensor:shared),
                       patch(surface:232,sensor:shared),patch(ramp:35,sensor:shared),
                       patch(Color(repeating:21),at:-12,y:6,sensor:shared)] {
            for s in [base.compare(danger)!,danger.compare(base)!] {
                check(s.changed,"Separate surface, near spot or unsteady core must veto")
            }
        }
        check(!base.compare(patch(Color(23,0,0),at:12,y:6))!.changed,
              "Secondary red evidence alone is not a veto")
        // Contrast review and a separate sub-alarm tint must commute.
        // A real contour or a missing spot still stops without a hand.
        for direction in [-1,1] {
            let faint=patch(Color(repeating:16),at:-12*direction,y:6)
            let high=patch(Color(23,0,0),at:12*direction,y:6,sensor:{i,j in
                abs(i+12*direction)<=2 && abs(j-6)<=2 ? Color(repeating:35):.zero
            })
            for s in [high.compare(faint)!,faint.compare(high)!] {
                check(s.confirmedContinuity && !s.changed && s.confirmsSteady,
                      "A resolved edge cannot promote a peripheral tint")
            }
            check(high.compare(base)!.changed && base.compare(high)!.changed,
                  "Unresolved contour remains independent")
            check(high.compare(patch(spot:false))!.changed,"Missing dot remains independent")
        }
        // A new low-contrast contour below the historical RGB trigger.
        // Mirrors, both polarities and different places across the patch.
        for x in [-14,0,14] {for y in [-14,0,14] where x != 0 || y != 0 {
            for level in [-26,26] {
                let altered=patch(Color(repeating:level),at:x,y:y)
                let added=base.compare(altered)!,lost=altered.compare(base)!
                check(added.local<38 && added.addedEdges>8 && added.changed,"New contour")
                check(lost.local<38 && lost.lostEdges>8 && lost.changed,"Hidden contour")
            }
        }}
        // Identical geometry at different contrasts, in both directions.
        // Contrast reversal, absent core or removal of the boundary must veto.
        for x in [-14,0,14] {for y in [-14,0,14] where x != 0 || y != 0 {
            for sign in [-1,1] {
                let high=patch(Color(repeating:sign*35),at:x,y:y)
                let low=patch(Color(repeating:sign*16),at:x,y:y)
                for s in [high.compare(low)!,low.compare(high)!] {
                    check(!s.changed && s.confirmedContinuity && s.coreResult=="steady","Directed structure survived")
                }
                check(high.compare(patch(Color(repeating:-sign*16),at:x,y:y))!.changed,"Opposite polarity")
                check(high.compare(base)!.changed,"No supporting edge")
                let dark=patch(Color(repeating:sign*35),at:x,y:y,spot:false)
                check(dark.compare(patch(Color(repeating:sign*16),at:x,y:y,spot:false))!.changed,"Unverified contrast change")
            }
        }}
        for vertical in [true,false] {for sign in [-1,1] {
            let line=patch(vertical:vertical,band:sign*21)
            for score in [line.compare(base)!,base.compare(line)!] {
                check(!score.changed && score.unsupportedResponse && score.coreResult=="steady","Two sides of one faint stripe")
            }
            check(line.compare(patch(spot:false))!.changed,"Weak stripe cannot clear lost core")
            check(line.compare(patch(shift:3,cut:9))!.changed,"Weak stripe cannot clear displaced core")
            let weak=patch(ramp:sign*21,vertical:vertical)
            let strong=patch(ramp:sign*35,vertical:vertical)
            let outline=patch(Color(repeating:sign*21),at:13,y:12)
            for score in [weak.compare(base)!,base.compare(weak)!] {
                check(!score.changed && score.unsupportedResponse && score.coreResult=="steady","Weak one-sided response")
            }
            for other in [strong,outline] {
                for s in [other.compare(base)!,base.compare(other)!] {
                    check(s.changed && max(s.supportedOld,s.supportedNew)>8 || s.changed && s.maxRG>=22,"Strong step or weak closed outline")
                }
            }
            check(weak.compare(patch(spot:false))!.changed,"Core loss still blocks")
            check(weak.compare(patch(shift:3,cut:9))!.changed,"Displaced core still blocks")
        }}
        let tint=patch(Color(-13,0,-44))
        for s in [base.compare(tint)!,tint.compare(base)!] {
            check(s.surfaceLuma>8 && s.coreResult=="steady" && !s.changed,"Steady isolated color with no contour")
        }
        for level in [-51,-43,-38,38,42,51] {
            let other=patch(Color(0,0,level))
            for score in [base.compare(other)!,other.compare(base)!] {
                check(score.local>=38 && score.isolatedBlue && !score.changed,"Isolated off-core blue excursion")
            }
        }
        for x in [0,1,2,3,4,5,6,7] {
            // A positive excursion clips to ten levels on the white
            // core. Darken it and account for the two-sample stride.
            let score=base.compare(patch(Color(0,0,-50),at:x,y:0))!
            check(score.local>=38 && score.changed,"Never ignore a change at the spot")
        }
        for v in [Color(42,0,0),Color(0,42,0),Color(0,0,52),Color(22,0,42),
                  Color(0,22,42),Color(39,39,39),Color(-42,-42,-42)] {
            check(base.compare(patch(v))!.changed,"Other channels or stronger change")
        }
        for v in [patch(blue,spot:false),patch(blue,shift:3,cut:9),patch(blue,cut:1),
                  patch(blue,second:true),patch(blue,surface:14),patch(blue,surface:232),patch(blue,extra:true)] {
            check(base.compare(v)!.changed,"Motion, occupancy, lost or ambiguous light")
        }
        check(patch(spot:false).compare(patch(blue,spot:false))!.changed,"No white core cannot explain a change")
        // A static center paired with an independent, remote C18-like excursion.
        let rim=Color(-6,9,-39),weak=Color(212,192,189)
        let edge=patch(rim,at:-4,edge:weak)
        let plain=patch(edge:Color(210,187,176))
        for s in [plain.compare(edge)!,edge.compare(plain)!] {
            check(!s.changed && s.fringe==4 && s.centroidShift<0.5,"Weak fringe beside compact core")
        }
        let varying=patch(rim,at:-4,gain:9)
        for s in [base.compare(varying)!,varying.compare(base)!] {
            check(!s.changed && s.decision=="steadyShape" && s.overlap<0.9,"Separate gain from footprint")
        }
        // An unrelated change must not interrupt a visible, stationary cue.
        func continued(_ a:M.Patch,_ b:M.Patch)->Bool {
            guard let forward=a.compare(b),let reverse=b.compare(a) else {return false}
            for result in [forward,reverse] {
                if result.changed {return false}
                if result.decision=="belowThreshold" {continue}
                if result.coreResult != "steady" {return false}
                guard result.centroidShift >= 0, result.centroidShift <= 0.5 else {return false}
            }
            return true
        }
        for steady in [patch(rim,at:-4,gain:-7),patch(rim,at:-4,gain:15),
                        patch(rim,at:-4,edge:Color(242,188,187)),patch(rim,at:-4,edge:Color(210,196,197)),
                        patch(rim,at:-4,edge:weak,edgeX:8)] {
            check(continued(plain,steady),"Still visible at the same point")
        }
        for suspect in [patch(rim,at:-4,shift:1,cut:10,edge:weak),
                        patch(rim,at:-4,cut:2,edge:weak),patch(rim,at:-4,extra:true,edge:weak)] {
            check(plain.compare(suspect)!.changed && suspect.compare(plain)!.changed,"Ambiguous blue excursion")
        }
        let quiet=patch(edge:Color(211,181,160))
        let faint=patch(rim,at:0,edge:Color(213,188,186))
        let existing=patch(edge:Color(231,180,174))
        let shoulder=patch(rim,at:0,edge:Color(237,191,186))
        let single=patch(edge:Color(226,196,173),edgeX:4)
        let brighter=patch(rim,at:0,edge:Color(250,222,221),edgeX:4)
        for (a,b) in [(quiet,faint),(existing,shoulder),(single,brighter)] {
            for score in [a.compare(b)!,b.compare(a)!] {
                check(score.isolatedBlue && !score.changed && score.centroidShift<=0.5 && score.coreResult=="steady","Bounded edge fluctuation")
            }
        }
        for v in [patch(rim,at:0,edge:Color(213,188,190)),
                  patch(rim,at:0,edge:Color(251,188,186)),
                  patch(rim,at:0,edge:Color(214,195,198)),
                  patch(rim,at:0,edge:Color(212,188,186),edgeX:9)] {
            check(continued(quiet,v),"No interruption for an off-center sample")
        }
        for v in [patch(rim,at:0,shift:2,cut:9,edge:Color(213,188,186)),
                  patch(rim,at:0,extra:true,edge:Color(213,188,186)),
                  patch(rim,at:0,cut:1,edge:Color(213,188,186)),
                  patch(rim,at:0,spot:false,edge:Color(213,188,186))] {
            check(quiet.compare(v)!.changed && v.compare(quiet)!.changed,"Ambiguous edge change")
        }
        let red=Color(237,144,189)
        let border=patch(edge:red,edgeX:-3,edgeY:13)
        let still=patch(rim,at:-4,edge:Color(238,140,185),edgeX:-3,edgeY:13)
        for s in [border.compare(still)!,still.compare(border)!] {
            check(!s.changed && s.coreResult=="steady","Stable red on guard ring")
        }
        for c in [Color(200,144,189),Color(237,122,189),Color(237,144,220),
                  Color(250,144,189),Color(222,144,189)] {
            let other=patch(rim,at:-4,edge:c,edgeX:-3,edgeY:13)
            check(continued(border,other),"Remote color change alongside fixed cue")
        }
        do {
            let danger=patch(rim,at:-4,edge:Color(251,251,251),edgeX:-3,edgeY:13)
            check(border.compare(danger)!.changed && danger.compare(border)!.changed,"Changed guard ring")
        }
        check(continued(patch(edge:red,edgeX:-3,edgeY:14),patch(rim,at:-4,edge:red,edgeX:-3,edgeY:14)),
              "Existing bright sample cannot veto a steady indication")
        for amount in [0,37,38,39,40,42] {
            let nuisance=Color(0,0,-amount)
            let lit=patch(nuisance,at:0,edge:Color(242,208,197),edgeX:6,edgeY:1)
            check(continued(base,lit),"Stable position across remote color trigger")
            for obscured in [patch(nuisance,spot:false),patch(nuisance,cut:1),
                             patch(nuisance,shift:8,cut:14),patch(nuisance,surface:14)] {
                check(base.compare(obscured)!.changed && obscured.compare(base)!.changed,
                      "Loss, cover, displacement and occupancy still interrupt")
            }
        }
        for shade in [-35,-25,-15,15,25,35] {
            check(!base.compare(patch(shadow:shade))!.changed,"Gradual passing shade")
            check(base.compare(patch(spot:false,shadow:shade))!.changed,"Loss in passing shade")
            check(base.compare(patch(shift:8,shadow:shade,cut:14))!.changed,"Displacement in passing shade")
        }
        print("PASS \(count) verified dot checks")
    }
}
