import AVFoundation
import CoreImage
import OSLog
import AppKit

/// Public callbacks and start/stop are main-thread only; session state stays on queue.
final class CameraCapture: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    private var session: AVCaptureSession?
    private var currentOutput: AVCaptureVideoDataOutput?
    private let queue = DispatchQueue(label: "PhysicalGo.camera", qos: .userInteractive)
    private let context = CIContext(options: [.cacheIntermediates: false])
    private let logger = Logger(subsystem: "com.davemarvit.PhysicalGo", category: "Camera")
    private var cadence=CameraProcessingCadence()
    private var timingClock:LocalClockEngine?
    private var laserGuidance=false
    private struct Delivery {
        let image:CGImage
        let timestamp:CameraFrameTimestamp
        let request:Int
        let stream:Int
        let enqueued:Double?
        let laserFrame:PhysicalLaserFrameBroker.Frame?
    }
    private let delivery=LatestCameraDelivery<Delivery>()
    private var lastPTS: CMTime?
    private var sourceTiming=SourceTiming()
    // At most one unprocessed camera buffer stays on this queue. Only the
    // selected exposure is detached, fingerprinted, converted and examined.
    // No capture-pool buffer crosses to the analysis or publication queues.
    private struct WaitingFrame {
        let buffer:CVPixelBuffer
        let pts:CMTime
        let stamp:CameraFrameTimestamp
        let generation:UInt64
        let scope:CameraSafetyLane.StationaryScope
    }
    private var stationaryWork=LatestSafetyWork<WaitingFrame>()
    private var stationaryScope:CameraSafetyLane.StationaryScope?
    private var supplementalAfter = -Double.infinity
    private struct SourceTiming {
        var began:Double?
        var previousArrival:Double?
        var previousPresentation:Double?
        var callbacks=0,drops=0,presentationTimestamps=0
        var longestCallbackGap=0.0,longestPresentationGap=0.0,largestDeliveryAge=0.0

        mutating func record(_ timestamp:CameraFrameTimestamp,stream:Int) {
            guard CameraStageTiming.enabled,let trace=PhysicalLatencyTrace.shared else {return}
            let now=timestamp.arrivedAt
            let window=began ?? now
            began=window
            callbacks+=1
            if let previousArrival {longestCallbackGap=max(longestCallbackGap,now-previousArrival)}
            previousArrival=now
            if timestamp.source=="cameraPresentation",let presentation=timestamp.presentationSeconds {
                presentationTimestamps+=1
                if let previousPresentation {longestPresentationGap=max(longestPresentationGap,presentation-previousPresentation)}
                previousPresentation=presentation
                largestDeliveryAge=max(largestDeliveryAge,now-timestamp.capturedAt)
            }
            guard now-window>=1 else {return}
            trace.record("camera_delegate_cadence",fields:["cameraStream":String(stream)],metrics:[
                "windowSeconds":now-window,"callbacks":Double(callbacks),"droppedCallbacks":Double(drops),
                "presentationTimestamps":Double(presentationTimestamps),"longestCallbackGapSeconds":longestCallbackGap,
                "longestPresentationGapSeconds":longestPresentationGap,"largestDeliveryAgeSeconds":largestDeliveryAge])
            self=SourceTiming(began:now,previousArrival:now,previousPresentation:previousPresentation)
        }
    }
    private var health = CameraHealth()
    private var feedHealth = CameraFeedHealth()
    private var timer: DispatchSourceTimer?
    private var deviceID = ""
    private var deviceName = "Camera"
    private let visionWarmup=BoardHandDetector.Warmup()
    private var waitingForFirstFrame = true
    private var retryPending = false
    private var stream = 0
    private var request = 0 // main thread: rejects deliveries queued before Stop or a new Start.
    private var queueRequest = 0
    var onFrame: ((CGImage, Double) -> Void)?
    var onTimedFrame:((CGImage,CameraFrameTimestamp)->Void)?
    var onScopedFrame:((CGImage,CameraFrameTimestamp,PhysicalLaserFrameBroker.Frame?)->Void)?
    private let safetyLock=NSLock()
    private var safetyLane:CameraSafetyLane?
    func configureSafetyLane(_ lane:CameraSafetyLane) {
        safetyLock.lock();safetyLane=lane;safetyLock.unlock()
    }
    private func currentSafetyLane()->CameraSafetyLane? {
        safetyLock.lock();defer {safetyLock.unlock()};return safetyLane
    }
    var onStatus: ((String, CameraState) -> Void)?
    private var observers = [NSObjectProtocol]()
    private var wakeObserver:NSObjectProtocol?

    func setTimingClock(_ clock:LocalClockEngine?,laserGuidance:Bool=false) {
        dispatchPrecondition(condition:.onQueue(.main))
        queue.async { [weak self] in self?.timingClock=clock;self?.laserGuidance=laserGuidance }
    }

    override init() {
        super.init()
        wakeObserver=NSWorkspace.shared.notificationCenter.addObserver(forName:NSWorkspace.didWakeNotification,object:nil,queue:nil) { [weak self] _ in
            self?.queue.async { [weak self] in
                guard let self,self.health.wake(now:ProcessInfo.processInfo.systemUptime) else {return}
                self.endSession();self.installWatchdog();self.configure()
            }
        }
        observers.append(NotificationCenter.default.addObserver(forName:AVCaptureDevice.wasConnectedNotification,object:nil,queue:nil) { [weak self] note in
            guard let device=note.object as? AVCaptureDevice else {return}
            let connectedID=device.uniqueID
            self?.queue.async { [weak self] in
                guard let self,connectedID==self.deviceID,!self.health.active,
                      self.health.wake(now:ProcessInfo.processInfo.systemUptime) else {return}
                self.endSession();self.installWatchdog();self.configure()
            }
        })
        for name in [AVCaptureSession.runtimeErrorNotification, AVCaptureSession.wasInterruptedNotification, AVCaptureSession.interruptionEndedNotification] {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: nil) { [weak self] note in
                guard let source = note.object as? AVCaptureSession else { return }
                let error = (note.userInfo?[AVCaptureSessionErrorKey] as? NSError)?.localizedDescription
                self?.queue.async { [weak self] in
                    guard let self, source === self.session, self.health.active, !self.retryPending else { return }
                    let reason = error ?? (name == AVCaptureSession.interruptionEndedNotification ? "Camera interruption ended" : "Camera stream interrupted")
                    self.recover(reason: reason, force: true)
                }
            })
        }
    }
    deinit {
        timer?.cancel(); observers.forEach(NotificationCenter.default.removeObserver)
        if let wakeObserver {NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)}
    }
    static func devices() -> [AVCaptureDevice] {
        AVCaptureDevice.DiscoverySession(deviceTypes: [.builtInWideAngleCamera, .external, .continuityCamera], mediaType: .video, position: .unspecified).devices
    }
    private func status(_ message: String, state: CameraState) {
        let token = queueRequest
        logger.notice("\(message, privacy: .public)")
        DispatchQueue.main.async { [weak self] in
            guard let self, self.request == token else { return }
            self.onStatus?(message, state)
        }
    }
    func start(deviceID: String) {
        dispatchPrecondition(condition: .onQueue(.main))
        request += 1
        delivery.invalidate()
        let token = request
        queue.async { [weak self] in
            guard let self else { return }
            self.queueRequest = token; self.endSession(); self.health.stop()
            self.timer?.cancel(); self.timer = nil
            self.deviceID = deviceID
            let authorized: (Bool) -> Void = { [weak self] granted in
                guard let self else { return }
                self.queue.async {
                    guard token == self.queueRequest else { return }
                    guard granted else {
                        self.status("Camera access is off. Enable Physical Go in System Settings → Privacy & Security → Camera.", state: .failed)
                        return
                    }
                    self.health.start(now: ProcessInfo.processInfo.systemUptime)
                    self.installWatchdog()
                    self.configure()
                }
            }
            switch AVCaptureDevice.authorizationStatus(for: .video) {
            case .authorized: authorized(true)
            case .notDetermined: AVCaptureDevice.requestAccess(for: .video, completionHandler: authorized)
            default: authorized(false)
            }
        }
    }
    private func installWatchdog() {
        timer?.cancel()
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now()+1, repeating: 1)
        timer.setEventHandler { [weak self] in self?.recover(reason: "No fresh camera frames", force: false) }
        self.timer = timer; timer.resume()
    }
    private func endSession() {
        currentSafetyLane()?.invalidate()
        stationaryWork.reset();stationaryScope=nil
        stream += 1
        delivery.invalidate()
        retryPending = false
        currentOutput?.setSampleBufferDelegate(nil, queue: nil)
        currentOutput = nil
        let old = session; session = nil // Ignore notifications from the intentional teardown.
        old?.stopRunning()
    }
    private func configure() {
        guard health.active else { return }
        guard let device = Self.devices().first(where: { $0.uniqueID == deviceID }) else {
            status("Camera unavailable. Waiting to reconnect…", state: .recovering)
            return // Watchdog provides a bounded retry if a USB camera temporarily disappears.
        }
        deviceName = device.localizedName
        do {
            let input = try AVCaptureDeviceInput(device: device)
            let captureSession = AVCaptureSession()
            session = captureSession
            captureSession.beginConfiguration()
            guard captureSession.canAddInput(input) else {
                captureSession.commitConfiguration(); fail("This camera input is unavailable."); return
            }
            captureSession.addInput(input)
            if captureSession.canSetSessionPreset(.hd1920x1080) { captureSession.sessionPreset = .hd1920x1080 }
            else { captureSession.sessionPreset = .high }
            let output = AVCaptureVideoDataOutput()
            output.alwaysDiscardsLateVideoFrames = true
            output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
            guard captureSession.canAddOutput(output) else {
                captureSession.commitConfiguration(); fail("This camera format is unavailable."); return
            }
            captureSession.addOutput(output); currentOutput = output
            output.setSampleBufferDelegate(self, queue: queue)
            if let connection = output.connection(with: .video), connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false; connection.isVideoMirrored = false
            }
            captureSession.commitConfiguration()
            cadence=CameraProcessingCadence();feedHealth=CameraFeedHealth();lastPTS=nil
            sourceTiming=SourceTiming();supplementalAfter = -.infinity;waitingForFirstFrame=true
            status("Waiting for frames · \(deviceName)", state: .starting)
            // Compute only, in parallel with camera negotiation. Neither
            // capture nor publication ever waits for the warmup.
            visionWarmup.start(stream:stream)
            captureSession.startRunning()
            // Live is reported only from a successfully converted, advancing camera frame.
        } catch {
            logger.error("Camera configuration failed: \(error.localizedDescription, privacy: .public)")
            status("Could not open camera; retrying…", state: .recovering)
        }
    }
    private func recover(reason: String, force: Bool) {
        guard !retryPending else { return }
        switch health.check(now: ProcessInfo.processInfo.systemUptime, force: force) {
        case .none: return
        case .failed:
            fail("Camera could not recover a usable live image. Check the phone or cable, then choose Restart camera.")
        case .restart(let attempt):
            endSession(); retryPending = true
            status("\(reason). Reconnecting (\(attempt)/2)…", state: .recovering)
            let token = queueRequest, expectedStream = stream
            queue.asyncAfter(deadline: .now()+0.75) { [weak self] in
                guard let self, self.queueRequest == token, self.stream == expectedStream, self.health.active else { return }
                self.retryPending = false; self.configure()
            }
        }
    }
    private func fail(_ message: String) {
        // Retain the user's camera intent after exhausted watchdog retries so a
        // system wake can recover. Explicit Stop still clears that intent.
        health.failed();timer?.cancel(); timer = nil; endSession()
        status(message, state: .failed)
    }
    func stop() {
        dispatchPrecondition(condition: .onQueue(.main))
        currentSafetyLane()?.invalidate()
        request += 1
        delivery.invalidate()
        let token = request
        queue.async { [weak self] in
            guard let self else { return }
            self.queueRequest = token; self.health.stop(); self.timer?.cancel(); self.timer = nil; self.endSession()
        }
    }
    func captureOutput(_ output: AVCaptureOutput, didDrop sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        if output === currentOutput,CameraStageTiming.enabled {sourceTiming.drops+=1}
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard output === currentOutput, health.active else { return }
        // Read wall time first so a preempted pair tightens wall-clock age.
        let wall=PhysicalBridgeClock.now(),now=ProcessInfo.processInfo.systemUptime
        let deliveryGeneration=delivery.generation
        let pts=CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
        let timestamp=CameraFrameTimestamp.make(sampleBuffer,clock:session?.synchronizationClock,arrival:now,arrivalWall:wall)
        sourceTiming.record(timestamp,stream:stream)
        guard let buffer=CMSampleBufferGetImageBuffer(sampleBuffer) else {return}
        receive(buffer,pts:pts,timestamp:timestamp,deliveryGeneration:deliveryGeneration)
    }

    private func receive(_ buffer:CVPixelBuffer,pts:CMTime,timestamp:CameraFrameTimestamp,deliveryGeneration:UInt64) {
        dispatchPrecondition(condition:.onQueue(queue))
        let now=timestamp.arrivedAt
        if pts.isValid && !pts.isIndefinite, let previous=lastPTS, CMTimeCompare(pts,previous)<=0 {return}
        let presentation=timestamp.source=="cameraPresentation" ? timestamp.capturedAt:nil
        let scope=laserGuidance && !waitingForFirstFrame ? currentSafetyLane()?.stationaryScope:nil
        if scope != stationaryScope {
            stationaryWork.reset()
            stationaryScope=scope
        }
        if let scope,let presentation {
            guard Self.freshStationary(timestamp,now:now,wall:PhysicalBridgeClock.now()) else {return}
            let item=WaitingFrame(buffer:buffer,pts:pts,stamp:timestamp,generation:deliveryGeneration,scope:scope)
            if let next=stationaryWork.offer(item,capturedAt:presentation) {startStationary(next)}
            return
        }
        // Missing presentation time cannot contribute to a held scene.
        if scope != nil {return}
        selectFrame(buffer,pts:pts,timestamp:timestamp,deliveryGeneration:deliveryGeneration)
    }

    static func freshStationary(_ stamp:CameraFrameTimestamp,now:Double,wall:Double)->Bool {
        guard stamp.source=="cameraPresentation",let unix=stamp.capturedAtUnix else {return false}
        return now>=stamp.capturedAt && now<stamp.capturedAt+CameraFrameTimestamp.safetyMaximumAge &&
            wall>=unix && wall<unix+CameraFrameTimestamp.safetyMaximumAge
    }

    private func startStationary(_ work:(UInt64,WaitingFrame)) {
        let (token,item)=work
        let lifetime=CameraSafetyLane.CheckLifetime { [weak self] in
            self?.queue.async { [weak self] in
                guard let self,let next=self.stationaryWork.finished(token) else {return}
                self.startStationary(next)
            }
        }
        guard laserGuidance,health.active,item.generation==delivery.generation,
              item.scope==currentSafetyLane()?.stationaryScope,
              Self.freshStationary(item.stamp,now:ProcessInfo.processInfo.systemUptime,wall:PhysicalBridgeClock.now())
              else {return}
        selectFrame(item.buffer,pts:item.pts,timestamp:item.stamp,deliveryGeneration:item.generation,
                    lifetime:lifetime,scope:item.scope)
    }

    private func selectFrame(_ buffer:CVPixelBuffer,pts:CMTime,timestamp:CameraFrameTimestamp,
                             deliveryGeneration:UInt64,lifetime:CameraSafetyLane.CheckLifetime?=nil,
                             scope:CameraSafetyLane.StationaryScope?=nil) {
        let now=timestamp.arrivedAt
        let presentation=timestamp.source=="cameraPresentation" ? timestamp.capturedAt:nil
        var primary=cadence.accept(at:now,interval:CameraProcessingCadence.interval(
            clock:timingClock,at:now,laserGuidance:laserGuidance),capturedAt:presentation)
        var approach:CameraSafetyLane.Approach?
        var earlySequence:Int?
        if !primary,scope==nil,laserGuidance,!waitingForFirstFrame,let presentation,
           now>=supplementalAfter,let lane=currentSafetyLane() {
            let height=CVPixelBufferGetHeight(buffer)
            if height>0,CVPixelBufferGetWidth(buffer)<=2_073_600/height,
               cadence.approachRefresh(at:now,capturedAt:presentation),
               let hint=lane.requestedApproach,
               Self.freshStationary(timestamp,now:now,wall:PhysicalBridgeClock.now()) {
                earlySequence=hint.sequence
                if let ready=lane.idleApproach,ready.scope==hint {
                    approach=ready
                } else {
                    // Scope change before Main has installed a matching ticket.
                    // Refresh through the ordinary route, without relabeling a
                    // previous ticket or granting supplemental privileges.
                    primary=true
                    cadence.submittedSupplemental()
                }
            } else if lane.idleApproach != nil,
                      cadence.advanceApproach(at:now,capturedAt:presentation) {
                primary=true
            }
        }
        let safetyLane:CameraSafetyLane?
        let supplementalDeadline:Double?
        if primary {
            safetyLane=laserGuidance ? currentSafetyLane():nil;supplementalDeadline=nil
        } else if approach != nil {
            // Use the ordinary safety-only approach path. The normal
            // primary keeps its phase and owns the next full delivery.
            guard let lane=currentSafetyLane() else {return}
            safetyLane=lane
            supplementalDeadline=min(timestamp.capturedAt+0.160,now+0.100)
        } else if scope != nil {
            // While holding an established cue, completion replaces the timer
            // and one-extra-per-period limit. The full route keeps its clock.
            guard let lane=currentSafetyLane(),lane.canSubmitSupplemental else {return}
            safetyLane=lane
            supplementalDeadline=min(timestamp.capturedAt+0.190,now+0.130)
        } else {
            // Bound CPU copies to the tested 1080p pixel count and shed
            // slow capture work until an on-budget primary or half a second.
            let height=CVPixelBufferGetHeight(buffer)
            guard laserGuidance,!waitingForFirstFrame,
                  height>0,CVPixelBufferGetWidth(buffer)<=2_073_600/height,
                  let presentation,(0..<0.110).contains(now-presentation),
                  let lane=currentSafetyLane() else {return}
            let recheck=lane.needsHandRecheck(capturedAt:presentation,now:now)
            approach=lane.idleApproach
            guard (recheck || now>=supplementalAfter),approach != nil || lane.canSubmitSupplemental,
                  let deadline=cadence.supplementalDeadline(at:now,capturedAt:presentation,recheck:recheck) else {return}
            safetyLane=lane;supplementalDeadline=deadline
        }
        var fields=["cameraStream":String(stream),"captureRoute":primary ? "full":"supplemental"]
        if let earlySequence {fields["earlyApproachSequence"]=String(earlySequence)}
        let timing=CameraStageTiming.start("camera_capture_stages",capturedAt:timestamp.capturedAt,fields:fields)
        defer {
            if let supplementalDeadline {
                // Include the actual feed check in the budget. Back off when
                // capture work consumes the six ms primary reserve.
                let finished=ProcessInfo.processInfo.systemUptime
                if scope==nil && finished>=supplementalDeadline {
                    supplementalAfter=finished+0.5
                    timing?.mark("captureOverBudget")
                }
            }
            timing?.finish()
        }
        if timing != nil {
            var metrics=["captureUptime":timestamp.capturedAt,"delegateEntryUptime":now,
                         "captureToDelegateSeconds":now-timestamp.capturedAt]
            if let presentation=timestamp.presentationSeconds {metrics["presentationSeconds"]=presentation}
            PhysicalLatencyTrace.shared?.record("camera_delegate_arrival",
                fields:fields.merging(["timestampSource":timestamp.source],uniquingKeysWith:{$1}),metrics:metrics)
        }
        // The two routes must interpret tagged camera buffers identically.
        // Only a detached image can cross the serial capture boundary.
        let image = primary
            ? (CameraFrameImage.copyBGRA(buffer) ?? CameraFrameImage.renderBGRA(buffer,context:context))
            : CameraFrameImage.copyForSafety(buffer,context:context)
        guard let image else {timing?.mark("detachUnavailable");return}
        timing?.mark("detach")
        if let supplementalDeadline,supplementalDeadline-ProcessInfo.processInfo.systemUptime<0.012 {
            timing?.mark("detachOverBudget");return
        }
        if pts.isValid && !pts.isIndefinite {lastPTS=pts}
        // Pixel conversion can overlap feed validation. No ticket is issued
        // until all feed health, distinctness and generation checks pass.
        let prepared=safetyLane?.prepare(image,timestamp:timestamp,supplemental:!primary)
        // Renewals are time critical even before a stationary cue exists.
        // The strip can only prove detail. Inconclusive frames use the full
        // calculation. Both paths fingerprint the same complete sensor image.
        let healthStart=ProcessInfo.processInfo.systemUptime
        guard let sample=CameraFeedHealth.Sample.measure(image,allowPartialProof:laserGuidance && presentation != nil) else {return}
        let healthEnd=ProcessInfo.processInfo.systemUptime
        timing?.mark("feedHealthMeasure")
        let assessment=feedHealth.observe(sample,at:now)
        timing?.mark("feedHealthObserve")
        if let reason=assessment.reconnectReason {recover(reason:reason,force:true);return}
        guard assessment.usable else {timing?.mark("feedUnusable");return}
        if let earlySequence {
            guard assessment.distinct,delivery.generation==deliveryGeneration,
                  safetyLane?.requestedApproach?.sequence==earlySequence,
                  Self.freshStationary(timestamp,now:ProcessInfo.processInfo.systemUptime,wall:PhysicalBridgeClock.now())
                  else {return}
        }
        if let scope {
            guard scope==safetyLane?.stationaryScope,deliveryGeneration==delivery.generation,
                  Self.freshStationary(timestamp,now:ProcessInfo.processInfo.systemUptime,wall:PhysicalBridgeClock.now())
                  else {return}
        }
        if let supplementalDeadline,let safetyLane {
            guard assessment.distinct,delivery.generation==deliveryGeneration else {
                timing?.mark("repeatedOrRevoked");return
            }
            guard let prepared, ProcessInfo.processInfo.systemUptime < supplementalDeadline else {
                timing?.mark("optionalSlotUnavailable");return
            }
            if let approach {
                // Spare capture slot, ordinary first-hand safety analysis. No
                // PNG, board reading, stationary shortcuts or clock changes.
                // Leave room for the next regular capture and never queue extras.
                guard supplementalDeadline-ProcessInfo.processInfo.systemUptime>=0.025,
                      Self.freshStationary(timestamp,now:ProcessInfo.processInfo.systemUptime,
                                           wall:PhysicalBridgeClock.now()) else {return}
                let frame=safetyLane.submit(image,timestamp:timestamp,prepared:prepared,extra:approach)
                if frame != nil {cadence.submittedSupplemental()}
                recordCaptureHandoff(frame,timestamp:timestamp,fields:fields)
                return
            }
            // Spend one existing stationary exposure on the ordinary full
            // safety path. Never relabel a supplemental verdict. No second
            // conversion, extra camera job, bulk image, or Main delivery.
            if let scope,safetyLane.idleStationary==scope,
               cadence.claimStationaryRefresh(at:now,capturedAt:timestamp.capturedAt) {
                let frame=safetyLane.submit(image,timestamp:timestamp,prepared:prepared,
                                            lifetime:lifetime,refresh:scope)
                recordCaptureHandoff(frame,timestamp:timestamp,
                    fields:fields.merging(["captureRoute":"stationary-full-safety"],uniquingKeysWith:{_,new in new}))
                return
            }
            // The next primary owns its capture slot. The optional worker can
            // finish independently, and never uses time from a new exposure.
            let analysisDeadline=scope == nil ? min(timestamp.capturedAt+0.160,now+0.100):supplementalDeadline
            let frame=safetyLane.submitSupplemental(image,timestamp:timestamp,deadline:analysisDeadline,prepared:prepared,lifetime:lifetime)
            if frame != nil {cadence.submittedSupplemental()}
            timing?.mark("safetySubmit")
            recordCaptureHandoff(frame,timestamp:timestamp,fields:fields)
            return
        }
        health.receivedFrame(now:now)
        if waitingForFirstFrame {waitingForFirstFrame=false;status("Live · \(deviceName)",state:.live)}
        let frame=offerDetachedFrame(image,timestamp:timestamp,generation:deliveryGeneration,
            enqueued:timing != nil ? ProcessInfo.processInfo.systemUptime:nil,prepared:prepared,lifetime:lifetime)
        if frame != nil,delivery.generation==deliveryGeneration,
           CameraProcessingCadence.recoveredAfterOverrun(primaryBegan:now,finished:ProcessInfo.processInfo.systemUptime) {
            supplementalAfter = -.infinity
        }
        // Log after submission so diagnostics cannot delay the safety queue.
        if laserGuidance,let frame,let presentation,healthEnd-presentation>=0.080 {
            PhysicalLatencyTrace.shared?.record("camera_slow_primary",fields:[
                "frameID":String(frame.frameID),"streamEpoch":frame.streamEpoch.uuidString],metrics:[
                "delegateAgeSeconds":now-presentation,"preHealthSeconds":healthStart-now,
                "feedHealthSeconds":healthEnd-healthStart])
        }
        timing?.mark("fullSubmit")
        recordCaptureHandoff(frame,timestamp:timestamp,fields:fields)
    }
    private func recordCaptureHandoff(_ frame:PhysicalLaserFrameBroker.Frame?,timestamp:CameraFrameTimestamp,fields:[String:String]) {
        guard CameraStageTiming.enabled,let frame else {return}
        PhysicalLatencyTrace.shared?.record("camera_capture_handoff",fields:fields.merging(
            ["frameID":String(frame.frameID),"streamEpoch":frame.streamEpoch.uuidString],uniquingKeysWith:{$1}),metrics:[
                "captureUptime":timestamp.capturedAt,"delegateEntryUptime":timestamp.arrivedAt,
                "captureAgeSeconds":ProcessInfo.processInfo.systemUptime-timestamp.capturedAt])
    }
    /// Production post-conversion handoff and hardware-free test seam. Safety
    /// submission precedes Main delivery and does not require a Main callback.
    func offerDetachedFrame(_ image:CGImage,timestamp:CameraFrameTimestamp) {
        _=offerDetachedFrame(image,timestamp:timestamp,generation:delivery.generation,enqueued:nil)
    }
    private func offerDetachedFrame(_ image:CGImage,timestamp:CameraFrameTimestamp,generation deliveryGeneration:UInt64,
                                    enqueued:Double?,prepared:CameraAnalysisPipeline.SafetyPixels?=nil,
                                    lifetime:CameraSafetyLane.CheckLifetime?=nil)->PhysicalLaserFrameBroker.Frame? {
        let laserFrame=currentSafetyLane()?.submit(image,timestamp:timestamp,prepared:prepared,lifetime:lifetime)
        let payload=Delivery(image:image,timestamp:timestamp,request:queueRequest,stream:stream,
            enqueued:enqueued,laserFrame:laserFrame)
        guard delivery.offer(payload,generation:deliveryGeneration) else {return laserFrame}
        DispatchQueue.main.async { [weak self] in
            guard let self,let latest=self.delivery.take(generation:deliveryGeneration),
                  self.request==latest.request else {return}
            let delivered=CameraStageTiming.start("camera_capture_delivery",capturedAt:latest.timestamp.capturedAt,
                fields:["cameraStream":String(latest.stream)])
            if let enqueued=latest.enqueued {
                PhysicalLatencyTrace.shared?.record("camera_capture_main_wait",fields:["cameraStream":String(latest.stream)],metrics:[
                    "captureUptime":latest.timestamp.capturedAt,"mainDeliverySeconds":ProcessInfo.processInfo.systemUptime-enqueued])
            }
            defer {delivered?.mark("callback");delivered?.finish()}
            if let callback=self.onScopedFrame {callback(latest.image,latest.timestamp,latest.laserFrame)}
            else if let callback=self.onTimedFrame {callback(latest.image,latest.timestamp)}
            else {self.onFrame?(latest.image,latest.timestamp.capturedAt)}
        }
        return laserFrame
    }
}
