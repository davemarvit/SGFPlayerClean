import Foundation

// Camera evidence for the White move already named by the engine.
// Returning a crossing here only permits reconciliation to consider its saved
// empty label. Independent objects, quarantine and frame admission still apply.
enum KnownPendingWhiteEvidence {
    private struct Sample {
        let x: Double
        let y: Double
        let basis: [Double]
    }

    // Symmetry of this disk makes the six quadratic basis functions orthogonal.
    // They model a shaded stone center without assuming a light direction.
    private struct Stencil {
        let samples: [Sample]
        let norm: [Double]
    }

    private static let fullDisk = makeStencil(excludingRails: false)
    private static let offRailDisk = makeStencil(excludingRails: true)

    private static func makeStencil(excludingRails: Bool) -> Stencil {
        var points = [(Double, Double)]()
        for j in -5...5 {
            for i in -5...5 where i*i + j*j <= 25 {
                // The cross mask is symmetric on both axes. Centering the radial
                // term on this subset keeps the six fit components orthogonal.
                if excludingRails && (abs(i) <= 1 || abs(j) <= 1) { continue }
                points.append((Double(i)/5, Double(j)/5))
            }
        }
        let meanRadius = points.reduce(0) { $0 + $1.0*$1.0 + $1.1*$1.1 } / Double(points.count)
        let samples = points.map { x, y in
            Sample(x: x, y: y, basis: [1, x, y, x*x+y*y-meanRadius, x*x-y*y, x*y])
        }
        let norm = (0..<6).map { i in samples.reduce(0) { $0 + $1.basis[i]*$1.basis[i] } }
        return Stencil(samples: samples, norm: norm)
    }

    struct Surface {
        let mean: Double
        let curvature: Double
        let residual: Double
        var supportsWhite: Bool { mean >= 191 && curvature <= -5 && residual <= 3.8 }
        // Texture is a prerequisite for the separate exposed-rail check.
        var textured: Bool { residual >= 7 }
    }

    static func surface(_ frame: GrayFrame, _ calibration: BoardCalibration, at point: Int) -> Surface? {
        let size = calibration.size
        guard size > 0, (0..<(size*size)).contains(point) else { return nil }
        return surface(frame,calibration,at:.init(x:Double(point%size),y:Double(point/size)))
    }

    static func surface(_ frame:GrayFrame,_ calibration:BoardCalibration,at center:ImagePoint)->Surface? {
        guard center.x.isFinite,center.y.isFinite else {return nil}
        return fit(frame,calibration,col:center.x,row:center.y,stencil:fullDisk)
    }

    private static func fit(_ frame: GrayFrame, _ calibration: BoardCalibration,
                            col: Double, row: Double, stencil: Stencil, radius:Double=0.30) -> Surface? {
        let disk = stencil.samples
        var moments = [Double](repeating: 0, count: 6)
        var levels = [Double]()
        levels.reserveCapacity(disk.count)
        for sample in disk {
            let position = calibration.point(col: col + radius*sample.x, row: row + radius*sample.y)
            guard let gray = frame.sample(position) else { return nil }
            let level = 255*gray
            levels.append(level)
            for i in moments.indices { moments[i] += level*sample.basis[i] }
        }
        let coefficients = zip(moments, stencil.norm).map { $0 / $1 }
        var error = 0.0
        for (level, sample) in zip(levels, disk) {
            var estimate = 0.0
            for i in coefficients.indices { estimate += coefficients[i]*sample.basis[i] }
            error += abs(level-estimate)
        }
        return Surface(mean: coefficients[0], curvature: 2*coefficients[3], residual: error/Double(disk.count))
    }

    /// Follow a straight, darker printed rail through both halves of the crossing.
    /// A poor stone-surface fit by itself cannot establish visible board here.
    static func hasExposedRail(_ frame: GrayFrame, _ calibration: BoardCalibration, at point: Int) -> Bool {
        [false,true].contains {hasExposedRail(frame,calibration,at:point,vertical:$0)}
    }

    static func sharesExposedRail(previous:GrayFrame,previousGrid:BoardCalibration,
                                  current:GrayFrame,currentGrid:BoardCalibration,at point:Int)->Bool {
        [false,true].contains {
            hasExposedRail(previous,previousGrid,at:point,vertical:$0) &&
                hasExposedRail(current,currentGrid,at:point,vertical:$0)
        }
    }

