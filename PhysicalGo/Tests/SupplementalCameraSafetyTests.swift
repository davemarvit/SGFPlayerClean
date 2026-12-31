import Foundation
import CoreGraphics
import ImageIO

/// Hardware-free. The checked-in board fixture supplies pixels. The clock,
/// capture arrival times and pose estimates in this harness are synthetic.
@main struct SupplementalCameraSafetyTests {
    static func main()throws {
        setbuf(stdout,nil)
        var checks=0
        func check(_ condition:@autoclosure ()->Bool,_ message:String) {
            checks+=1
            if !condition() {print("FAIL \(checks): \(message)");preconditionFailure(message)}
        }
        do {
            let window=StationaryAlignmentWindow(reference:10)
            check(window.observe(capture:14,now:14,aligned:true) == .unchanged,"fast check")
            for t in [15.0,20,25,30,35] {
                check(window.observe(capture:t,now:t,aligned:nil) == .pending,"missing alignment")
            }
            check(window.observe(capture:39.9,now:40,aligned:true) == .expired,"expiry wins")
            check(window.observe(capture:41,now:41,aligned:true) == .expired,"no resurrection")
            let second=StationaryAlignmentWindow(reference:0)
            check(second.observe(capture:5,now:5.1,aligned:true) == .unchanged,"refresh")
            check(second.observe(capture:6,now:6,aligned:nil) == .pending,"pending")
            check(second.observe(capture:5.5,now:6,aligned:false) == .shifted,"late movement")
            check(second.observe(capture:7,now:7,aligned:true) == .shifted,"motion wins")
            let delayed=StationaryAlignmentWindow(reference:0)
            check(delayed.observe(capture:5,now:29,aligned:true) == .unchanged,"original time")
            check(delayed.observe(capture:34,now:35,aligned:true) == .expired,"no rebasing")
        }
        // Park diagnostics and the detector separately. A diagnostic cannot
        // hold a safety slot. A still-running detector must hold its own.
        do {
            let logging=DispatchSemaphore(value:0),resume=DispatchSemaphore(value:0)
            var lines=[Data]()
            let trace=PhysicalLatencyTrace(capacity:8) { data in
                if lines.isEmpty {logging.signal();_ = resume.wait(timeout:.now()+3)}
                lines.append(data)
            }
            var why:CameraAnalysisPipeline.AnalysisUnavailable?
            let slot=DispatchSemaphore(value:0)
            let now=ProcessInfo.processInfo.systemUptime
            let work=CameraAnalysisPipeline.PoseWork<Int>(slot:slot,
                fields:["frameID":"42","streamEpoch":"fixture"],route:"image",launch:now,trace:trace) { 7 }
            check(logging.wait(timeout:.now()+2) == .success,"Missing detector completion")
            check(slot.wait(timeout:.now()) == .success,"Diagnostics kept a detector slot")
            check(work.collect(until:.now(),validBefore:now+1,unavailable:&why)?.0==7 && why==nil,
                  "Diagnostics kept the result")
            resume.signal()
            check(trace.waitForTesting() && lines.count==2,"Incomplete pose trace")
            let events=try lines.map {try JSONSerialization.jsonObject(with:$0) as! [String:Any]}
            let names=events.map {$0["event"] as! String}
            check(names==["camera_pose_analysis","camera_pose_collection"],"Missing paired timing")
            let run=events[0]["metrics"] as! [String:Double],wait=events[1]["metrics"] as! [String:Double]
            check(run["launchUptime"]==wait["launchUptime"] && run["finishUptime"]==wait["finishUptime"],
                  "Collection matched the wrong detector")
            check(run["dispatchSeconds"]!>=0 && run["durationSeconds"]!>=0 &&
                  run["threadCPUSeconds"]!>=0 && wait["waitSeconds"]!>=0,"Invalid stage timing")

            let began=DispatchSemaphore(value:0),release=DispatchSemaphore(value:0)
            let late=CameraAnalysisPipeline.PoseWork<Int>(slot:slot,fields:["frameID":"43"],
                route:"early",launch:ProcessInfo.processInfo.systemUptime,trace:trace) {
                began.signal();_ = release.wait(timeout:.now()+3);return 8
            }
            check(began.wait(timeout:.now()+2) == .success,"Detector did not begin")
            check(late.collect(until:.now(),validBefore:now+1,unavailable:&why)==nil &&
                  why == .poseTimeout,"Stalled detector supplied a result")
            check(slot.wait(timeout:.now()) == .timedOut,"Stalled detector lost slot")
            check(trace.waitForTesting() && lines.count==3,"Missing timeout observation")
            let miss=try JSONSerialization.jsonObject(with:lines[2]) as! [String:Any]
            check((miss["metrics"] as! [String:Double])["finishUptime"]==nil,"Timeout read worker state")
            release.signal()
            check(slot.wait(timeout:.now()+2) == .success,"Completed late detector leaked slot")

            let queue=DispatchQueue(label:"test.pose.expired")
            queue.suspend()
            let expired=CameraAnalysisPipeline.PoseWork<Int>(slot:slot,fields:[:],route:"early",
                launch:now,deadline:now,trace:nil,queue:queue) {preconditionFailure("Expired job ran")}
            queue.resume()
            check(slot.wait(timeout:.now()+2) == .success,"Expired job leaked slot")
            check(expired.collect(until:.now(),validBefore:now+1,unavailable:&why)?.0==nil,
                  "Expired job supplied a result")
        }

        // A color-managed camera render may have a larger backing allocation.
        // Every visible row still has exactly 1,920 tightly packed BGRA pixels.
        do {
            let row=1920*4, visible=row*1080
            func read(_ size:Int,tail:UInt8=0,stride:Int=7680,
                      space:CGColorSpace=CGColorSpaceCreateDeviceRGB(),
                      alpha:CGImageAlphaInfo = .premultipliedFirst)->StationaryPixels? {
                var data=Data(repeating:127,count:size)
                if size>visible {data.replaceSubrange(visible..<size,with:repeatElement(tail,count:size-visible))}
                if size>=visible {data[visible-4]=255}
                let flags=CGBitmapInfo.byteOrder32Little.union(CGBitmapInfo(rawValue:alpha.rawValue))
                guard let provider=CGDataProvider(data:data as CFData),
                      let image=CGImage(width:1920,height:1080,bitsPerComponent:8,bitsPerPixel:32,
                           bytesPerRow:stride,space:space,bitmapInfo:flags,provider:provider,
                           decode:nil,shouldInterpolate:false,intent:.defaultIntent) else {return nil}
                return StationaryPixels(image)
            }
            let exact=read(visible)!, padded=read(8_306_688,tail:255)!
            check(padded.count==1920*1080 && padded[0]==127 && padded[padded.count-1]==142,
                  "Read the first and last visible pixels after the image owner is released")
            check(read(visible+1) != nil && read(visible-1)==nil,"Reject a truncated final row")
            check(read(visible+12_288,stride:row+4)==nil,"Do not treat row padding as trailing storage")
            check(read(visible+12_288,space:CGColorSpace(name:CGColorSpace.displayP3)!)==nil,
                  "Retain color management for incompatible camera profiles")
            check(read(visible+12_288,alpha:.noneSkipFirst)==nil,"Preserve the alpha layout check")
            let corner=ImagePoint(x:1,y:1)
            check(exact.patchMean(corner)==padded.patchMean(corner),"Trailing storage changed the corner patch")
            let delta=padded.difference(exact,centers:[0,119,120*67-1])
            check(delta.peak==0 && delta.mean==0 && !delta.changed,"Trailing storage changed the stationary comparison")
        }
        do {
            // Prove the lookup retains every 32/64 pixel window touching
            // the footprint, even at a corner or beside a row boundary.
            let w=120,h=67
            let centers=[0,17,w-1,2*w,w*33+53,w*(h-1),w*h-1]
            let mask=StationaryPixels.Footprint(centers:centers)!
            check(StationaryPixels.Footprint(centers:[])==nil,"No empty footprint")
            check(StationaryPixels.Footprint(centers:[-1])==nil,"No underflow")
            check(StationaryPixels.Footprint(centers:[w*h])==nil,"No overflow")
            for n in [2,4] {
                for y in (n-1)..<h {for x in (n-1)..<w {
                    let hit=centers.contains { t in
                        let dy=y-t/w,dx=x-t%w
                        return (0..<n).contains(dx) && (0..<n).contains(dy)
                    }
                    precondition(mask.touches(y*w+x,side:n)==hit)
                }}
            }
            func patch(x:Int=0,y:Int=0,width:Int=0,height:Int=0,b:Int=0,g:Int=0,r:Int=0,rim:Int?=nil,band:Int=14,softEnds:Bool=false,spots:[Int]=[])->StationaryPixels {
                var data=Data(repeating:127,count:1920*1080*4)
                data.withUnsafeMutableBytes { buffer in
                    let a=buffer.bindMemory(to:UInt8.self)
                    for i in stride(from:3,to:a.count,by:4) {a[i]=255}
                    if let rim {
                        for j in rim-band...rim {for i in 478...606 {
                            let k=(j*1920+i)*4
                            for c in 0...2 {a[k+c]=200}
                        }}
                    }
                    for j in y..<y+height {for i in x..<x+width {
                        let k=(j*1920+i)*4
                        let scale=softEnds && (j==y || j==y+height-1) ? 2:1
                        a[k]=UInt8(127+b/scale);a[k+1]=UInt8(127+g/scale);a[k+2]=UInt8(127+r/scale)
                    }}
                }
                for offset in spots {
                    for c in 0..<3 {data[((480*1920+512)+offset)*4+c]=192}
                }
                let provider=CGDataProvider(data:data as CFData)!
                let flags=CGBitmapInfo.byteOrder32Little.union(CGBitmapInfo(rawValue:CGImageAlphaInfo.premultipliedFirst.rawValue))
                let image=CGImage(width:1920,height:1080,bitsPerComponent:8,bitsPerPixel:32,
                    bytesPerRow:1920*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:flags,provider:provider,
                    decode:nil,shouldInterpolate:false,intent:.defaultIntent)!
                return StationaryPixels(image)!
            }
            let region=(10...55).flatMap { y in (30...88).map {x in y*w+x} }
            let footprint=StationaryPixels.Footprint(centers:region)!
            let unchanged=patch()
            func changed(_ p:StationaryPixels)->Bool {
                p.difference(unchanged,centers:region,footprint:footprint).changed
            }
            let outside=patch(x:192,y:0,width:64,height:64,b:24)
            check(outside.difference(unchanged,centers:region).changed,"Full view still sees the off-board change")
            check(!changed(outside),"Isolated color change outside all board windows")
            let off=outside.difference(unchanged,centers:region,footprint:footprint)
            check(off.veto==nil && off.outside?.x==192 && off.outside?.y==0 &&
                  off.outside?.side==64 && off.outside?.mean==24,"Record first excluded window")
            let on=patch(x:480,y:160,width:32,height:32,b:37).difference(unchanged,centers:region,footprint:footprint)
            check(on.outside==nil && on.veto?.x==480 && on.veto?.y==160 &&
                  on.veto?.side==32 && on.veto?.mean==37,"Record local veto")
            check(changed(patch(x:480,y:160,width:64,height:64,b:19)),"Weak visible change on wood")
            check(changed(patch(x:480,y:160,width:32,height:32,g:37)),"Compact change on wood")
            check(changed(patch(x:480,y:160,width:32,height:32,b:50,g:-20,r:20)),"Hue change on wood")
            check(changed(patch(x:432,y:112,width:64,height:64,r:19)),"Corner overlap")
            check(changed(patch(x:1408,y:880,width:64,height:64,r:19)),"Opposite corner overlap")
            check(changed(patch(x:464,y:144,width:32,height:32,g:37)),"Single tile overlap")
            check(changed(patch(width:1920,height:1080,b:9)),"Whole camera chroma change")
            check(changed(patch(x:480,y:160,width:944,height:736,b:9,g:9,r:9)),"Wood luminance drift")
            check(changed(patch(x:0,y:0,width:352,height:1072,g:50)),"Whole-view mean remains independent")
            let grid=BoardCalibration(size:19,corners:[ImagePoint(x:0.25,y:0.15),ImagePoint(x:0.75,y:0.15),
                ImagePoint(x:0.75,y:0.80),ImagePoint(x:0.25,y:0.80)])!
            let boundary=HandBoardBoundary(size:19,vertices:[.init(x:-0.5,y:-0.5),.init(x:18.5,y:-0.5),
                .init(x:18.5,y:18.5),.init(x:-0.5,y:18.5)])!
            let perimeter=StationaryPixels.Perimeter(grid:grid,boundary:boundary)
            func measured(_ p:StationaryPixels)->StationaryPixels.Difference {
                p.difference(unchanged,centers:region,footprint:footprint,perimeter:perimeter)
            }
            // The calibrated path must route appearance changes to structure
            // and current Vision, never issue a veto for color alone.
            let linedReference=patch(rim:468)
            func reviewPatch(_ image:StationaryPixels)->StationaryPixels.Difference {
                image.difference(linedReference,centers:region,footprint:footprint,perimeter:perimeter)
            }
            for (x,y,dx,dy) in [(504,474,6,12),(506,478,12,6),(514,490,6,12)] {
                let disagreement=reviewPatch(patch(x:x,y:y,width:dx,height:dy,b:20,g:-20,rim:468))
                check(disagreement.veto==nil && disagreement.edges?.reason=="variation_review",
                      "Isolated chroma cannot veto, even across tile boundaries")
                check(!measured(patch(x:x,y:y,width:dx,height:dy,b:10,g:-10)).changed,
                      "Small opposing shifts remain quiet")
                check(!measured(patch(x:x,y:y,width:dx,height:dy,b:20,g:20,r:20)).changed,
                      "Small common brightness remains quiet")
            }
            let flatRows=Array(repeating:10..<1910,count:1080)
            let middle=30*w+32
            func connected(_ image:StationaryPixels,_ base:StationaryPixels)->Bool {
                image.connectedChange(from:base,grid:grid,rows:flatRows,seeds:[middle]) != nil
            }
            let stone=patch(x:518,y:486,width:36,height:36,b:80,g:80,r:80)
            let hue=patch(x:518,y:486,width:36,height:36,b:43,g:-18,r:19)
            check(connected(stone,unchanged) && connected(unchanged,stone),"Placed and removed contours")
            check(connected(hue,unchanged) && connected(unchanged,hue),"Equal-brightness boundary")
            check(!connected(patch(x:520,y:484,width:4,height:4,b:80),unchanged),"Tiny connected change")
            // A long one-pixel line has both edge count and span but
            // cannot cover a region beyond the localization tolerance.
            check(!connected(patch(x:520,y:484,width:1,height:15,b:80),unchanged),"Short thin edge lacks enough pixels")
            let lineOnly=patch(x:520,y:484,width:1,height:36,b:80,g:80,r:80)
            check(!connected(lineOnly,unchanged),"Long thin contour lacks a region")
            for dx in -2...2 {
                let edge=patch(x:520+dx,y:484,width:9,height:48,b:80,g:80,r:80)
                let reference=patch(x:520,y:484,width:9,height:48,b:80,g:80,r:80)
                let decision=edge.boardEdges(from:reference,perimeter:perimeter,review:[middle],checkContours:true)
                check(!connected(edge,reference) && decision.clear,"Long displaced edge within localization error")
            }
            let cover=patch(x:520,y:484,width:6,height:36,b:80,g:80,r:80)
            let support=cover.connectedChange(from:unchanged,grid:grid,rows:flatRows,seeds:[middle])
            check((support?.region ?? 0)>=30,"Separated material support on the changed edge")
            check(connected(unchanged,cover),"Removal must work in the other direction")
            let isolated=patch(x:520,y:484,width:1,height:36,b:80,spots:(0..<36).map {($0/6+4)*1920+($0%6)+20})
            check(!connected(isolated,unchanged),"Disconnected region cannot corroborate a line")
            let longLine=patch(x:520,y:484,width:1,height:72,b:80,g:80,r:80,rim:468)
            let only=longLine.boardEdges(from:linedReference,perimeter:perimeter,review:[middle],checkContours:true)
            check(only.clear && only.maxAddition>50,"Window majority cannot bypass region evidence")
            check(!connected(patch(x:520,y:484,width:6,height:6,b:80),unchanged),"Compact change has insufficient span")
            // Preserve the visible internal pattern even when a boundary
            // appears around it. A real cover replaces the same detail.
            func textured(_ offset:Int,covered:Bool=false)->StationaryPixels {
                var data=unchanged.diagnosticBytes()
                for y in 472..<550 {for x in 500..<558 {
                    let inside=(520..<536).contains(x) && (484..<532).contains(y)
                    let grain=(x+y)%2==0 ? 100:146
                    let value=inside ? (covered ? 216:grain+offset):grain
                    for c in 0..<3 {data[(y*1920+x)*4+c]=UInt8(value)}
                }}
                let flags=CGBitmapInfo.byteOrder32Little.union(CGBitmapInfo(rawValue:CGImageAlphaInfo.premultipliedFirst.rawValue))
                return StationaryPixels(CGImage(width:1920,height:1080,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:7680,
                    space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:flags,provider:CGDataProvider(data:data as CFData)!,
                    decode:nil,shouldInterpolate:false,intent:.defaultIntent)!)!
            }
            let grain=textured(0)
            check(!connected(textured(48),grain),"Changed lighting preserves internal detail")
            check(connected(textured(0,covered:true),grain),"Cover erases the internal detail")
            let scattered=(0..<4).flatMap { y in (0..<4).map { x in y*5*1920+x*5 } }
            check(!connected(patch(spots:scattered),unchanged),"Unconnected points cannot pool support")
            check(reviewPatch(patch(x:518,y:486,width:36,height:36,b:43,g:-18,r:19,rim:468)).edges?.reason=="contour",
                  "Channel edges still expose low-luminance contrast objects")
            // The bottom edge projects to y=882.5. The tile at 880
            // intersects the wood. The tile at 896 is outside the margin.
            let table=patch(x:512,y:896,width:64,height:48,b:26)
            check(changed(table),"Original footprint remains conservative without measured perimeter")
            let quiet=measured(table)
            check(!quiet.changed && quiet.perimeter != nil && quiet.boardPeak==0,"Quiet wood at mixed edge")
            check(measured(patch(x:512,y:880,width:64,height:64,r:19)).changed,"Partial wood tile changed")
            check(measured(patch(x:512,y:896,width:64,height:48,r:34)).changed,"Strong exterior change")
            check(measured(patch(x:512,y:880,width:32,height:32,g:37)).changed,"Compact edge change")
            check(measured(patch(width:1920,height:1080,b:9)).changed,"Whole image independent")
            // A registered view uses the actual wood, even in a tile split
            // by the rim. A footprint alone is deliberately insufficient.
            func registeredScore(_ pixels:StationaryPixels)->StationaryPixels.Difference {
                pixels.difference(unchanged,centers:region,footprint:footprint,perimeter:perimeter,registered:true)
            }
            for (x,y,dx,dy) in [(0,0,454,1080),(1466,0,454,1080),(0,0,1920,143),(0,883,1920,197)] {
                let room=patch(x:x,y:y,width:dx,height:dy,b:96,g:-45,r:64)
                let score=registeredScore(room)
                check(score.woodSamples==506*370 && score.peak==0 && score.mean==0 &&
                      score.boardMean==0 && !score.changed,"Discard room color right up to each rim")
                check(measured(room).changed,"Keep the conservative unregistered comparison")
            }
            // Narrow changes in a single channel have a low tile
            // average. The detailed structural check must still see them
            // even if the rest of the table is unchanged.
            for (x,y,dx,dy) in [(512,830,3,92),(430,516,92,3)] {
                let strip=registeredScore(patch(x:x,y:y,width:dx,height:dy,b:48))
                check(strip.peak<18 && strip.edges?.reason=="contour","Thin change on wood requests contour review")
            }
            let crossed=registeredScore(patch(x:512,y:840,width:64,height:120,r:90))
            let woodOnly=registeredScore(patch(x:512,y:840,width:64,height:43,r:90))
            check(crossed.changed && woodOnly.changed && crossed.peak==woodOnly.peak &&
                  crossed.mean==woodOnly.mean,"An entry onto wood survives a simultaneous room change")
            check(registeredScore(patch(x:512,y:880,width:64,height:3,g:120)).peak==120,
                  "Preserve samples on the outer wooden margin")
            check(registeredScore(patch(width:1920,height:1080,b:9)).changed,"Broad color on wood")
            check(outside.difference(unchanged,centers:region,registered:true).changed,
                  "Alignment without a perimeter cannot exclude the room")
            for size in [9,13,19] {
                let limit=Double(size)-0.5
                let edge=HandBoardBoundary(size:size,vertices:[.init(x:-0.5,y:-0.5),.init(x:limit,y:-0.5),
                    .init(x:limit,y:limit),.init(x:-0.5,y:limit)])!
                let corners=[ImagePoint(x:0.25,y:0.15),ImagePoint(x:0.74,y:0.2),
                    ImagePoint(x:0.68,y:0.84),ImagePoint(x:0.22,y:0.8)]
                for turn in 0..<4 {
                    let view=BoardCalibration(size:size,corners:(0..<4).map { corners[($0+turn)%4] })!
                    let shape=StationaryPixels.Perimeter(grid:view,boundary:edge)
                    let rows=unchanged.spans(shape,padding:0)!.rows
                    // Compare both sides of every scanline endpoint with
                    // independent inverse projection, including corners.
                    var agrees=true
                    for y in rows.indices {
                        let row=rows[y]
                        for x in [row.lowerBound-1,row.lowerBound,row.upperBound-1,row.upperBound,960] where x>=0 {
                            let point=view.gridPoint(for:.init(x:Double(x)/1919,y:Double(y)/1079))!
                            if row.contains(x) != edge.contains(x:point.x,y:point.y) {agrees=false}
                        }
                    }
                    check(agrees,"Sloping rim agrees with inverse projection for each orientation")
                }
                if size != grid.size {
                    let mismatch=StationaryPixels.Perimeter(grid:grid,boundary:edge)
                    let result=unchanged.difference(unchanged,centers:region,footprint:footprint,
                                                    perimeter:mismatch,registered:true)
                    check(result.changed && result.woodSamples==nil,"Invalid perimeter cannot establish stationarity")
                }
            }
            // A 64px window can be entirely table yet overlap the coarse
            // acquisition footprint. A continuous rim can request the
            // independent hand review. It must never grant clearance.
            let wide=region+(30...88).map{56*w+$0}
            let wideFoot=StationaryPixels.Footprint(centers:wide)!
            func tableScore(_ level:Int,_ edge:Int?,_ current:Int?,_ top:Int=896)->StationaryPixels.Difference {
                let p=patch(x:512,y:top,width:64,height:64,b:level,rim:current)
                return p.difference(patch(rim:edge),centers:wide,footprint:wideFoot,perimeter:perimeter)
            }
            for shift in [25,26,30] {
                let candidate=tableScore(shift,882,882)
                check(candidate.changed && candidate.edges?.reason=="exterior_review",
                      "Table beyond an intact rim still needs current hand and entry evidence")
                check(tableScore(shift,nil,nil).edges?.reason != "exterior_review","No unsupported rim")
                check(tableScore(shift,882,886).edges?.reason != "exterior_review","No relocated rim")
                check(tableScore(shift,882,882,880).edges?.reason != "exterior_review","Protect mixed wood")
            }
            check(tableScore(37,882,882).edges?.reason=="exterior_review","Strong exterior color requires independent review")
            // y=885 is still in the 3px guard. y=886,887 are
            // gradient support only. Require a continuous measured edge
            // and hand review even for a strong exterior color change.
            let outerTile=56*w+32
            func rimColor(_ row:Int,_ blue:Int,_ edge:Int?=882)->String {
                patch(x:512,y:row,width:16,height:2,b:blue,rim:edge)
                    .boardEdges(from:patch(rim:882),perimeter:perimeter,review:[],
                                remote:[outerTile]).reason
            }
            for blue in [-64,38,64] {
                check(rimColor(886,blue)=="exterior_review","Exterior color does not hide a visible rim")
                check(rimColor(885,blue)=="rim","Inside margin is still protected")
                check(rimColor(886,blue,nil)=="rim","Missing rim cannot be explained by exterior color")
                check(rimColor(886,blue,878)=="rim","Displaced rim cannot be explained by exterior color")
            }
            // Smooth wood right at the boundary is not an obstruction.
            // The inward line is 19px away and intact across this tile.
            let remoteTile=56*w+33
            let wood=patch(rim:863)
            func margin(_ live:StationaryPixels,_ base:StationaryPixels)->StationaryPixels.BoardEdges {
                live.boardEdges(from:base,perimeter:perimeter,review:[],checkContours:true,remote:[remoteTile])
            }
            let variation=patch(x:528,y:896,width:16,height:16,b:40,rim:863)
            let reviewed=margin(variation,wood)
            check(reviewed.reason=="exterior_review" && reviewed.marginReviews==1,
                  "Inward support warrants current Vision review on smooth wood")
            check(margin(unchanged,unchanged).reason=="rim","No positive local visibility")
            check(margin(unchanged,wood).reason != "exterior_review","Lost inward line")
            check(margin(patch(rim:867),wood).reason != "exterior_review","Moved inward line")
            let unsupported=patch(x:522,y:844,width:28,height:24,rim:863)
            check(margin(unsupported,unsupported).reason=="rim","Flanks cannot replace central support")
            for (dx,dy) in [(9,48),(32,32),(16,64)] {
                let cover=patch(x:528,y:850,width:dx,height:dy,b:68,g:68,r:68,rim:863)
                check(margin(cover,wood).reason != "exterior_review","Occlusion must override exterior review")
            }
            for k in [-1,8040,middle] {
                check(!wood.boardEdges(from:wood,perimeter:perimeter,review:[],checkContours:true,
                                      remote:[k]).clear,"Invalid exterior identity")
            }
            // A narrow new patch can sit below both the 32px
            // window and single-tile mean while a remote change is
            // under review. Never let the two cancel one another.
            for dx in [0,3,8] {
                var cover=[Int]()
                for y in 0..<16 {for x in dx..<dx+8 {cover.append(y*1920+x)}}
                let mixed=patch(x:512,y:896,width:64,height:64,b:26,rim:882,spots:cover)
                let decision=mixed.difference(patch(rim:882),centers:wide,footprint:wideFoot,perimeter:perimeter)
                check(decision.changed && decision.edges?.reason=="contour",
                      "Exterior variation cannot excuse a concentrated interior change")
            }
            // A flat color change must not provide its own explanation.
            let rows=Array(repeating:0..<1920,count:1080)
            let solid=patch(x:512,y:480,width:16,height:16,b:20,g:20,r:20)
            let k=30*w+32
            check(!solid.sharedBrightness(k,from:unchanged,rows:rows),"No independent support")
            let common=patch(x:508,y:476,width:24,height:24,b:20,g:20,r:20)
            check(common.sharedBrightness(k,from:unchanged,rows:rows),"All four sides agree")
            func offsets(_ spots:[Int])->Bool {
                patch(x:508,y:476,width:24,height:24,b:20,g:20,r:20,spots:spots)
                    .sharedBrightness(k,from:unchanged,rows:rows)
            }
            check(offsets([0,15]),"Two separated samples consistent with the ring")
            check(!offsets([0,1]),"Connected change")
            check(!offsets([0,-1]),"Connected change across a tile boundary")
            check(!offsets([0,4,8]),"Too many isolated changes")
            check(!common.sharedBrightness(k,from:unchanged,rows:[]),"Missing guard")
            let tint=patch(x:508,y:476,width:24,height:24,b:42,g:18,r:2)
            check(!tint.sharedBrightness(k,from:unchanged,rows:rows),"No tint substitution")
            check(!common.sharedBrightness(k,from:unchanged,rows:Array(repeating:512..<528,count:1080)),
                  "Never use the exterior as a brightness control")
            let flat=common.boardEdges(from:unchanged,perimeter:perimeter,review:[k],checkContours:true)
            check(!flat.clear && flat.reason != "variation_review","A common offset cannot prove structure")
            // A visible boundary at 891 lies within the uncertainty
            // margin of the changed tile at 896. Only continuous stationarity
            // on the inner strip distinguishes this from an intrusion.
            let rimGrid=BoardCalibration(size:19,corners:grid.corners.map {
                ImagePoint(x:$0.x,y:$0.y+9/1079.0)
            })!
            let rim=StationaryPixels.Perimeter(grid:rimGrid,boundary:boundary)
            let anchor=patch(rim:891)
            let face=patch(x:512,y:896,width:64,height:48,b:26,rim:891)
            let candidate=56*w+32
            check(!rim.exterior(candidate),"Inside the calibration margin")
            check(rim.beyondVisibleEdge(candidate,from:anchor,to:face),"Verified face beyond stable edge")
            check(!face.difference(anchor,centers:region,footprint:footprint,perimeter:rim).changed,"Face only")
            check(!rim.beyondVisibleEdge(candidate,from:unchanged,to:table),"Unmeasured boundary")
            check(!rim.beyondVisibleEdge(candidate,from:anchor,to:patch(rim:894)),"Edge shift")
            check(!rim.beyondVisibleEdge(candidate,from:anchor,to:patch(x:513,y:884,width:12,height:5,r:30,rim:891)),"Interior change")
            check(!rim.beyondVisibleEdge(candidate,from:anchor,to:patch(x:516,y:885,width:4,height:20,rim:891)),"Rim break")
            check(!rim.beyondVisibleEdge(candidate-w,from:anchor,to:face),"Projected surface remains guarded")
            // No visible contrast at the rim itself. An exterior tile
            // needs a quiet strip out to intact interior detail on every
            // scanline. A flat field, one changed guard pixel, overlap,
            // removal or displacement must not borrow distant evidence.
            let lined=patch(rim:862,band:3)
            func supported(_ current:StationaryPixels,_ tile:Int)->Bool {
                current.boardEdges(from:lined,perimeter:rim,review:[tile]).clear
            }
            let beyond=patch(x:512,y:896,width:16,height:16,b:20,rim:862,band:3)
            check(supported(beyond,candidate),"Stable inward detail from exterior tile")
            check(!supported(beyond,candidate-w),"Never extend support inside")
            check(!supported(beyond,candidate+8),"No support on an empty side")
            check(!supported(unchanged,candidate),"Hidden inner line")
            check(!supported(patch(rim:864,band:3),candidate),"Moved inner line")
            for y in [894,889,878] {
                check(supported(patch(x:523,y:y,width:1,height:1,r:19,rim:862,band:3),candidate),"A single color sample cannot erase an intact line")
            }
            // y=884 and 885 lie beyond the wood but within its guard.
            // All 64 edge points per full window can be new at once.
            func line(_ row:Int,_ level:Int,vertical:Bool=false)->StationaryPixels {
                patch(x:vertical ? row:320,y:vertical ? 100:row,width:vertical ? 10:1180,
                    height:vertical ? 840:10,b:level,g:level,r:level,rim:600)
            }
            let detail=patch(rim:600)
            func edges(_ p:StationaryPixels)->StationaryPixels.BoardEdges {
                p.boardEdges(from:detail,perimeter:perimeter,review:[])
            }
            let exterior=edges(line(885,38))
            check(exterior.clear && exterior.alignedRimWindows>0 && exterior.maxAddition==100,
                  "Aligned exterior contour, all points new")
            check(edges(line(885,-55)).clear,"Exterior line polarity does not matter")
            check(edges(line(1468,60,vertical:true)).clear,"Vertical exterior line")
            check(edges(line(883,38)).reason=="new_contour","Line touching wood")
            check(edges(line(800,38)).reason=="new_contour","Interior parallel line")
            check(edges(line(1466,60,vertical:true)).reason=="new_contour","Vertical overlap")
            check(edges(patch(x:513,y:883,width:16,height:3,b:60,g:60,r:60,rim:600)).reason=="new_contour",
                  "Compact exterior feature has insufficient span")
            check(!line(885,38).boardEdges(from:line(800,38),perimeter:perimeter,review:[]).clear,
                  "Aligned rim cannot replace missing board detail")
            // A dimmer highlight retains a small outline. A vanished
            // highlight, a longer break or a displacement must still fail.
            func spot(_ level:Int,_ side:Int=6,_ x:Int=532)->StationaryPixels {
                patch(x:x,y:244,width:side,height:side,b:level,g:level,r:level,rim:600)
            }
            func compare(_ old:StationaryPixels,_ now:StationaryPixels)->StationaryPixels.BoardEdges {
                now.boardEdges(from:old,perimeter:perimeter,review:[])
            }
            let glint=spot(50)
            let dim=patch(x:532,y:244,width:6,height:6,b:16,g:16,r:16,rim:600,softEnds:true)
            let faded=compare(glint,dim),brightened=compare(dim,glint)
            check(faded.clear && faded.contrastWindows>0 && faded.maxLoss>50,"Compact contrast loss")
            check(brightened.clear && brightened.contrastWindows>0,"Compact contrast gain")
            check(!compare(glint,detail).clear && !compare(detail,glint).clear,"Missing and new outlines")
            check(!compare(glint,spot(50,6,536)).clear,"Moved outline")
            check(!compare(spot(50,12),spot(19,12)).clear,"Extended contrast loss")
            check(!compare(glint,spot(-19)).clear,"Opposite gradient polarity")
            // One full-width rim row in a partly covered tile. Neither a
            // short segment nor the same row elsewhere can prove visibility.
            let rimTile=55*w+32
            func sliver(_ extent:Int)->StationaryPixels {
                patch(x:512,y:886,width:extent,height:8,b:60,g:60,r:60,rim:600)
            }
            let short=sliver(12),whole=sliver(16)
            let valid=whole.boardEdges(from:whole,perimeter:perimeter,review:[rimTile],checkContours:true)
            check(valid.clear && valid.rimSpans==1,"Full rim on a partial tile")
            check(!short.boardEdges(from:short,perimeter:perimeter,review:[rimTile]).clear,"Short rim")
            check(!short.boardEdges(from:whole,perimeter:perimeter,review:[rimTile]).clear,"Broken rim")
            check(!whole.boardEdges(from:whole,perimeter:perimeter,review:[rimTile+3]).clear,"No borrowed rim")
            // A two-pixel shift of one small stripe has no gameplay
            // consequence. Do not infer whole-board movement from it.
            let tile=37*w+32
            func stripe(_ x:Int)->StationaryPixels {
                patch(x:x,y:592,width:5,height:16,b:88,g:88,r:88)
            }
            let stripeBase=stripe(516)
            for dx in [-2,-1,0,1,2] {
                let now=stripe(516+dx)
                let local=now.boardEdges(from:stripeBase,perimeter:perimeter,review:[tile],checkContours:true)
                check(local.clear && local.connectedPixels==0,"Local stripe jitter retains structure")
                let dispute=now.difference(stripeBase,centers:region,footprint:footprint,perimeter:perimeter)
                check(dispute.veto==nil && (!dispute.changed || dispute.edges?.reason=="variation_review"),
                      "Small local shift alone cannot withhold the cue")
            }
            check(!unchanged.boardEdges(from:stripeBase,perimeter:perimeter,review:[tile],checkContours:true).clear,
                  "Missing stripe")
            check(!stripe(517).consistentEdgeShift(from:stripeBase,tiles:[]) &&
                  !stripe(517).consistentEdgeShift(from:stripeBase,tiles:[-1]),"Invalid shift region")
            // Color alone cannot establish structure. A modest tint with
            // preserved detail passes. Hue alone must not decide.
            let tintTile=37*w+32
            func color(_ g:Int)->StationaryPixels.BoardEdges {
                patch(x:512,y:604,width:16,height:4,b:21,g:g,r:7,rim:600)
                    .boardEdges(from:detail,perimeter:perimeter,review:[tintTile],checkContours:true)
            }
            check(color(9).clear && color(-20).clear,"Both tints retain structure")
            check(!measured(patch(x:544,y:304,width:64,height:64,b:21,g:9,r:7)).edges!.clear,
                  "Quiet tint cannot prove visibility without local detail")
            check(!perimeter.exterior(-1) && !perimeter.exterior(w*h),"Bad tile index")
            check(!changed(patch(x:512,y:192,width:64,height:64,b:18)),"Original exact threshold")
        }
        var baseline=CameraProcessingCadence(),candidate=CameraProcessingCadence()
        var fullCount=0,extraCount=0
        for index in 0..<300 {
            let time=Double(index)/30
            let full=candidate.accept(at:time,interval:0.1,capturedAt:time)
            check(full==baseline.accept(at:time,interval:0.1),"Supplemental claim altered the primary cadence")
            if full {fullCount+=1}
            else if let deadline=candidate.supplementalDeadline(at:time,capturedAt:time) {
                candidate.submittedSupplemental()
                check(deadline-time>=0.033-1e-6,"Supplemental claim consumed the primary reserve")
                check(candidate.supplementalDeadline(at:time+0.001,capturedAt:time+0.001)==nil,"More than one extra per primary slot")
                extraCount+=1
            }
        }
        check(fullCount==100 && extraCount==100,"30 Hz source should provide one extra exposure per 10 Hz full period")
        var slow=CameraProcessingCadence()
        check(slow.accept(at:0,interval:0.2,capturedAt:0),"Initial primary")
        check(slow.supplementalDeadline(at:0.04,capturedAt:0.04)==nil,"Slow primary cadence admitted an extra exposure")
        _=slow.accept(at:0.12,interval:0.1,capturedAt:0.12)
        check(slow.supplementalDeadline(at:0.18,capturedAt:0.18)==nil,"Late callback consumed next primary slot")

        var bursting=CameraProcessingCadence()
        check(bursting.accept(at:1.05,interval:0.1,capturedAt:1),"Initial delayed primary")
        check(bursting.supplementalDeadline(at:1.074,capturedAt:1.018)==nil,"First burst frame was too close to the primary exposure")
        check(bursting.supplementalDeadline(at:1.078,capturedAt:1.037) != nil,"A distinct exposure during a callback burst should fill the gap")
        bursting.submittedSupplemental()
        check(bursting.accept(at:1.15,interval:0.1),"Supplemental claim delayed the next primary")
        check(bursting.supplementalDeadline(at:1.19,capturedAt:1.16)==nil,"Missing primary presentation timestamp cannot establish exposure spacing")
        check(bursting.accept(at:1.25,interval:0.1,capturedAt:1.22),"Resume with valid presentation timing")
        check(bursting.supplementalDeadline(at:1.312,capturedAt:1.268)==nil,"Late burst left too little time for feed validation")

        check(CameraProcessingCadence.recoveredAfterOverrun(primaryBegan:1,finished:1.01629),
              "A recovered primary after an isolated overrun may reopen optional work")
        check(!CameraProcessingCadence.recoveredAfterOverrun(primaryBegan:1,finished:1.04356) &&
              !CameraProcessingCadence.recoveredAfterOverrun(primaryBegan:1,finished:0.98),
              "Slow or invalid timings retain optional capture backoff")
        var delayed=CameraProcessingCadence()
        check(delayed.accept(at:2.05,interval:0.1,capturedAt:2),"Initial delayed primary")
        check(delayed.supplementalDeadline(at:2.110,capturedAt:2.018) != nil,"Distinct exposure can use the late end of the delegate window")

        // 368 repeat, frames 340–343. Optional delivery for 341 remained
        // outstanding at a plausible intermediate callback after 342. The
        // intermediate timestamps are modeled since that run traced receipts
        // only. Preserve each full delegate entry and the original deadlines.
        // Recorded last useful exposure and a hypothetical intermediate
        // callback. No manufactured frame when the camera is actually late.
        // Build 447. Presentation offsets 0, 37, 56, 74, 167 ms.
        var held=CameraProcessingCadence()
        check(!held.claimStationaryRefresh(at:1,capturedAt:1),"No primary")
        check(held.accept(at:1.036,interval:0.1,capturedAt:1),"30203")
        check(!held.claimStationaryRefresh(at:1.074,capturedAt:1.037),"Too close")
        check(!held.claimStationaryRefresh(at:1.093,capturedAt:1.10),"Future")
        check(!held.claimStationaryRefresh(at:1.093,capturedAt:.nan),"Invalid capture")
        check(held.claimStationaryRefresh(at:1.093,capturedAt:1.056),"30205 full safety")
        check(!held.claimStationaryRefresh(at:1.109,capturedAt:1.074),"One refresh per period")
        check(held.accept(at:1.214,interval:0.1,capturedAt:1.167),"30207 still primary")
        check(!held.claimStationaryRefresh(at:1.24,capturedAt:1.224),"Due primary wins")
        check(held.accept(at:1.24,interval:0.1,capturedAt:1.224),"No phase shift")
        check(held.claimStationaryRefresh(at:1.31,capturedAt:1.29),"Refresh rearmed")
        var late=CameraProcessingCadence()
        check(late.accept(at:0.7038,interval:0.1,capturedAt:0.618633),"Establish aged primary")
        check(!late.advanceApproach(at:0.740,capturedAt:0.720),"Optional interval still open")
        check(!late.advanceApproach(at:0.770,capturedAt:0.618633),"No duplicate")
        check(!late.advanceApproach(at:0.770,capturedAt:0.779),"No future")
        check(!late.advanceApproach(at:0.770,capturedAt:.nan),"No invalid timestamp")
        check(!late.advanceApproach(at:0.804,capturedAt:0.760),"Due primary keeps priority")
        var claimed=late
        claimed.submittedSupplemental()
        check(!claimed.advanceApproach(at:0.770,capturedAt:0.720),"No second optional job")
        check(!late.accept(at:0.770,interval:0.1,capturedAt:0.720) &&
              late.advanceApproach(at:0.770,capturedAt:0.720),"Advance only an available fresh exposure")
        check(late.supplementalDeadline(at:0.815,capturedAt:0.780)==nil,"Consume optional work")
        check(!late.accept(at:0.815,interval:0.1,capturedAt:0.780),"No catch-up burst")
        check(late.accept(at:0.871,interval:0.1,capturedAt:0.840),"Return to primary cadence")
        check(!late.advanceApproach(at:0.940,capturedAt:0.915),"Healthy primary stays on cadence")
        // 477 frames 548 and 549 were 111 ms apart. A 119 ms handoff
        // delay on the latter missed renewal. Model intermediate exposures
        // without synthesizing a new presentation timestamp or a grant.
        for spacing in [0.050,0.0667,0.080] {
            var early=CameraProcessingCadence()
            let first=969065.81256658,capture=first+spacing,arrival=capture+0.046
            check(early.accept(at:first+0.046,interval:0.1,capturedAt:first),"548 phase")
            check(!early.accept(at:arrival,interval:0.1,capturedAt:capture),"Regular primary unchanged")
            check(early.approachRefresh(at:arrival,capturedAt:capture),"Spare slot before 549")
            check(!early.approachRefresh(at:arrival,capturedAt:first+0.049) &&
                  !early.approachRefresh(at:arrival,capturedAt:arrival+0.001) &&
                  !early.approachRefresh(at:first+0.150,capturedAt:capture),
                  "Too close, future and due primary stay excluded")
            early.submittedSupplemental()
            check(!early.approachRefresh(at:arrival+0.001,capturedAt:capture+0.001),
                  "At most one approach refresh per primary")
            check(early.accept(at:first+0.165,interval:0.1,capturedAt:first+0.111),
                  "Frame 549 keeps its regular primary")
        }
        var recorded=CameraProcessingCadence()
        check(recorded.accept(at:0.344,interval:0.1,capturedAt:0.310),"Establish recorded phase")
        check(recorded.accept(at:0.44659,interval:0.1,capturedAt:0.41687),"Frame 340 keeps its full slot")
        check(recorded.supplementalDeadline(at:0.49708,capturedAt:0.45387) != nil,"Frame 341 keeps its supplemental slot")
        recorded.submittedSupplemental()
        check(recorded.accept(at:0.54849,interval:0.1,capturedAt:0.49187),"Frame 342 keeps its full slot")
        check(recorded.supplementalDeadline(at:0.579,capturedAt:0.52887) != nil,"Intermediate exposure is eligible while 341 delivery is outstanding")
        check(recorded.supplementalDeadline(at:0.601,capturedAt:0.54687) != nil,"Failed capture preparation left the later exposure eligible")
        recorded.submittedSupplemental()
        check(recorded.accept(at:0.65613,interval:0.1,capturedAt:0.62187),"Intermediate exposure leaves frame 343 on its original cadence")
        check(0.69294>0.49187+0.190 && 0.69294<0.52887+0.190,
              "Modeled intermediate exposure covers the late 343 receipt without extending the 190 ms window")

        var rechecking=CameraProcessingCadence()
        check(rechecking.accept(at:1.044,interval:0.1,capturedAt:1.017),"Recheck phase starts with primary")
        check(rechecking.supplementalDeadline(at:1.066,capturedAt:1.036)==nil,"Ordinary route waits for spacing")
        check(rechecking.supplementalDeadline(at:1.066,capturedAt:1.036,recheck:true) != nil,
              "Uncertain hand can prioritize the next distinct exposure")
        check(rechecking.supplementalDeadline(at:1.066,capturedAt:1.017,recheck:true)==nil &&
              rechecking.supplementalDeadline(at:1.110,capturedAt:1.078,recheck:true)==nil,
              "Recheck still requires a distinct exposure and keeps the primary reserve")

        let folder=URL(fileURLWithPath:"PhysicalGo/Tests/Fixtures/EdgeStones")
        struct Meta:Decodable {let calibration:BoardCalibration}
        let calibration=try JSONDecoder().decode(Meta.self,from:Data(contentsOf:folder.appendingPathComponent("sample.json"))).calibration
        let source=CGImageSourceCreateWithURL(folder.appendingPathComponent("empty-reference.png") as CFURL,nil)!
        // The camera supplies detached pixels. Decode the fixture before
        // starting any capture clock, keeping both real conversions timed.
        let fixture=CGImageSourceCreateImageAtIndex(source,0,nil)!
        let provider=CGDataProvider(data:fixture.dataProvider!.data!)!
        let image=CGImage(width:fixture.width,height:fixture.height,bitsPerComponent:fixture.bitsPerComponent,
            bitsPerPixel:fixture.bitsPerPixel,bytesPerRow:fixture.bytesPerRow,space:fixture.colorSpace!,
            bitmapInfo:fixture.bitmapInfo,provider:provider,decode:fixture.decode,
            shouldInterpolate:fixture.shouldInterpolate,intent:fixture.renderingIntent)!
        let reference=GrayFrame(image:image)!
        do {
            let lazy=GrayFrame(image:fixture)!
            check(lazy.pixels==reference.pixels && lazy.width==reference.width && lazy.height==reference.height,
                  "Predecoded fixture changed grayscale pixels")
            let equal=reference.withCameraColor { a in lazy.withCameraColor { b in a.elementsEqual(b) } == true }
            check(equal==true,"Predecoded fixture changed camera color")
        }
        let anchor=AutoGridDetector.trackingAnchor(frame:reference,calibration:calibration)!
        let rim=HandBoardBoundary(size:19,vertices:[.init(x:-0.3,y:-0.3),.init(x:18.3,y:-0.3),
            .init(x:18.3,y:18.3),.init(x:-0.3,y:18.3)])!
        let expected=Array(repeating:Occupancy.empty,count:361)
        let output=FileManager.default.temporaryDirectory.appendingPathComponent("SupplementalCameraTest-"+UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:output)}
        let broker=PhysicalLaserFrameBroker(directory:output,qualificationLoss:nil)
        func timestamp(age:Double=0,source:String="cameraPresentation")->CameraFrameTimestamp {
            let now=ProcessInfo.processInfo.systemUptime,wall=Date().timeIntervalSince1970
            return .init(capturedAt:now-age,arrivedAt:now,source:source,presentationSeconds:now-age,capturedAtUnix:wall-age)
        }
        func allocate(_ ts:CameraFrameTimestamp)->PhysicalLaserFrameBroker.Frame {
            broker.frame(capturedAt:ts.capturedAt,timestamp:ts,now:ProcessInfo.processInfo.systemUptime,
                wall:Date().timeIntervalSince1970)
        }
        func ticket(_ frame:PhysicalLaserFrameBroker.Frame)->PhysicalLaserFrameBroker.WorkerTicket {
            broker.workerTicket(frame:frame,cameraID:"offline-fixture",context:"reference",reference:calibration,
                alignmentNeedsRecovery:false)!
        }
        func input(_ photo:CGImage,_ stamp:CameraFrameTimestamp)->CameraAnalysisPipeline.Input {
            .init(target:photo,calibration:calibration,threshold:0.13,reference:reference,
                referenceCalibration:calibration,straighten:false,longAxisRows:false,checkStoneAspect:false,
                previousStoneCount:0,pendingAxis:nil,trackingAnchor:anchor,alignmentExpected:expected,
                checkAlignment:true,trackingState:EstablishedStoneTracker(),trackingExpected:expected,
                trackingContext:"fixture",trackingManualPoints:[],trackingFresh:true,trackingTime:stamp.capturedAt,
                checkHands:true,handTimestampSource:stamp.source,perimeter:.verified(rim),
                originalCaptureUptime:stamp.capturedAt)
        }
        do {
            let epoch=UUID()
            func sample(_ id:UInt64,_ t:Double,_ w:Double)->PhysicalLaserFrameBroker.Frame {
                .init(streamEpoch:epoch,frameID:id,capturedAtUptime:t,arrivedAtUptime:t+0.03,
                      capturedAtUnix:w,timestampSource:"cameraPresentation",presentationSeconds:t)
            }
            let f=sample(3,9.95,99.95)
            let a=sample(2,9.90,99.90)
            typealias Wait=PhysicalLaserFrameBroker.VisionWait
            check(Wait.fresh(a,f,now:10,wall:100),"Fresh wait pair")
            check(!Wait.fresh(a,f,now:10.101,wall:100) && !Wait.fresh(a,f,now:10,wall:100.101),"Both expiry clocks")
            check(!Wait.fresh(f,f,now:10,wall:100) && !Wait.fresh(f,a,now:10,wall:100),"Repeated or reversed pair")
            func budget(_ prior:PhysicalLaserFrameBroker.Frame?,_ now:Double=10,_ wall:Double=100)->Double {
                CameraAnalysisPipeline.poseWindow(now:now,wall:wall,frame:f,prior:prior)
            }
            check(budget(nil)==0.100,"Stationary inference ceiling")
            check(abs(budget(sample(2,9.85,99.84))-0.070)<1e-8,"Wall clock reserve")
            check(abs(budget(sample(2,9.82,99.85))-0.050)<1e-8,"Uptime reserve")
            check(abs(budget(nil,10.14)-0.040)<1e-8,"Own age ignored")
            check(budget(nil,10.20)==0 && budget(nil,10,100.20)==0,"Expired input received work")
            // 458 I, direct frame 59900. The previous capture was already
            // 202.326 ms old at launch. No result from that frame is reused.
            let older=sample(59898,9.7976760417,99.7976744366)
            let current=sample(59900,9.9456427923,99.94564)
            func stationary(_ up:Double,_ unix:Double)->Double {
                CameraAnalysisPipeline.poseWindow(now:10,wall:100,frame:current,prior:older,
                    stationary:.init(uptime:up,unix:unix))
            }
            let base=CameraAnalysisPipeline.poseWindow(now:10,wall:100,frame:current,prior:older)
            check(abs(base-0.0276744366)<1e-8 && base<0.027916542,"Reproduce shortened wait")
            check(abs(stationary(10.129,100.129)-base-0.010)<1e-8,"Bounded stationary collection")
            check(abs(stationary(10.043,100.129)-0.033)<1e-8 &&
                  abs(stationary(10.129,100.043)-0.033)<1e-8,"Both stationary reserves")
            check(stationary(10.036,100.129)==base && stationary(10.129,99)==base &&
                  stationary(.nan,100.129)==base && stationary(10.129,.infinity)==base,"Invalid or short cutoff")
            check(CameraAnalysisPipeline.poseWindow(now:10,wall:100,frame:f,prior:a,
                  stationary:.init(uptime:11,unix:101))==0.100,"Inference limit")
            check(abs(CameraAnalysisPipeline.poseWindow(now:10.14,wall:100,frame:f,prior:a,
                  stationary:.init(uptime:11,unix:101))-0.040)<1e-8,"Own expiry")
            // Replay frame 18309 relative to the original camera epoch.
            var job=input(image,timestamp())
            let capture=641890.0971999174,launch=641890.1309364584
            job.originalCaptureUptime=capture
            job.stationaryHandCapture=sample(18309,capture,100)
            job.priorForScheduling=sample(18308,641890.0041999167,99.907)
            func finish(_ wall:Double=100.034)->Double? {
                CameraAnalysisPipeline.aimingDeadline(job,launch:launch,wall:wall)
            }
            check(finish()==nil,"Ordinary task used aiming budget")
            job.aiming=true
            check(abs(finish()!-launch-0.100)<1e-8 && finish()!>641890.19544925,"Lost on-time approach")
            check(abs(finish(100.100)!-launch-0.042)<1e-8,"Ignored previous wall margin")
            job.priorForScheduling=sample(18308,launch-0.20,99.95)
            check(abs(finish()!-launch-0.035)<1e-8,"Ignored previous uptime margin")
            job.priorForScheduling=nil
            check(finish(100.251)==launch && finish(99.9)==launch,"Invalid clock extended deadline")
            job.originalCaptureUptime=capture+1
            check(finish()==nil,"Changed capture received aiming budget")
            // 478 frame 190. Reconstruct the limiting wall age from
            // the recorded worker budget. Use only this image's result.
            let start190=970080.1176139168,done190=970080.1714032501
            job.originalCaptureUptime=970080.0520665421
            job.stationaryHandCapture=sample(190,970080.0520665421,99.93445)
            let prior190=sample(188,970079.9400664177,100-0.230+0.052451133728)
            job.priorForScheduling=prior190
            let before190=CameraAnalysisPipeline.poseWindow(now:start190,wall:100,
                frame:job.stationaryHandCapture!,prior:prior190)
            let end190=CameraAnalysisPipeline.aimingDeadline(job,launch:start190,wall:100)!
            check(start190+before190<done190 && done190<end190 &&
                  abs(end190-start190-before190-0.005)<1e-8,"Lost slightly delayed direct image")
            job.priorForScheduling=nil
            check(abs(CameraAnalysisPipeline.aimingDeadline(job,launch:start190,wall:100.14)!
                  - start190 - 0.02445)<1e-8,"Aiming spent current frame reserve")
            var work=LatestSafetyWork<Int>()
            let first=work.offer(1,capturedAt:1)!
            var started=[Int]()
            let lifetime=CameraSafetyLane.CheckLifetime {
                if let next=work.finished(first.0) {started.append(next.1)}
            }
            _=work.offer(2,capturedAt:2);_=work.offer(3,capturedAt:3)
            let lost=CameraAnalysisPipeline.CameraSafety(aligned:calibration,handObstructed:nil,
                exposureFailure:false,lightingBlocked:false,poseUnavailable:.poseTimeout)
            lifetime.finishIfTimedOut(lost)
            check(started==[3],"Newest exposure waited on timeout closure retention")
            lifetime.finish()
            check(started==[3],"Check lifetime released twice")
        }
        // Exercise actual asynchronous collection. Joining a completed job
        // after its budget is never permission to use a late clear result.
        for late in [false,true] {
            let stamp=timestamp()
            var value=input(image,stamp)
            value.aiming=true
            value.stationaryHandCapture=allocate(stamp)
            let slot=DispatchSemaphore(value:1)
            let task=CameraAnalysisPipeline.ImagePose(input:value,capture:stamp.capturedAt,
                slot:slot) {_ in
                    Thread.sleep(forTimeInterval:late ? 0.115:0.064)
                    return .init(hands:[])
                }!
            var reason:CameraAnalysisPipeline.AnalysisUnavailable?
            let pose=task.read(image,capture:stamp.capturedAt,calibration:calibration,
                until:.now()+0.200,validBefore:stamp.capturedAt+0.246,unavailable:&reason)
            if late {check(pose==nil && reason == .poseTimeout,"Late inference cleared aiming")}
            else {check(pose?.hands.isEmpty==true && reason==nil,"In-budget aiming result was lost")}
        }
        // A stalled call may keep its own slot. The observer still gets
        // unknown at the deadline and the next job cannot borrow a verdict.
        do {
            let stamp=timestamp()
            var value=input(image,stamp)
            value.aiming=true
            value.stationaryHandCapture=allocate(stamp)
            let slot=DispatchSemaphore(value:1),release=DispatchSemaphore(value:0)
            let job=CameraAnalysisPipeline.ImagePose(input:value,capture:stamp.capturedAt,slot:slot) {_ in
                _=release.wait(timeout:.now()+2)
                return .init(hands:[])
            }!
            let end=job.deadline!
            var reason:CameraAnalysisPipeline.AnalysisUnavailable?
            let wait=max(0,end-ProcessInfo.processInfo.systemUptime)
            let result=job.read(image,capture:stamp.capturedAt,calibration:calibration,
                until:.now()+wait,validBefore:stamp.capturedAt+0.246,unavailable:&reason)
            let returned=ProcessInfo.processInfo.systemUptime
            check(result==nil && reason == .poseTimeout,"Stalled call gave clearance")
            let next=timestamp()
            var newer=input(image,next)
            newer.aiming=true
            newer.stationaryHandCapture=allocate(next)
            let blocked=CameraAnalysisPipeline.ImagePose(input:newer,capture:next.capturedAt,slot:slot) {_ in
                fatalError("Started concurrent Vision work in a busy slot")
            }
            release.signal()
            check(blocked==nil,"Stalled call surrendered slot")
            check(slot.wait(timeout:.now()+1) == .success,"Completed call leaked slot")
            slot.signal() // Balance the test-only wait before destroying this semaphore.
            print("Stalled aiming probe, one newer job blocked, timeout after capture ms",
                  (returned-stamp.capturedAt)*1000,"past deadline ms",(returned-end)*1000)
        }
        // Cold loading is single-flight and has no result channel.
        do {
            let began=DispatchSemaphore(value:0),finish=DispatchSemaphore(value:0)
            let warm=BoardHandDetector.Warmup {
                began.signal()
                return finish.wait(timeout:.now()+2) == .success
            }
            check(warm.start(stream:1),"First connection skipped warmup")
            check(began.wait(timeout:.now()+2) == .success,"No warmup execution")
            check(!warm.start(stream:1) && !warm.start(stream:2),"Duplicate or overlapping initialization")
            finish.signal()
            let until=ProcessInfo.processInfo.systemUptime+2
            var revision=3
            while !warm.start(stream:revision) && ProcessInfo.processInfo.systemUptime<until {
                revision+=1;Thread.sleep(forTimeInterval:0.001)
            }
            check(began.wait(timeout:.now()+1) == .success,"Reconnect could not warm Vision")
            finish.signal()
            check(!warm.start(stream:1),"Retired stream rewarmed Vision")
        }
        // A prepared pose belongs only to this image, broker frame, scope
        // and calibration. A late clear cannot pass even after work finishes.
        do {
            let stamp=timestamp()
            let frame=allocate(stamp)
            var value=input(image,stamp)
            value.stationaryHandCapture=frame
            let slot=DispatchSemaphore(value:0)
            func task(_ pose:HandMotionPose?)->CameraAnalysisPipeline.EarlyPose {
                .init(image:image,frame:frame,grid:calibration,scope:"one",slot:slot,fields:[:],
                      detector:{_,_ in pose})
            }
            var reason:CameraAnalysisPipeline.AnalysisUnavailable?
            let clear=task(.init(hands:[]))
            func read(_ job:CameraAnalysisPipeline.EarlyPose,_ scope:String="one")->HandMotionPose? {
                reason=nil
                return job.read(value,aligned:calibration,scope:scope,until:.now()+0.2,validBefore:frame.capturedAtUptime+0.246,unavailable:&reason)
            }
            check(read(clear)?.hands.isEmpty==true && reason==nil,"Current clear did not join")
            check(read(clear,"two")==nil && reason == .poseFailed,"Cross-scope reuse")
            value.stationaryHandCapture=allocate(timestamp())
            check(read(clear)==nil,"Cross-frame reuse")
            value.stationaryHandCapture=frame
            value.target=image.cropping(to:CGRect(x:0,y:0,width:10,height:10))!
            check(read(clear)==nil,"Wrong image reused pose")
            value.target=image
            check(read(task(nil))==nil && reason == .poseFailed,"Unavailable pose cleared")
            check(clear.read(value,aligned:nil,scope:"one",until:.now()+0.2,validBefore:frame.capturedAtUptime+0.246,unavailable:&reason)==nil &&
                  reason == .poseFailed,"Missing alignment cleared")
            let hand=task(.init(hands:[[.init(id:"finger",x:8,y:8,confidence:1)]]))
            let joinEnd=ProcessInfo.processInfo.systemUptime+0.07
            check(!clear.stillRunning(at:.now()+0.05),"Expected immediate result")
            let collected=clear.completed(value,aligned:calibration,scope:"one",validBefore:joinEnd)
            check(collected?.hands.isEmpty==true,"Ready result lost before outline work")
            check(clear.completed(value,aligned:calibration,scope:"other",validBefore:joinEnd)==nil,"Foreign scope")
            check(clear.completed(value,aligned:nil,scope:"one",validBefore:joinEnd)==nil,"No calibration")
            let slow=CameraAnalysisPipeline.EarlyPose(image:image,frame:frame,grid:calibration,
                scope:"one",slot:slot,fields:[:],detector:{_,_ in
                    Thread.sleep(forTimeInterval:0.111)
                    return .init(hands:[])
                })
            Thread.sleep(forTimeInterval:0.120)
            check(clear.read(value,aligned:calibration,scope:"one",until:.now(),
                validBefore:frame.capturedAtUptime+0.246,unavailable:&reason)?.hands.isEmpty==true,
                "Timely same-frame pose discarded while pixels finished")
            check(clear.read(value,aligned:calibration,scope:"one",until:.now(),
                validBefore:ProcessInfo.processInfo.systemUptime,unavailable:&reason)==nil &&
                reason == .poseTimeout,"Expired worker accepted a negative")
            check(clear.completed(value,aligned:calibration,scope:"one",validBefore:joinEnd)==nil &&
                  collected?.hands.isEmpty==true,"Expired join must not supply another result")
            check(hand.completed(value,aligned:nil,scope:"one",validBefore:joinEnd)?
                  .obstructed(size:19,boundary:rim)==true,"Missed late hand")
            check(slow.completed(value,aligned:calibration,scope:"one",
                  validBefore:frame.capturedAtUptime+0.246)==nil,"Late pose harvested")
            check(read(slow)==nil && reason == .poseTimeout,"Late inference accepted")
            check(read(hand)?.obstructed(size:19,boundary:rim)==true,"Late positive lost its veto")
            check(hand.read(value,aligned:nil,scope:"one",until:.now()+0.2,validBefore:frame.capturedAtUptime+0.246,unavailable:&reason)?
                .obstructed(size:19,boundary:rim)==true,"Failed alignment concealed a hand")
        }
        func safety()throws->PhysicalLaserFrameBroker.SafetyManifest {
            try JSONDecoder().decode(PhysicalLaserFrameBroker.SafetyManifest.self,from:
                Data(contentsOf:output.appendingPathComponent("safety.json")))
        }
        func optical()throws->PhysicalLaserFrameBroker.Manifest {
            try JSONDecoder().decode(PhysicalLaserFrameBroker.Manifest.self,from:
                Data(contentsOf:output.appendingPathComponent("latest.json")))
        }
        let fullStamp=timestamp(age:0.050),fullFrame=allocate(fullStamp),fullTicket=ticket(fullFrame)
        let extraStamp=timestamp(age:0.040),extraFrame=allocate(extraStamp),extraTicket=ticket(extraFrame)
        let mono=extraFrame.capturedAtUptime,wall=extraFrame.capturedAtUnix
        check(extraFrame.freshPresentation(now:mono+0.249,wall:wall+0.249),"Both 249 ms clocks rejected")
        check(!extraFrame.freshPresentation(now:mono+0.250,wall:wall+0.249),"250 ms monotonic age admitted")
        check(!extraFrame.freshPresentation(now:mono+0.249,wall:wall+0.250),"250 ms wall age admitted")
        check(!extraFrame.freshPresentation(now:mono-0.001,wall:wall+0.199),"Future exposure admitted")
        let clear=CameraAnalysisPipeline.CameraSafety(aligned:calibration,handObstructed:false,
            exposureFailure:false,lightingBlocked:false)
        let producer=UUID(),sequence=12
        var liveExtra:PhysicalLaserFrameBroker.SafetyManifest?
        broker.setStationarySafetyPublisher {bytes in
            liveExtra=try? JSONDecoder().decode(PhysicalLaserFrameBroker.SafetyManifest.self,from:bytes)
        }
        broker.offerStationarySafety(image,ticket:extraTicket,evidence:clear,calibration:calibration,
            producer:producer,sequence:sequence,dot:nil)
        broker.flushForTesting()
        check(liveExtra?.frame==extraFrame && liveExtra?.frame.capturedAtUnix==extraStamp.capturedAtUnix,
              "Exposure identity changed")
        check(liveExtra?.producer==producer && liveExtra?.stationaryCueSequence==sequence,"Extra lost its owning request")
        check(!FileManager.default.fileExists(atPath:output.appendingPathComponent("safety.json").path),
              "Extra displaced ordinary safety")
        check(!FileManager.default.fileExists(atPath:output.appendingPathComponent("latest.json").path),"Extra encoded a PNG")
        check(broker.workerTicketIsCurrent(fullTicket),"Extra retired a pending primary verdict")
        broker.offerWorker(image,ticket:fullTicket,evidence:clear)
        broker.flushForTesting()
        let paired=try optical(),stillExtra=try safety()
        check(paired.frame==fullFrame && stillExtra.frame==fullFrame,"Extra changed primary paired safety or PNG")
        check(FileManager.default.fileExists(atPath:output.appendingPathComponent(paired.imageFile).path),"Primary image missing")
        let oldEpoch=broker.streamEpoch
        broker.resetStream()
        liveExtra=nil
        broker.offerStationarySafety(image,ticket:extraTicket,evidence:clear,calibration:calibration,
            producer:producer,sequence:sequence,dot:nil)
        broker.flushForTesting()
        check(liveExtra==nil && broker.streamEpoch != oldEpoch,"Retired safety was relabeled")

