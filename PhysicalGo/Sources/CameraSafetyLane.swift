import Foundation
import CoreGraphics

/// Capture-side bridge. Configuration is a standing immutable snapshot, not a
/// UI heartbeat. The broker epoch fences it at capture and again at completion.
/// Pixels use the pipeline's one in-flight + newest pending safety slot; every
/// completed hazard is sent to control before any later clear verdict.
final class CameraSafetyLane: @unchecked Sendable {
    struct Configuration {
        let input:CameraAnalysisPipeline.Input
        let revision:Int
        let ticket:PhysicalLaserFrameBroker.WorkerTicket
        var comparison: ((PhysicalLaserFrameBroker.Frame, GrayFrame?, CameraAnalysisPipeline.CameraSafety)->Void)? = nil
    }
    private let lock=NSLock()
    private var configuration:Configuration?
    private let pipeline:CameraAnalysisPipeline
    private let broker:PhysicalLaserFrameBroker
    private let publish:(PhysicalLaserFrameBroker.Frame,CameraAnalysisPipeline.CameraSafety,String,Bool)->Void
    private let observe:((CGImage,PhysicalLaserFrameBroker.WorkerTicket,CameraAnalysisPipeline.CameraSafety)->Void)?
    private let dotCapture:((CGImage,PhysicalLaserFrameBroker.WorkerTicket,BoardCalibration)->Void)?
    private let revoked:()->Void
    init(pipeline:CameraAnalysisPipeline,broker:PhysicalLaserFrameBroker,
         publish:@escaping (PhysicalLaserFrameBroker.Frame,CameraAnalysisPipeline.CameraSafety,String,Bool)->Void,
         observe:((CGImage,PhysicalLaserFrameBroker.WorkerTicket,CameraAnalysisPipeline.CameraSafety)->Void)?=nil,
         dotCapture:((CGImage,PhysicalLaserFrameBroker.WorkerTicket,BoardCalibration)->Void)?=nil,
         revoked:@escaping ()->Void = {}) {
        self.pipeline=pipeline;self.broker=broker;self.publish=publish;self.observe=observe;self.revoked=revoked;self.dotCapture=dotCapture
    }
    func install(_ value:Configuration) {
        lock.lock();configuration=value;lock.unlock()
    }
    func invalidate() {
        lock.lock();configuration=nil;lock.unlock()
        revoked()
    }
    /// Also used by offline synthetic capture: this is the same production
    /// handoff as a detached, health-qualified AVCapture frame.
    @discardableResult func submit(_ image:CGImage,timestamp:CameraFrameTimestamp)->PhysicalLaserFrameBroker.Frame? {
        lock.lock();let snapshot=configuration;lock.unlock()
        let now=ProcessInfo.processInfo.systemUptime
        // Allocate even without a template, on the capture side. Main must not
        // re-tag a queued startup/revoked capture into a later epoch.
        let frame=broker.frame(capturedAt:timestamp.capturedAt,timestamp:timestamp,now:now,
            wall:Date().timeIntervalSince1970)
        guard let snapshot else {return frame}
        guard timestamp.capturedAt.isFinite,now>=timestamp.capturedAt,now-timestamp.capturedAt<=0.2 else {return frame}
        guard image.width==snapshot.input.target.width,image.height==snapshot.input.target.height else {
            invalidate();return frame
        }
        guard frame.streamEpoch==snapshot.ticket.frame.streamEpoch,
              let ticket=broker.workerTicket(frame:frame,cameraID:snapshot.ticket.cameraID,
                context:snapshot.ticket.context,reference:snapshot.ticket.reference,
                alignmentNeedsRecovery:snapshot.ticket.alignmentNeedsRecovery,
                capturedAfterUptime:snapshot.ticket.capturedAfterUptime) else {return frame}
        var input=snapshot.input
        input.target=image;input.trackingTime=timestamp.capturedAt;input.originalCaptureUptime=timestamp.capturedAt
        input.handTimestampSource=timestamp.source
        input.traceFields=["frameID":String(frame.frameID),"streamEpoch":frame.streamEpoch.uuidString,
            "configurationRevision":String(snapshot.revision),"purpose":"direct-capture-safety"]
        let broker=self.broker,publish=self.publish,observe=self.observe
        pipeline.submitPendingSafety(input,scope:"\(snapshot.revision)/\(frame.streamEpoch)",
            current:{broker.workerTicketIsCurrent(ticket)},comparison:snapshot.comparison.map { observe in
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