    static func supportsRestoredCrossing(previous:GrayFrame,previousGrid:BoardCalibration,
                                         current:GrayFrame,currentGrid:BoardCalibration,at point:Int)->Bool {
        showsPrintedSurface(previous,previousGrid,at:point) && showsPrintedSurface(current,currentGrid,at:point) &&
            sharesExposedRail(previous:previous,previousGrid:previousGrid,current:current,currentGrid:currentGrid,at:point)
    }

    /// A cold restart has no prior local image. Resolve both of the printed
    /// lines across this crossing in the current image.
    static func showsExposedCrossing(_ frame:GrayFrame,_ grid:BoardCalibration,at point:Int)->Bool {
        showsPrintedSurface(frame,grid,at:point) &&
            hasExposedRail(frame,grid,at:point,vertical:false) && hasExposedRail(frame,grid,at:point,vertical:true)
    }

    /// On a non-corner edge, one rail crosses the junction and the other
    /// ends at it. Require both the perimeter line and the printed arm from
    /// the junction into the board, with visible wood on either side.
    static func showsExposedEdgeCrossing(_ frame:GrayFrame,_ grid:BoardCalibration,at point:Int)->Bool {
        let size=grid.size
        guard size>2,(0..<size*size).contains(point) else {return false}
        let row=point/size,col=point%size,end=size-1
        let verticalEdge=col==0 || col==end
        let horizontalEdge=row==0 || row==end
        guard verticalEdge != horizontalEdge,surface(frame,grid,at:point)?.textured==true else {return false}
        let direction=(verticalEdge ? col:row)==0 ? 1.0:-1.0
        func level(_ inward:Double,_ across:Double)->Double? {
            frame.sample(grid.point(col:Double(col)+(verticalEdge ? direction*inward:across),
                                    row:Double(row)+(verticalEdge ? across:direction*inward)))
        }
        // Fit both rails to one junction. A short reflection can erase part
        // of the perimeter ink, so require separately visible near and far
        // segments on both sides at the same lateral position.
        let offsets=(-3...3).map {Double($0)*0.025}
        let hasJunction=offsets.contains {along in
            offsets.contains {inward in
                guard let center=level(inward,along) else {return false}
                let wood=[-0.10,0.10].flatMap {dx in
                    [-0.10,0.10].compactMap {dy in level(inward+dx,along+dy)}
                }
                guard wood.count==4,let darkest=wood.min(),darkest-center>=0.045 else {return false}
                func perimeterInk(_ distance:Double)->Bool {
                    guard let ink=level(inward,along+distance),
                          let a=level(inward-0.10,along+distance),
                          let b=level(inward+0.10,along+distance) else {return false}
                    return min(a,b)-ink>=0.025
                }
                guard [-1.0,1.0].allSatisfy({sign in
                    [0.08,0.12,0.16].contains {perimeterInk(sign*$0)} &&
                        [0.24,0.30,0.36,0.42].contains {perimeterInk(sign*$0)}
                }) else {return false}
                let inwardArm=[0.06,0.16,0.26,0.36].allSatisfy {distance in
                    guard let ink=level(inward+distance,along),let a=level(inward+distance,along-0.10),
                          let b=level(inward+distance,along+0.10) else {return false}
                    return min(a,b)-ink>=0.045
                }
                guard inwardArm else {return false}
                return [-0.12,-0.22,-0.32].allSatisfy {distance in
                    guard let wood=level(inward+distance,along),let a=level(inward+distance,along-0.10),
                          let b=level(inward+distance,along+0.10) else {return false}
                    return max(abs(a-wood),abs(b-wood))<=0.10
                }
            }
        }
        return hasJunction && !hasBrightDomeRim(frame,grid,at:point)
    }

    /// A continuous bright interior bounded by a darker rim can expose a
    /// displaced or marked White stone even when the classifier is UNKNOWN.
    static func hasBrightDomeRim(_ frame:GrayFrame,_ grid:BoardCalibration,at point:Int)->Bool {
        guard grid.size>2,(0..<(grid.size*grid.size)).contains(point) else {return false}
        let row=Double(point/grid.size),col=Double(point%grid.size)
        let shifts=[-0.36,-0.24,-0.12,0,0.12,0.24,0.36]
        for dy in shifts {
            for dx in shifts where hypot(dx,dy)<=0.39 {
                for radius in [0.37,0.40,0.43,0.46,0.49] {
                    var supported=0
                    for sector in 0..<16 {
                        let angle=(Double(sector)+0.5)*Double.pi/8
                        func light(_ distance:Double)->Double? {
                            frame.sample(grid.point(col:col+dx+cos(angle)*distance,
                                                    row:row+dy+sin(angle)*distance*1.06))
                        }
                        if let inside=light(radius-0.07),let outside=light(radius+0.08),
                           inside>=0.88,inside-outside>=0.037 {
                            supported+=1
                        }
                    }
                    if supported>=11 {return true}
                }
            }
        }
        return false
    }

