import Foundation
import CoreGraphics
// Only the detached BGRA camera format is accepted. The provider owns the bytes.
final class StationaryPixels: BoardPatchSource, RimPixels {
    private let storage:CFData
    private let bytes:UnsafeBufferPointer<UInt8>
    func departureStrip(_ g:BoardCalibration,_ b:HandBoardBoundary)->DepartureReview.Strip? {
        HandOutlineSampling.departureStrip(bytes,width:width,height:height,calibration:g,boundary:b,bgra:true)
    }
    // Called only by the one-shot incident writer on its utility queue.
    func diagnosticBytes()->Data { Data(bytes:bytes.baseAddress!,count:count*4) }
    let width:Int,height:Int,count:Int
    init?(_ cg:CGImage) {
        width=cg.width;height=cg.height;count=1920*1080
        guard width==1920,height==1080,cg.bitsPerComponent==8,cg.bitsPerPixel==32,
              cg.bytesPerRow==width*4,cg.alphaInfo == .premultipliedFirst,
              cg.bitmapInfo.contains(.byteOrder32Little),cg.decode==nil,
              let space=cg.colorSpace,CFEqual(space,CGColorSpaceCreateDeviceRGB()),
              let data=cg.dataProvider?.data,
              CFDataGetLength(data)>=count*4,let start=CFDataGetBytePtr(data) else {return nil}
        // Core Image may allocate extra storage after the last tightly packed
        // row. Keep the provider alive and expose only the visible BGRA bytes.
        storage=data
        bytes=UnsafeBufferPointer(start:start,count:count*4)
    }
    // Only for comparing the same registered stationary exposure with
    // its fixed reference. Never published as camera or dot evidence.
    private init(_ data:CFData) {
        width=1920;height=1080;count=1920*1080
        storage=data
        bytes=UnsafeBufferPointer(start:CFDataGetBytePtr(data)!,count:count*4)
    }

    // Estimate the slowly varying *common* brightness change on printed
    // wood. A median across a 96 px square cannot follow a finger-width
    // strip or a stone. Never fit channel gains or align individual edges.
    func lightComparison(from base:StationaryPixels,perimeter:Perimeter)->StationaryPixels? {
        guard let rows=spans(perimeter,padding:0)?.rows else {return nil}
        let pitch=96,cols=20,bands=12
        var field=[Int](repeating:0,count:cols*bands)
        var supported=0
        for by in 0..<bands {for bx in 0..<cols {
            var histogram=[Int](repeating:0,count:49),n=0
            for y in stride(from:by*pitch+3,to:min(height,(by+1)*pitch),by:6) {
                for x in stride(from:bx*pitch+3,to:(bx+1)*pitch,by:6) where rows[y].contains(x) {
                    let i=y*width+x,a=base[i]
                    guard (85...225).contains(a) else {continue}
                    histogram[max(0,min(48,24+a-self[i]))]+=1;n+=1
                }
            }
            guard n>=64 else {continue}
            var run=0
            for k in histogram.indices {
                run+=histogram[k]
                if 2*run>n {
                    field[by*cols+bx]=k-24
                    if abs(k-24)>=6 {supported+=1}
                    break
                }
            }
        }}
        guard supported>=4 else {return nil}
        // A partial square at a sloping edge may have too few samples.
        // Extend only to the adjoining margin. Do not sample the room.
        let raw=field
        for i in raw.indices where raw[i]==0 {
            let y=i/cols,x=i%cols
            guard rows[min(height-1,y*pitch+pitch/2)].contains(x*pitch+pitch/2)==false else {continue}
            let neighbors=[i-1,i+1,i-cols,i+cols].filter { raw.indices.contains($0) && abs($0%cols-x)<=1 && raw[$0] != 0 }
            if !neighbors.isEmpty {field[i]=neighbors.reduce(0){$0+raw[$1]}/neighbors.count}
        }
        let copy=CFDataCreateMutableCopy(nil,0,storage)!
        let dst=CFDataGetMutableBytePtr(copy)!
        for y in 5..<(height-5) {
            let row=rows[y]
            if row.isEmpty {continue}
            let j=max(0,y-pitch/2),r=j/pitch*cols,v=j%pitch
            let lo=max(0,row.lowerBound-5),hi=min(width,row.upperBound+5)
            for x in lo..<hi {
                let t=x-pitch/2
                guard t>=0,t/pitch+1<cols else {return nil}
                let k=r+t/pitch,u=t%pitch
                let a=field[k]*(pitch-u)+field[k+1]*u
                let b=field[k+cols]*(pitch-u)+field[k+cols+1]*u
                let delta=(a*(pitch-v)+b*v)/(pitch*pitch)
                if delta==0 {continue}
                let i=4*(y*width+x)
                for c in 0..<3 {dst[i+c]=UInt8(clamping:Int(bytes[i+c])+delta)}
            }
        }
        return StationaryPixels(copy)
    }

    // Sparse, integer luminance at the actual edge and hand sample coordinates.
    @inline(__always) subscript(_ i:Int)->Int {
        precondition(i>=0 && i<count)
        let k=4*i
        return (29*Int(bytes[k])+150*Int(bytes[k+1])+77*Int(bytes[k+2])+128)>>8
    }
    // Compare the color gradient along an inward normal, not absolute hue.
    // The outer endpoint must be inside the guarded board.
    func newRimEdge(_ i:Int,step:Int,from base:StationaryPixels)->Bool {
        for c in 0..<3 {
            let k=i*4+c,n=(i-step)*4+c
            let current=Int(bytes[k])-Int(bytes[n])
            let old=Int(base.bytes[k])-Int(base.bytes[n])
            if abs(current)>=36 && abs(old)<18 {return true}
        }
        return false
    }
    // A normalized chroma ratio is unstable on dark edges. Check actual
    // intensities and detail on this exact exposure against the original
    // verified lit image. Include the support pixels on BOTH sides of the rim.
    func visibleDetail(from base:StationaryPixels,centers:[Int])->String? {
        guard !centers.isEmpty,centers.count<=64 else {return "area"}
        var samples=0,light=0,red=0,green=0,blue=0
        var sum=0,square=0,other=0,otherSquare=0,product=0
        for center in centers {
            let x=center%width,y=center/width
            guard x>=2,y>=2,x+2<width,y+2<height else {return "bounds"}
            var local=0,r=0,g=0,b=0
            for j in -2...2 {for i in -2...2 {
                let k=center+j*width+i
                let a=base[k],v=self[k],d=abs(a-v)
                guard d<=30 else {return "pixel"}
                sum+=a;square+=a*a;other+=v;otherSquare+=v*v;product+=a*v
                local+=d
                r+=abs(Int(bytes[4*k+2])-Int(base.bytes[4*k+2]))
                g+=abs(Int(bytes[4*k+1])-Int(base.bytes[4*k+1]))
                b+=abs(Int(bytes[4*k])-Int(base.bytes[4*k]))
            }}
            guard local<=25*13 else {return "patch"}
            guard r<=25*25,g<=25*19,b<=25*52 else {return "channel"}
            light+=local;red+=r;green+=g;blue+=b;samples+=25
        }
        guard light<=samples*7,red<=samples*13,green<=samples*10,blue<=samples*25 else {return "color"}
        let aa=square*samples-sum*sum,bb=otherSquare*samples-other*other
        let ab=product*samples-sum*other
        guard min(aa,bb)>=samples*samples*100 else {return "flat"}
        guard Double(ab)>=0.96*sqrt(Double(aa)*Double(bb)),
              10*ab>=8*aa,10*ab<=12*aa else {return "texture"}
        return nil
    }
    // A background pixel beyond the board can change at a sharp
    // rim. First require the original 5x5 proof independently at every
    // board-side center. Then inspect the wider neighborhood on both
    // sides. Neither the outside texture nor an interior average can
    // stand in for missing evidence at the entry.
    func outlineDetail(from base:StationaryPixels,centers:[Int],inside:[Int])->String? {
        guard let reason=originalOutlineDetail(from:base,centers:centers,inside:inside) else {return nil}
        // A sharp rim can produce individual bright differences. Verify
        // the same exposure at the outline's 3x3 sampling scale. A match
        // outside the board must never compensate for missing inside detail.
        guard centers.count<=32,inside.count>=3,inside.count<centers.count else {return reason}
        if let problem=surfaceMismatch(base,inside,boardSide:true) {return reason+"_inside_"+problem}
        if let problem=surfaceMismatch(base,centers,boardSide:false) {return reason+"_joint_"+problem}
        return nil
    }

