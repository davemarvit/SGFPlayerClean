import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import CryptoKit

/// Optional first-loss evidence, independent of bulk recording and its quota.
/// One bounded pair per process. Producers retain immutable references only;
/// neither PNG encoding nor filesystem work runs on a camera/main/broker queue.
final class QualificationLossCapture: @unchecked Sendable {
    struct Verdict: Codable {
        let aligned: Bool
        let handObstructed: Bool?
        let exposureFailure: Bool
        let lightingBlocked: Bool?
        let alignmentNeedsRecovery: Bool
        let possibleBoardShift: Bool
        let caller: String
        let reason: String
        let alignmentOutcome: String?
        let alignmentRejection: String?
        enum CodingKeys:String,CodingKey {
            case aligned,handObstructed,exposureFailure,lightingBlocked,alignmentNeedsRecovery
            case possibleBoardShift,caller,reason,alignmentOutcome,alignmentRejection
        }
        func encode(to encoder:Encoder)throws {
            var c=encoder.container(keyedBy:CodingKeys.self)
            try c.encode(aligned,forKey:.aligned)
            try c.encode(handObstructed,forKey:.handObstructed)
            try c.encode(exposureFailure,forKey:.exposureFailure)
            try c.encode(lightingBlocked,forKey:.lightingBlocked)
            try c.encode(alignmentNeedsRecovery,forKey:.alignmentNeedsRecovery)
            try c.encode(possibleBoardShift,forKey:.possibleBoardShift)
            try c.encode(caller,forKey:.caller);try c.encode(reason,forKey:.reason)
            try c.encode(alignmentOutcome,forKey:.alignmentOutcome)
            try c.encode(alignmentRejection,forKey:.alignmentRejection)
        }
    }
    struct Observation: Codable {
        let frame: PhysicalLaserFrameBroker.Frame
        let cameraID: String
        let cameraContext: String
        let referenceCalibration: BoardCalibration?
        let inputCalibration: BoardCalibration?
        let currentCalibration: BoardCalibration?
        let width: Int
        let height: Int
        let verdict: Verdict
    }
    struct ImageReceipt: Codable {
        let observation: Observation
        let file: String
        let bytes: Int
        let sha256: String
    }
    struct Manifest: Codable {
        var schemaVersion = 1
        var kind = "firstHandClearAlignmentQualificationLoss"
        let previous: ImageReceipt
        let rejected: ImageReceipt
    }
    static let shared: QualificationLossCapture? = {
        guard let path=ProcessInfo.processInfo.environment["PHYSICAL_GO_QUALIFICATION_LOSS_DIRECTORY"],
              path.hasPrefix("/"),path.utf8.count<=4096 else {return nil}
        return QualificationLossCapture(directory:URL(fileURLWithPath:path))
    }()
    let directory: URL
    private let queue=DispatchQueue(label:"PhysicalGo.qualificationLoss",qos:.utility)
    private let lock=NSLock()
    private let pending=DispatchGroup()
    private var previous:(CGImage,Observation)?
    private var preceding:(CGImage,Observation)?
    private var consumed=false
    private let byteLimit:Int
    private let encode:(CGImage)->Data?
    private let write:(Data,URL)throws->Void
    init(directory:URL,byteLimit:Int=32*1024*1024,
         encode:@escaping (CGImage)->Data? = QualificationLossCapture.png,
         write:@escaping (Data,URL)throws->Void = {try $0.write(to:$1,options:.withoutOverwriting)}) {
        self.directory=directory.appendingPathComponent("qualification-loss-"+UUID().uuidString)
        self.byteLimit=max(1,min(byteLimit,32*1024*1024));self.encode=encode;self.write=write
    }
    static func png(_ image:CGImage)->Data? {
        let data=NSMutableData()
        guard let destination=CGImageDestinationCreateWithData(data,UTType.png.identifier as CFString,1,nil) else {return nil}
        CGImageDestinationAddImage(destination,image,nil)
        return CGImageDestinationFinalize(destination) ? data as Data:nil
    }
    /// Called only for broker-accepted, advancing worker verdicts, or an exact
    /// current main completion. Contention drops diagnostics, never authority.
    func observe(_ image:CGImage,_ observation:Observation) {
        guard image.width>0,image.height>0,image.width<=8192,image.height<=8192,
              image.bytesPerRow>0,image.bytesPerRow<=32*1024*1024/image.height,
              observation.cameraID.utf8.count<=4096,observation.cameraContext.utf8.count<=16384,
              observation.verdict.caller.utf8.count<=128,observation.verdict.reason.utf8.count<=512,
              (observation.verdict.alignmentOutcome?.utf8.count ?? 0)<=1024,
              (observation.verdict.alignmentRejection?.utf8.count ?? 0)<=2048,
              lock.try() else {return}
        defer {lock.unlock()}
        guard !consumed else {return}
        let value=observation.verdict
        let matching=previous.map {
            $0.1.frame.streamEpoch==observation.frame.streamEpoch &&
            $0.1.cameraID==observation.cameraID && $0.1.cameraContext==observation.cameraContext
        } ?? false
        if let prior=previous,matching {
            guard observation.frame.frameID>=prior.1.frame.frameID,
                  observation.frame.capturedAtUptime>=prior.1.frame.capturedAtUptime else {return}
        }
        if value.aligned && !value.alignmentNeedsRecovery && !value.exposureFailure &&
           value.handObstructed == false && value.lightingBlocked == false && !value.possibleBoardShift {
            if previous?.1.frame != observation.frame {preceding=matching ? previous:nil}
            previous=(image,observation);return
        }
        // A normal hand entry/unknown hand, exposure or lighting interruption
        // must not consume the one alignment-loss receipt.
        guard matching,value.handObstructed == false,!value.exposureFailure,
              value.lightingBlocked != true,(!value.aligned || value.possibleBoardShift),
              let prior = previous?.1.frame == observation.frame ? preceding:previous,
              prior.1.frame.streamEpoch == observation.frame.streamEpoch,
              prior.1.frame.frameID < observation.frame.frameID else {return}
        consumed=true;previous=nil;preceding=nil;pending.enter()
        queue.async { [self] in
            defer {pending.leave()}
            do {
                guard let before=encode(prior.0),let rejected=encode(image),
                      before.count<=byteLimit,rejected.count<=byteLimit-before.count else {
                    throw CocoaError(.fileWriteOutOfSpace)
                }
                func receipt(_ bytes:Data,_ name:String,_ item:Observation)->ImageReceipt {
                    .init(observation:item,file:name,bytes:bytes.count,
                          sha256:SHA256.hash(data:bytes).map {String(format:"%02x",$0)}.joined())
                }
                let manifest=Manifest(previous:receipt(before,"previous.png",prior.1),
                                      rejected:receipt(rejected,"rejected.png",observation))
                let encoder=JSONEncoder();encoder.outputFormatting=[.prettyPrinted,.sortedKeys]
                let metadata=try encoder.encode(manifest)
                guard metadata.count<=64*1024,metadata.count<=byteLimit-before.count-rejected.count else {
                    throw CocoaError(.fileWriteOutOfSpace)
                }
                try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
                // Exclusive new files, no atomic temporary duplicates. Manifest
                // is written last; absent manifest means an incomplete pair.
                try write(before,directory.appendingPathComponent("previous.png"))
                try write(rejected,directory.appendingPathComponent("rejected.png"))
                try write(metadata,directory.appendingPathComponent("manifest.json"))
                PhysicalLatencyTrace.shared?.record("qualification_loss_retained",fields:[
                    "frameID":String(observation.frame.frameID),"streamEpoch":observation.frame.streamEpoch.uuidString,
                    "caller":value.caller])
            } catch {
                // The one-shot is consumed even on ENOSPC/encoder failure:
                // qualification churn cannot queue retries or more image IO.
                PhysicalLatencyTrace.shared?.record("qualification_loss_capture_failed",fields:[
                    "frameID":String(observation.frame.frameID),"caller":value.caller])
            }
        }
    }
    /// Offline verification only; never wait from a camera/game/control path.
    func waitForTesting(seconds:Double=2)->Bool {pending.wait(timeout:.now()+seconds) == .success}
}
