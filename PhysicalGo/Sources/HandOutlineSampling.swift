import Foundation

enum HandOutlineSampling {
    // Deferred until the tracker has a plausible removal or broad lighting change.
    static func emptyReference(_ frame:GrayFrame,grid:BoardCalibration)->HandOutlineTracker.EmptyReference {
        .init(id:frame.patchIdentity) {x,y in
            let point=grid.point(col:x,row:y)
            guard let light=frame.patchMean(point),let color=frame.patchColor(point) else {return nil}
            return .init(red:Float(color.red),green:Float(color.green),light:Float(light))
        }
    }

    static func sample(_ frame:BoardPatchSource,calibration:BoardCalibration,observation:BoardObservation?=nil,boundary:HandBoardBoundary?=nil)->HandOutlineFrame {
        let n=Int((Double(calibration.size-1)+2*HandOutlineFrame.margin)*HandOutlineFrame.scale)+1
        var dark=[Int:Float](),outlineDark=[Int:Float]()
        var pixels=[HandOutlineFrame.Pixel]();pixels.reserveCapacity(n*n)
        let polygon=boundary?.vertices.map {vertex -> (Double,Double) in
            let p=calibration.point(col:vertex.x,row:vertex.y)
            return (p.x*Double(frame.width-1),p.y*Double(frame.height-1))
        }
        if let boundary,let polygon {
            // Extrapolated grid points can cross a projective horizon even
            // when all four grid corners are valid. An unavailable wood
            // projection supplies unknown pixels, never fabricated clearance.
            let axes=calibration.projectiveAxes,scale=Double(calibration.size-1)
            let denominators=boundary.vertices.map{1+axes[0].2*$0.x/scale+axes[1].2*$0.y/scale}
            let visible=boundary.size==calibration.size && denominators.allSatisfy{$0.isFinite && $0>1e-8} &&
                polygon.allSatisfy{$0.0.isFinite && $0.1.isFinite && (0...Double(frame.width-1)).contains($0.0) && (0...Double(frame.height-1)).contains($0.1)}
            guard visible else {return .init(width:n,cells:calibration.size,pixels:Array(repeating:.invalid,count:n*n),boundary:boundary)}
        }
        let edges=polygon.map {points in (0..<4).map {i -> (Double,Double,Double) in
            let a=points[i],b=points[(i+1)%4],dx=b.0-a.0,dy=b.1-a.1,length=hypot(dx,dy)
            return (-dy/length,dx/length,(dy*a.0-dx*a.1)/length)
        }}
        func footprintDepth(_ x:Int,_ y:Int)->Double {
            guard let edges else {return .infinity}
            var depth=Double.infinity
            for edge in edges {depth=min(depth,edge.0*Double(x)+edge.1*Double(y)+edge.2)}
            return depth
        }
        func containsPixel(_ x:Int,_ y:Int)->Bool {
            guard let polygon else {return true}
            for i in 0..<4 {
                let a=polygon[i],b=polygon[(i+1)%4]
                if (b.0-a.0)*(Double(y)-a.1)-(b.1-a.1)*(Double(x)-a.0)<0 {return false}
            }
            return true
        }
        for row in 0..<n {for col in 0..<n {
            let x=Double(col)/HandOutlineFrame.scale-HandOutlineFrame.margin
            let y=Double(row)/HandOutlineFrame.scale-HandOutlineFrame.margin
            let point=calibration.point(col:x,row:y)
            guard point.x.isFinite,point.y.isFinite,(0...1).contains(point.x),(0...1).contains(point.y) else {
                pixels.append(.invalid);continue
            }
            if let boundary {
                let interior=boundary.contains(x:x,y:y)
                // Exterior samples are connectivity context only. Partition
                // each actual patch so exterior pixels cannot contaminate an
                // interior foreground sample (or the reverse).
                let depth=footprintDepth(Int((point.x*Double(frame.width-1)).rounded()),Int((point.y*Double(frame.height-1)).rounded()))
                // Most footprints lie wholly on one side. Their furthest 3x3
                // pixel is sqrt(2) from the rounded center; only the narrow
                // boundary band needs per-pixel clipping.
                let wholePatch=(interior && depth>1.414213563) || (!interior && depth < -1.414213563)
                if wholePatch,let light=frame.patchMean(point),let color=frame.patchColor(point) {
                    pixels.append(.init(red:Float(color.red),green:Float(color.green),light:Float(light)))
                } else if !wholePatch,let patch=frame.boundedHandPatch(point,containsPixel:{containsPixel($0,$1)==interior}) {
                    pixels.append(.init(red:Float(patch.color.red),green:Float(patch.color.green),light:Float(patch.light)))
                } else {
                    if interior,let camera=frame as? StationaryPixels,
                       let value=camera.darkPatch(point,containsPixel:{wholePatch || containsPixel($0,$1)}) {
                        dark[pixels.count]=value
                    } else if interior,wholePatch,let gray=frame as? GrayFrame,
                              let light=gray.patchMean(point),light<=0.06 {
                        // Color is unreliable near black. Retain measured
                        // brightness for outline comparison only. A clipped
                        // or missing sample cannot acquire evidence here.
                        outlineDark[pixels.count]=Float(light)
                    }
                    pixels.append(.invalid)
                }
            } else if let light=frame.patchMean(point),let color=frame.patchColor(point) {
                pixels.append(.init(red:Float(color.red),green:Float(color.green),light:Float(light)))
            } else {pixels.append(.invalid)}
        }}
        // Only this frame's independent, confident circular white-stone fits
        // can explain foreground changes. History never supplies these masks.
        let stones=(observation?.footprints ?? []).filter {shape in
            // Outer-line stones can have a less complete fitted outline near
            // the board edge. Require a centered fit and stronger current
            // occupancy evidence there; verifiedWhiteStones still checks the
            // radius and all nine bright, neutral core samples before masking.
            let outer=shape.row==0 || shape.col==0 || shape.row==calibration.size-1 || shape.col==calibration.size-1
            let centered=hypot(shape.center.x-Double(shape.col),shape.center.y-Double(shape.row))<=0.2
            let edgeFit=outer && centered && shape.quality>=0.90 && observation?.readings.contains(where:{
                $0.row==shape.row && $0.col==shape.col && $0.occupancy == .white && $0.confidence>=0.99
            }) == true
            return (shape.quality>=0.95 || edgeFit) && observation?.readings.contains(where:{
                $0.row==shape.row && $0.col==shape.col && $0.occupancy == .white && $0.confidence>=0.95
            }) == true
        }.map {HandOutlineFrame.WhiteStone(x:$0.center.x,y:$0.center.y,radiusX:$0.radiusCol,radiusY:$0.radiusRow)}
        return .init(width:n,cells:calibration.size,pixels:pixels,whiteStones:stones,boundary:boundary,darkLight:dark.isEmpty ? nil:dark,
                     outlineDark:outlineDark.isEmpty ? nil:outlineDark)
    }
}