    private func surfaceMismatch(_ base:StationaryPixels,_ centers:[Int],boardSide:Bool)->String? {
        var xx=0,yy=0,xy=0,sx=0,sy=0,total=0,change=0
        var high=Set<Int>(),jointHigh=0
        var light=0,red=0,green=0,blue=0
        for center in centers {
            let x=center%width,y=center/width
            guard x>=4,y>=4,x+4<width,y+4<height else {return "bounds"}
            var local=0,r=0,g=0,b=0
            for row in -2...2 {for col in -2...2 {
                let k=center+row*width+col
                let d=abs(base[k]-self[k])
                guard d<=(boardSide ? 40:65) else {return "peak"}
                // Adjacent samples can share a camera pixel. Keep every
                // local test but count the same board-side peak only once.
                if d>30 {
                    if boardSide {high.insert(k)} else {jointHigh+=1}
                    if boardSide && high.count>1 {return "area"}
                }
                local+=d
                r+=abs(Int(bytes[4*k+2])-Int(base.bytes[4*k+2]))
                g+=abs(Int(bytes[4*k+1])-Int(base.bytes[4*k+1]))
                b+=abs(Int(bytes[4*k])-Int(base.bytes[4*k]))
            }}
            guard local<=25*(boardSide ? 13:17),r<=25*(boardSide ? 25:28),
                  g<=25*(boardSide ? 19:22),b<=25*40 else {return "patch"}
            light+=local;red+=r;green+=g;blue+=b
            // Include every overlapping footprint, with no pixel exclusions.
            for row in -3...3 {for col in -3...3 {
                var a=0,v=0
                for j in -1...1 {for i in -1...1 {
                    let k=center+(row+j)*width+col+i
                    a+=base[k];v+=self[k]
                }}
                let delta=abs(a-v)
                guard delta<=9*24 else {return "local"}
                change+=delta;total+=1
                sx+=a;sy+=v;xx+=a*a;yy+=v*v;xy+=a*v
            }}
        }
        let n=25*centers.count
        guard boardSide || jointHigh<=n/50,light<=n*7,
              red<=n*14,green<=n*10,blue<=n*20,change<=total*9*5 else {return "area"}
        let aa=total*xx-sx*sx,bb=total*yy-sy*sy,ab=total*xy-sx*sy
        guard min(aa,bb)>=total*total*81*81,
              Double(ab)>0.95*sqrt(Double(aa)*Double(bb)),
              10*ab>=8*aa,10*ab<=12*aa else {return "texture"}
        return nil
    }

    private func originalOutlineDetail(from base:StationaryPixels,centers:[Int],inside:[Int])->String? {
        guard let reason=visibleDetail(from:base,centers:centers) else {return nil}
        guard (reason=="pixel" || reason=="texture" || reason=="flat"),
              centers.count<=32,inside.count>=3,inside.count<centers.count,
              visibleDetail(from:base,centers:inside)==nil else {return reason}
        var light=0,count=0,sum=0,square=0,other=0,otherSquare=0,product=0
        var red=0,green=0,blue=0
        var sl=0,rr=0,gg=0,bbTotal=0
        for center in centers {
            let x=center%width,y=center/width
            guard x>=4,y>=4,x+4<width,y+4<height else {return "rim_bounds"}
            var peak=0,local=0,r=0,g=0,b=0
            var small=0,sr=0,sg=0,sb=0
            for j in -4...4 {for i in -4...4 {
                let k=center+j*width+i
                let a=base[k],v=self[k],d=abs(a-v)
                guard d<=55 else {return "rim_peak"}
                if d>30 {peak+=1}
                local+=d
                sum+=a;square+=a*a;other+=v;otherSquare+=v*v;product+=a*v
                let dr=abs(Int(bytes[4*k+2])-Int(base.bytes[4*k+2]))
                let dg=abs(Int(bytes[4*k+1])-Int(base.bytes[4*k+1]))
                let db=abs(Int(bytes[4*k])-Int(base.bytes[4*k]))
                r+=dr;g+=dg;b+=db
                if abs(i)<=2 && abs(j)<=2 {small+=d;sr+=dr;sg+=dg;sb+=db}
            }}
            guard small<=25*13,sr<=25*25,sg<=25*19,sb<=25*52 else {return "small_patch"}
            guard peak<=3,local<=81*9,r<=81*18,g<=81*13,b<=81*34 else {return "rim_patch"}
            sl+=small;rr+=sr;gg+=sg;bbTotal+=sb
            count+=81;light+=local;red+=r;green+=g;blue+=b
        }
        let n=centers.count*25
        guard sl<=n*7,rr<=n*13,gg<=n*10,bbTotal<=n*25 else {return "small_color"}
        guard light<=count*6,red<=count*13,green<=count*10,blue<=count*25 else {return "rim_color"}
        let aa=square*count-sum*sum,bb=otherSquare*count-other*other
        let ab=product*count-sum*other
        guard min(aa,bb)>=count*count*225,
              Double(ab)>0.96*sqrt(Double(aa)*Double(bb)),
              10*ab>=9*aa,10*ab<=11*aa else {return "rim_detail"}
        return nil
    }


    // Compare a fully measured interior edge against the original lit image.
    // Use the same 3x3 footprint as the outline. Limit individual pixels,
    // each sample, the full area and the change in edge contrast separately.
    func darkEdgeDetail(from base:StationaryPixels,centers:[Int])->String? {
        guard centers.count==25,Set(centers).count==25 else {return "area"}
        var strong=Set<Int>()
        var changed=0,light=0,red=0,green=0,blue=0
        var sx=0,sy=0,xx=0,yy=0,xy=0
        for center in centers {
            let x=center%width,y=center/width
            guard x>=1,y>=1,x+1<width,y+1<height else {return "bounds"}
            var local=0,r=0,g=0,b=0,high=0
            for j in -1...1 {for i in -1...1 {
                let k=center+j*width+i
                let a=base[k],v=self[k],d=abs(a-v)
                if d>60 {
                    strong.insert(k)
                    guard strong.count==1,d<=90,
                          retainedEdge(base,center:center,peak:d) else {return "pixel"}
                }
                if d>30 {high+=1}
                local+=d
                r+=abs(Int(bytes[4*k+2])-Int(base.bytes[4*k+2]))
                g+=abs(Int(bytes[4*k+1])-Int(base.bytes[4*k+1]))
                b+=abs(Int(bytes[4*k])-Int(base.bytes[4*k]))
                sx+=a;sy+=v;xx+=a*a;yy+=v*v;xy+=a*v
            }}
            guard local<=9*33,high<=3,r<=9*40,g<=9*35,b<=9*55 else {return "patch"}
            if local>9*16 {changed+=1}
            light+=local;red+=r;green+=g;blue+=b
        }
        let n=225
        guard changed<=2,light<=n*7,red<=n*13,green<=n*10,blue<=n*25 else {return "color"}
        let aa=n*xx-sx*sx,bb=n*yy-sy*sy,ab=n*xy-sx*sy
        guard min(aa,bb)>=n*n*100,Double(ab)>0.98*sqrt(Double(aa)*Double(bb)),
              10*ab>=9*aa,10*ab<=11*aa else {return "texture"}
        return nil
    }

