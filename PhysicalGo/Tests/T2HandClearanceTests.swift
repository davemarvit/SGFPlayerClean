import Foundation

/// Actual T2 pixels/checkpoints; any following timestamps are explicitly synthetic.
@main struct T2HandClearanceTests {
    struct Saved:Decodable {let evidence:HandOutlineTracker.StallEvidence}
    static func main()throws {
        setbuf(stdout,nil);var checks=0
        func check(_ value:Bool,_ message:String) {checks+=1;if !value {print("FAIL",message)};precondition(value,message)}
        let folder=URL(fileURLWithPath:"PhysicalGo/Tests/Fixtures/T2HandClearance")
        var perimeter:HandBoardBoundary?
        for file in ["hand-clearance-stall-previous.json.gz","hand-clearance-stall.json.gz"] {
            let process=Process(),pipe=Pipe()
            process.executableURL=URL(fileURLWithPath:"/usr/bin/gzip")
            process.arguments=["-dc",folder.appendingPathComponent(file).path];process.standardOutput=pipe
            try process.run();let data=pipe.fileHandleForReading.readDataToEndOfFile();process.waitUntilExit()
            check(process.terminationStatus==0,"Lossless checkpoint fixture must decompress")
            let e=try JSONDecoder().decode(Saved.self,from:data).evidence
            perimeter=e.frame.boundary
            check(perimeter != nil && e.checkpoint.temporal != nil,"Exact physical boundary and temporal checkpoint required")
            check(e.result.obstructed==true && e.result.reason=="Tracking the visible hand outline",
                  "Fixture must retain actual original false hold")
            var tracker=HandOutlineTracker(checkpoint:e.checkpoint)
            let first=tracker.observe(e.frame,pose:e.pose,at:e.time,source:e.source)
            check(first.obstructed==true && first.reason=="Confirming visual clearance" && first.estimate==nil,
                  "Stone sliver must stop tracking, without bypassing independent exit confirmation")
            let duplicate=tracker.observe(e.frame,pose:e.pose,at:e.time,source:e.source)
            check(duplicate.obstructed==true && duplicate.estimate==nil && duplicate.reason=="Duplicate frame",
                  "Same source frame cannot confirm clearance")
            // Counterfactual continuation: these identical pixels with a later time
            // are not an observed second camera frame or a measured recovery time.
            let next=tracker.observe(e.frame,pose:e.pose,at:e.time+0.2,source:e.source)
            check(next.obstructed==false && next.reason=="Visible hand exit verified",
                  "A separate qualifying clear observation must complete the normal confirmation")
            tracker=HandOutlineTracker(checkpoint:e.checkpoint)
            _=tracker.observe(e.frame,pose:e.pose,at:e.time,source:e.source)
            check(tracker.observe(e.frame,pose:e.pose,at:e.time+0.7,source:e.source).obstructed==nil,
                  "A long gap cannot become the second confirming observation")
            tracker=HandOutlineTracker(checkpoint:e.checkpoint)
            _=tracker.observe(e.frame,pose:e.pose,at:e.time,source:e.source)
            check(tracker.observe(e.frame,pose:e.pose,at:e.time+0.2,source:e.source+"-replacement").obstructed==nil,
                  "Source replacement cannot reuse clearance confirmation")
            tracker=HandOutlineTracker(checkpoint:e.checkpoint)
            check(tracker.observe(e.frame,pose:nil,at:e.time,source:e.source).obstructed != false,
                  "Missing pose remains unknown/blocked")
            // Counterfactual nonactive tracker must not seed this same stone as a
            // new hand. Preserve its actual background and previous frame history.
            var inactive=e.checkpoint;inactive.active=false
            tracker=HandOutlineTracker(checkpoint:inactive)
            check(tracker.observe(e.frame,pose:e.pose,at:e.time,source:e.source).obstructed==false,
                  "The newly placed edge stone cannot seed a pose-free hand")
            // Synthetic shallow fingertips over the actual stone/background and
            // measured perimeter. A narrow crossing must still inhibit clearance
            // when Vision misses it, including while the false track is active.
            for width in [0.2,0.4,0.8] {for penetration in [0.15,0.5] {
                var pixels=e.frame.pixels
                for i in pixels.indices {
                    let (x,y)=e.frame.grid(i),depth=perimeter!.depth(x:x,y:y,edge:0)
                    if abs(x-17)<width/2+1e-9,depth>=(-0.8),depth<=penetration {
                        pixels[i] = .init(red:0.23,green:-0.03,light:0.45)
                    }
                }
                let finger=HandOutlineFrame(width:e.frame.width,cells:e.frame.cells,pixels:pixels,
                    whiteStones:e.frame.whiteStones,boundary:perimeter)
                for initial in [e.checkpoint,inactive] {
                    tracker=HandOutlineTracker(checkpoint:initial)
                    for offset in [0.0,0.2,0.4] {
                        let held=tracker.observe(finger,pose:e.pose,at:e.time+offset,source:e.source)
                        check(held.obstructed==true && held.estimate==nil,
                              "Shallow crossing fingertip must remain blocked despite missed pose")
                    }
                }
            }}
        }
        // Raw rectangles erode by one pixel on every side in the production
        // foreground helper. These exercise both exterior-core OR arms at their
        // actual pixel boundaries, for all four entry sides.
        for edge in 0..<4 {
            func rotate(_ x:Double,_ y:Double)->(Double,Double) {
                switch edge {case 1:return (8-y,x);case 2:return (x,8-y);case 3:return (y,x);default:return(x,y)}
            }
            for (count,margin,start,expected) in [(8,0.59,-0.7,false),(9,0.59,-0.7,true),
                                                 (1,0.6,-0.8,true),(1,0.600001,-0.8,false)] {
                let wood=HandBoardBoundary(size:9,vertices:[.init(x:-margin,y:-margin),.init(x:8+margin,y:-margin),
                    .init(x:8+margin,y:8+margin),.init(x:-margin,y:8+margin)])!
                let n=121,clear=HandOutlineFrame.Pixel(red:0.1,green:0.02,light:0.6)
                let background=HandOutlineFrame(width:n,cells:9,pixels:Array(repeating:clear,count:n*n),boundary:wood)
                var pixels=background.pixels
                for row in 0..<n {for col in 0..<n {
                    let x=Double(col)/10-2,y=Double(row)/10-2
                    if x>=3-1e-9,x<=3+Double(count+1)/10+1e-9,y>=start-1e-9,y<=0.6+1e-9 {
                        let p=rotate(x,y),i=background.index(x:p.0,y:p.1)!
                        pixels[i] = .init(red:0.23,green:-0.03,light:0.45)
                    }
                }}
                let changed=HandOutlineFrame(width:n,cells:9,pixels:pixels,boundary:wood),center=rotate(3.1,0)
                for active in [false,true] {
                    var tracker=HandOutlineTracker(checkpoint:.init(background:background,active:active,edge:edge,
                        center:[center.0,center.1],direction:nil,appearance:nil))
                    _=tracker.observe(changed,pose:.init(hands:[]),at:0,source:"synthetic-edge")
                    let result=tracker.observe(changed,pose:.init(hands:[]),at:0.2,source:"synthetic-edge")
                    check(result.obstructed==expected,"Exterior core threshold changed at side \(edge), count \(count), margin \(margin), active \(active)")
                }
            }
        }
        print("PASS: \(checks) T2 exact-checkpoint and explicitly synthetic edge/continuation checks")
        // Retained actual hand/partial-withdrawal pixels, with the current T2
        // canonical perimeter assigned counterfactually. This exercises the new
        // calibrated-edge branch; it is not a claim about the old camera setup.
        for name in ["HandOutline","A18HandOutline"] {
            _=try HandOutlineRecordedTests.run(folder:URL(fileURLWithPath:"PhysicalGo/Tests/Fixtures/\(name)"),boundary:perimeter)
        }
        try G12HandClearanceTests.run()
    }
}