        // The real analysis lane runs the usual 1920×1080 grayscale,
        // alignment, lighting and hand-outline code on a photographed board.
        // Pose is deterministic so we can also hold a supplemental Vision job
        // past budget and inject a hazard. This is not a camera/pose benchmark.
        let pending=DispatchSemaphore(value:0),received=DispatchSemaphore(value:0)
        let blockedPose=DispatchSemaphore(value:0),releasePose=DispatchSemaphore(value:0)
        enum PoseMode {case clear,obstructed,blocking}
        let poseLock=NSLock()
        var poseMode=PoseMode.clear
        func setPoseMode(_ mode:PoseMode) {poseLock.lock();poseMode=mode;poseLock.unlock()}
        let blockingHand=(0..<8).map { index in
            HandMotionPose.Point(id:"joint"+String(index),x:8.9+Double(index)*0.1,y:9,confidence:1)
        }
        let pipeline=CameraAnalysisPipeline(handPose:{_,_ -> HandMotionPose? in
            poseLock.lock();let mode=poseMode;poseLock.unlock()
            switch mode {
            case .clear:return .init(hands:[])
            case .obstructed:return .init(hands:[blockingHand])
            case .blocking:
                blockedPose.signal()
                _=releasePose.wait(timeout:.now()+5)
                return .init(hands:[])
            }
        })
        var extraReceived:[PhysicalLaserFrameBroker.Frame]=[]
        var extraVerdicts:[CameraAnalysisPipeline.CameraSafety]=[]
        var ages:[Double]=[]
        var primaryVerdict:CameraAnalysisPipeline.CameraSafety?
        let lane=CameraSafetyLane(pipeline:pipeline,broker:broker,publish:{_,evidence,_,_ in
                primaryVerdict=evidence;pending.signal()
            },
            publishSupplemental:{photo,ticket,evidence,calibration,sequence,done in
                defer {done()}
                extraReceived.append(ticket.frame)
                extraVerdicts.append(evidence)
                ages.append(ProcessInfo.processInfo.systemUptime-ticket.frame.capturedAtUptime)
                let marker=evidence.visionWaitPrior.map {
                    PhysicalLaserFrameBroker.VisionWait(prior:$0,dot:.init(sequence:sequence,
                        referenceFrame:1,referenceUptime:$0.capturedAtUptime-0.01))
                }
                broker.offerStationarySafety(photo,ticket:ticket,evidence:evidence,calibration:calibration,
                    producer:producer,sequence:sequence,dot:nil,visionWait:marker)
                received.signal()
            })
        let templateStamp=timestamp(),template=ticket(allocate(templateStamp))
        lane.install(.init(input:input(image,templateStamp),revision:1,ticket:template,supplementalSequence:sequence))
        func awaitIdle() {pipeline.drainSafetyForTesting()}

