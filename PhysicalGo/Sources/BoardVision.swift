import Foundation
import CoreGraphics

// Image coordinates always run from top-left (0,0) to bottom-right (1,1).
struct ImagePoint: Codable, Equatable {
    var x: Double
    var y: Double
}

struct BoardCalibration: Codable, Equatable {
    let size: Int
    let corners: [ImagePoint] // TL, TR, BR, BL: corner intersections, not wood edges.
    private let h: [Double]

    init?(size: Int, corners: [ImagePoint]) {
        guard [9, 13, 19].contains(size), corners.count == 4,
              corners.allSatisfy({ $0.x.isFinite && $0.y.isFinite && (0...1).contains($0.x) && (0...1).contains($0.y) }) else { return nil }
        // Reject crossed, reversed, tiny and nearly collinear quadrilaterals.
        var area = 0.0
        for i in 0..<4 {
            let a = corners[i], b = corners[(i+1)%4], c = corners[(i+2)%4]
            guard (b.x-a.x)*(c.y-b.y) - (b.y-a.y)*(c.x-b.x) > 0.0005 else { return nil }
            area += a.x*b.y - b.x*a.y
        }
        guard area > 0.04 else { return nil }
        let unit = [(0.0,0.0),(1.0,0.0),(1.0,1.0),(0.0,1.0)]
        var a = [[Double]]()
        for i in 0..<4 {
            let (u,v) = unit[i], p = corners[i]
            a.append([u,v,1,0,0,0,-p.x*u,-p.x*v,p.x])
            a.append([0,0,0,u,v,1,-p.y*u,-p.y*v,p.y])
        }
        for col in 0..<8 {
            let pivot = (col..<8).max { abs(a[$0][col]) < abs(a[$1][col]) }!
            guard abs(a[pivot][col]) > 1e-9 else { return nil }
            a.swapAt(col, pivot)
            let d = a[col][col]
            for j in col...8 { a[col][j] /= d }
            for row in 0..<8 where row != col {
                let f = a[row][col]
                for j in col...8 { a[row][j] -= f*a[col][j] }
            }
        }
        self.size = size; self.corners = corners; self.h = a.map { $0[8] }
    }

    func point(col: Double, row: Double) -> ImagePoint {
        let u = col / Double(size-1), v = row / Double(size-1)
        let d = h[6]*u + h[7]*v + 1
        return ImagePoint(x: (h[0]*u+h[1]*v+h[2])/d, y: (h[3]*u+h[4]*v+h[5])/d)
    }

    /// Columns of the unit-grid homography, in normalized source coordinates.
    var projectiveAxes: [(Double,Double,Double)] { [(h[0],h[3],h[6]),(h[1],h[4],h[7])] }

    /// Inverse of point(col:row:), including the small border outside the grid.
    func gridPoint(for point:ImagePoint)->ImagePoint? {
        guard point.x.isFinite,point.y.isFinite else { return nil }
        let a=h[0]-point.x*h[6],b=h[1]-point.x*h[7],c=point.x-h[2]
        let d=h[3]-point.y*h[6],e=h[4]-point.y*h[7],f=point.y-h[5]
        let determinant=a*e-b*d
        guard abs(determinant)>1e-12 else { return nil }
        let n=Double(size-1)
        return ImagePoint(x:(c*e-b*f)/determinant*n,y:(a*f-c*d)/determinant*n)
    }
}

struct BoardChroma {
    let red: Double
    let green: Double
    var blue: Double { -red-green }
    var magnitude: Double { sqrt(red*red+green*green+blue*blue) }
    // White jade can retain a cool tint instead of becoming fully neutral.
    // Compare against lighting-corrected wood; brightness, covered ink and
    // bounded shape remain separate requirements at the call sites.
    func supportsWhiteStone(comparedTo wood:Self)->Bool {
        let neutral = wood.magnitude-magnitude>0.035 && magnitude<wood.magnitude*0.65
        let cool = magnitude<0.075 && magnitude<wood.magnitude*0.90
            && wood.red-red>0.035 && blue-wood.blue>0.035
        return neutral || cool
    }
    static func + (a:Self,b:Self)->Self { .init(red:a.red+b.red,green:a.green+b.green) }
    static func - (a:Self,b:Self)->Self { .init(red:a.red-b.red,green:a.green-b.green) }
}

/// A current optical sample need not own a rendered recognition image.
protocol BoardPatchSource {
    var width:Int {get}
    var height:Int {get}
    func patchMean(_ p:ImagePoint)->Double?
    func patchColor(_ p:ImagePoint)->BoardChroma?
    func boundedHandPatch(_ p:ImagePoint,containsPixel:(Int,Int)->Bool)->(light:Double,color:BoardChroma)?
}

struct GrayFrame: BoardPatchSource {
    // Only safety acquisition retains the detached source for a possible
    // fixed rim. Transformed frames never inherit this association.
    private(set) var cameraSource:CGImage?
    let width: Int
    let height: Int
    let pixels: [UInt8]
    private let colorBytes: [UInt8]?
    func withCameraColor<T>(_ use:(UnsafeBufferPointer<UInt8>)->T)->T? {colorBytes?.withUnsafeBufferPointer(use)}
    // Copies share an immutable image identity. Pixel transformations construct
    // a new frame, so a prepared reference cannot survive a changed image.
    let patchIdentity = UUID()
    private var preparedPatches: PreparedPatches?
    private struct PreparedPatches {
        let luminance:[UInt16]
        let red:[UInt16]?,green:[UInt16]?,blue:[UInt16]?
    }

    /// Work for an idle/background queue. Store exact integer 3x3 sums, never
    /// recognition results. Calibration and live lighting are still evaluated
    /// on every observation. Limit the optional cache to 32 MiB per reference.
    func preparingPatchSamples() -> GrayFrame {
        preparingPatchSamples(while: {true}) ?? self
    }

    /// Checkpoints can wait for foreground work or return false to discard this attempt.
    func preparingPatchSamples(while shouldContinue:()->Bool) -> GrayFrame? {
        guard shouldContinue() else {return nil}
        guard preparedPatches==nil,pixels.count<=4_194_304 else {return self}
        func sums(_ sample:(Int)->UInt8)->[UInt16]? {
            guard shouldContinue() else {return nil}
            var horizontal=[UInt16](repeating:0,count:pixels.count)
            for y in 0..<height {
                let row=y*width
                var sum=Int(sample(row))+(width>1 ? Int(sample(row+1)):0)
                for start in stride(from:0,to:width,by:1024) {
                    guard shouldContinue() else {return nil}
                    for x in start..<min(start+1024,width) {
                        horizontal[row+x]=UInt16(sum)
                        if x>0 {sum-=Int(sample(row+x-1))}
                        if x+2<width {sum+=Int(sample(row+x+2))}
                    }
                }
            }
            guard shouldContinue() else {return nil}
            var result=[UInt16](repeating:0,count:pixels.count)
            for y in 0..<height {
                for start in stride(from:0,to:width,by:1024) {
                    guard shouldContinue() else {return nil}
                    for x in start..<min(start+1024,width) {
                        let i=y*width+x
                        result[i]=horizontal[i]+(y>0 ? horizontal[i-width]:0)+(y+1<height ? horizontal[i+width]:0)
                    }
                }
            }
            return result
        }
        guard let luminance=sums({pixels[$0]}) else {return nil}
        var red:[UInt16]?,green:[UInt16]?,blue:[UInt16]?
        if let colorBytes {
            guard let r=sums({colorBytes[$0*4]}),let g=sums({colorBytes[$0*4+1]}),
                  let b=sums({colorBytes[$0*4+2]}) else {return nil}
            red=r;green=g;blue=b
        }
        guard shouldContinue() else {return nil}
        var result=self
        result.preparedPatches = .init(luminance:luminance,red:red,green:green,blue:blue)
        return result
    }
    var preparedPatchBytes:Int {
        guard let preparedPatches else {return 0}
        return pixels.count*MemoryLayout<UInt16>.stride*(preparedPatches.red==nil ? 1:4)
    }

    init(width: Int, height: Int, pixels: [UInt8], colorBytes: [UInt8]? = nil) {
        precondition(width > 0 && height > 0 && pixels.count == width*height)
        precondition(colorBytes == nil || colorBytes?.count == width*height*4)
        self.width = width; self.height = height; self.pixels = pixels
        self.colorBytes = colorBytes
    }

