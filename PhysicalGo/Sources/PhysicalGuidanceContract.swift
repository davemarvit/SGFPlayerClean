import Foundation

/// Values exchanged with the independent driver; no UI or lifecycle authority.
enum PhysicalGuidanceContract {
    // App consumption of host snapshots can lag optical processing. The host
    // independently enforces live controller/thermal deadlines and stops output;
    // this allowance cannot extend those deadlines or refresh source timestamps.
    static let driverStatusMaxAgeSeconds = 5.0
    struct PlaySession: Codable, Equatable {
        let source: String
        let session: UUID
        let size: Int
        var valid: Bool {["ai","online"].contains(source) && [9,13,19].contains(size)}
    }
    struct HardFault {
        let session: PlaySession
        let requestSequence: Int
        let reason: String
        let detectedAtUptime: Double
    }
    struct ThermalStatus: Codable {
        let policy: String
        var sampleSequence: Int?
        var receivedAtUnix: Double?
        var sampleAgeUpperMs: Double?
        var baseC: Double?
        var tiltC: Double?
        var maxBaseC: Double?
        var maxTiltC: Double?
        var baseTrendCPerMinute: Double?
        var tiltTrendCPerMinute: Double?
        var baseCurrentMA: Double?
        var tiltCurrentMA: Double?
        var baseVoltageV: Double?
        var tiltVoltageV: Double?
        var unavailableReason: String?
        var controllerSession: String?
        var controllerGeneration: Int?
        var controllerEpoch: Int?
        enum Rejection:String,Codable {
            case unavailable,policy,sampleSequence,receiptTimestamp,receiptAfterPublication
            case sampleAge,statusAge,inconsistentCausalAge,expiredCausalAge,temperature,temperatureLimit
        }
        func rejection(statusAge:Double,updatedAtUnix:Double,requireAdmissible:Bool=true)->Rejection? {
            guard unavailableReason==nil else {return .unavailable}
            guard ["warm_hold","cooling"].contains(policy) else {return .policy}
            guard let sampleSequence,sampleSequence>=0 else {return .sampleSequence}
            guard let receivedAtUnix,receivedAtUnix.isFinite,receivedAtUnix>0 else {return .receiptTimestamp}
            guard receivedAtUnix<=updatedAtUnix else {return .receiptAfterPublication}
            guard let age=sampleAgeUpperMs,age.isFinite,age>=0 else {return .sampleAge}
            guard statusAge>=0 else {return .statusAge}
            guard age+0.001 >= (updatedAtUnix-receivedAtUnix)*1000 else {return .inconsistentCausalAge}
            guard age+statusAge*1000<=PhysicalGuidanceContract.driverStatusMaxAgeSeconds*1000 else {return .expiredCausalAge}
            guard let baseC,let tiltC,baseC.isFinite,tiltC.isFinite,
                  (0...255).contains(baseC),(0...255).contains(tiltC) else {return .temperature}
            guard !requireAdmissible || (baseC<50 && tiltC<50) else {return .temperatureLimit}
            return nil
        }
        func fresh(statusAge: Double, updatedAtUnix: Double) -> Bool {
            rejection(statusAge:statusAge,updatedAtUnix:updatedAtUnix,requireAdmissible:false)==nil
        }
        func admissible(statusAge: Double, updatedAtUnix: Double,
                        observeRejection: ((Rejection?) -> Void)?=nil) -> Bool {
            let result=rejection(statusAge:statusAge,updatedAtUnix:updatedAtUnix)
            observeRejection?(result)
            return result==nil
        }
    }
    struct AlignmentPreparation: Codable, Equatable {
        let session: UUID
        let moveNumber: Int
        let size: Int
        let positionConfirmedAtUnix: Double
    }
    struct Target: Codable, Equatable {
        let source: String
        let session: UUID
        let moveNumber: Int
        let size: Int
        let row: Int
        let col: Int
        let black: Bool
        let decisionReceivedAtUnix: Double
        var purpose:String?=nil
        var stoneCenter:ImagePoint?=nil
        var id: String {"\(source)/\(session)/\(moveNumber)"+(purpose.map {"/\($0)/\(row)/\(col)"} ?? "")}
        var cameraRecoveryIdentity: String {
            // Match bridge_lease.target_identity on values decoded from the
            // point JSON. Python decodes the encoder's "-0" as integer zero.
            func number(_ value: Double?) -> String {
                guard let value else {return "-"}
                return value == 0 ? "0" : String(format:"%.17g",value)
            }
            return [source,session.uuidString,String(moveNumber),String(size),String(row),String(col),
                    black ? "1":"0",purpose ?? "-",number(stoneCenter?.x),number(stoneCenter?.y),
                    number(decisionReceivedAtUnix)].joined(separator:"|")
        }
    }
    struct Request: Codable {
        var clockOriginUS: String? = PhysicalBridgeClock.origin
        let schemaVersion: Int
        let producer: UUID
        let sequence: Int
        let sentAtUnix: Double
        let expiresAtUnix: Double
        let action: String
        let reason: String
        let target: Target?
        let cameraContext: String?
        var streamEpoch: UUID?
        var alignmentPreparation: AlignmentPreparation?
        var playSession: PlaySession?
        var retainOnly: Bool?
        var cameraRecovery: Bool? = nil
        var cameraRecoveryTarget: String? = nil
        var completedTarget:String? = nil
    }
    struct EvidenceAfter: Codable, Equatable {
        let streamEpoch: UUID
        let frameID: UInt64
        let timestampSource: String
        var callbackFlushSeconds: Double?
        // Paired with beamOffSinceUnix at the verified stationary H receipt.
        var confirmedDarkUptime:Double?
    }
    /// Immutable actual optical source evidence. Status heartbeats describe
    /// driver liveness; they cannot renew these timestamps or a move's cue.
    struct OpticalEvidence:Codable {
        let policy:String,producer:UUID,requestSequence:Int,target:Target
        let cameraContext:String,streamEpoch:UUID,frameID:UInt64
        let capturedAtUptime:Double,arrivedAtUptime:Double,capturedAtUnix:Double,publishedAtUnix:Double
        let expiresAtUptime:Double,expiresAtUnix:Double
        let controllerSession:String,controllerGeneration:Int
        func current(now:Double,wall:Double,producer:UUID,sequence:Int,target:Target,
                     context:String?,epoch:UUID,thermal:ThermalStatus?,schema:Int)->Bool {
            guard policy=="captured_optical_result_v1",self.producer==producer,
                  requestSequence==sequence,self.target==target,cameraContext==context,
                  streamEpoch==epoch,
                  [capturedAtUptime,arrivedAtUptime,capturedAtUnix,publishedAtUnix,
                   expiresAtUptime,expiresAtUnix,now,wall].allSatisfy({$0.isFinite}),
                  [now-capturedAtUptime,now-arrivedAtUptime,wall-capturedAtUnix,wall-publishedAtUnix]
                    .allSatisfy({(0...5.0).contains($0)}),
                  expiresAtUptime<=min(capturedAtUptime,arrivedAtUptime)+5.0,
                  expiresAtUnix<=min(capturedAtUnix,publishedAtUnix)+5.0,
                  now<=expiresAtUptime,wall<=expiresAtUnix,
                  controllerSession.count==8,controllerSession.allSatisfy({"0123456789ABCDEF".contains($0)}),
                  (1...0xffffffff).contains(controllerGeneration) else {return false}
            // Schema2 additionally binds the proof to the current monitored
            // controller; state-epoch advances do not rewrite pixel evidence.
            return schema != 2 || (thermal?.controllerSession==controllerSession &&
                                   thermal?.controllerGeneration==controllerGeneration)
        }
    }
    struct CalibrationResult: Codable {
        let outcome: String
        let probes: Int
        let elapsedSeconds: Double
    }