        let preparedStamp=timestamp()
        let prepared=lane.prepare(image,timestamp:preparedStamp,supplemental:true)!
        // ImageIO may return the same cached object from the same source.
        let otherSource=CGImageSourceCreateWithURL(folder.appendingPathComponent("empty-reference.png") as CFURL,nil)!
        let duplicate=CGImageSourceCreateImageAtIndex(otherSource,0,nil)!
        check(duplicate !== image,"The negative control must use another CGImage")
        let readDeadline=preparedStamp.capturedAt+CameraFrameTimestamp.safetyMaximumAge
        check(prepared.read(for:duplicate,capture:preparedStamp.capturedAt,before:readDeadline)==nil,
              "Prepared pixels accepted a distinct image with the same contents")
        check(prepared.read(for:image,capture:preparedStamp.capturedAt.nextUp,before:readDeadline)==nil,
              "Prepared pixels accepted a different capture timestamp")
        check(prepared.read(for:image,capture:preparedStamp.capturedAt,before:preparedStamp.capturedAt)==nil,
              "Prepared pixels accepted an expired deadline")
        check(prepared.read(for:image,capture:preparedStamp.capturedAt,before:readDeadline) != nil,
              "Prepared pixels rejected their own image and capture timestamp")

        // Park the ordered queue in a completed primary's delivery callback.
        // This holds it without spending the optional job's analysis budget.
        let primaryEntered=DispatchSemaphore(value:0),unblockPrimary=DispatchSemaphore(value:0)
        let overlapScope="overlap"
        var order:[String]=[]
        func parkPrimary() {
            pipeline.submitPendingSafety(input(image,timestamp()),scope:overlapScope,current:{true},publish:{_ in
                order.append("primary")
                primaryEntered.signal()
                _=unblockPrimary.wait(timeout:.now()+1)
            })
            check(primaryEntered.wait(timeout:.now()+1) == .success,"Primary did not enter its callback")
        }
        parkPrimary()
        setPoseMode(.obstructed)
        let overlapStamp=timestamp()
        var overlapping=input(image,overlapStamp)
        overlapping.preparedSafetyPixels=lane.prepare(image,timestamp:overlapStamp,supplemental:true)
        let overlapDeadline=overlapStamp.capturedAt+0.15
        var currentChecks=0
        var completedHazard:Bool?
        check(pipeline.submitSupplementalSafety(overlapping,scope:overlapScope,deadline:overlapDeadline,current:{
            currentChecks+=1
            if currentChecks==2 {
                // Queue a newer primary after the supplemental analysis has
                // completed, before its result reaches publication.
                setPoseMode(.clear)
                pipeline.submitPendingSafety(input(image,timestamp()),scope:overlapScope,current:{true},
                    publish:{_ in order.append("next primary")})
            }
            return true
        },publish:{evidence,done in
            defer {done()}
            completedHazard=evidence.handObstructed
            order.append("supplemental")
        }),"Optional frame rejected while a previous primary was still in flight")
        check(!pipeline.submitSupplementalSafety(overlapping,scope:overlapScope,deadline:overlapDeadline,
            current:{true},publish:{_,done in order.append("duplicate");done()}),"Duplicate optional exposure entered the pending slot")
        var pendingExposure=overlapping
        let intermediate=timestamp()
        pendingExposure.originalCaptureUptime=intermediate.capturedAt
        pendingExposure.trackingTime=intermediate.capturedAt
        pendingExposure.preparedSafetyPixels=nil
        check(pipeline.submitSupplementalSafety(pendingExposure,scope:overlapScope,deadline:overlapDeadline,
            current:{false},publish:{_,done in order.append("revoked");done()}),
            "Distinct intermediate exposure was dropped behind previous assessment")
        check(!pipeline.canSubmitSupplementalSafety,"Two stored optional exposures exposed another slot")
        unblockPrimary.signal()
        awaitIdle()
        awaitIdle() // The first drain can precede the primary enqueued by current().
        check(currentChecks>=2,"No completed supplemental assessment within original budget, checks=\(currentChecks)")
        check(completedHazard==true && order==["primary","supplemental","next primary"],
              "Completed supplemental hazard was lost or delivered out of exposure order: \(order)")

