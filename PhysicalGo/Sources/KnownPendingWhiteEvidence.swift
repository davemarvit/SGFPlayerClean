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
        let col = Double(point % size), row = Double(point / size)
        return fit(frame, calibration, col: col, row: row, stencil: fullDisk)
    }

    private static func fit(_ frame: GrayFrame, _ calibration: BoardCalibration,
                            col: Double, row: Double, stencil: Stencil) -> Surface? {
        let disk = stencil.samples
        var moments = [Double](repeating: 0, count: 6)
        var levels = [Double]()
        levels.reserveCapacity(disk.count)
        for sample in disk {
            let position = calibration.point(col: col + 0.30*sample.x, row: row + 0.30*sample.y)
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
        fileprivate init(point: Int, size: Int, capturedAt: Double) {
            self.point=point;self.size=size;self.capturedAt=capturedAt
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
              surface(frame,calibration,at:point)?.supportsWhite==true,
              let before=HistoryAppearancePatch.sample(priorFrame,priorCalibration,point),
              let after=HistoryAppearancePatch.sample(frame,calibration,point),!before.matches(after) else {return nil}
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
        return .init(point:point,size:size,capturedAt:stamp)
    }

    /// Independent samples of the dome and rim establish a current centered
    /// White body when the camera's color classifier cannot resolve it.
    static func hasCenteredWhiteBody(_ frame:GrayFrame,_ calibration:BoardCalibration,at point:Int)->Bool {
        guard surface(frame,calibration,at:point)?.supportsWhite==true,
              !hasExposedRail(frame,calibration,at:point),
              let outline=OccupiedStoneOutline.fit(frame:frame,calibration:calibration,point:point,minimumContrast:0.018),
              outline.quality>=11.0/12, (0.38...0.54).contains(outline.radiusCol) else {return false}
        return true
    }

    static func centeredWhiteTarget(observation:BoardObservation,point:Int,
                                    frame:GrayFrame,calibration:BoardCalibration)->OpticalTargetWitness? {
        let size=calibration.size
        guard size>0,observation.size==size, (0..<size*size).contains(point),
              observation.handObstructed==false,!observation.lightingBlocked,observation.manualPoints.isEmpty,
              let stamp=observation.capturedAt,stamp.isFinite,
              let reading=observation.readings.first(where:{$0.row==point/size && $0.col==point%size}),
              reading.occupancy == .uncertain,
              hasCenteredWhiteBody(frame,calibration,at:point) else {return nil}
        return .init(point:point,size:size,capturedAt:stamp)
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