    /// At a corner there are no outward rails. Two established neighboring
    /// domes can also obscure one inward arm. Require visible wood immediately
    /// outside the corner and a continuous printed arm close to the crossing.
    static func showsExposedCorner(_ frame:GrayFrame,_ grid:BoardCalibration,at point:Int)->Bool {
        let size=grid.size
        guard size>2,(0..<size*size).contains(point) else {return false}
        let row=point/size,col=point%size,end=size-1
        guard (row==0 || row==end),(col==0 || col==end),
              let surface=surface(frame,grid,at:point),surface.textured,!surface.supportsWhite else {return false}
        let inwardX=col==0 ? 1.0:-1.0,inwardY=row==0 ? 1.0:-1.0
        func position(_ x:Double,_ y:Double)->ImagePoint {
            grid.point(col:Double(col)+x*inwardX,row:Double(row)+y*inwardY)
        }
        let outside=[(-0.10,-0.10),(-0.10,-0.17),(-0.17,-0.10),(-0.19,-0.19),
                     (-0.27,-0.22),(-0.22,-0.27),(-0.30,-0.30)].map {position($0.0,$0.1)}
        // The controller retains only luma with its appearance frames.
        let wood=outside.compactMap(frame.patchMean)
        guard wood.count==outside.count,let minimum=wood.min(),let maximum=wood.max(),
              minimum>=0.45,maximum<=0.85,maximum-minimum<=0.10 else {return false}
        return [false,true].contains {vertical in
            [-0.075,-0.05,-0.025,0,0.025,0.05,0.075].contains {offset in
                let levels=[0.10,0.18,0.25,0.32].compactMap {distance -> Double? in
                    func level(_ across:Double)->Double? {
                        frame.sample(vertical ? position(across,distance):position(distance,across))
                    }
                    guard let rail=level(offset),let a=level(offset-0.10),let b=level(offset+0.10),
                          rail>=0.32,min(a,b)>=minimum-0.12,min(a,b)-rail>=0.045 else {return nil}
                    return rail
                }
                guard levels.count==4,let darkest=levels.min(),let brightest=levels.max() else {return false}
                return brightest-darkest<=0.10
            }
        }
    }

    private static func showsPrintedSurface(_ frame:GrayFrame,_ grid:BoardCalibration,at point:Int)->Bool {
        guard surface(frame,grid,at:point)?.textured==true,
              let center=fit(frame,grid,col:Double(point%grid.size),row:Double(point/grid.size),
                             stencil:offRailDisk) else {return false}
        // The broader marked-body search can also find a neighboring stone.
        // A marked body at this crossing vetoes exposed-grid evidence.
        return !center.supportsWhite
    }

    private static func hasExposedRail(_ frame:GrayFrame,_ calibration:BoardCalibration,at point:Int,vertical:Bool)->Bool {
        let size = calibration.size
        guard size > 0, (0..<(size*size)).contains(point) else { return false }
        let col = Double(point % size), row = Double(point / size)
        // Permit small registration error perpendicular to the printed rail.
        for step in -4...4 {
            let offset = Double(step)*0.025
            var visibleHalves = 0
            for sign in [-1.0, 1.0] {
                var visibleSamples = 0
                for distance in [0.11, 0.18, 0.25] {
                    func light(_ flank: Double) -> Double? {
                        let along = sign*distance, across = offset+flank
                        return frame.sample(calibration.point(col: col + (vertical ? across : along),
                                                              row: row + (vertical ? along : across)))
                    }
                    if let center = light(0), let left = light(-0.10), let right = light(0.10),
                       min(left, right) - center >= 0.025 {
                        visibleSamples += 1
                    }
                }
                if visibleSamples >= 2 { visibleHalves += 1 }
            }
            if visibleHalves == 2 { return true }
        }
        return false
    }

    static func supportsExposedBoard(_ frame: GrayFrame, _ calibration: BoardCalibration, at point: Int) -> Bool {
        guard surface(frame, calibration, at: point)?.textured == true,
              hasExposedRail(frame, calibration, at: point) else { return false }
        return maskedWhiteBody(frame, calibration, at: point) == false
    }

