import Foundation
import CoreGraphics

/// Capture-side bridge. Configuration is a standing immutable snapshot, not a
/// UI heartbeat. The broker epoch fences it at capture and again at completion.
/// Pixels use the pipeline's one in-flight + newest pending safety slot; every
/// completed hazard is sent to control before any later clear verdict.
final class CameraSafetyLane: @unchecked Sendable {
    struct Configuration {
        var input:CameraAnalysisPipeline.Input
        let revision:Int
        let ticket:PhysicalLaserFrameBroker.WorkerTicket
        var supplementalSequence:Int?
        var comparison: ((PhysicalLaserFrameBroker.Frame, GrayFrame?, CameraAnalysisPipeline.CameraSafety)->Void)? = nil
    }
    private let lock=NSLock()
    private var configuration:Configuration?
    private let pipeline:CameraAnalysisPipeline
    private let broker:PhysicalLaserFrameBroker
    private let publish:(PhysicalLaserFrameBroker.Frame,CameraAnalysisPipeline.CameraSafety,String,Bool)->Void
    typealias SupplementalDelivery = (CGImage,PhysicalLaserFrameBroker.WorkerTicket,
        CameraAnalysisPipeline.CameraSafety,BoardCalibration,Int,@escaping ()->Void)->Void
    private let publishSupplemental:SupplementalDelivery?
    private let supplementalDeliverySlot=DispatchSemaphore(value:1)
    private let observe:((CGImage,PhysicalLaserFrameBroker.WorkerTicket,CameraAnalysisPipeline.CameraSafety)->Void)?
    private let dotCapture:((CGImage,PhysicalLaserFrameBroker.WorkerTicket,BoardCalibration)->Void)?
    private let revoked:()->Void
    init(pipeline:CameraAnalysisPipeline,broker:PhysicalLaserFrameBroker,
         publish:@escaping (PhysicalLaserFrameBroker.Frame,CameraAnalysisPipeline.CameraSafety,String,Bool)->Void,
         publishSupplemental:SupplementalDelivery?=nil,
         observe:((CGImage,PhysicalLaserFrameBroker.WorkerTicket,CameraAnalysisPipeline.CameraSafety)->Void)?=nil,
         dotCapture:((CGImage,PhysicalLaserFrameBroker.WorkerTicket,BoardCalibration)->Void)?=nil,
         revoked:@escaping ()->Void = {}) {
        self.publishSupplemental=publishSupplemental
        self.pipeline=pipeline;self.broker=broker;self.publish=publish;self.observe=observe;self.revoked=revoked;self.dotCapture=dotCapture
    }
    private func boundInput(_ configuration:Configuration,frame:PhysicalLaserFrameBroker.Frame)->CameraAnalysisPipeline.Input {
        var value=configuration.input
        guard let request=value.inspection else {return value}
        guard let fixed=request.scene,fixed.revision==configuration.revision,
              fixed.epoch==frame.streamEpoch,fixed.frameID<frame.frameID,
              fixed.captured<frame.capturedAtUptime,
              fixed.sequence==configuration.ticket.placementScope?.sequence,
              fixed.sequence==nil || fixed.sequence==configuration.supplementalSequence else {
            value.inspection = .init(scene:nil)
            return value
        }
        return value
    }
    func install(_ value:Configuration) {
        lock.lock();configuration=value;lock.unlock()
    }
    func invalidate() {
        lock.lock();configuration=nil;lock.unlock()
        revoked()
    }
    private var snapshot:Configuration? {
        lock.lock();defer {lock.unlock()};return configuration
    }
    private func supplementalConfiguration()->Configuration? {
        guard publishSupplemental != nil,let configuration=snapshot,configuration.supplementalSequence != nil,
              !configuration.ticket.alignmentNeedsRecovery,
              configuration.input.checkHands,configuration.input.checkAlignment,
              configuration.input.trackingFresh,configuration.input.printedGridCheck == .disabled,
              broker.streamEpoch==configuration.ticket.frame.streamEpoch else {return nil}
        return configuration
    }
    func prepare(_ image:CGImage,timestamp:CameraFrameTimestamp,supplemental:Bool)->CameraAnalysisPipeline.SafetyPixels? {
        guard snapshot != nil,timestamp.source=="cameraPresentation" else {return nil}
        return pipeline.prepareSafetyPixels(image,capture:timestamp.capturedAt,supplemental:supplemental)
    }
    var canSubmitSupplemental:Bool {
        guard pipeline.canSubmitSupplementalSafety,supplementalConfiguration() != nil,
              supplementalDeliverySlot.wait(timeout:.now()) == .success else {return false}
        supplementalDeliverySlot.signal()
        return true
    }
    /// Pixels come from another health-qualified exposure while the normal
    /// capture gate waits. No Main, recognition, shadow, clock or PNG delivery.
    @discardableResult func submitSupplemental(_ image:CGImage,timestamp:CameraFrameTimestamp,
                                               deadline:Double,prepared:CameraAnalysisPipeline.SafetyPixels?=nil)->PhysicalLaserFrameBroker.Frame? {
        guard canSubmitSupplemental,timestamp.capturedAtUnix?.isFinite==true,
              let configuration=supplementalConfiguration(),let sequence=configuration.supplementalSequence,
              let publishSupplemental,
              image.width==configuration.input.target.width,image.height==configuration.input.target.height else {return nil}
        let now=ProcessInfo.processInfo.systemUptime,wall=Date().timeIntervalSince1970
        let frame=broker.frame(capturedAt:timestamp.capturedAt,timestamp:timestamp,now:now,wall:wall)
        guard frame.freshPresentation(now:now,wall:wall),
              frame.streamEpoch==configuration.ticket.frame.streamEpoch,
              let ticket=broker.workerTicket(frame:frame,cameraID:configuration.ticket.cameraID,
                context:configuration.ticket.context,reference:configuration.ticket.reference,
                alignmentNeedsRecovery:false,capturedAfterUptime:configuration.ticket.capturedAfterUptime) else {return nil}
        var input=boundInput(configuration,frame:frame)
        input.preparedSafetyPixels=prepared
        input.target=image;input.trackingTime=timestamp.capturedAt;input.originalCaptureUptime=timestamp.capturedAt
        input.handTimestampSource=timestamp.source
        input.traceFields=["frameID":String(frame.frameID),"streamEpoch":frame.streamEpoch.uuidString,
            "configurationRevision":String(configuration.revision),"purpose":"supplemental-capture-safety"]
        let broker=self.broker,slot=supplementalDeliverySlot
        let accepted=pipeline.submitSupplementalSafety(input,scope:"\(configuration.revision)/\(frame.streamEpoch)",deadline:deadline,
            current:{[weak self] in
                guard let current=self?.snapshot else {return false}
                return current.revision==configuration.revision && current.supplementalSequence==sequence &&
                    current.ticket.placementScope==configuration.ticket.placementScope &&
                    current.input.inspection?.scene?.frameID==configuration.input.inspection?.scene?.frameID &&
                    current.ticket.frame.streamEpoch==frame.streamEpoch &&
                    broker.workerTicketIsCurrent(ticket,safetyOnly:true)
            },publish:{evidence in
                guard frame.freshPresentation(now:ProcessInfo.processInfo.systemUptime,
                    wall:Date().timeIntervalSince1970),slot.wait(timeout:.now()) == .success else {return}
                publishSupplemental(image,ticket,evidence,input.calibration,sequence,{slot.signal()})
            })
        return accepted ? frame:nil
    }

