import Foundation
import ImageIO

@main struct PrintedGridPrecisionTests {
    private struct Replay: Decodable {
        let source: String
        let snapshot: String
        let independent: String?
        let output: String?
        let expectRefinement: Bool
    }

    static func main() throws {
        setbuf(stdout, nil)
        let n = 19
        let corners = [(0.18, 0.13), (0.82, 0.15), (0.84, 0.90), (0.16, 0.87)]
            .map { ImagePoint(x: $0.0, y: $0.1) }
        let prior = BoardCalibration(size: n, corners: corners)!
        let shift = [(-0.21, 0.12), (-0.10, -0.16), (0.12, -0.09), (0.14, 0.13)]
        let indices = [(0.0, 0.0), (18.0, 0.0), (18.0, 18.0), (0.0, 18.0)]
        let moved = BoardCalibration(size: n, corners: zip(indices, shift).map {
            prior.point(col: $0.0 + $1.0, row: $0.1 + $1.1)
        })!
        let wrongPitch = BoardCalibration(size: n, corners: indices.map {
            moved.point(col: $0.0 + 1, row: $0.1)
        })!
        let occupancy: [Occupancy] = (0..<(n * n)).map { index in
            (2...7).contains(index % n) && (3...7).contains(index / n) ? .black : .empty
        }
        func ink(_ truth: BoardCalibration, weak: Bool = false, scattered: Bool = false,
                 occupied: Bool = false) -> (ImagePoint) -> Double? {
            { p in
                guard let uv = truth.gridPoint(for: p) else { return nil }
                let x = uv.x, y = uv.y
                if scattered, x > 6 || y > 6 { return 0.6 }
                if occupied, x >= 1.5, x <= 7.5, y >= 2.5, y <= 7.5 { return 0.16 }
                let outsideX = x < -0.04 || x > 18.04
                let outsideY = y < -0.04 || y > 18.04
                let dx = abs(x - x.rounded()), dy = abs(y - y.rounded())
                let vertical = outsideY || x.rounded() < 0 || x.rounded() > 18 ? 0 : exp(-pow(dx / 0.028, 2))
                let horizontal = outsideX || y.rounded() < 0 || y.rounded() > 18 ? 0 : exp(-pow(dy / 0.028, 2))
                return 0.6 - (weak ? 0.025 : 0.32) * max(vertical, horizontal)
            }
        }
        guard case let .correction(refined)? = PrintedGridPrecision.assess(calibration: prior, expected: occupancy,
                                                                          brightness: ink(moved, occupied: true)) else {
            fatalError("Distributed exposed lines should refine a displaced occupied grid")
        }
        precondition(zip(refined.corners, moved.corners).allSatisfy {
            hypot($0.x - $1.x, $0.y - $1.y) < 0.0006
        }, "Occupied region biased the homography")
        precondition(PrintedGridPrecision.assess(calibration: moved, expected: occupancy, brightness: ink(moved)) == .aligned,
                     "An aligned grid should not churn")
        precondition(PrintedGridPrecision.assess(calibration: prior, expected: occupancy, brightness: { _ in 0.5 }) == nil,
                     "Blank image supplied an apparent grid")
        precondition(PrintedGridPrecision.assess(calibration: prior, expected: occupancy, brightness: ink(moved, weak: true)) == nil,
                     "Weak contrast supplied an apparent grid")
        precondition(PrintedGridPrecision.assess(calibration: prior, expected: occupancy, brightness: ink(moved, scattered: true)) == nil,
                     "A local patch supplied an apparent global grid")
        precondition(PrintedGridPrecision.assess(calibration: wrongPitch, expected: occupancy, brightness: ink(moved)) == nil,
                     "One-pitch alias passed border evidence")
        let alignedInk = ink(moved, occupied: true)
        for phase in [0.0, 0.8, 1.6] {
            let jittered = PrintedGridPrecision.assess(calibration: refined, expected: occupancy) { point in
                alignedInk(point).map { $0 + 0.012 * sin(point.x * 829 + point.y * 671 + phase) }
            }
            precondition(jittered == .aligned, "Small image noise churned a previously corrected grid")
        }
        let hiddenBorder = PrintedGridPrecision.assess(calibration: prior, expected: occupancy) { point in
            guard let uv = moved.gridPoint(for: point) else { return nil }
            if uv.y < 0.8 { return 0.96 }
            return alignedInk(point)
        }
        precondition(hiddenBorder == nil, "An obscured border supplied enough evidence to change the grid")
        print("PASS: Printed-grid precision, occupancy masking, repeated verification, blank/weak/local ink, obscured border and one-pitch alias")

        let pixels = 700
        func raster(_ brightness: (ImagePoint) -> Double?) -> GrayFrame {
            GrayFrame(width:pixels,height:pixels,pixels:(0..<(pixels*pixels)).map { index in
                let point = ImagePoint(x:Double(index % pixels)/Double(pixels-1),y:Double(index / pixels)/Double(pixels-1))
                return UInt8(((brightness(point) ?? 0.6)*255).rounded())
            })
        }
        let visible = raster(ink(moved, occupied:true))
        guard let junctions = PrintedGridJunctions.refine(frame:visible,prior:prior,expected:occupancy) else {
            fatalError("Distributed printed junctions did not refine a small perspective displacement")
        }
        let error = zip(junctions.calibration.corners,moved.corners).map {
            hypot($0.x-$1.x,$0.y-$1.y)*Double(pixels-1)
        }.max()!
        precondition(error < 1.8, "Printed junction fit missed its synthetic grid by \(error) pixels")
        let repeated = PrintedGridJunctions.refine(frame:visible,prior:junctions.calibration,expected:occupancy)
        precondition(repeated?.calibration == junctions.calibration,"Same frame churned verified printed geometry")
        let erasedEdge = raster { point in
            guard let grid=moved.gridPoint(for:point),grid.x>0.17 else {return 0.6}
            return alignedInk(point)
        }
        precondition(PrintedGridJunctions.refine(frame:erasedEdge,prior:prior,expected:occupancy)==nil,
                     "An obscured outer rail let the printed lattice qualify")
        precondition(PrintedGridJunctions.refine(frame:visible,prior:wrongPitch,expected:[]) == nil,
                     "One-pitch alias passed printed junction verification")
        precondition(PrintedGridJunctions.refine(frame:raster({ _ in 0.6 }),prior:prior,expected:[]) == nil,
                     "Blank pixels supplied printed junctions")
        print("PASS: Pixel-accurate printed junctions, repeat, blank frame, obscured outer rail and one-pitch alias")

        if let manifest = ProcessInfo.processInfo.environment["PHYSICAL_GO_PRINTED_GRID_REPLAY"] {
            let cases = try JSONDecoder().decode([Replay].self, from: Data(contentsOf: URL(fileURLWithPath: manifest)))
            for replay in cases { try replayRealFrame(replay) }
        }
    }