    static func hasMarkedWhiteBody(_ frame: GrayFrame, _ calibration: BoardCalibration, at point: Int) -> Bool {
        guard surface(frame, calibration, at: point)?.textured == true,
              hasExposedRail(frame, calibration, at: point) else { return false }
        return maskedWhiteBody(frame, calibration, at: point) == true
    }

    private static func maskedWhiteBody(_ frame: GrayFrame, _ calibration: BoardCalibration, at point: Int) -> Bool? {
        let col = Double(point % calibration.size), row = Double(point / calibration.size)
        // A dark marking can imitate a printed rail on a White stone. Inspect
        // the surface on either side, including slightly displaced stones.
        for (dx, dy) in [(0.0,0.0), (-0.24,0), (0.24,0), (0,-0.24), (0,0.24), (-0.40,0), (0.40,0), (0,-0.40), (0,0.40),
                         (-0.40,-0.40), (-0.40,0.40), (0.40,-0.40), (0.40,0.40)] {
            guard let side = fit(frame, calibration, col: col+dx, row: row+dy, stencil: offRailDisk) else { return nil }
            if side.supportsWhite { return true }
        }
        return false
    }

    /// Fresh optical evidence for one crossing in an admitted observation.
    struct OpticalTargetWitness {
        let point: Int
        let size: Int
        let capturedAt: Double
        let resolvesAssignment: Bool
        let permitsUncertainClassification:Bool
        fileprivate init(point: Int, size: Int, capturedAt: Double, resolvesAssignment: Bool=false,
                         permitsUncertainClassification:Bool=false) {
            self.point=point;self.size=size;self.capturedAt=capturedAt;self.resolvesAssignment=resolvesAssignment
            self.permitsUncertainClassification=permitsUncertainClassification
        }
    }

    static func changedEmptyTarget(observation: BoardObservation, expected: [String], point: Int,
                                   frame: GrayFrame, calibration: BoardCalibration,
                                   priorFrame: GrayFrame, priorCalibration: BoardCalibration,
                                   priorExpected: [String]) -> OpticalTargetWitness? {
        let size=calibration.size
        guard size>0,priorCalibration.size==size,observation.size==size,
              expected.count==size*size,priorExpected.count==expected.count,
              observation.readings.count==expected.count,expected.indices.contains(point),
              expected[point]=="white",priorExpected[point]=="empty",
              let stamp=observation.capturedAt,stamp.isFinite,
              observation.handObstructed==false,!observation.lightingBlocked,observation.manualPoints.isEmpty else {return nil}
        var readings=[Int:IntersectionReading]()
        for reading in observation.readings {
            guard (0..<size).contains(reading.row),(0..<size).contains(reading.col),reading.confidence.isFinite,
                  readings.updateValue(reading,forKey:reading.row*size+reading.col)==nil else {return nil}
        }
        guard readings[point]?.occupancy == .uncertain,
              !observation.trackedAssignments.keys.contains(point),!observation.trackedAssignments.values.contains(point),
              supportsExposedBoard(priorFrame,priorCalibration,at:point),
              let currentSurface=surface(frame,calibration,at:point),
              let before=HistoryAppearancePatch.sample(priorFrame,priorCalibration,point),
              let after=HistoryAppearancePatch.sample(frame,calibration,point),!before.matches(after) else {return nil}
        let row=point/size,col=point%size
        let edge=row==0 || col==0 || row==size-1 || col==size-1
        var resolvesAssignment=false
        if !currentSurface.supportsWhite {
            // At an outer edge the printed-cross evidence can be incomplete,
            // and the legacy dome residual is sensitive to the border. Accept
            // that case only with a bright curved dome and a complete centered
            // independent rim that contains this crossing and excludes all
            // neighboring crossings.
            guard edge,edgeWhiteRim(frame,calibration,point:point,observation:observation) != nil else {return nil}
            resolvesAssignment=true
        }
        // A localized new dome must differ from the old crossing while nearby
        // unchanged cells still match. A general exposure change is insufficient.
        var stable=0,neighbors=0
        for row in max(0,point/size-1)...min(size-1,point/size+1) {
            for col in max(0,point%size-1)...min(size-1,point%size+1) {
                let q=row*size+col
                guard q != point else {continue};neighbors+=1
                guard priorExpected[q]==expected[q],
                      let a=HistoryAppearancePatch.sample(priorFrame,priorCalibration,q),
                      let b=HistoryAppearancePatch.sample(frame,calibration,q),a.matches(b) else {continue}
                stable+=1
            }
        }
        guard stable>=min(4,neighbors),stable>=2 else {return nil}
        return .init(point:point,size:size,capturedAt:stamp,resolvesAssignment:resolvesAssignment,
                     permitsUncertainClassification:resolvesAssignment)
    }