    // A single high difference on a sharp edge can exceed an absolute
    // cutoff. Require the same edge in BOTH 3x3 observations. A new step,
    // a flat patch or an isolated spike cannot supply the missing contrast.
    // All original local sums, channel bounds and full texture tests follow.
    private func retainedEdge(_ base:StationaryPixels,center:Int,peak:Int)->Bool {
        var sx=0,sy=0,xx=0,yy=0,xy=0
        var lo=255,hi=0,otherLo=255,otherHi=0
        for j in -1...1 {for i in -1...1 {
            let index=center+j*width+i
            let a=base[index],b=self[index]
            lo=min(lo,a);hi=max(hi,a);otherLo=min(otherLo,b);otherHi=max(otherHi,b)
            sx+=a;sy+=b;xx+=a*a;yy+=b*b;xy+=a*b
        }}
        let aa=9*xx-sx*sx,bb=9*yy-sy*sy,ab=9*xy-sx*sy
        return min(hi-lo,otherHi-otherLo)>peak && 2*ab>max(aa,bb)
            && Double(ab)>0.90*sqrt(Double(aa)*Double(bb))
    }

    // Called only for an invalid color sample on a direct camera view.
    // Keep the four-pixel visibility minimum and the actual rim clipping.
    func darkPatch(_ p:ImagePoint,containsPixel:(Int,Int)->Bool)->Float? {
        guard p.x.isFinite,p.y.isFinite,(0...1).contains(p.x),(0...1).contains(p.y) else {return nil}
        let x=Int((p.x*Double(width-1)).rounded()),y=Int((p.y*Double(height-1)).rounded())
        var light=0,total=0,n=0
        for j in max(0,y-1)...min(height-1,y+1){for i in max(0,x-1)...min(width-1,x+1) where containsPixel(i,j) {
            let k=j*width+i
            light+=self[k];total+=Int(bytes[4*k])+Int(bytes[4*k+1])+Int(bytes[4*k+2]);n+=1
        }}
        guard n>=4,Double(total)<=Double(n)*255*0.12 else {return nil}
        return Float(light)/Float(n*255)
    }
    func boundedHandPatch(_ p:ImagePoint,containsPixel:(Int,Int)->Bool)->(light:Double,color:BoardChroma)? {
        guard p.x.isFinite,p.y.isFinite,(0...1).contains(p.x),(0...1).contains(p.y) else {return nil}
        let x=Int((p.x*Double(width-1)).rounded()),y=Int((p.y*Double(height-1)).rounded())
        var light=0,r=0,g=0,b=0,n=0
        for j in max(0,y-1)...min(y+1,height-1){for i in max(0,x-1)...min(x+1,width-1) where containsPixel(i,j) {
            let k=j*width+i
            light+=self[k];b+=Int(bytes[4*k]);g+=Int(bytes[4*k+1]);r+=Int(bytes[4*k+2]);n+=1
        }}
        let total=Double(r+g+b)
        guard n>=4,total>Double(n)*255*0.12 else {return nil}
        return (Double(light)/Double(n*255),.init(red:Double(r)/total-1/3,green:Double(g)/total-1/3))
    }
    func patchMean(_ p:ImagePoint)->Double? {
        // Near-black patches still count towards the exposure veto even
        // when they contain too little color for an outline observation.
        guard p.x.isFinite,p.y.isFinite,(0...1).contains(p.x),(0...1).contains(p.y) else {return nil}
        let x=Int((p.x*Double(width-1)).rounded()), y=Int((p.y*Double(height-1)).rounded())
        var total=0,n=0
        for row in max(0,y-1)...min(height-1,y+1) {
            for col in max(0,x-1)...min(width-1,x+1) {total+=self[row*width+col];n+=1}
        }
        return Double(total)/Double(n*255)
    }
    func patchColor(_ p:ImagePoint)->BoardChroma? {boundedHandPatch(p){_,_ in true}?.color}
    // A local window matters if ANY of its tiles touches the registered
    // footprint, including the original margin. Index each rectangle by its
    // lower right tile. Construct once per fixed scene, outside the hot path.
    struct Footprint {
        private let flags:[UInt8]
        init?(centers:[Int]) {
            let w=120,h=67
            guard !centers.isEmpty else {return nil}
            var mask=[UInt8](repeating:0,count:w*h)
            for i in centers {
                guard i>=0,i<w*h else {return nil}
                let row=i/w,col=i%w
                for j in 0..<min(4,h-row) {
                    for k in 0..<min(4,w-col) {
                        mask[i+w*j+k] |= (j<2 && k<2 ? 3:2)
                    }
                }
            }
            flags=mask
        }
        func touches(_ i:Int,side:Int)->Bool {
            (flags[i] & (side==2 ? 1:2)) != 0
        }
    }
    // Preserve the first local veto and the first excluded window, without
    // saving a camera image or doing another pass over the pixels.
    struct Window {
        let x:Int,y:Int,side:Int,mean:Double
        init(_ i:Int,_ tiles:Int,_ sum:Int) {
            x=(i%120+1-tiles)*16;y=(i/120+1-tiles)*16;side=16*tiles
            mean=Double(sum)/Double(64*tiles*tiles)
        }
    }
    struct Difference {
        let peak:Double,mean:Double,changed:Bool,boardMean:Double
        let veto:Window?,outside:Window?
        var perimeter:Window?=nil
        var boardPeak:Double?=nil
        var edges:BoardEdges?=nil
        var reviewed:Window?=nil
        var woodSamples:Int?=nil
    }
    // The 64-pixel window can straddle the rim. A change on the table
    // should not be attributed to quiet wood. Only the verified stationary
    // path supplies this geometry. Never clip a tile that touches the wood.
    struct Perimeter {
        let grid:BoardCalibration
        let boundary:HandBoardBoundary
        func exterior(_ tile:Int)->Bool {
            guard grid.size==boundary.size,(0..<8040).contains(tile) else {return false}
            let u=tile%120*16,v=tile/120*16
            var possible=15
            for y in [v,v+16] {for x in [u,u+16] {
                let point=ImagePoint(x:Double(x)/1919,y:Double(y)/1079)
                guard let p=grid.gridPoint(for:point),p.x.isFinite,p.y.isFinite else {return false}
                for edge in 0..<4 {
                    if !(boundary.depth(x:p.x,y:p.y,edge:edge) < -0.15) {possible &= ~(1<<edge)}
                }
                if possible==0 {return false}
            }}
            // All four corners must be beyond the same edge and margin.
            return possible != 0
        }