private enum G12HandClearanceTests {
    static func run() throws {
        let fixture = URL(fileURLWithPath:"PhysicalGo/Tests/Fixtures/G12HandClearance/hand-clearance-stall.json.gz")
        let gzip = Process(), output = Pipe()
        gzip.executableURL = URL(fileURLWithPath:"/usr/bin/gzip")
        gzip.arguments = ["-dc", fixture.path]
        gzip.standardOutput = output
        try gzip.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        gzip.waitUntilExit()
        precondition(gzip.terminationStatus == 0, "G12 fixture must decompress")
        let evidence = try JSONDecoder().decode(T2HandClearanceTests.Saved.self, from:data).evidence
        guard let perimeter = evidence.frame.boundary, let pose = evidence.pose else {
            preconditionFailure("G12 fixture requires the measured perimeter and Vision result")
        }
        let frame = evidence.frame, checkpoint = evidence.checkpoint, side = checkpoint.edge
        precondition(checkpoint.active && checkpoint.background != nil && checkpoint.temporal != nil && side == 2)
        precondition(pose.reliable && pose.hands.isEmpty)
        precondition(evidence.result.obstructed == true && evidence.result.clearanceDelayed &&
                     evidence.result.reason == "Tracking the visible hand outline")
        let center = checkpoint.center[0]
        var checks = 0
        func check(_ value: Bool, _ message: String) {
            checks += 1
            precondition(value, message)
        }
        func replacingPixels(_ transform: (Int, Double, Double) -> HandOutlineFrame.Pixel?) -> HandOutlineFrame {
            let pixels = frame.pixels.enumerated().map { index, pixel in
                let (x, y) = frame.grid(index)
                return transform(index, x, y) ?? pixel
            }
            return HandOutlineFrame(width:frame.width, cells:frame.cells, pixels:pixels,
                                    whiteStones:frame.whiteStones, boundary:perimeter)
        }

        // Only the first capture time and these unmodified original samples are recorded.
        // Subsequent exposure times and adverse inputs are simulated.
        let step = 0.15
        func observe(_ tracker: inout HandOutlineTracker, _ view: HandOutlineFrame, _ index: Int,
                     pose: HandMotionPose?, source: String? = nil,
                     requireResolvedPose: Bool = true) -> HandOutlineTracker.Result {
            tracker.observe(view, pose:pose, at:evidence.time + Double(index) * step,
                            source:source ?? evidence.source, requireResolvedPose:requireResolvedPose)
        }
        var tracker = HandOutlineTracker(checkpoint:checkpoint)
        for requireResolvedPose in [false, true] {
            tracker = HandOutlineTracker(checkpoint:checkpoint)
            let first = observe(&tracker, frame, 0, pose:pose, requireResolvedPose:requireResolvedPose)
            check(first.obstructed == true && first.estimate == nil,
                  "G12 must stay blocked until a distinct view confirms the visible wood and grid")
            let duplicate = observe(&tracker, frame, 0, pose:pose, requireResolvedPose:requireResolvedPose)
            check(duplicate.obstructed == true && duplicate.estimate == nil && duplicate.reason == "Duplicate frame",
                  "G12 duplicate exposure cannot confirm clearance")
            var cleared = false
            for index in 1...3 {
                let result = observe(&tracker, frame, index, pose:pose, requireResolvedPose:requireResolvedPose)
                check(result.estimate == nil, "Rejecting a false G12 outline cannot estimate a clock press")
                if cleared { check(result.obstructed == false, "G12 must remain clear on subsequent fresh views") }
                cleared = cleared || result.obstructed == false
            }
            check(cleared, "Independent views of unobstructed G12 must clear within four fresh observations")
        }

        let unreliable = HandMotionPose(hands:[], reliable:false)
        let invisible = replacingPixels { _, _, _ in .invalid }
        let shifted = replacingPixels { _, x, y in
            // The same camera mapping now sees the board translated by half a cell.
            guard let index = frame.index(x:x, y:y - 0.5) else { return .invalid }
            return frame.pixels[index]
        }
        for (label, input, inputPose) in [("unreliable pose", frame, unreliable as HandMotionPose?),
                                         ("missing pose", frame, nil),
                                         ("invisible board", invisible, pose),
                                         ("board movement", shifted, pose)] {
            tracker = HandOutlineTracker(checkpoint:checkpoint)
            _ = observe(&tracker, frame, 0, pose:pose)
            let result = observe(&tracker, input, 1, pose:inputPose)
            check(result.obstructed != false && result.estimate == nil, "G12 must refuse \(label)")
            let next = observe(&tracker, frame, 2, pose:pose)
            check(next.obstructed != false && next.estimate == nil,
                  "G12 must rebuild confirmation after \(label)")
        }
        for (label, offset, source) in [("a long gap", 5, evidence.source),
                                        ("a changed source", 1, "replacement-camera")] {
            tracker = HandOutlineTracker(checkpoint:checkpoint)
            _ = observe(&tracker, frame, 0, pose:pose)
            let result = observe(&tracker, frame, offset, pose:pose, source:source)
            check(result.obstructed != false && result.estimate == nil, "G12 must refuse confirmation across \(label)")
        }

        // Cover the existing crossing with novel material while preserving the rest
        // of the incident. Vision still misses the synthetic fingertip or sleeve.
        let finger = HandOutlineFrame.Pixel(red:0.23, green:-0.03, light:0.45)
        let sleeve = HandOutlineFrame.Pixel(red:0.01, green:-0.01, light:0.12)
        for (label, width, penetration, material) in [("shallow fingertip", 0.5, 0.25, finger),
                                                      ("finger", 0.8, 0.8, finger),
                                                      ("dark sleeve", 1.4, 0.8, sleeve)] {
            // Test the outline centroid and its shallow crossing at the lower left.
            for position in [center, 0.4] {
                let covered = replacingPixels { _, x, y in
                    let depth = perimeter.depth(x:x, y:y, edge:side)
                    return abs(x-position) <= width/2 && (-0.9...penetration).contains(depth) ? material : nil
                }
                for precedingClear in [false, true] {
                    tracker = HandOutlineTracker(checkpoint:checkpoint)
                    let start = precedingClear ? 1 : 0
                    if precedingClear { _ = observe(&tracker, frame, 0, pose:pose) }
                    for index in start..<start+4 {
                        let result = observe(&tracker, covered, index, pose:pose)
                        check(result.obstructed == true && result.estimate == nil,
                              "G12 must keep a missed \(label) at the same rim crossing blocked")
                    }
                    let next = observe(&tracker, frame, start+4, pose:pose)
                    check(next.obstructed != false && next.estimate == nil,
                          "G12 must rebuild confirmation after the \(label) leaves")
                }
            }
        }

        let joint = HandMotionPose.Point(id:"VNHLKWRI", x:center, y:17.4, confidence:0.95)
        let detected = HandMotionPose(hands:[[joint]])
        tracker = HandOutlineTracker(checkpoint:checkpoint)
        _ = observe(&tracker, frame, 0, pose:pose)
        for index in 1...4 {
            let result = observe(&tracker, frame, index, pose:detected)
            check(result.obstructed == true && result.estimate == nil,
                  "G12 visual proof cannot override a reliable positive pose on the board")
        }
        print("PASS: \(checks) G12 checkpoint and synthetic continuation checks")
    }
}
