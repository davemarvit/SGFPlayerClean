import AppKit
import SwiftUI
import UniformTypeIdentifiers
import ImageIO
import Combine
import CryptoKit

enum PhysicalPlayMode: String, CaseIterable {
    case local, online, ai
    var title: String { self == .local ? "Local game" : self == .online ? "Online play" : "Play AI" }
}

@MainActor final class ExperimentModel: ObservableObject {
    private var woodenBoardPerimeter:WoodenBoardPerimeterStore
    private let setupSelectionURL:URL?
    private var setupSelectionUnreadable=false
    private var referenceBoundToSetup=false
    private var referenceBindingGrid:BoardCalibration?
    @Published private var sameSetupReferenceRefreshAt:Double?
    private var setupCalibration:SetupCalibration?
    @Published private var setupGrid:SetupCalibration.Grid?
    private var setupCaptureFence:Double?
    private var lastSetupHandClearAt:Double?
    private var latestSetupFrame:(image:CGImage,capturedAt:Double,timestamp:CameraFrameTimestamp?)?
    private let boardOutlineEvidenceRoot:URL
    @Published private(set) var calibrationActionStatus:String?
    @Published private(set) var boardOutline:BoardOutlineDraft?

    struct BoardOutlineDraft {
        let image:CGImage
        let grid:SetupCalibration.Grid
        let frameCalibration:BoardCalibration
        let displayedTurns:Int
        let revision:Int
        let capturedAt:Double
        let timestamp:CameraFrameTimestamp?
        var points=[ImagePoint]()

        var nextCornerName:String? {
            let corners=["Top-left","Top-right","Bottom-right","Bottom-left"]
            return corners.indices.contains(points.count) ? corners[points.count]:nil
        }

        var boundary:HandBoardBoundary? {
            let ordered=BoardOrientation(displayedTurns).canonicalCorners(points)
            let vertices=ordered.compactMap { frameCalibration.gridPoint(for:$0) }.map {
                HandBoardBoundary.Point(x:$0.x,y:$0.y)
            }
            return HandBoardBoundary(size:grid.calibration.size,vertices:vertices)
        }
    }

    private var setupDirectory:URL? {
        guard let setupSelectionURL else {return nil}
        return setupCalibration?.directory(nextTo:setupSelectionURL)
    }

    private var activeReferenceArchive:ReferenceArchive? {
        guard !setupSelectionUnreadable else {return nil}
        if let setupDirectory {
            return ReferenceArchive(url:setupDirectory.appendingPathComponent("EmptyBoardReference.plist"))
        }
        return referenceArchive
    }