    /// Independent samples of the dome and rim establish a current centered
    /// White body when the camera's color classifier cannot resolve it.
    static func hasCenteredWhiteBody(_ frame:GrayFrame,_ calibration:BoardCalibration,at point:Int)->Bool {
        centeredWhiteOutline(frame,calibration,at:point).map {(0.38...0.54).contains($0.radiusCol)} == true
    }

    /// At an outer crossing, a high residual can come from the board border.
    /// Accept the White dome only when current luma/curvature and a complete
    /// centered rim independently agree on this exact crossing.
    private static func edgeWhiteRim(_ frame:GrayFrame,_ calibration:BoardCalibration,point:Int,
                                     observation:BoardObservation)->StoneFootprint? {
        let size=calibration.size
        guard size>2,(0..<size*size).contains(point),observation.size==size,
              observation.handObstructed==false,!observation.lightingBlocked,observation.manualPoints.isEmpty,
              observation.readings.count==size*size,
              !observation.trackedAssignments.keys.contains(point),!observation.trackedAssignments.values.contains(point),
              !observation.coveredGridPoints.contains(point) else {return nil}
        let row=point/size,col=point%size
        guard row==0 || col==0 || row==size-1 || col==size-1,
              let dome=surface(frame,calibration,at:point),dome.mean>=0.70*255,dome.curvature<=(-5),
              dome.residual<=8.0,!hasExposedRail(frame,calibration,at:point),
              let rim=OccupiedStoneOutline.fit(frame:frame,calibration:calibration,point:point,minimumContrast:0.018),
              rim.quality>=11.0/12,
              PhysicalBoardTransitionEvidence.supportsCenteredOutline(rim,at:.init(x:Double(col),y:Double(row))) else {return nil}
        let crossing=ImagePoint(x:Double(col),y:Double(row))
        for r in max(0,row-1)...min(size-1,row+1) {
            for c in max(0,col-1)...min(size-1,col+1) where r != row || c != col {
                if rim.contains(.init(x:Double(c),y:Double(r)),padding:0.04) {return nil}
            }
        }
        guard !observation.centeringEvidence.contains(where:{$0.shape.row*size+$0.shape.col==point ||
            $0.shape.contains(crossing,padding:0.04)}) else {return nil}
        let shapes=observation.footprints+observation.placementFits
        guard !shapes.contains(where:{shape in
            let owner=shape.row*size+shape.col
            if owner==point {return !PhysicalBoardTransitionEvidence.supportsCenteredOutline(shape,at:crossing)}
            return shape.quality>=0.78 && shape.contains(crossing,padding:0.04)
        }) else {return nil}
        return rim
    }

    /// An established stone has a verified crossing as well as current
    /// optics. Allow the fitter's full radius range if its inner ellipse
    /// contains that crossing and the ordinary center bounds still hold.
    static func hasCenteredEstablishedWhiteBody(_ frame:GrayFrame,_ calibration:BoardCalibration,at point:Int)->Bool {
        guard let outline=centeredWhiteOutline(frame,calibration,at:point) else {return false}
        let crossing=ImagePoint(x:Double(point%calibration.size),y:Double(point/calibration.size))
        return PhysicalBoardTransitionEvidence.supportsCenteredOutline(outline,at:crossing)
    }

    private static func centeredWhiteOutline(_ frame:GrayFrame,_ calibration:BoardCalibration,at point:Int)->StoneFootprint? {
        guard surface(frame,calibration,at:point)?.supportsWhite==true,
              !hasExposedRail(frame,calibration,at:point),
              let outline=OccupiedStoneOutline.fit(frame:frame,calibration:calibration,point:point,minimumContrast:0.018),
              outline.quality>=11.0/12 else {return nil}
        return outline
    }