        // A tile inside the calibration margin is normally part of the
        // surface. It can be excluded only beyond a measured, continuous
        // edge in BOTH views, with the inside strip still visible. This
        // does not move the calibration or change the hand boundary.
        func beyondVisibleEdge(_ tile:Int,from base:StationaryPixels,to current:StationaryPixels)->Bool {
            guard grid.size==boundary.size,(0..<8040).contains(tile) else {return false}
            let x=tile%120*16,y=tile/120*16
            let center=grid.point(col:Double(grid.size-1)/2,row:Double(grid.size-1)/2)
            for edge in 0..<4 {
                let a=boundary.vertices[edge],b=boundary.vertices[(edge+1)%4]
                let p=grid.point(col:a.x,row:a.y),q=grid.point(col:b.x,row:b.y)
                let dx=(q.x-p.x)*1919,dy=(q.y-p.y)*1079
                guard dx.isFinite,dy.isFinite,hypot(dx,dy)>16,
                      (0...1).contains(p.x),(0...1).contains(p.y),
                      (0...1).contains(q.x),(0...1).contains(q.y),
                      dx*(center.y-p.y)*1079-dy*(center.x-p.x)*1919>0 else {return false}
                // Scan along the dominant axis. The quadrilateral is wound
                // clockwise in camera coordinates. Normal points OUT.
                let horizontal=abs(dx)>=abs(dy)
                let along=horizontal ? x:y,across=horizontal ? y:x
                let origin=horizontal ? p.x*1919:p.y*1079
                let span=horizontal ? dx:dy
                let normal=horizontal ? (dx>0 ? -1:1):(dy>0 ? 1:-1)
                let start=horizontal ? p.y*1079:p.x*1919
                let rise=horizontal ? dy:dx
                let limit=horizontal ? 1080:1920
                let nearest=normal>0 ? across:across+15
                // Never extrapolate across corners. Check both ends of the
                // tile against the projected edge before reading any pixels.
                let first=(Double(along)-origin)/span,last=(Double(along+15)-origin)/span
                guard min(first,last)>0,max(first,last)<1 else {continue}
                let d0=(Double(nearest)-start-rise*first)*Double(normal)
                let d1=(Double(nearest)-start-rise*last)*Double(normal)
                guard min(d0,d1)>=3,min(d0,d1)<=16 else {continue}
                var polarity=0
                for group in stride(from:along,to:along+16,by:4) {
                    var indices=[Int]()
                    for t in group..<group+4 {
                        let predicted=start+rise*((Double(t)-origin)/span)
                        guard predicted>=12,predicted<Double(limit-12) else {return false}
                        let n=Int(predicted.rounded())
                        indices.append(horizontal ? n*1920+t:t*1920+n)
                    }
                    let step=horizontal ? normal*1920:normal
                    func transition(_ pixels:StationaryPixels)->(Int,Int) {
                        var best=0,offset=0
                        for k in -4...4 {
                            var contrast=0
                            for i in indices {
                                contrast+=pixels[i+k*step]-pixels[i+(k+1)*step]
                            }
                            if abs(contrast)>abs(best) {best=contrast;offset=k}
                        }
                        return (offset,best)
                    }
                    let (before,c0)=transition(base), (now,c1)=transition(current)
                    guard abs(before-now)<=1,abs(c0)>=4*24,abs(c1)>=4*24,c0*c1>0,
                          polarity==0 || polarity*c0>0 else {return false}
                    polarity=c0
                    for i in indices {
                        let n=horizontal ? i/1920:i%1920
                        guard (nearest-n)*normal-max(before,now)>=3 else {return false}
                        // A changed finger-width band reaching onto the wood
                        // must not be explained away by a strong rim.
                        var sum=0
                        for k in 2...7 {
                            let j=(i+(min(before,now)-k)*step)*4
                            var delta=0
                            for c in 0..<3 {
                                delta=max(delta,abs(Int(base.bytes[j+c])-Int(current.bytes[j+c])))
                            }
                            guard delta<=36 else {return false}
                            sum+=delta
                        }
                        guard sum<=6*18 else {return false}
                    }
                }
                return true
            }
            return false
        }

    }
    // Independent coarse edge scan, even when all color windows are quiet.
    // Compare contrast counts in each 8x8 subsample, in both directions.
    // A 2px shift inside a tile can preserve support. A flat cover cannot.
    // This only requests the full resolution test and never clears a veto.
    private func detailTrigger(_ base:StationaryPixels,_ centers:[Int],_ perimeter:Perimeter,rows:[Range<Int>]?)->Int? {
        for k in centers {
            let origin=k/120*16*width+k%120*16+width+1
            var loss=0,gain=0
            @inline(__always) func compare(_ a:Int,_ b:Int) {
                loss += (a>=36 ? 1:0) - (b>=14 ? 1:0)
                gain += (b>=36 ? 1:0) - (a>=14 ? 1:0)
            }
            for y in 0..<8 {
                let start=origin+2*y*width
                var previous=base[start],current=self[start]
                for x in 0..<8 {
                    let i=start+2*x
                    let a=base[i],b=self[i]
                    // A contrast count belongs to the wood only if both
                    // endpoints do. The independent rim profile spans both sides.
                    let inside=rows?[i/width].contains(i%width) ?? true
                    if x>0 && inside && (rows?[i/width].contains(i%width-2) ?? true) {
                        compare(abs(a-previous),abs(b-current))
                    }
                    if y>0 && inside && (rows?[i/width-2].contains(i%width) ?? true) {
                        compare(abs(a-base[i-2*width]),abs(b-self[i-2*width]))
                    }
                    previous=a;current=b
                }
            }
            if max(loss,gain)>=6 && !perimeter.exterior(k) {return k}
        }
        return nil
    }

    // The mean of a whole tile can hide a thin strip of new material.
    // Look for a coherent change of the SAME two channels across an
    // entire 6 x 12 patch. A neutral brightness change cannot supply it.
    // The long centerline must be on the board, so any
    // side samples can extend at most two pixels beyond the rim during
    // fallback. Registered comparisons require every sample on wood.
    private func coherentPatch(_ base:StationaryPixels,_ k:Int,_ perimeter:Perimeter,rows:[Range<Int>]?)->Bool {
        let x=k%120*16+1,y=k/120*16+1
        @inline(__always) func delta(_ i:Int,_ c:Int)->Int {
            Int(bytes[i*4+c])-Int(base.bytes[i*4+c])
        }
        for row in stride(from:y,to:y+16,by:2) {
            for col in stride(from:x,to:x+16,by:2) {
                let start=row*width+col
                let b=delta(start,0),g=delta(start,1),r=delta(start,2)
                guard max(b,g,r)-min(b,g,r)>36 else {continue}
                let high=b>=max(g,r) ? 0:(g>=r ? 1:2)
                let low=b<=min(g,r) ? 0:(g<=r ? 1:2)
                scan: for w in [3,6] {
                    let h=18/w
                    guard col+2*w<=width,row+2*h<=height else {continue}
                    for j in 0..<h {for i in 0..<w {
                        if let rows,!rows[row+2*j].contains(col+2*i) {continue scan}
                        let index=start+2*(j*width+i)
                        if delta(index,high)-delta(index,low)<=36 {continue scan}
                    }}
                    for end in [0,10] {
                        let u=col+(w==3 ? 2:end),v=row+(w==3 ? end:2)
                        let center=ImagePoint(x:Double(u)/1919,y:Double(v)/1079)
                        guard let p=perimeter.grid.gridPoint(for:center),
                              perimeter.boundary.contains(x:p.x,y:p.y) else {continue scan}
                    }
                    return true
                }
            }
        }
        return false
    }