    struct LightWindow: Codable {
        let publishedAtUptime, expiresAtUptime, expiresAtUnix: Double
    }
    // A bound for offering another observation, never a light receipt.
    struct EvidenceCutoff: Codable {
        let uptime,unix:Double
    }
    // Independent measurement for maintaining an existing cue during a reach.
    // Keep the approved full-image source and its original expiry immutable.
    struct HandOpticalEvidence:Codable {
        let referenceFrame:UInt64,referenceUptime:Double
        let measurement:OpticalEvidence
    }
    struct DriverStatus: Codable {
        // An optional upper bound on evidence, never a source of illumination.
        // Old detached drivers lack the capability and keep their old contract.
        func lightWindowCurrent(now:Double,wall:Double)->Bool {
            guard let w=lightWindow else {return capabilities?.contains("lightExpiryV1") != true}
            return w.publishedAtUptime <= now && now < w.expiresAtUptime &&
                w.expiresAtUptime < w.publishedAtUptime + CameraFrameTimestamp.safetyMaximumAge &&
                updatedAtUnix <= wall && wall < w.expiresAtUnix && w.expiresAtUnix < updatedAtUnix + CameraFrameTimestamp.safetyMaximumAge
        }
        let schemaVersion: Int
        let producer: UUID
        let sequence: Int
        var clockOriginUS: String?
        let updatedAtUnix: Double
        let mode: String // hardware or simulation; simulation must never imply light
        let state: String // off, approaching, adequate, refining, spot_not_found, fault
        let laserOn: Bool
        let offSinceUnix: Double?
        // Only presentation may use this field. Never infer state or safety
        // evidence from the wording, or discard a fault for missing prose.
        let detail: String?
        var displayDetail: String {
            guard let detail, !detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return state
            }
            return detail
        }
        var evidenceAfter: EvidenceAfter?
        var setupId: String?
        var reasonCode: String?
        var requiresNewRevision: Bool?
        var illuminationConfirmed: Bool?
        var capabilities:[String]?
        var playSession: PlaySession?
        var cameraContext: String?
        var streamEpoch: UUID?
        var motorsHeld: Bool?
        var motorBusPowered: Bool?
        var beamOffSinceUnix: Double?
        var darkEvidenceAfter: EvidenceAfter?
        var thermal: ThermalStatus?
        var opticalEvidence: OpticalEvidence?
        var admissionSuccessor: PhysicalMotorAdmission.Successor?
        var calibrationResult: CalibrationResult?
        var lightWindow: LightWindow?
        var stationaryEvidenceUntil: EvidenceCutoff?
        var handOpticalEvidence: HandOpticalEvidence?
        // Optional cause on the outgoing point only. No permission to emit.
        var expiredLightSequence:Int?
    }
    struct FirstHealthSnapshot:Codable {
        let schemaVersion:Int
        let producer:UUID
        let requestSequence:Int
        let reason:String
        let thermalRejection:String?
        let observedAtUnix:Double
        let observedAtUptime:Double
        let automatic:Bool
        let cache:FileReadProvenance?
        // Exact consumed bytes, base64 in JSON; bounded independently of the
        // writer queue. Normal status documents are only a few kilobytes.
        let statusBytes:Data?
        let originalStatusByteCount:Int
        let statusBytesTruncated:Bool
    }
}
