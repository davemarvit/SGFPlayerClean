import Foundation

extension StationaryPixels {
    /// Structural evidence for the current exposure only. Never reused as a
    /// reference or as evidence of a clear hand, a dot or an unchanged move.
    struct BoardEdges {
        var reference=0, lost=0, added=0, maxLoss=0, maxAddition=0
        var alignedRimWindows=0, contrastWindows=0, rimSpans=0
        var exteriorCandidates=0, variationTiles=0
        var connectedSpan=0.0,connectedPixels=0
        var regionPixels=0, supportedBands=0, marginReviews=0, unresolvedTile:Int?
        // Keep the other verdict and all original search tiles. A contour
        // must never hide independent evidence of lost edges or a broken rim.
        var contourSearch:(prior:String,seeds:Set<Int>)?
        // Preserve every confirmed loss for the optional second opinion.
        // Overflow is an unconditional veto, never a truncated sample.
        var lossSites=Set<Int>(),unresolvedLoss=false
        var reason="geometry"
        var clear:Bool { reason=="visible" }
    }

    private struct Tile {
        var old=0, missing=0, new=0, added=0
        mutating func merge(_ t:Tile) {
            old+=t.old;missing+=t.missing;new+=t.new;added+=t.added
        }
    }

    // Use the exact projected wood for appearance. Only structural edge
    // measurements need the original three-pixel gradient support outside it.
    func spans(_ p:Perimeter, padding:Double=3)->(rows:[Range<Int>],corners:[(Double,Double)])? {
        guard p.grid.size==p.boundary.size,p.boundary.vertices.count==4 else {return nil}
        let corners=p.boundary.vertices.map { v -> (Double,Double) in
            let q=p.grid.point(col:v.x,row:v.y)
            return (q.x*Double(width-1),q.y*Double(height-1))
        }
        guard corners.allSatisfy({$0.0>=10 && $0.0<Double(width-10) &&
                                   $0.1>=10 && $0.1<Double(height-10)}) else {return nil}
        var left=[Double](repeating:0,count:height),right=[Double](repeating:Double(width-1),count:height)
        for i in 0..<4 {
            let (x,y)=corners[i],b=corners[(i+1)%4],c=corners[(i+2)%4]
            let dx=b.0-x,dy=b.1-y,length=hypot(dx,dy)
            guard length>=100,dx*(c.1-y)-dy*(c.0-x)>10*length else {return nil}
            for row in 0..<height {
                let limit=dx*(Double(row)-y)+padding*length
                if dy>0 {right[row]=min(right[row],x+limit/dy)}
                else if dy<0 {left[row]=max(left[row],x+limit/dy)}
                else if limit<0 {right[row] = -1}
            }
        }
        var spans=[Range<Int>](),area=0
        for row in 0..<height {
            if left[row]>right[row] {spans.append(0..<0);continue}
            let lo=Int(ceil(left[row])),hi=Int(floor(right[row]))+1
            guard lo>=2,hi<=width-2,row>=2,row<height-2 else {return nil}
            spans.append(lo..<hi);area+=hi-lo
        }
        return area>=10000 ? (spans,corners):nil
    }