    var activeStoneCalibrationRoot:URL {
        setupCalibration.map { stoneCalibrationArchiveRoot.appendingPathComponent($0.id.uuidString) } ?? stoneCalibrationArchiveRoot
    }
    private var occupiedReference=OccupiedReference()
    private var occupiedReferenceLoaded=false
    let aiMoveClick:PhysicalAIMoveClick
    private var occupiedReferenceFrame:(frame:GrayFrame,calibration:BoardCalibration,time:Double,identity:String,raw:BoardObservation)?
    @Published var occupiedReferenceStatus="No occupied reference captured."
    @Published private(set) var aiCameraNotice:String?
    @Published var refreshOccupiedReference=true {
        didSet {if persistViewSettings {settings.set(refreshOccupiedReference,forKey:"PhysicalGo.refreshOccupiedReference")}}
    }
    private let occupiedReferenceRoot:URL?
    private var occupiedReferenceDirectory:URL {
        if let setupDirectory {return setupDirectory.appendingPathComponent("Occupied References")}
        if let occupiedReferenceRoot {return occupiedReferenceRoot}
        return FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0]
            .appendingPathComponent("Physical Go/Occupied References",isDirectory:true)
    }
    private var occupiedReferenceIdentity:String {
        cameraID+"/"+(ai.snapshot?.id.uuidString ?? "no-game")+"/\(size)"
    }
    var canCaptureOccupiedReference:Bool {
        guard setupPlayBlocker == nil,playMode == .ai,ai.hasGame,
              [.paused,.checking,.human,.placing].contains(ai.phase),running,!frozen,cameraState == .live,
              !alignmentNeedsRecovery,!lightingNeedsRecovery,boardCorrections.values.isEmpty,
              let sample=occupiedReferenceFrame,sample.identity==occupiedReferenceIdentity else {return false}
        // A pending AI move may be included only after the camera positively
        // sees its stone; explicit whole-board review is still required.
        if let point=ai.pendingPoint {
            guard sample.raw.readings.indices.contains(point),
                  sample.raw.readings[point].occupancy.rawValue==ai.cells[point],
                  sample.raw.readings[point].confidence>=0.9 else {return false}
        }
        let now=ProcessInfo.processInfo.systemUptime
        return now-sample.time>=0 && now-sample.time<1.5 && ai.laser.acceptsObservation(capturedAt:sample.time,now:now)
    }
    func captureOccupiedReference(confidentAreasOnly:Bool=false) {
        guard canCaptureOccupiedReference,let sample=occupiedReferenceFrame else {
            occupiedReferenceStatus="Wait for a fresh, clear board view with the laser off.";return
        }
        let expected=ai.cells.compactMap(Occupancy.init(rawValue:))
        var excluded=OccupiedReference.uncertainLocations(sample.raw,expected:expected)
        if confidentAreasOnly {
            let uncertain=Set(sample.raw.readings.indices.filter {
                sample.raw.readings[$0].occupancy != expected[$0] || sample.raw.readings[$0].confidence<0.9
            })
            excluded.formUnion(OccupiedReference.neighborhood(uncertain,size:size))
        }
        var captured=OccupiedReference()
        guard captured.captureConfirmed(frame:sample.frame,calibration:sample.calibration,
            position:expected,identity:sample.identity,now:sample.time,excluding:excluded) else {
            occupiedReferenceStatus="No clear areas to capture yet. Existing reference preserved.";return
        }
        occupiedReference=captured
        occupiedReferenceLoaded=true
        ai.interruptObservation()
        persistOccupiedReference()
        occupiedReferenceStatus="Occupied reference captured. Checking fresh frames; automatic updates every 10 seconds when stable."
    }
    private func persistOccupiedReference() {
        do {
            try FileManager.default.createDirectory(at:occupiedReferenceDirectory,withIntermediateDirectories:true)
            try JSONEncoder().encode(occupiedReference).write(to:occupiedReferenceDirectory.appendingPathComponent("current.json"),options:.atomic)
        } catch {occupiedReferenceStatus="Occupied reference works for this session, but saving failed: \(error.localizedDescription)"}
    }
    private func applyOccupiedReference(_ delivered:BoardObservation,raw:BoardObservation,frame:GrayFrame,
                                       calibration:BoardCalibration,now:Double,valid:Bool)->BoardObservation {
        if !occupiedReferenceLoaded {
            occupiedReferenceLoaded=true
            if let data=try? Data(contentsOf:occupiedReferenceDirectory.appendingPathComponent("current.json")),
               let saved=try? JSONDecoder().decode(OccupiedReference.self,from:data) {occupiedReference=saved}
        }
        let expected=ai.referenceCells.compactMap(Occupancy.init(rawValue:))
        let result=occupiedReference.observe(delivered,independent:raw,frame:frame,calibration:calibration,
            expected:expected,identity:occupiedReferenceIdentity,now:now,valid:valid,
            allowRefresh:refreshOccupiedReference && ai.active,stoneThreshold:threshold)
        if !occupiedReference.report.refreshed.isEmpty || !occupiedReference.report.retainedOrigins.isEmpty ||
            !occupiedReference.report.quarantined.isEmpty || !occupiedReference.report.restored.isEmpty ||
            !occupiedReference.report.anchored.isEmpty {persistOccupiedReference()}
        if occupiedReference.hasReference,occupiedReference.identity==occupiedReferenceIdentity {
            let status="Occupied reference \(occupiedReference.generation) · \(occupiedReference.report.available) labeled patches · \(occupiedReference.report.resolved.count) readings supported · \(occupiedReference.report.excluded) patches excluded for uncertain locations. " +
                (refreshOccupiedReference ? "Refreshes stable, independently verified patches every 10 seconds.":"Automatic refresh off.")
            if occupiedReferenceStatus != status {occupiedReferenceStatus=status}
        } else if occupiedReferenceStatus.hasPrefix("Occupied reference ") {
            occupiedReferenceStatus="No occupied reference for this camera, grid and game."
        }
        return result
    }
    @Published var playMode: PhysicalPlayMode = .local {
        didSet {
            guard oldValue != playMode else { return }
            movementRecoveryPending=false;ai.laser.invalidateCamera()
            // Preserve the local game's checkpoints; returning requires an explicit Resume.
            ai.shutdown()
            recorder.pause()
            recorder.invalidateTakeBackCamera()
            recorder.clock.pause("Local clock paused while switching play mode")
            onlineBoard.enabled = playMode == .online
            camera.setTimingClock(playMode == .local ? recorder.clock.engine:nil,laserGuidance:playMode == .ai && ai.laser.enabled)
            if playMode != .local {scoring.stopForOnlinePlay()}
            if playMode == .ai && size != ai.size {size=ai.size;boardSizeChanged()}
            if playMode == .local && recorder.hasGame && size != recorder.game.boardSize {size=recorder.game.boardSize;boardSizeChanged()}
            if playMode == .local { moveEvidenceCapture.stop(reason:"Switched to local game") }
            clearBoardCorrections("Manual corrections cleared because the play mode changed.")
            exportStatus = ""
            if persistViewSettings { settings.set(playMode.rawValue,forKey:"PhysicalGo.playMode") }
        }
    }
    @Published var showDiagnostics = false {
        didSet { if persistViewSettings { settings.set(showDiagnostics,forKey:"PhysicalGo.showDiagnostics") } }
    }
    private var establishedStones=EstablishedStoneTracker()
    private var movementRecoveryPending=false
    @Published private(set) var stoneTrackingReport=EstablishedStoneTracker.Report()
    @Published private(set) var trackedBoardObservation:BoardObservation?
    private var stoneTrackingExpected:[Occupancy] {
        if playMode != .local {return recoveryExpected}
        if setupSelectionUnreadable || (setupCalibration != nil && setupGrid == nil) {return []}
        guard recorder.hasGame,let board=recorder.positions.last,board.size==size else {return []}
        return board.grid.flatMap{$0}.map {stone -> Occupancy in
            if stone == Stone.black {return .black}
            if stone == Stone.white {return .white}
            return .empty
        }
    }
    private var stoneTrackingContext:String {
        "\(revision)/\(playMode.rawValue)/\(viewQuarterTurns)/" +
        (playMode == .ai ? ai.snapshot?.id.uuidString ?? "ai" : playMode == .online ? onlineBoard.stoneTrackingIdentity : recorder.autosaveURL?.path ?? "local")
    }
    private var lightingContext:String {
        "\(lightingRevision)/\(cameraID)/\(playMode.rawValue)/\(viewQuarterTurns)/" +
        (playMode == .ai ? ai.snapshot?.id.uuidString ?? "ai" : playMode == .online ? onlineBoard.stoneTrackingIdentity : recorder.autosaveURL?.path ?? "local")
    }
    @Published private(set) var latestAlignmentReport = "No camera analysis yet."
    @Published private(set) var exportingSGF = false
    @Published private(set) var exportStatus = ""
    @Published var newGameClock=LocalClockSettings()
    @Published var newGameHandicap=0
    @Published var newGameInfo=SGFGame.Info(date:SGFGame.Info.formattedGameDate(Date()),komi:"6.5",rules:"Japanese")

    @Published var interfaceScale = 1.1 {
        didSet { if persistViewSettings { settings.set(interfaceScale,forKey:"PhysicalGo.interfaceScale") } }
    }
    enum RecordingSounds: String, CaseIterable {
        case adjustments, all, off
        var label: String {
            switch self {
            case .adjustments: return "Adjustments only"
            case .all: return "All feedback"
            case .off: return "Off"
            }
        }
    }
    @Published var soundMode: RecordingSounds = .adjustments {
        didSet {
            if persistViewSettings { settings.set(soundMode.rawValue,forKey:"PhysicalGo.soundMode") }
            ai.laser.$enabled.sink { [weak self] enabled in
            guard let self else {return}
            self.camera.setTimingClock(self.playMode == .local ? self.recorder.clock.engine:nil,
                                       laserGuidance:self.playMode == .ai && enabled)
        }.store(in:&clockSubscriptions)
        configurePlacementChime()
        }
    }
    func resizeText(_ delta:Double) { interfaceScale=min(1.5,max(0.9,((interfaceScale+delta)*100).rounded()/100)) }
    let scoring=PhysicalScoring()
    let onlineBoard:PhysicalOnlineBoard
    let ai:PhysicalAI
    let moveEvidenceCapture:MoveEvidenceCapture
    let stoneSets:StoneSetProfileStore
    @Published var diagnosticSettings=DiagnosticSettings() {
        didSet {
            guard diagnosticSettings.valid else {diagnosticSettings=oldValue;return}
            configureDiagnosticCollection()
            if persistViewSettings,let data=try? JSONEncoder().encode(diagnosticSettings) {settings.set(data,forKey:DiagnosticSettings.key)}
        }
    }
    private func configureDiagnosticCollection() {
        moveEvidenceCapture.configure(diagnosticSettings)
        if !diagnosticSettings.enabled {diagnostics.stop(reason:"Diagnostics mode disabled")}
    }
    private func capturePeriodChange(_ change:ByoyomiPeriodChange) {
        guard playMode == .local,diagnosticSettings.enabled,diagnosticSettings.byoyomiLosses else {return}
        var details=(DiagnosticRecorder.value(change) as? [String:Any]) ?? [:]
        details["event"]=change.lost ? "byoyomi period lost":"byoyomi period restored"
        details["game"]=recorder.autosaveURL?.lastPathComponent ?? "unsaved local game"
        details["player"]=change.black ? "Black":"White"
        details["moveNumber"]=change.press.flatMap {estimate in
            (recorder.clock.moves+recorder.clock.provisionalMoves).last{$0.estimate==estimate}?.number
        } ?? recorder.clock.lastTimedMove+1
        details["uptime"]=change.observedAt;details["viewQuarterTurns"]=viewQuarterTurns
        for (key,plistKey) in [("appVersion","CFBundleShortVersionString"),("appBuild","CFBundleVersion"),("sourceHash","PhysicalGoSourceHash")] {
            details[key]=Bundle.main.object(forInfoDictionaryKey:plistKey) ?? "development"
        }
        if change.lost {
            if diagnostics.isCapturing {
                // Continuous images already cover the event. Bookmark that
                // archive instead of reserving a second writer's disk budget.
                details["evidenceCaptureFolder"]=diagnostics.folder?.path
                details["evidenceCaptureKind"]="continuous diagnostics"
            } else {
                details["evidenceCaptureFolder"]=moveEvidenceCapture.trigger(details,now:change.observedAt)
                details["evidenceCaptureKind"]="event clip"
            }
        }
        moveEvidenceCapture.annotate(["clockPeriodChange":details],now:change.observedAt)
        recorder.logClockDiagnostic(details,now:change.observedAt)
    }
    let boardCorrections = ManualBoardCorrections()
    @Published var stoneCalibrationSession: StoneCalibrationSession? {didSet {ai.laser.invalidateCamera()}}
    @Published var savingStoneCalibration = false
    @Published var stoneCalibrationError = ""
    @Published var stoneCalibrationFolder: URL?
    @Published var resumableStoneCalibrationFolder:URL?
    @Published var stoneAppearanceProfile: StoneAppearanceModel?
    var stoneAppearanceProfileSession: StoneCalibrationSession?
    var stoneCalibrationArchiveRoot:URL
    @Published var inspectingStoneAppearance = false
    @Published private(set) var correctionSnapshot: BoardCorrectionSnapshot?
    @Published private(set) var savingCorrections = false
    @Published var correctionError = ""
    private var correctionSubscription: AnyCancellable?
    private var clockSubscriptions=Set<AnyCancellable>()
    var correctedObservation: BoardObservation? {
        let current=(running && !frozen ? trackedBoardObservation:nil) ?? observation
        return current.map {boardCorrections.apply(to:$0)}
    }

    private(set) var correctionInitialPoint:Int?
    private var correctionRevision:Int?
    private var correctionFrameTime:Double?
    private var correctionReviewTarget:(id:UUID,target:[Occupancy],capture:Bool)?
    struct PhotoReviewAction {
        let title:String
        let capture:Bool
        let photo:CheckedReviewPhoto
    }
    var photoReviewGuidance:String? {
        guard correctionReviewTarget != nil else {return nil}
        if photoReviewAction != nil {return nil}
        guard correctionRevision==revision,let time=correctionFrameTime,
              ProcessInfo.processInfo.systemUptime-time<=60,running,cameraState == .live,!frozen,
              !alignmentNeedsRecovery,!lightingNeedsRecovery else {
            return "Wait for a stable live view, then Retake photo to verify this review."
        }
        return "Check the photo and label any incorrect readings. Photo confirmation becomes available when it matches the capture or restoration being reviewed."
    }
    var photoReviewAction:PhotoReviewAction? {
        guard playMode == .local,recorder.state == .paused,!recorder.reviewing,!recorder.handOverBoard,
              running,cameraState == .live,!frozen,!alignmentNeedsRecovery,!lightingNeedsRecovery,
              correctionRevision==revision,let time=correctionFrameTime,
              let snapshot=correctionSnapshot,!snapshot.observation.lightingBlocked,let original=correctionReviewTarget else {return nil}
        let position=boardCorrections.apply(to:snapshot.observation,preview:true).signature
        let photo=CheckedReviewPhoto(reviewID:original.id,target:original.target,position:position,capturedAt:time)
        let now=ProcessInfo.processInfo.systemUptime
        if original.capture,let plan=recorder.pendingCaptureReview,
           photo.verifies(id:plan.id,target:plan.target,requiredClear:plan.captured.union([plan.point]),now:now) {
            return PhotoReviewAction(title:"Confirm capture from this photo",capture:true,photo:photo)
        }
        if !original.capture,let plan=recorder.pendingBoardRestoration,
           photo.verifies(id:plan.id,target:plan.target,requiredClear:plan.changed,now:now) {
            return PhotoReviewAction(title:"Confirm restoration from this photo",capture:false,photo:photo)
        }
        return nil
    }
    func beginBoardCorrection(at point:Int?=nil) {
        guard !savingCorrections, !boardCorrections.isEditing,
              let image, let observation, let calibration, !alignmentNeedsRecovery else {return}
        if recorder.automaticCaptureStatus != nil,recorder.prepareAutomaticCaptureReview()==nil {return}
        correctionInitialPoint=point
        correctionRevision=revision
        let now=ProcessInfo.processInfo.systemUptime
        correctionFrameTime=lastVerifiedLiveFrameAt.flatMap {now >= $0 && now-$0<1.5 ? $0:nil}
        correctionReviewTarget=nil
        if let plan=recorder.pendingCaptureReview {correctionReviewTarget=(plan.id,plan.target,true)}
        else if let plan=recorder.pendingBoardRestoration {correctionReviewTarget=(plan.id,plan.target,false)}
        correctionSnapshot=BoardCorrectionSnapshot(id:UUID(),capturedAt:Date(),image:image,
            reference:referenceImage,calibration:calibration,referenceCalibration:referenceCalibration,
            observation:observation,threshold:threshold,quarterTurns:viewQuarterTurns,source:sourceName)
        boardCorrections.begin(size:size); correctionError=""
        onlineBoard.pauseForCorrection()
        recorder.suspendVision("Correcting the physical board. Recording paused.",preserveOrder:true)
    }
    func cancelBoardCorrection() {
        guard !savingCorrections else {return}
        boardCorrections.cancel(); correctionSnapshot=nil; correctionError=""
    }
    func finishBoardCorrection(confirmReview:Bool=false) {
        guard !savingCorrections, boardCorrections.isEditing, let snapshot=correctionSnapshot else {return}
        let action=confirmReview ? photoReviewAction:nil
        if confirmReview,action==nil {correctionError="This photo no longer verifies the current review. Retake the photo and check the marked points.";return}
        guard confirmReview || !boardCorrections.edits.isEmpty else {cancelBoardCorrection();return}
        let edits=boardCorrections.edits
        savingCorrections=true; correctionError=""
        // Archive before resolving a review. A disk failure keeps the editor
        // open and dispatch paused rather than silently losing valuable labels.
        DispatchQueue.global(qos:.utility).async {
            let outcome=Result {try CorrectionArchive.save(snapshot,edits:edits)}
            DispatchQueue.main.async { [weak self] in
                guard let self else {return}
                self.savingCorrections=false
                guard self.correctionSnapshot?.id == snapshot.id, self.boardCorrections.isEditing else {return}
                switch outcome {
                case .success:
                    if let action {
                        guard self.photoReviewAction?.photo.reviewID==action.photo.reviewID else {
                            self.correctionError="The camera or review changed while saving. Labels were archived; retake the photo before confirming.";return
                        }
                        let error=action.capture
                            ? self.recorder.confirmCaptureReview(action.photo.reviewID,checkedPhoto:action.photo)
                            : self.recorder.confirmBoardRestoration(action.photo.reviewID,checkedPhoto:action.photo)
                        if let error {self.correctionError=error;return}
                        self.reviewPresentation.close()
                    }
                    self.boardCorrections.commit(); self.correctionSnapshot=nil
                    self.onlineBoard.pauseForCorrection()
                    self.stability.reset(); self.stable=false
                case .failure(let error):
                    self.correctionError="Could not save the correction images: \(error.localizedDescription). Your edits are still here; retry when storage is available."
                }
            }
        }
    }
    func clearBoardCorrections(_ reason:String) {
        boardCorrections.clear(reason:reason); correctionSnapshot=nil
    }
    let recorder: GameRecorder
    let reviewPresentation=ReviewPresentation()
    let diagnostics: DiagnosticRecorder
    private var diagnosticDecisionTicket:DiagnosticRecorder.Ticket?
    private var lastDiagnosticSGF=""
    private var diagnosticAnchorRevision=0
    struct CameraOption: Identifiable { let id: String; let name: String }
    @Published var cameras = [CameraOption]()
    @Published var cameraID = "" {didSet {if oldValue != cameraID {
            movementRecoveryPending=false;boardOutline=nil;latestSetupFrame=nil
            lastVerifiedLiveFrameAt=nil;lastSetupHandClearAt=nil
            ai.laser.invalidateCamera()
        }}}
    @Published var cameraStatus = "Choose a camera, or open a photo to begin."
    @Published var running = false {didSet {if oldValue != running {ai.laser.invalidateCamera()}}}
    @Published var cameraState: CameraState = .failed {didSet {if oldValue != cameraState {ai.laser.invalidateCamera()}}}
    struct RawCameraPreview {let image:CGImage;let capturedAt:Double}
    @Published var showsRawCameraView=false {didSet {if !showsRawCameraView {rawCameraPreview=nil}}}
    @Published private(set) var rawCameraPreview:RawCameraPreview?
    // Busy camera frames need not rebuild the entire SwiftUI board. Publish the
    // counter at most once per second; analyzed views still publish immediately.
    var frameCount = 0
    private var lastCounterPublication = -Double.infinity
    @Published var frozen = false {didSet {if oldValue != frozen {ai.laser.invalidateCamera()}}}
    @Published var image: CGImage?
    @Published var size = 19
    @Published var corners = [ImagePoint]()
    @Published var calibration: BoardCalibration?
    @Published var alignmentCheck=AlignmentCheck.idle
    private var printedGridCheckAfter: TimeInterval?
    @Published var detectingGrid = false
    @Published var showGridOverlay = true
    @Published var showStoneOutlines = true
    @Published var straightenBoard = true
    @Published private(set) var rectifiedImage: CGImage?
    private(set) var rectifiedGeometry: BoardRectifiedGeometry?
    // A retained grid is useful for recovery, but is not a trustworthy crop.
    // Keep the full camera field visible until that grid is verified again.
    var cameraPreviewGeometry:BoardRectifiedGeometry? {
        guard boardOutline == nil,!alignmentNeedsRecovery,!detectingGrid,!awaitingReferenceFrame,rectifiedImage != nil else {return nil}
        return rectifiedGeometry
    }
    var cameraPreviewImage:CGImage? {boardOutline?.image ?? (cameraPreviewGeometry == nil ? image:rectifiedImage)}
    @Published private(set) var rectifiedLongAxisRows = true
    @Published private(set) var viewQuarterTurns = 0
    @Published var automaticViewOrientation = true {
        didSet {
            if persistViewSettings {settings.set(automaticViewOrientation,forKey:"PhysicalGo.automaticViewOrientation")}
            if automaticViewOrientation {orientBoardForPlayer()}
        }
    }
    var orientationLocked:Bool {onlineBoard.enabled || (playMode == .ai && ai.hasGame) || recorder.state != .idle}
    var orientationStatus:String {
        if !automaticViewOrientation {return "View set manually"}
        if orientationLocked {return "View held for this game"}
        return aspectConfident || aspectOverridden ? "Long direction upright · flip for your seat" : "Long direction estimated · confirm or rotate"
    }
    func orientBoardForPlayer() {
        guard calibration != nil, stoneCalibrationSession == nil,
              BoardViewOrientationPolicy.canAdjust(automatic:automaticViewOrientation,online:onlineBoard.enabled || (playMode == .ai && ai.hasGame),recording:recorder.state != .idle) else {return}
        setViewTurns(BoardViewOrientationPolicy.preferredTurns(current:viewQuarterTurns,longAxisRows:rectifiedLongAxisRows))
    }
    private func setViewTurns(_ turns:Int) {
        let next=BoardOrientation(turns).turns
        guard next != viewQuarterTurns else {return}
        clearBoardCorrections("Manual corrections cleared because the board orientation changed.")
        viewQuarterTurns=next
        if persistViewSettings {settings.set(viewQuarterTurns,forKey:"PhysicalGo.viewQuarterTurns")}
    }
    func flipView() {guard boardOutline == nil else {return};setViewTurns(viewQuarterTurns+2)}
    @Published var gridStatus = "Grid detection starts automatically when the camera is ready."
    @Published var observation: BoardObservation?
    var visibleObservation: BoardObservation? { observation?.lightingBlocked == true ? nil : observation }
    @Published var stable = false
    @Published var threshold = 0.13 {didSet {if oldValue != threshold {ai.laser.invalidateCamera()}}}
    @Published var labels = [Int: Occupancy]()
    @Published var sampleName = "Board 1 · even light"
    @Published var message = ""
    @Published var hasReference = false
    @Published private(set) var automaticReference = false
    @Published private(set) var automaticReferenceAllowed = true
    private var emptyBoardVerifier = EmptyBoardVerifier()
    @Published var sourceName = "No source"
    @Published private(set) var startupReferenceCaptured = false
    private(set) var referenceImage: CGImage? {
        didSet {if referenceImage !== oldValue {startupReferenceCaptured=false;ai.laser.invalidateCamera()}}
    }
    private var reference: GrayFrame?
    private var trackingAnchor: AutoGridDetector.TrackingAnchor? {didSet {diagnosticAnchorRevision += 1}}
    private(set) var referenceCalibration: BoardCalibration? {didSet {if oldValue != referenceCalibration {ai.laser.invalidateCamera()}}}
    @Published var recoverySpeechEnabled=true {
        didSet {
            if persistViewSettings {settings.set(recoverySpeechEnabled,forKey:"PhysicalGo.recoverySpeech")}
            if !recoverySpeechEnabled {recoverySpeech.stop(reason:"recovery speech muted")}
        }
    }
    private let recoverySpeech:RecoverySpeech
    private lazy var recordingWarningFeedback=RecordingWarningFeedback(speech:recoverySpeech)
    private lazy var boardViewFeedback=BoardViewRecoveryFeedback(speech:recoverySpeech)
    private var boardAlignmentGate=BoardAlignmentGate()
    private lazy var clockPauseAnnouncements=ClockPauseAnnouncements(speech:recoverySpeech)
    private var lightingRecovery=LightingRecovery()
    @Published private(set) var lightingNeedsRecovery=false
    @Published private(set) var lightingNeedsHelp=false
    @Published private(set) var lightingAdjusted=false
    /// Shared by live analysis and deterministic recovery tests. Never changes
    /// accepted stones, the empty reference, or a manually paused recording.
    func applyLightingRecovery(_ input:BoardObservation,fresh:Bool,now:Double)->BoardObservation {
        let wasActive=lightingNeedsRecovery,wasHelp=lightingNeedsHelp
        let words=lightingRecovery.update(blocked:input.lightingBlocked,fresh:fresh,now:now,
            speech:recoverySpeechEnabled && running && cameraState == .live && !frozen && !alignmentNeedsRecovery)
        lightingNeedsRecovery=lightingRecovery.active;lightingNeedsHelp=lightingRecovery.needsHelp
        lightingAdjusted=input.lightingAdjusted && !lightingNeedsRecovery
        if wasActive && !lightingNeedsRecovery {recoverySpeech.resolved(.lighting)}
        if let words {recoverySpeech.request(.lighting,text:words,settings:recorder.clock.sounds)}
        if wasActive != lightingNeedsRecovery || wasHelp != lightingNeedsHelp {
            diagnostics.event("lighting recovery",details:["active":lightingNeedsRecovery,"needsHelp":lightingNeedsHelp,
                "adjusted":input.lightingAdjusted,"uptime":now])
        }
        var result=input
        if lightingNeedsRecovery {
            result.lightingBlocked=true
            result.notice=lightingNeedsHelp ? "Improve lighting across the board and reduce glare. Stones can stay in place."
                : "Adjusting to the lighting. Please pause play while the view is checked."
        }
        return result
    }
    private var recoveryPrompt=BoardRecoveryPrompt()
    @Published private(set) var recoveryLikelyObstruction=false
    private func updateRecoverySpeech() {
        if !alignmentNeedsRecovery {recoverySpeech.resolved(.alignment);recoveryLikelyObstruction=false}
        if let words=recoveryPrompt.update(recovering:alignmentNeedsRecovery,
                                           needsHelp:recoveryNeedsFullBoard || recoverySearchExhausted,
                                           enabled:recoverySpeechEnabled && running && cameraState == .live && !frozen,
                                           now:ProcessInfo.processInfo.systemUptime,obstructed:recoveryLikelyObstruction) {
            recoverySpeech.request(.alignment,text:words,settings:recorder.clock.sounds)
        }
    }
    @Published private(set) var alignmentNeedsRecovery = false {didSet {if oldValue != alignmentNeedsRecovery {ai.laser.invalidateCamera()};updateRecoverySpeech()}}
    @Published private(set) var recoveryNeedsFullBoard=false {didSet {updateRecoverySpeech()}}
    @Published private(set) var recoveryDetail=""
    var recoveryExpected:[Occupancy] {
        if setupSelectionUnreadable || (setupCalibration != nil && setupGrid == nil) {return []}
        if playMode == .ai {
            // Ended games retain their history, but no longer anchor the physical grid.
            guard ai.snapshot?.ended == false,ai.size == size else {return []}
            let position=setupCalibration?.purpose == .continueGame ? ai.referenceCells:ai.cells
            return position.map {Occupancy(rawValue:$0) ?? .uncertain}
        }
        if playMode == .online {
            guard onlineBoard.size==size,onlineBoard.cells.count==size*size else {return []}
            return (0..<size*size).map {raw in
                Occupancy(rawValue:onlineBoard.cells[PhysicalMoveInference.displayedPoint(row:raw/size,col:raw%size,size:size,quarterTurns:viewQuarterTurns)]) ?? .uncertain
            }
        }
        guard recorder.state != .finished,recorder.moveCount>0,
              let board=recorder.positions.last,board.size==size else {return []}
        return board.grid.flatMap {$0}.map {stone -> Occupancy in
            if stone == Stone.black {return .black}
            if stone == Stone.white {return .white}
            return .empty
        }
    }
    @Published private(set) var alignmentRecoveries = 0
    @Published private(set) var recoveryChecks = 0
    @Published private(set) var recoverySearchAttempts = 0
    @Published private(set) var recoverySearchExhausted = false {didSet {updateRecoverySpeech()}}
    private var nextRecoverySearch = 0.0
    private let maximumRecoverySearches = 3
    var gridIndicator: String {
        if awaitingReferenceFrame && !alignmentNeedsRecovery { return "Waiting to verify grid…" }
        guard alignmentNeedsRecovery else {
            return calibration != nil ? "Grid detected" : lookingForGrid ? "Looking for grid…" : "Grid not set"
        }
        if detectingGrid { return "Searching whole view…" }
        if frozen || !running || cameraState != .live { return "Grid recovery paused" }
        if recoverySearchExhausted { return "Grid needs attention" }
        return "Reacquiring grid…"
    }
    private func resetRecoverySearch() {
        recoveryChecks = 0; recoverySearchAttempts = 0; recoverySearchExhausted = false
        recoveryNeedsFullBoard=false;recoveryDetail=""
        nextRecoverySearch = 0
    }
    private var stability = ObservationStability()
    private let camera = CameraCapture()
    private var acceptsFrames = false
    private var needsFreshReference = false
    @Published private(set) var awaitingReferenceFrame = false
    @Published private(set) var referenceStatus = ""
    private let referenceArchive: ReferenceArchive?
    private var referenceCameraID: String?
    private var referenceCameraName = ""

    private let placementRecognition = PlacementRecognition()
    private let placementReference = CameraRecognitionShadow.Placement()
    private let recognitionShadow = CameraRecognitionShadow.configured()
    private typealias Shadow = CameraRecognitionShadow

    private func shadowState(_ input: CameraAnalysisPipeline.Input) -> Shadow.State? {
        guard playMode == .ai, let game = ai.snapshot else { return nil }
        return Shadow.State(game:game.id,move:game.moves.count,lastPoint:game.moves.last?.point,
            phase:ai.phase.rawValue,setup:input.trackingContext,reference:input.reference?.patchIdentity,
            expected:input.trackingExpected,
            settled:ai.shadowSettled && input.trackingFresh && input.checkAlignment &&
                input.trackingManualPoints.isEmpty && !alignmentNeedsRecovery && !lightingNeedsRecovery &&
                !movementRecoveryPending && !boardCorrections.isEditing && boardCorrections.values.isEmpty &&
                running && !frozen && cameraState == .live && stoneCalibrationSession == nil,
            standby:ai.laser.shadowHolding && !ai.laser.holdingInterrupted && !ai.laser.recoveringCamera)
    }

    private let cameraAnalysis:CameraAnalysisPipeline
    let incidentRecording:IncidentCameraRecording?
    private var handOutlineTracking=HandOutlineTracker()
    private var emptyLighting=KnownEmptyLighting()
    private var processingBusy = false
    private lazy var cameraSafetyLane:CameraSafetyLane = {
        let guidance=ai.laser,handClock=ai.handClock
        let incidentMailbox=incidentRecording?.mailbox
        return CameraSafetyLane(pipeline:cameraAnalysis,broker:guidance.frames,
            publish:{frame,evidence,context,recovery in
                guidance.receiveSafety(frame:frame,evidence:evidence,context:context,alignmentNeedsRecovery:recovery)
                handClock.observe(evidence,frame:frame,context:context,recovering:recovery)
            },publishSupplemental:{image,ticket,evidence,calibration,sequence,done in
                if evidence.visionWaitPrior != nil || evidence.surfaceHoldOnly {
                    handClock.observe(evidence,frame:ticket.frame,context:ticket.context,recovering:ticket.alignmentNeedsRecovery)
                }
                guidance.receiveSupplementalSafety(image,ticket:ticket,evidence:evidence,
                    calibration:calibration,sequence:sequence,done:done)
            },observe:{image,ticket,evidence in
                incidentMailbox?.offer(.init(image:image,frame:ticket.frame,cameraID:ticket.cameraID,
                    cameraContext:ticket.context,evidence:evidence,alignmentNeedsRecovery:ticket.alignmentNeedsRecovery))
            },dotCapture:{image,ticket,calibration in
                guidance.observeDot(image,ticket:ticket,calibration:calibration)
            },alignmentLost:{
                guidance.invalidateWorkerCamera()
                DispatchQueue.main.async { NSSound(named:"Basso")?.play() }
            },revoked:{guidance.invalidateWorkerCamera()})
    }()
    private struct WaitingLaserAnalysis {
        let image:CGImage
        let ticket:DiagnosticRecorder.Ticket?
        let capturedAt:Double
        let timestamp:CameraFrameTimestamp?
        let laserFrame:PhysicalLaserFrameBroker.Frame
        let traceOfferedAt:Double?
    }
    private var waitingLaserAnalysis=LatestAnalysisInput<WaitingLaserAnalysis>()
    private func drainWaitingLaserAnalysis() {
        guard let next=waitingLaserAnalysis.take(now:ProcessInfo.processInfo.systemUptime,revision:revision),
              playMode == .ai,running,!frozen,cameraState == .live,
              next.laserFrame.streamEpoch==ai.laser.frames.streamEpoch else {return}
        if let offered=next.traceOfferedAt {
            PhysicalLatencyTrace.shared?.record("camera_latest_slot_take",fields:[
                "frameID":String(next.laserFrame.frameID),"streamEpoch":next.laserFrame.streamEpoch.uuidString],metrics:[
                "captureUptime":next.capturedAt,"residenceSeconds":ProcessInfo.processInfo.systemUptime-offered])
        }
        analyze(next.image,diagnosticTicket:next.ticket,captureUptime:next.capturedAt,
                frameTimestamp:next.timestamp,laserFrame:next.laserFrame)
    }
    @Published private(set) var lastVerifiedLiveFrameAt:Double?
    private var revision = 0 {didSet {
        ai.laser.invalidateCamera()
        handOutlineTracking.reset()
        lastVerifiedLiveFrameAt=nil;lastSetupHandClearAt=nil
        trackedBoardObservation=nil;establishedStones.reset();stoneTrackingReport = .init()
    }}
    private var lightingRevision=0
    private func invalidateAnalysis(preservingLighting:Bool=false) {
        placementReference.invalidate();placementRecognition.invalidate()
        movementRecoveryPending=false
        revision += 1
        if preservingLighting {emptyLighting.suspend()}
        else {lightingRevision += 1;emptyLighting.reset()}
    }
    private var gridGeneration = 0
    private var automaticGridArmed = true
    private var manualCornerMode = false
    private var nextAutomaticGridAttempt = 0.0
    var lookingForGrid: Bool { detectingGrid || automaticGridArmed }
    var selectingCorners: Bool { calibration == nil && !lookingForGrid }
    // Injectable for synthetic classifier fixtures that deliberately contain no printed grid.
    var tracksCameraMotion = true {didSet {if oldValue != tracksCameraMotion {ai.laser.invalidateCamera()}}}
    private let automaticGridEnabled: Bool
    private let persistViewSettings: Bool
    private let settings:UserDefaults
    private let discoversCameras:Bool
    private var preferredCameraID:String?
    private var preferredCameraName=""
    private var attemptedLaunchCamera=false
    var orientation: BoardOrientation { BoardOrientation(viewQuarterTurns) }
    @Published private(set) var aspectConfident = false
    @Published private(set) var aspectOverridden = false
    @Published private(set) var aspectStoneCount = 0
    @Published private(set) var aspectGridLineCount = 0
    private var nextAspectCheck = 0.0
    private var pendingStoneAxis:Bool?

    func estimateBoardAspect(orient:Bool = true) {
        guard let calibration,let image else { return }
        let estimate=BoardAspectEstimate.estimate(calibration,width:image.width,height:image.height,frame:GrayFrame(image:image,includeColor:false))
        rectifiedLongAxisRows=estimate.longAxisRows; aspectGridLineCount=estimate.gridLineSamples
        aspectConfident=estimate.confident; aspectOverridden=false; aspectStoneCount=0; nextAspectCheck=0; pendingStoneAxis=nil
        if orient {orientBoardForPlayer()}
    }
    func swapLongSide() {
        rectifiedLongAxisRows.toggle(); aspectOverridden=true; orientBoardForPlayer(); perspectiveViewChanged()
    }
    var displayedCorners: [ImagePoint] { calibration == nil ? corners : orientation.displayedCorners(corners) }
    private let gridQueue = DispatchQueue(label: "PhysicalGo.grid", qos: .userInitiated)
    var cornerPrompt: String {
        let names = ["top-left", "top-right", "bottom-right", "bottom-left"]
        return corners.count < 4 ? "Hover to magnify · Click the \(names[corners.count]) corner intersection" : "Grid aligned"
    }
    init(discoverCameras: Bool = true, automaticGridDetection: Bool = true, restoreViewSettings: Bool = true, referenceArchive: ReferenceArchive? = .standard, recordingStorage: URL? = GameRecorder.recordingsDirectory, settings:UserDefaults = .standard, diagnosticRoot:URL = CaptureFolders.diagnostics, moveEvidenceRoot:URL = MoveEvidenceCapture.directory, recoveryAudio:(any RecoverySpeechOutput)?=nil, stoneSetLibraryURL:URL = StoneSetProfileStore.defaultLibraryURL, ai suppliedAI:PhysicalAI?=nil, onlineBoard suppliedOnlineBoard:PhysicalOnlineBoard?=nil,woodenBoardPerimeterURL:URL?=WoodenBoardPerimeter.defaultURL,stoneCalibrationArchiveRoot:URL=StoneCalibrationArchive.directory,occupiedReferenceRoot:URL?=nil,cameraAnalysis suppliedCameraAnalysis:CameraAnalysisPipeline?=nil,incidentRecordingRunID:String?=nil,incidentRecording suppliedIncidentRecording:IncidentCameraRecording?=nil,boardOutlineEvidenceRoot:URL=CaptureFolders.root.appendingPathComponent("Board Outline Calibration")) {
        self.cameraAnalysis=suppliedCameraAnalysis ?? CameraAnalysisPipeline()
        self.boardOutlineEvidenceRoot=boardOutlineEvidenceRoot
        self.occupiedReferenceRoot=occupiedReferenceRoot
        self.stoneCalibrationArchiveRoot=stoneCalibrationArchiveRoot
        let selectionURL=referenceArchive?.url.deletingLastPathComponent().appendingPathComponent("Calibration Setup.json")
        setupSelectionURL=selectionURL
        var selection:SetupCalibration?
        if let selectionURL {
            do {selection=try SetupCalibration.read(at:selectionURL)}
            catch {setupSelectionUnreadable=true}
        }
        setupCalibration=selection
        let directory=selectionURL.flatMap { selection?.directory(nextTo:$0) }
        if let directory {
            if let grid=try? JSONDecoder().decode(SetupCalibration.Grid.self,
                from:Data(contentsOf:directory.appendingPathComponent("Grid.json"))),
               BoardCalibration(size:grid.calibration.size,corners:grid.calibration.corners)==grid.calibration,
               !grid.cameraID.isEmpty,(1...16384).contains(grid.width),(1...16384).contains(grid.height) {
                setupGrid=grid
            }
        }
        let legacyPerimeterURL=restoreViewSettings ? woodenBoardPerimeterURL:nil
        let perimeterWasRequired=restoreViewSettings &&
            (settings.bool(forKey:WoodenBoardPerimeter.requiredSettingKey) ||
             (legacyPerimeterURL.map {FileManager.default.fileExists(atPath:$0.path)} ?? false))
        woodenBoardPerimeter=WoodenBoardPerimeterStore(
            url:setupSelectionUnreadable ? nil : (directory?.appendingPathComponent("wooden-board-perimeter.json") ?? legacyPerimeterURL),
            required:perimeterWasRequired || selection != nil || setupSelectionUnreadable,
            onProfileLoaded:restoreViewSettings ? {settings.set(true,forKey:WoodenBoardPerimeter.requiredSettingKey)}:nil)
        resumableStoneCalibrationFolder=setupSelectionUnreadable ? nil : StoneCalibrationArchive.latestIncomplete(
            root:selection.map {stoneCalibrationArchiveRoot.appendingPathComponent($0.id.uuidString)} ?? stoneCalibrationArchiveRoot)
        let ai=suppliedAI ?? PhysicalAI()
        self.ai=ai
        incidentRecording=suppliedIncidentRecording ?? incidentRecordingRunID.map {
            IncidentCameraRecording(runId:$0,bridge:ai.laser.directory,captures:CaptureFolders.root)
        }
        self.aiMoveClick=PhysicalAIMoveClick(settings:restoreViewSettings ? settings:nil)
        self.onlineBoard=suppliedOnlineBoard ?? PhysicalOnlineBoard()
        self.stoneSets=StoneSetProfileStore(fileURL:stoneSetLibraryURL)
        self.settings=settings;discoversCameras=discoverCameras
        self.recoverySpeech=RecoverySpeech(audio:recoveryAudio)
        self.recorder = GameRecorder(storage:recordingStorage)
        self.diagnostics = DiagnosticRecorder(root:diagnosticRoot)
        self.moveEvidenceCapture = MoveEvidenceCapture(root:moveEvidenceRoot)
        self.referenceArchive = referenceArchive
        automaticGridEnabled = automaticGridDetection
        persistViewSettings = restoreViewSettings
        correctionSubscription=boardCorrections.objectWillChange.sink { [weak self] _ in
            self?.ai.laser.invalidateCamera();self?.objectWillChange.send()
        }
        recorder.$autosaveURL.compactMap {$0}.sink { [weak self] url in
            guard let self,self.persistViewSettings else {return}
            LastLocalGame(settings:self.settings).remember(url)
        }.store(in:&clockSubscriptions)
        if restoreViewSettings {
            if settings.object(forKey:"PhysicalGo.recoverySpeech") != nil {recoverySpeechEnabled=settings.bool(forKey:"PhysicalGo.recoverySpeech")}
            if settings.object(forKey:"PhysicalGo.refreshOccupiedReference") != nil {refreshOccupiedReference=settings.bool(forKey:"PhysicalGo.refreshOccupiedReference")}
            preferredCameraID=settings.string(forKey:"PhysicalGo.lastCameraID")
            preferredCameraName=settings.string(forKey:"PhysicalGo.lastCameraName") ?? ""
            if let value=settings.object(forKey:"PhysicalGo.interfaceScale") as? Double, value.isFinite { interfaceScale=min(1.5,max(0.9,value)) }
            if let raw=settings.string(forKey:"PhysicalGo.soundMode"), let mode=RecordingSounds(rawValue:raw) {
                soundMode = mode
            } else if settings.object(forKey:"PhysicalGo.recordingSounds") != nil && !settings.bool(forKey:"PhysicalGo.recordingSounds") {
                soundMode = .off
            }
        }
        if restoreViewSettings {
            showDiagnostics=settings.bool(forKey:"PhysicalGo.showDiagnostics")
            playMode=PhysicalPlayMode(rawValue:settings.string(forKey:"PhysicalGo.playMode") ?? "") ?? .local
        }
        // Property observers do not run for initial assignments in init.
        onlineBoard.enabled = playMode == .online
        recorder.clock.$engine.sink { [weak self] clock in
            guard let self else {return}
            self.camera.setTimingClock(self.playMode == .local ? clock:nil,laserGuidance:self.playMode == .ai && self.ai.laser.enabled)
        }.store(in:&clockSubscriptions)
        configurePlacementChime()
        onlineBoard.onEvidenceCapture = { [weak self] event in
            guard let self,self.diagnosticSettings.enabled,self.diagnosticSettings.unusualMoves else {return nil}
            return self.moveEvidenceCapture.trigger(event,now:event["uptime"] as? Double ?? ProcessInfo.processInfo.systemUptime)
        }
        recorder.onEvidenceCapture = { [weak self] event in
            guard let self,self.playMode == .local,self.diagnosticSettings.enabled,self.diagnosticSettings.unusualMoves else {return nil}
            var details=event
            details["viewQuarterTurns"]=self.viewQuarterTurns
            for (key,plistKey) in [("appVersion","CFBundleShortVersionString"),("appBuild","CFBundleVersion"),("sourceHash","PhysicalGoSourceHash")] {
                details[key]=Bundle.main.object(forInfoDictionaryKey:plistKey) ?? "development"
            }
            return self.moveEvidenceCapture.trigger(details,now:event["uptime"] as? Double ?? ProcessInfo.processInfo.systemUptime)
        }
        if restoreViewSettings {
            if let data=settings.data(forKey:"PhysicalGo.clockSounds"),let sounds=try? JSONDecoder().decode(LocalClockSounds.self,from:data) {recorder.clock.sounds=sounds}
            if settings.object(forKey:"PhysicalGo.clockAutoPause") != nil {recorder.clock.pauseOnInterruption=settings.bool(forKey:"PhysicalGo.clockAutoPause")}
            if let data=settings.data(forKey:"PhysicalGo.nextClock"),let config=try? JSONDecoder().decode(LocalClockSettings.self,from:data),config.validationError==nil {newGameClock=config}
        }
        if restoreViewSettings {
            diagnosticSettings=DiagnosticSettings.load(settings)
            let limit=settings.integer(forKey:"PhysicalGo.diagnosticLimitGB")
            if DiagnosticRecordingLimits.recordingGB.contains(limit) {diagnostics.limitGB=limit}
            let archiveLimit=settings.integer(forKey:"PhysicalGo.diagnosticArchiveLimitGB")
            if DiagnosticRecordingLimits.archiveGB.contains(archiveLimit) {diagnostics.archiveLimitGB=archiveLimit}
        }
        recorder.setupPlayBlocker = { [weak self] in self?.setupPlayBlocker }
        ai.setupPlayBlocker = { [weak self] in self?.setupPlayBlocker }
        ai.n11SetupContinuity = { [weak self] in
            // A full read that matched the current grid, lighting and clear hand
            // can maintain setup while the controller changes dark watermarks.
            // It cannot prove vacancy or issue/renew permission to illuminate.
            guard let self, self.lastVerifiedLiveFrameAt == nil,
                  let clear=self.lastSetupHandClearAt else {return false}
            return self.setupBlocker(verifiedAt:clear) == nil
        }
        ai.n11CameraReady = { [weak self] in
            guard let self else {return false}
            return self.playMode == .ai && self.running && !self.frozen && self.recognitionShadow != nil &&
                !self.alignmentNeedsRecovery && !self.lightingNeedsRecovery &&
                self.boardCorrections.values.isEmpty && !self.boardCorrections.isEditing
        }
        ai.resumeAfterRecalibration = { [weak self] in
            guard let self,let setup=self.setupCalibration,setup.purpose == .continueGame,
                  let grid=self.setupGrid else {return false}
            let context=SetupCalibration.cameraContext(cameraID:grid.cameraID,calibration:grid.calibration,setup:setup)
            return self.ai.snapshot?.verifiedPosition?.cameraContext != context
        }
        ai.laser.setupConnectionBlocker = { [weak self] in self?.setupLaserBlocker }
        ai.laser.onTargetIndicated = { [weak self] _ in
            guard let self else {return}
            self.aiMoveClick.indicate()
        }
        configureDiagnosticCollection()
        recorder.clock.onByoyomiPeriodChange = { [weak self] change in self?.capturePeriodChange(change) }
        diagnostics.$archiveLimitGB.dropFirst().sink { [weak self] value in
            guard let self,self.persistViewSettings else {return}
            self.settings.set(value,forKey:"PhysicalGo.diagnosticArchiveLimitGB")
        }.store(in:&clockSubscriptions)
        diagnostics.$limitGB.dropFirst().sink { [weak self] value in
            guard let self,self.persistViewSettings else {return}
            self.settings.set(value,forKey:"PhysicalGo.diagnosticLimitGB")
        }.store(in:&clockSubscriptions)
        recorder.clock.$sounds.dropFirst().sink { [weak self] value in
            guard let self,self.persistViewSettings,let data=try? JSONEncoder().encode(value) else {return}
            self.settings.set(data,forKey:"PhysicalGo.clockSounds")
        }.store(in:&clockSubscriptions)
        recorder.clock.$engine.map(\.running).removeDuplicates().dropFirst().sink { [weak self] running in
            if running {
                self?.recoverySpeech.cancel(.viewRecovered,reason:"clocks resumed")
                if let self,!self.recorder.needsAttention && !self.recorder.hasDeferredMoves {
                    self.recoverySpeech.resolved(.recordingWarning,reason:"clocks resumed without an unresolved review")
                }
            }
        }.store(in:&clockSubscriptions)
        recorder.clock.$pauseOnInterruption.dropFirst().sink { [weak self] value in
            guard let self,self.persistViewSettings else {return};self.settings.set(value,forKey:"PhysicalGo.clockAutoPause")
        }.store(in:&clockSubscriptions)
        $newGameClock.dropFirst().sink { [weak self] value in
            guard let self,self.persistViewSettings,value.validationError==nil,let data=try? JSONEncoder().encode(value) else {return}
            self.settings.set(data,forKey:"PhysicalGo.nextClock")
        }.store(in:&clockSubscriptions)
        recorder.onMoveAccepted = { [weak self] _,_ in
            guard let self else {return}
            if !self.recorder.needsAttention && !self.recorder.hasDeferredMoves {
                self.recoverySpeech.resolved(.recordingWarning)
            }
            if self.soundMode == .all && !(self.recorder.clock.enabled && self.recorder.clock.sounds.moveBeep) { NSSound(named:"Pop")?.play() }
        }
        recoverySpeech.onSpeechEvent = { [weak self] event,details in self?.recorder.logSpeech(event,details:details) }
        recorder.clock.onSpeechEvent = { [weak self] event,details in
            var fields=details;fields["channel"]="clock"
            self?.recorder.logSpeech(event,details:fields)
        }
        recorder.clock.onAutomaticPause = { [weak self] pause in
            guard let self else {return}
            self.recorder.logAutomaticClockPause(pause)
            self.clockPauseAnnouncements.began(settings:self.recorder.clock.sounds,message:{ [weak self] in
                self?.spokenRecoveryInstruction ?? "Clocks paused. Keep hands clear while the board is verified."
            }) { [weak self] in
                guard let self else {return false}
                return self.recoverySpeechEnabled && self.recorder.clock.audible && self.recorder.clock.automaticPause != nil && !self.recorder.clock.running
            }
        }
        recorder.clock.onAutomaticPauseCleared = { [weak self] in
            guard let self else {return}
            if self.recorder.clock.running {self.recorder.logAutomaticClockResume()}
            self.clockPauseAnnouncements.cleared(running:self.recorder.clock.running,
                blackToPlay:self.recorder.clock.engine.blackToPlay,
                enabled:self.recoverySpeechEnabled && self.recorder.clock.audible && self.recorder.clock.pendingResumeAnnouncement == nil,settings:self.recorder.clock.sounds)
        }
        recorder.clock.onResumeAnnouncement = { [weak self] words in
            guard let self,self.recoverySpeechEnabled,self.recorder.clock.audible else {return}
            self.recoverySpeech.request(.clockResume,text:words,settings:self.recorder.clock.sounds,priority:true)
        }
        recorder.onGameStarted = { [weak self] in
            guard let self,self.soundMode != .off else {return}
            NSSound(named:"Pop")?.play()
        }
        recorder.onFirstStartRequested = { [weak self] in
            guard let self,self.playMode == .local,self.diagnosticSettings.enabled,
                  self.diagnostics.startWithNextGame else {return}
            self.startDiagnostics()
        }
        recorder.onAttention = { [weak self] in self?.playRecordingWarning() }
        recorder.onCaptureConflictChanged = { [weak self] announce in
            guard let self else {return}
            if self.recorder.automaticCaptureConflictPoints.isEmpty {
                self.recoverySpeech.resolved(.captureConflict,reason:"capture conflict no longer visible")
            } else if announce && self.recoverySpeechEnabled && self.recorder.clock.audible {
                self.recoverySpeech.resolved(.recordingWarning,reason:"specific capture guidance available")
                self.recoverySpeech.request(.captureConflict,text:self.spokenRecoveryInstruction,
                    settings:self.recorder.clock.sounds,priority:true,refresh:{ [weak self] in
                        guard let self,self.recoverySpeechEnabled,self.recorder.clock.audible,
                              self.recorder.state == .recording,!self.recorder.handOverBoard,
                              !self.recorder.automaticCaptureConflictPoints.isEmpty else {return nil}
                        return self.spokenRecoveryInstruction
                    })
            }
        }
        recorder.onObservationProcessed = { [weak self] observation,now in
            self?.updateRecordingWarningFeedback(observation,now:now)
        }
        recorder.$autosaveURL.removeDuplicates().dropFirst().sink { [weak self] url in
            self?.recordingWarningFeedback.reset(session:url?.path)
        }.store(in:&clockSubscriptions)
        recorder.onReviewNeeded = { [weak self] in self?.playRecordingWarning() }
        recorder.onDiagnosticEvent = { [weak self] entry in
            guard let self else {return}
            let event=entry["event"] as? String ?? ""
            if self.diagnosticSettings.enabled,(event.hasPrefix("accepted ") || event=="hand-clear clock boundary" || event=="provisional clock press" || event=="paused") {
                self.moveEvidenceCapture.annotate(["recordingDecision":entry],now:entry["uptime"] as? Double ?? ProcessInfo.processInfo.systemUptime)
            }
            guard self.diagnostics.isOpen else {return}
            var details=entry;let sgf=self.recorder.sgf()
            if sgf != self.lastDiagnosticSGF {details["sgf"]=sgf;self.lastDiagnosticSGF=sgf}
            self.diagnostics.event("recorder",ticket:self.diagnosticDecisionTicket,details:["decision":details])
        }
        if restoreViewSettings {
            viewQuarterTurns = BoardOrientation(settings.integer(forKey:"PhysicalGo.viewQuarterTurns")).turns
            if settings.object(forKey:"PhysicalGo.automaticViewOrientation") != nil {
                automaticViewOrientation=settings.bool(forKey:"PhysicalGo.automaticViewOrientation")
            }
        }
        rectifiedLongAxisRows = !BoardOrientation(viewQuarterTurns).swapsDimensions
        if restoreViewSettings {
            if settings.object(forKey:"PhysicalGo.straightenBoard") != nil {
                straightenBoard = settings.bool(forKey:"PhysicalGo.straightenBoard")
            }

        }
        automaticReferenceAllowed = setupCalibration?.purpose != .continueGame
        automaticGridArmed = automaticGridDetection
        camera.configureSafetyLane(cameraSafetyLane)
        camera.onScopedFrame = { [weak self] image,stamp,laserFrame in
            guard let self, self.acceptsFrames else { return }
            self.receiveCameraFrame(image,capturedAt:stamp.capturedAt,frameTimestamp:stamp,laserFrame:laserFrame)
        }
        camera.onStatus = { [weak self] status, state in
            guard let self, self.acceptsFrames else { return }
            self.handleCameraStatus(status, state: state)
        }
        if discoverCameras { refreshCameras() }
        do {
            if let saved = try activeReferenceArchive?.load() {
                if restoreViewSettings && preferredCameraID == nil {
                    preferredCameraID=saved.cameraID;preferredCameraName=saved.cameraName
                }
                if saved.enabled, setupCalibration == nil || (saved.bindingCalibration ?? saved.referenceCalibration) == setupGrid?.calibration {
                    referenceBoundToSetup=setupCalibration != nil
                    restoreReference(saved)
                    image=nil;frozen=false;awaitingReferenceFrame=true
                    referenceStatus="Saved reference restored. Waiting for live alignment verification."
                }
            }
            if let preferredCameraID,cameras.contains(where:{$0.id==preferredCameraID}) {cameraID=preferredCameraID}
        } catch { message = "Could not restore reference: \(error.localizedDescription)" }

    }
    /// Restore history before opening the camera so reacquisition can use its stones.
    /// The recorder restores clocks paused and still requires fresh board verification.
    func restoreLastLocalGame() {
        guard playMode == .local,!recorder.hasGame,let url=LastLocalGame(settings:settings).url else {return}
        do {
            try recorder.restoreSavedGame(from:url)
            if size != recorder.game.boardSize {size=recorder.game.boardSize;boardSizeChanged()}
        } catch {message="Could not reopen the last local game: \(error.localizedDescription)"}
    }
    var diagnosticRecorderState:[String:Any] {
        ["state":String(describing:recorder.state),"moveCount":recorder.moveCount,"status":recorder.status,
         "nextPlayer":recorder.nextPlayer.rawValue,"needsAttention":recorder.needsAttention,
         "pendingMoves":recorder.pendingMoveCount,"unsavedCandidates":recorder.unsavedStoneCount]
    }
    private var diagnosticContext:[String:Any] {
        ["playMode":playMode.rawValue,"cameraID":cameraID,"source":sourceName,"cameraState":String(describing:cameraState),
         "boardSize":size,"threshold":threshold,"calibration":DiagnosticRecorder.value(calibration),
         "referenceCalibration":DiagnosticRecorder.value(referenceCalibration),"hasReference":hasReference,
         "referenceAutomatic":automaticReference,"viewQuarterTurns":viewQuarterTurns,
         "straightenBoard":straightenBoard,"longAxisRows":rectifiedLongAxisRows,
         "tracksCameraMotion":tracksCameraMotion,"alignmentNeedsRecovery":alignmentNeedsRecovery,
         "revision":revision,"gridGeneration":gridGeneration,"frozen":frozen,
         "cameraFrameNumber":frameCount,"recorder":diagnosticRecorderState,
         "targetProcessingFPS":1/CameraProcessingCadence.interval(clock:playMode == .local ? recorder.clock.engine:nil,at:ProcessInfo.processInfo.systemUptime,laserGuidance:playMode == .ai && ai.laser.enabled),
         "manualCorrections":boardCorrections.values.sorted{$0.key<$1.key}.map {["point":$0.key,"occupancy":$0.value.rawValue] as [String:Any]},
         "editingCorrections":boardCorrections.isEditing]
    }
    func armDiagnosticsForNextGame(_ armed:Bool) {
        guard !armed || (playMode == .local && diagnostics.canStart) else {return}
        if armed && !diagnosticSettings.enabled {diagnosticSettings.enabled=true}
        diagnostics.startWithNextGame=armed
    }
    func startDiagnostics() {
        diagnostics.startWithNextGame=false
        if !diagnosticSettings.enabled {diagnosticSettings.enabled=true}
        var context=diagnosticContext
        context["appVersion"]=Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String ?? "development"
        context["appBuild"]=Bundle.main.object(forInfoDictionaryKey:"CFBundleVersion") as? String ?? "development"
        context["sourceHash"]=Bundle.main.object(forInfoDictionaryKey:"PhysicalGoSourceHash") as? String ?? "development"
        context["initialSGF"]=recorder.sgf();context["timezone"]=TimeZone.current.identifier
        let checkpoint=handOutlineTracking.checkpoint
        do {
            try diagnostics.start(context:context,handOutlineCheckpoint:checkpoint,recordStartEvent:true)
            lastDiagnosticSGF=recorder.sgf()
        }catch {message="Could not start diagnostic capture: \(error.localizedDescription)"}
    }
    @discardableResult private func diagnosticFrame(_ image:CGImage,at time:Double = ProcessInfo.processInfo.systemUptime,source:String)->DiagnosticRecorder.Ticket? {
        guard diagnostics.isCapturing else {return nil}
        var context=diagnosticContext;context["delivery"]=source
        return diagnostics.capture(image,at:time,context:context,reference:referenceImage,anchor:trackingAnchor,anchorRevision:diagnosticAnchorRevision)
    }
    private func configurePlacementChime() {
        recorder.onAmbiguity = { [weak self] in
            guard let self,self.soundMode != .off else {return}
            NSSound(named:"Glass")?.play()
        }
        if soundMode == .adjustments {
            recorder.onPlacementChime = { _ in NSSound(named:"Glass")?.play() }
        } else { recorder.onPlacementChime = nil }
    }
    private func updateRecordingWarningFeedback(_ observation:BoardObservation,now:Double) {
        let stamp=observation.capturedAt ?? now
        let expected=recorder.interpretedBoard.map{DeferredMoveHistory.states($0)}
        let agrees = cameraState == .live && !frozen && !alignmentNeedsRecovery &&
            !observation.lightingBlocked && observation.handObstructed == false &&
            observation.size==recorder.game.boardSize && expected==observation.signature
        let resolved = !recorder.visibilityWarning && recorder.adjustmentIssues.isEmpty && !recorder.hasDeferredMoves &&
            recorder.pendingMoveCount==0 && (recorder.state == .paused || !recorder.needsAttention) &&
            !recorder.clock.requiresReview && recorder.saveError==nil && recorder.pendingSaveError==nil &&
            recorder.reviewSaveError==nil && recorder.clock.saveError==nil && !recorder.recoveryReadBlocked
        recordingWarningFeedback.observe(session:recorder.autosaveURL?.path,agrees:agrees,resolved:resolved,
            fresh:stamp.isFinite && stamp<=now && now-stamp<1.5,now:stamp,
            enabled:recoverySpeechEnabled && recorder.clock.audible,
            clocksEnabled:recorder.clock.enabled,clockRunning:recorder.clock.running,settings:recorder.clock.sounds)
    }
    private func playRecordingWarning() {
        guard recorder.automaticCaptureConflictPoints.isEmpty else {return}
        if soundMode == .all {
            NSSound(named:"Basso")?.play()
            recorder.logSpeech("warning sound requested",details:["sound":"Basso","channel":"recording"])
        }
        if recoverySpeechEnabled && recorder.clock.audible {
            recordingWarningFeedback.began(session:recorder.autosaveURL?.path)
            recoverySpeech.request(.recordingWarning,text:spokenRecoveryInstruction,settings:recorder.clock.sounds,refresh:{ [weak self] in
                guard let self,self.recoverySpeechEnabled,self.recorder.clock.audible,
                      self.recorder.needsAttention || self.recorder.visibilityWarning || self.recorder.hasDeferredMoves else {return nil}
                return self.spokenRecoveryInstruction
            })
        }
        // One alert per problem episode; the recorder bounds reminders. A
        // delayed second failure pulse can overlap a successful confirmation.
    }
    var spokenRecoveryInstruction:String {
        let prefix=recorder.clock.enabled && !recorder.clock.running ? "Clocks paused.":"Please pause play."
        if cameraState != .live {return "\(prefix) The camera is not providing a live view. Reconnect or select the board camera, then show the full board before resuming."}
        if frozen {return "\(prefix) The camera view is frozen. Unfreeze the live view and move your hands clear before resuming."}
        if lightingNeedsRecovery {return "\(prefix) The board is too dark or affected by glare. Improve lighting across the board and keep the stones in place while the view is checked."}
        if alignmentNeedsRecovery {
            return recoveryLikelyObstruction
                ? "\(prefix) Part of the board is hidden. Move hands and other obstructions clear. Keep the camera in place while alignment is checked."
                : "\(prefix) The camera grid no longer matches the board. Show all four corners and keep the camera steady while alignment is checked."
        }
        return recorder.spokenRecoveryInstruction(orientation:orientation)
    }
    func handleCameraStatus(_ status: String, state: CameraState) {
        diagnostics.event("camera status",details:["message":status,"state":String(describing:state)])
        cameraStatus = status; cameraState = state; running = state.active
        if state == .live,persistViewSettings,let selected=cameras.first(where:{$0.id==cameraID}) {
            preferredCameraID=selected.id;preferredCameraName=selected.name
            settings.set(selected.id,forKey:"PhysicalGo.lastCameraID")
            settings.set(selected.name,forKey:"PhysicalGo.lastCameraName")
        }
        if state != .live {
            ai.laser.cameraStreamChanged()
            boardViewFeedback.reset()
            recoverySpeech.finishCurrent(reason:"camera stream interrupted")
            recorder.suspendVision("Camera interrupted. Recording waits for the board to match the accepted position.",preserveOrder:true)
            emptyBoardVerifier.reset()
            stable = false; stability.reset(); invalidateAnalysis(preservingLighting:true)
            if detectingGrid {
                cancelGridDetection()
                automaticGridArmed = automaticGridEnabled && calibration == nil && corners.isEmpty
                gridStatus = "Camera interrupted. Wait for a fresh view, then check the grid."
            }
        }
        if state == .recovering || state == .failed {
            needsFreshReference = true
            if !frozen { pauseForFreshFrame() }
        }
        // Failure ends this stream, not the user's camera request. Keep callbacks
        // enabled so a selected-device reconnect or system wake can recover it.
        // Explicit Stop clears acceptsFrames and rejects later callbacks.

    }
    private func pauseForFreshFrame() {
        observation = nil; labels = [:]; stable = false; stability.reset(); emptyBoardVerifier.reset()
        rectifiedImage = nil; rectifiedGeometry = nil
        invalidateAnalysis(preservingLighting:true); needsFreshReference = false; awaitingReferenceFrame = true
        if hasReference { referenceStatus = "Reference preserved. Waiting to check a fresh camera frame." }
        message = "Waiting for a fresh camera frame to verify grid alignment."
    }
    private func disableSavedReference() {
        do { try activeReferenceArchive?.disableAutomaticReuse() }
        catch { message = "Could not update saved reference: \(error.localizedDescription)" }
    }
    private func persistReference() {
        guard let referenceImage, let referenceCalibration, let calibration,
              setupCalibration == nil || referenceBoundToSetup else { return }
        do {
            try activeReferenceArchive?.save(image:referenceImage,referenceCalibration:referenceCalibration,
                calibration:calibration,cameraID:referenceCameraID,cameraName:referenceCameraName,
                bindingCalibration:setupGrid?.calibration ?? referenceBindingGrid)
            referenceStatus = activeReferenceArchive == nil ? "Reference ready." : "Reference saved on this Mac; reused across camera and app restarts."
        } catch { referenceStatus = "Reference ready for this session, but could not save: \(error.localizedDescription)" }
    }
    private func bindReferenceCamera() {
        referenceCameraID = cameraID.isEmpty ? nil : cameraID
        referenceCameraName = cameras.first(where:{$0.id == cameraID})?.name ?? sourceName
    }
    private func restoreReference(_ saved:ReferenceArchive.Snapshot) {
        size = saved.calibration.size; calibration = saved.calibration; corners = saved.calibration.corners
        referenceImage = saved.image; reference = GrayFrame(image:saved.image); referenceCalibration = saved.referenceCalibration
        referenceBindingGrid=saved.bindingCalibration
        referenceCameraID = saved.cameraID; referenceCameraName = saved.cameraName
        if let id = saved.cameraID, cameras.contains(where:{$0.id == id}) { cameraID = id }
        else if saved.cameraID == nil {
            let matches = cameras.filter { $0.name == saved.cameraName }
            if matches.count == 1 { cameraID = matches[0].id; referenceCameraID = cameraID }
        }
        if let frame = reference {
            trackingAnchor = AutoGridDetector.trackingAnchor(frame:frame,calibration:saved.referenceCalibration)
        }
        hasReference = true; automaticReference = false; automaticGridArmed = false; manualCornerMode = false
        alignmentNeedsRecovery = false; resetRecoverySearch(); emptyBoardVerifier.reset()
        sourceName = saved.cameraName
        let aspect = BoardAspectEstimate.estimate(saved.calibration,width:saved.image.width,height:saved.image.height,frame:GrayFrame(image:saved.image,includeColor:false))
        aspectGridLineCount=aspect.gridLineSamples
        rectifiedLongAxisRows = aspect.longAxisRows; aspectConfident = aspect.confident; aspectOverridden = false
        orientBoardForPlayer()
        gridStatus = "Saved grid restored. Live alignment will be checked when the camera starts."
    }
    func openSample() {
        let panel = NSOpenPanel(); panel.title = "Open Physical Go sample folder"
        panel.canChooseFiles = false; panel.canChooseDirectories = true
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        do { try openSample(from:folder) }
        catch { message = "Could not open sample: \(error.localizedDescription)" }
    }
    func openSample(from folder:URL) throws {
        // Decode and validate everything before replacing the current session.
        let sample = try ReferenceArchive.readSample(folder)
        stop(); resetCalibration(); restoreReference(sample.reference)
        image = sample.frame; frozen = true; awaitingReferenceFrame = false; needsFreshReference = false
        if let turns = sample.turns { viewQuarterTurns = BoardOrientation(turns).turns }
        if let value = sample.threshold, value.isFinite { threshold = min(0.35,max(0.05,value)) }
        sampleName = folder.lastPathComponent
        cameraStatus = "Saved sample · \(folder.lastPathComponent)"
        message = "Replaying the saved frame with its original empty reference. Start camera to return to the live board; stones can stay in place."
        estimateBoardAspect()
        if setupCalibration == nil {persistReference()}
        analyze(sample.frame)
    }
    func refreshCameras() {
        cameras = CameraCapture.devices().map { CameraOption(id: $0.uniqueID, name: $0.localizedName) }
        if !cameras.contains(where: { $0.id == cameraID }) { cameraID = cameras.first?.id ?? "" }
    }
    /// Called once by the app window, not by previews or saved-sample imports.
    /// Injecting activation lets startup selection be tested without opening hardware.
    func startCameraOnLaunch(activate:(()->Void)?=nil) {
        guard !attemptedLaunchCamera else {return}
        attemptedLaunchCamera=true
        guard !running,!frozen else {return}
        if discoversCameras {refreshCameras()}
        if let preferredCameraID {
            if cameras.contains(where:{$0.id==preferredCameraID}) {cameraID=preferredCameraID}
            else {
                let matches=cameras.filter{!preferredCameraName.isEmpty && $0.name==preferredCameraName}
                guard matches.count==1 else {
                    cameraStatus="Last-used camera is unavailable. Connect it, or select another camera and click Start camera."
                    return
                }
                cameraID=matches[0].id
            }
        }
        guard !cameras.isEmpty else {
            cameraStatus="No camera found. Connect a camera, then click Refresh and Start camera."
            return
        }
        if !cameras.contains(where:{$0.id==cameraID}) {cameraID=cameras[0].id}
        if let activate {activate()} else {start()}
    }
    /// Separate from camera activation so restart/restore behavior can be replayed in tests.
    func prepareCameraStart() {
        recorder.suspendVision("Camera restarting. Checking the accepted position before recording continues.",preserveOrder:true)
        if hasReference, let id = referenceCameraID, id == cameraID, setupCalibration == nil || referenceBoundToSetup {
            persistReference(); cancelGridDetection(); automaticGridArmed = false
            pauseForFreshFrame()
        } else {
            resetCalibration(allowAutomatic:true)
        }
        image = nil; frozen = false; acceptsFrames = true
        running = true; cameraState = .starting; frameCount = 0; needsFreshReference = false
        sourceName = cameras.first(where: { $0.id == cameraID })?.name ?? "Camera"
        cameraStatus = "Starting camera…"
    }
    func start() {
        prepareCameraStart(); camera.start(deviceID: cameraID)
    }
    func stop() {
        ai.shutdown()
        incidentRecording?.stop(reason:"Camera stopped.")
        boardViewFeedback.reset()
        recoverySpeech.finishCurrent(reason:"camera stopped")
        moveEvidenceCapture.stop(reason:"Camera stopped")
        diagnostics.event("camera stopped")
        recorder.suspendVision("Camera stopped. The recorded game is preserved.",preserveOrder:true)
        if hasReference { persistReference() }
        acceptsFrames = false; running = false; cameraState = .failed; camera.stop()
        emptyBoardVerifier.reset()
        cameraStatus = "Camera stopped"; stable = false; stability.reset()
        invalidateAnalysis(preservingLighting:true); cancelGridDetection(); automaticGridArmed = false
    }
    func toggleFreeze() {
        ai.pause()
        boardViewFeedback.reset()
        recorder.suspendVision("Frozen or resumed camera. Checking the accepted position before recording continues.",preserveOrder:true)
        frozen.toggle(); emptyBoardVerifier.reset(); invalidateAnalysis(preservingLighting:true); labels = [:]; stability.reset(); stable = false
        if frozen { recoverySpeech.finishCurrent(reason:"camera frozen");cancelGridDetection(); automaticGridArmed = false }
        else if calibration == nil && corners.isEmpty && !manualCornerMode && automaticGridEnabled {
            automaticGridArmed = true; nextAutomaticGridAttempt = 0
        }
        if frozen { message = "Frame frozen. Click intersections in the detected board to label this sample." }
        else { message = "Live detection resumed." }
        if !frozen && needsFreshReference { pauseForFreshFrame() }
        analyze()
    }
    var hasUnfinishedSetupGame:Bool {
        if playMode == .ai {return ai.snapshot?.ended == false}
        return playMode == .local && recorder.hasGame && recorder.state != .finished
    }

    func calibrationSetupBlocker(_ action:CalibrationSetupAction)->String? {
        if playMode == .online || onlineBoard.enabled {return "Switch out of online play before changing calibration or ending a game here."}
        if ai.active || recorder.state == .recording || recorder.state == .verifying || recorder.clock.running {
            return "Pause the current game and its clocks first."
        }
        if !ai.laser.setupResetIsIdle {return "Disconnect the laser bridge and wait for the controller to finish shutting down."}
        if action == .continueGame && !hasUnfinishedSetupGame {return "There is no current game to continue."}
        if action != .continueGame,playMode == .ai,ai.snapshot?.practiceTest != nil {
            return "Return from the practice position to your saved game first."
        }
        if boardOutline != nil || stoneCalibrationSession != nil || savingStoneCalibration || boardCorrections.isEditing || savingCorrections {
            return "Close the open calibration or board review first."
        }
        if action != .newGameSameSetup && setupSelectionURL == nil {return "Saved calibration storage is unavailable."}
        return nil
    }

    @discardableResult func applyCalibrationSetup(_ action:CalibrationSetupAction)->Bool {
        if let blocker=calibrationSetupBlocker(action) {calibrationActionStatus=blocker;return false}
        let shouldEnd=action != .continueGame && hasUnfinishedSetupGame
        if action != .continueGame {
            if playMode == .ai {
                guard ai.archiveForNewSetup() else {calibrationActionStatus=ai.status;return false}
            } else {
                guard recorder.archiveForNewSetup() else {calibrationActionStatus=recorder.status;return false}
            }
        }
        if action == .newGameSameSetup {
            sameSetupReferenceRefreshAt=ProcessInfo.processInfo.systemUptime
            emptyBoardVerifier.reset()
            calibrationActionStatus="Existing setup retained. Clear the board to refresh the empty camera reference."
            return true
        }
        guard let setupSelectionURL else {return false}
        let selection=SetupCalibration(id:UUID(),purpose:action == .continueGame ? .continueGame:.newGame)
        do {try SetupCalibration.save(selection,at:setupSelectionURL)}
        catch {
            let prefix=shouldEnd ? "The game was ended and saved. ":""
            calibrationActionStatus=prefix+"Could not reset calibration: "+error.localizedDescription
            return false
        }

        setupCalibration=selection;setupSelectionUnreadable=false;setupGrid=nil
        sameSetupReferenceRefreshAt=nil
        setupCaptureFence=ProcessInfo.processInfo.systemUptime
        latestSetupFrame=nil
        if action == .newGameNewSetup && playMode == .ai {size=ai.draft.size}
        woodenBoardPerimeter=WoodenBoardPerimeterStore(url:nil,required:true)
        cameraSafetyLane.invalidate();ai.laser.resetSetupAuthority();ai.clearSetupEvidence()
        occupiedReference=OccupiedReference();occupiedReferenceLoaded=true;occupiedReferenceFrame=nil
        occupiedReferenceStatus="No occupied reference captured for this setup."
        stoneAppearanceProfile=nil;stoneAppearanceProfileSession=nil;stoneCalibrationFolder=nil
        resumableStoneCalibrationFolder=nil;inspectingStoneAppearance=false
        boardAlignmentGate.reset();boardViewFeedback.reset()
        recorder.suspendVision("Calibration reset. The game remains paused.",preserveOrder:true,
            checkpoint:false,preservePausedClock:true)
        waitingLaserAnalysis = .init()
        threshold=0.13;tracksCameraMotion=true
        resetCalibration(allowAutomatic:true,suspendingRecorder:false)
        image=nil;rawCameraPreview=nil;frozen=false
        calibrationActionStatus=action == .continueGame
            ? "Keep the game stones in place. Check the printed grid, then measure the wooden board outline."
            : "Clear the board. Check the printed grid and measure the wooden board outline. The empty reference will be captured automatically."
        return true
    }

    private func bindSetupGrid(_ calibration:BoardCalibration,image:CGImage)->Bool {
        guard let directory=setupDirectory,!cameraID.isEmpty else {return false}
        let grid=SetupCalibration.Grid(calibration:calibration,cameraID:cameraID,width:image.width,height:image.height)
        if let setupGrid {return setupGrid == grid}
        do {try SetupCalibration.save(grid,at:directory.appendingPathComponent("Grid.json"))}
        catch {calibrationActionStatus="Could not save new grid: "+error.localizedDescription;return false}
        setupGrid=grid
        return true
    }

    private var setupBoundaryFailure:String? {
        guard let setupCalibration,let setupGrid,let image,
              setupGrid.matches(cameraID:cameraID,width:image.width,height:image.height,size:size) else {
            return setupCalibration == nil ? nil:"Verify the current camera and printed grid for this setup."
        }
        return woodenBoardPerimeter.snapshot(cameraID:cameraID,referenceCalibration:setupGrid.calibration,
            width:image.width,height:image.height,setupGeneration:setupCalibration.id).failure
    }

    var setupPlayBlocker:String? {setupBlocker(verifiedAt:lastVerifiedLiveFrameAt)}
    private func setupBlocker(verifiedAt lastVerifiedLiveFrameAt:Double?)->String? {
        if setupSelectionUnreadable {return "The saved setup could not be read. Reset calibration to begin a fresh setup."}
        if let failure=setupBoundaryFailure {return failure}
        if sameSetupReferenceRefreshAt != nil {
            return "Clear the board and keep hands out of view while the empty reference is refreshed."
        }
        guard let setupCalibration else {return nil}
        if setupCalibration.purpose == .newGame && (!referenceBoundToSetup || !hasReference) {
            return "Keep the board empty and hands clear until the camera captures a new reference."
        }
        guard running,cameraState == .live,!frozen,!detectingGrid,!alignmentNeedsRecovery,!awaitingReferenceFrame,
              let lastVerifiedLiveFrameAt,ProcessInfo.processInfo.systemUptime-lastVerifiedLiveFrameAt<=1 else {
            return "Wait for fresh alignment from the current camera."
        }
        if boardOutline != nil {return "Finish reviewing the wooden board outline first."}
        guard let lastSetupHandClearAt,ProcessInfo.processInfo.systemUptime-lastSetupHandClearAt<=1 else {
            return "Keep hands clear while the camera checks the new board outline."
        }
        return nil
    }

    var managesSetupReference:Bool {setupCalibration != nil || setupSelectionUnreadable}

    var printedGridCheck: CameraAnalysisPipeline.PrintedGridCheck {
        guard playMode == .ai, size == 19, setupCalibration?.purpose == .newGame,
              referenceBoundToSetup, hasReference else { return .disabled }
        // Sparse views must independently verify printed geometry. Later,
        // occupied positions can retain the established alignment evidence
        // when stones cover too many printed intersections or outer rails.
        return recoveryExpected.lazy.filter { $0.stone != nil }.prefix(4).count < 4 ? .required : .optional
    }

    var setupLaserBlocker:String? {
        if setupCalibration?.purpose == .continueGame {
            return "Use the screen marker with this setup. To recalibrate the laser, choose New game with a new setup and clear the board."
        }
        return setupPlayBlocker
    }

    var setupLaserNotice:String? {
        guard setupCalibration != nil,playMode == .ai,!ai.laser.enabled else {return nil}
        if setupCalibration?.purpose == .continueGame {return setupLaserBlocker}
        return "A new laser calibration is required before laser guidance can be used."
    }

    var needsBoardOutline:Bool {setupCalibration != nil && setupBoundaryFailure != nil}

    var canMeasureBoardOutline:Bool {
        guard setupCalibration != nil,let setupGrid,let image,!cameraID.isEmpty,
              setupGrid.matches(cameraID:cameraID,width:image.width,height:image.height,size:size),
              running,cameraState == .live,!frozen,!detectingGrid,!alignmentNeedsRecovery,!awaitingReferenceFrame,
              let latestSetupFrame,latestSetupFrame.image === image,
              ProcessInfo.processInfo.systemUptime-latestSetupFrame.capturedAt<=1,
              ai.laser.setupResetIsIdle,!ai.active,recorder.state != .recording,recorder.state != .verifying else {return false}
        return true
    }

    func beginBoardOutline() {
        guard canMeasureBoardOutline,let calibration,let image,let setupGrid,
              let latestSetupFrame,latestSetupFrame.image === image else {return}
        boardOutline=BoardOutlineDraft(image:image,grid:setupGrid,frameCalibration:calibration,
            displayedTurns:viewQuarterTurns,revision:revision,capturedAt:latestSetupFrame.capturedAt,
            timestamp:latestSetupFrame.timestamp)
    }

    func addBoardOutlineCorner(_ point:ImagePoint) {
        guard var outline=boardOutline,outline.points.count<4 else {return}
        outline.points.append(point);boardOutline=outline
    }

    func undoBoardOutlineCorner() {
        guard var outline=boardOutline,!outline.points.isEmpty else {return}
        outline.points.removeLast();boardOutline=outline
    }

    func resetBoardOutlineCorners() {
        guard var outline=boardOutline,!outline.points.isEmpty else {return}
        outline.points.removeAll()
        boardOutline=outline
    }

    func cancelBoardOutline() {boardOutline=nil}

    var canSaveBoardOutline:Bool {
        guard let outline=boardOutline,outline.revision==revision,outline.grid==setupGrid,
              cameraID==outline.grid.cameraID,running,cameraState == .live,!frozen,!alignmentNeedsRecovery,
              ai.laser.setupResetIsIdle,!ai.active,recorder.state != .recording,recorder.state != .verifying else {return false}
        return outline.boundary != nil
    }

    @discardableResult func saveBoardOutline() -> Bool {
        guard canSaveBoardOutline,let outline=boardOutline,
              let setupCalibration,let directory=setupDirectory,let boundary=outline.boundary,
              let gridDigest=WoodenBoardPerimeter.calibrationSHA256(outline.grid.calibration),
              let png=NSBitmapImageRep(cgImage:outline.image).representation(using:.png,properties:[:]) else {
            calibrationActionStatus="Wait for a fresh aligned view and review all four corners of the top wooden surface."
            return false
        }
        let digest=SHA256.hash(data:png).map {String(format:"%02x",$0)}.joined()
        let profile=WoodenBoardPerimeter(schemaVersion:1,cameraID:outline.grid.cameraID,
            referenceCalibrationSHA256:gridDigest,referenceImageSHA256:digest,imageWidth:outline.grid.width,
            imageHeight:outline.grid.height,boundary:boundary,setupGeneration:setupCalibration.id)
        let destination=directory.appendingPathComponent("wooden-board-perimeter.json")
        do {
            let evidence=boardOutlineEvidenceRoot.appendingPathComponent(setupCalibration.id.uuidString)
                .appendingPathComponent(UUID().uuidString)
            try CaptureFolders.prepareDirectory(evidence)
            try png.write(to:evidence.appendingPathComponent("camera.png"),options:.atomic)
            let provenance:[String:Any]=[
                "setupGeneration":setupCalibration.id.uuidString,"cameraContext":SetupCalibration.cameraContext(
                    cameraID:outline.grid.cameraID,calibration:outline.grid.calibration,setup:setupCalibration),
                "cameraID":outline.grid.cameraID,"capturedAtUptime":outline.capturedAt,
                "timestamp":DiagnosticRecorder.value(outline.timestamp),"frameCalibration":DiagnosticRecorder.value(outline.frameCalibration),
                "selectedCorners":DiagnosticRecorder.value(outline.points),"viewQuarterTurns":outline.displayedTurns,
                "measurement":"User-selected top-surface corners on a frozen camera frame",
                "confirmedAt":ISO8601DateFormatter().string(from:Date()),"imageSHA256":digest]
            try JSONSerialization.data(withJSONObject:provenance,options:[.prettyPrinted,.sortedKeys])
                .write(to:evidence.appendingPathComponent("measurement.json"),options:.atomic)
            try profile.save(to:evidence.appendingPathComponent("wooden-board-perimeter.json"))
            try profile.save(to:destination)
        }
        catch {calibrationActionStatus="Could not save the board outline: "+error.localizedDescription;return false}
        woodenBoardPerimeter=WoodenBoardPerimeterStore(url:destination,required:true)
        boardOutline=nil;cameraSafetyLane.invalidate();invalidateAnalysis()
        calibrationActionStatus=setupCalibration.purpose == .continueGame
            ? "Board outline saved. After the camera checks hand clearance, Resume will verify the saved position."
            : "Board outline saved. Clear the board and keep your hands away while the camera captures the empty reference."
        return true
    }

    func resetCalibration(allowAutomatic: Bool = false, preservingRecording:Bool = false, suspendingRecorder:Bool = true) {
        recoverySpeech.resolved(.lighting,reason:"grid reset");lightingRecovery=LightingRecovery()
        lightingNeedsRecovery=false;lightingNeedsHelp=false;lightingAdjusted=false
        clearBoardCorrections("Manual corrections cleared because the grid was reset.")
        aspectStoneCount=0; aspectGridLineCount=0; nextAspectCheck=0; pendingStoneAxis=nil; aspectOverridden=false
        if suspendingRecorder {
            recorder.suspendVision("Grid changed. Recording waits for the accepted position to be verified.",preserveOrder:(allowAutomatic || preservingRecording) && recorder.game.boardSize==size)
        }
        if hasReference { disableSavedReference() }
        awaitingReferenceFrame = false; needsFreshReference = false; referenceStatus = ""
        referenceCameraID = nil; referenceCameraName = ""
        cancelGridDetection()
        automaticGridArmed = allowAutomatic && automaticGridEnabled
        manualCornerMode = !allowAutomatic
        nextAutomaticGridAttempt = 0
        resetRecoverySearch()
        gridStatus = automaticGridArmed ? "Waiting for a clear camera view…" : "Choose Detect grid, or click four corner intersections clockwise from top-left."
        invalidateAnalysis(); corners = []; calibration = nil
        alignmentNeedsRecovery=false; alignmentRecoveries=0; trackingAnchor=nil; automaticReferenceAllowed=setupCalibration?.purpose != .continueGame
        rectifiedImage = nil; rectifiedGeometry = nil
        reference = nil; referenceCalibration = nil; referenceImage = nil; automaticReference=false
        referenceBoundToSetup=false;referenceBindingGrid=nil;emptyBoardVerifier.reset();hasReference=false
        observation = nil; labels = [:]; stable = false; stability.reset(); message = ""
    }
    private func cancelGridDetection() {
        if detectingGrid {
            gridStatus = "Grid search canceled. Resume the camera or choose Find grid again to retry."
            // A canceled search has no result and must not consume the retry budget.
            if alignmentNeedsRecovery && recoverySearchAttempts > 0 { recoverySearchAttempts -= 1 }
        }
        gridGeneration += 1; detectingGrid = false
        // A check describes the geometry/search that produced it. Manual edits
        // and canceled searches must not retain that obsolete result.
        alignmentCheck = .idle
    }
    func boardSizeChanged() {
        if calibration?.size == size { return } // Imported sample already supplies matching geometry.
        resetCalibration(allowAutomatic: true)
        if image != nil && automaticGridEnabled { detectGrid(retryAutomatically:running && !frozen) }
    }
    func detectGrid(retryAutomatically: Bool = false, recovering: Bool = false,reportCheck:Bool=false) {
        guard let target = image, !detectingGrid else { return }
        if reportCheck, printedGridCheck == .required, running, cameraState == .live, !frozen,
           calibration != nil, !alignmentNeedsRecovery, !ai.active, tracksCameraMotion {
            // Ask the next real frame for the same check that qualifies the
            // broker. Do not re-fit or persist the recognition reference.
            printedGridCheckAfter = ProcessInfo.processInfo.systemUptime
            alignmentCheck = .checking
            return
        }
        alignmentCheck=reportCheck ? .checking:.idle
        recorder.suspendVision("Finding the grid. The recorded game is preserved.",preserveOrder:true)
        manualCornerMode = false
        if !recovering { resetRecoverySearch() }
        else { recoverySearchAttempts += 1 }
        // Invalidate analysis already in flight so an old alignment cannot overwrite this search.
        invalidateAnalysis(); stable = false; stability.reset(); emptyBoardVerifier.reset()
        if calibration != nil || !recoveryExpected.isEmpty {
            alignmentNeedsRecovery = true; observation = nil
            // Retain presentation during the search; the recovery label and
            // hidden recognition overlays distinguish it from a verified grid.
        }
        automaticGridArmed = false; gridGeneration += 1
        let token = gridGeneration, boardSize = size
        let previousRecoveries = alignmentRecoveries
        // An occupied setup saves a profile binding and grid seed, but no empty
        // pixels. Reacquire its grid on the new stream before making an anchor.
        let storedGrid=setupGrid.flatMap {
            $0.matches(cameraID:cameraID,width:target.width,height:target.height,size:size) ? $0.calibration:nil
        }
        let recoveryPrevious=calibration ?? storedGrid,expected=recoveryExpected
        let verifyRetainedGrid=calibration == nil && storedGrid != nil
        let previousLongAxis = rectifiedLongAxisRows, previousManualAspect = aspectOverridden
        let previousStoneCount = aspectStoneCount, hadCalibration = calibration != nil
        let allowReference = automaticReferenceAllowed
        detectingGrid = true
        gridStatus = recovering
            ? "Searching the whole view — attempt \(recoverySearchAttempts) of \(maximumRecoverySearches). Keep the camera steady; stones can stay in place."
            : "Finding the playable grid…"
        let diagnosticTicket=diagnosticFrame(target,source:"grid search input")
        let diagnosticOperation=diagnostics.begin("grid search",ticket:diagnosticTicket,details:diagnosticContext)
        gridQueue.async { [weak self] in
            let result:AutoGridDetector.Result?
            var diagnosticError:String?
            var recovery:AutoGridDetector.RecoveryResult?
            do {
                if recoveryPrevious != nil || !expected.isEmpty {
                    recovery=try AutoGridDetector.recover(image:target,size:boardSize,previous:recoveryPrevious,
                                                          expected:expected,checkPrintedPrecision:reportCheck || recovering || verifyRetainedGrid)
                    result=recovery?.result
                } else {result=try AutoGridDetector.detect(image:target,size:boardSize)}
            }
            catch {result=nil;diagnosticError=error.localizedDescription}
            DispatchQueue.main.async {
                guard let self else {return}
                var outcome="grid not found"
                defer {self.diagnostics.end(diagnosticOperation,outcome:outcome,details:["calibration":DiagnosticRecorder.value(result?.calibration),"quality":result?.quality ?? NSNull() as Any,"error":diagnosticError ?? NSNull() as Any,"stoneRecovery":recovery?.reason ?? "not requested","usedStoneLandmarks":recovery?.usedStones ?? false,"needsFullBoard":recovery?.needsFullBoard ?? false,"recorder":self.diagnosticRecorderState])}
                guard self.gridGeneration == token,self.size == boardSize else {outcome="discarded stale grid search";return}
                self.detectingGrid = false
                self.recoveryNeedsFullBoard=recovery?.needsFullBoard ?? (result==nil)
                self.recoveryDetail=recovery?.reason ?? "Keep the whole grid in view and hold the camera steady."
                guard let result else {
                    if reportCheck {self.alignmentCheck = .failed}
                    if recovering {
                        self.recoverySearchExhausted = self.recoverySearchAttempts >= self.maximumRecoverySearches
                        self.nextRecoverySearch = ProcessInfo.processInfo.systemUptime + (self.recoverySearchExhausted ? 30:2)
                        self.gridStatus = self.recoverySearchExhausted
                            ? "The board is not yet verifiable. Automatic checks continue every 30 seconds; you can retry sooner when the view is clear."
                            : "Full-view search \(self.recoverySearchAttempts) of \(self.maximumRecoverySearches) did not verify the grid. Waiting for a fresh view before retrying."
                        return
                    }
                    if retryAutomatically && self.running && !self.frozen {
                        self.automaticGridArmed = true
                        self.nextAutomaticGridAttempt = ProcessInfo.processInfo.systemUptime+2
                        self.gridStatus = "Looking for the grid automatically. Keep the full board in view."
                        return
                    }
                    self.gridStatus = "The full \(boardSize) × \(boardSize) grid was not found in this frame. Retry Detect grid, or choose Manual corners."
                    return
                }
                if let retained = recovery?.retainedLattice,!verifyRetainedGrid {
                    guard self.calibration == recoveryPrevious, self.recoveryExpected == expected else {
                        outcome = "discarded stale printed-grid check"
                        self.gridStatus = "The board context changed during the alignment check. Check alignment again."
                        if reportCheck { self.alignmentCheck = .failed }
                        return
                    }
                    // This correction preserves intersection identity, so update
                    // only live geometry. Resetting would transiently invalidate
                    // the reference camera identity used by laser qualification.
                    outcome = retained == .aligned ? "retained grid verified" : "retained grid refined"
                    self.image = target
                    self.rectifiedImage = nil
                    self.rectifiedGeometry = nil
                    self.lastVerifiedLiveFrameAt = nil
                    self.calibration = result.calibration
                    self.corners = result.calibration.corners
                    self.alignmentNeedsRecovery = false
                    self.resetRecoverySearch()
                    if recovering { self.alignmentRecoveries = previousRecoveries + 1 }
                    self.showGridOverlay = true
                    self.gridStatus = "Grid aligned to the printed lines and verified stones."
                    if reportCheck { self.alignmentCheck = self.printedGridCheck == .required ? .checking : .passed }
                    if self.hasReference { self.persistReference() }
                    self.setTrackingAnchor()
                    self.analyze()
                    return
                }
                outcome="grid acquired"
                let savedReference=self.reference, savedReferenceCalibration=self.referenceCalibration, savedReferenceImage=self.referenceImage
                let savedCameraID=self.referenceCameraID, savedCameraName=self.referenceCameraName
                let wasAutomatic=self.automaticReference,wasBoundToSetup=self.referenceBoundToSetup
                let savedReferenceBinding=self.referenceBindingGrid
                self.resetCalibration(preservingRecording:true)
                self.automaticReferenceAllowed=allowReference
                self.manualCornerMode = false
                self.image = target
                self.calibration = result.calibration; self.corners = result.calibration.corners
                if let savedReference,let savedReferenceCalibration,let savedReferenceImage,
                   savedReferenceCalibration.size==boardSize,savedReference.width==target.width,savedReference.height==target.height {
                    self.reference=savedReference;self.referenceCalibration=savedReferenceCalibration;self.referenceImage=savedReferenceImage
                    self.referenceCameraID=savedCameraID;self.referenceCameraName=savedCameraName
                    self.hasReference=true;self.automaticReference=wasAutomatic
                    self.referenceBoundToSetup=wasBoundToSetup;self.referenceBindingGrid=savedReferenceBinding
                    self.referenceStatus="Empty reference preserved through grid refinement."
                    self.persistReference()
                }
                self.showGridOverlay = true
                self.gridStatus = "Grid found automatically. Check the cyan lines against the printed grid."
                self.message = self.hasReference ? "Detecting stones with the preserved empty-board reference." : "Detecting stones from the grid and nearby wood. An empty reference is optional."
                if recovering {
                    self.alignmentRecoveries = previousRecoveries + 1
                    self.automaticReferenceAllowed = allowReference
                    self.gridStatus = recovery?.usedStones == true ? "Board recovered using the recorded stones and printed grid.":"Grid recovered automatically with a full-view search. Check the cyan lines against the printed grid."
                    self.message = self.hasReference ? "Grid recovered; the empty reference and pending moves are preserved." : "Detecting from the new view without an empty-board reference."
                }
                self.estimateBoardAspect(orient:false)
                if hadCalibration && (previousManualAspect || (!self.aspectConfident && previousStoneCount>0)) {
                    self.rectifiedLongAxisRows=previousLongAxis; self.aspectOverridden=previousManualAspect
                    self.aspectStoneCount=previousStoneCount; self.aspectConfident=true
                }
                self.orientBoardForPlayer()
                if reportCheck {self.alignmentCheck = self.printedGridCheck == .required ? .checking : .passed}
                self.setTrackingAnchor(); self.analyze()
            }
        }
    }
    func addCorner(_ point: ImagePoint) {
        guard image != nil, corners.count < 4 else { return }
        cancelGridDetection(); automaticGridArmed = false
        manualCornerMode = true
        gridStatus = "Selecting corners manually, clockwise from top-left in the camera image."
        corners.append(point)
        if corners.count == 4 {
            corners = orientation.canonicalCorners(corners)
            calibration = BoardCalibration(size: size, corners: corners)
            if calibration == nil { corners = []; message = "Those corners do not form a valid grid. Click TL, TR, BR, BL in order." }
            else { gridStatus = "Grid aligned. Check the overlay against the printed lines."; message = "Detecting stones from the grid and nearby wood. An empty reference is optional."; estimateBoardAspect(); setTrackingAnchor(); analyze() }
        }
    }
    func rotateView() {
        guard boardOutline == nil else {return}
        automaticViewOrientation=false
        setViewTurns(viewQuarterTurns+1)
        if calibration == nil && !corners.isEmpty {
            corners = []
            message = "View rotated. Select the corner intersections in the displayed image."
        }
    }
    func perspectiveViewChanged() {
        if persistViewSettings {
            settings.set(straightenBoard,forKey:"PhysicalGo.straightenBoard")
        }
        invalidateAnalysis(); rectifiedImage = nil; rectifiedGeometry = nil
        analyze()
    }
    func undoCorner() {
        recorder.suspendVision("Grid changed. Recording waits for alignment.")
        guard !corners.isEmpty else { return }
        disableSavedReference(); referenceStatus = ""; awaitingReferenceFrame = false
        cancelGridDetection(); automaticGridArmed = false
        manualCornerMode = true
        gridStatus = "Selecting corners manually, clockwise from top-left in the camera image."
        if calibration != nil { corners = orientation.displayedCorners(corners) }
        resetRecoverySearch()
        corners.removeLast(); calibration = nil; trackingAnchor=nil; alignmentNeedsRecovery=false; reference = nil; referenceCalibration = nil; referenceImage = nil; automaticReference=false; emptyBoardVerifier.reset()
        rectifiedImage = nil; rectifiedGeometry = nil
        hasReference = false;referenceBoundToSetup=false;referenceBindingGrid=nil
        observation = nil; labels = [:]; stable = false; stability.reset(); invalidateAnalysis()
    }
    private func setTrackingAnchor() {
        guard let image,let calibration,let frame=GrayFrame(image:image,includeColor:false) else { trackingAnchor=nil; return }
        trackingAnchor=AutoGridDetector.trackingAnchor(frame:frame,calibration:calibration)
    }
    func captureReference() {
        guard setupCalibration == nil, !setupSelectionUnreadable, !awaitingReferenceFrame, !alignmentNeedsRecovery, (!running || cameraState == .live), calibration != nil, let image, let gray = GrayFrame(image: image) else { return }
        recorder.suspendVision("Reference changed. Checking the accepted position before recording continues.")
        automaticReference=false; emptyBoardVerifier.reset()
        invalidateAnalysis(); reference = gray; referenceCalibration = calibration; referenceImage = image; hasReference = true
        setTrackingAnchor(); bindReferenceCamera(); persistReference()
        startupReferenceCaptured=true
        labels = [:]; stability.reset(); stable = false
        message = "Empty-board reference captured. Add stones without moving the camera or board."
        analyze()
    }
    func useWithoutReference() {
        recorder.suspendVision("Reference changed. Checking the accepted position before recording continues.")
        disableSavedReference(); referenceStatus = ""
        reference=nil; referenceImage=nil; referenceCalibration=nil; hasReference=false
        referenceBoundToSetup=false;referenceBindingGrid=nil
        automaticReference=false; automaticReferenceAllowed=false; emptyBoardVerifier.reset()
        invalidateAnalysis(); stability.reset(); stable=false
        message="Detecting without an empty-board reference."
        analyze()
    }
    func receiveCameraFrame(_ image:CGImage,capturedAt:Double,frameTimestamp:CameraFrameTimestamp?=nil,laserFrame capturedLaserFrame:PhysicalLaserFrameBroker.Frame?=nil) {
        if let setupCaptureFence,capturedAt<setupCaptureFence {return}
        frameCount += 1
        // Reject old buffers before image conversion, grid recovery or optional
        // capture storage. Analysis also rechecks freshness after its worker ends.
        let arrival=ProcessInfo.processInfo.systemUptime
        guard capturedAt.isFinite,arrival-capturedAt<=1.5 else {
            diagnostics.event("frame skipped",details:["reason":"Stale camera frame","captureUptime":capturedAt.isFinite ? capturedAt:NSNull() as Any,"arrivalUptime":arrival])
            return
        }
        // On-demand preview bypasses recognition, rectification, overlays and
        // analysis Freeze. It owns only the latest fresh delivered image.
        if showsRawCameraView {rawCameraPreview=RawCameraPreview(image:image,capturedAt:capturedAt)}
        if capturedAt-lastCounterPublication>=1 {lastCounterPublication=capturedAt;objectWillChange.send()}
        moveEvidenceCapture.offer(image,at:capturedAt,online:onlineBoard.enabled || (playMode == .local && recorder.state == .recording),context:diagnosticContext,
                                  reference:referenceImage,anchor:trackingAnchor,anchorRevision:diagnosticAnchorRevision)
        if frozen {
            if let ticket=diagnosticFrame(image,at:capturedAt,source:"camera") {
                diagnostics.event("frame skipped",ticket:ticket,details:["reason":"View is frozen"])
            }
        } else {
            let directFrame=capturedLaserFrame ?? (playMode == .ai ? cameraSafetyLane.submit(image,
                timestamp:frameTimestamp ?? .init(capturedAt:capturedAt,arrivedAt:arrival,source:"callback",presentationSeconds:nil)):nil)
            let laserFrame=playMode == .ai ? directFrame ?? ai.laser.frames.frame(capturedAt:capturedAt,timestamp:frameTimestamp,now:arrival,wall:PhysicalBridgeClock.now()):nil
            receive(image,capturedAt:capturedAt,frameTimestamp:frameTimestamp,laserFrame:laserFrame)
        }
    }
    func receive(_ newImage: CGImage,capturedAt:Double = ProcessInfo.processInfo.systemUptime,frameTimestamp:CameraFrameTimestamp?=nil,laserFrame:PhysicalLaserFrameBroker.Frame?=nil) {
        if let setupCaptureFence,capturedAt<setupCaptureFence {return}
        let diagnosticTicket=diagnosticFrame(newImage,at:capturedAt,source:running ? "camera" : "photo/test input")
        if let old = image ?? referenceImage, old.width != newImage.width || old.height != newImage.height {
            ai.laser.cameraStreamChanged()
            resetCalibration(allowAutomatic: true); message = "Image dimensions changed. Finding the grid again."
        }
        // Keep the displayed frame and its overlay paired while processing.
        if calibration == nil || detectingGrid {
            image = newImage; rectifiedImage = nil; rectifiedGeometry = nil
            if let diagnosticTicket {diagnostics.event("frame skipped",ticket:diagnosticTicket,details:["reason":detectingGrid ? "Grid search in progress":"Grid not yet established"])}
        }
        else { analyze(newImage,diagnosticTicket:diagnosticTicket,captureUptime:capturedAt,frameTimestamp:frameTimestamp,laserFrame:laserFrame) }
        if automaticGridArmed && calibration == nil && corners.isEmpty && !detectingGrid
            && ProcessInfo.processInfo.systemUptime >= nextAutomaticGridAttempt && (!running || frameCount >= 8) {
            detectGrid(retryAutomatically:running && !frozen)
        }
    }
    func analyze(_ supplied: CGImage? = nil,diagnosticTicket suppliedTicket:DiagnosticRecorder.Ticket?=nil,captureUptime:Double?=nil,frameTimestamp:CameraFrameTimestamp?=nil,laserFrame:PhysicalLaserFrameBroker.Frame?=nil) {
        if processingBusy,playMode == .ai,running,!frozen,cameraState == .live,
           let supplied,let captureUptime,let laserFrame {
            // Direct capture already submitted the latest safety input before
            // this UI callback. Full recognition keeps only its newest input.
            waitingLaserAnalysis.offer(.init(image:supplied,ticket:suppliedTicket,capturedAt:captureUptime,
                timestamp:frameTimestamp,laserFrame:laserFrame,
                traceOfferedAt:CameraStageTiming.enabled ? ProcessInfo.processInfo.systemUptime:nil),capturedAt:captureUptime,revision:revision)
            if CameraStageTiming.enabled {
                PhysicalLatencyTrace.shared?.record("camera_latest_slot_offer",fields:[
                    "frameID":String(laserFrame.frameID),"streamEpoch":laserFrame.streamEpoch.uuidString,
                    "pendingSafety":"direct-capture"],metrics:["captureUptime":captureUptime])
            }
            return
        }
        guard !(awaitingReferenceFrame && supplied == nil), !(running && cameraState != .live), !detectingGrid, !processingBusy, let target = supplied ?? image, let calibration else {
            let reason=processingBusy ? "Analysis busy" : detectingGrid ? "Grid search in progress" : "Camera or grid not ready"
            if supplied != nil {onlineBoard.recordCameraWait(reason)}
            if let captureUptime {moveEvidenceCapture.annotate(["captureUptime":captureUptime,"outcome":reason])}
            if let suppliedTicket {diagnostics.event("frame skipped",ticket:suppliedTicket,details:["reason":reason])}
            return
        }
        let diagnosticTicket=suppliedTicket ?? diagnosticFrame(target,source:"analysis/redraw input")
        let diagnosticOperation=diagnostics.begin("analysis",ticket:diagnosticTicket,details:diagnosticContext)
        processingBusy = true
        if playMode == .ai,let laserFrame {ai.laser.frames.prepare(target,frame:laserFrame)}
        let token = revision, threshold = threshold
        let reference = reference, referenceCalibration = referenceCalibration
        let straighten=straightenBoard,longAxisRows=rectifiedLongAxisRows
        let checkStoneAspect = !aspectOverridden && ProcessInfo.processInfo.systemUptime>=nextAspectCheck
        if checkStoneAspect { nextAspectCheck=ProcessInfo.processInfo.systemUptime+2 }
        let previousStoneCount=aspectStoneCount, pendingAxis=pendingStoneAxis
        let trackingAnchor=trackingAnchor,alignmentExpected=recoveryExpected
        let checkAlignment = tracksCameraMotion && (supplied != nil || alignmentNeedsRecovery)
        let newObservation = supplied != nil || observation == nil
        let trackingState=establishedStones,trackingExpected=stoneTrackingExpected,trackingContext=stoneTrackingContext
        let lightingContext=self.lightingContext
        let trackingManualPoints=Set(boardCorrections.values.keys)
        let trackingFresh=supplied != nil && running && cameraState == .live && !frozen &&
            stoneCalibrationSession == nil && !boardCorrections.isEditing && !lightingNeedsRecovery
        let trackingTime=captureUptime ?? ProcessInfo.processInfo.systemUptime
        let bindingGrid=setupGrid?.calibration ?? referenceBindingGrid ?? referenceCalibration ?? calibration
        let perimeter=woodenBoardPerimeter.snapshot(cameraID:cameraID,referenceCalibration:bindingGrid,
            width:target.width,height:target.height,setupGeneration:setupCalibration?.id)
        // Snapshot all mutable authority on the main owner. Later changes to
        // these flags/reference/revision/session synchronously revoke the epoch.
        let safetyBroker=ai.laser.frames
        let liveSafetyInput=playMode == .ai && supplied != nil && captureUptime != nil &&
            running && cameraState == .live && !frozen &&
            (setupCalibration == nil && !setupSelectionUnreadable || setupGrid != nil)
        let cameraID=self.cameraID
        let context=SetupCalibration.cameraContext(cameraID:cameraID,calibration:bindingGrid,setup:setupCalibration)
        let recovering=alignmentNeedsRecovery
        let safetyTicket:PhysicalLaserFrameBroker.WorkerTicket? = liveSafetyInput
            ? ai.laser.workerPublicationTicket(frame:laserFrame,cameraID:cameraID,context:context,
                reference:setupGrid?.calibration ?? referenceBindingGrid ?? referenceCalibration,
                alignmentNeedsRecovery:recovering):nil
        let incidentMailbox=liveSafetyInput ? incidentRecording?.mailbox:nil
        let printedGridCheck = self.printedGridCheck
        let analysisInput=CameraAnalysisPipeline.Input(
            target:target,
            calibration:calibration,
            threshold:threshold,
            reference:reference,
            referenceCalibration:referenceCalibration,
            straighten:straighten,
            longAxisRows:longAxisRows,
            checkStoneAspect:checkStoneAspect,
            previousStoneCount:previousStoneCount,
            pendingAxis:pendingAxis,
            trackingAnchor:trackingAnchor,
            alignmentExpected:alignmentExpected,
            checkAlignment:checkAlignment,
            trackingState:trackingState,
            trackingExpected:trackingExpected,
            trackingContext:trackingContext,
            trackingManualPoints:trackingManualPoints,
            trackingFresh:trackingFresh,
            trackingTime:trackingTime,checkHands:(setupCalibration != nil || sameSetupReferenceRefreshAt != nil || self.playMode == .ai ||
                self.playMode == .local && self.recorder.clock.enabled) && supplied != nil,
            printedGridCheck:printedGridCheck,
            handTracking:handOutlineTracking,handTimestampSource:frameTimestamp?.source ?? "callback",
            emptyLighting:emptyLighting,lightingContext:lightingContext,
            perimeter:perimeter,adaptiveDeparture:playMode == .ai && ai.active,originalCaptureUptime:captureUptime,
            traceFields:CameraStageTiming.enabled ? laserFrame.map { ["frameID":String($0.frameID),"streamEpoch":$0.streamEpoch.uuidString] } ?? [:]:[:])
        let safetyScope=laserFrame.map {"\(token)/\($0.streamEpoch)"}
        let shadow = liveSafetyInput ? recognitionShadow : nil
        let shadowBefore = shadow.flatMap { _ in shadowState(analysisInput) }
        let shadowKey = shadowBefore.flatMap { _ in laserFrame.map {
            Shadow.Key(epoch:$0.streamEpoch,id:$0.frameID,capture:$0.capturedAtUptime)
        } }
        let placement:Shadow.Placement.Context? = {
            guard let ticket=safetyTicket, let game=ai.snapshot,let point=ai.pendingPoint,
                  playMode == .ai, ai.phase == .placing, trackingFresh,checkAlignment,
                  !recovering,!movementRecoveryPending,trackingManualPoints.isEmpty,
                  perimeter.failure==nil,perimeter.boundary != nil,let reference,
                  let position=game.verifiedPosition, position.cameraContext==context else {return nil}
            let expected=position.cells.map {Occupancy(rawValue:$0) ?? .uncertain}
            if let scope=ticket.placementScope {
                let t=scope.target
                guard t.session==game.id,t.moveNumber==game.moves.count,t.size==19,
                      t.row*19+t.col==point else {return nil}
            } else if !ticket.darkStandby {return nil}
            return .init(game:game.id,move:game.moves.count,point:point,setup:trackingContext,
                revision:token,reference:reference.patchIdentity,expected:expected,
                sequence:ticket.placementScope?.sequence)
        }()
        let demandOwner=placementRecognition
        let demandContext:PlacementRecognition.Context? = {
            guard let game=ai.snapshot,!game.ended,let verified=game.verifiedPosition,
                  verified.cameraContext==context,let reference,liveSafetyInput,trackingFresh,checkAlignment,
                  !recovering,!movementRecoveryPending,trackingManualPoints.isEmpty,
                  perimeter.failure==nil,perimeter.boundary != nil,!boardCorrections.isEditing,
                  !ai.laser.holdingInterrupted,!ai.laser.recoveringCamera else {return nil}
            return .init(game:game.id,setup:trackingContext,revision:token,reference:reference.patchIdentity,
                         cells:verified.cells.map {Occupancy(rawValue:$0) ?? .uncertain})
        }()
        if let safetyTicket {
            var configuration = CameraSafetyLane.Configuration(input:analysisInput,revision:token,ticket:safetyTicket,
                supplementalSequence:ai.phase == .placing ? safetyTicket.stationaryCueSequence:nil)
            if configuration.supplementalSequence != nil {
                // Absence of a qualified geometry anchor is an explicit refusal.
                configuration.input.inspection = .init(scene:nil)
                if let placement,let nomination=safetyTicket.placementProof,placement.sequence != nil {
                    // Only the direct lane for this verified cue. Full recognition
                    // keeps its original grid policy. Missing scenes still veto.
                    configuration.input.printedGridCheck = analysisInput.printedGridCheck.forStationaryProof
                    let epoch=safetyTicket.frame.streamEpoch
                    let owner=placementReference
                    configuration.latestScene = {owner.scene(for:placement,epoch:epoch)}
                    if owner.scene(for:placement,epoch:epoch)==nil {
                        configuration.nomination=owner.nominate(nomination,context:placement,epoch:epoch)
                    }
                    let guidance=ai.laser,clock=ai.handClock,held=safetyTicket.placementScope
                    configuration.admitClear = { frame,evidence,current,accepted in
                        guard let held else {return}
                        guidance.admitSceneClear(frame:frame,scope:held,proposal:evidence.darkProposal,current:current) {
                            clock.observe(evidence,frame:frame,context:held.context,recovering:false)
                            accepted()
                        }
                    }
                }
            }
            if let shadow, let state = shadowBefore {
                let valid = perimeter.failure == nil && perimeter.boundary != nil && !recovering
                let owner=placementReference
                configuration.comparison = { frame, image, safety in
                    shadow.direct(.init(epoch:frame.streamEpoch,id:frame.frameID,capture:frame.capturedAtUptime),
                        state:state,image:image,safety:safety,
                        validInput:valid && frame.timestampSource == "cameraPresentation",origin:(owner,frame))
                }
            }
            if let placement {
                let compare=configuration.comparison,owner=placementReference
                let proof=safetyTicket.placementProof
                configuration.comparison = { frame,image,safety in
                    compare?(frame,image,safety)
                    owner.direct(frame,context:placement,proof:proof,image:image,safety:safety)
                }
            } else {placementReference.invalidate()}
            if let demandContext {
                let compare=configuration.comparison
                configuration.comparison = { frame,image,safety in
                    demandOwner.observe(frame,context:demandContext,image:image,safety:safety)
                    compare?(frame,image,safety)
                }
            } else {demandOwner.invalidate()}
            cameraSafetyLane.install(configuration)
        } else {demandOwner.invalidate()}
        let safetyGuidance=ai.laser,handClock=ai.handClock
        let dispatchShadow = {
            if let shadowKey,let shadowBefore {
                shadow?.dispatch(shadowKey,state:shadowBefore,at:ProcessInfo.processInfo.systemUptime)
            }
        }
        let demand:CameraAnalysisPipeline.RecognitionDemand?
        if let demandContext,let safetyTicket {
            demand = .init(unchanged:{
                guard safetyBroker.workerTicketIsCurrent(safetyTicket) else {return false}
                return demandOwner.quiet(safetyTicket,context:demandContext,point:placement?.point,
                    now:ProcessInfo.processInfo.systemUptime,wall:PhysicalBridgeClock.now())
            },omitted:{ [weak self] in
                guard let self else {return}
                self.diagnostics.end(diagnosticOperation,outcome:"unchanged verified placement")
                self.processingBusy=false
                self.drainWaitingLaserAnalysis()
            },dispatched:dispatchShadow)
        } else {demand=nil;dispatchShadow()}
        cameraAnalysis.submit(analysisInput,demand:demand,safetyScope:safetyScope,safetyCurrent:{
                safetyTicket.map{safetyBroker.workerTicketIsCurrent($0)} ?? false
            },workerSafety:{ evidence in
                // Full analysis may still finish recognition and incident
                // capture after its authority for live guidance has expired.
                if let safetyTicket, CameraAnalysisPipeline.freshForSafety(analysisInput),
                   safetyBroker.workerTicketIsCurrent(safetyTicket) {
                    safetyGuidance.receiveSafety(frame:safetyTicket.frame,evidence:evidence,
                        context:safetyTicket.context,alignmentNeedsRecovery:safetyTicket.alignmentNeedsRecovery)
                    handClock.observe(evidence,frame:safetyTicket.frame,context:safetyTicket.context,
                        recovering:safetyTicket.alignmentNeedsRecovery)
                    safetyBroker.offerWorker(target,ticket:safetyTicket,evidence:evidence,
                        inputCalibration:calibration,caller:"analyze.workerSafety")
                }
                if let laserFrame,let incidentMailbox {
                    incidentMailbox.offer(.init(image:target,frame:laserFrame,cameraID:cameraID,cameraContext:context,
                        evidence:evidence,alignmentNeedsRecovery:recovering))
                }
            }) { [weak self] analysis in
            let frame=analysis.frame
            let exposureFailure=analysis.exposureFailure
            let alignmentReport=analysis.alignmentReport
            let aligned=analysis.aligned
            let trackedObservation=analysis.trackedObservation
            let trackingResult=analysis.trackingResult
            let stoneAspect=analysis.stoneAspect
            let applyAspect=analysis.applyAspect
            let geometry=analysis.geometry
            let corrected=analysis.corrected
            guard let self else { return }
            var result=analysis.result
            self.processingBusy = false
            defer {self.drainWaitingLaserAnalysis()}
            if let data=try? JSONSerialization.data(withJSONObject:alignmentReport,options:[.prettyPrinted,.sortedKeys]),
               let report=String(data:data,encoding:.utf8) {self.latestAlignmentReport=report}
            if let placement,let ticket=safetyTicket, self.revision==token,
               self.ai.snapshot?.id==placement.game,self.ai.pendingPoint==placement.point,
               self.ai.phase == .placing,self.stoneTrackingContext==trackingContext,
               self.stoneTrackingExpected==trackingExpected,self.ai.laser.frames.streamEpoch==ticket.frame.streamEpoch,
               placement.sequence.map({$0==self.ai.laser.sequence}) ?? self.ai.laser.shadowHolding {
                self.placementReference.full(ticket.frame,context:placement,raw:analysis.rawResult,
                    aligned:aligned != nil && !exposureFailure && !analysis.safetyMovementDetected,
                    hand:analysis.handObstructed)
            }
            var shadowPress = false
            defer {
                if let shadow, let key = shadowKey, let before = shadowBefore {
                    let after = self.shadowState(analysisInput)
                    let current = after != nil && self.revision == token && self.playMode == .ai
                    let timing = self.ai.timing
                    shadow.full(key,state:after ?? before,result:.init(raw:analysis.rawResult,
                        hand:analysis.handObstructed,alignmentOK:current && analysis.aligned != nil &&
                            !analysis.exposureFailure && !analysis.safetyMovementDetected,
                        delivered:current && self.ai.shadowConfirmed(key.capture),press:shadowPress,
                        black:timing.blackSeconds,white:timing.whiteSeconds),at:ProcessInfo.processInfo.systemUptime)
                }
            }
            var diagnosticOutcome="analyzed without recording",recorderTime:Double?
            self.diagnosticDecisionTicket=diagnosticTicket
            defer {
                if let captureUptime,self.moveEvidenceCapture.enabled {
                    self.moveEvidenceCapture.annotate(["captureUptime":captureUptime,"outcome":diagnosticOutcome,
                        "handPose":DiagnosticRecorder.value(analysis.handPose),"handOutline":DiagnosticRecorder.value(analysis.handOutline),"frameTimestamp":DiagnosticRecorder.value(frameTimestamp),
                        "alignment":alignmentReport,"calibration":DiagnosticRecorder.value(aligned),
                        "readings":DiagnosticRecorder.value(result?.readings),
                        "footprints":DiagnosticRecorder.value(result?.footprints),
                        "placementFits":DiagnosticRecorder.value(result?.placementFits),
                        "lightingBlocked":result?.lightingBlocked ?? false,
                        "lightingAdjusted":result?.lightingAdjusted ?? false,"lightingField":DiagnosticRecorder.value(result?.lightingField),
                        "stoneTracking":DiagnosticRecorder.value(trackingResult.report),
                        "physicalStoneTracks":DiagnosticRecorder.value(trackingResult.tracks.values.sorted{$0.point<$1.point})])
                }
                self.diagnostics.end(diagnosticOperation,outcome:diagnosticOutcome,details:[
                    "handPose":DiagnosticRecorder.value(analysis.handPose),"handOutline":DiagnosticRecorder.value(analysis.handOutline),
                    "alignment":alignmentReport,
                    "calibration":DiagnosticRecorder.value(aligned),"readings":DiagnosticRecorder.value(result?.readings),
                    "footprints":DiagnosticRecorder.value(result?.footprints),"placementFits":DiagnosticRecorder.value(result?.placementFits),"notice":result?.notice ?? NSNull() as Any,
                    "lightingBlocked":result?.lightingBlocked ?? false,"lightingAdjusted":result?.lightingAdjusted ?? false,
                    "lightingRecovery":self.lightingNeedsRecovery,"exposureFailure":exposureFailure,
                    "lightingField":DiagnosticRecorder.value(result?.lightingField),
                    "stoneTracking":DiagnosticRecorder.value(trackingResult.report),
                    "knownEmptyLighting":DiagnosticRecorder.value(analysis.emptyLighting.report),
                    "occupiedReference":DiagnosticRecorder.value(self.occupiedReference.report),
                    "unadaptedReadings":DiagnosticRecorder.value(analysis.rawResult?.readings),
                    "physicalStoneTracks":DiagnosticRecorder.value(trackingResult.tracks.values.sorted{$0.point<$1.point}),
                    "frameDecoded":frame != nil,"checkAlignment":checkAlignment,"recorderUptime":recorderTime ?? NSNull() as Any,
                    "recorder":self.diagnosticRecorderState])
                self.diagnosticDecisionTicket=nil
            }
            guard self.revision == token else { diagnosticOutcome="discarded stale analysis";self.analyze();return }
            // Session/permission changes can revoke without changing the model
            // revision. A delayed main callback must not restore cameraAt/clearAt
            // or advance game evidence using that obsolete authority.
            if let laserFrame,laserFrame.streamEpoch != self.ai.laser.frames.streamEpoch {
                diagnosticOutcome="discarded revoked camera analysis";return
            }
            self.handOutlineTracking=analysis.handTracking
            let alignmentTime=captureUptime ?? ProcessInfo.processInfo.systemUptime
            let freshView=supplied != nil && self.running && self.cameraState == .live && !self.frozen
            if freshView,let captureUptime,ProcessInfo.processInfo.systemUptime-captureUptime>1.5 {
                diagnosticOutcome="stale analysis frame discarded";return
            }
            if freshView, printedGridCheck == .required, self.printedGridCheck == .required,
               let captureUptime,
               self.printedGridCheckAfter.map({ captureUptime > $0 }) ?? true {
                let status: AlignmentCheck
                if self.alignmentNeedsRecovery || !analysis.printedGridChecked { status = .checking }
                else {
                    status = analysis.printedGridReady ? .passed : .failed
                    self.printedGridCheckAfter = nil
                }
                if self.alignmentCheck != status { self.alignmentCheck = status }
            }
            // A completed movement hazard must request recovery even though
            // its safety verdict correctly prevents game-dark admission below.
            if self.playMode == .ai,self.tracksCameraMotion,!self.movementRecoveryPending,
               self.stoneTrackingContext==trackingContext,self.stoneTrackingExpected==trackingExpected,
               analysis.safetyMovementDetected || trackingResult.report.possibleBoardShift {
                diagnosticOutcome="established stones suggest board movement"
                self.movementRecoveryPending=true;self.alignmentNeedsRecovery=true
                self.image=target;self.rectifiedImage=corrected;self.rectifiedGeometry=geometry
                return
            }
            // Recognition gates must not freeze the camera preview. The worker
            // rectifies current pixels using the retained grid even when a hand
            // or a marginal alignment prevents accepting a board observation.
            if self.playMode == .ai,!safetyGuidance.usesAutomaticControl {self.ai.laser.noteFrame(laserFrame)}
            self.image=target
            self.rectifiedGeometry=corrected == nil ? nil : geometry
            self.rectifiedImage=corrected
            defer {
                self.boardViewFeedback.observe(clear:aligned != nil && analysis.handObstructed != true && result?.lightingBlocked == false && !self.alignmentNeedsRecovery,
                    fresh:freshView,now:alignmentTime,enabled:self.recoverySpeechEnabled && self.recorder.clock.audible,
                    clocksEnabled:self.playMode == .local && self.recorder.clock.enabled,
                    clockRunning:self.recorder.clock.running,settings:self.recorder.clock.sounds)
            }
            if self.playMode == .ai {
                // Publish the detector's original readings and grid for this
                // exposure, before game-state tracking or manual corrections.
                if let safetyTicket, freshView, !self.alignmentNeedsRecovery, !self.lightingNeedsRecovery,
                   safetyGuidance.belongsToCurrentTarget(safetyTicket.frame.capturedAtUptime) {
                    safetyBroker.offerBoard(analysisInput,ticket:safetyTicket,analysis:analysis)
                }
                // Geometry is canonical camera-grid order; display rotation is unrelated.
                let valid=freshView && aligned != nil && !exposureFailure && !self.alignmentNeedsRecovery && result?.lightingBlocked == false
                if safetyTicket == nil,freshView,let captureUptime {
                    handClock.observe(!exposureFailure && !recovering ? analysis.handObstructed:nil,
                        at:captureUptime,now:ProcessInfo.processInfo.systemUptime,epoch:safetyBroker.streamEpoch,
                        context:context,estimate:analysis.handOutline?.estimate)
                }
                // The worker already published this immutable frame. Main applies
                // game/UI state only; it cannot revive a revoked or duplicate result.
                if safetyTicket == nil || !safetyGuidance.usesAutomaticControl {
                    if safetyGuidance.usesAutomaticControl,let laserFrame {
                        self.ai.laser.observeCameraFrame(laserFrame,hand:analysis.handObstructed,valid:valid,
                            now:ProcessInfo.processInfo.systemUptime,context:context)
                    } else {
                        self.ai.laser.observeCamera(hand:analysis.handObstructed,valid:valid,
                            capturedAt:alignmentTime,now:ProcessInfo.processInfo.systemUptime,context:context)
                    }
                }
            }
            // Manual dark proof requires this exact frame's clear verdict.
            // Query only after observeCamera has applied it, not while clearAt
            // still describes the previous image. Either call can revoke scope.
            let setupCameraOnly=self.setupPlayBlocker != nil && self.ai.laser.setupResetIsIdle
            let darkForGame=setupCameraOnly || self.playMode != .ai || self.ai.laser.acceptsObservation(
                capturedAt:alignmentTime,now:ProcessInfo.processInfo.systemUptime)
            let needsDiagnostic=self.alignmentNeedsRecovery || aligned==nil || exposureFailure || result?.lightingBlocked != false
            let diagnosticOnly = !darkForGame && needsDiagnostic && analysis.handObstructed != true &&
                self.ai.laser.acceptsObservation(capturedAt:alignmentTime,now:ProcessInfo.processInfo.systemUptime,
                    allowCurrentInvalidFrame:true)
            let darkForEvidence=darkForGame || diagnosticOnly
            // Do not consume that frame after its epoch is revoked.
            if let laserFrame,laserFrame.streamEpoch != self.ai.laser.frames.streamEpoch {
                diagnosticOutcome="camera authority changed while applying safety";return
            }
            if darkForGame {
                if self.stoneTrackingContext==trackingContext && self.stoneTrackingExpected==trackingExpected {
                    self.emptyLighting=analysis.emptyLighting
                } else {self.emptyLighting.reset()}
            }
            let handEstimate:ClockPressEstimate?
            if freshView,self.playMode == .local,self.recorder.state == .recording,
               self.diagnosticSettings.enabled,self.diagnosticSettings.unusualMoves {
                self.moveEvidenceCapture.observeHandClearance(obstructed:analysis.handObstructed,
                    poseObstructed:analysis.handPose?.obstructed(size:self.size,boundary:perimeter.boundary),at:alignmentTime,
                    context:["game":self.recorder.autosaveURL?.lastPathComponent ?? "local",
                        "moveCount":self.recorder.moveCount,"viewQuarterTurns":self.viewQuarterTurns,
                        "handPose":DiagnosticRecorder.value(analysis.handPose),
                        "handOutline":DiagnosticRecorder.value(analysis.handOutline),
                        "appVersion":Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") ?? "development",
                        "appBuild":Bundle.main.object(forInfoDictionaryKey:"CFBundleVersion") ?? "development",
                        "sourceHash":Bundle.main.object(forInfoDictionaryKey:"PhysicalGoSourceHash") ?? "development"])
            }
            if freshView,self.playMode == .local {
                let valid = !exposureFailure && (aligned != nil || analysis.handObstructed == true && !self.alignmentNeedsRecovery)
                handEstimate=self.recorder.observeHandMotion(valid && analysis.handOutline != nil ? analysis.handPose:nil,
                    at:alignmentTime,source:frameTimestamp?.source ?? "callback",visual:valid ? analysis.handOutline:nil)
            } else {handEstimate=nil}
            if freshView,self.setupCalibration != nil {
                self.lastSetupHandClearAt=aligned != nil && analysis.handObstructed == false
                    && !exposureFailure && result?.lightingBlocked == false ? alignmentTime:nil
            }
            if freshView,analysis.handObstructed == false {self.recorder.noteHandClear()}
            if freshView {
                if let failure=perimeter.failure {
                    self.aiCameraNotice=failure+". Laser paused until the board boundary is verified."
                } else if analysis.handOutline?.clearanceDelayed == true {
                    self.aiCameraNotice="Hand clearance is taking longer than expected. If the board is clear, use Camera & setup → Restart camera."
                } else {
                    self.aiCameraNotice=analysis.handObstructed == true ? "Hand in view. Waiting for a clear board to confirm placement.":nil
                }
                if self.playMode == .ai,let evidence=analysis.handTracking.stallEvidence {
                    self.ai.noteHandClearanceStall(evidence,calibration:aligned ?? calibration)
                }
            }
            if freshView,analysis.handObstructed == true {
                self.ai.interruptObservation(reason:"camera_hand_obstruction")
                self.recorder.noteHandObstruction(now:ProcessInfo.processInfo.systemUptime,capturedAt:captureUptime)
                self.observation=nil;self.trackedBoardObservation=nil
                self.lastVerifiedLiveFrameAt=nil;self.stable=false;self.stability.reset();self.emptyBoardVerifier.reset()
                diagnosticOutcome="hand over board; waiting for clear frame"
                return
            }
            if !darkForEvidence {
                // Keep hand detection/live preview, but never adopt lighting,
                // stone tracking, reference, aspect or grid evidence from lit frames.
                // A raw candidate may only request OFF; consume still requires dark proof.
                if var raw=analysis.rawResult {
                    raw.capturedAt=alignmentTime;raw.handObstructed=analysis.handObstructed
                    self.ai.observeForInhibition(raw,now:ProcessInfo.processInfo.systemUptime)
                }
                // A buffered result can clear ordinary board witnesses without
                // erasing a typed expiry before its dark receipt arrives.
                let waiting=self.ai.laser.awaitingTimedDark && freshView && !needsDiagnostic && !self.lightingNeedsRecovery &&
                    analysis.handObstructed==false && !self.movementRecoveryPending &&
                    !self.boardCorrections.isEditing && self.boardCorrections.values.isEmpty
                self.ai.interruptObservation(reason:"camera_waiting_for_dark_evidence",preserveGuidance:waiting)
                if waiting,self.playMode == .ai,let aligned,let laserFrame,let captureUptime,
                   captureUptime==alignmentTime,laserFrame.capturedAtUptime==alignmentTime,
                   var raw=analysis.rawResult {
                    raw.capturedAt=alignmentTime;raw.handObstructed=analysis.handObstructed
                    self.ai.checkTimedVacancy(raw,frame:laserFrame,image:target,grid:aligned)
                }
                self.observation=nil;self.trackedBoardObservation=nil
                self.lastVerifiedLiveFrameAt=nil;self.stable=false;self.stability.reset();self.emptyBoardVerifier.reset()
                diagnosticOutcome="laser guidance; waiting for confirmed dark camera evidence"
                return
            }
            if self.movementRecoveryPending,self.playMode == .ai,freshView {
                // Search only after this new frame passes the existing dark
                // evidence barrier; the interrupting lit pixels never calibrate.
                self.movementRecoveryPending=false;self.detectGrid(recovering:true);return
            }
            if freshView,aligned==nil,BoardAlignmentGate.likelyObstruction(alignmentReport) {
                self.recoveryLikelyObstruction=true
            }
            if aligned==nil && !exposureFailure {
                self.ai.interruptObservation(reason:"camera_alignment_rejected")
                let allowGrace=supplied != nil && self.running && self.cameraState == .live && !self.frozen &&
                    self.playMode == .local && self.recorder.state == .recording && self.recorder.synchronized && !self.alignmentNeedsRecovery
                let hold=self.boardAlignmentGate.shouldHold(report:alignmentReport,now:alignmentTime,allowGrace:allowGrace)
                self.recorder.logAlignmentCheck(alignmentReport,decision:hold ? "hold":"retry without stopping clock",now:alignmentTime)
                if !hold {
                    diagnosticOutcome="marginal alignment; awaiting another fresh check"
                    self.onlineBoard.recordCameraWait("Grid alignment being rechecked",details:alignmentReport)
                    // Retain recorder evidence, but don't put old recognition
                    // overlays on the new pixels. This frame adds no move evidence.
                    self.observation=nil;self.trackedBoardObservation=nil
                    return
                }
            } else if supplied != nil || exposureFailure {
                // Redrawing an old frame is not a fresh successful check.
                if self.boardAlignmentGate.failures>0 {
                    self.recorder.logAlignmentCheck(alignmentReport,decision:exposureFailure ? "exposure blocked":"alignment recovered",now:alignmentTime)
                }
                self.boardAlignmentGate.reset()
            }
            let trackingCurrent=self.stoneTrackingContext==trackingContext && self.stoneTrackingExpected==trackingExpected
            if trackingCurrent,!diagnosticOnly {
                self.establishedStones=trackingResult
                if trackingResult.report.scanned || trackingResult.report.possibleBoardShift || !trackingFresh {
                    self.stoneTrackingReport=trackingResult.report
                }
            }
            if let raw=result {
                result=self.applyLightingRecovery(raw,fresh:supplied != nil && self.running && self.cameraState == .live && !self.frozen,
                    now:captureUptime ?? ProcessInfo.processInfo.systemUptime)
            }
            self.observation = result
            self.trackedBoardObservation=trackingCurrent && result?.lightingBlocked == false ? trackedObservation:result
            if checkStoneAspect,!diagnosticOnly {
                self.pendingStoneAxis=stoneAspect?.longAxisRows
                if applyAspect,let stoneAspect {
                    self.rectifiedLongAxisRows=stoneAspect.longAxisRows; self.aspectConfident=true
                    self.aspectStoneCount=stoneAspect.measurements.count
                    self.orientBoardForPlayer()
                }
            }
            if exposureFailure,let result {
                diagnosticOutcome="unreadable exposure"
                self.lastVerifiedLiveFrameAt=nil;self.stable=false;self.stability.reset();self.emptyBoardVerifier.reset()
                if supplied != nil && self.running && self.cameraState == .live && !self.frozen {
                    self.deliverLiveObservation(result,now:ProcessInfo.processInfo.systemUptime)
                }
                return
            }
            guard let aligned else {
                diagnosticOutcome="grid alignment rejected"
                if let safetyTicket {
                    safetyBroker.recordQualificationLoss(target,ticket:safetyTicket,
                        evidence:.init(aligned:aligned,handObstructed:analysis.handObstructed,
                            exposureFailure:exposureFailure,lightingBlocked:analysis.result?.lightingBlocked,
                            alignmentOutcome:alignmentReport["outcome"] as? String,
                            alignmentRejection:alignmentReport["rejectionReason"] as? String),
                        inputCalibration:calibration,caller:"analyze.gridAlignmentRejected",possibleBoardShift:false)
                }
                self.onlineBoard.recordCameraWait("Grid alignment rejected",details:alignmentReport)
                self.lastVerifiedLiveFrameAt=nil
                self.recorder.suspendVision("Grid alignment lost. The recorded game is preserved.",preserveObservations:true)
                self.alignmentNeedsRecovery=true; self.stable=false; self.stability.reset(); self.emptyBoardVerifier.reset()
                if supplied != nil && self.running && self.cameraState == .live && !self.frozen {
                    self.recoveryChecks += 1
                    if self.recoveryChecks >= 3
                        && self.recoveryPrompt.maySearch(now:ProcessInfo.processInfo.systemUptime)
                        && ProcessInfo.processInfo.systemUptime >= self.nextRecoverySearch {
                        if self.recoverySearchExhausted {self.recoverySearchAttempts=0;self.recoverySearchExhausted=false}
                        self.detectGrid(recovering:true)
                    } else if self.recoverySearchAttempts == 0 {
                        self.gridStatus = self.recoveryLikelyObstruction
                            ? "Some stones still match. Waiting for the obstruction to clear; keep the camera and board in place."
                            : "Waiting for a clear, steady view before reassessing alignment."
                    }
                } else if self.recoverySearchAttempts == 0 {
                    self.gridStatus = "Alignment paused. Resume the camera for automatic recovery, or choose Find grid again for this frame."
                }
                return
            }
            let recovered=self.alignmentNeedsRecovery || aligned != calibration
            self.alignmentNeedsRecovery=false
            if supplied != nil && self.awaitingReferenceFrame {
                self.awaitingReferenceFrame = false
                if self.hasReference { self.referenceStatus = "Saved reference reused; alignment checked against the fresh frame." }
                self.gridStatus = "Grid alignment verified against the fresh frame."
            }
            self.resetRecoverySearch()
            if recovered {
                // Tracking has already verified the grid and retained intersection identity.
                // Small valid corrections must not restart move confirmation every frame.
                // Actual alignment loss and full-grid searches suspend the recorder separately.
                self.calibration=aligned; self.corners=aligned.corners
                self.alignmentRecoveries += 1; self.stability.reset(); self.stable=false; self.emptyBoardVerifier.reset()
                self.gridStatus=self.hasReference ? "Grid realigned automatically. The empty-board reference is preserved." : "Grid realigned automatically. Detecting without a reference."
                // Labels belong to the frozen frame's board coordinates, which do not change.
            }
            if diagnosticOnly {
                diagnosticOutcome="dark diagnostic frame; awaiting fresh qualified game evidence";return
            }
            if self.setupCalibration != nil,self.setupGrid == nil,freshView,let result,!result.lightingBlocked {
                _ = self.bindSetupGrid(aligned,image:target)
            }
            let refreshAt=self.sameSetupReferenceRefreshAt
            let canCaptureEmpty=self.automaticReferenceAllowed && reference == nil || refreshAt != nil
            if canCaptureEmpty,let result,let frame {
                let needsClearHand=self.setupCalibration != nil || refreshAt != nil
                let verifiedFresh=freshView && !result.lightingBlocked &&
                    (!needsClearHand || analysis.handObstructed == false) &&
                    (refreshAt.map {alignmentTime>$0} ?? true)
                if !verifiedFresh {self.emptyBoardVerifier.reset()}
                if verifiedFresh,self.emptyBoardVerifier.observe(result,isFresh:true,now:alignmentTime),
                   self.setupCalibration == nil || self.setupGrid != nil {
                    let binding=refreshAt != nil ? bindingGrid:self.setupGrid?.calibration
                    let managedCapture=needsClearHand
                    if managedCapture {
                        // Commit the same-frame calibration and stable binding
                        // before changing the current reference in memory.
                        do {
                            try self.activeReferenceArchive?.save(image:target,referenceCalibration:aligned,
                                calibration:aligned,cameraID:cameraID,cameraName:self.sourceName,bindingCalibration:binding)
                        } catch {
                            self.calibrationActionStatus="Could not save the empty reference: "+error.localizedDescription
                            self.emptyBoardVerifier.reset()
                            return
                        }
                    }
                    if refreshAt != nil {self.referenceBindingGrid=bindingGrid}
                    self.reference=frame;self.referenceImage=target;self.referenceCalibration=aligned
                    self.hasReference=true;self.automaticReference=true
                    self.referenceBoundToSetup=self.setupCalibration != nil
                    self.setTrackingAnchor();self.bindReferenceCamera()
                    if managedCapture {self.referenceStatus="The newly verified empty reference is saved."}
                    else {self.persistReference()}
                    self.sameSetupReferenceRefreshAt=nil;self.emptyBoardVerifier.reset()
                    self.message="Empty board verified. A reference was captured automatically."
                    if managedCapture {self.calibrationActionStatus=self.message}
                }
            }
            // Alignment recovery or automatic reference adoption above is valid
            // UI/reference work, but starts a new authority scope. Game evidence
            // waits for its first genuinely captured frame, never this old ticket.
            if let laserFrame,laserFrame.streamEpoch != self.ai.laser.frames.streamEpoch {
                diagnosticOutcome="camera authority changed during reference recovery";return
            }
            if supplied != nil, self.running, self.cameraState == .live, !self.frozen, let result {
                let now=ProcessInfo.processInfo.systemUptime
                self.lastVerifiedLiveFrameAt=result.lightingBlocked ? nil : now
                if self.setupCalibration != nil,!result.lightingBlocked,let captureUptime {
                    self.latestSetupFrame=(target,captureUptime,frameTimestamp)
                }
                if self.setupPlayBlocker != nil {
                    diagnosticOutcome="setup calibration pending"
                    return
                }
                recorderTime=now;diagnosticOutcome="delivered to recorder"
                if trackingCurrent && trackingResult.report.possibleBoardShift && self.tracksCameraMotion {
                    diagnosticOutcome="established stones suggest board movement"
                    if let safetyTicket {
                        safetyBroker.recordQualificationLoss(target,ticket:safetyTicket,
                            evidence:.init(aligned:aligned,handObstructed:analysis.handObstructed,
                                exposureFailure:exposureFailure,lightingBlocked:analysis.result?.lightingBlocked,
                                alignmentOutcome:alignmentReport["outcome"] as? String,
                                alignmentRejection:alignmentReport["rejectionReason"] as? String),
                            inputCalibration:calibration,caller:"analyze.possibleBoardShift",possibleBoardShift:true)
                    }
                    self.alignmentNeedsRecovery=true
                    self.detectGrid(recovering:true)
                    return
                }
                // A fresh accepted live frame supersedes a failed grid search.
                // Keep this after the obstruction, alignment and movement gates;
                // merely having four corners (or a frozen image) is not a pass.
                if printedGridCheck != .required && !result.lightingBlocked && self.alignmentCheck == .failed {
                    self.alignmentCheck = .passed
                }
                var delivered=trackingCurrent && self.stoneTrackingContext==trackingContext && !result.lightingBlocked ? (trackedObservation ?? result):result
                delivered.capturedAt=captureUptime;delivered.handObstructed=analysis.handObstructed;delivered.clockPressEstimate=handEstimate
                if self.playMode == .ai,self.ai.takeBackAwaitingBoard {
                    // Reconciliation must not use tracked labels or applied
                    // corrections. Those can hide a remaining physical stone.
                    if var raw=analysis.rawResult,freshView,let captureUptime,darkForEvidence,
                       !self.alignmentNeedsRecovery,!self.lightingNeedsRecovery,
                       self.boardCorrections.values.isEmpty,!self.boardCorrections.isEditing {
                        raw.capturedAt=captureUptime;raw.handObstructed=analysis.handObstructed
                        self.ai.observeTakeBack(raw,now:now)
                    } else {self.ai.interruptObservation(reason:"take_back_waiting_for_camera")}
                }
                var historyAppearance:PhysicalAI.AppearanceFrame?
                if self.playMode == .ai,let frame,let raw=analysis.rawResult,let captureUptime {
                    let valid=trackingFresh && analysis.handObstructed == false && darkForEvidence &&
                        !self.alignmentNeedsRecovery && !self.lightingNeedsRecovery && self.boardCorrections.values.isEmpty
                    if valid {
                        self.occupiedReferenceFrame=(frame,aligned,captureUptime,self.occupiedReferenceIdentity,raw)
                        if let laserFrame {historyAppearance = .init(frame:frame,calibration:aligned,metadata:laserFrame)}
                    }
                    else {self.occupiedReferenceFrame=nil}
                    delivered=self.applyOccupiedReference(delivered,raw:raw,frame:frame,calibration:aligned,now:captureUptime,valid:valid)
                    self.trackedBoardObservation=delivered
                }
                if self.playMode == .local,self.recorder.isCheckingTakeBack {
                    if var raw=analysis.rawResult,freshView,let captureUptime,
                       !self.lightingNeedsRecovery,!self.boardCorrections.isEditing {
                        raw.capturedAt=captureUptime;raw.handObstructed=analysis.handObstructed
                        self.recorder.consume(raw,now:now)
                    } else {self.recorder.invalidateTakeBackCamera()}
                    diagnosticOutcome="checking the taken-back position"
                } else {
                    shadowPress = delivered.clockPressEstimate != nil
                    self.deliverLiveObservation(delivered,now:now,appearance:historyAppearance)
                }
            }
            if let result, newObservation {
                if result.lightingBlocked { self.stability.reset(); self.stable=false }
                else { self.stable = self.stability.update(result) && self.running && self.cameraState == .live && !self.frozen }
            }
        }
    }

    func thresholdChanged() { recorder.suspendVision("Detection settings changed. Checking the accepted position."); emptyBoardVerifier.reset(); invalidateAnalysis(); stability.reset(); stable = false; analyze() }
    func label(_ index: Int) {
        guard frozen || !running, let observation else { message = "Freeze the frame before labeling."; return }
        labels[index] = (labels[index] ?? observation.readings[index].occupancy).next
    }
    func openPhoto() {
        let panel = NSOpenPanel(); panel.allowedContentTypes = [.image]; panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url,
              let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let loaded = CGImageSourceCreateThumbnailAtIndex(src, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 2560] as CFDictionary) else { return }
        stop(); frozen = true; sourceName = url.lastPathComponent; labels = [:]
        // Same-size photos can share calibration/reference; user must keep viewpoint unchanged.
        if calibration == nil && corners.isEmpty { automaticGridArmed = automaticGridEnabled }
        receive(loaded); cameraStatus = "Photo · \(url.lastPathComponent)"
        message = "Photos can be detected without a reference. Small view changes realign automatically; find the grid again after a larger move."
    }
    var liveBoardReady:Bool {
        guard setupPlayBlocker == nil,running,cameraState == .live,!frozen,!detectingGrid,!alignmentNeedsRecovery,
              !awaitingReferenceFrame,calibration?.size==size,visibleObservation?.size==size,
              let lastVerifiedLiveFrameAt else {return false}
        return ProcessInfo.processInfo.systemUptime-lastVerifiedLiveFrameAt<=1
    }
    var validNewGameKomi:Bool {
        let value=(newGameInfo.komi ?? "").trimmingCharacters(in:.whitespacesAndNewlines)
        return value.isEmpty || Double(value)?.isFinite == true
    }
    var canStartNewRecording:Bool {validNewGameKomi && newGameClock.validationError==nil && liveBoardReady && recorder.hasVerifiedEmptyBoard(size:size)}
    var canResumeRecording:Bool {
        liveBoardReady && recorder.state == .paused && size==recorder.game.boardSize && recorder.takeBackResumeReady()
    }
    var recordingControlReady:Bool {recorder.state == .paused ? canResumeRecording : canStartNewRecording}
    var recordingReadinessTitle:String {
        if recorder.state == .paused {return canResumeRecording ? "Ready to resume recording" : "Not ready to resume recording"}
        if recorder.state == .finished {return canStartNewRecording ? "Ready for a new game" : "New game not ready"}
        return canStartNewRecording ? "Ready to record" : "Not ready to record"
    }
    // Visibility follows the recording mode, never a fluctuating stone classification.
    var showsStartupReferenceControl:Bool {recorder.state == .idle || recorder.state == .finished}
    var canCaptureStartupReference:Bool {
        showsStartupReferenceControl && !startupReferenceCaptured && liveBoardReady
            && stoneCalibrationSession == nil && !boardCorrections.isEditing
    }
    func captureStartupReference() {
        guard canCaptureStartupReference else {return}
        captureReference()
        message="Reference captured. Keep the board empty while readiness is checked."
    }
    var canRetryStartupSetup:Bool {
        showsStartupReferenceControl && running && cameraState == .live && !frozen && !detectingGrid
            && image != nil && stoneCalibrationSession == nil && !boardCorrections.isEditing
    }
    func retryStartupSetup() {
        guard canRetryStartupSetup else {return}
        resetCalibration(allowAutomatic:true)
        // Do not search again using the possibly stale image that led the user
        // to retry. The next fresh camera delivery starts a new grid search.
        image=nil;automaticGridArmed=true;nextAutomaticGridAttempt=0
        gridStatus="Waiting for a fresh camera image to find the grid again…"
        message="Keep the board empty and all four corners visible while setup is checked again."
    }
    var recordingReadiness:String {
        if recorder.awaitingFirstStart {return recorder.status}
        if recorder.state == .finished && canStartNewRecording {return "Empty board verified. Click New game… to begin."}
        return readiness(forNewGame:recorder.state != .paused)
    }
    var newGameReadiness:String { readiness(forNewGame:true) }
    private func readiness(forNewGame:Bool)->String {
        if forNewGame,let error=newGameClock.validationError {return error}
        if forNewGame && !validNewGameKomi {return "Enter a numeric komi in Info or New game before starting."}
        if frozen {return "The camera view is frozen. Resume the camera to check the board."}
        if cameraState == .starting {return "Starting the camera…"}
        if cameraState == .recovering {return "Reconnecting the camera…"}
        if !running || cameraState != .live {return cameraStatus}
        if detectingGrid || calibration == nil {return "Finding the grid… Keep the whole board in view."}
        if alignmentNeedsRecovery {return "Verifying the board alignment…"}
        if let observation, observation.lightingBlocked, let notice=observation.notice {return notice}
        if !liveBoardReady {return "Waiting for a fresh, aligned camera view…"}
        if !forNewGame {
            if recorder.isCheckingTakeBack && !recorder.takeBackResumeReady() {
                return "Match the physical board to the recorded position."
            }
            return canResumeRecording ? "Live grid aligned with the recorded board size." : "Choose the recorded game's board size before resuming."
        }
        if canStartNewRecording {return "Grid aligned and empty board verified."}
        let uncertain=observation?.readings.filter{$0.occupancy == .uncertain}.count ?? 0
        let stones=observation?.readings.filter{$0.occupancy.stone != nil}.count ?? 0
        var reasons=[String]()
        if uncertain>0 {reasons.append("\(uncertain) uncertain \(uncertain == 1 ? "intersection" : "intersections")")}
        if stones>0 {reasons.append("\(stones) possible \(stones == 1 ? "stone" : "stones")")}
        if !reasons.isEmpty {
            if startupReferenceCaptured {
                return "Reference captured. Checking the empty board: \(reasons.joined(separator:" and ")). Keep hands clear; no need to capture again."
            }
            return "Grid aligned. Empty board not verified: \(reasons.joined(separator:" and ")). If the board is empty, use “Board is empty — capture reference”."
        }
        return "Grid aligned. Checking the empty board… Keep hands out of view."
    }
    /// Mode routing is independent of camera acquisition and diagnostic visibility.
    func deliverLiveObservation(_ result:BoardObservation, now:Double,appearance:PhysicalAI.AppearanceFrame?=nil) {
        guard stoneCalibrationSession == nil,setupPlayBlocker == nil else {return}
        if playMode == .ai {
            if boardCorrections.isEditing {ai.interruptObservation(reason:"manual_corrections")}
            else {ai.consume(boardCorrections.apply(to:result),now:now,appearance:appearance)}
        } else if playMode == .online {
            onlineBoard.consume(result,quarterTurns:viewQuarterTurns,corrections:boardCorrections)
        } else if !boardCorrections.isEditing {
            if recorder.isCheckingTakeBack {recorder.invalidateTakeBackCamera();return}
            recorder.consume(boardCorrections.apply(to:result),now:now)
            if canStartNewRecording,hasReference,!startupReferenceCaptured {startupReferenceCaptured=true}
        }
    }
    func startRecording(startPaused:Bool=false) {
        guard playMode == .local, canStartNewRecording else {message=newGameReadiness;return}
        clearBoardCorrections("Manual corrections cleared for the new recording.")
        recorder.start(size:size,info:newGameInfo,handicap:newGameHandicap,clockSettings:newGameClock,startPaused:startPaused)
    }
    func resumeRecording() {
        guard playMode == .local, canResumeRecording else {message=recordingReadiness;return}
        recorder.resume()
    }
    func saveSGFFile() async {
        guard !exportingSGF else { return }
        let mode=playMode
        guard mode == .online || recorder.hasGame else {return}
        if mode == .local && recorder.hasUnfinishedReviews {
            exportStatus=recorder.placementAmbiguities.isEmpty
                ? "Resolve the remaining reviews before exporting the complete SGF. Your later moves are preserved."
                : "Click the ambiguity counts below the clocks and confirm the remaining placements before exporting the complete SGF. Your moves are preserved."
            return
        }
        exportingSGF=true;exportStatus = mode == .online ? "Fetching SGF from SGF Player…" : ""
        defer { exportingSGF=false }
        do {
            let data:Data, filename:String
            if mode == .online {
                let result=try await PhysicalSGFExport.download()
                data=result.data;filename=result.filename
            } else {
                data=Data(recorder.sgf().utf8);filename="Physical Go \(Self.timestamp()).sgf"
            }
            guard mode == playMode else {exportStatus="Export cancelled because the play mode changed.";return}
            let panel=NSSavePanel();panel.title="Save SGF file"
            panel.allowedContentTypes=[UTType(filenameExtension:"sgf") ?? .plainText]
            panel.nameFieldStringValue=filename
            guard panel.runModal() == .OK,let url=panel.url else {exportStatus="";return}
            try await Task.detached(priority:.utility) {try data.write(to:url,options:.atomic)}.value
            exportStatus="Saved \(url.lastPathComponent)"
            if mode == .local,let exportedSGF=String(data:data,encoding:.utf8) {
                do {try recorder.discardFinishedObservationLog(exportedSGF:exportedSGF,keepDiagnostics:diagnosticSettings.enabled)}
                catch {exportStatus+=". The game is saved, but its recovery log could not be cleared: \(error.localizedDescription)"}
            }
        } catch {exportStatus="Could not save SGF: \(error.localizedDescription)"}
    }
    func saveSample() {
        guard image != nil else { return }
        do {try CaptureFolders.prepareDirectory(CaptureFolders.samples)}
        catch {message="Could not open the samples folder: \(error.localizedDescription)";return}
        if running && !frozen { toggleFreeze() }
        let panel = NSSavePanel(); panel.title = "Save experiment sample folder"
        panel.nameFieldStringValue = "Physical Go Sample \(Self.timestamp())"
        panel.directoryURL=CaptureFolders.samples
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        do {
            try saveSample(to: folder)
            message = "Saved sample to \(folder.path)"; NSWorkspace.shared.activateFileViewerSelecting([folder])
        } catch { message = "Could not save sample: \(error.localizedDescription)" }
    }
    func saveSample(to folder: URL,volumeRequirement: CaptureFolders.VolumeRequirement?=CaptureFolders.volumeRequirement) throws {
        guard let image else { throw SampleError.image }
        try volumeRequirement?.validate(folder)
        guard !FileManager.default.fileExists(atPath: folder.path) else { throw SampleError.exists }
        try CaptureFolders.prepareDirectory(folder,volumeRequirement:volumeRequirement)
        try volumeRequirement?.validate(folder)
        try Self.writePNG(image, to: folder.appendingPathComponent("frame.png"))
        if let referenceImage {
            try volumeRequirement?.validate(folder)
            try Self.writePNG(referenceImage, to: folder.appendingPathComponent("empty-reference.png"))
        }
        struct Sample: Encodable {
            let recordingStatus:String; let recordedMoveCount:Int
            let schemaVersion: Int; let name: String; let source: String; let cameraID:String?; let savedAt: Date
            let width: Int; let height: Int; let boardSize: Int
            let displayQuarterTurns: Int
            let perspectiveCorrectedView: Bool; let rectifiedLongAxisRows: Bool
            let calibration: BoardCalibration?; let referenceCalibration: BoardCalibration?; let alignmentNeedsRecovery: Bool; let detectionMode:String; let automaticReference:Bool; let threshold: Double
            let readings: [IntersectionReading]; let stoneFootprints:[StoneFootprint]; let manualLabels: [String: Occupancy]
            let note: String
        }
        let sample = Sample(recordingStatus:recorder.status,recordedMoveCount:recorder.moveCount,schemaVersion: 3, name: sampleName, source: sourceName, cameraID:referenceCameraID ?? (cameraID.isEmpty ? nil : cameraID), savedAt: Date(), width: image.width,
            height: image.height, boardSize: size, displayQuarterTurns:viewQuarterTurns,
            perspectiveCorrectedView:straightenBoard,rectifiedLongAxisRows:rectifiedLongAxisRows,calibration: calibration, referenceCalibration:referenceCalibration,alignmentNeedsRecovery:alignmentNeedsRecovery,detectionMode:hasReference ? "emptyReference" : "localAppearance",automaticReference:automaticReference,threshold: threshold,
            readings: observation?.readings ?? [], stoneFootprints:observation?.footprints ?? [], manualLabels: Dictionary(uniqueKeysWithValues: labels.map { (String($0.key), $0.value) }),
            note: "Experimental observations, not verified moves. Row 0 is top; column 0 is left. Manual label keys are row*boardSize+column. Confidence is a heuristic, not a probability.")
        let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]; encoder.dateEncodingStrategy = .iso8601
        try volumeRequirement?.validate(folder)
        try encoder.encode(sample).write(to: folder.appendingPathComponent("sample.json"), options: .atomic)
        if let sgf = observation?.positionSGF(labels: labels) {
            try volumeRequirement?.validate(folder)
            try sgf.write(to: folder.appendingPathComponent("position.sgf"), atomically: true, encoding: .utf8)
        }
    }
    enum SampleError: LocalizedError { case exists, image
        var errorDescription: String? { self == .exists ? "Choose a new folder name; existing samples are preserved." : "Could not encode the image." }
    }
    static func writePNG(_ image: CGImage, to url: URL) throws {
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { throw SampleError.image }
        CGImageDestinationAddImage(dest, image, nil)
        guard CGImageDestinationFinalize(dest) else { throw SampleError.image }
    }
    static func timestamp() -> String {
        let formatter = DateFormatter(); formatter.dateFormat = "yyyy-MM-dd HH-mm-ss"; return formatter.string(from: Date())
    }
}

private extension AIHandClock {
    func observe(_ safety:CameraAnalysisPipeline.CameraSafety,frame:PhysicalLaserFrameBroker.Frame,
                 context:String,recovering:Bool) {
        let valid = !recovering && !safety.possibleBoardShift && !safety.exposureFailure
        observe(valid ? safety.handObstructed:nil,at:frame.capturedAtUptime,now:ProcessInfo.processInfo.systemUptime,
                epoch:frame.streamEpoch,context:context,estimate:safety.handExit)
    }
}