    // Count unique pixel locations, not B/G/R hits or repeated visits.
    // A Sobel boundary may be multiple pixels thick. Pixel support and
    // physical extent are separate requirements.
    private static let minimumConnectedPixels=50
    private static let minimumSpanCells=0.30

    // Local uncertainty is measured against the observed reference, never
    // the projected rim. This is a fixed allowance for edge localization,
    // not permission to move the board, the camera, the dot or the anchor.
    static let edgeUncertainty=2

    // Compare before/after edges on the calibrated wood. Hue is useful
    // when luminance alone hides an outline. A channel delta by itself
    // cannot contribute even one pixel to a component.
    func connectedChange(from base:StationaryPixels, grid:BoardCalibration,
                         rows:[Range<Int>], seeds:Set<Int>,
                         acceptInterior:(([Int])->Bool)?=nil) -> (span:Double,count:Int,region:Int)? {
        guard !seeds.isEmpty else {return nil}
        precondition(base.width==width && base.height==height && rows.count==height)
        // The caller clips Sobel support and its one-pixel search to a
        // two-pixel inset. Accept a weaker edge at its old location than
        // the strength needed to introduce a new one.
        let w=width, stride=w*4
        @inline(__always) func gradient(_ p:StationaryPixels,_ i:Int,_ c:Int)->(Int,Int) {
            let b=p.bytes,k=i*4+c
            let a=Int(b[k-stride-4]),d=Int(b[k-stride+4])
            let e=Int(b[k+stride-4]),f=Int(b[k+stride+4])
            return (d-a+f-e+2*(Int(b[k+4])-Int(b[k-4])),
                    e-a+f-d+2*(Int(b[k+stride])-Int(b[k-stride])))
        }
        @inline(__always) func missing(_ g:(Int,Int),_ other:StationaryPixels,_ i:Int,_ c:Int)->Bool {
            guard abs(g.0)+abs(g.1)>=96 else {return false}
            for dy in -1...1 {for dx in -1...1 {
                let h=gradient(other,i+w*dy+dx,c)
                let dot=g.0*h.0+g.1*h.1
                if abs(h.0)+abs(h.1)>=68 && dot>0 && abs(g.0*h.1-g.1*h.0)<=dot {return false}
            }}
            return true
        }
        // A changed gradient is only a search seed. Look for replacement
        // on one side of this very boundary. Require material support in
        // depth as well as along it. A delta on the opposite side discounts
        // a shared illumination change. Never pool other islands or colors.
        func region(_ i:Int)->Int {
            let x=i%w,y=i/w
            guard x>=4,y>=4,x<w-4,y<height-4 else {return 0}
            for c in 0..<3 {
                let a=gradient(base,i,c),b=gradient(self,i,c)
                for before in [true,false] {
                    let g=before ? a:b,other=before ? self:base
                    guard missing(g,other,i,c) else {continue}
                    let step=abs(g.0)>=abs(g.1) ? 1:w
                    let along=step==1 ? w:1
                    let radius=Self.edgeUncertainty
                    let axis=step==1 ? g.0:g.1
                    // Suppress sub-tolerance matches along the edge normal.
                    if [-radius,radius].contains(where:{ offset in
                        let h=gradient(other,i+offset*step,c)
                        let dot=g.0*h.0+g.1*h.1
                        return abs(h.0)+abs(h.1)>=68 && dot>0 && abs(g.0*h.1-g.1*h.0)<=dot
                    }) {continue}
                    for sign in [-1,1] {
                        let direction=(axis>0 ? 1:-1)*sign*(before ? -1:1)
                        var support=0
                        var low=255,high=0,minimum=255,maximum = -255
                        for depth in 1...radius+1 {
                            var hits=0
                            for t in -2...3 {
                                let j=i+t*along+sign*depth*step
                                let k=i+t*along-sign*depth*step
                                guard rows[j/w].contains(j%w) else {continue}
                                let u=4*j+c,v=4*k+c
                                let inside=direction*(Int(bytes[u])-Int(base.bytes[u]))
                                let outside=direction*(Int(bytes[v])-Int(base.bytes[v]))
                                if inside>=10 && inside-outside>=10 {
                                    hits+=1
                                    let intensity=Int(base.bytes[u])
                                    low=min(low,intensity);high=max(high,intensity)
                                    minimum=min(minimum,inside);maximum=max(maximum,inside)
                                }
                            }
                            if hits<4 {support=0;break}
                            support+=hits
                        }
                        // An intact high-contrast pattern is positive evidence
                        // against replacement under a common lighting offset.
                        // A flat surface cannot supply this explanation.
                        if high-low>=24 && maximum-minimum<=4 {continue}
                        if support>=15 {return support}
                    }
                }
            }
            return 0
        }
        // Grow beyond tile boundaries. Inspect each pixel at most once,
        // including neighbors that fail the gradient test.
        var seen=[UInt8](repeating:0,count:count)
        var queue=[Int]()
        func visit(_ x:Int,_ y:Int) {
            guard y>=2,y<height-2,x>=2,x<w-2,rows[y].contains(x) else {return}
            let i=y*w+x
            guard seen[i]==0 else {return}
            seen[i]=1
            for c in 0..<3 {
                let a=gradient(base,i,c),b=gradient(self,i,c)
                if missing(a,self,i,c) || missing(b,base,i,c) {queue.append(i);return}
            }
        }
        func position(_ x:Int,_ y:Int)->ImagePoint? {
            grid.gridPoint(for:.init(x:Double(x)/Double(w-1),y:Double(y)/Double(height-1)))
        }
        for k in seeds.sorted() {
            let sx=k%120*16,sy=k/120*16
            for y in sy-2..<sy+18 {for x in sx-2..<sx+18 {
                queue.removeAll(keepingCapacity:true)
                visit(x,y)
                guard !queue.isEmpty else {continue}
                var x0=x,x1=x,y0=y,y1=y,n=0,checked=0
                var alarm:(Double,Int,Int)?
                var firstPatch:(x:Int,y:Int,support:Int)?
                while n<queue.count {
                    let q=queue[n],u=q%w,v=q/w
                    x0=min(x0,u);x1=max(x1,u);y0=min(y0,v);y1=max(y1,v);n+=1
                    // A chain of isolated speckles cannot add up across
                    // separate components. Use local grid units at both ends.
                    if alarm==nil,n>=Self.minimumConnectedPixels && (n==queue.count || n%16==0),
                       let a=position(x0,y0),let b=position(x1,y1) {
                        let span=hypot(b.x-a.x,b.y-a.y)
                        if span>=Self.minimumSpanCells {
                            while checked<n {
                                let area=region(queue[checked])
                                let pixel=queue[checked]
                                checked+=1
                                guard area>0 else {continue}
                                let px=pixel%w,py=pixel/w
                                // One little patch on a long edge is not a
                                // region. Require non-overlapping evidence
                                // distributed along this same component.
                                guard let initial=firstPatch else {
                                    firstPatch=(px,py,area)
                                    continue
                                }
                                guard max(abs(px-initial.x),abs(py-initial.y))>=7,
                                      let c=position(initial.x,initial.y),let d=position(px,py),
                                      hypot(c.x-d.x,c.y-d.y)>=Self.minimumSpanCells/2 else {continue}
                                guard acceptInterior != nil else {return (span,n,area+initial.support)}
                                // Finish the whole component. A prefix inside
                                // a stone must never excuse a continuing edge.
                                alarm=(span,n,area+initial.support)
                                break
                            }
                        }
                    }
                    if let alarm,n>512 {return alarm}
                    for j in v-1...v+1 {for i in u-1...u+1 {visit(i,j)}}
                }
                if let alarm,acceptInterior?(queue) != true {return alarm}
            }}
        }
        return nil
    }

