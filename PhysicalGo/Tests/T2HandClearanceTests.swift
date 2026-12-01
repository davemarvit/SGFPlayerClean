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
    }
}