    init?(image: CGImage, includeColor: Bool = true, retainCameraSource:Bool = false) {
        let width = image.width, height = image.height
        var bytes = [UInt8](repeating: 0, count: width*height)
        let ok = bytes.withUnsafeMutableBytes { raw -> Bool in
            guard let context = CGContext(data: raw.baseAddress, width: width, height: height,
                bitsPerComponent: 8, bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard ok else { return nil }
        var colors: [UInt8]?
        if includeColor {
            var rgba = [UInt8](repeating:0,count:width*height*4)
            let rendered = rgba.withUnsafeMutableBytes { raw -> Bool in
                let flags = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
                guard let space = CGColorSpace(name:CGColorSpace.sRGB),
                      let context = CGContext(data:raw.baseAddress,width:width,height:height,bitsPerComponent:8,
                        bytesPerRow:width*4,space:space,bitmapInfo:flags) else { return false }
                context.draw(image,in:CGRect(x:0,y:0,width:width,height:height))
                return true
            }
            if rendered { colors = rgba }
        }
        self.init(width: width, height: height, pixels: bytes, colorBytes: colors)
        if retainCameraSource {cameraSource=image}
    }

    /// Only the comparison uses this luminance scale. Camera pixels and the
    /// saved reference stay intact, including chromaticity measurements.
    func scaledLuminance(by gain: Double) -> GrayFrame {
        let lut=(0..<256).map { UInt8(min(255,(Double($0)*gain).rounded())) }
        return GrayFrame(width:width,height:height,pixels:pixels.map { lut[Int($0)] },colorBytes:colorBytes)
    }

    func adjustedLuminance(_ field:LightingCompensation.Field)->GrayFrame {
        var adjusted=pixels
        for row in 0..<height {
            let base=field.constant+field.y*Double(row)/Double(max(1,height-1))
            let step=field.x/Double(max(1,width-1))
            for col in 0..<width {
                let i=row*width+col,gain=max(0.45,min(2.8,base+step*Double(col)))
                adjusted[i]=UInt8(max(0,min(255,(Double(pixels[i])*gain).rounded())))
            }
        }
        return GrayFrame(width:width,height:height,pixels:adjusted,colorBytes:colorBytes)
    }

    func sample(_ p: ImagePoint) -> Double? {
        guard p.x.isFinite, p.y.isFinite, (0...1).contains(p.x), (0...1).contains(p.y) else { return nil }
        let x = min(width-1, Int((p.x*Double(width-1)).rounded()))
        let y = min(height-1, Int((p.y*Double(height-1)).rounded()))
        return Double(pixels[y*width+x])/255
    }

    // Small patches reduce single-pixel noise and sensitivity to subpixel changes.
    // Keep point sampling available for geometry and diagnostic callers.
    func patchMean(_ p: ImagePoint) -> Double? {
        guard p.x.isFinite, p.y.isFinite, (0...1).contains(p.x), (0...1).contains(p.y) else { return nil }
        let x = Int((p.x*Double(width-1)).rounded()), y = Int((p.y*Double(height-1)).rounded())
        if let preparedPatches {
            let count=(min(width-1,x+1)-max(0,x-1)+1)*(min(height-1,y+1)-max(0,y-1)+1)
            return Double(preparedPatches.luminance[y*width+x])/Double(count*255)
        }
        var sum = 0, count = 0
        for row in max(0,y-1)...min(height-1,y+1) { for col in max(0,x-1)...min(width-1,x+1) {
            sum += Int(pixels[row*width+col]); count += 1
        } }
        return Double(sum)/Double(count*255)
    }

    /// Hand-boundary sampling only. The ordinary recognition samplers remain
    /// unchanged; callers partition actual footprints at the wooden surface.
    func boundedHandPatch(_ p:ImagePoint,containsPixel:(Int,Int)->Bool)->(light:Double,color:BoardChroma)? {
        guard let colorBytes,p.x.isFinite,p.y.isFinite,(0...1).contains(p.x),(0...1).contains(p.y) else {return nil}
        let x=Int((p.x*Double(width-1)).rounded()),y=Int((p.y*Double(height-1)).rounded())
        var light=0,red=0,green=0,blue=0,count=0
        for row in max(0,y-1)...min(height-1,y+1) {for col in max(0,x-1)...min(width-1,x+1) where containsPixel(col,row) {
            let i=row*width+col,j=i*4
            light+=Int(pixels[i]);red+=Int(colorBytes[j]);green+=Int(colorBytes[j+1]);blue+=Int(colorBytes[j+2]);count+=1
        }}
        // Four samples permit an actual corner patch but do not turn an almost
        // entirely invisible footprint into a confident color observation.
        guard count>=4 else {return nil}
        let total=Double(red+green+blue)
        guard total>Double(count)*255*0.12 else {return nil}
        return (Double(light)/Double(count*255),BoardChroma(red:Double(red)/total-1.0/3.0,green:Double(green)/total-1.0/3.0))
    }

    func patchColor(_ p: ImagePoint) -> BoardChroma? {
        guard let colorBytes, p.x.isFinite, p.y.isFinite,
              (0...1).contains(p.x), (0...1).contains(p.y) else { return nil }
        let x = Int((p.x*Double(width-1)).rounded()), y = Int((p.y*Double(height-1)).rounded())
        if let preparedPatches,let r=preparedPatches.red,let g=preparedPatches.green,let b=preparedPatches.blue {
            let i=y*width+x,total=Double(Int(r[i])+Int(g[i])+Int(b[i]))
            let count=(min(width-1,x+1)-max(0,x-1)+1)*(min(height-1,y+1)-max(0,y-1)+1)
            guard total>Double(count)*255*0.12 else {return nil}
            return BoardChroma(red:Double(r[i])/total-1.0/3.0,green:Double(g[i])/total-1.0/3.0)
        }
        var red = 0, green = 0, blue = 0, count = 0
        for row in max(0,y-1)...min(height-1,y+1) { for col in max(0,x-1)...min(width-1,x+1) {
            let index = (row*width+col)*4
            red += Int(colorBytes[index]); green += Int(colorBytes[index+1]); blue += Int(colorBytes[index+2]); count += 1
        } }
        let total = Double(red+green+blue)
        guard total > Double(count)*255*0.12 else { return nil } // Dark-pixel chroma is unreliable.
        return BoardChroma(red:Double(red)/total-1.0/3.0,green:Double(green)/total-1.0/3.0)
    }
}

enum Occupancy: String, Codable, CaseIterable {
    case empty, black, white, uncertain
    var stone: Stone? { self == .black ? .black : self == .white ? .white : nil }
    var next: Occupancy {
        switch self { case .uncertain: return .empty; case .empty: return .black; case .black: return .white; case .white: return .uncertain }
    }
}

struct IntersectionReading: Codable, Equatable {
    let row: Int
    let col: Int
    let occupancy: Occupancy
    let confidence: Double // Heuristic separation score, not a probability.
    let delta: Double
}

/// Positive, current-pixel support for an exposed intersection. The reference
/// locates its printed rails; accepted game labels never create this evidence.
struct EmptyCrossingSupport: Codable, Equatable {
    let woodMatches:Int
    let woodSamples:Int
    let railMatches:[Int]
    let railSamples:[Int]
    let innerMatches:Int
    let innerSamples:Int
    var isComplete:Bool {
        guard woodSamples>=16,woodMatches<=woodSamples,
              Double(woodMatches)/Double(woodSamples)>=0.75,
              railMatches.count==2,railSamples.count==2 else {return false}
        return (0..<2).allSatisfy {
            railSamples[$0]>=2 && railMatches[$0]<=railSamples[$0] &&
            Double(railMatches[$0])/Double(railSamples[$0])>=0.75
        }
    }
}

/// A same-image, independently located white body that contaminates a sampled
/// wood window. The producer also checks actual bright pixels inside this body.
struct EmptyCrossingWhiteOccluder: Codable, Equatable {
    let reading:IntersectionReading
    let shape:StoneFootprint
    var maskedPatches:Int=0
    func isLocatedNeighbor(of point:Int,size:Int)->Bool {
        guard size>0,(0..<size*size).contains(point),reading.occupancy == .white,reading.confidence>=0.94,
              shape.quality>=0.94,shape.row==reading.row,shape.col==reading.col,
              (0..<size).contains(shape.row),(0..<size).contains(shape.col),
              shape.row*size+shape.col != point,abs(shape.row-point/size)<=1,abs(shape.col-point%size)<=1,
              (0.36...0.65).contains(shape.radiusCol),(0.36...0.65).contains(shape.radiusRow) else {return false}
        let own=ImagePoint(x:Double(shape.col),y:Double(shape.row))
        let inset=shape.contains(own,padding:-0.08)
        var nearest=shape.quality>=0.95 && reading.confidence>=0.95 && shape.contains(own)
        let ownDistance=hypot(shape.center.x-own.x,shape.center.y-own.y)
        for r in max(0,shape.row-1)...min(size-1,shape.row+1) {
            for c in max(0,shape.col-1)...min(size-1,shape.col+1) where r != shape.row || c != shape.col {
                let other=ImagePoint(x:Double(c),y:Double(r))
                if shape.contains(other,padding:0.08) {return false}
                nearest = nearest && hypot(shape.center.x-other.x,shape.center.y-other.y)-ownDistance>=0.10
            }
        }
        // The existing assignment rule also identifies a strongly fitted disk
        // near its rim when its own crossing is clearly nearest. Keep the wider
        // outside margin above before allowing it to explain another crossing.
        return inset || nearest
    }
}

struct EmptyCrossingEvidence: Codable, Equatable {
    let frameID:UUID
    let referenceID:UUID
    let capturedAt:Double
    let reading:IntersectionReading
    let support:EmptyCrossingSupport
    var whiteOccluders:[EmptyCrossingWhiteOccluder]?=nil
}

struct BoardObservation {
    var readings: [IntersectionReading] {
        didSet {
            // A later label replacement must not inherit pixel proof belonging
            // to the prior reading, even if another transform restores it.
            if !emptyCrossingEvidence.isEmpty {
                let current=Dictionary(readings.map {($0.row*size+$0.col,$0)},uniquingKeysWith: {_,last in last})
                emptyCrossingEvidence=emptyCrossingEvidence.filter {item in
                    current[item.key]==item.value.reading && (item.value.whiteOccluders ?? []).allSatisfy {
                        current[$0.reading.row*size+$0.reading.col]==$0.reading
                    }
                }
            }
        }
    }
    let size: Int
    var notice: String? = nil
    var lightingBlocked = false
    var lightingAdjusted = false
    var lightingField:LightingCompensation.Field? = nil
    var footprints: [StoneFootprint] = [] {
        didSet {emptyCrossingEvidence=emptyCrossingEvidence.filter {item in
            (item.value.whiteOccluders ?? []).allSatisfy {footprints.contains($0.shape)}
        }}
    }
    var placementFits: [StoneFootprint] = []
    var fitAttempts: [StoneFitAttempt] = []
    var manualPoints: Set<Int> = [] {
        didSet {emptyCrossingEvidence=emptyCrossingEvidence.filter {item in
            !manualPoints.contains(item.key) && (item.value.whiteOccluders ?? []).allSatisfy {
                !manualPoints.contains($0.reading.row*size+$0.reading.col)
            }
        }}
    }
    /// Geometry-supported associations; never ground-truth training labels.
    var trackedAssignments: [Int:Int] = [:] {
        didSet {
            emptyCrossingEvidence=emptyCrossingEvidence.filter {item in
                let points=[item.key]+(item.value.whiteOccluders ?? []).map {$0.reading.row*size+$0.reading.col}
                return points.allSatisfy {trackedAssignments[$0]==nil && !trackedAssignments.values.contains($0)}
            }
        }
    }
    var capturedAt:Double?=nil {
        didSet {emptyCrossingEvidence=emptyCrossingEvidence.filter {$0.value.capturedAt==capturedAt}}
    }
    var handObstructed:Bool?=nil
    var clockPressEstimate:ClockPressEstimate?=nil
    var centeringEvidence:[StoneCenteringEvidence]=[]
    /// Both previously visible printed rails disappeared, with no live wood
    /// or surviving-rail contradiction. This is evidence, not a stone label.
    var coveredGridPoints:Set<Int>=[]
    var evidenceFrameID:UUID?=nil {
        didSet {if oldValue != evidenceFrameID {emptyCrossingEvidence=[:]}}
    }
    var evidenceReferenceID:UUID?=nil {
        didSet {if oldValue != evidenceReferenceID {emptyCrossingEvidence=[:]}}
    }
    var emptyCrossingEvidence:[Int:EmptyCrossingEvidence]=[:]

    /// This evidence has no hand, laser, target or temporal-clearance authority.
    /// Callers must still enforce those independent admission requirements.
    /// Geometry conflicts are current-image guards, not permanent invalidators:
    /// same-image refinement may discard a bad outline without changing pixels.
    /// Reading/provenance replacement above permanently discards its receipt.
    func hasFreshEmptyCrossingEvidence(at point:Int)->Bool {
        guard size>0,(0..<size*size).contains(point),!lightingBlocked,handObstructed==false,!manualPoints.contains(point),
              trackedAssignments[point]==nil,!trackedAssignments.values.contains(point),
              !coveredGridPoints.contains(point),let evidence=emptyCrossingEvidence[point],
              evidence.frameID==evidenceFrameID,evidence.referenceID==evidenceReferenceID,
              evidence.capturedAt.isFinite,evidence.capturedAt==capturedAt,
              evidence.reading.occupancy == .empty,evidence.support.isComplete,
              evidence.reading.row*size+evidence.reading.col==point,
              readings.contains(where:{$0==evidence.reading}) else {return false}
        guard (evidence.whiteOccluders ?? []).allSatisfy({mask in
            mask.maskedPatches>0 && mask.maskedPatches<=36 && mask.isLocatedNeighbor(of:point,size:size) &&
                readings.contains(mask.reading) && footprints.contains(mask.shape)
        }) else {return false}
        let crossing=ImagePoint(x:Double(point%size),y:Double(point/size))
        return !(footprints+placementFits).contains {$0.quality>=0.78 && $0.contains(crossing,padding:0.08)}
    }
    func centeringPoints(confirmedBoard:[Occupancy])->Set<Int> {
        guard !lightingBlocked,handObstructed != true,manualPoints.isEmpty,
              size>0,readings.count==size*size,confirmedBoard.count==readings.count else {return []}
        var candidates=[Int:[ImagePoint]]()
        for evidence in centeringEvidence {
            let shape=evidence.shape
            guard shape.quality>=0.94,shape.center.x.isFinite,shape.center.y.isFinite,
                  (0.36...0.52).contains(shape.radiusCol),(0.33...0.56).contains(shape.radiusRow),
                  (0..<size).contains(shape.row),(0..<size).contains(shape.col),
                  readings[shape.row*size+shape.col].occupancy == .uncertain else {continue}
            // A crowded pair cannot assign one outline to either recorded stone.
            let nearby=confirmedBoard.indices.filter {p in
                confirmedBoard[p].stone != nil && hypot(shape.center.x-Double(p%size),shape.center.y-Double(p/size))<=0.75
            }
            guard nearby.count==1,let point=nearby.first,confirmedBoard[point]==evidence.color,
                  readings[point].occupancy == .uncertain,
                  hypot(shape.center.x-Double(point%size),shape.center.y-Double(point/size))<=0.65,
                  max(abs(shape.center.x-Double(point%size)),abs(shape.center.y-Double(point/size)))>=0.30 else {continue}
            candidates[point,default:[]].append(shape.center)
        }
        return Set(candidates.compactMap {point,centers in
            centers.allSatisfy {hypot($0.x-centers[0].x,$0.y-centers[0].y)<0.18} ? point:nil
        })
    }
    /// Positive geometric evidence about displacement, in grid-spacing units.
    /// Missing/weak outlines are not evidence that a placement is centered.
    var placementOffsets:[Int:Double] { offsets(forAssignment: false) }
    var assignmentOffsets:[Int:Double] { offsets(forAssignment: true) }

    func assignmentOffsets(confirmedBoard: [Occupancy]) -> [Int:Double] {
        offsets(forAssignment:true, confirmedBoard:confirmedBoard)
    }

    private func offsets(forAssignment: Bool, confirmedBoard: [Occupancy] = []) -> [Int:Double] {
        let shapes = footprints + placementFits
        // A previously recorded neighbor can rule out an alternative assignment
        // only if its own stone has a separate, visible outline at that point.
        func occupiedNeighbor(_ shape:StoneFootprint, col:Int, row:Int) -> Bool {
            guard col>=0, row>=0, col<size, row<size, confirmedBoard.count==readings.count else {return false}
            let index=row*size+col
            guard confirmedBoard[index].stone != nil, readings[index].occupancy==confirmedBoard[index],
                  readings[index].confidence>=0.9 else {return false}
            return shapes.contains { other in
                other.col==col && other.row==row && other.quality>=0.78 &&
                other.contains(.init(x:Double(col),y:Double(row))) &&
                hypot((shape.center.x-other.center.x)/(shape.radiusCol+other.radiusCol),
                      (shape.center.y-other.center.y)/(shape.radiusRow+other.radiusRow))>=0.90
            }
        }
        // Assignment depends on which intersection the outline covers, with an
        // 0.08-cell margin inside the target and outside every adjacent point.
        // Existing temporal confirmation still requires independent sightings.
        func uniquelyCovers(_ shape:StoneFootprint,index:Int)->Bool {
            guard shape.quality>=0.94,readings[index].confidence>=0.94,
                  (0.36...0.65).contains(shape.radiusCol),(0.36...0.65).contains(shape.radiusRow),
                  shape.contains(.init(x:Double(shape.col),y:Double(shape.row)),padding:-0.08) else {return false}
            for r in max(0,shape.row-1)...min(size-1,shape.row+1) {
                for c in max(0,shape.col-1)...min(size-1,shape.col+1) where r != shape.row || c != shape.col {
                    if shape.contains(.init(x:Double(c),y:Double(r)),padding:0.08) {return false}
                }
            }
            return true
        }
        // A clearly nearest crossing can remain identifiable even when it is
        // near the rim of the disk. Require a stronger fit, actual coverage of
        // that crossing, no coverage of a competing crossing, and a center
        // distance advantage greater than two 0.04-cell fitting steps.
        // This assigns an intersection; it does not assert physical centering.
        func clearlyNearest(_ shape:StoneFootprint,index:Int)->Bool {
            let point=ImagePoint(x:Double(shape.col),y:Double(shape.row))
            guard shape.quality>=0.95,readings[index].confidence>=0.95,
                  (0.36...0.65).contains(shape.radiusCol),(0.36...0.65).contains(shape.radiusRow),
                  shape.contains(point) else {return false}
            let distance=hypot(shape.center.x-point.x,shape.center.y-point.y)
            for r in max(0,shape.row-1)...min(size-1,shape.row+1) {
                for c in max(0,shape.col-1)...min(size-1,shape.col+1) where r != shape.row || c != shape.col {
                    let other=ImagePoint(x:Double(c),y:Double(r))
                    guard !shape.contains(other),
                          hypot(shape.center.x-other.x,shape.center.y-other.y)-distance>=0.10 else {return false}
                }
            }
            return true
        }
        return Dictionary(shapes.compactMap { shape -> (Int,Double)? in
            let index=shape.row*size+shape.col
            guard shape.quality>=0.86,readings.indices.contains(index),readings[index].occupancy.stone != nil else {return nil}
            let dx = shape.center.x - Double(shape.col)
            let dy = shape.center.y - Double(shape.row)
            let displacement = max(abs(dx), abs(dy))
            if forAssignment,uniquelyCovers(shape,index:index) || clearlyNearest(shape,index:index) {return (index,0)}
            // Outward displacement cannot favor another playable point. The
            // stone still has to cover the actual intersection with a strong fit.
            guard forAssignment, shape.quality >= 0.90, readings[index].confidence >= 0.90,
                  displacement <= 0.46, shape.contains(.init(x:Double(shape.col), y:Double(shape.row))) else {
                return (index, displacement)
            }
            let outwardX = (shape.col == 0 && dx < 0) || (shape.col == size - 1 && dx > 0)
            let outwardY = (shape.row == 0 && dy < 0) || (shape.row == size - 1 && dy > 0)
            let blockedX = abs(dx)>0.24 && abs(dy)<=0.24 && occupiedNeighbor(shape,col:shape.col+(dx>0 ? 1 : -1),row:shape.row)
            let blockedY = abs(dy)>0.24 && abs(dx)<=0.24 && occupiedNeighbor(shape,col:shape.col,row:shape.row+(dy>0 ? 1 : -1))
            return (index, max(outwardX || blockedX ? 0 : abs(dx), outwardY || blockedY ? 0 : abs(dy)))
        },uniquingKeysWith:max)
    }
    var ambiguousPlacements:Set<Int> {Set(assignmentOffsets.filter{$0.value>=0.30}.map(\.key))}
    var signature: [Occupancy] { readings.map(\.occupancy) }
    var snapshot: BoardSnapshot {
        var grid = Array(repeating: [Stone?](repeating: nil, count: size), count: size)
        var stones = [BoardPosition: Stone]()
        for r in readings { if let s = r.occupancy.stone { grid[r.row][r.col] = s; stones[BoardPosition(r.row,r.col)] = s } }
        return BoardSnapshot(size: size, grid: grid, stones: stones)
    }
    // A position, never fabricated move history. Reuses the existing app's SGF writer.
    func positionSGF(labels: [Int: Occupancy] = [:]) -> String? {
        guard !lightingBlocked else { return nil }
        let states = readings.enumerated().map { labels[$0.offset] ?? $0.element.occupancy }
        guard !states.contains(.uncertain) else { return nil }
        var props = ["GM": ["1"], "FF": ["4"], "CA": ["UTF-8"], "SZ": [String(size)],
                     "AP": ["PhysicalGo:0.7"], "C": ["Camera experiment: board position only; not a recorded game. Verify against the physical board."]]
        for occupancy in [Occupancy.black, .white] {
            let points = readings.enumerated().filter { states[$0.offset] == occupancy }.map { SGFCoordinates.toSGF(x: $0.element.col, y: $0.element.row) }
            if !points.isEmpty { props[occupancy == .black ? "AB" : "AW"] = points }
        }
        return SGFWriter.serialize(SGFTree(branches: [.init(sequence: [SGFNode(props: props)])]))
    }
}

enum BoardDetector {
    private struct Sample {
        let current: Double; let reference: Double
        let currentColor: BoardChroma?; let referenceColor: BoardChroma?
    }
    private static func quantile(_ values: [Double], _ fraction: Double) -> Double {
        let sorted = values.sorted()
        return sorted.isEmpty ? 0 : sorted[min(sorted.count-1, Int(Double(sorted.count-1)*fraction))]
    }
    private static func colorCorrection(_ values:[BoardChroma], minimum:Int)->BoardChroma? {
        guard values.count >= minimum else { return nil }
        let median = BoardChroma(red:quantile(values.map(\.red),0.5),green:quantile(values.map(\.green),0.5))
        guard quantile(values.map { ($0-median).magnitude },0.8) < 0.025 else { return nil }
        return median
    }
    private static func boardColorCorrection(_ gaps: [BoardChroma?], side: Int) -> BoardChroma? {
        let colors = gaps.compactMap { $0 }
        if let uniform = colorCorrection(colors, minimum: 20) { return uniform }
        // On a crowded board some cell centers fall on stones. Retain a small
        // wood-color correction only when a tighter majority agrees across the board.
        guard colors.count >= 48 else { return nil }
        let center = BoardChroma(red:quantile(colors.map(\.red),0.5), green:quantile(colors.map(\.green),0.5))
        guard center.magnitude < 0.025 else { return nil }
        var matches = [Int](repeating:0,count:4)
        for (index,color) in gaps.enumerated() {
            guard let color, (color-center).magnitude < 0.015 else { continue }
            let quadrant = (index / side < side / 2 ? 0 : 2) + (index % side < side / 2 ? 0 : 1)
            matches[quadrant] += 1
        }
        guard matches.min()! >= 4, matches.reduce(0,+)*5 >= colors.count*3 else { return nil }
        return center
    }
    private static func coveredGrid(frame:GrayFrame,reference:GrayFrame,calibration:BoardCalibration,referenceCalibration:BoardCalibration,
                                    col:Double,row:Double,woodLevel:Double,correction:Double)->Bool? {
        var found = 0, covered = 0
        // Locate actual reference ink near each predicted rail, allowing small lens
        // and calibration errors. Judge coverage on raw pixels, never the cyan overlay.
        for vertical in [false,true] { for along in [-0.24,-0.12,0.12,0.24] {
            var ink: (ImagePoint,Double)?
            for across in [-0.08,-0.04,0,0.04,0.08] {
                let point = calibration.point(col:(vertical ? col.rounded()+across : col+along),row:(vertical ? row+along : row.rounded()+across))
                let referencePoint=referenceCalibration.point(col:(vertical ? col.rounded()+across : col+along),row:(vertical ? row+along : row.rounded()+across))
                if let base = reference.patchMean(referencePoint), ink == nil || base < ink!.1 { ink = (point,base) }
            }
            guard let (point,base) = ink, woodLevel-base > 0.08,
                  let current = frame.patchMean(point) else { continue }
            found += 1
            if current-correction-base > 0.08 && current-correction > woodLevel-0.05 { covered += 1 }
        } }
        guard found >= 3 else { return nil } // No reliable printed-line evidence here.
        return Double(covered)/Double(found) >= 0.6
    }

    /// Positive evidence for shaded wood: both printed rails survive and the
    /// surrounding wood retains its color/texture under a modest lighting shift.
    /// This cannot resolve disputed ownership merely because another stone exists.
    private struct ExposedWood {
        let confidence:Double; let lighting:Double
        var support:EmptyCrossingSupport?=nil
        var whiteOccluders:[EmptyCrossingWhiteOccluder]=[]
    }

    /// Compare both printed rails inside a possible stone body with the empty
    /// reference. Local contrast survives shading. Positive line survival can
    /// contradict a stone; positive loss can contradict empty. Neither result
    /// alone assigns a stone color or a new empty label.
    private static func gridCrossEvidence(frame:GrayFrame,reference:GrayFrame,
                                           calibration:BoardCalibration,referenceCalibration:BoardCalibration,
                                           col:Double,row:Double)->(survives:Bool,covered:Bool,partlyCovered:Bool,inkDisappeared:Bool) {
        var found=[0,0],matched=[0,0],missing=[0,0]
        for axis in 0..<2 { for along in [-0.24,-0.12,0.12,0.24] {
            let vertical=axis==1,c=col+(vertical ? 0:along),r=row+(vertical ? along:0)
            guard c>=0,r>=0,c<=Double(calibration.size-1),r<=Double(calibration.size-1) else {continue}
            func contrast(_ image:GrayFrame,_ grid:BoardCalibration,_ offset:Double)->Double? {
                let x=c+(vertical ? offset:0),y=r+(vertical ? 0:offset)
                guard let ink=image.patchMean(grid.point(col:x,row:y)),
                      let a=image.patchMean(grid.point(col:x+(vertical ? -0.14:0),row:y+(vertical ? 0:-0.14))),
                      let b=image.patchMean(grid.point(col:x+(vertical ? 0.14:0),row:y+(vertical ? 0:0.14))) else {return nil}
                let beside=min(a,b)
                return (beside-ink)/max(0.10,beside)
            }
            let probes=[-0.08,-0.06,-0.04,-0.02,0,0.02,0.04,0.06,0.08].compactMap { offset -> (Double,Double)? in
                contrast(reference,referenceCalibration,offset).map{(offset,$0)}
            }
            guard let best=probes.max(by:{$0.1<$1.1}),best.1>0.07 else {continue}
            found[axis] += 1
            let live=[-0.04,-0.02,0,0.02,0.04].compactMap{contrast(frame,calibration,best.0+$0)}.max() ?? 0
            if live>0.07 && live>=best.1*0.55 && live<=best.1*1.8 {matched[axis] += 1}
            if live<0.035 && live<best.1*0.35 {missing[axis] += 1}
        } }
        // At the board edge only the inward half of one rail is printed.
        // If the other rail is too faint, two lost samples still establish
        // ink loss (not coverage). Only the >=0.94 white-disk recovery below
        // can use that weaker signal, with no surviving ink or exposed wood.
        let enough=found.allSatisfy{$0>=2}
        return (enough && (0..<2).allSatisfy{Double(matched[$0])/Double(found[$0])>=0.75},
                enough && (0..<2).allSatisfy{Double(missing[$0])/Double(found[$0])>=0.75},
                (0..<2).allSatisfy{found[$0]>=3 && missing[$0]>=2 && matched[$0]==0},
                matched.allSatisfy{$0==0} && missing.reduce(0,+)>=2)
    }
    private static func shadedEmptyEvidence(frame:GrayFrame,reference:GrayFrame,calibration:BoardCalibration,
                                            referenceCalibration:BoardCalibration,col:Double,row:Double,
                                            correction:Double,colorShift:BoardChroma?,shadowNeighbors:[StoneFootprint]=[],whiteNeighbors:[EmptyCrossingWhiteOccluder]=[],
                                            occludedArm:(dc:Int,dr:Int)?=nil)->ExposedWood? {
        var usedWhite=[Int:Int]()
        func coveredByNeighbor(_ c:Double,_ r:Double)->Bool {
            if shadowNeighbors.contains(where:{$0.contains(ImagePoint(x:c,y:r),padding:0.04)}) {return true}
            guard !whiteNeighbors.isEmpty else {return false}
            let p=calibration.point(col:c,row:r)
            guard (0...1).contains(p.x),(0...1).contains(p.y) else {return false}
            let x=Int((p.x*Double(frame.width-1)).rounded()),y=Int((p.y*Double(frame.height-1)).rounded())
            for (index,neighbor) in whiteNeighbors.enumerated() where neighbor.shape.contains(.init(x:c,y:r),padding:0.04) {
                // A 3x3 mean can mix wood with a white body's edge. Exclude it
                // only when an actual constituent pixel lies inside the current
                // located body and independently satisfies the existing bright-
                // white predicate. An old outline or dark patch cannot qualify.
                for py in max(0,y-1)...min(frame.height-1,y+1) {for px in max(0,x-1)...min(frame.width-1,x+1) {
                    let q=ImagePoint(x:Double(px)/Double(frame.width-1),y:Double(py)/Double(frame.height-1))
                    guard let grid=calibration.gridPoint(for:q),neighbor.shape.contains(grid),
                          let live=frame.sample(q),let base=reference.sample(referenceCalibration.point(col:grid.x,row:grid.y)),
                          live-correction>base+0.12 else {continue}
                    usedWhite[index,default:0]+=1
                    return true
                }}
            }
            return false
        }
        // A nearby rim can hide a whole arm of the cross. Only exclude that
        // side after locating a bright part of the fitted disk on the arm.
        // The crossing itself must remain outside the padded disk.
        if let arm=occludedArm {
            guard whiteNeighbors.count==1,abs(arm.dc)+abs(arm.dr)==1,
                  coveredByNeighbor(col+0.24*Double(arm.dc),row+0.24*Double(arm.dr)) else {return nil}
        }
        var samples=[Sample](),innerSamples=[Sample]()
        for dy in -4...4 { for dx in -4...4 where dx != 0 && dy != 0 && dx*dx+dy*dy <= 16 {
            let c=col+Double(dx)*0.075,r=row+Double(dy)*0.075
            if let arm=occludedArm,dx*arm.dc+dy*arm.dr>0 {continue}
            guard !coveredByNeighbor(c,r) else {continue}
            let p=calibration.point(col:c,row:r),q=referenceCalibration.point(col:c,row:r)
            if let current=frame.patchMean(p),let base=reference.patchMean(q) {
                samples.append(Sample(current:current,reference:base,currentColor:frame.patchColor(p),referenceColor:reference.patchColor(q)))
                if abs(dx)==1 && abs(dy)==1 {innerSamples.append(samples.last!)}
            }
        } }
        let woodLevel=quantile(samples.map(\.reference),0.75)
        let wood=samples.filter{$0.reference>=woodLevel-0.08}
        guard wood.count>=16,let colorShift else { return nil }
        let changes=wood.map{$0.current-$0.reference-correction}
        let lighting=quantile(changes,0.5)
        guard abs(lighting)<0.16 else { return nil }
        let matching=zip(wood,changes).filter { sample,delta in
            guard let current=sample.currentColor,let base=sample.referenceColor else { return false }
            return abs(delta-lighting)<0.035 && (current-base-colorShift).magnitude<0.025
        }.count
        let woodAgreement=Double(matching)/Double(wood.count)
        // Allow a minority of patches to be affected by an adjacent stone;
        // both surviving rails below must independently confirm the empty cross.
        // A neighboring stone can cast a brightness gradient across exposed wood.
        // Require nine out of ten exposed samples to retain wood color for this
        // alternate path, plus the original printed rails in relative contrast.
        // It is enabled only beside independently fitted neighboring black stones.
        let shadowMatches=wood.filter { sample in
            guard let current=sample.currentColor,let base=sample.referenceColor else {return false}
            let level=sample.current-correction
            let expected=base+colorShift
            // A stone can block one of several light sources, making exposed
            // wood darker and warmer. Permit that change only in darker patches
            // that retain the wood hue and saturation; a pale stone loses that
            // tint. Both reference rails must still survive independently below.
            let dot=current.red*expected.red+current.green*expected.green+current.blue*expected.blue
            let coloredShadow = level<=sample.reference-0.03 && expected.magnitude>=0.04
                && current.magnitude>=expected.magnitude*0.90 && current.magnitude<=expected.magnitude*1.80
                && dot>=current.magnitude*expected.magnitude*0.95
            return level>=sample.reference*0.55 && level<=sample.reference+0.07
                && ((current-expected).magnitude<0.030 || coloredShadow)
        }.count
        let shadowAgreement=Double(shadowMatches)/Double(wood.count)
        guard woodAgreement>=0.75 || (!shadowNeighbors.isEmpty && shadowAgreement>=0.90) else {return nil}
        // A covered arm leaves just two probes on one axis. Coarse sampling
        // can miss the center of the printed line in the reference while the
        // live patch lands squarely on it. Sample both more finely in the same
        // windows. Keep the peak contrast bounds and require all six probes.
        let fineReference:[Double]=[-0.08,-0.06,-0.04,-0.02,0,0.02,0.04,0.06,0.08]
        let fineLive:[Double]=[-0.04,-0.02,0,0.02,0.04]
        let referenceOffsets=occludedArm == nil ? [-0.08,-0.04,0,0.04,0.08] : fineReference
        let liveOffsets=occludedArm == nil ? [-0.04,0,0.04] : fineLive
        var found=[0,0],matched=[0,0],shadowFound=[0,0],shadowMatched=[0,0]
        for axis in 0..<2 { for along in [-0.24,-0.12,0.12,0.24] {
            if let arm=occludedArm,along*Double(axis==0 ? arm.dc:arm.dr)>0 {continue}
            let vertical=axis==1,c=col+(vertical ? 0 : along),r=row+(vertical ? along : 0)
            guard c>=0,r>=0,c<=Double(calibration.size-1),r<=Double(calibration.size-1) else { continue }
            func contrast(_ image:GrayFrame,_ grid:BoardCalibration,_ offset:Double,relative:Bool=false)->Double? {
                let x=c+(vertical ? offset : 0),y=r+(vertical ? 0 : offset)
                guard let ink=image.patchMean(grid.point(col:x,row:y)),
                      let a=image.patchMean(grid.point(col:x+(vertical ? -0.14 : 0),row:y+(vertical ? 0 : -0.14))),
                      let b=image.patchMean(grid.point(col:x+(vertical ? 0.14 : 0),row:y+(vertical ? 0 : 0.14))) else { return nil }
                let wood=min(a,b)
                return relative ? (wood-ink)/max(0.10,wood) : wood-ink
            }
            // Normalize ink contrast by the wood immediately beside that rail.
            // Multiplicative shading should not erase a still-visible grid line.
            let relativeProbes=(shadowNeighbors.isEmpty ? [] : fineReference).compactMap { offset -> (Double,Double)? in
                contrast(reference,referenceCalibration,offset,relative:true).map{(offset,$0)}
            }
            if let best=relativeProbes.max(by:{$0.1<$1.1}),best.1>0.07 {
                shadowFound[axis] += 1
                let live=fineLive.compactMap{contrast(frame,calibration,best.0+$0,relative:true)}.max() ?? 0
                if live>0.07 && live>=best.1*0.55 && live<=best.1*1.8 {shadowMatched[axis] += 1}
            }
            let probes=referenceOffsets.compactMap { offset -> (Double,Double)? in
                contrast(reference,referenceCalibration,offset).map{(offset,$0)}
            }
            guard let best=probes.max(by:{$0.1<$1.1}),best.1>0.035 else { continue }
            found[axis] += 1
            let live=liveOffsets.compactMap{contrast(frame,calibration,best.0+$0)}.max() ?? 0
            if live>0.035 && live>=best.1*0.55 && live<=best.1*1.8 { matched[axis] += 1 }
        } }
        if found.allSatisfy({$0>=2}),woodAgreement>=0.75 {
            let railAgreement=(0..<2).map{Double(matched[$0])/Double(found[$0])}
            if railAgreement.allSatisfy({$0>=0.75}) {
                let innerMatches=innerSamples.filter {sample in
                    guard let current=sample.currentColor,let base=sample.referenceColor else {return false}
                    return abs(sample.current-sample.reference-correction-lighting)<0.035 && (current-base-colorShift).magnitude<0.025
                }.count
                // Inner probes can straddle printed ink. Record them, but the
                // existing reference-selected wood samples and both rails are
                // the positive proof; do not invent an all-inner-wood condition.
                let support=shadowNeighbors.isEmpty ? EmptyCrossingSupport(woodMatches:matching,
                    woodSamples:wood.count,railMatches:matched,railSamples:found,
                    innerMatches:innerMatches,innerSamples:innerSamples.count):nil
                let masks=usedWhite.keys.sorted().map {index -> EmptyCrossingWhiteOccluder in
                    var mask=whiteNeighbors[index];mask.maskedPatches=usedWhite[index]!;return mask
                }
                return ExposedWood(confidence:min(woodAgreement,railAgreement.min()!),lighting:lighting+correction,support:support,whiteOccluders:masks)
            }
        }
        guard !shadowNeighbors.isEmpty,shadowAgreement>=0.90,shadowFound.allSatisfy({$0>=3}) else {return nil}
        let shadowRails=(0..<2).map{Double(shadowMatched[$0])/Double(shadowFound[$0])}
        guard shadowRails.allSatisfy({$0>=0.75}) else {return nil}
        return ExposedWood(confidence:min(shadowAgreement,shadowRails.min()!),lighting:lighting+correction)
    }

    // The direct camera heartbeat needs the same lighting decision as
    // recognition. Only the changed-light branch needs stone/grid readings.
    private struct ReferenceLight {
        let gapDeltas:[Double], woodGains:[Double], lightingSamples:[LightingCompensation.Sample]
        let gaps:[Double?], gapColors:[BoardChroma?]
        let exposureDelta:Double, uniformExposure:Bool, changed:Bool
    }
    private static func referenceLight(_ frame:BoardPatchSource,_ reference:GrayFrame,
            _ calibration:BoardCalibration,_ referenceCalibration:BoardCalibration)->ReferenceLight {
        // Estimate modest uniform exposure drift from the wood between intersections.
        // Sampling cell centers keeps a crowded board's stones out of this estimate.
        let gapSide = calibration.size-1
        var gapDeltas = [Double](), woodGains = [Double]()
        var lightingSamples=[LightingCompensation.Sample]()
        var gaps = [Double?](repeating:nil,count:gapSide*gapSide)
        var gapColors = [BoardChroma?](repeating:nil,count:gapSide*gapSide)
        for row in 0..<gapSide { for col in 0..<gapSide {
            let point = calibration.point(col: Double(col)+0.5, row: Double(row)+0.5)
            let basePoint=referenceCalibration.point(col:Double(col)+0.5,row:Double(row)+0.5)
            if let current = frame.patchMean(point), let base = reference.patchMean(basePoint) {
                gaps[row*gapSide+col] = current-base
                gapDeltas.append(current-base)
                lightingSamples.append(.init(point:point,current:current,reference:base))
                if current>0.06, base>0.06, current<0.95, base<0.95 { woodGains.append(base/current) }
            }
            if let current = frame.patchColor(point), let base = reference.patchColor(basePoint) {
                gapColors[row*gapSide+col] = current-base
            }
        } }
        let exposureDelta = quantile(gapDeltas, 0.5)
        let exposureSpread = quantile(gapDeltas.map { abs($0-exposureDelta) }, 0.8)
        let uniformExposure = gapDeltas.count >= 20 && exposureSpread < 0.04
        // A large change can also be uneven when only some room lights go out.
        // Require a consistent direction across all four regions of exposed wood.
        var shifted = [Int](repeating:0,count:4), totals = shifted
        for (i, delta) in gaps.enumerated() {
            guard let delta else { continue }
            let region = (i/gapSide < gapSide/2 ? 0 : 2) + (i%gapSide < gapSide/2 ? 0 : 1)
            totals[region] += 1
            if exposureDelta < 0 ? delta < -0.12 : delta > 0.12 { shifted[region] += 1 }
        }
        let widespreadShift = abs(exposureDelta) > 0.14 && totals.indices.allSatisfy {
            totals[$0] >= 4 && shifted[$0]*4 >= totals[$0]*3
        }
        let regionalShift=gapDeltas.filter {abs($0)>0.10}.count*2>gapDeltas.count
        return ReferenceLight(gapDeltas:gapDeltas,woodGains:woodGains,lightingSamples:lightingSamples,
            gaps:gaps,gapColors:gapColors,exposureDelta:exposureDelta,uniformExposure:uniformExposure,
            changed:widespreadShift || (uniformExposure && abs(exposureDelta) > 0.08) || regionalShift)
    }

    static func stableReferenceLight(frame:BoardPatchSource,reference:GrayFrame,calibration:BoardCalibration,
                                     referenceCalibration:BoardCalibration,
                                     checkAnchors:((Double,BoardChroma?)->Bool)?=nil)->Bool {
        guard frame.width==reference.width,frame.height==reference.height,
              calibration.size==referenceCalibration.size else {return false}
        let light=referenceLight(frame,reference,calibration,referenceCalibration)
        guard light.gapDeltas.count==light.gaps.count,!light.changed else {return false}
        guard let checkAnchors else {return true}
        return checkAnchors(light.uniformExposure ? light.exposureDelta : 0,
                            boardColorCorrection(light.gapColors,side:calibration.size-1))
    }

    static func detect(frame: GrayFrame, reference: GrayFrame, calibration: BoardCalibration, threshold: Double, referenceCalibration: BoardCalibration? = nil, adaptLighting: Bool = true, capturedAt:Double?=nil,
                       continuing: (() -> Bool)? = nil) -> BoardObservation? {
        // Discretionary audits can quit between bounded stages. Ordinary detection
        // has no cancellation callback and retains its original result.
        if continuing?() == false { return nil }
        guard frame.width == reference.width, frame.height == reference.height else { return nil }
        let referenceCalibration=referenceCalibration ?? calibration
        guard referenceCalibration.size==calibration.size else { return nil }
        let threshold = max(0.04, min(0.5, threshold))
        let gapSide=calibration.size-1
        let light=referenceLight(frame,reference,calibration,referenceCalibration)
        let woodGains=light.woodGains, lightingSamples=light.lightingSamples
        let gaps=light.gaps, gapColors=light.gapColors
        let exposureDelta=light.exposureDelta, uniformExposure=light.uniformExposure
        if continuing?() == false { return nil }
        if light.changed {
            var current = BoardAppearanceDetector.detect(frame:frame,calibration:calibration,threshold:threshold,changedLighting:true)
            let empty = current.readings.filter { $0.occupancy == .empty }.count
            let uncertain = current.readings.filter { $0.occupancy == .uncertain }.count
            // Local empties require both wood and visible printed rails. If those
            // landmarks disappear too, withhold this frame from play and review.
            current.lightingBlocked = empty*4 < current.readings.count || uncertain*4 > current.readings.count
            current.notice = current.lightingBlocked
                ? "The lighting differs from the saved reference and the grid is hard to read. Restore more light to continue."
                : "Lighting differs from the saved reference. Reading stones from the current board."
            current.lightingAdjusted = !current.lightingBlocked
            // Spatial exposure correction handles a window or room light changing
            // one side more than the other. Independent live grid/stone evidence
            // must agree before the corrected comparison can drive play.
            if adaptLighting && !current.lightingBlocked,
               let field=LightingCompensation.fit(lightingSamples,calibration:calibration),
               var matched=detect(frame:frame.adjustedLuminance(field),reference:reference,calibration:calibration,
                                  threshold:threshold,referenceCalibration:referenceCalibration,adaptLighting:false, continuing:continuing),
               matched.notice == nil {
                let contradictions=zip(current.readings,matched.readings).filter {a,b in
                    a.occupancy != .uncertain && b.occupancy != .uncertain && a.occupancy != b.occupancy
                }.count
                if contradictions<=max(1,calibration.size/6),matched.readings.filter({$0.occupancy == .uncertain}).count<=uncertain {
                    matched.notice="Lighting adjusted automatically across the board."
                    matched.lightingAdjusted=true
                    matched.lightingField=field
                    return matched
                }
            }
            // Keep the reference-backed geometry when the wood samples agree
            // on one gain and independent visible grid crosses support the result.
            if adaptLighting && !current.lightingBlocked && woodGains.count >= gapSide*gapSide/2 {
                let gain=quantile(woodGains,0.5)
                if (0.45...2.8).contains(gain), quantile(woodGains.map { abs($0/gain-1) },0.8)<0.12,
                   var matched=detect(frame:frame.scaledLuminance(by:gain),reference:reference,calibration:calibration,
                                      threshold:threshold,referenceCalibration:referenceCalibration,adaptLighting:false, continuing:continuing),
                   matched.notice == nil {
                    let contradictions=zip(current.readings,matched.readings).filter { a,b in
                        a.occupancy != .uncertain && b.occupancy != .uncertain && a.occupancy != b.occupancy
                    }.count
                    if contradictions <= max(1,calibration.size/6),
                       matched.readings.filter({$0.occupancy == .uncertain}).count <= uncertain {
                        matched.notice="Lighting changed. The live view is adjusted to the saved reference."
                        matched.lightingAdjusted=true
                        return matched
                    }
                }
            }
            return current
        }
        let globalCorrection = uniformExposure ? exposureDelta : 0
        let globalColorCorrection = boardColorCorrection(gapColors,side:gapSide)

        // A brightness difference alone cannot identify a white stone. First
        // find exposed wood by its retained color/texture AND both printed rails.
        // These independent landmarks also validate larger local lighting changes;
        // cell-center samples alone can be contaminated by shadows or stones.
        var exposedWood=[ExposedWood?](repeating:nil,count:calibration.size*calibration.size)
        for row in 0..<calibration.size { for col in 0..<calibration.size {
            if col == 0, continuing?() == false { return nil }
            var colors=[BoardChroma]()
            for r in max(0,row-2)..<min(gapSide,row+2) { for c in max(0,col-2)..<min(gapSide,col+2) {
                if let color=gapColors[r*gapSide+c] { colors.append(color) }
            } }
            exposedWood[row*calibration.size+col]=shadedEmptyEvidence(frame:frame,reference:reference,
                calibration:calibration,referenceCalibration:referenceCalibration,col:Double(col),row:Double(row),
                correction:globalCorrection,colorShift:colorCorrection(colors,minimum:4) ?? globalColorCorrection)
        } }

        var readings = [IntersectionReading]()
        var centers = [ImagePoint]() // Sample centers in grid coordinates for ownership checks.
        var geometryBlocked=Set<Int>()
        var liveWood=[Int:Double]()
        var stoneCandidates=[Int:IntersectionReading]()
        var whiteHints=Set<Int>()
        var independentAppearance:BoardObservation?
        for row in 0..<calibration.size { for col in 0..<calibration.size {
            if col == 0, continuing?() == false { return nil }
            // Estimate illumination from nearby cell centers, not from the stone.
            // A robust neighborhood median tolerates a few shadows/occluded gaps.
            var nearby = [Double]()
            var nearbyColors = [BoardChroma]()
            for r in max(0,row-2)..<min(gapSide,row+2) { for c in max(0,col-2)..<min(gapSide,col+2) {
                if let change = gaps[r*gapSide+c] { nearby.append(change) }
                if let change = gapColors[r*gapSide+c] { nearbyColors.append(change) }
            } }
            let localChange = quantile(nearby,0.5)
            let localSpread = quantile(nearby.map { abs($0-localChange) },0.8)
            let localReliable = nearby.count >= 4 && localSpread < 0.04
            var verifiedLighting=[Double]()
            for r in max(0,row-2)...min(calibration.size-1,row+2) { for c in max(0,col-2)...min(calibration.size-1,col+2) {
                if let wood=exposedWood[r*calibration.size+c] { verifiedLighting.append(wood.lighting) }
            } }
            let verifiedMedian=quantile(verifiedLighting,0.5)
            let verifiedReliable=verifiedLighting.count>=4 && quantile(verifiedLighting.map{abs($0-verifiedMedian)},0.8)<0.04
            let excessiveChange = localReliable && abs(localChange)>0.08 && !verifiedReliable
            let correction = excessiveChange ? globalCorrection
                : verifiedReliable ? verifiedMedian : localReliable ? localChange : globalCorrection
            let colorShift = colorCorrection(nearbyColors,minimum:4) ?? globalColorCorrection
            var candidate = classify(frame:frame,reference:reference,calibration:calibration,referenceCalibration:referenceCalibration,
                col:Double(col),row:Double(row),threshold:threshold,correction:correction,colorShift:colorShift)
            var center = ImagePoint(x:Double(col),y:Double(row))
            if candidate.stoneHint == .white {whiteHints.insert(row*calibration.size+col)}
            var independentlyDark=false
            if excessiveChange,candidate.occupancy == .black,candidate.confidence>=0.95,candidate.delta < -0.30 {
                if independentAppearance==nil {independentAppearance=BoardAppearanceDetector.detect(frame:frame,calibration:calibration,threshold:threshold)}
                let live=independentAppearance!.readings[row*calibration.size+col]
                let cross=BoardAppearanceDetector.gridEvidence(frame:frame,calibration:calibration,col:Double(col),row:Double(row),relativeContrast:true)
                independentlyDark=live.occupancy == .black && live.confidence>=0.95 && cross.horizontal<0.25 && cross.vertical<0.25
            }
            if excessiveChange && !independentlyDark { candidate.occupancy = .uncertain; candidate.confidence = 0; geometryBlocked.insert(row*calibration.size+col) }
            else if candidate.occupancy == .uncertain || candidate.occupancy == .empty, let hint = candidate.stoneHint {
                // Stones need not be centered perfectly on the printed intersection.
                // Partial white/color evidence can challenge an apparently
                // unchanged center. Every offset still needs 80% agreement, valid
                // reference wood, and unique ownership below.
                var bestScore = -Double.infinity
                for rowStep in -3...3 { for colStep in -3...3 where rowStep != 0 || colStep != 0 {
                    let dr=Double(rowStep)/10, dc=Double(colStep)/10
                    let shifted = classify(frame:frame,reference:reference,calibration:calibration,referenceCalibration:referenceCalibration,
                        col:Double(col)+dc,row:Double(row)+dr,threshold:threshold,correction:correction,colorShift:colorShift)
                    let score = shifted.confidence-0.15*hypot(dc,dr)
                    if shifted.occupancy == hint && score > bestScore {
                        candidate = shifted
                        center = ImagePoint(x:Double(col)+dc,y:Double(row)+dr)
                        bestScore = score
                    }
                } }
            }
            // Retained wood and both surviving rails contradict a stone of
            // either color, even when dark-pixel votes alone are unanimous.
            // One grain line on a stone is insufficient.
            if candidate.occupancy == .uncertain || candidate.occupancy == .white || candidate.occupancy == .black,
               let empty=exposedWood[row*calibration.size+col] {
                candidate.occupancy = .empty; candidate.confidence = empty.confidence
                geometryBlocked.remove(row*calibration.size+col)
            }
            if candidate.occupancy != .empty,
               let confidence=BoardAppearanceDetector.exposedWoodConfidence(frame:frame,calibration:calibration,col:col,row:row,bodyCenter:center) {
                candidate.occupancy = .empty;candidate.confidence=confidence
                liveWood[row*calibration.size+col]=confidence
                geometryBlocked.insert(row*calibration.size+col)
            }
            if candidate.occupancy.stone != nil,candidate.confidence>=0.9 {
                stoneCandidates[row*calibration.size+col] = .init(row:row,col:col,occupancy:candidate.occupancy,confidence:candidate.confidence,delta:candidate.delta)
            }
            if candidate.occupancy.stone != nil,
               gridCrossEvidence(frame:frame,reference:reference,calibration:calibration,
                   referenceCalibration:referenceCalibration,col:Double(col),row:Double(row)).survives {
                candidate.occupancy = .uncertain; candidate.confidence = 0
                // Neither geometry nor a neighboring stone can override the
                // contradictory printed cross in this frame.
                geometryBlocked.insert(row*calibration.size+col)
            }
            readings.append(.init(row:row,col:col,occupancy:candidate.occupancy,confidence:candidate.confidence,delta:candidate.delta))
            centers.append(center)
        } }
        // Neighboring intersections must not claim the same displaced stone. Keep
        // clearly stronger/closer ownership; ambiguous shared evidence stays uncertain.
        let proposals = readings
        var disputed = Set<Int>()
        for i in proposals.indices where proposals[i].occupancy.stone != nil {
            let a = proposals[i]
            for row in max(0,a.row-1)...min(calibration.size-1,a.row+1) {
                for col in max(0,a.col-1)...min(calibration.size-1,a.col+1) {
                    let j = row*calibration.size+col
                    guard j > i, proposals[j].occupancy == a.occupancy else { continue }
                    let b = proposals[j]
                    guard hypot(centers[i].x-centers[j].x,centers[i].y-centers[j].y)<0.6 else { continue }
                    let offsetA = hypot(centers[i].x-Double(a.col),centers[i].y-Double(a.row))
                    let offsetB = hypot(centers[j].x-Double(b.col),centers[j].y-Double(b.row))
                    if a.confidence > b.confidence+0.1 && offsetA+0.12 < offsetB { disputed.insert(j) }
                    else if b.confidence > a.confidence+0.1 && offsetB+0.12 < offsetA { disputed.insert(i) }
                    else { disputed.insert(i); disputed.insert(j) }
                }
            }
        }
        for index in disputed {
            let reading = readings[index]
            readings[index] = .init(row:reading.row,col:reading.col,occupancy:.uncertain,confidence:0,delta:reading.delta)
        }
        if continuing?() == false { return nil }
        let geometry=StoneGeometry.refine(frame:frame,reference:reference,calibration:calibration,
            referenceCalibration:referenceCalibration,readings:readings,blocked:geometryBlocked.union(disputed),
            correction:globalCorrection,colorShift:globalColorCorrection,samplingCenters:centers)
        // An independently fitted nearby black stone can shade bare wood and
        // overlap the outer sample patches. Mask its observed body, then require
        // retained wood color and both printed rails. Geometry alone cannot mark
        // a point empty, and uncertain/rejected stone hypotheses cannot seed this.
        if continuing?() == false { return nil }
        var resolved=geometry.readings
        for (index,reading) in geometry.readings.enumerated() where reading.occupancy == .uncertain
            && !geometryBlocked.contains(index) && !disputed.contains(index) {
            if continuing?() == false { return nil }
            // A strongly located white neighbor may overlap a wood sampling
            // window even while the crossing itself remains visible. Keep the
            // ordinary wood/rail requirements; white masks do not enable the
            // more permissive shaded-wood path or infer an expected label.
            let whiteNeighbors=geometry.footprints.compactMap {shape -> EmptyCrossingWhiteOccluder? in
                let mask=EmptyCrossingWhiteOccluder(reading:geometry.readings[shape.row*calibration.size+shape.col],shape:shape)
                return mask.isLocatedNeighbor(of:index,size:calibration.size) ? mask:nil
            }
            if !whiteNeighbors.isEmpty {
                var colors=[BoardChroma]()
                for r in max(0,reading.row-2)..<min(gapSide,reading.row+2) {
                    for c in max(0,reading.col-2)..<min(gapSide,reading.col+2) {
                        if let color=gapColors[r*gapSide+c] {colors.append(color)}
                    }
                }
                let shift=colorCorrection(colors,minimum:4) ?? globalColorCorrection
                func exposed(_ masks:[EmptyCrossingWhiteOccluder],arm:(Int,Int)?=nil)->ExposedWood? {
                    shadedEmptyEvidence(frame:frame,reference:reference,calibration:calibration,
                        referenceCalibration:referenceCalibration,col:Double(reading.col),row:Double(reading.row),
                        correction:globalCorrection,colorShift:shift,whiteNeighbors:masks,occludedArm:arm)
                }
                var proof=exposed(whiteNeighbors)
                if proof==nil {
                    let crossing=ImagePoint(x:Double(reading.col),y:Double(reading.row))
                    let nearby=whiteNeighbors.filter {$0.shape.contains(crossing,padding:0.24)}
                    // Never choose the better-looking of two sides. A single
                    // fitted neighbor must explain the occlusion, with no
                    // competing fit on the target and all three other arms clear.
                    if nearby.count==1,let neighbor=nearby.first,
                       !(geometry.footprints+geometry.placementFits).contains(where: {
                           ($0.row==reading.row && $0.col==reading.col) || $0.contains(crossing,padding:0.08)
                       }) {
                        let arm=(neighbor.shape.col-reading.col,neighbor.shape.row-reading.row)
                        if let visible=exposed([neighbor],arm:arm),let support=visible.support,
                           support.railMatches.reduce(0,+)==6 {
                            proof=visible
                        }
                    }
                }
                if let wood=proof,wood.support?.isComplete==true,!wood.whiteOccluders.isEmpty {
                    resolved[index] = .init(row:reading.row,col:reading.col,occupancy:.empty,confidence:wood.confidence,delta:reading.delta)
                    exposedWood[index]=wood
                    continue
                }
            }
            let neighbors=geometry.footprints.filter { shape in
                let stone=geometry.readings[shape.row*calibration.size+shape.col]
                // Touching stones can lose part of their fitted outline. Strong
                // black-pixel evidence can support a slightly weaker outline for
                // shadow testing only; exposed wood and both rails still decide.
                let trustedShape=shape.quality>=0.85 || (shape.quality>=0.80 && stone.confidence>=0.90)
                return trustedShape && abs(shape.row-reading.row)<=1 && abs(shape.col-reading.col)<=1
                    && stone.occupancy == .black
            }
            // For excluding outer dark probes, an ordinary accepted outline
            // plus strong black pixels suffices. Inner wood and both rails are
            // still mandatory, and the mask checks each excluded pixel is dark.
            // This avoids a second outline cutoff flickering under exposure noise.
            let bodyNeighbors=geometry.footprints.filter {shape in
                let stone=geometry.readings[shape.row*calibration.size+shape.col]
                return shape.quality>=0.78 && stone.occupancy == .black && stone.confidence>=0.95
                    && abs(shape.row-reading.row)<=1 && abs(shape.col-reading.col)<=1
            }
            if !bodyNeighbors.isEmpty,
               let confidence=BoardAppearanceDetector.exposedWoodConfidence(frame:frame,calibration:calibration,
                col:reading.col,row:reading.row,shadowNeighbors:bodyNeighbors) {
                resolved[index] = .init(row:reading.row,col:reading.col,occupancy:.empty,
                    confidence:confidence,delta:reading.delta)
                liveWood[index]=confidence
                continue
            }
            guard !neighbors.isEmpty else {continue}
            var colors=[BoardChroma]()
            for r in max(0,reading.row-2)..<min(gapSide,reading.row+2) {
                for c in max(0,reading.col-2)..<min(gapSide,reading.col+2) {
                    if let color=gapColors[r*gapSide+c] {colors.append(color)}
                }
            }
            if let wood=shadedEmptyEvidence(frame:frame,reference:reference,calibration:calibration,
                referenceCalibration:referenceCalibration,col:Double(reading.col),row:Double(reading.row),
                correction:globalCorrection,colorShift:colorCorrection(colors,minimum:4) ?? globalColorCorrection,
                shadowNeighbors:neighbors) {
                resolved[index]=IntersectionReading(row:reading.row,col:reading.col,
                    occupancy:.empty,confidence:wood.confidence,delta:reading.delta)
            }
        }
        // Missing expected ink contradicts "empty", even when the body has
        // the same brightness as the reference wood. Color remains unassigned
        // unless an independent bounded stone outline supports it.
        var recoveredShapes=[StoneFootprint]()
        var coveredGridPoints=Set<Int>()
        for (index,reading) in resolved.enumerated() where reading.occupancy == .empty ||
            (reading.occupancy == .uncertain && !geometryBlocked.contains(index) && !disputed.contains(index)) {
            let cross=gridCrossEvidence(frame:frame,reference:reference,calibration:calibration,
                referenceCalibration:referenceCalibration,col:Double(reading.col),row:Double(reading.row))
            // Reflections on white stones can resemble part of a faint rail.
            // Missing samples on BOTH axes, no surviving samples, partial white
            // color and a stronger bounded disk can contradict brightness-only
            // "empty". Actual exposed wood remains authoritative.
            let partialWhite=cross.partlyCovered && whiteHints.contains(index)
                && exposedWood[index]==nil && liveWood[index]==nil
            guard cross.covered || partialWhite else {continue}
            if cross.covered,!geometryBlocked.contains(index),!disputed.contains(index),
               exposedWood[index]==nil,liveWood[index]==nil {coveredGridPoints.insert(index)}
            let recovered=StoneGeometry.coveredStone(reading,frame:frame,reference:reference,
                calibration:calibration,referenceCalibration:referenceCalibration,correction:globalCorrection,
                colorShift:globalColorCorrection,neighbors:geometry.footprints+recoveredShapes,
                neighborReadings:geometry.readings)
            let accepted=recovered.flatMap { color,shape -> (Occupancy,StoneFootprint)? in
                cross.covered || (color == .white && shape.quality>=0.90) ? (color,shape):nil
            }
            resolved[index]=IntersectionReading(row:reading.row,col:reading.col,
                occupancy:accepted?.0 ?? .uncertain,confidence:accepted?.1.quality ?? 0,delta:reading.delta)
            if let accepted {recoveredShapes.append(accepted.1)}
        }
        // Faint reference rails may not prove coverage in every frame. For an
        // already uncertain white-color candidate, a stronger independent disk
        // fit can establish the stone without a fixed absolute brightness floor.
        // Keep all wood, surviving-cross and ownership contradictions authoritative.
        for index in whiteHints.sorted() where (resolved[index].occupancy == .uncertain || resolved[index].occupancy == .empty)
            && !geometryBlocked.contains(index) && !disputed.contains(index) {
            if continuing?() == false { return nil }
            let reading=resolved[index]
            let cross=gridCrossEvidence(frame:frame,reference:reference,calibration:calibration,
                referenceCalibration:referenceCalibration,col:Double(reading.col),row:Double(reading.row))
            // A faint reference rail may provide only one reliable sample.
            // Positive ink loss with no surviving samples challenges brightness-only empty,
            // but only the stronger white disk fit below can replace that label.
            // Surviving ink and exposed wood retain their authority; the disk
            // still needs >=0.94 quality, white body color and separate ownership.
            guard !cross.survives,
                  reading.occupancy == .uncertain || (cross.inkDisappeared && exposedWood[index]==nil && liveWood[index]==nil),
                let shape=StoneGeometry.shadedWhiteStone(.init(row:reading.row,col:reading.col,
                    occupancy:.uncertain,confidence:0,delta:reading.delta),frame:frame,reference:reference,
                    calibration:calibration,referenceCalibration:referenceCalibration,correction:globalCorrection,
                    colorShift:globalColorCorrection,neighbors:(geometry.footprints+recoveredShapes).filter {
                        resolved[$0.row*calibration.size+$0.col].occupancy.stone != nil
                    }) else {continue}
            resolved[index] = .init(row:reading.row,col:reading.col,occupancy:.white,confidence:shape.quality,delta:reading.delta)
            recoveredShapes.append(shape)
        }
        // A specular patch in the empty reference can already be pale, so a
        // real White need not lose additional wood tint. Recover only a strong
        // independent current-image White where BOTH reference rails disappeared
        // and neither current rail nor exposed wood contradicts the stone.
        // An independently fitted live rim supplies the missing outline proof,
        // including provisional White labels that the tint check below would reject.
        for index in whiteHints.sorted() where (resolved[index].occupancy == .uncertain || resolved[index].occupancy == .white)
            && !geometryBlocked.contains(index) && !disputed.contains(index)
            && exposedWood[index]==nil && liveWood[index]==nil {
            let reading=resolved[index]
            let cross=gridCrossEvidence(frame:frame,reference:reference,calibration:calibration,
                referenceCalibration:referenceCalibration,col:Double(reading.col),row:Double(reading.row))
            guard cross.covered,!cross.survives else {continue}
            let liveCross=BoardAppearanceDetector.gridEvidence(frame:frame,calibration:calibration,
                col:Double(reading.col),row:Double(reading.row),relativeContrast:true)
            guard liveCross.horizontal<=0.25,liveCross.vertical<=0.25 else {continue}
            if independentAppearance==nil {
                independentAppearance=BoardAppearanceDetector.detect(frame:frame,calibration:calibration,threshold:threshold)
            }
            let live=independentAppearance!.readings[index]
            guard live.occupancy == .white,live.confidence>=0.95,
                  let shape=BoardAppearanceDetector.whiteRimFootprint(frame:frame,calibration:calibration,col:reading.col,row:reading.row),
                  !(geometry.footprints+recoveredShapes).contains(where: {
                      hypot((shape.center.x-$0.center.x)/(shape.radiusCol+$0.radiusCol),
                            (shape.center.y-$0.center.y)/(shape.radiusRow+$0.radiusRow))<0.90
                  }) else {continue}
            resolved[index] = .init(row:reading.row,col:reading.col,occupancy:.white,
                confidence:min(live.confidence,shape.quality),delta:reading.delta)
            recoveredShapes.append(shape)
        }
        let outlined=Set((geometry.footprints+geometry.placementFits+recoveredShapes).filter{$0.quality>=0.80}.map{$0.row*calibration.size+$0.col})
        for (index,reading) in resolved.enumerated() where reading.occupancy.stone != nil && !outlined.contains(index) {
            if (reading.occupancy == .white && !BoardAppearanceDetector.boundedWhite(frame:frame,calibration:calibration,col:Double(reading.col),row:Double(reading.row))) ||
                retainsWoodTint(frame:frame,reference:reference,calibration:calibration,referenceCalibration:referenceCalibration,
                col:reading.col,row:reading.row) {
                resolved[index] = .init(row:reading.row,col:reading.col,occupancy:.uncertain,confidence:0,delta:reading.delta)
            }
        }
        // A missing/misaligned rail in the old reference cannot overturn two
        // rails and exposed wood independently observed in this live image.
        for (index,confidence) in liveWood {
            let reading=resolved[index]
            resolved[index] = .init(row:reading.row,col:reading.col,occupancy:.empty,confidence:confidence,delta:reading.delta)
        }
        let centeringCandidates=stoneCandidates.keys.filter { index in
            resolved[index].occupancy == .uncertain &&
            stoneCandidates.contains { other,reading in
                other != index && reading.occupancy==stoneCandidates[index]!.occupancy &&
                abs(other/calibration.size-index/calibration.size)+abs(other%calibration.size-index%calibration.size)==1 &&
                resolved[other].occupancy == .uncertain
            }
        }.sorted()
        let centeringEvidence=centeringCandidates.compactMap { index in
            StoneGeometry.centeringEvidence(stoneCandidates[index]!,frame:frame,reference:reference,
                calibration:calibration,referenceCalibration:referenceCalibration,
                correction:globalCorrection,colorShift:globalColorCorrection)
        }
        let validShape:(StoneFootprint)->Bool = {liveWood[$0.row*calibration.size+$0.col] == nil}
        var emptyCrossingEvidence=[Int:EmptyCrossingEvidence]()
        if let capturedAt,capturedAt.isFinite {
            for (point,value) in exposedWood.enumerated() {
                guard let wood=value else {continue}
                let reading=resolved[point]
                guard reading.occupancy == .empty,reading.confidence==wood.confidence,
                      let support=wood.support,support.isComplete else {continue}
                emptyCrossingEvidence[point] = .init(frameID:frame.patchIdentity,referenceID:reference.patchIdentity,
                    capturedAt:capturedAt,reading:reading,support:support,whiteOccluders:wood.whiteOccluders.isEmpty ? nil:wood.whiteOccluders)
            }
        }
        if continuing?() == false { return nil }
        return BoardObservation(readings: resolved, size: calibration.size,
            footprints:(geometry.footprints+recoveredShapes).filter(validShape),placementFits:geometry.placementFits.filter(validShape),fitAttempts:geometry.fitAttempts,
            capturedAt:capturedAt,centeringEvidence:centeringEvidence,coveredGridPoints:coveredGridPoints,
            evidenceFrameID:frame.patchIdentity,evidenceReferenceID:reference.patchIdentity,emptyCrossingEvidence:emptyCrossingEvidence)
    }

    /// Bright or shaded wood is not a stone merely because its brightness
    /// differs from the old reference. Without a bounded outline, retained hue and
    /// saturation contradict that hypothesis. Withhold the reading; this does
    /// not declare an intersection empty or use game history as a visual label.
    private static func retainsWoodTint(frame:GrayFrame,reference:GrayFrame,calibration:BoardCalibration,
                                        referenceCalibration:BoardCalibration,col:Int,row:Int)->Bool {
        var sampled=0,wood=0
        for dy in -4...4 {for dx in -4...4 where dx != 0 && dy != 0 && dx*dx+dy*dy<=16 {
            let c=Double(col)+Double(dx)*0.075,r=Double(row)+Double(dy)*0.075
            guard let current=frame.patchColor(calibration.point(col:c,row:r)),
                  let original=reference.patchColor(referenceCalibration.point(col:c,row:r)) else {continue}
            let expected=original
            sampled+=1
            let dot=current.red*expected.red+current.green*expected.green+current.blue*expected.blue
            if current.magnitude>=0.045,expected.magnitude>=0.035,
               current.magnitude>=expected.magnitude*0.65,
               dot>=current.magnitude*expected.magnitude*0.94 {wood+=1}
        }}
        return sampled>=20 && Double(wood)/Double(sampled)>=0.75
    }

    private struct Candidate {
        var occupancy: Occupancy
        var confidence: Double
        let delta: Double
        let stoneHint: Occupancy?
    }
    private static func classify(frame:GrayFrame,reference:GrayFrame,calibration:BoardCalibration,referenceCalibration:BoardCalibration,
                                 col:Double,row:Double,threshold:Double,correction:Double,colorShift:BoardChroma?) -> Candidate {
        var samples = [Sample]()
        // Avoid the central cross, and filter reference ink where alignment is imperfect.
        for dy in -4...4 { for dx in -4...4 where dx != 0 && dy != 0 && dx*dx+dy*dy <= 16 {
            let p = calibration.point(col:col+Double(dx)*0.075,row:row+Double(dy)*0.075)
            let basePoint=referenceCalibration.point(col:col+Double(dx)*0.075,row:row+Double(dy)*0.075)
            if let current = frame.patchMean(p), let base = reference.patchMean(basePoint) {
                samples.append(Sample(current:current,reference:base,currentColor:frame.patchColor(p),referenceColor:reference.patchColor(basePoint)))
            }
        } }
        let woodLevel = quantile(samples.map(\.reference),0.75)
        let wood = samples.filter { $0.reference >= woodLevel-0.08 }
        let deltas = wood.map { $0.current-$0.reference-correction }
        let delta = quantile(deltas,0.5)
        guard samples.count >= 20, wood.count >= 16 else {
            return Candidate(occupancy:.uncertain,confidence:0,delta:delta,stoneHint:nil)
        }
        let referenceLevel = quantile(wood.map(\.reference),0.5)+correction
        let whiteThreshold = max(0.045,min(threshold,(1-referenceLevel)*0.20))
        let dark = Double(deltas.filter { $0 < -threshold }.count)/Double(deltas.count)
        var lightVotes = 0, colorHintVotes = 0
        var checkedCoverage = false, gridCoverage: Bool?
        for (sample,change) in zip(wood,deltas) {
            var whiteColor = false
            if let shift = colorShift, let current = sample.currentColor, let base = sample.referenceColor {
                let expectedWood = base+shift
                // A white stone can match wood brightness while losing its yellow/red tint.
                // Correct white balance from nearby bare wood. Near-equal brightness
                // is allowed only when the reference ink is positively covered;
                // dark patches and shadows with surviving lines do not qualify.
                // A shaded white stone may be slightly darker than bare wood.
                // Allow that only with strong loss of wood chroma and covered
                // reference ink below; brightness similarity alone is not empty.
                whiteColor = change > -0.06 && current.supportsWhiteStone(comparedTo:expectedWood)
                if whiteColor {
                    colorHintVotes += 1
                    if !checkedCoverage {
                        gridCoverage = coveredGrid(frame:frame,reference:reference,calibration:calibration,referenceCalibration:referenceCalibration,
                            col:col,row:row,woodLevel:referenceLevel-correction,correction:correction)
                        checkedCoverage = true
                    }
                    whiteColor = gridCoverage == true || (change > 0.015 && gridCoverage != false)
                }
            }
            if change > whiteThreshold || whiteColor { lightVotes += 1 }
        }
        let light = Double(lightVotes)/Double(deltas.count)
        let unchanged = Double(deltas.filter { abs($0) < min(threshold*0.55,whiteThreshold*0.8) }.count)/Double(deltas.count)
        // An offset stone may cover less than half the centered patch. Permit a
        // search from partial support when that color dominates the sample;
        // promotion still requires 80% agreement at a nearby center and unique ownership.
        // Partial loss of the wood tint can seed a search even if the stone
        // covers too little of the intersection's cross. Acceptance still checks
        // reference ink beneath the displaced candidate, not just its color.
        let whiteHint = light >= 0.35 || Double(colorHintVotes)/Double(deltas.count) >= 0.25
        // A neighboring black stone can enter the centered patch of an offset
        // white disk. It must not prevent searching for that disk. This only
        // nominates a search; shifted coverage, rails and ownership still decide.
        let hint: Occupancy? = dark >= 0.35 && light < 0.15 ? .black : (whiteHint && (dark < 0.15 || light > dark) ? .white : nil)
        if dark >= 0.8 { return Candidate(occupancy:.black,confidence:dark,delta:delta,stoneHint:hint) }
        if light >= 0.8 { return Candidate(occupancy:.white,confidence:light,delta:delta,stoneHint:hint) }
        if unchanged >= 0.8 { return Candidate(occupancy:.empty,confidence:unchanged,delta:delta,stoneHint:hint) }
        return Candidate(occupancy:.uncertain,confidence:max(dark,light,unchanged),delta:delta,stoneHint:hint)
    }
}

struct ObservationStability {
    private var previous: [Occupancy] = []
    private(set) var matchingFrames = 0
    mutating func reset() { previous = []; matchingFrames = 0 }
    mutating func update(_ observation: BoardObservation) -> Bool {
        let signature = observation.signature
        if signature.contains(.uncertain) { reset(); return false }
        matchingFrames = signature == previous ? matchingFrames+1 : 1
        previous = signature
        return matchingFrames >= 5
    }
}
