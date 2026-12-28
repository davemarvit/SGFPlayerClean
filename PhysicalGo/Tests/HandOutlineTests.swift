import Foundation
@main struct HandOutlineTests {
    static func main() throws {
        setbuf(stdout,nil)
        var checks=0
        func check(_ value:Bool,_ message:String) {checks+=1;if !value {print("FAIL \(checks): \(message)")};precondition(value,message)}
        let clear=HandMotionPose(hands:[]),size=9,n=121
        func frame(_ depth:Double?,edge:Int=0,stone:Bool=false)->HandOutlineFrame {
            var pixels=[HandOutlineFrame.Pixel]()
            for row in 0..<n {for col in 0..<n {
                let x=Double(col)/10-2,y=Double(row)/10-2
                let d=[y+0.75,8.75-x,8.75-y,x+0.75][edge],lateral=edge%2==0 ? x:y
                let hand=depth.map{d <= $0 && (2...5).contains(lateral)} ?? false
                let placed=stone && hypot(x-3.5,y-3)<0.45
                pixels.append(hand ? .init(red:0.12,green:-0.02,light:0.55):placed ? .init(red:0,green:0,light:0.95):.init(red:0.10,green:0.02,light:0.65))
            }}
            return .init(width:n,cells:size,pixels:pixels)
        }
        func pose(edge:Int)->HandMotionPose {
            func rotate(_ x:Double,_ y:Double)->(Double,Double) {
                switch edge {case 1:return (8-y,x);case 2:return (8-x,8-y);case 3:return (y,8-x);default:return(x,y)}
            }
            return .init(hands:[(0..<12).map{i in
                let p=rotate(3+Double(i%3)*0.25,i==0 ? -1:0.6+Double(i/3)*0.1)
                return .init(id:i==0 ? "VNHLKWRI":"p\(i)",x:p.0,y:p.1,confidence:0.95)
            }])
        }
        // New checkpoints must reproduce the very next decision, including
        // duplicate/gap handling, pending confirmation and clock estimates.
        // A snapshot is round-tripped before every observation, not only after
        // a stable active track has already formed.
        let encoder=JSONEncoder();encoder.outputFormatting=[.sortedKeys]
        func restored(_ tracker:HandOutlineTracker)throws->HandOutlineTracker {
            HandOutlineTracker(checkpoint:try JSONDecoder().decode(HandOutlineTracker.Checkpoint.self,
                from:encoder.encode(tracker.checkpoint)))
        }
        for edge in 0..<4 {
            var original=HandOutlineTracker(),copy=HandOutlineTracker()
            let sequence:[(Double,Double?,Bool,String)]=[
                (0,nil,false,"checkpoint"),(0.1,nil,false,"checkpoint"),(0.2,nil,false,"checkpoint"),
                (0.3,nil,false,"checkpoint"),(0.4,nil,false,"checkpoint"),(0.8,nil,false,"checkpoint"),
                (0.9,4,true,"checkpoint"),(1,2,true,"checkpoint"),(1.1,0.5,false,"checkpoint"),
                (1.2,-0.5,false,"checkpoint"),(1.2,-0.5,false,"checkpoint"),
                (1.3,nil,false,"checkpoint"),(1.4,nil,false,"checkpoint"),
                (1.5,4,true,"checkpoint"),(1.6,nil,false,"new-source"),
                (1.7,nil,false,"new-source"),(1.8,nil,false,"new-source"),
                (1.9,4,true,"new-source"),(3,nil,false,"new-source")]
            for (time,depth,hasPose,source) in sequence {
                copy=try restored(copy)
                let view=frame(depth,edge:edge),joints=hasPose ? pose(edge:edge):clear
                let expected=original.observe(view,pose:joints,at:time,source:source)
                let actual=copy.observe(view,pose:joints,at:time,source:source)
                check(try encoder.encode(expected)==encoder.encode(actual),
                    "Checkpoint changed next hand result at edge\(edge), time\(time)")
            }
            check(try encoder.encode(original.checkpoint)==encoder.encode(copy.checkpoint),
                "Checkpoint lost background reference or temporal state")
        }
        let oldCheckpoint=try JSONDecoder().decode(HandOutlineTracker.Checkpoint.self,
            from:Data(#"{"active":false,"edge":0,"center":[0,0]}"#.utf8))
        check(oldCheckpoint.temporal==nil,"Historical spatial checkpoint invented temporal history")
        var oldTracker=HandOutlineTracker(checkpoint:oldCheckpoint)
        check(oldTracker.observe(frame(nil),pose:clear,at:10,source:"legacy").obstructed==nil,
            "Historical checkpoint bypassed clear-reference initialization")
        for edge in 0..<4 {
            var tracker=HandOutlineTracker()
            for t in [0.0,0.1,0.2] {_=tracker.observe(frame(nil,edge:edge),pose:clear,at:t,source:"test")}
            for (t,d) in [(0.3,4.0),(0.4,2.0)] {
                check(tracker.observe(frame(d,edge:edge),pose:pose(edge:edge),at:t,source:"test").obstructed==true,"Visible hand was not tracked")
            }
            let lost=tracker.observe(frame(0.5,edge:edge),pose:clear,at:0.5,source:"test")
            check(lost.obstructed==true && lost.poseLost,"Pose loss falsely cleared visible fingers")
            let pending=tracker.observe(frame(-0.5,edge:edge),pose:clear,at:0.6,source:"test")
            check(pending.obstructed==true && pending.estimate==nil,"First clear view bypassed confirmation")
            let done=tracker.observe(frame(nil,edge:edge),pose:clear,at:0.7,source:"test")
            check(done.obstructed==false && done.estimate != nil,"Visual exit was not verified")
            check(done.estimate!.method == .handMotion && abs(done.estimate!.time-0.55)<0.02,"Outline motion did not interpolate crossing")
            check(done.estimate!.observedUpper==0.6 && done.estimate!.estimatedError!>0,"Confirmation delay replaced original press or erased error")
            check(tracker.observe(frame(nil,edge:edge),pose:clear,at:0.8,source:"test").estimate==nil,"One withdrawal emitted two presses")
        }
        // Resting hands outside the board remain visible throughout a move.
        // Their order in the pose result must not select the wrong hand, and
        // their presence must not bypass visual fingertip/exit confirmation.
        for edge in 0..<4 {for reversed in [false,true] {
            let playing=pose(edge:edge).hands[0]
            let resting=playing.map{HandMotionPose.Point(id:$0.id,x:-5,y:$0.y,confidence:$0.confidence)}
            let outside=HandMotionPose(hands:[resting,resting])
            let entering=HandMotionPose(hands:reversed ? [resting,playing]:[playing,resting])
            var tracker=HandOutlineTracker()
            for t in [0.0,0.1,0.2] {_=tracker.observe(frame(nil,edge:edge),pose:outside,at:t,source:"resting")}
            for (t,d) in [(0.3,4.0),(0.4,2.0)] {
                let result=tracker.observe(frame(d,edge:edge),pose:entering,at:t,source:"resting")
                check(result.obstructed==true && result.edge==edge,"Resting hand selected the wrong tracking edge")
            }
            check(tracker.observe(frame(0.5,edge:edge),pose:outside,at:0.5,source:"resting").obstructed==true,"Outside poses erased visible fingertips")
            let first=tracker.observe(frame(-0.5,edge:edge),pose:outside,at:0.6,source:"resting")
            check(first.obstructed==true && first.estimate==nil,"Outside hands bypassed visual confirmation")
            let exit=tracker.observe(frame(nil,edge:edge),pose:outside,at:0.7,source:"resting")
            check(exit.obstructed==false && exit.estimate?.observedUpper==0.6,"Resting hands prevented visual clearance or retimed the exit")
            check(abs((exit.estimate?.time ?? 0)-0.55)<0.02,"Resting hands changed the original motion estimate")
            check(tracker.observe(frame(nil,edge:edge),pose:outside,at:0.8,source:"resting").estimate==nil,"Resting hands duplicated a clock boundary")
            var multiple=HandOutlineTracker()
            for t in [0.0,0.1,0.2] {_=multiple.observe(frame(nil,edge:edge),pose:outside,at:t,source:"two")}
            let both=HandMotionPose(hands:[playing,playing])
            let blocked=multiple.observe(frame(4,edge:edge),pose:both,at:0.3,source:"two")
            check(blocked.obstructed==true && blocked.estimate==nil,"Two hands over the board were cleared")
            let unknown=HandMotionPose(hands:outside.hands,reliable:false)
            for t in [0.4,0.5] {
                check(multiple.observe(frame(nil,edge:edge),pose:unknown,at:t,source:"two").obstructed==true,"Unreliable poses proved clearance")
            }
        }}
        for edge in 0..<4 {
            let nearRim=HandMotionPose(hands:pose(edge:edge).hands.map{$0.map {p in
                .init(id:p.id,x:edge==1 ? 8.4:edge==3 ? -0.4:p.x,
                      y:edge==0 ? -0.4:edge==2 ? 8.4:p.y,confidence:p.confidence)
            }})
            var tracker=HandOutlineTracker()
            for t in [0.0,0.1,0.2] {_=tracker.observe(frame(nil,edge:edge),pose:clear,at:t,source:"rim-rest")}
            _=tracker.observe(frame(4,edge:edge),pose:pose(edge:edge),at:0.3,source:"rim-rest")
            for t in [0.4,0.5,0.6] {
                check(tracker.observe(frame(0.20,edge:edge),pose:nearRim,at:t,source:"rim-rest").obstructed==true,"Unchanged-rim check hid a remaining fingertip")
            }
            let first=tracker.observe(frame(0.05,edge:edge),pose:nearRim,at:0.7,source:"rim-rest")
            check(first.obstructed==true && first.estimate==nil,"Resting rim hand skipped visual confirmation")
            let done=tracker.observe(frame(0.05,edge:edge),pose:nearRim,at:0.8,source:"rim-rest")
            check(done.obstructed==false && done.estimate?.observedUpper==0.7,"Hand outside the stone guard kept an unchanged board blocked")
        }
        var tracker=HandOutlineTracker()
        for t in [0.0,0.1,0.2] {_=tracker.observe(frame(nil),pose:clear,at:t,source:"test")}
        _=tracker.observe(frame(4),pose:pose(edge:0),at:0.3,source:"test")
        let gap=tracker.observe(frame(nil),pose:clear,at:2,source:"test")
        check(gap.estimate==nil && gap.obstructed==nil,"Camera gap fabricated an exit")
        for t in [2.1,2.2] {_=tracker.observe(frame(nil),pose:clear,at:t,source:"test")}
        _=tracker.observe(frame(4),pose:pose(edge:0),at:2.3,source:"test")
        let mixed=tracker.observe(frame(nil),pose:clear,at:2.4,source:"different")
        check(mixed.estimate==nil && mixed.obstructed==nil,"Timestamp source change preserved stale motion")
        var timing=HandOutlineTiming()
        timing.observe(depth:1,at:1);timing.observe(depth:1,at:1.2)
        check(timing.estimate(firstClear:1.4,source:"test")?.method == .handBracket,"Stationary hand invented a speed")
        check(abs(timing.estimate(firstClear:1.4,source:"test")!.time-1.3)<1e-6,"Fallback clock press should use the interval midpoint")
        let dark=HandOutlineFrame(width:n,cells:size,pixels:Array(repeating:.invalid,count:n*n))
        check(tracker.observe(dark,pose:clear,at:2.5,source:"different").obstructed==nil,"Darkness was accepted as visible clearance")
        // A warm lighting change preserves board texture. Real fingertips in
        // that same region must still obstruct it after pose recognition drops.
        func textured(_ depth:Double?,shadow:Bool,edge:Int)->HandOutlineFrame {
            var pixels=[HandOutlineFrame.Pixel]()
            for row in 0..<n {for col in 0..<n {
                let x=Double(col)/10-2,y=Double(row)/10-2
                let d=[y+0.75,8.75-x,8.75-y,x+0.75][edge],lateral=edge%2==0 ? x:y
                let light=Float(0.6+0.12*sin(x*5)+0.12*cos(y*6))
                let region=(2...5).contains(lateral) && d<=4
                if region,let depth,d<=depth {
                    pixels.append(.init(red:0.12,green:-0.02,light:0.55))
                } else if shadow && region {
                    pixels.append(.init(red:0.12,green:-0.02,light:light*0.9+0.02))
                } else {pixels.append(.init(red:0.10,green:0.02,light:light))}
            }}
            return .init(width:n,cells:size,pixels:pixels)
        }
        for edge in 0..<4 {
            var tracker=HandOutlineTracker()
            for t in [0.0,0.1,0.2] {_=tracker.observe(textured(nil,shadow:false,edge:edge),pose:clear,at:t,source:"test")}
            for t in [0.3,0.4] {
                check(tracker.observe(textured(4,shadow:false,edge:edge),pose:pose(edge:edge),at:t,source:"test").obstructed==true,"Texture filter removed a visible hand")
            }
            let fingers=tracker.observe(textured(0.5,shadow:true,edge:edge),pose:clear,at:0.5,source:"test")
            check(fingers.obstructed==true && fingers.estimate==nil,"Lighting change hid remaining fingers")
            let first=tracker.observe(textured(nil,shadow:true,edge:edge),pose:clear,at:0.6,source:"test")
            check(first.obstructed==true && first.estimate==nil,"Texture filter bypassed two-frame clearance")
            let done=tracker.observe(textured(nil,shadow:true,edge:edge),pose:clear,at:0.7,source:"test")
            check(done.obstructed==false && done.estimate?.observedUpper==0.6,"Lighting change prolonged a completed withdrawal")
        }
        let disk=HandOutlineFrame.WhiteStone(x:3.5,y:0,radiusX:0.44,radiusY:0.47)
        // Shadow plus a newly placed interior stone must not keep a withdrawn
        // hand latched. The entry strip still exposes the original texture.
        for edge in 0..<4 {
            func crowded(_ finger:Bool)->HandOutlineFrame {
                let base=textured(finger ? 0.3:nil,shadow:true,edge:edge)
                var pixels=base.pixels
                for i in pixels.indices {
                    let p=base.grid(i),d=[p.1+0.75,8.75-p.0,8.75-p.1,p.0+0.75][edge]
                    let side=edge%2==0 ? p.0:p.1
                    if hypot(side-3.5,d-2.0)<0.45 {pixels[i] = .init(red:0.12,green:-0.02,light:0.9)}
                }
                return .init(width:n,cells:size,pixels:pixels)
            }
            var t=HandOutlineTracker()
            for time in [0.0,0.1,0.2] {_=t.observe(textured(nil,shadow:false,edge:edge),pose:clear,at:time,source:"crowded")}
            _=t.observe(textured(4,shadow:false,edge:edge),pose:pose(edge:edge),at:0.3,source:"crowded")
            // Checkpoint round trip preserves a frozen track for reproduction.
            t=HandOutlineTracker(checkpoint:try JSONDecoder().decode(HandOutlineTracker.Checkpoint.self,from:JSONEncoder().encode(t.checkpoint)))
            for time in [0.4,0.5] {check(t.observe(crowded(true),pose:clear,at:time,source:"crowded").obstructed==true,"Rim texture proof hid an actual fingertip")}
            check(t.observe(crowded(false),pose:clear,at:0.6,source:"crowded").obstructed==true,"Rim proof bypassed two-frame clearance")
            check(t.observe(crowded(false),pose:clear,at:0.7,source:"crowded").obstructed==false,"Interior stone prevented verified rim clearance")
        }
        var covered=frame(0.5);covered.whiteStones=[disk]
        check(covered.verifiedWhiteStones.isEmpty,"A visible fingertip inherited a stone's clearance mask")
        var wood=frame(nil);wood.whiteStones=[disk]
        check(wood.verifiedWhiteStones.isEmpty,"A shape hint alone masked bare wood")
        var visible=covered.pixels
        for i in visible.indices {let p=covered.grid(i)
            if pow((p.0-disk.x)/disk.radiusX,2)+pow((p.1-disk.y)/disk.radiusY,2)<1 {visible[i] = .init(red:0,green:0,light:0.95)}
        }
        let beside=HandOutlineFrame(width:n,cells:size,pixels:visible,whiteStones:[disk])
        check(beside.verifiedWhiteStones.count==1,"A clear white core was not verified")
        var adjacent=HandOutlineTracker()
        for t in [0.0,0.1,0.2] {_=adjacent.observe(frame(nil),pose:clear,at:t,source:"stone")}
        _=adjacent.observe(frame(4),pose:pose(edge:0),at:0.3,source:"stone")
        for t in [0.4,0.5,0.6] {
            check(adjacent.observe(beside,pose:clear,at:t,source:"stone").obstructed==true,"Stone mask erased adjacent fingers after pose loss")
        }
        var narrow=frame(nil).pixels
        for i in narrow.indices {let p=covered.grid(i)
            if pow((p.0-disk.x)/disk.radiusX,2)+pow((p.1-disk.y)/disk.radiusY,2)<1 {narrow[i] = .init(red:0,green:0,light:0.95)}
            if (3.3...3.7).contains(p.0),p.1 <= -0.45 {narrow[i] = .init(red:0.12,green:-0.02,light:0.55)}
        }
        let rimFinger=HandOutlineFrame(width:n,cells:size,pixels:narrow,whiteStones:[disk])
        check(rimFinger.verifiedWhiteStones.count==1,"Rim-finger fixture must retain its visible white core")
        var rim=HandOutlineTracker()
        for t in [0.0,0.1,0.2] {_=rim.observe(frame(nil),pose:clear,at:t,source:"rim")}
        _=rim.observe(frame(4),pose:pose(edge:0),at:0.3,source:"rim")
        for t in [0.4,0.5,0.6] {
            check(rim.observe(rimFinger,pose:clear,at:t,source:"rim").obstructed==true,"White-stone fringe hid a narrow fingertip at the rim")
        }
        for light:Float in [0.75,0.85,0.95] {for red:Float in [0,0.04,0.08] {
            var pale=narrow
            for i in pale.indices where pale[i].red==0.12 && pale[i].green == -0.02 {pale[i] = .init(red:red,green:0,light:light)}
            let paleFrame=HandOutlineFrame(width:n,cells:size,pixels:pale,whiteStones:[disk])
            var t=HandOutlineTracker(checkpoint:.init(background:frame(nil),active:true,edge:0,center:[3.5,0],direction:nil,appearance:nil))
            for time in [0.0,0.2,0.4] {check(t.observe(paleFrame,pose:clear,at:time,source:"pale").obstructed==true,"Pale/neutral fingertip erased by white-stone mask")}
        }}
        // A solid bowl outside the guard can join an interior stone through a
        // one-pixel shadow/noise bridge. Neither object is a hand crossing the
        // boundary. Exercise each edge independently of learned skin color.
        for edge in 0..<4 {
            let background=frame(nil)
            var pixels=background.pixels
            for i in pixels.indices {
                let p=background.grid(i),d=[p.1+0.75,8.75-p.0,8.75-p.1,p.0+0.75][edge]
                let lateral=edge%2==0 ? p.0:p.1
                let bowl=(-1.2 ... -0.15).contains(d) && (2.5...4.5).contains(lateral)
                let bridge=abs(lateral-3.5)<0.01 && (-0.3...3).contains(d)
                let stone=hypot(lateral-3.5,d-2.5)<0.4
                if bowl || bridge || stone {pixels[i] = .init(red:0.18,green:-0.02,light:0.45)}
            }
            let changed=HandOutlineFrame(width:n,cells:size,pixels:pixels)
            var t=HandOutlineTracker(checkpoint:.init(background:background,active:true,edge:edge,
                center:edge%2==0 ? [3.5,edge==0 ? 0:8]:[edge==1 ? 8:0,3.5],direction:nil,appearance:nil))
            check(t.observe(changed,pose:clear,at:0,source:"clutter").obstructed==true,"Clutter skipped confirmation")
            let exit=t.observe(changed,pose:clear,at:0.2,source:"clutter")
            check(exit.obstructed==false && exit.estimate==nil,"Off-board solid pixels lent evidence to a thin bridge/isolated stone")
            // Darkness invalidates chroma, not luminance. A hand over black
            // stones and a dark sleeve over wood must both remain visible.
            for coveringBlack in [false,true] {
                let darkPixel=HandOutlineFrame.Pixel(red:0,green:0,light:0.03)
                let base=coveringBlack ? HandOutlineFrame(width:n,cells:size,pixels:Array(repeating:darkPixel,count:n*n)):background
                var hand=base.pixels
                for i in hand.indices {
                    let p=base.grid(i),d=[p.1+0.75,8.75-p.0,8.75-p.1,p.0+0.75][edge]
                    let lateral=edge%2==0 ? p.0:p.1
                    if d<2 && (2...5).contains(lateral) {hand[i]=coveringBlack ? .init(red:0.12,green:-0.02,light:0.55):darkPixel}
                }
                let visible=HandOutlineFrame(width:n,cells:size,pixels:hand)
                var darkTracker=HandOutlineTracker(checkpoint:.init(background:base,active:true,edge:edge,
                    center:edge%2==0 ? [3.5,edge==0 ? 0:8]:[edge==1 ? 8:0,3.5],direction:nil,appearance:nil))
                for time in [0.0,0.2,0.4] {
                    let result=darkTracker.observe(visible,pose:clear,at:time,source:"dark")
                    check(result.obstructed==true && result.estimate==nil,"Near-black pixels hid a visible obstruction")
                }
            }
        }
        func rimGrain(shadow:Bool,finger:Bool)->HandOutlineFrame {
            var pixels=[HandOutlineFrame.Pixel]()
            for i in 0..<n*n {let p=covered.grid(i),light=Float(0.6+0.015*sin(p.0*5)+0.015*cos(p.1*6))
                if finger,(3.3...3.7).contains(p.0),p.1 <= -0.45 {pixels.append(.init(red:0.12,green:-0.02,light:0.45))}
                else if shadow,(2...5).contains(p.0),p.1 <= -0.35 {pixels.append(.init(red:0.12,green:-0.02,light:light*0.9+0.02))}
                else {pixels.append(.init(red:0.10,green:0.02,light:light))}
            }
            return .init(width:n,cells:size,pixels:pixels)
        }
        var grain=HandOutlineTracker()
        for t in [0.0,0.1,0.2] {_=grain.observe(rimGrain(shadow:false,finger:false),pose:clear,at:t,source:"grain")}
        _=grain.observe(frame(4),pose:pose(edge:0),at:0.3,source:"grain")
        for t in [0.4,0.5,0.6] {
            check(grain.observe(rimGrain(shadow:true,finger:true),pose:clear,at:t,source:"grain").obstructed==true,"Spatial averaging hid a small finger in low-contrast rim grain")
        }
        _=grain.observe(rimGrain(shadow:true,finger:false),pose:clear,at:0.7,source:"grain")
        check(grain.observe(rimGrain(shadow:true,finger:false),pose:clear,at:0.8,source:"grain").obstructed==false,"Preserved low-contrast rim grain remained a hand")
        func cornerPatch(outside:Bool)->HandOutlineFrame {
            var pixels=frame(nil).pixels
            for i in pixels.indices {let p=covered.grid(i)
                if p.0 >= (outside ? 9:6),p.1<=3 {pixels[i] = .init(red:0.12,green:-0.02,light:0.55)}
            }
            return .init(width:n,cells:size,pixels:pixels)
        }
        let cornerPose=HandMotionPose(hands:pose(edge:0).hands.map{$0.map{.init(id:$0.id,x:$0.x+4,y:$0.y,confidence:$0.confidence)}})
        var corner=HandOutlineTracker()
        for t in [0.0,0.1,0.2] {_=corner.observe(frame(nil),pose:clear,at:t,source:"corner")}
        check(corner.observe(cornerPatch(outside:false),pose:cornerPose,at:0.3,source:"corner").obstructed==true,"Actual corner hand was not blocked")
        _=corner.observe(cornerPatch(outside:true),pose:clear,at:0.4,source:"corner")
        check(corner.observe(cornerPatch(outside:true),pose:clear,at:0.5,source:"corner").obstructed==false,"A patch beyond the corner counted as over the board")
        // A clear-pose/outline disagreement is detectable, but a real stationary
        // fingertip can cause exactly that disagreement. Never clear on time.
        var delayed=HandOutlineTracker()
        for t in [0.0,0.1,0.2] {_=delayed.observe(frame(nil),pose:clear,at:t,source:"delay")}
        _=delayed.observe(frame(4),pose:pose(edge:0),at:0.3,source:"delay")
        let legacy=try JSONDecoder().decode(HandOutlineTracker.Result.self,from:Data(#"{"obstructed":true,"reason":"legacy"}"#.utf8))
        check(legacy.obstructed==true && !legacy.clearanceDelayed,"Older hand diagnostics no longer decode")
        var saved:HandOutlineTracker.StallEvidence?
        for step in 0...35 {
            let t=0.4+Double(step)*0.2
            let result=delayed.observe(frame(0.5),pose:clear,at:t,source:"delay")
            check(result.obstructed==true && result.estimate==nil,"Delay watchdog cleared a real missed fingertip or fabricated timing")
            check(result.clearanceDelayed == (step>=25),"Disagreement warning did not follow consecutive fresh evidence")
            if let evidence=delayed.stallEvidence {
                check(saved==nil,"Persistent hold wrote another full snapshot")
                saved=evidence
            }
        }
        check(saved != nil && saved!.disagreementSeconds>=5,"Long disagreement did not retain diagnostic state")
        let evidence=try JSONDecoder().decode(HandOutlineTracker.StallEvidence.self,from:JSONEncoder().encode(saved!))
        var replay=HandOutlineTracker(checkpoint:evidence.checkpoint)
        let replayed=replay.observe(evidence.frame,pose:evidence.pose,at:evidence.time,source:evidence.source)
        check(try encoder.encode(replayed)==encoder.encode(evidence.result),
            "Saved stall state changed obstruction, warning onset or timing")
        check(replay.stallEvidence?.disagreementSeconds==evidence.disagreementSeconds,
            "Saved stall state lost the original disagreement duration")
        replay=try restored(replay)
        let afterReplay=replay.observe(evidence.frame,pose:evidence.pose,at:evidence.time+0.2,source:evidence.source)
        check(afterReplay.clearanceDelayed && replay.stallEvidence==nil,
            "Restored reported stall duplicated evidence or cleared its warning")
        let duplicate=delayed.observe(frame(0.5),pose:clear,at:7.4,source:"delay")
        check(duplicate.obstructed==true && delayed.stallEvidence==nil,"Duplicate frame emitted another snapshot")
        _=delayed.observe(frame(nil),pose:clear,at:7.6,source:"delay")
        let recovered=delayed.observe(frame(nil),pose:clear,at:7.8,source:"delay")
        check(recovered.obstructed==false && !recovered.clearanceDelayed,"Verified visual exit retained the delayed warning")
        _=delayed.observe(frame(4),pose:pose(edge:0),at:8,source:"delay")
        let newHand=delayed.observe(frame(0.5),pose:clear,at:8.2,source:"delay")
        check(newHand.obstructed==true && !newHand.clearanceDelayed,"New hand inherited the previous stall timer")
        let newGap=delayed.observe(frame(nil),pose:clear,at:10,source:"delay")
        check(newGap.obstructed==nil && !newGap.clearanceDelayed && delayed.stallEvidence==nil,"Gap fabricated stall recovery or retained disagreement")
        // C07. Two removed dark stones can project through the physical
        // perimeter in the frozen view. Simulate all four orientations.
        for edge in 0..<4 {
            let boundary=HandBoardBoundary(size:9,vertices:[.init(x:-0.65,y:-0.65),.init(x:8.65,y:-0.65),
                .init(x:8.65,y:8.65),.init(x:-0.65,y:8.65)])!
            func local(_ x:Int,_ y:Int)->(Int,Int) {
                switch edge {
                case 0:return (x-40,y)
                case 1:return (y-40,80-x)
                case 2:return (x-40,80-y)
                default:return (y-40,x)
                }
            }
            func view(_ kind:String)->HandOutlineFrame {
                var pixels=[HandOutlineFrame.Pixel]()
                for row in 0..<n {for col in 0..<n {
                    let (u,v)=local(col-20,row-20)
                    var l=166+((u+50)%3)*2+((v+30)%3)*2
                    if v<0 {l+=v*3}
                    if v==0 || v==10 {l-=25}
                    if u==0 && v>0 {l-=12}
                    let body = (-10...12).contains(v) && abs(u)<=((0...2).contains(v) ? 2:4)
                    if kind=="old" && body {l=45}
                    if kind=="rail" && v==0 {l=165}
                    if kind=="rim" && (-5 ... -2).contains(v) && (0...1).contains(u) {l=161}
                    if kind=="tip" && v<=0 && abs(u)<=2 {l=160}
                    // A 25/255 drop on the projected Black stone falls
                    // just below the ordinary absolute change threshold.
                    if kind=="sleeve" && v<4 && abs(u)<=4 {l=20}
                    if kind=="fabric" && v<4 && abs(u)<=4 {l=25}
                    if kind=="blend" && v < -2 && abs(u)<=1 {l=33}
                    if kind.hasPrefix("shadow") && (-13...5).contains(v) && abs(u)<=6 {l-=32}
                    if kind=="shadow-and-sleeve" && v<4 && (17...24).contains(u) {l=30}
                    if kind=="shadow-with-covered-surface" && (17...24).contains(u) && (12...18).contains(v) {l=30}
                    if kind=="shadow-and-shifted-edge" && abs(u)<=6 {
                        if v==0 {l+=25}
                        if v == -2 {l-=25}
                    }
                    if kind=="shadow-and-loss" && u==0 && v == -4 {pixels.append(.invalid);continue}
                    if kind=="beside" && body {l=45}
                    if kind=="beside" && v < -7 && abs(u)<=1 {l=33}
                    if kind=="other" && v<4 && (17...24).contains(u) {l=40}
                    if kind=="shift" {l+=10}
                    if kind=="missing" && u==0 && v == -4 {pixels.append(.invalid);continue}
                    let red:Float=(kind=="color" && v<0 && abs(u)<=2) || kind=="shadow-and-color-shift" ? 0.1:0.02
                    pixels.append(.init(red:red,green:0.01,light:Float(l)/255))
                }}
                return .init(width:n,cells:size,pixels:pixels,boundary:boundary)
            }
            let wood=view("wood"),prior=view("old")
            var direct=HandOutlineTracker()
            for i in 0...3 {_=direct.observe(wood,pose:clear,at:Double(i)*0.1,source:"cameraPresentation")}
            check(direct.assessStoneMasks(wood) == .unnecessary,"Unchanged clear rim requested stone fits")
            check(direct.assessStoneMasks(view("sleeve")) == .required,"Sleeve crossing bypassed stone fits")
            let shadowedRim=view("shadow")
            func recheck(_ candidate:HandMotionPose?=clear,time:Double=0.4,
                         withinBudget:@escaping (Double)->Bool={_ in true})->HandOutlineTracker.TextureRecheck {
                .init(capturedAt:time,pose:{candidate},withinBudget:withinBudget)
            }
            check(direct.assessStoneMasks(shadowedRim) == .required,"Fixture failed to nominate a crossing without recheck")
            check(direct.assessStoneMasks(shadowedRim,recheck:recheck()) == .verifiedTexture,
                  "Same-frame texture could not resolve a shadow at side \(edge)")
            check(direct.assessStoneMasks(view("sleeve"),recheck:recheck()) == .required,
                  "Missing pose joints hid an actual obstruction")
            for kind in ["shadow-and-sleeve","shadow-with-covered-surface","shadow-and-loss",
                         "shadow-and-shifted-edge","shadow-and-color-shift"] {
                check(direct.assessStoneMasks(view(kind),recheck:recheck()) == .required,
                      "The explained shadow hid \(kind) at side \(edge)")
            }
            for candidate in [nil,HandMotionPose(hands:[],reliable:false),pose(edge:edge)] {
                check(direct.assessStoneMasks(shadowedRim,recheck:recheck(candidate)) == .required,
                      "Board texture overruled unavailable or positive pose evidence")
            }
            check(direct.assessStoneMasks(shadowedRim,recheck:recheck(time:0.3)) == .required,
                  "Duplicate exposure could replace hand safety evidence")
            var requestedPose=false
            let expired=HandOutlineTracker.TextureRecheck(capturedAt:0.4,pose:{requestedPose=true;return clear},withinBudget:{_ in false})
            check(direct.assessStoneMasks(shadowedRim,recheck:expired) == .required && !requestedPose,
                  "Expired prior clearance still started a recheck")
            var checkedBudget=0
            check(direct.assessStoneMasks(shadowedRim,recheck:recheck(withinBudget:{previous in
                checkedBudget+=1
                return abs(previous-0.3)<1e-9 && checkedBudget<4
            })) == .required && checkedBudget==4,"Recheck ignored the previous clearance deadline")
            // Camera chroma can disappear at a dark stone even though the
            // actual camera patch and its luminance are still available.
            var advanced=recheck()
            advanced.detail={_ in true}
            var a=wood.pixels,b=shadowedRim.pixels
            let idx=wood.index(x:3,y:3)!
            a[idx].light=0.045;b[idx] = .invalid
            let bg=HandOutlineFrame(width:n,cells:size,pixels:a,boundary:boundary)
            var history=HandOutlineTracker()
            for i in 0...3 {_=history.observe(bg,pose:clear,at:Double(i)*0.1,source:"cameraPresentation")}
            var dark=HandOutlineFrame(width:n,cells:size,pixels:b,boundary:boundary)
            check(history.assessStoneMasks(dark,recheck:advanced) == .required,"Absent patch")
            dark.darkLight=[idx:0.039]
            check(history.assessStoneMasks(dark,recheck:advanced) == .verifiedTexture,"Stable measured dark patch")
            check(history.assessStoneMasks(dark,recheck:recheck()) == .required,"Legacy comparison unchanged")
            dark.darkLight=[idx:0.001]
            check(history.assessStoneMasks(dark,recheck:advanced) == .required,"Darkening is not a chroma dropout")
            for name in ["sleeve","shadow-and-loss","shadow-and-sleeve","shadow-with-covered-surface"] {
                check(direct.assessStoneMasks(view(name),recheck:advanced) == .required,"Missing data or occlusion: "+name)
            }
            // A drop in chroma on a measured black edge is local. None
            // of its neighbors may supply clearance for missing pixels.
            func edgeCase(_ kind:String,reverse:Bool=false,proof:Bool?=nil)->HandOutlineTracker.StoneMaskAssessment {
                var x=wood.pixels,y=shadowedRim.pixels
                for dy in -2...2 {for dx in -2...2 {
                    let j=idx+dy*n+dx
                    let z:Float=dx<=0 || kind=="flat" ? 0.085:0.44
                    x[j].light=z;y[j].light=z
                }}
                var lights=[idx:Float(0.039)]
                y[idx] = .invalid
                if kind=="neighbor" || kind=="broad" {
                    x[idx].light=13/255;lights[idx]=3/255
                    y[idx+2].light-=kind=="neighbor" ? 0.11:0.15
                }
                if kind=="loss" {lights=[:]}
                if kind=="black" {lights[idx]=0}
                if kind=="bright" {x[idx].light=0.22}
                if kind=="cover" {for dx in 1...2 {y[idx+dx].light=0.085}}
                if kind=="change" {for dx in 1...2 {for dy in -2...2 {y[idx+dx+dy*n].light-=0.09}}}
                if kind=="clip" {y[idx-2] = .invalid}
                let original=HandOutlineFrame(width:n,cells:size,pixels:reverse ? y:x,boundary:boundary,darkLight:reverse ? lights:nil)
                let next=HandOutlineFrame(width:n,cells:size,pixels:reverse ? x:y,boundary:boundary,darkLight:reverse ? nil:lights)
                var tracker=HandOutlineTracker()
                for k in 0...3 {_=tracker.observe(original,pose:clear,at:Double(k)*0.1,source:"cameraPresentation")}
                var review=advanced
                if let proof {
                    review.darkDetail={indices in
                        indices.count==25 && Set(indices).count==25 && indices[12]==idx && proof
                    }
                }
                return tracker.assessStoneMasks(next,recheck:review)
            }
            for rev in [false,true] {
                check(edgeCase("neighbor",reverse:rev,proof:true) == .verifiedTexture,"Stable edge with independent proof")
                check(edgeCase("neighbor",reverse:rev,proof:false) == .required,"Contradictory raw edge")
                check(edgeCase("neighbor",reverse:rev) == .required,"Missing raw edge")
                check(edgeCase("broad",reverse:rev,proof:true) == .required,"Large neighboring change")
                check(edgeCase("clear",reverse:rev) == .verifiedTexture,"Measured dark edge rejected")
                for k in ["loss","black","bright","cover","change","clip","flat"] {
                    check(edgeCase(k,reverse:rev,proof:true) == .required,"Raw proof cannot clear loss: "+k)
                    check(edgeCase(k,reverse:rev) == .required,"Unproven dark edge passed: "+k)
                }
            }
            var shadowObservation=direct
            let reviewed=shadowObservation.observe(shadowedRim,pose:clear,at:0.4,source:"cameraPresentation")
            check(reviewed.obstructed==false && reviewed.estimate==nil,"Recheck fabricated withdrawal timing")
            _=direct.observe(view("sleeve"),pose:pose(edge:edge),at:0.5,source:"cameraPresentation")
            check(direct.assessStoneMasks(wood) == .required,"Active hand bypassed withdrawal checks")
            check(direct.assessStoneMasks(shadowedRim,recheck:recheck(time:0.6)) == .required,
                  "Texture check cleared an active withdrawal")
            func reference()->HandOutlineTracker.EmptyReference {
                .init(id:UUID()) {x,y in wood.index(x:x,y:y).map {wood.pixels[$0]}}
            }
            let ref=reference()
            var t=HandOutlineTracker(checkpoint:.init(background:prior,active:true,edge:edge,center:[4,4],
                direction:[1,0,0],appearance:nil))
            for time in [1.0,1.1,1.2] {
                let held=t.observe(wood,pose:clear,at:time,source:"cameraPresentation")
                check(held.obstructed==true && held.reason.hasPrefix("Changed board edge"),"No independent reference")
            }
            var first=t
            let pending=first.observe(wood,pose:clear,at:1.3,source:"cameraPresentation",emptyReference:ref)
            check(pending.obstructed==true && pending.reason.hasPrefix("Confirming exposed"),"First removal view")
            var next=try restored(first)
            check(next.observe(wood,pose:clear,at:1.3,source:"cameraPresentation",emptyReference:ref).obstructed==true,
                  "Duplicate confirmed removal")
            let done=next.observe(wood,pose:clear,at:1.4,source:"cameraPresentation",emptyReference:ref)
            check(done.obstructed==false && done.estimate?.observedUpper==1.3,"Exit or press lost")
            // A dark object outside an unchanged stone must not borrow
            // the stone to create a crossing. A narrow blended sleeve must.
            var outside=t
            let beside=view("beside")
            _=outside.observe(beside,pose:clear,at:1.3,source:"cameraPresentation",emptyReference:ref)
            check(outside.observe(beside,pose:clear,at:1.4,source:"cameraPresentation",emptyReference:ref).obstructed==false,
                  "Off-board object borrowed an unchanged stone")
            for kind in ["rim","rail","missing","tip","color","other","sleeve","fabric","blend","pose","unreliable","reference","shift","gap","source"] {
                var trial=first
                let second=trial.observe(view(kind),pose:kind=="pose" ? pose(edge:edge):
                    (kind=="unreliable" ? HandMotionPose(hands:[],reliable:false):clear),
                    at:kind=="gap" ? 2.1:1.4,source:kind=="source" ? "callback":"cameraPresentation",
                    emptyReference:kind=="reference" ? reference():ref)
                check(second.obstructed != false && second.estimate==nil,"Unexpected removal clearance \(edge) \(kind)")
            }
            for kind in ["rim","rail","missing","tip","color","other","sleeve","fabric","blend"] {
                var trial=t
                let stuck=view(kind)
                for time in [1.3,1.4,1.5] {
                    let held=trial.observe(stuck,pose:clear,at:time,source:"cameraPresentation",emptyReference:ref)
                    check(held.obstructed==true && held.estimate==nil,"Stillness bypassed \(kind)")
                }
            }
            // C08. The only exterior support at depth -0.15 has
            // one missing corner. A single-pixel thread cannot substitute.
            func diagonal(_ thread:Bool)->HandOutlineFrame {
                var p=wood.pixels
                for i in p.indices {
                    let (u,v)=local(i%n-20,i/n-20)
                    if (abs(u)<=3 && (-8...3).contains(v)) ||
                        (v == -9 && (u==0 || (!thread && u==1))) {
                        p[i] = .init(red:0.12,green:-0.02,light:0.4)
                    }
                }
                return .init(width:n,cells:size,pixels:p,boundary:boundary)
            }
            var finger=HandOutlineTracker()
            for time in [0.0,0.1,0.2] {_=finger.observe(wood,pose:clear,at:time,source:"cameraPresentation")}
            var noise=finger
            check(noise.observe(diagonal(true),pose:clear,at:0.3,source:"cameraPresentation").obstructed==false,
                  "Single pixel bridge seeded an obstruction")
            for time in [0.3,0.4,0.5,0.6,0.7] {
                check(finger.observe(diagonal(false),pose:clear,at:time,source:"cameraPresentation").obstructed==true,
                      "Diagonal fingertip lost at the physical rim")
            }
            _=finger.observe(wood,pose:clear,at:0.8,source:"cameraPresentation")
            check(finger.observe(wood,pose:clear,at:0.9,source:"cameraPresentation").obstructed==false,
                  "Diagonal fingertip held after withdrawal")

            // A low-contrast crossing can be below the ordinary change
            // threshold. A matching patch confined to the table stays clear.
            func faint(_ end:Int)->HandOutlineFrame {
                var pixels=wood.pixels
                for i in pixels.indices {
                    let (u,v)=local(i%n-20,i/n-20)
                    if abs(u)<=4 && (-11...end).contains(v) {pixels[i].red+=0.021}
                }
                return .init(width:n,cells:size,pixels:pixels,boundary:boundary)
            }
            var rim=HandOutlineTracker()
            for time in [0.0,0.1,0.2] {_=rim.observe(wood,pose:clear,at:time,source:"cameraPresentation")}
            check(rim.observe(faint(-7),pose:clear,at:0.3,source:"cameraPresentation").obstructed==false,
                  "Weak off-board color seeded a crossing")
            // Low contrast by itself cannot initiate a new outline. Once
            // a real crossing seeds the track, retain the weak finger.
            var untracked=rim
            check(untracked.observe(faint(-2),pose:clear,at:0.4,source:"cameraPresentation").obstructed==false,
                  "Faint change alone started a new hand track")
            check(rim.observe(diagonal(false),pose:clear,at:0.35,source:"cameraPresentation").obstructed==true,
                  "Lost the initiating finger")
            for step in 4...13 {
                check(rim.observe(faint(-2),pose:clear,at:Double(step)/10,source:"cameraPresentation").obstructed==true,
                      "Weak fingertip blended into the reference")
            }
            _=rim.observe(wood,pose:clear,at:1.4,source:"cameraPresentation")
            check(rim.observe(wood,pose:clear,at:1.5,source:"cameraPresentation").obstructed==false,
                  "Faint crossing remained after exit")

            // C09. Registered wood brightens unevenly across printed lines.
            // An unrelated change on another edge must veto this explanation.
            func scene(_ kind:String)->HandOutlineFrame {
                var p=wood.pixels
                for i in p.indices {
                    let (u,v)=local(i%n-20,i/n-20)
                    let ink=(u%10==0 || v%10==0)
                    var level=(ink ? 80:180)+(u+40)%3+(v+40)%4
                    if kind=="old" && abs(u)<30 && v<35 {level-=u<0 ? 30:51}
                    if kind=="strip" && (13...14).contains(u) && (82...85).contains(v) {level=181}
                    if abs(u-14)<=3 && v>80 {
                        if kind=="fabric" {level=25}
                        if kind=="blank" {level=175}
                        if kind=="lost" {p[i] = .invalid;continue}
                        if kind=="skin" {p[i].red=0.14}
                    }
                    p[i].light=Float(level)/255
                }
                return .init(width:n,cells:size,pixels:p,boundary:boundary)
            }
            // A stale shadow in the frozen view distorts a printed rim
            // patch. The independent reference must verify the actual line.
            func printed(_ old:Bool,shift:Int=0)->HandOutlineFrame {
                let frame=scene(old ? "old":"bright")
                var pixels=frame.pixels
                for i in pixels.indices {
                    let (u,v)=local(i%n-20,i/n-20)
                    guard (4...24).contains(u),(-6...7).contains(v) else {continue}
                    let line=(u-shift)%5==0 ? 28:0
                    let shade=old ? (v == -2 ? 102:51):0
                    pixels[i].light=Float(180+(u+40)%3+(v+40)%4-line-shade)/255
                }
                return .init(width:n,cells:size,pixels:pixels,boundary:boundary)
            }
            let exposed=printed(false),offset=printed(false,shift:1)
            var blocked=HandOutlineTracker(checkpoint:.init(background:printed(true),active:true,edge:edge,
                center:[4,4],direction:nil,appearance:nil))
            for time in [1.0,1.1] {_=blocked.observe(exposed,pose:clear,at:time,source:"cameraPresentation")}
            let independent=HandOutlineTracker.EmptyReference(id:UUID()){x,y in exposed.index(x:x,y:y).map{exposed.pixels[$0]}}
            let displaced=HandOutlineTracker.EmptyReference(id:UUID()){x,y in offset.index(x:x,y:y).map{offset.pixels[$0]}}
            var wrong=blocked
            for time in [1.2,1.3,1.4] {
                check(wrong.observe(exposed,pose:clear,at:time,source:"cameraPresentation",emptyReference:displaced).obstructed==true,
                      "Mismatched line proved clearance")
            }
            let linePending=blocked.observe(exposed,pose:clear,at:1.2,source:"cameraPresentation",emptyReference:independent)
            check(linePending.obstructed==true && linePending.reason.hasPrefix("Confirming board texture"),"Independent line not verified")
            let exit=blocked.observe(exposed,pose:clear,at:1.3,source:"cameraPresentation",emptyReference:independent)
            check(exit.obstructed==false && exit.estimate==nil,"Registered line did not clear after confirmation")
            let bright=scene("bright")
            func comparison()->HandOutlineTracker.EmptyReference {
                .init(id:UUID()) {x,y in bright.index(x:x,y:y).map{bright.pixels[$0]}}
            }
            let binding=comparison()
            var shadow=HandOutlineTracker(checkpoint:.init(background:scene("old"),active:true,edge:edge,
                center:[4,4],direction:nil,appearance:nil))
            for time in [1.0,1.1] {
                check(shadow.observe(bright,pose:clear,at:time,source:"cameraPresentation").obstructed==true,
                      "No independent wood reference")
            }
            check(shadow.observe(bright,pose:clear,at:1.2,source:"cameraPresentation",emptyReference:binding).reason.hasPrefix("Confirming board texture"),
                  "Missing first lighting witness")
            var witnessed=try restored(shadow)
            check(witnessed.observe(bright,pose:clear,at:1.2,source:"cameraPresentation",emptyReference:binding).obstructed==true,
                  "Duplicate lighting proof")
            let ready=witnessed.observe(bright,pose:clear,at:1.3,source:"cameraPresentation",emptyReference:binding)
            check(ready.obstructed==false && ready.estimate==nil,"Lighting confirmation fabricated a hand time or held")
            for kind in ["fabric","strip","blank","lost","skin","pose","unreliable","reference","gap","source","missing"] {
                var trial=shadow
                let r=trial.observe(scene(kind),pose:kind=="pose" ? pose(edge:edge):
                    (kind=="unreliable" ? HandMotionPose(hands:[],reliable:false):clear),
                    at:kind=="gap" ? 2:1.3,source:kind=="source" ? "callback":"cameraPresentation",
                    emptyReference:kind=="missing" ? nil:(kind=="reference" ? comparison():binding))
                check(r.obstructed != false && r.estimate==nil,"Lighting proof bypassed \(kind)")
            }
        }
        print("PASS: \(checks) outline checks: four edges, lost poses, visual confirmation, original press/error, gaps, timestamp epochs, stationary motion and white-stone mask safety")
        try HandBoundaryPhotoTests.run()
        _=try HandOutlineRecordedTests.run()
        _=try HandOutlineRecordedTests.run(folder:URL(fileURLWithPath:"PhysicalGo/Tests/Fixtures/ClockCatchUpLoss/Outline"))
        _=try HandOutlineRecordedTests.run(folder:URL(fileURLWithPath:"PhysicalGo/Tests/Fixtures/A18HandOutline"))
        _=try HandOutlineRecordedTests.run(folder:URL(fileURLWithPath:"PhysicalGo/Tests/Fixtures/A19RemovalHandOutline"))
    }
}