    // Read samples directly in each 16x16 tile across the whole view.
    // Check all color channels to retain changes of hue at the same brightness.
    func difference(_ base:StationaryPixels,centers:[Int],footprint:Footprint?=nil,perimeter:Perimeter?=nil,registered:Bool=false)->Difference {
        let calibrated=perimeter != nil && footprint != nil && width==1920 && height==1080
        let rows = registered && calibrated ? perimeter.flatMap { spans($0,padding:0)?.rows } : nil
        if registered && calibrated && rows==nil {
            return Difference(peak:0,mean:0,changed:true,boardMean:0,veto:nil,outside:nil)
        }
        var samples=0
        // Do not combine different channels or bright and dark sides
        // of an existing stone. At the existing edge uncertainty, require
        // a new value beyond the local reference range on the wood.
        func extendedChange(_ x:Int,_ y:Int,_ rows:[Range<Int>])->Bool {
            var horizontal:UInt64=0,vertical:UInt64=0
            for j in stride(from:y+1,to:y+16,by:2) {
                for i in stride(from:x+1,to:x+16,by:2) where rows[j].contains(i) {
                    let offset=(j*width+i)*4
                    channel: for c in 0..<3 {
                        let value=Int(bytes[offset+c])
                        let delta=value-Int(base.bytes[offset+c])
                        guard abs(delta)>36 else {continue}
                        let radius=Self.edgeUncertainty
                        for r in j-radius...j+radius {
                            for q in i-radius...i+radius where rows[r].contains(q) {
                                let d=value-Int(base.bytes[(r*width+q)*4+c])
                                if (delta>0 ? d:-d)<=24 {continue channel}
                            }
                        }
                        let shift=(c+(delta>0 ? 3:0))*8
                        horizontal |= 1<<(shift+(i-x)/2)
                        vertical |= 1<<(shift+(j-y)/2)
                    }
                }
            }
            for shift in stride(from:0,to:48,by:8) {
                let a=(horizontal>>shift)&255,b=(vertical>>shift)&255
                for mask:UInt64 in [0x3f,0x7e,0xfc] {
                    if (a & mask)==mask || (b & mask)==mask {return true}
                }
            }
            return false
        }
        var extended=Set<Int>()
        var sums=[Int](),luminance=[Int]()
        sums.reserveCapacity(8160);luminance.reserveCapacity(8160)
        let columns=width/16
        var peak=0,total=0
        for y in stride(from:0,through:height-16,by:16) {
            for x in stride(from:0,through:width-16,by:16) {
                var sum=0,gray=0,n=0
                var changedRows=0,changedColumns=0
                for j in stride(from:y+1,to:y+16,by:2) {
                    let span=rows?[j] ?? 0..<width
                    // Keep the sampling lattice fixed across sloping edges.
                    let first=max(x+1,span.lowerBound|1),end=min(x+16,span.upperBound)
                    if first>=end {continue}
                    for i in stride(from:first,to:end,by:2) {
                        n+=1
                        let offset=j*width+i
                        gray+=abs(self[offset]-base[offset])
                        let k=offset*4
                        let delta=max(abs(Int(bytes[k])-Int(base.bytes[k])),
                                      abs(Int(bytes[k+1])-Int(base.bytes[k+1])),
                                      abs(Int(bytes[k+2])-Int(base.bytes[k+2])))
                        sum+=delta
                        if rows != nil && delta>36 {
                            changedRows |= 1<<((j-y)/2)
                            changedColumns |= 1<<((i-x)/2)
                        }
                    }
                }
                // A narrow crossing can disappear in a tile average. A
                // change spanning six sampled rows or columns on wood
                // requests the full connected contour and region checks.
                // This includes sloping runs and never requires a change
                // on the table. Scattered points alone cannot prove entry.
                if let rows,max(changedRows.nonzeroBitCount,changedColumns.nonzeroBitCount)>=6,
                   extendedChange(x,y,rows) {
                    extended.insert(sums.count)
                }
                luminance.append(gray)
                total+=sum;samples+=n
                // Window thresholds use 64 samples per tile. Normalize only
                // partial tiles, so a crossing is not diluted by empty space.
                let score=n==0 ? 0 : (sum*64+n/2)/n
                sums.append(score);peak=max(peak,score)
            }
        }
        // Same spatial support as StationaryScene. Every sampled color
        // channel contributes. Single edges can fluctuate independently.
        // The board-local 8-level threshold was calibrated for brightness.
        // A per-pixel channel maximum counts chroma noise as extra motion.
        // Only unregistered views use room pixels in the broad comparison.
        let wood=rows == nil ? centers.reduce(0) {$0+luminance[$1]} : luminance.reduce(0,+)
        let woodCount=rows == nil ? centers.count*64 : samples
        let broad=wood>8*woodCount || total>8*samples
        var changed = !calibrated && broad
        var veto:Window?,outside:Window?,separated:Window?,candidate:Window?
        var boardPeak:Double?
        var review=extended,remote=Set<Int>()
        if let k=extended.min() {candidate=Window(k,1,sums[k])}
        // Coarse means locate work. Only the uncalibrated acquisition
        // path lacks the perimeter needed to interpret a local change.
        if peak>18*64 {
            for i in sums.indices where i%columns>0 && i>=columns {
                for side in [2,4] where i%columns>=side-1 && i/columns>=side-1 {
                    var area=0
                    for row in 0..<side {for col in 0..<side {area+=sums[i-row*columns-col]}}
                    guard area>(side==2 ? 36:18)*64*side*side else {continue}
                    let window=Window(i,side,area)
                    if footprint?.touches(i,side:side)==false {
                        if outside==nil {outside=window}
                        continue
                    }
                    guard calibrated,let perimeter else {changed=true;veto=window;break}
                    var highest=0
                    for row in 0..<side {for col in 0..<side {
                        let k=i-row*columns-col
                        if perimeter.exterior(k) {
                            if area>24*64*side*side && sums[k]>18*64 {remote.insert(k)}
                            continue
                        }
                        if sums[k]>18*64 {
                            if sums[k]<=52*64 && perimeter.beyondVisibleEdge(k,from:base,to:self) {continue}
                            review.insert(k)
                        }
                        highest=max(highest,sums[k])
                    }}
                    boardPeak=max(boardPeak ?? 0,Double(highest)/64)
                    if highest<=18*64 && separated==nil {separated=window}
                    if candidate==nil && (highest>18*64 || !remote.isEmpty) {candidate=window}
                }
                if changed {break}
            }
        }
        // Concentrated contrast on the playing surface can hide a thin
        // obstruction in a quiet 64px average. Require structural evidence
        // here too. A single bright tile alone cannot identify an object.

        // A disputed background must not mask a separate, compact
        // change on the playing surface. Look only in elevated tiles.
        // Require a dense patch, not scattered high contrast pixels,
        // before requesting the existing color and structure checks.
        func concentrated(_ k:Int)->Bool {
            let origin=k/columns*16*width+k%columns*16+width+1
            var pattern:UInt64=0
            for y in 0..<8 {for x in 0..<8 {
                if let rows,!rows[origin/width+2*y].contains(origin%width+2*x) {continue}
                let i=(origin+2*y*width+2*x)*4
                let b=Int(bytes[i])-Int(base.bytes[i])
                let g=Int(bytes[i+1])-Int(base.bytes[i+1])
                let r=Int(bytes[i+2])-Int(base.bytes[i+2])
                if max(0,b,g,r)-min(0,b,g,r)>36 {pattern |= 1<<(8*y+x)}
            }}
            guard pattern.nonzeroBitCount>=14 else {return false}
            for y in 0...4 {for x in 0...4 {
                if (pattern & (0x0f0f0f0f<<(8*y+x))).nonzeroBitCount>=14 {return true}
            }}
            return false
        }
        if calibrated,peak>18*64,let perimeter {
            for k in centers where sums[k]>36*64 || (sums[k]>18*64 && concentrated(k)) {
                let center=ImagePoint(x:Double(k%columns*16+8)/1919,y:Double(k/columns*16+8)/1079)
                guard let point=perimeter.grid.gridPoint(for:center),
                      perimeter.boundary.contains(x:point.x,y:point.y) else {continue}
                if candidate==nil {candidate=Window(k,1,sums[k])}
                review.insert(k)
            }
        }
        if calibrated,let perimeter {
            for k in centers where sums[k]>=19 && coherentPatch(base,k,perimeter,rows:rows) {
                review.insert(k)
                if candidate==nil {candidate=Window(k,1,sums[k])}
            }
            if candidate==nil,let k=detailTrigger(base,centers,perimeter,rows:rows) {
                candidate=Window(k,1,sums[k])
                review.insert(k)
            }
            if broad && candidate==nil,let k=centers.first {
                candidate=Window(k,1,sums[k])
            }
        }
        var edges:BoardEdges?
        if let candidate,let perimeter {
            var evidence=boardEdges(from:base,perimeter:perimeter,review:review,checkContours:true,remote:remote)
            // Any appearance dispute still requires current Vision, hand
            // outline, entry, intact strip, lighting and independent rim checks.
            if evidence.clear {evidence.reason="variation_review";evidence.variationTiles=review.count}
            edges=evidence
            changed=true
            if evidence.reason != "variation_review" && evidence.reason != "exterior_review" {veto=candidate}
        }
        return Difference(peak:Double(peak)/64,mean:Double(total)/Double(samples),
            changed:changed,boardMean:Double(wood)/Double(woodCount),veto:veto,outside:outside,perimeter:separated,boardPeak:boardPeak,
            edges:edges,reviewed:candidate,woodSamples:rows == nil ? nil:samples)
    }