    /// Compare both directed Sobel maps over the whole playing surface.
    /// A 32 px window on a 16 px stride can detect loss masked by a high
    /// global match rate. Extra contours cannot replace a hidden grid line.
    func boardEdges(from base:StationaryPixels,perimeter:Perimeter,review:Set<Int>,checkContours:Bool=false,remote:Set<Int>=[])->BoardEdges {
        var result=BoardEdges()
        guard width==base.width,height==base.height,let (rows,corners)=spans(perimeter) else {return result}
        let w=width,columns=w/16
        var tiles=[Tile](repeating:Tile(),count:columns*((height+15)/16))
        var old=[Int16](repeating:0,count:count),now=old
        // The Sobel kernel and one-pixel search each need one neighbor.
        // Fill the whole width, including both sides of the wooden rim.
        guard let first=rows.firstIndex(where:{!$0.isEmpty}),
              let last=rows.lastIndex(where:{!$0.isEmpty}) else {return result}
        for i in max(0,first-7)*w..<min(height,last+8)*w {
            old[i]=Int16(base[i]);now[i]=Int16(self[i])
        }
        @inline(__always) func gradient(_ v:[Int16],_ i:Int)->(Int,Int) {
            let a=Int(v[i-w-1]),b=Int(v[i-w+1]),c=Int(v[i+w-1]),d=Int(v[i+w+1])
            return (b-a+d-c+2*(Int(v[i+1])-Int(v[i-1])),
                    c-a+d-b+2*(Int(v[i+w])-Int(v[i-w])))
        }
        @inline(__always) func matches(_ a:(Int,Int),_ b:(Int,Int),_ minimum:Int=100)->Bool {
            let dot=a.0*b.0+a.1*b.1
            return abs(b.0)+abs(b.1)>=minimum && dot>0 && abs(a.0*b.1-a.1*b.0)<=dot
        }
        func nearby(_ a:(Int,Int),_ v:[Int16],_ i:Int,_ minimum:Int=100)->Bool {
            for y in -1...1 {for x in -1...1 where x != 0 || y != 0 {
                if matches(a,gradient(v,i+y*w+x),minimum) {return true}
            }}
            return false
        }
        for y in first...last {
            for x in rows[y] {
                let i=y*w+x,k=y/16*columns+x/16
                let a=gradient(old,i),b=gradient(now,i)
                if abs(a.0)+abs(a.1)>=140 {
                    tiles[k].old+=1
                    if !matches(a,b) && !nearby(a,now,i) {tiles[k].missing+=1}
                }
                if abs(b.0)+abs(b.1)>=140 {
                    tiles[k].new+=1
                    if !matches(b,a) && !nearby(b,old,i) {tiles[k].added+=1}
                }
            }
        }
        // A projected rim is evidence only where its actual detail survives.
        // Require a continuous quiet strip on the wood for the full width
        // of this tile in both images. Never borrow from around a corner.
        func separatedByRim(_ k:Int)->Bool {
            let x=k%columns*16,y=k/columns*16
            for edge in 0..<4 {
                let (u,v)=corners[edge],(r,s)=corners[(edge+1)%4]
                let dx=r-u,dy=s-v,horizontal=abs(dx)>=abs(dy)
                let axis=horizontal ? x:y,across=horizontal ? y:x
                let span=horizontal ? dx:dy,origin=horizontal ? u:v
                let sign=horizontal ? (dx>0 ? -1:1):(dy>0 ? 1:-1)
                let stride=horizontal ? w:1,limit=horizontal ? height:w
                let nearest=sign>0 ? across:across+15
                let far=nearest+sign*15
                var ok=true,run=0
                for a in axis..<axis+16 {
                    let t=(Double(a)-origin)/span
                    let center=horizontal ? v+t*dy:u+t*dx
                    guard (0...1).contains(t),center>=16,center<Double(limit-16),
                          Double(sign)*(Double(nearest)-center) >= -12,
                          Double(sign)*(Double(far)-center) >= 4 else {ok=false;break}
                    let n=Int(center.rounded()),i=horizontal ? n*w+a:a*w+n
                    var count=0,matched=false,added=false
                    for offset in -12...4 {
                        let j=i+sign*stride*offset
                        if rows[j/w].contains(j%w) {
                            // Count a newly visible boundary along the rim.
                            // A single changed sample has no veto.
                            if offset >= -2 && newRimEdge(j,step:sign*stride,from:base) {added=true}
                            count+=1
                        }
                        let before=gradient(old,j),after=gradient(now,j)
                        if abs(before.0)+abs(before.1)>=140 {
                            guard matches(before,after) || nearby(before,now,j) else {ok=false;break}
                            matched=true
                        }
                        if abs(after.0)+abs(after.1)>=140 && !matches(after,before) && !nearby(after,old,j) {
                            ok=false;break
                        }
                    }
                    run=added ? run+1:0
                    if !ok || !matched || count<15 || run>=12 {ok=false;break}
                }
                if ok {return true}
            }
            return false
        }
        // An exterior change can identify where to inspect the wood. It
        // cannot decide the result before loss and occlusion are measured.
        guard review.union(remote).allSatisfy({ tiles.indices.contains($0) }),
              remote.allSatisfy({ perimeter.exterior($0) }) else {return result}
        let uncertainRim=remote.filter { !separatedByRim($0) }
        result.exteriorCandidates=remote.count
        // A highlight can supply most of a window's gradients. Recheck
        // only the failing direction, on the same pixels. All unmatched
        // samples must fit in half a tile and at least 3/4 of the original
        // points must still match at half the strong contrast. Never extend
        // the search radius or substitute neighboring board detail.
        func compactContrast(_ k:Int,_ source:[Int16],_ other:[Int16],_ total:Int)->Bool {
            let x0=(k%columns-1)*16,y0=(k/columns-1)*16
            var left=x0+32,right=x0,top=y0+32,bottom=y0,missing=0
            for y in y0..<min(y0+32,height) {
                for x in rows[y].clamped(to:x0..<x0+32) {
                    let i=y*w+x,a=gradient(source,i)
                    guard abs(a.0)+abs(a.1)>=140 else {continue}
                    let b=gradient(other,i)
                    if matches(a,b) || nearby(a,other,i) {continue}
                    left=min(left,x);right=max(right,x);top=min(top,y);bottom=max(bottom,y)
                    if right-left>=8 || bottom-top>=8 {return false}
                    if !matches(a,b,70) && !nearby(a,other,i,70) {
                        missing+=1
                        if missing*4>total {return false}
                    }
                }
            }
            return true
        }
        // Contrast changes can make an existing rim look entirely new.
        // For an addition alarm, test ALL strong points against one fixed
        // side. The projected line supplies the direction. Allow a thin
        // strip in the exterior guard and require support along its length.
        // A sample on the wood, a corner or a crossing line cannot qualify.
        func alignedExteriorRim(_ k:Int)->Bool {
            let x0=(k%columns-1)*16,y0=(k/columns-1)*16
            let x1=x0+32,y1=min(y0+32,height)
            side: for edge in 0..<4 {
                let (x,y)=corners[edge],end=corners[(edge+1)%4]
                let dx=end.0-x,dy=end.1-y,length=hypot(dx,dy)
                let nx=dy/length,ny = -dx/length
                let alongX=abs(dx)>=abs(dy)
                var low=3.0,high=0.0,lines:UInt32=0
                for j in y0..<y1 {
                    let start=max(x0,rows[j].lowerBound),stop=min(x1,rows[j].upperBound)
                    guard start<stop else {continue}
                    for i in start..<stop {
                        let b=gradient(now,j*w+i)
                        guard abs(b.0)+abs(b.1)>=140 else {continue}
                        let px=Double(i)-x,py=Double(j)-y
                        let distance=nx*px+ny*py
                        let along=nx*py-ny*px
                        guard distance>0,distance<=3,along >= -3,along<=length+3 else {continue side}
                        low=min(low,distance);high=max(high,distance)
                        guard high-low<=2.25 else {continue side}
                        lines |= UInt32(1) << (alongX ? i-x0:j-y0)
                    }
                }
                if lines.nonzeroBitCount>=20 {return true}
            }
            return false
        }
        func lostVisibility(_ k:Int,_ total:Int)->Bool {
            let x0=(k%columns-1)*16,y0=(k/columns-1)*16
            var absent=[Int]()
            for y in y0..<min(y0+32,height) {
                for x in rows[y].clamped(to:x0..<x0+32) {
                    let i=y*w+x,a=gradient(old,i)
                    guard abs(a.0)+abs(a.1)>=140 else {continue}
                    if matches(a,gradient(now,i)) || nearby(a,now,i) {continue}
                    let d=Self.edgeUncertainty*(abs(a.0)>=abs(a.1) ? 1:w)
                    guard x>=3,x<width-3,y>=3,y<height-3 else {result.unresolvedLoss=true;return true}
                    if matches(a,gradient(now,i-d)) || matches(a,gradient(now,i+d)) {continue}
                    absent.append(i)
                }
            }
            guard absent.count*2>total else {return false}
            result.lossSites.formUnion(absent)
            if result.lossSites.count>512 || !uncertainRim.isEmpty {result.unresolvedLoss=true}
            return true
        }
        // Overlapping windows locate work. An addition majority is not a
        // second scene detector. All interior candidates must pass the
        // same connected-boundary and adjacent-region test below.
        var candidates=review.union(uncertainRim)
        var supported=Set<Int>(),loss=false,addition=false
        for k in tiles.indices {
            let t=tiles[k]
            result.reference+=t.old;result.lost+=t.missing;result.added+=t.added
            guard k>=columns,k%columns>0 else {continue}
            var box=t
            box.merge(tiles[k-1]);box.merge(tiles[k-columns]);box.merge(tiles[k-columns-1])
            if box.old>=40 {
                result.maxLoss=max(result.maxLoss,100*box.missing/box.old)
                if !loss || (checkContours && !result.unresolvedLoss),box.missing*2>box.old {
                    if compactContrast(k,old,now,box.old) {result.contrastWindows+=1}
                    else if !checkContours || lostVisibility(k,box.old) {loss=true}
                }
                if !review.isEmpty {
                    for j in [k,k-1,k-columns,k-columns-1] where review.contains(j) {supported.insert(j)}
                }
            }
            if box.new>=40 {
                result.maxAddition=max(result.maxAddition,100*box.added/box.new)
                if box.added*2>box.new {
                    if alignedExteriorRim(k) {result.alignedRimWindows+=1}
                    else if compactContrast(k,now,old,box.new) {result.contrastWindows+=1}
                    else {
                        addition=true
                        if checkContours {candidates.formUnion([k,k-1,k-columns,k-columns-1])}
                    }
                }
            }
        }
        // A sliver of the board can contain a continuous rim but
        // fewer than 40 points in every overlapping window. Require a
        // real crossing of the projected guard, an uninterrupted span
        // in BOTH images and no loss. Allow a few new samples only
        // when the original line still accounts for at least 3/4.
        func intactRim(_ k:Int)->Bool {
            guard (0..<8040).contains(k) else {return false}
            let t=tiles[k]
            guard t.old>=16,t.new>=16,t.missing==0,t.added*4<=t.new else {return false}
            let x=k%columns*16,y=k/columns*16
            var area=0,oldX=0,oldY=0,newX=0,newY=0
            for j in y..<y+16 {
                for i in rows[j].clamped(to:x..<x+16) {
                    let a=gradient(old,j*w+i),b=gradient(now,j*w+i)
                    area+=1
                    if abs(a.0)+abs(a.1)>=140 {oldX |= 1<<(i-x);oldY |= 1<<(j-y)}
                    if abs(b.0)+abs(b.1)>=140 {newX |= 1<<(i-x);newY |= 1<<(j-y)}
                }
            }
            return area<256 && ((oldX & newX)==0xffff || (oldY & newY)==0xffff)
        }
        // A tile entirely outside the wood may graze the exterior
        // guard. Keep a pixel of separation for the gradient kernel.
        // Require a quiet path straight in to matching detail on EVERY
        // scanline. Never look along the rim or across a corner.
        func interiorSupport(_ k:Int,paired:Bool=false)->Bool {
            guard (0..<8040).contains(k) else {return false}
            let x=k%columns*16,y=k/columns*16
            let grazesGuard=(y..<y+16).contains(where:{rows[$0].overlaps(x..<x+16)})
            if grazesGuard || paired {
                let outside=(0..<4).contains { edge in
                    let (u,v)=corners[edge],end=corners[(edge+1)%4]
                    let dx=end.0-u,dy=end.1-v
                    let px=dy>0 ? x:x+15,py=dx>0 ? y+15:y
                    return dy*(Double(px)-u)-dx*(Double(py)-v)>hypot(dx,dy)
                }
                guard outside else {return false}
            }
            for direction in [1,-1,w,-w] {
                let vertical=abs(direction)==w
                let start=(direction>0 ? (vertical ? (y+15)*w+x:y*w+x+15):y*w+x)
                var count=0,previous=0
                for line in 0..<16 {
                    let origin=start+line*(vertical ? 1:w)
                    var gap=0,found=false
                    for n in 1...52 {
                        let i=origin+n*direction
                        guard i>=0,i<self.count,(vertical || i/w==origin/w) else {break}
                        if !rows[i/w].contains(i%w) {
                            if gap>0 || n>=16 {break}
                            continue
                        }
                        if gap==0 {
                            guard line==0 || abs(n-previous)<=1 else {return false}
                            previous=n
                            gap=n
                        }
                        if n-gap>=36 {break}
                        let a=gradient(old,i),b=gradient(now,i)
                        // The first exterior gradient still samples
                        // the changed table pixel. Keep the inward strip
                        // check and every original strong contour.
                        let tableNeighbor=grazesGuard && n==1 && !paired
                        if abs(a.0)+abs(a.1)>=140 || (!tableNeighbor && abs(b.0)+abs(b.1)>=140) {
                            // Don't skip a displaced or obscured contour to
                            // find a more distant match behind it.
                            // For an exterior-only dispute, require the first
                            // strong edge on each line in BOTH views. Check each
                            // strong gradient in the whole band, in both directions.
                            if paired {
                                guard n-gap>=12 else {return false}
                                func retained(_ g:(Int,Int),_ v:[Int16])->Bool {
                                    abs(g.0)+abs(g.1)<140 || matches(g,gradient(v,i)) ||
                                        matches(g,gradient(v,i-direction)) || matches(g,gradient(v,i+direction))
                                }
                                guard retained(a,now),retained(b,old) else {return false}
                                if matches(a,b),matches(b,a) {found=true;count+=1}
                            } else if n-gap>=12,matches(a,b),matches(b,a) {
                                found=true
                                count+=1
                            } else if !found {return false}
                        }
                    }
                    if !found {break}
                    if line==15 && count>=40 {return true}
                }
            }
            return false
        }
        // An appearance window can overlap the acquisition footprint
        // without a single guarded board pixel in the disputed tile. Missing
        // board texture there adds no evidence. Preserve every on-board
        // check and require the independent current-frame exterior review.
        // Strong changes in remote are still checked against a visible rim.
        func backgroundOnly(_ k:Int)->Bool {
            guard checkContours,tiles[k].old==0,tiles[k].new==0 else {return false}
            let x=k%columns*16,y=k/columns*16
            return (y..<y+16).allSatisfy { !rows[$0].overlaps(x..<x+16) }
        }
        // A weak rim and a naturally sparse patch are coverage questions.
        // Use the SAME fixed reference on both flanks and the inward strip
        // of the disputed side. Do not infer visibility from a quiet tile,
        // a different side, a single line, or global registration alone.
        func supportedMargin(_ k:Int,exterior:Bool=false)->Bool {
            guard checkContours, result.reference>=40 else {return false}
            let x=Double(k%columns*16)+7.5,y=Double(k/columns*16)+7.5
            for side in 0..<4 {
                let a=corners[side],b=corners[(side+1)%4]
                let dx=b.0-a.0,dy=b.1-a.1,len=hypot(dx,dy)
                let u=dx/len,v=dy/len
                let depth=(y-a.1)*u-(x-a.0)*v
                let center=(x-a.0)*u+(y-a.1)*v
                let pitch=min(64,Int(len/Double(perimeter.grid.size)))
                guard pitch>=20,depth >= -Double(pitch),depth<=12,center>=Double(pitch),
                      center+Double(pitch)<len else {continue}
                // Preserve the original flank proof only for a tile
                // touching the rim with zero missing gradients. A disputed
                // exterior or noisy tile also needs direct central support.
                let exact = !exterior && abs(depth)<=12 && tiles[k].missing==0
                var left=0,right=0,middle=0,total=0,lost=0,breach=0
                var centralLines=0,obscuredLines=0
                for t in -pitch...pitch {
                    var retained=false,broken=false,expected=false,obscured=false
                    for d in (exact ? 3 : -2)...pitch {
                        let px=Int((a.0+(center+Double(t))*u-Double(d)*v).rounded())
                        let py=Int((a.1+(center+Double(t))*v+Double(d)*u).rounded())
                        guard py>=2,py<height-2,rows[py].contains(px) else {return false}
                        let i=py*w+px,g=gradient(old,i),h=gradient(now,i)
                        // A table tile can never seed an on-board component
                        // by itself. Search the actual inward strip, including
                        // its first grid line, before accepting local support.
                        if abs(t)<=11 {candidates.insert(py/16*columns+px/16)}
                        if !exact,abs(t)<=11,d<=12 {
                            if abs(g.0)+abs(g.1)>=140 && !matches(g,h) && !nearby(g,now,i) {broken=true}
                            if abs(h.0)+abs(h.1)>=140 && !matches(h,g) && !nearby(h,old,i) {broken=true}
                            if d<=2 && newRimEdge(i,step:abs(u)>=abs(v) ? (u>0 ? -w:w):(v>0 ? 1:-1),from:base) {broken=true}
                        }
                        guard d>=3,abs(g.0)+abs(g.1)>=140 else {continue}
                        total+=1
                        expected=true
                        if matches(g,h) || nearby(g,now,i) {retained=true}
                        else {
                            lost+=1
                            let shift=Self.edgeUncertainty*(abs(g.0)>=abs(g.1) ? 1:w)
                            if px<3 || py<3 || px>=w-3 || py>=height-3 ||
                                !(matches(g,gradient(now,i-shift)) || matches(g,gradient(now,i+shift))) {
                                obscured=true
                            }
                        }
                    }
                    // Coverage on the two flanks cannot dilute a localized
                    // break. Count each central sightline once, regardless
                    // of the texture density behind the missing landmark.
                    if abs(t)<=8,expected {
                        centralLines+=1
                        if obscured {obscuredLines+=1}
                    }
                    breach=broken ? breach+1:0
                    if breach>=12 {return false}
                    if retained {
                        if t < -8 {left+=1} else if t>8 {right+=1} else {middle+=1}
                    }
                }
                guard total>=40,lost*4<=total,left>=8,right>=8 else {return false}
                if exact {result.supportedBands+=1;return true}
                guard middle>=8,obscuredLines*4<=centralLines else {return false}
                result.marginReviews+=1
                return true
            }
            return false
        }
        if !checkContours,!uncertainRim.isEmpty {result.reason="rim"}
        else if loss {result.reason="loss"}
        else if addition && !checkContours {result.reason="new_contour"}
        else if !uncertainRim.allSatisfy({ k in
            guard supportedMargin(k,exterior:true) else {result.unresolvedTile=k;return false}
            return true
        }) {result.reason="rim"}
        else if result.reference<40 || !review.subtracting(supported).allSatisfy({ k in
            if intactRim(k) {result.rimSpans+=1;return true}
            if interiorSupport(k) {return true}
            if supportedMargin(k) {return true}
            guard backgroundOnly(k) || interiorSupport(k,paired:true) || separatedByRim(k) else {
                result.unresolvedTile=k;return false
            }
            result.exteriorCandidates+=1
            return true
        }) {result.reason="sparse"}
        else if result.exteriorCandidates>0 {result.reason="exterior_review"}
        else {result.reason="visible"}
        if checkContours, let change=connectedChange(from:base,grid:perimeter.grid,rows:rows,seeds:candidates) {
            result.regionPixels=change.region
            result.connectedSpan=change.span
            result.connectedPixels=change.count
            result.contourSearch=(result.reason,candidates)
            result.reason="contour"
            return result
        }
        return result
    }

}