extension HandOutlineSampling {
    // Match the replay at 1/32 pixel precision. Use the existing camera buffer
    // or rendered color plane without allocating another full-size image.
    static func departureStrip(_ data:UnsafeBufferPointer<UInt8>,width:Int,height:Int,
                               calibration g:BoardCalibration,boundary:HandBoardBoundary,bgra:Bool=false)->DepartureReview.Strip? {
        guard width>=2,height>=2,data.count==width*height*4,g.size==boundary.size else{return nil}
        let corners=boundary.vertices.map{v->(Double,Double) in
            let p=g.point(col:v.x,row:v.y)
            return (p.x*Double(width-1),p.y*Double(height-1))
        }
        var out=[UInt8]();out.reserveCapacity(4096*24)
        for side in 0..<4 {
            let a=corners[side],b=corners[(side+1)%4],dx=b.0-a.0,dy=b.1-a.1
            let length=hypot(dx,dy)
            guard length.isFinite,length>1 else{return nil}
            let nx = -dy/length,ny=dx/length
            for k in 0..<1024 {
                let u=Double(k)/1024
                for offset in [1,2,3,4,-4,-3,-2,-1] {
                    let x=a.0+dx*u+nx*Double(offset),y=a.1+dy*u+ny*Double(offset)
                    guard x>=0,y>=0,x<Double(width-1),y<Double(height-1) else{return nil}
                    let xx=Int((x*32).rounded(.toNearestOrEven)),yy=Int((y*32).rounded(.toNearestOrEven))
                    let col=xx>>5,row=yy>>5,fx=xx&31,fy=yy&31
                    guard col+1<width,row+1<height else{return nil}
                    for c in 0..<3 {
                        let i=(row*width+col)*4+(bgra ? 2-c:c),j=i+width*4
                        let top=(32-fx)*Int(data[i])+fx*Int(data[i+4])
                        let bottom=(32-fx)*Int(data[j])+fx*Int(data[j+4])
                        out.append(UInt8(((32-fy)*top+fy*bottom+512)>>10))
                    }
                }
            }
        }
        return .init(rgb:out)
    }
}
