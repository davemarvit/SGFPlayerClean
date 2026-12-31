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
        var latestScene:(()->StationaryScene?)?
        var nomination:DispatchGroup?
        var activeScene:StationaryScene? {
            if let latestScene {return latestScene()}
            return input.inspection?.scene
        }
        var admitClear:((PhysicalLaserFrameBroker.Frame,CameraAnalysisPipeline.CameraSafety,
                         @escaping ()->Bool,@escaping ()->Void)->Void)?
        var comparison: ((PhysicalLaserFrameBroker.Frame, GrayFrame?, CameraAnalysisPipeline.CameraSafety)->Void)? = nil
    }
    private let lock=NSLock()
    private var configuration:Configuration?
    private var handRecheckAfter:Double?
    private var priorForScheduling:PhysicalLaserFrameBroker.Frame?
    private var visionAnchor:(frame:PhysicalLaserFrameBroker.Frame,scene:UInt64)?
    private var retryPose=false
    private var latestHandAssessment = -Double.infinity
    private let pipeline:CameraAnalysisPipeline
    private let broker:PhysicalLaserFrameBroker
    private let publish:(PhysicalLaserFrameBroker.Frame,CameraAnalysisPipeline.CameraSafety,String,Bool)->Void
    typealias SupplementalDelivery = (CGImage,PhysicalLaserFrameBroker.WorkerTicket,
        CameraAnalysisPipeline.CameraSafety,BoardCalibration,Int,@escaping ()->Void)->Void
    private let publishSupplemental:SupplementalDelivery?
    private let observe:((CGImage,PhysicalLaserFrameBroker.WorkerTicket,CameraAnalysisPipeline.CameraSafety)->Void)?
    private let dotCapture:((CGImage,PhysicalLaserFrameBroker.WorkerTicket,BoardCalibration)->Void)?
    private let alignmentLost:()->Void
    private var alertedAlignment=false
    private let revoked:()->Void
    init(pipeline:CameraAnalysisPipeline,broker:PhysicalLaserFrameBroker,
         publish:@escaping (PhysicalLaserFrameBroker.Frame,CameraAnalysisPipeline.CameraSafety,String,Bool)->Void,
         publishSupplemental:SupplementalDelivery?=nil,
         observe:((CGImage,PhysicalLaserFrameBroker.WorkerTicket,CameraAnalysisPipeline.CameraSafety)->Void)?=nil,
         dotCapture:((CGImage,PhysicalLaserFrameBroker.WorkerTicket,BoardCalibration)->Void)?=nil,
         alignmentLost:@escaping ()->Void = {},
         revoked:@escaping ()->Void = {}) {
        self.alignmentLost=alignmentLost
        self.publishSupplemental=publishSupplemental
        self.pipeline=pipeline;self.broker=broker;self.publish=publish;self.observe=observe;self.revoked=revoked;self.dotCapture=dotCapture
    }
    private func boundInput(_ configuration:Configuration,frame:PhysicalLaserFrameBroker.Frame)->CameraAnalysisPipeline.Input {
        var value=configuration.input
        guard value.inspection != nil else {return value}
        if let scope=configuration.ticket.placementScope,
           scope.sequence==configuration.supplementalSequence,scope.epoch==frame.streamEpoch,
           configuration.ticket.placementProof != nil {
            value.stationaryTarget=scope.target
        }
        func qualified()->StationaryScene? {
            guard let fixed=configuration.activeScene,fixed.revision==configuration.revision,
                  fixed.epoch==frame.streamEpoch,fixed.frameID<frame.frameID,
                  fixed.captured<frame.capturedAtUptime,
                  fixed.sequence==configuration.ticket.placementScope?.sequence,
                  fixed.sequence==nil || fixed.sequence==configuration.supplementalSequence else {return nil}
            return fixed
        }
        guard let fixed=qualified() else {
            // The proof has arrived, but its exact image may still be on
            // the reference queue. Never wait on Main or the camera delegate.
            value.inspection = .init(scene:nil,pending:{
                let due=DispatchTime.now()+0.006
                guard let nomination=configuration.nomination,
                      let sequence=configuration.supplementalSequence,
                      sequence==configuration.ticket.placementScope?.sequence,
                      configuration.ticket.placementProof != nil,
                      frame.freshPresentation(now:ProcessInfo.processInfo.systemUptime,
                                              wall:PhysicalBridgeClock.now()),
                      nomination.wait(timeout:due) == .success,DispatchTime.now()<=due,
                      frame.freshPresentation(now:ProcessInfo.processInfo.systemUptime,
                                              wall:PhysicalBridgeClock.now()) else {return nil}
                return qualified()
            })
            return value
        }
        value.inspection = .init(scene:fixed)
        lock.lock()
        if let active=self.configuration,Self.sameCue(active,configuration) {
            value.priorForScheduling=priorForScheduling
            if let sequence=fixed.sequence,sequence==active.ticket.stationaryCueSequence,
               active.ticket.placementProof != nil,active.activeScene?.frameID==fixed.frameID {
                value.poseSchedulingCutoff=active.ticket.poseSchedulingCutoff
            }
            if let anchor=visionAnchor,anchor.scene==fixed.frameID {value.visionAnchor=anchor.frame}
            value.retryPose=retryPose
        }
        lock.unlock()
        return value
    }
    private func stillActive(_ held:Configuration,_ scene:StationaryScene?)->Bool {
        guard let scene,let live=snapshot else {return false}
        return live.revision==held.revision && live.supplementalSequence==held.supplementalSequence &&
            live.ticket.placementScope==held.ticket.placementScope &&
            live.ticket.frame.streamEpoch==scene.epoch && live.activeScene?.frameID==scene.frameID
    }
    private static func clear(_ evidence:CameraAnalysisPipeline.CameraSafety)->Bool {
        evidence.handObstructed==false && evidence.brokerCalibration != nil &&
            !evidence.exposureFailure && evidence.lightingBlocked==false && !evidence.possibleBoardShift
    }
    func install(_ value:Configuration) {
        lock.lock();defer {lock.unlock()}
        if configuration.map({Self.sameCue($0,value)}) != true {alertedAlignment=false}
        if let previous=configuration,!Self.sameCue(previous,value) {
            visionAnchor=nil;handRecheckAfter=nil;priorForScheduling=nil;retryPose=false;latestHandAssessment = -.infinity
        }
        configuration=value
    }
    func invalidate() {
        lock.lock();configuration=nil;visionAnchor=nil;handRecheckAfter=nil;priorForScheduling=nil;retryPose=false;latestHandAssessment = -.infinity;lock.unlock()
        revoked()
    }
    private static func sameCue(_ first:Configuration,_ second:Configuration)->Bool {
        first.revision==second.revision && first.supplementalSequence==second.supplementalSequence &&
            first.ticket.placementScope==second.ticket.placementScope &&
            first.ticket.frame.streamEpoch==second.ticket.frame.streamEpoch
    }
    func needsHandRecheck(capturedAt:Double,now:Double)->Bool {
        lock.lock();defer {lock.unlock()}
        guard let previous=handRecheckAfter else {return false}
        return capturedAt>previous && now>=previous && now<previous+CameraFrameTimestamp.safetyMaximumAge
    }
    private func observedHand(_ evidence:CameraAnalysisPipeline.CameraSafety,frame:PhysicalLaserFrameBroker.Frame,
                              configuration held:Configuration,primaryScene:StationaryScene?=nil) {
        guard held.supplementalSequence != nil || approach(held) != nil else {return}
        if evidence.heartbeatDetail=="alignment_expired" {
            lock.lock()
            let alert = !alertedAlignment && configuration.map {Self.sameCue($0,held)}==true
            if alert {alertedAlignment=true}
            lock.unlock()
            if alert {alignmentLost()}
        }
        lock.lock();defer {lock.unlock()}
        guard let configuration,Self.sameCue(configuration,held),
              frame.capturedAtUptime>latestHandAssessment else {return}
        latestHandAssessment=frame.capturedAtUptime
        // Consume on every result. Only reliable, empty primary Vision can
        // establish another anchor. Scheduling hints have no authority.
        visionAnchor=nil
        if let scene=primaryScene,scene.sequence != nil,Self.clear(evidence),
           evidence.analysisUnavailable==nil,evidence.poseUnavailable==nil,
           evidence.poseReliable==true,evidence.detectedHands==0,evidence.usedDirectSamples,
           evidence.lightweightHeartbeat,evidence.heartbeatDetail=="stationary_scene" {
            visionAnchor=(frame,scene.frameID)
        }
        priorForScheduling=Self.clear(evidence) ? frame:nil
        guard held.supplementalSequence != nil else {return}
        retryPose=evidence.poseUnavailable == .poseTimeout || evidence.poseUnavailable == .poseSlotBusy
        handRecheckAfter=evidence.handObstructed==nil ? frame.capturedAtUptime:nil
    }
    private func admittedRecheck(_ frame:PhysicalLaserFrameBroker.Frame,configuration held:Configuration) {
        lock.lock();defer {lock.unlock()}
        guard let configuration,Self.sameCue(configuration,held),let previous=handRecheckAfter,
              frame.capturedAtUptime>previous else {return}
        handRecheckAfter=nil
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
    // A pending buffer cannot be relabeled for a new cue or reference.
    struct StationaryScope:Equatable {
        let epoch:UUID
        let revision:Int
        let sequence:Int
        let placement:VerifiedDotMonitor.Scope?
        let anchor:UInt64
    }
    var stationaryScope:StationaryScope? {
        guard let config=supplementalConfiguration(),let sequence=config.supplementalSequence,
              config.input.inspection != nil,let scene=config.activeScene,
              scene.epoch==config.ticket.frame.streamEpoch,scene.revision==config.revision,
              scene.sequence==config.ticket.placementScope?.sequence,
              scene.sequence==nil || scene.sequence==sequence else {return nil}
        return StationaryScope(epoch:scene.epoch,revision:config.revision,sequence:sequence,
                               placement:config.ticket.placementScope,anchor:scene.frameID)
    }

    // The publication closure owns this lifetime even if an early return,
    // timeout, supersession or invalidation prevents delivery.
    final class CheckLifetime {
        private let lock=NSLock()
        private var finished:(()->Void)?
        init(_ finished:@escaping ()->Void) {self.finished=finished}
        func finish() {
            lock.lock();let callback=finished;finished=nil;lock.unlock()
            callback?()
        }
        func finishIfTimedOut(_ evidence:CameraAnalysisPipeline.CameraSafety) {
            if evidence.poseUnavailable == .poseTimeout || evidence.poseUnavailable == .poseSlotBusy {finish()}
        }
        deinit {finish()}
    }

    func prepare(_ image:CGImage,timestamp:CameraFrameTimestamp,supplemental:Bool)->CameraAnalysisPipeline.SafetyPixels? {
        guard let configuration=snapshot,timestamp.source=="cameraPresentation" else {return nil}
        // This hint can only defer work. Admission rechecks the scope and
        // the exact source before using any original pixels.
        let fixed=configuration.input.inspection != nil && configuration.activeScene?.supportsDirect==true
        return pipeline.prepareSafetyPixels(image,capture:timestamp.capturedAt,supplemental:supplemental,
                                            deferConversion:fixed)
    }
    struct Approach:Equatable {
        let scope:VerifiedDotMonitor.Scope
        let revision:Int
        let epoch:UUID
        let context:String
    }
    private func approach(_ config:Configuration)->Approach? {
        guard let sequence=config.ticket.approachSequence,config.supplementalSequence==nil,
              config.input.inspection==nil,let scope=config.ticket.placementScope,
              sequence==scope.sequence,scope.epoch==config.ticket.frame.streamEpoch,
              scope.context==config.ticket.context,config.ticket.stationaryCueSequence==nil,
              config.ticket.placementProof==nil,!config.ticket.darkStandby,
              !config.ticket.alignmentNeedsRecovery,config.input.checkHands,config.input.checkAlignment,
              config.input.trackingFresh,config.ticket.frame.streamEpoch==broker.streamEpoch else {return nil}
        return Approach(scope:scope,revision:config.revision,epoch:config.ticket.frame.streamEpoch,
                        context:config.ticket.context)
    }
    // The hint can schedule a normal capture while Main is still carrying
    // the previous template. Only a matching ticket can use the extra route.
    var requestedApproach:VerifiedDotMonitor.Scope? {
        guard let hint=broker.scheduledApproach,let config=snapshot,
              config.ticket.frame.streamEpoch==hint.epoch,config.ticket.context==hint.context,
              config.supplementalSequence==nil,config.input.inspection==nil,
              !config.ticket.alignmentNeedsRecovery,config.input.checkHands,
              config.input.checkAlignment,config.input.trackingFresh,pipeline.primaryIdle else {return nil}
        return hint
    }
    var idleApproach:Approach? {
        guard pipeline.primaryIdle,let config=snapshot else {return nil}
        return approach(config)
    }
    var idleStationary:StationaryScope? {
        pipeline.primaryIdle ? stationaryScope:nil
    }
    var canSubmitSupplemental:Bool {
        pipeline.canSubmitSupplementalSafety && supplementalConfiguration() != nil
    }
    /// Pixels come from another health-qualified exposure while the normal
    /// capture gate waits. No Main, recognition, shadow, clock or PNG delivery.
    @discardableResult func submitSupplemental(_ image:CGImage,timestamp:CameraFrameTimestamp,
                                               deadline:Double,prepared:CameraAnalysisPipeline.SafetyPixels?=nil,
                                               lifetime:CheckLifetime?=nil)->PhysicalLaserFrameBroker.Frame? {
        guard canSubmitSupplemental,timestamp.capturedAtUnix?.isFinite==true,
              let configuration=supplementalConfiguration(),let sequence=configuration.supplementalSequence,
              let publishSupplemental,
              image.width==configuration.input.target.width,image.height==configuration.input.target.height else {return nil}
        let now=ProcessInfo.processInfo.systemUptime,wall=PhysicalBridgeClock.now()
        let frame=broker.frame(capturedAt:timestamp.capturedAt,timestamp:timestamp,now:now,wall:wall)
        guard frame.freshPresentation(now:now,wall:wall),
              frame.streamEpoch==configuration.ticket.frame.streamEpoch,
              let ticket=broker.workerTicket(frame:frame,cameraID:configuration.ticket.cameraID,
                context:configuration.ticket.context,reference:configuration.ticket.reference,
                alignmentNeedsRecovery:false,capturedAfterUptime:configuration.ticket.capturedAfterUptime) else {return nil}
        var input=boundInput(configuration,frame:frame)
        input.stationaryHandCapture=frame
        input.preparedSafetyPixels=prepared
        input.target=image;input.trackingTime=timestamp.capturedAt;input.originalCaptureUptime=timestamp.capturedAt
        input.handTimestampSource=timestamp.source
        input.traceFields=["frameID":String(frame.frameID),"streamEpoch":frame.streamEpoch.uuidString,
            "configurationRevision":String(configuration.revision),"purpose":"supplemental-capture-safety"]
        let broker=self.broker
        let accepted=pipeline.submitSupplementalSafety(input,scope:"\(configuration.revision)/\(frame.streamEpoch)",deadline:deadline,
            current:{[weak self] in
                guard let current=self?.snapshot else {return false}
                return current.revision==configuration.revision && current.supplementalSequence==sequence &&
                    current.ticket.placementScope==configuration.ticket.placementScope &&
                    current.ticket.frame.streamEpoch==frame.streamEpoch &&
                    broker.workerTicketIsCurrent(ticket,safetyOnly:true)
            },publish:{[weak self] evidence,done in
                defer {lifetime?.finishIfTimedOut(evidence)}
                self?.observedHand(evidence,frame:frame,configuration:configuration)
                if input.inspection != nil,Self.clear(evidence),
                   self?.stillActive(configuration,input.inspection?.scene) != true {done();return}
                guard frame.freshPresentation(now:ProcessInfo.processInfo.systemUptime,
                    wall:PhysicalBridgeClock.now()) else {done();return}
                var checked=evidence
                if checked.visionWaitPrior != nil || checked.surfaceHoldOnly,self?.stillActive(configuration,input.inspection?.scene) != true {
                    checked.visionWaitPrior=nil;checked.quietStationarySurface=false
                }
                publishSupplemental(image,ticket,checked,input.calibration,sequence,done)
            })
        if accepted {admittedRecheck(frame,configuration:configuration)}
        return accepted ? frame:nil
    }

    /// Also used by offline synthetic capture: this is the same production
    /// handoff as a detached, health-qualified AVCapture frame.
    @discardableResult func submit(_ image:CGImage,timestamp:CameraFrameTimestamp,prepared:CameraAnalysisPipeline.SafetyPixels?=nil,
                                   lifetime:CheckLifetime?=nil,extra:Approach?=nil,
                                   refresh:StationaryScope?=nil)->PhysicalLaserFrameBroker.Frame? {
        let snapshot=self.snapshot
        if let refresh {
            guard extra==nil,let snapshot,idleStationary==refresh,
                  snapshot.revision==refresh.revision,snapshot.supplementalSequence==refresh.sequence,
                  snapshot.ticket.placementScope==refresh.placement,
                  snapshot.ticket.frame.streamEpoch==refresh.epoch,
                  snapshot.activeScene?.frameID==refresh.anchor,
                  timestamp.source=="cameraPresentation",timestamp.capturedAtUnix?.isFinite==true else {return nil}
        }
        let metadataOnly=extra != nil || refresh != nil
        if let extra {
            guard let snapshot,approach(snapshot)==extra,pipeline.primaryIdle,
                  timestamp.source=="cameraPresentation",timestamp.capturedAtUnix?.isFinite==true else {return nil}
        }
        let now=ProcessInfo.processInfo.systemUptime
        // Allocate even without a template, on the capture side. Main must not
        // re-tag a queued startup/revoked capture into a later epoch.
        let frame=broker.frame(capturedAt:timestamp.capturedAt,timestamp:timestamp,now:now,
            wall:PhysicalBridgeClock.now())
        guard let snapshot else {return frame}
        guard timestamp.capturedAt.isFinite,now>=timestamp.capturedAt,now<timestamp.capturedAt+CameraFrameTimestamp.safetyMaximumAge else {return frame}
        guard image.width==snapshot.input.target.width,image.height==snapshot.input.target.height else {
            invalidate();return frame
        }
        guard frame.streamEpoch==snapshot.ticket.frame.streamEpoch,
              let ticket=broker.workerTicket(frame:frame,cameraID:snapshot.ticket.cameraID,
                context:snapshot.ticket.context,reference:snapshot.ticket.reference,
                alignmentNeedsRecovery:snapshot.ticket.alignmentNeedsRecovery,
                capturedAfterUptime:snapshot.ticket.capturedAfterUptime) else {return frame}
        var input=boundInput(snapshot,frame:frame)
        // Regular and extra exposures can both belong to the same approach.
        let aiming=approach(snapshot)
        if aiming != nil {
            lock.lock()
            if let live=configuration,Self.sameCue(live,snapshot) {
                input.priorForScheduling=priorForScheduling
            }
            lock.unlock()
        }
        input.aiming=aiming != nil
        input.stationaryHandCapture=timestamp.capturedAtUnix?.isFinite==true ? frame:nil
        input.stationaryPlacement=snapshot.supplementalSequence != nil
        input.preparedSafetyPixels=prepared
        input.target=image;input.trackingTime=timestamp.capturedAt;input.originalCaptureUptime=timestamp.capturedAt
        input.handTimestampSource=timestamp.source
        input.traceFields=["frameID":String(frame.frameID),"streamEpoch":frame.streamEpoch.uuidString,
            "configurationRevision":String(snapshot.revision),"purpose":refresh != nil ? "stationary-full-safety":
                (extra == nil ? "direct-capture-safety":"approach-capture-safety")]
        let broker=self.broker,publish=self.publish,observe=self.observe
        pipeline.submitPendingSafety(input,scope:"\(snapshot.revision)/\(frame.streamEpoch)",
            current:{ [weak self] in
                if let extra {
                    guard let self,let live=self.snapshot,self.approach(live)==extra else {return false}
                }
                if let refresh,self?.stationaryScope != refresh {return false}
                if snapshot.input.inspection != nil {
                    guard let live=self?.snapshot,live.revision==snapshot.revision,
                          live.supplementalSequence==snapshot.supplementalSequence,
                          live.ticket.placementScope==snapshot.ticket.placementScope
                          else {return false}
                }
                return broker.workerTicketIsCurrent(ticket)
            },comparison:extra == nil ? snapshot.comparison.map { observe in
                { pixels, evidence in observe(frame,pixels,evidence) }
            } : nil,publish:{[weak self] evidence in
                defer {lifetime?.finishIfTimedOut(evidence)}
                self?.observedHand(evidence,frame:frame,configuration:snapshot,primaryScene:input.inspection?.scene)
                if (evidence.visionWaitPrior != nil && evidence.delayedOnly) ||
                    (evidence.surfaceHoldOnly && snapshot.ticket.placementProof != nil &&
                     snapshot.ticket.stationaryCueSequence==snapshot.supplementalSequence),
                   let sequence=snapshot.supplementalSequence,let forward=self?.publishSupplemental,
                   self?.stillActive(snapshot,input.inspection?.scene)==true,
                   !ticket.alignmentNeedsRecovery,broker.workerTicketIsCurrent(ticket) {
                    forward(image,ticket,evidence,input.calibration,sequence,{})
                    observe?(image,ticket,evidence)
                    return
                }
                if input.inspection != nil,Self.clear(evidence) {
                    let current:()->Bool = { [weak self] in
                        guard self?.stillActive(snapshot,input.inspection?.scene)==true else {
                            frame.recordPrimaryRefusal("capture","scene")
                            return false
                        }
                        guard broker.workerTicketIsCurrent(ticket) else {
                            frame.recordPrimaryRefusal("capture","ticket")
                            return false
                        }
                        guard frame.freshPresentation(now:ProcessInfo.processInfo.systemUptime,wall:PhysicalBridgeClock.now()) else {
                            frame.recordPrimaryRefusal("capture","presentation")
                            return false
                        }
                        return true
                    }
                    guard current() else {return}
                    guard !ticket.alignmentNeedsRecovery else {
                        frame.recordPrimaryRefusal("capture","alignment")
                        return
                    }
                    if let admit=snapshot.admitClear {
                        admit(frame,evidence,current) {
                            broker.offerWorker(image,ticket:ticket,evidence:evidence,
                                inputCalibration:input.calibration,caller:"capture.directSafety",safetyOnly:metadataOnly)
                            observe?(image,ticket,evidence)
                        }
                        return
                    }
                    // Only the disconnected timing probe uses an unlit scene.
                    guard input.inspection?.scene?.sequence==nil else {
                        frame.recordPrimaryRefusal("capture","no_control")
                        return
                    }
                }
                if let aiming,Self.clear(evidence) {
                    guard let self,let live=self.snapshot,self.approach(live)==aiming,
                          frame.freshPresentation(now:ProcessInfo.processInfo.systemUptime,wall:PhysicalBridgeClock.now())
                          else {return}
                }
                // Send the verdict before asynchronous IO; control never waits
                // for PNG encoding, disk publication or MainActor application.
                publish(frame,evidence,ticket.context,ticket.alignmentNeedsRecovery)
                broker.offerWorker(image,ticket:ticket,evidence:evidence,
                    inputCalibration:input.calibration,caller:"capture.directSafety",safetyOnly:metadataOnly)
                observe?(image,ticket,evidence)
            })
        // Submit safety first. This independent crop never waits for a verdict.
        if extra==nil && !ticket.alignmentNeedsRecovery {dotCapture?(image,ticket,input.calibration)}
        return frame
    }
}