    // A subpixel change in registration can move a high-contrast stone
    // boundary across a sample. Test one shared one-pixel translation of
    // the fixed reference, never an independent search for each pixel.
    // Call only for fully interior tiles with strong, bidirectional detail.
    func consistentEdgeShift(from base:StationaryPixels,tiles:Set<Int>)->Bool {
        guard !tiles.isEmpty,tiles.count<=16,width==base.width,height==base.height else {return false}
        let columns=width/16
        var original=0
        for k in tiles {
            guard k>=columns,k<columns*(height/16-1),k%columns>0,k%columns<columns-1 else {return false}
            for y in 0..<16 {
                let start=(k/columns*16+y)*width+k%columns*16
                for i in start..<start+16 {original+=abs(self[i]-base[i])}
            }
        }
        guard original>0 else {return false}
        for shift in [-width-1,-width,-width+1,-1,1,width-1,width,width+1] {
            var total=0
            let matches=tiles.allSatisfy { k in
                let start=k/columns*16*width+k%columns*16
                var light=0,color=0,raw=0
                for row in stride(from:0,to:16,by:4) {
                    for col in stride(from:0,to:16,by:4) {
                        var patch=0,tint=0
                        for dy in 0..<4 {
                            let first=start+(row+dy)*width+col
                            for i in first..<first+4 {
                                let j=i+shift
                                let b=Int(bytes[4*i])-Int(base.bytes[4*j])
                                let g=Int(bytes[4*i+1])-Int(base.bytes[4*j+1])
                                let r=Int(bytes[4*i+2])-Int(base.bytes[4*j+2])
                                patch+=max(abs(b),abs(g),abs(r))
                                tint+=max(b,g,r)-min(b,g,r)
                                light+=abs(self[i]-base[j])
                                raw+=abs(self[i]-base[i])
                            }
                        }
                        guard patch<=36*16,tint<=36*16 else {return false}
                        color+=patch
                    }
                }
                total+=light
                return light<=raw && light<=12*256 && color<=24*256
            }
            if matches && 3*total<=2*original {return true}
        }
        return false
    }


}

extension StationaryPixels {
    // A difference at the perimeter starts a search. Only a connected
    // change onto the wood can supply evidence for a new outline.
    struct EntryEvidence {
        var breaks=0,regions=0,area=0,edges=0,lost=0,peakLoss=0
        var reason="quiet"
        var clear:Bool {reason=="quiet" || reason=="visible"}
    }

