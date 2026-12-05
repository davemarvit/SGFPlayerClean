import AVFoundation
import CoreImage
import OSLog
import AppKit

/// Public callbacks and start/stop are main-thread only; session state stays on queue.
final class CameraCapture: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    private var session: AVCaptureSession?
    private var currentOutput: AVCaptureVideoDataOutput?
    private let queue = DispatchQueue(label: "PhysicalGo.camera", qos: .userInitiated)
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
    private var health = CameraHealth()
    private var feedHealth = CameraFeedHealth()
    private var timer: DispatchSourceTimer?
    private var deviceID = ""
    private var deviceName = "Camera"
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
            cadence=CameraProcessingCadence();feedHealth=CameraFeedHealth();lastPTS = nil;waitingForFirstFrame = true
            status("Waiting for frames · \(deviceName)", state: .starting)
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
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard output === currentOutput, health.active else { return }
        let now = ProcessInfo.processInfo.systemUptime
        let deliveryGeneration=delivery.generation
        guard let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
        let timestamp=CameraFrameTimestamp.make(sampleBuffer,clock:session?.synchronizationClock,arrival:now)
        if pts.isValid && !pts.isIndefinite, let previous = lastPTS, CMTimeCompare(pts, previous) <= 0 { return }
        guard cadence.accept(at:now,interval:CameraProcessingCadence.interval(clock:timingClock,at:now,laserGuidance:laserGuidance)) else {return}
        let timing=CameraStageTiming.start("camera_capture_stages",capturedAt:timestamp.capturedAt,
            fields:["cameraStream":String(stream)])
        defer {timing?.finish()}
        if timing != nil {
            PhysicalLatencyTrace.shared?.record("camera_delegate_arrival",fields:["cameraStream":String(stream)],metrics:[
                "captureUptime":timestamp.capturedAt,"delegateEntryUptime":now,
                "captureToDelegateSeconds":now-timestamp.capturedAt])
        }
        // The configured camera already supplies BGRA. Copy its owned CPU bytes
        // instead of rendering to a GPU texture and synchronously reading it back.
        // Keep CI only for an unexpected capture format; never retain pool buffers.
        let image:CGImage?
        if let snapshot=CameraFrameImage.copyBGRA(buffer) {
            image=snapshot
        } else {
            let ci=CIImage(cvPixelBuffer:buffer)
            image=context.createCGImage(ci,from:ci.extent,format:.BGRA8,
                colorSpace:CGColorSpaceCreateDeviceRGB(),deferred:false)
        }
        guard let image else {return}
        timing?.mark("detach")
        if pts.isValid && !pts.isIndefinite { lastPTS = pts }
        guard let sample=CameraFeedHealth.Sample.measure(image) else {return}
        timing?.mark("feedHealthMeasure")
        let assessment=feedHealth.observe(sample,at:now)
        timing?.mark("feedHealthObserve")
        if let reason=assessment.reconnectReason {recover(reason:reason,force:true);return}
        guard assessment.usable else {return}
        health.receivedFrame(now: now)
        if waitingForFirstFrame { waitingForFirstFrame = false; status("Live · \(deviceName)", state: .live) }
        // Continue sampling at the existing cadence while the main owner is
        // occupied. Replace one pending detached image; never queue a backlog
        // or renew the original capture timestamp when delivering it later.
        offerDetachedFrame(image,timestamp:timestamp,generation:deliveryGeneration,
            enqueued:timing != nil ? ProcessInfo.processInfo.systemUptime:nil)
    }
    /// Production post-conversion handoff and hardware-free test seam. Safety
    /// submission precedes Main delivery and does not require a Main callback.
    func offerDetachedFrame(_ image:CGImage,timestamp:CameraFrameTimestamp) {
        offerDetachedFrame(image,timestamp:timestamp,generation:delivery.generation,enqueued:nil)
    }
    private func offerDetachedFrame(_ image:CGImage,timestamp:CameraFrameTimestamp,generation deliveryGeneration:UInt64,enqueued:Double?) {
        let laserFrame=currentSafetyLane()?.submit(image,timestamp:timestamp)
        let payload=Delivery(image:image,timestamp:timestamp,request:queueRequest,stream:stream,
            enqueued:enqueued,laserFrame:laserFrame)
        guard delivery.offer(payload,generation:deliveryGeneration) else {return}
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
    }
}
