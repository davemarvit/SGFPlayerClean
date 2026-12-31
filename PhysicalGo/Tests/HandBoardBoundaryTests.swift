import Foundation

@main struct HandBoardBoundaryTests {
    static func main()throws {
        setbuf(stdout,nil);var checks=0
        func check(_ value:Bool,_ message:String) {checks+=1;if !value {print("FAIL",message)};precondition(value,message)}
        let wood=HandBoardBoundary(size:9,vertices:[.init(x:-0.9,y:-0.9),.init(x:8.9,y:-0.9),
            .init(x:8.9,y:8.9),.init(x:-0.9,y:8.9)])!
        check(wood.contains(x:-0.8,y:4),"Wood margin beyond old grid guard is inside")
        check(!wood.contains(x:-1.0,y:4),"Outside wood is outside")
        check(!wood.contains(x:-1.0,y:-0.5),"Outside corner cannot borrow another edge's inside depth")
        check(try JSONDecoder().decode(HandBoardBoundary.self,from:JSONEncoder().encode(wood))==wood,"Boundary round trip")
        check(HandBoardBoundary(size:9,vertices:Array(wood.vertices.reversed()))==nil,"Reversed polygon rejected")
        for offset in 1..<4 {
            check(HandBoardBoundary(size:9,vertices:Array(wood.vertices[offset...])+Array(wood.vertices[..<offset]))==nil,
                  "Cyclic vertex rotation must not relabel top/right/bottom/left")
        }
        check(HandBoardBoundary(size:9,vertices:[.init(x:1,y:1),.init(x:7,y:1),.init(x:7,y:7),.init(x:1,y:7)])==nil,"Boundary excluding intersections rejected")
        check(HandBoardBoundary(size:9,vertices:[.init(x:-3,y:-1),.init(x:9,y:-1),.init(x:9,y:9),.init(x:-1,y:9)])==nil,"Boundary outside sampled image rejected")
        let skew=HandBoardBoundary(size:9,vertices:[.init(x:-0.9,y:-1.1),.init(x:8.8,y:-0.8),.init(x:9.1,y:8.9),.init(x:-0.7,y:9.2)])!
        check(skew.contains(x:0,y:0) && skew.contains(x:8,y:8),"Nonrectangular wood supported")
        // Root's November25 camera-only measurement. The physical border is
        // narrower than the old +/-0.75cell guard on this actual setup.
        let measured=HandBoardBoundary(size:19,vertices:[.init(x:-0.6642,y:-0.5702),.init(x:18.595,y:-0.5964),
            .init(x:18.6244,y:18.5844),.init(x:-0.6348,y:18.5637)])!
        for edge in 0..<4 {
            let a=measured.vertices[edge],b=measured.vertices[(edge+1)%4]
            let dx=b.x-a.x,dy=b.y-a.y,length=hypot(dx,dy)
            for along in [0.03,0.5,0.97] {
                let x=a.x+(b.x-a.x)*along,y=a.y+(b.y-a.y)*along
                let outside=HandMotionPose.Point(id:"finger",x:x+dy/length*0.08,y:y-dx/length*0.08,confidence:0.9)
                let inside=HandMotionPose.Point(id:"finger",x:x-dy/length*0.08,y:y+dx/length*0.08,confidence:0.9)
                check(HandMotionPose(hands:[[outside]]).obstructed(size:19,boundary:measured)==false,"Measured exterior ignored")
                check(HandMotionPose(hands:[[inside]]).obstructed(size:19,boundary:measured)==true,"Measured shallow interior detected")
            }
        }
        let clear=HandMotionPose(hands:[]),n=121
        func rotate(_ x:Double,_ y:Double,_ edge:Int)->(Double,Double) {
            switch edge {case 1:return (8-y,x);case 2:return (x,8-y);case 3:return (y,x);default:return(x,y)}
        }
        func frame(edge:Int=0,tip:Double?=nil,lateral:Double=4,boundary:HandBoardBoundary?=wood)->HandOutlineFrame {
            var pixels=[HandOutlineFrame.Pixel]()
            for row in 0..<n {for col in 0..<n {
                let x=Double(col)/10-2,y=Double(row)/10-2
                let d=[y+0.9,8.9-x,8.9-y,x+0.9][edge],side=edge%2==0 ? x:y
                let hand=tip.map{d<=$0 && abs(side-lateral)<0.4} ?? false
                pixels.append(hand ? .init(red:0.20,green:-0.04,light:0.4):
                    .init(red:0.10,green:0.02,light:Float(0.55+0.05*sin(x*4)+0.05*cos(y*3))))
            }}
            return .init(width:n,cells:9,pixels:pixels,boundary:boundary)
        }
        func pose(edge:Int,y:Double,lateral:Double=4,reliable:Bool=true)->HandMotionPose {
            let count=reliable ? 8:1
            return .init(hands:[(0..<count).map{i in
                let p=rotate(lateral+Double(i%2)*0.05,y-Double(i/2)*0.05,edge)
                return .init(id:"j\(i)",x:p.0,y:p.1,confidence:0.9)
            }],reliable:reliable)
        }
        for edge in 0..<4 {for lateral in [0.0,4.0,8.0] {
            var tracker=HandOutlineTracker()
            for t in [0.0,0.1,0.2] {_=tracker.observe(frame(),pose:clear,at:t,source:"wood")}
            // Moving outside the physical wood, including an incomplete pose,
            // must not invalidate fresh unchanged pixels just inside that edge.
            for (t,tip) in [(0.3,-0.3),(0.4,-0.15),(0.5,-0.2)] {
                let outside=pose(edge:edge,y:-1.2,lateral:lateral,reliable:false)
                check(tracker.observe(frame(edge:edge,tip:tip,lateral:lateral),pose:outside,at:t,source:"wood").obstructed==false,
                      "Sparse outside-only motion interrupted edge\(edge), lateral\(lateral)")
            }
            let shallow=pose(edge:edge,y:-0.7,lateral:lateral)
            check(shallow.obstructed(size:9,boundary:wood)==true,"Shallow physical wood entry is obstructing")
            check(tracker.observe(frame(edge:edge,tip:0.3,lateral:lateral),pose:shallow,at:0.6,source:"wood").obstructed==true,
                  "Shallow entry without grid penetration must stop")
            for t in [0.7,0.8] {
                let lost=tracker.observe(frame(edge:edge,tip:0.3,lateral:lateral),pose:clear,at:t,source:"wood")
                check(lost.obstructed==true,
                      "Tracked shallow hand must not disappear when joints are missed: edge\(edge), lateral\(lateral), time\(t), \(lost.reason)")
            }
            check(tracker.observe(frame(edge:edge,tip:-0.2,lateral:lateral),pose:pose(edge:edge,y:-1.2,lateral:lateral),at:0.9,source:"wood").obstructed==true,
                  "First exit remains pending independent visual confirmation")
            check(tracker.observe(frame(edge:edge,tip:-0.3,lateral:lateral),pose:pose(edge:edge,y:-1.2,lateral:lateral),at:1.0,source:"wood").obstructed==false,
                  "Outside-only movement must not retain an exited hand")
            // Partial interior pose has no clearance proof and cannot exploit
            // the new outside-only exception.
            let partial=pose(edge:edge,y:-0.7,lateral:lateral,reliable:false)
            check(tracker.observe(frame(edge:edge,tip:0.3,lateral:lateral),pose:partial,at:1.1,source:"wood").obstructed != false,
                  "Sparse interior pose must remain unknown/blocked")
        }}
        // Exterior motion, isolated edge/corner stones and the laser dot do
        // not create a crossing hand. Texture-preserving light changes are
        // nuisance controls, not clearance from mean brightness alone.
        for edge in 0..<4 {for lateral in [0.0,4.0,8.0] {
            for scenario in ["outside","black","white","dot","exposure","shadow","shadow finger","outside texture finger","bowl bridge"] {
                let background=frame()
                var pixels=background.pixels
                for i in pixels.indices {
                    let (x,y)=background.grid(i),d=[y+0.9,8.9-x,8.9-y,x+0.9][edge],side=edge%2==0 ? x:y
                    let center=rotate(lateral,0,edge),disk=hypot(x-center.0,y-center.1)<0.45
                    switch scenario {
                    case "outside":if d < -0.05 && abs(side-lateral)<0.4 {pixels[i] = .init(red:0.2,green:-0.04,light:0.4)}
                    case "black":if disk {pixels[i] = .init(red:0,green:0,light:0.03)}
                    case "white":if disk {pixels[i] = .init(red:0,green:0,light:0.95)}
                    case "dot":if hypot(x-center.0,y-center.1)<0.15 {pixels[i] = .init(red:0.6,green:-0.3,light:0.95)}
                    case "exposure":pixels[i].light=pixels[i].light*1.15+0.02
                    case "shadow","shadow finger","outside texture finger":
                        if d<1.2 && abs(side-lateral)<0.4 {pixels[i].light*=0.75}
                        if scenario != "shadow",d>=0,d<0.4,abs(side-lateral)<0.3 {
                            pixels[i] = scenario=="outside texture finger" ? .init(red:0.10,green:0.02,light:0.40):
                                .init(red:0.04,green:0,light:0.95)
                        }
                    default:
                        let bowl=d < -0.15 && abs(side-lateral)<0.5
                        let bridge=d<1 && abs(side-lateral)<0.01
                        if disk || bowl || bridge {pixels[i] = .init(red:0,green:0,light:0.05)}
                    }
                }
                let changed=HandOutlineFrame(width:n,cells:9,pixels:pixels,boundary:wood)
                var tracker=HandOutlineTracker()
                for t in [0.0,0.1,0.2] {_=tracker.observe(background,pose:clear,at:t,source:"controls")}
                for t in [0.3,0.4] {
                    let finger=scenario=="shadow finger" || scenario=="outside texture finger"
                    check(tracker.observe(changed,pose:clear,at:t,source:"controls").obstructed==finger,
                          "Outside/stone/light control seeded hand: \(scenario), edge\(edge), lateral\(lateral)")
                }
            }
        }}
        for edge in 0..<4 {for lateral in [0.0,4.0,8.0] {
            var missed=HandOutlineTracker()
            for t in [0.0,0.1,0.2] {_=missed.observe(frame(),pose:clear,at:t,source:"missed")}
            // A short brush alone should not start a track. A larger reach
            // ending in the margin must seed before the first printed line.
            check(missed.observe(frame(edge:edge,tip:0.3,lateral:lateral),pose:clear,at:0.3,source:"missed").obstructed==false,
                  "A small brush seeded an image-only track")
            check(missed.observe(frame(edge:edge,tip:0.75,lateral:lateral),pose:clear,at:0.4,source:"missed").obstructed==true,
                  "Margin fingertip must seed without a hand pose")
        }}
        // A large exterior change grazes one sampled row just inside the
        // measured rim. Test width, depth and strength independently.
        let fractional=HandBoardBoundary(size:9,vertices:[.init(x:-0.85,y:-0.85),.init(x:8.85,y:-0.85),
            .init(x:8.85,y:8.85),.init(x:-0.85,y:8.85)])!
        for edge in 0..<4 {for mode in ["fringe","strong","wide","deep","pose","unknown"] {
            let background=frame(boundary:fractional)
            var fringePixels=background.pixels,tracker=HandOutlineTracker()
            for i in fringePixels.indices {
                let (x,y)=background.grid(i),d=[y+0.85,8.85-x,8.85-y,x+0.85][edge]
                let lateral=abs((edge%2==0 ? x:y)-4)
                if d<0 && lateral<1.6 {fringePixels[i].red+=0.07}
                if d>0 && d<(mode=="deep" ? 0.35:0.21) && lateral<(mode=="wide" ? 0.8:0.25) {
                    fringePixels[i].red += mode=="strong" ? 0.07:0.021
                }
            }
            for t in [0.0,0.1,0.2] {_=tracker.observe(background,pose:clear,at:t,source:"fringe")}
            let evidence:HandMotionPose?=mode=="unknown" ? nil:(mode=="pose" ? pose(edge:edge,y:0):clear)
            let result=tracker.observe(HandOutlineFrame(width:n,cells:9,pixels:fringePixels,boundary:fractional),pose:evidence,at:0.3,source:"fringe")
            check(result.obstructed==(mode=="unknown" ? nil:mode=="pose"),
                  "Exterior support, edge \(edge), mode \(mode), \(result.reason)")
        }}

        // Strong color along the table and one line on the wood can make
        // a solid foreground core. Only a patch on the wood corroborates
        // that line. Even high contrast on a few centers is too small.
        // A positive pose remains independent and an unknown stays unknown.
        for edge in 0..<4 {for mode in ["line","spikes","patch","mixed","bands","narrow","contrast","pose","unknown"] {
            let bg=frame(boundary:fractional)
            var pixels=bg.pixels,tracker=HandOutlineTracker()
            for i in pixels.indices {
                let (x,y)=bg.grid(i),d=[y+0.85,8.85-x,8.85-y,x+0.85][edge]
                let lateral=abs((edge%2==0 ? x:y)-4)
                if d<0 && lateral<1.6 {pixels[i].red+=0.07}
                if mode=="bands" && d>0 && d<0.31 && lateral<0.35 {
                    // Two columns agree, the third changes in the opposite direction.
                    let col=Int(((edge%2==0 ? x:y)*HandOutlineFrame.scale).rounded())
                    pixels[i].red += (col/2)%2==0 ? 0.07:-0.07
                    continue
                }
                if mode=="mixed" && d>0 && d<0.31 && lateral<0.35 {
                    pixels[i].red += d<0.1 || d>0.2 ? 0.07:-0.07
                    continue
                }
                if mode=="narrow" && d>0 && d<0.31 && lateral<0.15 {
                    pixels[i].red+=0.07
                    continue
                }
                if mode != "narrow" && d>0 && d<0.21 && lateral<0.35 {
                    let strong=d<0.1 || mode=="patch" || (mode=="spikes" && lateral<0.01)
                    pixels[i].red += strong ? 0.07:0.021
                    if mode=="contrast" && lateral<0.01 && d<0.1 {pixels[i].light+=0.2}
                }
            }
            for t in [0.0,0.1,0.2] {_=tracker.observe(bg,pose:clear,at:t,source:"line")}
            let changed=HandOutlineFrame(width:n,cells:9,pixels:pixels,boundary:fractional)
            let evidence:HandMotionPose?=mode=="unknown" ? nil:(mode=="pose" ? pose(edge:edge,y:0):clear)
            let result=tracker.observe(changed,pose:evidence,at:0.3,source:"line")
            check(result.obstructed==(mode=="unknown" ? nil:mode=="pose"),
                  "On-wood evidence, edge \(edge), mode \(mode), \(result.reason)")
        }}

        // Seven samples across and six deep, all within the unprinted margin.
        // Outside-only connections must not combine two narrow entries.
        for edge in 0..<4 {
            let bg=frame(boundary:fractional)
            var base=HandOutlineTracker()
            for t in [0.0,0.1,0.2] {_=base.observe(bg,pose:clear,at:t,source:"entry")}
            for mode in ["margin","small","wide-shallow","weak","split","interior","exterior","touch","corner"] {
                var pixels=bg.pixels
                for i in pixels.indices {
                    let (x,y)=bg.grid(i)
                    let d=[y+0.85,8.85-x,8.85-y,x+0.85][edge]
                    let u=Int(((edge%2==0 ? x:y)*10).rounded())-40
                    let dx=mode=="split" ? min(abs(u-8),abs(u+8)):abs(u)
                    let inside=d>0 && d<0.6 && dx<=(mode=="split" ? 2:3)
                    let exterior=d<0 && abs(u)<=15
                    var change=exterior || inside
                    if mode=="interior" {change=inside && d>0.1}
                    if mode=="exterior" {change=exterior}
                    if mode=="touch" {change=d<0.1 && abs(u)<=15}
                    if mode=="small" {change=change && (d<0 || dx<=2)}
                    if mode=="wide-shallow" {change=exterior || (d<0.4 && abs(u)<=12)}
                    if mode=="corner" {change=u < -49 && abs(d)<0.8}
                    if change {
                        if mode=="weak" {pixels[i].red+=0.025}
                        else {pixels[i] = .init(red:0.22,green:-0.06,light:0.33)}
                    }
                }
                let f=HandOutlineFrame(width:n,cells:9,pixels:pixels,boundary:fractional)
                let want=mode=="margin"
                var tracker=base
                check((base.assessStoneMasks(f) != .unnecessary)==want,"Unmasked entry mismatch \(mode) \(edge)")
                check(tracker.observe(f,pose:clear,at:0.3,source:"entry").obstructed==want,"Track mismatch \(mode) \(edge)")
            }
        }

        // A shadow can look hand-sized. At a known physical crossing,
        // test every strong grid contrast on the changing wood. A pose
        // miss, blank wood and an erased line cannot borrow this result.
        for mode in ["darken","brighten","hidden","flat","hand","pending","reversed","mixed","faded"] {
            var pixels=frame(boundary:fractional).pixels
            for i in pixels.indices {
                let mark=mode != "flat" && i%n%5==0
                pixels[i] = .init(red:0.03,green:0.01,light:mark ? 0.4:(mode=="faded" ? 0.56:0.7))
            }
            let bg=HandOutlineFrame(width:n,cells:9,pixels:pixels,boundary:fractional)
            for i in pixels.indices {
                let (x,y)=bg.grid(i)
                if abs(x-4)>1.5 || y>0.7 {continue}
                pixels[i].light += mode=="brighten" ? 0.13:-0.13
                // A red ratio shift on the dark stripe still lowers all
                // channels. On the lighter wood it raises red from 189 to
                // 209 while green and blue fall, contradicting the shadow.
                if mode=="mixed" && abs(x-4.1)<0.05 && abs(y)<0.05 {pixels[i].red+=0.18}
                if mode=="faded" && abs(y)<0.05 {
                    // Retain the same sign on both sides but lose contrast.
                    if abs(x-4.1)<0.05 {pixels[i].light=0.37}
                    if abs(x-4)<0.05 {pixels[i].light=0.345}
                }
                if abs(x-4)<0.05 && abs(y)<0.05 {
                    if mode=="hidden" {pixels[i].light=0.57}
                    if mode=="reversed" {pixels[i].light=0.64}
                }
            }
            let f=HandOutlineFrame(width:n,cells:9,pixels:pixels,boundary:fractional)
            var tracker=HandOutlineTracker()
            for t in [0.0,0.1,0.2] {_=tracker.observe(bg,pose:clear,at:t,source:"contrast")}
            check(tracker.assessStoneMasks(f) == .required,"Pending Vision waived a large change")
            let evidence:HandMotionPose?=mode=="pending" ? nil:(mode=="hand" ? pose(edge:0,y:0):clear)
            let result=tracker.observe(f,pose:evidence,at:0.3,source:"contrast",requireResolvedPose:true)
            check(result.obstructed==(mode=="pending" ? nil:!["darken","brighten"].contains(mode)),
                  "Lighting and local contrast, \(mode), \(result.reason)")
        }

        // The same dim sample can be a color dropout or absent camera
        // evidence. Only measured brightness with nearby surviving edges
        // can explain the former. Exercise the ordinary and direct sources.
        for mode in ["gray","direct","absent","distant","many","erased","bright","steep","widespread","extreme","pending","pose"] {
            let grid=frame(boundary:fractional)
            var reference=grid.pixels
            let center=grid.index(x:4,y:0)!
            var dim=Set([center])
            if mode=="many" {
                for i in reference.indices {
                    let (x,y)=grid.grid(i)
                    if abs(x-4)<1.2 && abs(y)<0.6 && i%3==0 {dim.insert(i)}
                }
            }
            for i in reference.indices {
                let (x,_)=grid.grid(i)
                let stripe=i%n%5==0 && (mode != "distant" || abs(x-4)>0.6)
                reference[i] = .init(red:0.03,green:0.01,light:stripe ? 0.4:0.7)
                if dim.contains(i) {reference[i].light=mode=="bright" ? 0.7:0.15}
            }
            let bg=HandOutlineFrame(width:n,cells:9,pixels:reference,boundary:fractional)
            var pixels=reference
            for i in pixels.indices {
                let (x,y)=grid.grid(i)
                if abs(x-4)>1.5 || y>0.7 {continue}
                pixels[i].light-=mode=="widespread" ? 0.23:0.13
                if dim.contains(i) {pixels[i] = .invalid}
            }
            if mode=="erased" {pixels[center+5].light=0.57}
            if mode=="steep" {pixels[center+2].light=0.46}
            if mode=="extreme" {pixels[center+2].light=0.35}
            var f=HandOutlineFrame(width:n,cells:9,pixels:pixels,boundary:fractional)
            let readings=Dictionary(uniqueKeysWithValues:dim.map{($0,Float(0.03))})
            if mode=="direct" {f.darkLight=readings}
            else if mode != "absent" {f.outlineDark=readings}
            var tracker=HandOutlineTracker()
            for t in [0.0,0.1,0.2] {_=tracker.observe(bg,pose:clear,at:t,source:"shadow")}
            check(tracker.assessStoneMasks(f) == .required,"Missing Vision accepted a shadow: \(mode)")
            let evidence:HandMotionPose?=mode=="pending" ? nil:(mode=="pose" ? pose(edge:0,y:0):clear)
            let result=tracker.observe(f,pose:evidence,at:0.3,source:"shadow",requireResolvedPose:true)
            let shadow=["gray","direct","steep"].contains(mode)
            check(result.obstructed==(mode=="pending" ? nil:!shadow),"Uncertain outlines: \(mode), \(result.reason)")
            if shadow {
                check(tracker.checkpoint.temporal?.references.isEmpty==true,"Learned a shadow as bare wood")
            }
        }

        // A tentative exit must not teach the next frame that a rejected
        // hand image is bare wood. Keep the independent review pending.
        for unavailable in [false,true] {
            var state=HandOutlineTracker()
            let bg=frame(),tip=frame(edge:0,tip:0.75)
            typealias Strip=DepartureReview.Strip
            let clean=Strip(rgb:Array(repeating:80,count:Strip.positions*Strip.stride))
            let covered=Strip(rgb:Array(repeating:160,count:clean.rgb.count))
            func step(_ f:HandOutlineFrame,_ t:Double,_ strip:Strip?)->Bool? {
                let previous=state
                let raw=state.observe(f,pose:clear,at:t,source:"cameraPresentation",requireResolvedPose:true)
                return state.reviewDeparture(raw,previous:previous,pose:clear,time:t,scope:"review",boundary:wood){strip}.obstructed
            }
            for t in [0.0,0.1,0.2,0.3] {_=step(bg,t,clean)}
            check(step(tip,0.4,covered)==true,"Missing rim entry")
            var pixels=bg.pixels
            pixels[bg.index(x:4,y:4)!].light=0.1
            let changed=HandOutlineFrame(width:n,cells:9,pixels:pixels,boundary:wood)
            check(step(changed,0.5,covered)==true,"Missing first exit check")
            check(step(changed,0.6,unavailable ? nil:covered) != false && state.departureReview.pending,
                  "Released despite unresolved rim")
            let i=bg.index(x:4,y:4)!
            check(state.checkpoint.background?.pixels[i].light==bg.pixels[i].light,
                  "Unconfirmed exit became the reference")
            check(step(bg,0.7,clean)==false && !state.departureReview.pending,"Confirmed withdrawal never cleared")
        }

        var missed=HandOutlineTracker()
        for t in [0.0,0.1,0.2] {_=missed.observe(frame(),pose:clear,at:t,source:"missed")}
        var mismatch=frame()
        mismatch.boundary=HandBoardBoundary(size:19,vertices:[.init(x:-1,y:-1),.init(x:19,y:-1),.init(x:19,y:19),.init(x:-1,y:19)])
        check(missed.observe(mismatch,pose:clear,at:0.4,source:"missed").obstructed==nil,"Wrong board-size perimeter is unknown")
        // A lifted shadow can still match the learned color. Independent
        // clear wood and a complete printed border must agree twice.
        for size in [9,13,19] {
            let end=Double(size-1),n=(size+3)*10+1
            let boundary=HandBoardBoundary(size:size,vertices:[.init(x:-0.7,y:-0.7),
                .init(x:end+0.7,y:-0.7),.init(x:end+0.7,y:end+0.7),.init(x:-0.7,y:end+0.7)])!
            func scene(_ old:Bool)->HandOutlineFrame {
                var pixels=[HandOutlineFrame.Pixel]()
                for i in 0..<(n*n) {
                    let x=i%n-20,y=i/n-20
                    let ink=(0...(size-1)*10).contains(x) && (0...(size-1)*10).contains(y) &&
                        (x%10==0 || y%10==0)
                    let shade=((x+20)/6+(y+20)/8)%2==0 ? 30:65
                    let level=(ink ? 100:175)+i%7-(old ? shade:0)
                    pixels.append(.init(red:old ? -0.04:0.04,green:0,light:Float(level)/255))
                }
                return .init(width:n,cells:size,pixels:pixels,boundary:boundary)
            }
            let bright=scene(false),dark=scene(true)
            let ref=HandOutlineTracker.EmptyReference(id:UUID()){x,y in
                bright.index(x:x,y:y).map{bright.pixels[$0]}
            }
            for edge in 0..<4 {
                var tracker=HandOutlineTracker(checkpoint:.init(background:dark,active:true,edge:edge,
                    center:[end/2,end/2],direction:[1,0,-1],appearance:[0.04,0]))
                for t in [1.0,1.1,1.2] {
                    let r=tracker.observe(bright,pose:clear,at:t,source:"cameraPresentation",emptyReference:ref)
                    if t==1.2 {check(r.reason=="Confirming exposed wood and printed border","Expected independent rim proof")}
                    check(r.obstructed==true && r.estimate==nil,"Premature lighting exit")
                }
                var copy=tracker
                let second=copy.observe(bright,pose:clear,at:1.3,source:"cameraPresentation",emptyReference:ref)
                check(second.obstructed==false && second.estimate==nil,"Exposed perimeter failed confirmation")
                for kind in ["skin","dark","ink","missing","interior"] {
                    var pixels=bright.pixels
                    for i in pixels.indices {
                        let (x,y)=bright.grid(i)
                        let d=[y,end-x,end-y,x][edge]
                        let u=edge%2==0 ? x:y
                        guard abs(u-3.5)<0.45 else {continue}
                        if kind=="ink" && abs(d)<0.2 {pixels[i].light=0.69}
                        if kind=="interior" && abs(d-3.5)<0.4 {pixels[i].light=0.2}
                        if d > -0.15 {continue}
                        if kind=="skin" {pixels[i].red=0.12}
                        if kind=="dark" {pixels[i].light=0.1}
                        if kind=="missing" {pixels[i] = .invalid}
                    }
                    let changed=HandOutlineFrame(width:n,cells:size,pixels:pixels,boundary:boundary)
                    copy=tracker
                    let blocked=copy.observe(changed,pose:clear,at:1.3,source:"cameraPresentation",emptyReference:ref)
                    check(blocked.obstructed != false,"Hidden obstruction in restored lighting")
                }
            }
        }
        print("PASS: \(checks) explicit wood-boundary checks; camera detector recall is not simulated")
    }
}