    func entryEvidence(from base:StationaryPixels,grid:BoardCalibration,boundary:HandBoardBoundary)->EntryEvidence {
        var result=EntryEvidence()
        guard grid.size==boundary.size,boundary.vertices.count==4,
              width==base.width,height==base.height else {result.reason="geometry";return result}
        let corners=boundary.vertices.map { point -> (Double,Double) in
            let p=grid.point(col:point.x,row:point.y)
            return (p.x*Double(width-1),p.y*Double(height-1))
        }
        guard corners.allSatisfy({$0.0>=10 && $0.0<Double(width-10) && $0.1>=10 && $0.1<Double(height-10)}) else {
            result.reason="projection";return result
        }
        let w=width
        @inline(__always) func change(_ i:Int)->Int {
            let k=i*4
            return abs(Int(bytes[k])-Int(base.bytes[k])) +
                abs(Int(bytes[k+1])-Int(base.bytes[k+1])) +
                abs(Int(bytes[k+2])-Int(base.bytes[k+2]))
        }
        var normals=[(Double,Double,Double)](),seeds=[Int]()
        var spacing=0.0
        for side in 0..<4 {
            let a=corners[side],b=corners[(side+1)%4]
            let length=hypot(b.0-a.0,b.1-a.1)
            guard length.isFinite,length>=100,length<2400 else {
                result.reason="projection";return result
            }
            spacing+=length
            let dx=(b.0-a.0)/length,dy=(b.1-a.1)/length
            let nx = -dy,ny=dx
            let c=corners[(side+2)%4]
            guard (c.0-a.0)*nx+(c.1-a.1)*ny>10 else {result.reason="geometry";return result}
            normals.append((nx,ny,-nx*a.0-ny*a.1))
            // Four consecutive camera positions with a change on both sides.
            var run=0
            for t in 0..<Int(length.rounded(.up)) {
                let x=a.0+Double(t)*dx,y=a.1+Double(t)*dy
                var inside=0,outside=0
                for k in 1...4 {
                    let u=Double(k)*nx,v=Double(k)*ny
                    inside+=change(Int((y+v).rounded())*w+Int((x+u).rounded()))
                    outside+=change(Int((y-v).rounded())*w+Int((x-u).rounded()))
                }
                run=min(inside,outside)>=240 ? run+1:0
                if run>=4 {
                    if run==4 {result.breaks+=1}
                    for k in 1...4 {
                        let i=Int((y+Double(k)*ny).rounded())*w+Int((x+Double(k)*nx).rounded())
                        if change(i)>=60 {seeds.append(i);break}
                    }
                }
            }
        }
        guard !seeds.isEmpty else {return result}
        // Adjacent overlapping windows approximately one intersection apart
        // in size. Use the old edge population as denominator. Extra shadow
        // contours cannot count as lost grid detail.
        let step=max(8,Int((spacing/(8*Double(max(1,grid.size)))).rounded()))
        let cols=w/step+3
        let capacity=cols*(height/step+3)
        var seen=[UInt8](repeating:0,count:count)
        var windows=[(samples:Int,edges:Int,lost:Int)](repeating:(0,0,0),count:capacity)
        var used=[Int]()
        @inline(__always) func gradient(_ image:StationaryPixels,_ i:Int)->(Int,Int) {
            let a=image[i-w-1],b=image[i-w+1],c=image[i+w-1],d=image[i+w+1]
            return ((b-a)+(d-c)+2*(image[i+1]-image[i-1]),
                    (c-a)+(d-b)+2*(image[i+w]-image[i-w]))
        }
        @inline(__always) func retained(_ i:Int,_ x:Int,_ y:Int)->Bool {
            for r in -1...1 {for c in -1...1 {
                let (u,v)=gradient(self,i+r*w+c)
                if abs(u)+abs(v)>=100 && x*u+y*v>0 && abs(x*v-y*u)<=x*u+y*v {return true}
            }}
            return false
        }
        var queue=[Int]()
        let offsets=[-w-1,-w,-w+1,-1,1,w-1,w,w+1]
        for start in seeds where seen[start]==0 {
            queue.removeAll(keepingCapacity:true)
            queue.append(start);seen[start]=1
            var cursor=0,edgeCount=0,loss=0
            while cursor<queue.count {
                let i=queue[cursor];cursor+=1
                let x=i%w,y=i/w
                guard x>=3,x<w-3,y>=3,y<height-3 else {result.reason="clipped";return result}
                if !normals.allSatisfy({$0.0*Double(x)+$0.1*Double(y)+$0.2 >= -0.5}) {continue}
                result.area+=1
                // Bounded work. A broad or unresolved change goes to the
                // existing full assessment, never to the clear path.
                if result.area>32768 {result.reason="extent";return result}
                let (gx,gy)=gradient(base,i)
                let edge=abs(gx)+abs(gy)>=140
                let lost=edge && !retained(i,gx,gy)
                if edge {edgeCount+=1}
                if lost {loss+=1}
                let cell=(y/step)*cols+x/step
                for index in [cell,cell+1,cell+cols,cell+cols+1] {
                    if windows[index].samples==0 {used.append(index)}
                    windows[index].samples+=1
                    if edge {windows[index].edges+=1}
                    if lost {windows[index].lost+=1}
                }
                // Cross single-pixel holes. Only originally changed pixels
                // contribute area or gradients. Do not pool separate regions.
                for offset in offsets {
                    let j=i+offset
                    if seen[j]==0 {
                        if change(j)>=60 {seen[j]=1;queue.append(j);continue}
                        seen[j]=2
                    }
                    if seen[j]==2 && seen[j+offset]==0 && change(j+offset)>=60 {
                        seen[j+offset]=1;queue.append(j+offset)
                    }
                }
            }
            result.regions+=1;result.edges+=edgeCount;result.lost+=loss
            for index in used {
                let v=windows[index]
                if v.samples>=step*step && v.edges>=max(20,step*2) {
                    result.peakLoss=max(result.peakLoss,100*v.lost/v.edges)
                }
                windows[index]=(0,0,0)
            }
            used.removeAll(keepingCapacity:true)
            if result.peakLoss>=75 {result.reason="edge_loss";return result}
            if queue.count>=step*step && (edgeCount<step || loss*3>=edgeCount) {
                result.reason="uncertain";return result
            }
        }
        result.reason="visible"
        return result
    }
}

extension StationaryPixels {
    func channelChange(_ i:Int,from base:StationaryPixels)->Int {
        var delta=0
        for c in 0..<3 {delta=max(delta,abs(Int(bytes[4*i+c])-Int(base.bytes[4*i+c])))}
        return delta
    }
    // Predict the common brightness offset from a four-pixel ring, never
    // from the disputed tile. All four sides must support the same shift.
    // Compare raw hue, detail and clipping before crediting any reduction.
    func sharedBrightness(_ k:Int,from base:StationaryPixels,rows:[Range<Int>])->Bool {
        guard rows.count==height,(0..<8040).contains(k) else {return false}
        let x=k%120*16,y=k/120*16
        guard x>=4,y>=4,x+20<=width,y+20<=height else {return false}
        var ring=[[Int]](repeating:[],count:4)
        for j in y-4..<y+20 {
            guard rows[j].contains(x-4),rows[j].contains(x+19) else {return false}
            for i in x-4..<x+20 {
                let side=j<y ? 0:j>=y+16 ? 1:i<x ? 2:i>=x+16 ? 3:4
                if side==4 {continue}
                let q=(j*width+i)*4
                let d=(0..<3).reduce(0) {$0+Int(bytes[q+$1])-Int(base.bytes[q+$1])}
                ring[side].append(d/3)
            }
        }
        let samples=ring.flatMap{$0}.sorted()
        let shift=samples[samples.count/2]
        guard (8...24).contains(abs(shift)),ring.allSatisfy({ side in
            side.filter{abs($0-shift)<=12}.count*4>=side.count*3
        }) else {return false}
        var total=0,residual=0,chroma=0,tails=0,extreme=0
        var blocks=[Int](repeating:0,count:16)
        for j in 0..<16 {for i in 0..<16 {
            let q=((y+j)*width+x+i)*4
            let b=Int(bytes[q])-Int(base.bytes[q]),g=Int(bytes[q+1])-Int(base.bytes[q+1])
            let r=Int(bytes[q+2])-Int(base.bytes[q+2])
            let raw=max(abs(b),abs(g),abs(r)),spread=max(b,g,r)-min(b,g,r)
            let error=max(abs(b-shift),abs(g-shift),abs(r-shift))
            // Allow at most two extreme samples per tile. Adjacent
            // samples across tile boundaries count too. Retain the
            // original channel spread and corrected residual limits.
            if raw>64 {
                extreme+=1
                guard extreme<=2,spread<=24 else {return false}
                for dy in -1...1 {for dx in -1...1 where dx != 0 || dy != 0 {
                    if channelChange(q/4+dy*width+dx,from:base)>64 {return false}
                }}
            }
            guard spread<=36,error<=52,
                (0..<3).allSatisfy({bytes[q+$0]>0 && bytes[q+$0]<255}) else {return false}
            if raw>52 {tails+=1}
            total+=raw;residual+=error;chroma+=spread;blocks[j/4*4+i/4]+=error
        }}
        return total<=36*256 && tails<=8 && chroma<=16*256 && residual<=16*256 &&
            residual*4<=3*total && blocks.allSatisfy{$0<=28*16}
    }
}