    static func centeredWhiteTarget(observation:BoardObservation,point:Int,
                                    frame:GrayFrame,calibration:BoardCalibration)->OpticalTargetWitness? {
        let size=calibration.size
        guard size>0,observation.size==size, (0..<size*size).contains(point),
              observation.handObstructed==false,!observation.lightingBlocked,observation.manualPoints.isEmpty,
              let stamp=observation.capturedAt,stamp.isFinite,
              let reading=observation.readings.first(where:{$0.row==point/size && $0.col==point%size}),
              reading.occupancy == .uncertain || reading.occupancy == .white && reading.confidence>=0.8 else {return nil}
        if hasCenteredWhiteBody(frame,calibration,at:point) {
            return .init(point:point,size:size,capturedAt:stamp)
        }
        guard edgeWhiteRim(frame,calibration,point:point,observation:observation) != nil else {return nil}
        return .init(point:point,size:size,capturedAt:stamp,resolvesAssignment:true,
                     permitsUncertainClassification:true)
    }

    /// Along the perimeter, two neighboring White domes can have the same
    /// apparent displacement. Locate them as separate disks using both the
    /// color contours and the independently sampled rims at their crossings.
    private static func distinctEdgeWhitePair(_ observation:BoardObservation,point:Int,verified:[String],
                                              frame:GrayFrame,grid:BoardCalibration) -> Bool {
        let size=grid.size,row=point/size,col=point%size
        let horizontal=row==0 || row==size-1
        let vertical=col==0 || col==size-1
        guard horizontal != vertical else {return false}
        let shapes=observation.footprints+observation.placementFits
        let aliases=Set(observation.trackedAssignments.keys).union(observation.trackedAssignments.values)
        func evidence(_ p:Int) -> (body:StoneFootprint,rim:StoneFootprint)? {
            let r=p/size,c=p%size,center=ImagePoint(x:Double(c),y:Double(r))
            let reading=observation.readings[p]
            guard reading.row==r,reading.col==c,reading.occupancy == .white,reading.confidence>=0.8,
                  !aliases.contains(p),!observation.coveredGridPoints.contains(p),
                  !observation.hasFreshEmptyCrossingEvidence(at:p) else {return nil}
            let own=shapes.filter{$0.row==r && $0.col==c}
            guard let body=own.max(by:{$0.quality<$1.quality}),body.quality>=0.86,
                  own.allSatisfy({shape in
                      (0.36...0.60).contains(shape.radiusCol) && (0.36...0.64).contains(shape.radiusRow) &&
                      shape.contains(center) && max(abs(shape.center.x-center.x),abs(shape.center.y-center.y))<0.45
                  }),
                  !shapes.contains(where:{($0.row != r || $0.col != c) && $0.quality>=0.78 && $0.contains(center,padding:0.04)}),
                  !observation.centeringEvidence.contains(where:{$0.shape.contains(center,padding:0.04) &&
                      ($0.shape.row != r || $0.shape.col != c || !$0.shape.contains(center))}),
                  surface(frame,grid,at:body.center)?.supportsWhite==true,
                  let rim=OccupiedStoneOutline.fit(frame:frame,calibration:grid,point:p,minimumContrast:0.018),
                  rim.quality>=11.0/12,PhysicalBoardTransitionEvidence.supportsCenteredOutline(rim,at:center)
                  else {return nil}
            return (body,rim)
        }
        guard observation.readings[point].confidence>=0.95,let target=evidence(point) else {return false}
        let stride=horizontal ? 1:size
        for q in [point-stride,point+stride] where verified[q]=="white" {
            guard let neighbor=evidence(q) else {continue}
            let dx=Double(q%size-col),dy=Double(q/size-row)
            func agrees(_ a:StoneFootprint,_ b:StoneFootprint) -> Bool {
                hypot(b.center.x-a.center.x-dx,b.center.y-a.center.y-dy)<=0.20 &&
                    hypot((b.center.x-a.center.x)/(a.radiusCol+b.radiusCol),
                          (b.center.y-a.center.y)/(a.radiusRow+b.radiusRow))>=0.85
            }
            if agrees(target.body,neighbor.body),agrees(target.rim,neighbor.rim) {return true}
        }
        return false
    }