    private static func replayRealFrame(_ replay: Replay) throws {
        struct Sample: Decodable { let calibration: BoardCalibration }
        struct Game: Decodable {
            struct Position: Decodable { let cells: [Occupancy] }
            let verifiedPosition: Position
        }
        let directory = URL(fileURLWithPath: replay.source, isDirectory: true)
        let input = try Data(contentsOf: directory.appendingPathComponent("sample.json"))
        let sample = try JSONDecoder().decode(Sample.self, from: input)
        let snapshot = try JSONDecoder().decode(Game.self, from: Data(contentsOf: URL(fileURLWithPath: replay.snapshot)))
        let frameURL = directory.appendingPathComponent("frame.png")
        let image = CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(frameURL as CFURL, nil)!, 0, nil)!
        let start = ProcessInfo.processInfo.systemUptime
        let recovery = try AutoGridDetector.recover(image: image, size: sample.calibration.size,
                                                   previous: sample.calibration, expected: snapshot.verifiedPosition.cells,
                                                   checkPrintedPrecision: true)
        let seconds = ProcessInfo.processInfo.systemUptime - start
        print("\(directory.lastPathComponent): \(recovery.reason), \(Int(seconds * 1000)) ms")
        let refined: Bool
        if case .correction? = recovery.retainedLattice { refined = true } else { refined = false }
        precondition(refined == replay.expectRefinement,
                     "Unexpected precision decision for \(directory.lastPathComponent)")
        guard let candidate = recovery.result?.calibration else { fatalError(recovery.reason) }
        if replay.expectRefinement {
            let repeated = try AutoGridDetector.recover(image: image, size: candidate.size,
                                                       previous: candidate, expected: snapshot.verifiedPosition.cells,
                                                       checkPrintedPrecision: true)
            guard let repeatedGrid = repeated.result?.calibration else { fatalError(repeated.reason) }
            let motion = zip(candidate.corners, repeatedGrid.corners).map {
                hypot(($0.x - $1.x) * Double(image.width - 1), ($0.y - $1.y) * Double(image.height - 1))
            }.max() ?? .infinity
            print("  Recheck changed corners by at most \(motion) px.")
            precondition(repeated.retainedLattice == .aligned && motion == 0,
                         "Rechecking the corrected genuine camera frame caused another material correction")
        }
        if let comparison = replay.independent {
            let independent = try JSONDecoder().decode(Sample.self, from: Data(contentsOf: URL(fileURLWithPath: comparison))).calibration
            func pixels(_ grid: BoardCalibration, _ col: Int, _ row: Int) -> ImagePoint {
                let p = grid.point(col: Double(col), row: Double(row))
                return .init(x: p.x * Double(image.width - 1), y: p.y * Double(image.height - 1))
            }
            var squared = 0.0
            for row in 0..<candidate.size {
                for col in 0..<candidate.size {
                    let native = pixels(candidate, col, row), offline = pixels(independent, col, row)
                    squared += pow(native.x - offline.x, 2) + pow(native.y - offline.y, 2)
                }
            }
            let rms = sqrt(squared / Double(candidate.size * candidate.size))
            let old = pixels(sample.calibration, 2, 0), revised = pixels(candidate, 2, 0), offline = pixels(independent, 2, 0)
            print("  Independent comparison RMS \(rms) px. T17 relative to stored (\(revised.x - old.x), \(revised.y - old.y)) px, difference from independent (\(revised.x - offline.x), \(revised.y - offline.y)) px.")
            precondition(rms <= 1.5 && hypot(revised.x - offline.x, revised.y - offline.y) <= 2,
                         "Native candidate diverged from independent geometry")
        }
        if let output = replay.output {
            var json = try JSONSerialization.jsonObject(with: input) as! [String: Any]
            json["calibration"] = try JSONSerialization.jsonObject(with: JSONEncoder().encode(candidate))
            try JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys])
                .write(to: URL(fileURLWithPath: output), options: .atomic)
        }
    }
}