    /// Also used by offline synthetic capture: this is the same production
    /// handoff as a detached, health-qualified AVCapture frame.
    @discardableResult func submit(_ image:CGImage,timestamp:CameraFrameTimestamp,prepared:CameraAnalysisPipeline.SafetyPixels?=nil)->PhysicalLaserFrameBroker.Frame? {
        let snapshot=self.snapshot
        let now=ProcessInfo.processInfo.systemUptime
        // Allocate even without a template, on the capture side. Main must not
        // re-tag a queued startup/revoked capture into a later epoch.
        let frame=broker.frame(capturedAt:timestamp.capturedAt,timestamp:timestamp,now:now,
            wall:Date().timeIntervalSince1970)
        guard let snapshot else {return frame}
        guard timestamp.capturedAt.isFinite,now>=timestamp.capturedAt,now-timestamp.capturedAt<0.2 else {return frame}
        guard image.width==snapshot.input.target.width,image.height==snapshot.input.target.height else {
            invalidate();return frame
        }
        guard frame.streamEpoch==snapshot.ticket.frame.streamEpoch,
              let ticket=broker.workerTicket(frame:frame,cameraID:snapshot.ticket.cameraID,
                context:snapshot.ticket.context,reference:snapshot.ticket.reference,
                alignmentNeedsRecovery:snapshot.ticket.alignmentNeedsRecovery,
                capturedAfterUptime:snapshot.ticket.capturedAfterUptime) else {return frame}
        var input=boundInput(snapshot,frame:frame)
        input.stationaryPlacement=snapshot.supplementalSequence != nil
        input.preparedSafetyPixels=prepared
        input.target=image;input.trackingTime=timestamp.capturedAt;input.originalCaptureUptime=timestamp.capturedAt
        input.handTimestampSource=timestamp.source
        input.traceFields=["frameID":String(frame.frameID),"streamEpoch":frame.streamEpoch.uuidString,
            "configurationRevision":String(snapshot.revision),"purpose":"direct-capture-safety"]
        let broker=self.broker,publish=self.publish,observe=self.observe
        pipeline.submitPendingSafety(input,scope:"\(snapshot.revision)/\(frame.streamEpoch)",
            current:{ [weak self] in
                if snapshot.input.inspection != nil {
                    guard let live=self?.snapshot,live.revision==snapshot.revision,
                          live.supplementalSequence==snapshot.supplementalSequence,
                          live.ticket.placementScope==snapshot.ticket.placementScope,
                          live.input.inspection?.scene?.frameID==snapshot.input.inspection?.scene?.frameID
                          else {return false}
                }
                return broker.workerTicketIsCurrent(ticket)
            },comparison:snapshot.comparison.map { observe in
                { pixels, evidence in observe(frame,pixels,evidence) }
            },publish:{evidence in
                // Send the verdict before asynchronous IO; control never waits
                // for PNG encoding, disk publication or MainActor application.
                publish(frame,evidence,ticket.context,ticket.alignmentNeedsRecovery)
                broker.offerWorker(image,ticket:ticket,evidence:evidence,
                    inputCalibration:input.calibration,caller:"capture.directSafety")
                observe?(image,ticket,evidence)
            })
        // Submit safety first. This independent crop never waits for a verdict.
        if !ticket.alignmentNeedsRecovery {dotCapture?(image,ticket,input.calibration)}
        return frame
    }
}