    /// The apparent dome centers in an oblique view can share an offset from
    /// their contact intersections. Corroborate the target against local,
    /// independently outlined stones already verified on this board.
    static func locallyAlignedWhiteTarget(observation:BoardObservation,point:Int,verified:[String],
                                          frame:GrayFrame,calibration:BoardCalibration,
                                          prior:(GrayFrame,BoardCalibration)?=nil,
                                          decision:((String)->Void)?=nil)->OpticalTargetWitness? {
        let size=calibration.size
        guard size>0,observation.size==size,verified.count==size*size,verified.indices.contains(point),
              verified[point]=="empty",observation.readings.count==verified.count,
              observation.handObstructed==false,!observation.lightingBlocked,observation.manualPoints.isEmpty,
              let stamp=observation.capturedAt,stamp.isFinite,
              !observation.hasFreshEmptyCrossingEvidence(at:point),!hasExposedRail(frame,calibration,at:point) else {
            decision?("pendingWhiteViewOrExposedTarget");return nil
        }
        let aliases=Set(observation.trackedAssignments.keys).union(observation.trackedAssignments.values)
        let row=point/size,col=point%size
        let crossing=ImagePoint(x:Double(col),y:Double(row))
        guard !aliases.contains(point),observation.readings[point].row==row,observation.readings[point].col==col,
              observation.readings[point].occupancy == .white,observation.readings[point].confidence>=0.8,
              !observation.coveredGridPoints.contains(point) else {
            decision?("pendingWhiteLabelOrAlias");return nil
        }
        let edge=row==0 || col==0 || row==size-1 || col==size-1
        if edge,prior==nil,distinctEdgeWhitePair(observation,point:point,verified:verified,frame:frame,grid:calibration) {
            decision?("pendingWhiteDistinctEdgePair")
            return .init(point:point,size:size,capturedAt:stamp,resolvesAssignment:true)
        }
        let shapes=observation.footprints+observation.placementFits
        func own(_ shape:StoneFootprint,_ row:Int,_ col:Int)->Bool {shape.row==row && shape.col==col}
        func plausible(_ shape:StoneFootprint)->Bool {
            shape.quality.isFinite && shape.quality>=0.82 &&
                (0.36...0.57).contains(shape.radiusCol) && (0.36...0.60).contains(shape.radiusRow) &&
                hypot(shape.center.x-Double(shape.col),shape.center.y-Double(shape.row))<=0.36
        }
        let ownShapes=shapes.filter{own($0,row,col)}
        guard let target=ownShapes.max(by:{$0.quality<$1.quality}),edge || target.quality>=0.86,
              ownShapes.allSatisfy({plausible($0) && $0.contains(crossing)}) else {
            decision?("pendingWhiteOrdinaryContour");return nil
        }
        guard let rim=OccupiedStoneOutline.fit(frame:frame,calibration:calibration,point:point,minimumContrast:0.018),
              edge ? rim.quality>=11.0/12 && PhysicalBoardTransitionEvidence.supportsCenteredOutline(rim,at:crossing) :
                plausible(rim) && rim.contains(crossing,padding:-0.08) &&
                    hypot(rim.center.x-crossing.x,rim.center.y-crossing.y)<=0.24,
              hypot(target.center.x-rim.center.x,target.center.y-rim.center.y)<=0.20 else {
            decision?("pendingWhiteIndependentRim");return nil
        }
        let averageDome=fit(frame,calibration,col:(target.center.x+rim.center.x)/2,row:(target.center.y+rim.center.y)/2,
                            stencil:fullDisk)
        // A fixed disk can sample only the pale central plateau in a projected
        // edge stone. Center the second disk on the independent rim and size it
        // to include the curved shoulder while staying inside the measured body.
        guard averageDome?.supportsWhite==true ||
            edge && fit(frame,calibration,col:rim.center.x,row:rim.center.y,stencil:fullDisk,
                        radius:0.85*min(rim.radiusCol,rim.radiusRow))?.supportsWhite==true
              else {decision?("pendingWhiteDome");return nil}
        guard !observation.centeringEvidence.contains(where:{own($0.shape,row,col) || $0.shape.contains(crossing)})
              else {decision?("pendingWhiteCompetingShape");return nil}
        if let (before,priorGrid)=prior {
            guard priorGrid.size==size,supportsExposedBoard(before,priorGrid,at:point),
                  let old=HistoryAppearancePatch.sample(before,priorGrid,point),
                  let current=HistoryAppearancePatch.sample(frame,calibration,point),!old.matches(current) else {
                decision?("pendingWhitePriorCrossing");return nil
            }
        }
        var offsets=[ImagePoint]()
        for r in max(0,row-1)...min(size-1,row+1) {
            for c in max(0,col-1)...min(size-1,col+1) where r != row || c != col {
                let q=r*size+c
                let other=ImagePoint(x:Double(c),y:Double(r))
                guard !ownShapes.contains(where:{$0.contains(other,padding:0.04)}),
                      !rim.contains(other,padding:0.04) else {decision?("pendingWhiteReachesNeighbor");return nil}
                let neighbors=shapes.filter{own($0,r,c)}
                guard !neighbors.contains(where:{$0.contains(crossing,padding:0.04) ||
                    hypot((target.center.x-$0.center.x)/(target.radiusCol+$0.radiusCol),
                          (target.center.y-$0.center.y)/(target.radiusRow+$0.radiusRow))<0.85
                }) else {decision?("pendingWhiteNeighborReachesTarget");return nil}
                let reading=observation.readings[q]
                guard abs(r-row)+abs(c-col)==1,verified[q]=="white",!aliases.contains(q),
                      reading.row==r,reading.col==c,reading.occupancy == .white,reading.confidence>=0.8 else {continue}
                // Near the board edge, the normal contour may be truncated by
                // the wooden border. The independently sampled rim can still
                // establish the neighbor's displacement.
                let independentNeighbor=edge && !observation.coveredGridPoints.contains(q) &&
                    !hasExposedRail(frame,calibration,at:q) ?
                    OccupiedStoneOutline.fit(frame:frame,calibration:calibration,point:q,minimumContrast:0.018).flatMap {
                        $0.quality>=11.0/12 && PhysicalBoardTransitionEvidence.supportsCenteredOutline($0,at:other) &&
                            !$0.contains(crossing,padding:0.04) ? $0:nil
                    } : nil
                if let neighbor=independentNeighbor ??
                    neighbors.filter({plausible($0) && $0.contains(other)}).max(by:{$0.quality<$1.quality}) {
                    offsets.append(.init(x:neighbor.center.x-other.x,y:neighbor.center.y-other.y))
                }
            }
        }
        // Agreeing current outlines can locate an interior target directly.
        // A shared neighboring offset is needed only when the apparent dome
        // centers do not themselves establish ownership of the crossing.
        if !edge,PhysicalBoardTransitionEvidence.supportsCenteredOutline(rim,at:crossing),
           ownShapes.allSatisfy({PhysicalBoardTransitionEvidence.supportsCenteredOutline($0,at:crossing)}) {
            decision?("pendingWhiteDirectCentered")
            return .init(point:point,size:size,capturedAt:stamp,resolvesAssignment:true)
        }
        guard offsets.count>=2,offsets.allSatisfy({a in
            offsets.allSatisfy{b in hypot(a.x-b.x,a.y-b.y)<=0.20}
        }) else {decision?("pendingWhiteLocalOffsets");return nil}
        let dx=offsets.reduce(0){$0+$1.x}/Double(offsets.count)
        let dy=offsets.reduce(0){$0+$1.y}/Double(offsets.count)
        guard hypot(dx,dy)>=0.15,ownShapes.allSatisfy({
            hypot($0.center.x-crossing.x-dx,$0.center.y-crossing.y-dy)<=0.22
        }) else {decision?("pendingWhiteOffsetDisagreement");return nil}
        decision?("pendingWhiteAligned")
        return .init(point:point,size:size,capturedAt:stamp,resolvesAssignment:true)
    }

