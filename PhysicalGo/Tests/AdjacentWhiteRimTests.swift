import CoreGraphics
import Foundation
import ImageIO

/// Spatial checks of the failed frame. Altered pixels and simulated acquisition
/// times are controls for the detector only.
@main enum AdjacentWhiteRimTests {
    struct Metadata: Decodable {
        let currentCalibration, referenceCalibration: BoardCalibration
        let readings: [IntersectionReading]
    }
    static func main() throws {
        let root = URL(fileURLWithPath: "PhysicalGo/Tests/Fixtures/AdjacentWhiteRim")
        func photo(_ name: String) -> CGImage {
            let url = root.appendingPathComponent(name) as CFURL
            return CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(url,nil)!,0,nil)!
        }
        let meta = try JSONDecoder().decode(Metadata.self, from: Data(contentsOf: root.appendingPathComponent("metadata.json")))
        let board = photo("board.png")
        let frame = GrayFrame(image: board)!.preparingPatchSamples()
        let reference = GrayFrame(image: photo("empty.png"))!.preparingPatchSamples()
        struct Retry: Decodable {
            let readings: [IntersectionReading]
            struct Frame: Decodable { let capturedAtUptime: Double }
            let frame: Frame
        }
        let retry = try JSONDecoder().decode(Retry.self, from: Data(contentsOf: root.appendingPathComponent("strong-line.json")))
        let retryFrame = GrayFrame(image: photo("strong-line.png"))!.preparingPatchSamples()
        precondition(retry.readings[90].occupancy == .uncertain)
        var result = BoardDetector.detect(frame: retryFrame, reference: reference, calibration: meta.currentCalibration,
                                          threshold: 0.13, referenceCalibration: meta.referenceCalibration,
                                          capturedAt: retry.frame.capturedAtUptime)!
        result.handObstructed = false
        precondition(result.readings[90].occupancy == .empty && result.hasFreshEmptyCrossingEvidence(at: 90))
        let proof = result.emptyCrossingEvidence[90]!
        precondition(proof.support.railMatches == [4, 2] && proof.support.railSamples == [4, 2])
        precondition(proof.whiteOccluders?.map { $0.reading.row * 19 + $0.reading.col } == [109])
        precondition(result.readings[109] == retry.readings[109])
        for i in retry.readings.indices where i != 90 {
            precondition(result.readings[i].occupancy == retry.readings[i].occupancy, "Other reading changed at index \(i)")
        }
        let failures = run(original: board, frame: frame, calibration: meta.currentCalibration,
                           manifestReadings: meta.readings, requireFix: true) { image, time in
            var result = BoardDetector.detect(frame: image, reference: reference, calibration: meta.currentCalibration,
                                              threshold: 0.13, referenceCalibration: meta.referenceCalibration,
                                              capturedAt: time)!
            result.handObstructed = false
            return result
        }
        precondition(failures.isEmpty, failures.joined(separator: ", "))
        print("PASS: adjacent white rim and occupied crossing controls")
    }

    private struct Cover {
        let name: String
        let x, y, radius: Double
        let rgb: (UInt8, UInt8, UInt8)
    }

    static func run(
        original: CGImage, frame: GrayFrame, calibration: BoardCalibration,
        manifestReadings: [IntersectionReading], requireFix: Bool,
        detect: (GrayFrame, Double?) -> BoardObservation
    ) -> [String] {
        let target = 90
        let neighbor = 109
        let capture = 701006.9399001674
        var failures: [String] = []
        func check(_ pass: Bool, _ detail: String) {
            if !pass { failures.append(detail) }
        }
        let observation = detect(frame, capture)
        check(observation.readings[neighbor] == manifestReadings[neighbor], "F15 reading changed")
        let previouslyOccupied = manifestReadings.indices.filter { manifestReadings[$0].occupancy.stone != nil }
        check(previouslyOccupied.allSatisfy {
            observation.readings[$0].occupancy == manifestReadings[$0].occupancy
        }, "An originally recognized stone changed color or became unread")
        let exactEvidence = observation.emptyCrossingEvidence[target]
        if requireFix {
            check(observation.readings[target].occupancy == .empty, "Original E15 must read empty")
            check(observation.hasFreshEmptyCrossingEvidence(at: target), "Original E15 lacks fresh crossing evidence")
            check(exactEvidence?.whiteOccluders?.map { $0.reading.row * 19 + $0.reading.col } == [neighbor],
                  "Original proof must identify F15 as the pixel occluder")
            check(detect(frame, nil).emptyCrossingEvidence[target] == nil,
                  "Missing acquisition time must suppress the proof")
            var obstructed = observation
            obstructed.handObstructed = true
            check(!obstructed.hasFreshEmptyCrossingEvidence(at: target), "Hand obstruction must invalidate the proof")
        }
        print("REGRESSION", "original", observation.readings[target].occupancy,
              observation.readings[target].confidence, "evidence", String(describing: exactEvidence?.support))

        for gain in [0.94, 0.97, 1.03, 1.06] {
            let replay = detect(frame.scaledLuminance(by: gain), capture + 0.1)
            let targetReading = replay.readings[target]
            print("GAIN", gain, targetReading.occupancy, targetReading.confidence,
                  "proof", replay.hasFreshEmptyCrossingEvidence(at: target))
            check(targetReading.occupancy.stone == nil, "Gain \(gain) invented a stone at original E15")
            if let evidence = replay.emptyCrossingEvidence[target] {
                check(evidence.capturedAt == capture + 0.1, "Gain \(gain) reused original capture time")
                check(exactEvidence?.frameID != evidence.frameID, "Gain \(gain) reused original frame identity")
            }
        }

        let width = frame.width, height = frame.height
        var rgba = [UInt8](repeating: 0, count: width * height * 4)
        let rendered = rgba.withUnsafeMutableBytes { raw -> Bool in
            let flags = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                           bytesPerRow: width * 4, space: space, bitmapInfo: flags)
            else { return false }
            context.draw(original, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard rendered else { return failures + ["Could not render original color pixels for controls"] }
        let dark: (UInt8, UInt8, UInt8) = (20, 20, 20)
        let pale: (UInt8, UInt8, UInt8) = (245, 245, 245)
        let covers = [
            Cover(name: "center black", x: 14, y: 4, radius: 0.46, rgb: dark),
            Cover(name: "center white", x: 14, y: 4, radius: 0.46, rgb: pale),
            Cover(name: "off-center black east", x: 14.28, y: 4, radius: 0.44, rgb: dark),
            Cover(name: "off-center white east", x: 14.28, y: 4, radius: 0.44, rgb: pale),
            Cover(name: "off-center black west", x: 13.70, y: 4, radius: 0.44, rgb: dark),
            Cover(name: "off-center white west", x: 13.70, y: 4, radius: 0.44, rgb: pale),
            Cover(name: "off-center black away from F15", x: 14, y: 3.67, radius: 0.44, rgb: dark),
            Cover(name: "off-center white away from F15", x: 14, y: 3.67, radius: 0.44, rgb: pale),
            Cover(name: "off-center black toward F15", x: 14, y: 4.35, radius: 0.44, rgb: dark),
            Cover(name: "off-center white toward F15", x: 14, y: 4.35, radius: 0.44, rgb: pale),
            Cover(name: "black over the crossing", x: 14, y: 4, radius: 0.20, rgb: dark),
            Cover(name: "white over the crossing", x: 14, y: 4, radius: 0.20, rgb: pale),
            Cover(name: "matched wood covers printing", x: 14, y: 4, radius: 0.46, rgb: (183, 173, 154)),
        ]
        for cover in covers {
            var colors = rgba
            var luminance = frame.pixels
            let center = calibration.point(col: cover.x, row: cover.y)
            let cx = Int(center.x * Double(width - 1)), cy = Int(center.y * Double(height - 1))
            let gray = UInt8((Double(cover.rgb.0) * 0.2126 + Double(cover.rgb.1) * 0.7152
                              + Double(cover.rgb.2) * 0.0722).rounded())
            for py in max(0, cy - 48)...min(height - 1, cy + 48) {
                for px in max(0, cx - 48)...min(width - 1, cx + 48) {
                    let pixel = ImagePoint(x: Double(px) / Double(width - 1), y: Double(py) / Double(height - 1))
                    guard let point = calibration.gridPoint(for: pixel),
                          hypot(point.x - cover.x, point.y - cover.y) <= cover.radius
                    else { continue }
                    let i = py * width + px
                    luminance[i] = gray
                    colors[i * 4] = cover.rgb.0
                    colors[i * 4 + 1] = cover.rgb.1
                    colors[i * 4 + 2] = cover.rgb.2
                }
            }
            let altered = GrayFrame(width: width, height: height, pixels: luminance, colorBytes: colors)
            let result = detect(altered, capture + 0.2)
            let reading = result.readings[target]
            let proof = result.hasFreshEmptyCrossingEvidence(at: target)
            print("COVER", cover.name, reading.occupancy, reading.confidence, "proof", proof)
            check(reading.occupancy != .empty && !proof, "\(cover.name) certified E15 empty")
        }
        for failure in failures { print("FAIL", failure) }
        return failures
    }
}
