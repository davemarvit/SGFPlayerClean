import Foundation

/// The selected setup owns its active calibration files. Earlier setups stay
/// on disk for diagnosis but are never searched for current authority.
struct SetupCalibration: Codable, Equatable {
    enum Purpose: String, Codable {
        case continueGame
        case newGame
    }

    struct Grid: Codable, Equatable {
        let calibration: BoardCalibration
        let cameraID: String
        let width: Int
        let height: Int

        func matches(cameraID: String, width: Int, height: Int, size: Int) -> Bool {
            self.cameraID == cameraID && self.width == width && self.height == height && calibration.size == size
        }
    }

    let id: UUID
    let purpose: Purpose

    static func read(at url: URL) throws -> Self? {
        do { return try JSONDecoder().decode(Self.self, from: Data(contentsOf: url)) }
        catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            return nil
        }
    }

    static func save<Value: Encodable>(_ value: Value, at url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(value).write(to: url, options: .atomic)
    }

    func directory(nextTo url: URL) -> URL {
        url.deletingLastPathComponent().appendingPathComponent("Calibration Setups").appendingPathComponent(id.uuidString)
    }

    static func cameraContext(cameraID: String, calibration: BoardCalibration, setup: Self?) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let geometry = (try? encoder.encode(calibration).base64EncodedString()) ?? "unknown"
        // Base64 contains no periods. The legacy grid bytes and their digest
        // remain exact while a commissioned context binds this specific setup.
        let suffix = setup.map { "." + $0.id.uuidString.lowercased() } ?? ""
        return cameraID + "/" + geometry + suffix
    }
}

enum CalibrationSetupAction: CaseIterable, Identifiable {
    case continueGame, newGameNewSetup, newGameSameSetup

    var id: Self {self}

    var title: String {
        switch self {
        case .continueGame: return "Recalibrate and continue current game"
        case .newGameNewSetup: return "New game with a new setup"
        case .newGameSameSetup: return "New game with the same setup"
        }
    }

    var confirmation: String {
        switch self {
        case .continueGame:
            return "Keep the stones in place. Your paused game, clocks and recordings are saved. Recheck the camera and board outline to continue with the screen marker. Laser recalibration requires an empty board."
        case .newGameNewSetup:
            return "End and save the current game, then clear the grid, camera references, board outline and laser calibration. Clear the board for the next setup when you’re ready. Recordings stay saved."
        case .newGameSameSetup:
            return "End and save the current game. The next game uses the current calibration with the usual camera and laser checks."
        }
    }
}