    static func assess(observation: BoardObservation, expected: [String], point: Int,
                       frame: GrayFrame, calibration: BoardCalibration) -> Set<Int>? {
        let size = calibration.size
        guard size > 0, observation.size == size, expected.count == size*size,
              observation.readings.count == expected.count, expected.indices.contains(point),
              expected[point] == "white", observation.manualPoints.isEmpty,
              observation.handObstructed == false, !observation.lightingBlocked,
              let target = observation.readings.first(where: { $0.row == point/size && $0.col == point%size }),
              target.occupancy == .white, target.confidence >= 0.94,
              surface(frame, calibration, at: point)?.supportsWhite == true else { return nil }
        return unsupportedWhitePoints(observation: observation, expected: expected, frame: frame, calibration: calibration)
    }

    static func unsupportedWhitePoints(observation: BoardObservation, expected: [String],
                                       frame: GrayFrame, calibration: BoardCalibration) -> Set<Int> {
        let size = calibration.size
        guard size > 0, observation.size == size, expected.count == size*size else { return [] }
        var retained = Set<Int>()
        for reading in observation.readings where reading.occupancy == .white && reading.confidence >= 0.8 {
            guard (0..<size).contains(reading.row), (0..<size).contains(reading.col) else { return [] }
            let p = reading.row*size + reading.col
            if expected[p] == "empty", supportsExposedBoard(frame, calibration, at: p) {
                retained.insert(p)
            }
        }
        return retained
    }
}