        parkPrimary()
        let cancelledStamp=timestamp()
        let cancelled=lane.submitSupplemental(image,timestamp:cancelledStamp,deadline:cancelledStamp.capturedAt+0.15,
            prepared:lane.prepare(image,timestamp:cancelledStamp,supplemental:true))
        check(cancelled != nil,"Optional frame could not queue ahead of reset")
        broker.resetStream()
        unblockPrimary.signal()
        awaitIdle()
        check(extraReceived.isEmpty && !lane.canSubmitSupplemental,"Retired optional frame reached delivery")
        let newTemplateStamp=timestamp()
        lane.install(.init(input:input(image,newTemplateStamp),revision:2,ticket:ticket(allocate(newTemplateStamp)),
            supplementalSequence:sequence))

        // Seed history through the same production primary route.
        for _ in 0..<12 {
            lane.submit(image,timestamp:timestamp())
            check(pending.wait(timeout:.now()+2) == .success,"Primary history failed to publish")
            awaitIdle()
            if primaryVerdict?.lightweightHeartbeat==true && primaryVerdict?.handObstructed==false {break}
            Thread.sleep(forTimeInterval:0.045)
        }
        check(primaryVerdict?.handObstructed==false,"Primary fixture never established hand history")
        do {
            broker.flushForTesting()
            let previous=try optical(), stamp=timestamp()
            let target=VerifiedDotMonitor.Target(source:"ai",session:UUID(),moveNumber:7,size:19,
                row:8,col:3,black:true,decisionReceivedAtUnix:stamp.capturedAtUnix!)
            var candidate=ticket(allocate(stamp))
            candidate.approachSequence=9
            func configure(_ revision:Int=2) {
                lane.install(.init(input:input(image,stamp),revision:revision,ticket:candidate,supplementalSequence:nil))
            }
            configure()
            check(lane.idleApproach==nil,"Approach without point identity")
            let hint=VerifiedDotMonitor.Scope(target:target,sequence:9,epoch:broker.streamEpoch,context:"reference")
            broker.scheduleApproach(.init(target:target,sequence:9,epoch:oldEpoch,context:"reference"))
            check(lane.requestedApproach==nil,"Old epoch scheduled another approach")
            broker.scheduleApproach(.init(target:target,sequence:9,epoch:broker.streamEpoch,context:"foreign"))
            check(lane.requestedApproach==nil,"Foreign context scheduled another approach")
            broker.scheduleApproach(hint)
            check(lane.requestedApproach==hint && lane.idleApproach==nil,
                  "Scheduling before ticket refresh cannot qualify extra publication")
            broker.scheduleApproach(nil)
            check(lane.requestedApproach==nil,"Retired scheduling hint")
            candidate.placementScope=hint
            configure()
            guard let extra=lane.idleApproach else {fatalError("No spare slot during ordinary aiming")}
            configure(3)
            check(lane.submit(image,timestamp:timestamp(),extra:extra)==nil,"Accepted changed configuration")
            candidate.approachSequence=10
            configure()
            check(lane.idleApproach==nil,"Accepted changed request")
            candidate.approachSequence=9
            candidate.stationaryCueSequence=9
            configure()
            check(lane.idleApproach==nil,"Stationary cue used approach route")
            candidate.stationaryCueSequence=nil
            configure()
            check(lane.submit(image,timestamp:timestamp(source:"arrival"),extra:extra)==nil,"Accepted arrival clock")
            parkPrimary()
            check(lane.idleApproach==nil,"Busy safety lane admitted extra work")
            unblockPrimary.signal()
            awaitIdle()
            Thread.sleep(forTimeInterval:0.040)
            // parkPrimary used a different history scope. The next exposure
            // must withhold clearance before new same-scope history is ready.
            let cold=lane.submit(image,timestamp:timestamp(),extra:extra)
            check(cold != nil && pending.wait(timeout:.now()+2) == .success,"Cold result missing")
            awaitIdle()
            broker.flushForTesting()
            let first=try safety()
            check(first.frame==cold && first.handObstructed==nil,"Unknown hand history cleared approach")
            for _ in 0..<12 {
                Thread.sleep(forTimeInterval:0.045)
                lane.submit(image,timestamp:timestamp())
                check(pending.wait(timeout:.now()+2) == .success,"Lost regular frame")
                awaitIdle()
                if primaryVerdict?.handObstructed==false {break}
            }
            check(primaryVerdict?.handObstructed==false,"No same-scope history")
            broker.flushForTesting()
            let prior=try optical()
            check(prior.frame != previous.frame,"Regular image missing")
            Thread.sleep(forTimeInterval:0.080)
            let exposure=timestamp(age:0.040)
            let result=lane.submit(image,timestamp:exposure,prepared:lane.prepare(image,timestamp:exposure,supplemental:true),extra:extra)
            check(result != nil && pending.wait(timeout:.now()+2) == .success,"Approach delivery missing")
            awaitIdle()
            broker.flushForTesting()
            let plain=try safety(), unchanged=try optical()
            check(plain.frame==result && plain.frame.capturedAtUptime==exposure.capturedAt,"Reused exposure")
            print("Approach hand",plain.handObstructed as Any,"aligned",plain.alignmentValid,"dot",plain.stationaryDot as Any,"trace",primaryVerdict!.handTraceFields)
            check(plain.handObstructed==false && plain.alignmentValid && plain.stationaryDot==nil,"Approach skipped checks")
            check(unchanged.frame==prior.frame,"Extra approach exposure published optical image")
            print("Approach exposure to safety readback ms \((ProcessInfo.processInfo.systemUptime-exposure.capturedAt)*1000)")
            setPoseMode(.obstructed)
            Thread.sleep(forTimeInterval:0.040)
            let intrusion=lane.submit(image,timestamp:timestamp(),extra:extra)
            check(intrusion != nil && pending.wait(timeout:.now()+2) == .success,"Lost approach hazard")
            awaitIdle()
            broker.flushForTesting()
            let hazard=try safety()
            check(hazard.frame==intrusion && hazard.handObstructed==true,"Approach concealed hand")
            setPoseMode(.clear)
            lane.install(.init(input:input(image,newTemplateStamp),revision:2,ticket:ticket(allocate(timestamp())),
                supplementalSequence:sequence))
        }
        // After a real obstruction the held-cue fixture needs a new clear
        // reference. Do not treat a synthetic hand withdrawal as proof.
        for _ in 0..<16 {
            Thread.sleep(forTimeInterval:0.050)
            lane.submit(image,timestamp:timestamp())
            check(pending.wait(timeout:.now()+2) == .success,"Lost post-hand primary")
            awaitIdle()
            if primaryVerdict?.handObstructed==false {break}
        }
        check(primaryVerdict?.handObstructed==false,"Hand withdrawal never requalified")
        func supplemental(_ photo:CGImage,prepare:Bool=true)->PhysicalLaserFrameBroker.Frame? {
            let stamp=timestamp(age:0.040)
            let deadline=ProcessInfo.processInfo.systemUptime+0.052
            // Match CameraCapture's early conversion for the paced jobs.
            // Charge preparation to the same deadline and preserve the
            // unprepared overload exercise below.
            let pixels=prepare ? lane.prepare(photo,timestamp:stamp,supplemental:true):nil
            return lane.submitSupplemental(photo,timestamp:stamp,deadline:deadline,prepared:pixels)
        }
        broker.flushForTesting()
        let previousOptical=try optical()
        Thread.sleep(forTimeInterval:0.045)
        var completed=0
        for _ in 0..<20 {
            guard let frame=supplemental(image,prepare:false) else {continue}
            awaitIdle()
            if received.wait(timeout:.now()) == .success {
                completed+=1
                check(extraReceived.last==frame,"Supplemental verdict changed exposure")
                let verdict=extraVerdicts.last!
                if verdict.handObstructed==false {
                    check(verdict.lightweightHeartbeat && verdict.lightingBlocked==false,
                          "Clear view skipped a normal safety check")
                } else {
                    check(verdict.handObstructed==nil && verdict.poseUnavailable != nil,
                          "Clear fixture produced an unexpected hazard: \(verdict.handTraceFields)")
                }
            }
        }
        let validCount=extraVerdicts.filter {$0.handObstructed==false && $0.lightingBlocked==false}.count
        check(validCount>0,"No supplemental clear analysis fit its budget")
        broker.flushForTesting()
        let unchanged=try optical()
        check(unchanged.frame.frameID>=previousOptical.frame.frameID &&
              !extraReceived.contains(unchanged.frame),"Supplemental analysis changed optical provenance")
        print("Fixture qualified clear jobs \(validCount)/20, completed verdicts \(completed)/20, capture age ms min \(ages.min()!*1000), max \(ages.max()!*1000)")
        // The burst above deliberately overloads the optional slots. A
        // timed-out worker may still be using one. Give each subsequent
        // injection its own camera period, and check the intervening primary
        // path instead of assuming the optional lane is free in a tight loop.
        // A long optional-only burst can outlast the 650 ms primary
        // history. Re-establish real primary clearance between exercises.
        // The following twenty interleaved checks still get one attempt each.
        for _ in 0..<5 {
            Thread.sleep(forTimeInterval:0.050)
            let stamp=timestamp(age:0.040)
            check(lane.submit(image,timestamp:stamp) != nil && pending.wait(timeout:.now()+1) == .success,
                  "Missing primary after supplemental overload")
            awaitIdle()
            if primaryVerdict?.handObstructed==false {break}
        }
        check(primaryVerdict?.handObstructed==false,"Primary history did not recover after overload")
        let start=ProcessInfo.processInfo.systemUptime
        func until(_ t:Double) {
            let delay=t-ProcessInfo.processInfo.systemUptime
            if delay>0 {Thread.sleep(forTimeInterval:delay)}
        }
        var paced=0
        for period in 1...20 {
            let due=start+Double(period)*0.1
            until(due)
            let primaryStamp=timestamp(age:0.040)
            let original=lane.submit(image,timestamp:primaryStamp,
                prepared:lane.prepare(image,timestamp:primaryStamp,supplemental:false))
            check(original != nil && pending.wait(timeout:.now()+1) == .success,"Lost primary during interleave")
            awaitIdle()
            if primaryVerdict?.handObstructed != false {
                print("Missing primary",period,"age ms",
                      1000*(ProcessInfo.processInfo.systemUptime-primaryStamp.capturedAt),
                      primaryVerdict?.handTraceFields ?? [:])
                _=PhysicalLatencyTrace.shared?.waitForTesting()
            }
            check(primaryVerdict?.handObstructed==false,"Interleaved primary lost its clear view")
            until(due+0.04)
            if let extra=supplemental(image) {
                awaitIdle()
                if received.wait(timeout:.now()) == .success {
                    check(extraReceived.last==extra && extraVerdicts.last?.handObstructed==false,
                          "Interleaved clear exposure lost identity or clearance")
                    paced+=1
                }
            }
        }
        check(paced>0,"No interleaved clearance fit the budget")
        print("Interleaved primary 20/20, clear supplemental \(paced)/20")
        until(start+2.145)
        setPoseMode(.obstructed)
        check(supplemental(image) != nil,"Hazard exposure was not admitted")
        awaitIdle()
        let hazardDelivered=received.wait(timeout:.now()) == .success
        _=PhysicalLatencyTrace.shared?.waitForTesting() // Retain the failing stages.
        check(hazardDelivered && extraVerdicts.last?.handObstructed==true,
              "Supplemental hazard missing: delivered=\(hazardDelivered), hand=\(String(describing:extraVerdicts.last?.handObstructed)), fields=\(String(describing:extraVerdicts.last?.handTraceFields))")
        // This timed-out inference must release dispatch before the next primary,
        // while its own Vision slot stays busy. The primary still sees its pose.
        until(start+2.245)
        setPoseMode(.blocking)
        check(supplemental(image) != nil,"Slow exposure was not admitted")
        check(blockedPose.wait(timeout:.now()+1) == .success,"Injected optional pose did not start")
        setPoseMode(.clear)
        awaitIdle()
        _=received.wait(timeout:.now()) // A timely unknown verdict is allowed.
        check(!lane.canSubmitSupplemental,"Blocked optional pose allowed another capture")
        lane.submit(image,timestamp:timestamp())
        check(pending.wait(timeout:.now()+1) == .success,"Slow optional Vision starved the primary")
        awaitIdle()
        releasePose.signal()
        broker.flushForTesting()
        let newest=try safety()
        check(newest.frame==((try? optical())?.frame) && newest.handObstructed==false,
              "Primary did not regain same-pixel safety after optional overload")
        // Exercise the direct camera lane with a fixed photographed scene,
        // an actual Vision worker deadline, then a second missed exposure.
        do {
            let ctx=CGContext(data:nil,width:1920,height:1080,bitsPerComponent:8,bytesPerRow:7680,
                space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedFirst.rawValue |
                    CGBitmapInfo.byteOrder32Little.rawValue)!
            ctx.draw(image,in:CGRect(x:0,y:0,width:1920,height:1080))
            let photo=ctx.makeImage()!,base=GrayFrame(image:photo,includeColor:true,retainCameraSource:true)!
            let stamp=timestamp(),origin=allocate(stamp)
            var fixedTicket=ticket(origin)
            let target=VerifiedDotMonitor.Target(source:"ai",session:UUID(),moveNumber:9,size:19,
                row:8,col:3,black:true,decisionReceivedAtUnix:stamp.capturedAtUnix!)
            fixedTicket.placementScope = .init(target:target,sequence:sequence,epoch:broker.streamEpoch,context:"reference")
            let scene=StationaryScene(image:base,grid:calibration,epoch:broker.streamEpoch,frameID:origin.frameID,
                captured:origin.capturedAtUptime,revision:24,sequence:sequence)!
            var fixed=input(photo,stamp)
            fixed.inspection = .init(scene:scene)
            fixed.adaptiveDeparture=true
            fixed.reference=base
            var config=CameraSafetyLane.Configuration(input:fixed,revision:24,ticket:fixedTicket,supplementalSequence:sequence)
            config.admitClear={_,evidence,current,finish in
                check(current(),"Lost stationary ticket")
                primaryVerdict=evidence
                finish()
                pending.signal()
            }
            lane.install(config)
            func establish() -> PhysicalLaserFrameBroker.Frame {
                var prior:PhysicalLaserFrameBroker.Frame?
                for _ in 0..<12 {
                Thread.sleep(forTimeInterval:0.045)
                    prior=lane.submit(photo,timestamp:timestamp())
                    check(pending.wait(timeout:.now()+2) == .success,"Missing stationary primary")
                    awaitIdle()
                    if primaryVerdict?.handObstructed==false && primaryVerdict?.usedDirectSamples==true {break}
                }
                check(primaryVerdict?.handObstructed==false && primaryVerdict?.poseReliable==true &&
                      primaryVerdict?.heartbeatDetail=="stationary_scene","No authenticated anchor: "+String(describing:primaryVerdict?.handTraceFields))
                return prior!
            }
            // An opening still requires the grid fit on each frame. Before
            // this repair that requirement rejected every nominated scene.
            var opening=config
            opening.input.printedGridCheck = .required
            lane.install(opening)
            _=establish()
            check(primaryVerdict?.requiresPrintedGrid==true && primaryVerdict?.printedGrid != nil &&
                  primaryVerdict?.brokerCalibration != nil && primaryVerdict?.usedDirectSamples==true,
                  "Opening failed independent same-exposure grid check: "+String(describing:primaryVerdict?.handTraceFields))
            check(lane.idleStationary==nil,"Sparse opening must not switch to a supplemental-only fit")
            lane.install(config)
            // Exercise the actual direct safety pipeline on an intervening
            // exposure. Only the full safety verdict can reach the witness.
            _=establish()
            broker.flushForTesting()
            let refreshScope=lane.idleStationary!
            let other=CameraSafetyLane.StationaryScope(epoch:refreshScope.epoch,
                revision:refreshScope.revision,sequence:refreshScope.sequence+1,
                placement:refreshScope.placement,anchor:refreshScope.anchor)
            check(lane.submit(photo,timestamp:timestamp(),refresh:other)==nil,"Foreign cue accepted")
            func refresh(_ hand:Bool) throws {
                broker.flushForTesting()
                let bulkBefore=try optical()
                setPoseMode(hand ? .obstructed:.clear)
                Thread.sleep(forTimeInterval:0.050)
                let fresh=timestamp()
                let pixels=lane.prepare(photo,timestamp:fresh,supplemental:true)
                let sample=lane.submit(photo,timestamp:fresh,prepared:pixels,refresh:refreshScope)
                check(sample != nil && pending.wait(timeout:.now()+2) == .success,"No full refresh")
                awaitIdle()
                broker.flushForTesting()
                let report=try safety(),bulk=try optical()
                check(report.frame==sample && report.handObstructed==hand &&
                      report.frame.capturedAtUptime==fresh.capturedAt,"Full refresh lost original verdict")
                check(report.stationaryCueSequence==nil && report.renewalReference==nil &&
                      report.visionWait==nil && bulk.frame==bulkBefore.frame,"Unexpected supplemental or bulk output")
            }
            try refresh(false)
            let anchor=establish()
            Thread.sleep(forTimeInterval:0.045)
            setPoseMode(.blocking)
            let intermediate=supplemental(photo,prepare:false)
            check(intermediate != nil && blockedPose.wait(timeout:.now()+1) == .success,"No supplemental delay")
            awaitIdle()
            setPoseMode(.clear)
            releasePose.signal()
            let got=received.wait(timeout:.now()+1) == .success
            let readNow=ProcessInfo.processInfo.systemUptime
            if let sample=intermediate {
                print("Delayed sample",sample.frameID,"delivered",got,"latest",extraReceived.last?.frameID as Any,
                      "prior",anchor.frameID,"wait for",extraVerdicts.last?.visionWaitPrior?.frameID as Any,
                      "prior ms",(readNow-anchor.capturedAtUptime)*1000,"current ms",(readNow-sample.capturedAtUptime)*1000,
                      "both clocks fresh at read",PhysicalLaserFrameBroker.VisionWait.fresh(anchor,sample,now:readNow,wall:PhysicalBridgeClock.now()))
            }
            check(got && extraReceived.last==intermediate &&
                  extraVerdicts.last?.visionWaitPrior==anchor && extraVerdicts.last?.delayedOnly==true,
                  "Missed intermediate delay: "+String(describing:extraVerdicts.last?.handTraceFields))
            broker.flushForTesting()
            check(liveExtra?.visionWait?.prior==anchor && liveExtra?.frame==intermediate &&
                  liveExtra?.handObstructed==nil && liveExtra?.stationaryDot==nil &&
                  liveExtra?.renewalReference==nil,"Unknown became a clear observation on the wire")
            print("Intermediate Vision wait age ms",ages.last!*1000)
            let prior=establish()
            setPoseMode(.blocking)
            Thread.sleep(forTimeInterval:0.020)
            let delayed=lane.submit(photo,timestamp:timestamp())
            check(blockedPose.wait(timeout:.now()+1) == .success,"No delayed job")
            awaitIdle()
            check(received.wait(timeout:.now()+0.25) == .success && extraReceived.last==delayed,
                  "Wait missing: "+String(describing:primaryVerdict?.handTraceFields))
            print("Primary Vision wait age ms",ages.last!*1000)
            let wait=extraVerdicts.last!
            check(wait.visionWaitPrior==prior && wait.delayedOnly && wait.handExit==nil,"Wait cleared hand or lost prior")
            check(wait.surfaceHoldOnly,"Direct stationary image missing surface comparison")
            var failed=wait
            failed.poseUnavailable = .poseFailed
            check(!failed.delayedOnly && !failed.surfaceHoldOnly,"Failed inference qualified")
            failed=wait;failed.possibleBoardShift=true
            check(!failed.delayedOnly && !failed.surfaceHoldOnly,"Movement qualified")
            func variant(_ hand:Bool?,_ blocked:Bool)->CameraAnalysisPipeline.CameraSafety {
                .init(aligned:wait.aligned,handObstructed:hand,exposureFailure:false,lightingBlocked:blocked,
                      lightweightHeartbeat:true,heartbeatDetail:"stationary_scene",poseUnavailable:.poseTimeout,
                      visionWaitPrior:prior,usedDirectSamples:true)
            }
            failed=variant(nil,true)
            check(!failed.delayedOnly,"Shadow qualified")
            failed=variant(true,false)
            check(!failed.delayedOnly,"Hand qualified")
            lane.submit(photo,timestamp:timestamp())
            awaitIdle()
            check(pending.wait(timeout:.now()+1) == .success && primaryVerdict?.visionWaitPrior==nil &&
                  primaryVerdict?.handObstructed==nil,"Chained delay")
            setPoseMode(.clear)
            releasePose.signal();releasePose.signal()
            // A positive hand revokes the stationary reference. Exercise it
            // last so later tests cannot rely on that reference remaining clear.
            try refresh(true)
        }
        lane.invalidate();broker.resetStream()
        check(supplemental(image)==nil,"Retired lane accepted another exposure")
        print("PASS \(checks) supplemental camera safety checks")
    }
}
