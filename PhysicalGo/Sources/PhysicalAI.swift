import CoreGraphics
import Foundation
import Combine

struct PhysicalAISettings: Codable, Equatable {
    enum Strength: String, CaseIterable, Codable {
        case quick, standard, deep
        var visits: Int { switch self {case .quick: return 8; case .standard: return 100; case .deep: return 800} }
        var title: String { switch self {case .quick: return "Quick · lighter search"; case .standard: return "Standard"; case .deep: return "Deep · stronger search"} }
    }
    var size = 19
    var humanBlack = true
    var komi = 6.5
    var rules = "Japanese"
    var strength: Strength = .standard
    var humanRank: String? = "5k"
    // Optional so games saved before test mode continue to decode unchanged.
    var fastTestMode: Bool?
    static let ranks = (1...20).reversed().map {"\($0)k"} + (1...9).map {"\($0)d"}
    static func rankLabel(_ value: String)->String {value.replacingOccurrences(of:"k",with:" kyu").replacingOccurrences(of:"d",with:" dan")}
    var opponentDescription: String {fastTestMode == true ? "Fast test mode · quick replies" : humanRank.map {Self.rankLabel($0)+" KGS-style · approximate"} ?? strength.title}
    var valid: Bool {[9,13,19].contains(size) && komi.isFinite && (-50...50).contains(komi) && komi*2 == (komi*2).rounded() && ["Japanese","Chinese"].contains(rules) && (humanRank == nil || Self.ranks.contains(humanRank!))}
}

/// Canonical camera-grid coordinates, before display rotation. A hardware adapter
/// must independently check calibration, freshness and its own interlocks.
struct PhysicalAIGuidanceTarget: Equatable {
    let session: UUID
    let moveNumber: Int
    let size: Int
    let row: Int
    let col: Int
    let black: Bool
}

@MainActor protocol PhysicalAITestBackend: AnyObject {
    var isRunning:Bool {get}
    var reusableConfiguration:Bool {get}
    func prepare() async throws
    func prepareForIdle() async throws
    func move(_ game:SGFGame) async throws -> String
    func stop()
}
@MainActor extension PhysicalAITestBackend {
    func prepareForIdle() async throws {try await prepare()}
}

/// Hand timing can arrive before the stone reader has any usable result.
/// Both camera lanes publish in capture time. Only a committed human move
/// may consume an exit, and a later reach replaces the provisional one.
final class AIHandClock: @unchecked Sendable {
    static let maximumEvidenceGap = 0.65
    private let lock=NSLock()
    private var epoch:UUID?
    private var context:String?
    private var latest = -Double.infinity
    private var inside:Double?
    private var latestEntry = -Double.infinity
    private var exit:ClockPressEstimate?

    func observe(_ hand:Bool?,at stamp:Double,now:Double,epoch:UUID,context:String?,
                 estimate:ClockPressEstimate?=nil) {
        guard (0..<1.5).contains(now-stamp) else {return}
        lock.lock();defer {lock.unlock()}
        guard stamp>latest else {return}
        if epoch != self.epoch || context != self.context || stamp-latest>Self.maximumEvidenceGap {
            inside=nil;exit=nil
        }
        self.epoch=epoch;self.context=context;latest=stamp
        guard let hand else {inside=nil;return}
        if hand {inside=stamp;latestEntry=stamp;exit=nil;return}
        guard let last=inside else {return}
        inside=nil
        // The visual tracker can confirm clearance a frame after it happened.
        if let estimate,estimate.valid,let lower=estimate.observedLower,let upper=estimate.observedUpper,
           lower<upper,upper<=stamp,stamp-lower<=Self.maximumEvidenceGap,upper>=last || last-upper<=0.25,
           estimate.method == .handMotion || estimate.method == .handBracket {
            exit=estimate
        } else {
            exit=ClockPressEstimate(time:stamp,method:.handBracket,observedLower:last,observedUpper:stamp)
        }
    }

    func withdrawal(since start:Double,through stamp:Double,epoch:UUID,context:String?)->ClockPressEstimate? {
        lock.lock();defer {lock.unlock()}
        guard epoch==self.epoch,context==self.context,let exit,let lower=exit.observedLower,lower>=start,
              let upper=exit.observedUpper,upper<=stamp else {return nil}
        return exit
    }

    func entered(after stamp:Double)->Bool {
        lock.lock();defer {lock.unlock()}
        return latestEntry>stamp
    }
}

@MainActor final class PhysicalAI: ObservableObject {
    enum Phase: String {case idle, checking, human, thinking, placing, paused, finished, failed}
    static let stablePositionFrameCount=3
    static let stablePositionSpan=0.45
    static let stablePositionMaximumGap=0.6
    struct Failure: LocalizedError {let message: String; var errorDescription: String? {message}}
    struct SavedMove: Codable, Equatable {let point: Int?; var decisionReceivedAtUnix: Double?}
    struct AppearanceFrame {
        let frame:GrayFrame
        // The color image carries the detector's pixel identity. Keep it
        // only during delivery, never in the anchor or manual review.
        private(set) var currentPixels:GrayFrame?
        var forHistory:Self {
            var copy=self
            copy.currentPixels=nil
            return copy
        }
        let calibration:BoardCalibration
        let capturedAt:Double
        let frameID:UInt64
        let epoch:UUID
        init(frame:GrayFrame,calibration:BoardCalibration,metadata:PhysicalLaserFrameBroker.Frame) {
            self.currentPixels=frame
            self.frame=GrayFrame(width:frame.width,height:frame.height,pixels:frame.pixels)
            self.calibration=calibration;self.capturedAt=metadata.capturedAtUptime
            self.frameID=metadata.frameID;self.epoch=metadata.streamEpoch
        }
    }
    private struct AppearanceAnchor {
        let image:AppearanceFrame
        let cells:[String]
        let session:UUID
        let context:String
        var epoch:UUID
        var recheckAfterEngineFailure=false
        var samples: AIResumeSamples?
    }
    struct ManualPlacementReceipt: Codable, Equatable {
        let id:UUID
        let assertionKind:String
        let session:UUID
        let moveNumber:Int
        let point:Int
        let decisionReceivedAtUnix:Double
        let historyIdentity:String
        let expectedPositionIdentity:String
        let confirmedAtUnix:Double
        let cameraContext:String
        let streamEpoch:UUID
        let physicalOffConfirmationID:UUID
    }
    struct ManualPlacementOffer: Identifiable, Equatable {
        let id:UUID
        let generation:UUID
        let session:UUID
        let moveNumber:Int
        let point:Int
        let decisionReceivedAtUnix:Double
        let historyIdentity:String
        let expectedPositionIdentity:String
        let phase:String
        let openingFrameID:UInt64
        let openingCapturedAt:Double
        let orientation:Int
        let cameraContext:String
        let streamEpoch:UUID
        let physicalOffConfirmationID:UUID
    }
    struct VerifiedPosition: Codable {
        let cells:[String]
        let cameraContext:String
        // Human provenance remains explicit after camera transitions and reload.
        var manualOrigins:[ManualPlacementReceipt]?
        var historyReason:String?
    }
    struct Snapshot: Codable {
        let id: UUID
        var settings: PhysicalAISettings
        var moves: [SavedMove] = []
        var pendingPlacement = false
        // Optional for saves predating the capture-cleanup clock policy.
        var pendingCaptureCleanup: Bool?
        // All legal captures, including one stone; separate from clock policy.
        var captureIndication: PhysicalCaptureGuidance.Saved?
        var ended = false
        var result: String?
        var timing: PhysicalAITiming?
        var verifiedPosition: VerifiedPosition?
        var manualPlacementReceipts:[ManualPlacementReceipt]?
        // Recovery must survive relaunch; ordinary manual pauses remain distinct.
        var guidanceInterruption: String?
        // Independent of being paused; survives deliberate camera-only play.
        var laserRecheckReason: String?
        // Explicitly synthetic fixture identity and immutable prior-game backup.
        var practiceTest: PhysicalAIPracticeContext?
        // Camera reconciliation is a persistent Resume gate after changing history.
        var takeBackNeedsBoardCheck: Bool?
    }
    typealias Generate = @MainActor (SGFGame, PhysicalAISettings) async throws -> String
    @Published var draft = PhysicalAISettings()
    @Published private(set) var phase: Phase = .idle {
        didSet {
            if (oldValue == .paused) != (phase == .paused) {
                laser.setPausedImageIdleAllowed(phase == .paused)
            }
        }
    }
    @Published private(set) var status = "Set up a game against KataGo."
    @Published private(set) var snapshot: Snapshot?
    @Published private(set) var cells = [String]()
    /// Reference labels follow the physical position before an unplaced AI move.
    /// The logical board already includes that move (and any captures), but it
    /// must not erase the camera's empty-target evidence merely by being chosen.
    private(set) var referenceCells = [String]()
    private(set) var lastCapturePoints = [Int]()
    @Published private(set) var mismatch: PhysicalBoardMismatch?
    @Published private(set) var error: String?
    @Published private(set) var takeBackVerification = ReviewBoardVerification.Status.waitingForCamera
    private var takeBackEvidence = PhysicalAITakeBackEvidence()
    private var takeBackAfterUptime = 0.0
    @Published var centeringEnabled=false {
        didSet {
            if persistSettings {UserDefaults.standard.set(centeringEnabled,forKey:"PhysicalGo.laserAdjustmentBlinkV1")}
            if !centeringEnabled {clearCentering()}
            syncGuidance()
        }
    }
    @Published private(set) var centeringStone:ImagePoint?
    private var captureGuidance=PhysicalCaptureGuidance()
    var captureGuidancePoint:Int? {captureGuidance.placementConfirmed ? captureGuidance.selected:nil}
    var placementGuidancePoint:Int? {captureGuidance.pending && captureGuidance.placementConfirmed ? nil:pendingPoint}
    var remainingCapturedStones:Int {captureGuidance.remainingCount}
    private var centeringTarget:PhysicalLaserGuidance.Target?
    private var adjustmentOffered:String?
    private var centeringWitness:(scope:String,center:ImagePoint,first:Double,last:Double,count:Int)?
    private let persistSettings:Bool
    let laser: PhysicalLaserGuidance
    @Published private(set) var timing=PhysicalAITiming()
    private let uptime: ()->Double
    private let wallTime: ()->Double
    private let directory: URL
    private let practiceStore:PhysicalAIPracticeStore
    private var currentSnapshotData:Data?
    private let resumeWork = AIResumePreparation()
    private var lastBoard: AIResumeCheckpoint.Board?
    private(set) var restoredCheckpoint = false
    private(set) var boardReuses = 0
    var preparingResume: Bool { resumeWork.running }
    var hasPreparedHistory: Bool { appearanceAnchor?.samples != nil }
    func cancelResumePreparation() { resumeWork.cancel() }

    // Only start optional work after durable Pause. A dark or verified
    // observation is never inferred from the existence of this record.
    private func preparePausedGame() {
        guard phase == .paused, let saved=snapshot, !saved.ended, !takeBackAwaitingBoard,
              saved.guidanceInterruption == nil, saved.laserRecheckReason == nil,
              let data=currentSnapshotData, let board=lastBoard else { return }
        let epoch = laser.frames.streamEpoch
        let context = laser.cameraContext
        let source = appearanceAnchor.flatMap { anchor -> AppearanceFrame? in
            guard anchor.session == saved.id, anchor.epoch == epoch,
                  anchor.context == context, anchor.cells == verifiedCells,
                  anchor.samples == nil, !appearanceNeedsRequalification else { return nil }
            return anchor.image
        }
        resumeWork.schedule(directory:directory,data:data,saved:saved,board:board,image:source,
            valid: { [weak self] in
                guard let self else { return false }
                return self.phase == .paused && self.currentSnapshotData == data &&
                    self.laser.frames.streamEpoch == epoch && self.laser.cameraContext == context
            }, receive: { [weak self] samples in
                guard let self, let samples, let anchor=self.appearanceAnchor,
                      anchor.session == saved.id, anchor.epoch == epoch, anchor.context == context,
                      anchor.cells == self.verifiedCells, !self.appearanceNeedsRequalification,
                      anchor.image.frame.patchIdentity == samples.identity,
                      anchor.image.calibration == samples.calibration else { return }
                self.appearanceAnchor?.samples = samples
            })
    }
    @Published private(set) var practiceError:String?
    private let recognitionTrace: AIRecognitionTrace?
    private let generate: Generate
    private let allowsTestWorkerPrewarm:Bool
    private let testWorker: TestWorker
    private var task: Task<Void,Never>?
    private var generation = UUID()
    private var witness: [String]?
    private var witnessStart = 0.0
    private var witnessCameraContext:String?
    private var witnessStreamEpoch:UUID?
    private var witnesses = 0
    private var lastFrame: Double?
    private var lastMatch: Double?
    // Camera frames buffered before Start, Resume or the previous move
    // cannot supply the new turn's clock press.
    private var clockEvidenceSince = 0.0
    let handClock = AIHandClock()
    private struct HumanClockPress {
        let point:Int
        let captures:Set<Int>
        let session:UUID
        let moveCount:Int
        let context:String
        var epoch:UUID
        let estimate:ClockPressEstimate
        let observedAt:Double
        let elapsed:Double
        var crossedPause=false
        var contradicted=false
    }
    private var humanClockPress:HumanClockPress?
    private var clockPlacementFirstSeen=[Int:Double]()
    private var clockUnchangedAt = -Double.infinity
    @Published private(set) var checkingHelp:PhysicalAICheckingProgress.Help?
    private var checkingProgress=PhysicalAICheckingProgress()
    private var verifiedCells: [String]?
    private var verifiedCameraContext: String?
    private var verifiedSource="none"
    private var verifiedManualOrigins=[ManualPlacementReceipt]()
    private var verifiedHistoryReason:String?
    private var appearanceAnchor:AppearanceAnchor?
    private var appearanceNeedsRequalification=false
    private var appearanceRecovery:(epoch:UUID,first:Double,last:Double,count:Int)?
    private var manualReviewAppearance:AppearanceFrame?
    private var manualReviewWeakWhiteChallenges=Set<Int>()
    private var observationWeakWhiteChallenges=Set<Int>()
    private var opticalProofCache:(frameID:UInt64,epoch:UUID,cells:[String],weak:Set<Int>,empty:Set<Int>,occupied:Set<Int>,marked:Set<Int>)?
    private var calibrateAtStart=false
    private var calibrationTarget:PhysicalLaserGuidance.Target?
    @Published private(set) var manualPlacementOffer:ManualPlacementOffer?
    @Published private(set) var manualPlacementAvailable=false
    private var manualReview:PhysicalGuidanceCoordinator.ManualPlacementAuthority?
    private var manualReviewChallenges=Set<Int>()
    private var manualReviewContext:String?
    private var manualReviewEpoch:UUID?
    private var verifiedAtUptime:Double?
    // Observed changes cannot disappear into historical labels on a weak frame.
    // This is pending visual evidence, not a second game or board position.
    private var observationChallenges=Set<Int>()
    private var emptyRestorationWitnesses=[Int:(epoch:UUID,first:Double,last:Double,count:Int)]()
    private var loadFailed = false
    private var illegalMoveTracker=PhysicalIllegalMoveWarning.Tracker()
    private var illegalMoveContext: String?
    private var illegalMovePlayer: SGFPlayer?
    private(set) var illegalMoveWarning: PhysicalIllegalMoveWarning.Candidate?
    var setupPlayBlocker:(()->String?)?
    var n11CameraReady:(()->Bool)?
    var n11SetupContinuity:(()->Bool)?
    @Published private(set) var testingN11=false
    private var n11Watch:Task<Void,Never>?
    private var n11WaitingForDarkFrame=false
    private var n11VacancySubmitted=false

    // Only the existing, unresolved Black decision is eligible. Reuse the
    // placement analysis pipeline but never Resume, play a move or run a clock.
    var offersN11:Bool {
        guard !testingN11,phase == .paused,timing.anchor==nil,!loadFailed,
              let s=snapshot,!s.ended,s.practiceTest==nil,s.settings.size==19,
              s.moves.count==177,s.moves[175].point==276,pendingPoint==238,human == .white,
              s.moves.last?.decisionReceivedAtUnix != nil,
              !takeBackAwaitingBoard,s.guidanceInterruption==nil,s.laserRecheckReason==nil,
              !captureGuidance.pending,!captureCleanupPending,lastCapturePoints.isEmpty,
              s.verifiedPosition?.cells==referenceCells,referenceCells.count==361,
              referenceCells[238]=="empty",cells[238]=="black" else {return false}
        return true
    }
    @discardableResult func startN11()->Bool {
        guard offersN11,let s=snapshot,let verified=s.verifiedPosition,
              let decision=s.moves.last?.decisionReceivedAtUnix,
              setupPlayBlocker?()==nil,n11CameraReady?()==true,
              let data=currentSnapshotData,(try? Data(contentsOf:directory.appendingPathComponent("current.json")))==data,
              laser.enabled,laser.standbyEnabled else {
            if offersN11 {status="Test needs the saved position, active camera and shadow, connected bridge and monitored standby."}
            return false
        }
        let target=PhysicalLaserGuidance.Target(source:"ai",session:s.id,moveNumber:s.moves.count,
            size:size,row:238/size,col:238%size,black:true,decisionReceivedAtUnix:decision)
        cancelResumePreparation()
        guard laser.beginN11(target,context:verified.cameraContext) else {
            status="Test unavailable. Waiting for matching hardware OFF and a fresh clear camera view."
            return false
        }
        n11WaitingForDarkFrame=false
        n11VacancySubmitted=false
        testingN11=true
        phase = .placing
        status="Testing N11. Keep hands clear and leave the intersection empty. Both clocks are paused."
        // The independent control queue ends permission. This task only
        // reflects its result in the UI and watches for matching full OFF.
        n11Watch=Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds:100_000_000)
                guard !Task.isCancelled,let self,self.testingN11 else {return}
                self.pollN11()
            }
        }
        return true
    }
    func pollN11() {
        guard testingN11 else {return}
        if laser.observingN11 {
            if n11CameraReady?() != true {laser.stopN11()}
            else if setupPlayBlocker?() != nil {
                // The first frames can predate the new OFF watermark. The
                // camera retires its setup view until a dark frame arrives.
                // Remain OFF without granting vacancy or resetting the timer.
                if n11WaitingForDarkFrame && !n11VacancySubmitted && laser.waitingForInitialN11View {
                    status="Waiting for a verified dark board view. Clocks paused."
                    return
                }
                // After a verified vacancy, standby and aiming can interrupt
                // dark recognition. Only the polling check can use continuity.
                // consume still requires an eligible dark board observation.
                if n11WaitingForDarkFrame && n11VacancySubmitted && n11SetupContinuity?()==true {
                    status="Supervising N11. Keep hands clear. Clocks paused."
                    return
                }
                laser.stopN11()
            } else {return}
        }
        let result=laser.n11Result ?? "Cue ended"
        if phase != .paused {
            phase = .paused
            interruptObservation()
            status=result+". Waiting for controller OFF. Keep clear."
        }
        guard laser.n11OffConfirmed else {return}
        n11Watch?.cancel()
        n11Watch=nil
        testingN11=false
        status=result+". Controller reported OFF. Game and clocks remain paused."
    }
    func stopN11() {
        guard testingN11 else {return}
        laser.stopN11()
        pollN11()
    }
    var resumeAfterRecalibration:(()->Bool)?

    func archiveForNewSetup()->Bool {
        cancelResumePreparation()
        guard let original=snapshot else {return !loadFailed}
        guard original.practiceTest==nil else {return false}
        let archive=directory.appendingPathComponent(original.id.uuidString+".json")
        do {
            // Save authoritative history and clocks before finish can replace
            // current.json. A failed finalization still leaves the original.
            if !original.ended {
                guard let currentSnapshotData else {return false}
                try currentSnapshotData.write(to:archive,options:.atomic)
                finish()
            }
            guard let ended=snapshot,ended.id==original.id,ended.ended,let currentSnapshotData else {return false}
            try currentSnapshotData.write(to:archive,options:.atomic)
            try Self.sgf(ended).write(to:directory.appendingPathComponent(ended.id.uuidString+".sgf"),
                atomically:true,encoding:.utf8)
        } catch {status="Could not archive the game: "+error.localizedDescription;return false}
        phase = .finished
        return true
    }

    func clearSetupEvidence() {
        cancel()
        verifiedCells=nil;verifiedCameraContext=nil;verifiedSource="none";verifiedManualOrigins=[]
        verifiedHistoryReason=nil;verifiedAtUptime=nil;appearanceNeedsRequalification=false
        opticalProofCache=nil;observationChallenges.removeAll();observationWeakWhiteChallenges.removeAll()
    }

    // Repeated readings are still needed to finish a witness, a clock
    // estimate or a cleanup. Never change those consumers for the experiment.
    var shadowSettled: Bool {
        guard phase == .human || phase == .thinking,
              let game = snapshot, !game.ended, !game.pendingPlacement,
              game.pendingCaptureCleanup != true, game.captureIndication == nil,
              !takeBackAwaitingBoard, mismatch == nil, !captureGuidance.pending,
              humanClockPress == nil, clockPlacementFirstSeen.isEmpty,
              observationChallenges.isEmpty, observationWeakWhiteChallenges.isEmpty,
              emptyRestorationWitnesses.isEmpty, !appearanceNeedsRequalification,
              let lastFrame, verifiedAtUptime == lastFrame, verifiedCells == cells,
              witness == cells, witnesses >= Self.stablePositionFrameCount,
              lastFrame - witnessStart >= Self.stablePositionSpan else { return false }
        return true
    }
    func shadowConfirmed(_ stamp: Double) -> Bool {
        verifiedAtUptime == stamp && lastFrame == stamp && shadowSettled
    }
    var hasGame: Bool {snapshot != nil}
    var fastTestMode: Bool {(snapshot?.ended == false ? snapshot?.settings.fastTestMode:draft.fastTestMode) == true}
    var canChangeTestMode: Bool {!testingN11 && (!hasGame || [.paused,.finished,.failed].contains(phase))}
    func setFastTestMode(_ enabled:Bool) {
        cancelResumePreparation()
        guard canChangeTestMode else {return}
        testWorker.stop()
        if var s=snapshot,!s.ended {
            s.settings.fastTestMode=enabled
            do {try save(s)} catch {fail(error.localizedDescription);return}
        }
        draft.fastTestMode=enabled
    }
    var size: Int {snapshot?.settings.size ?? draft.size}
    var human: Stone {snapshot?.settings.humanBlack == false ? .white:.black}
    var turn: Stone {(snapshot?.moves.count ?? 0)%2 == 0 ? .black:.white}
    var active: Bool {hasGame && ![.paused,.finished,.failed].contains(phase)}
    var pendingPoint: Int? {snapshot?.pendingPlacement == true ? snapshot?.moves.last?.point:nil}
    var captureCleanupPending: Bool {
        // Also gate legacy flags by the legal capture count: older builds
        // marked single-stone captures for a pause too.
        lastCapturePoints.count>=2 &&
        (snapshot?.pendingCaptureCleanup == true || snapshot?.pendingPlacement == true)
    }
    var clockPausedForCaptureCleanup: Bool {active && captureCleanupPending}
    var guidanceTarget: PhysicalAIGuidanceTarget? {
        guard phase == .placing, (!captureGuidance.pending || !captureGuidance.placementConfirmed), let s=snapshot, let p=pendingPoint else {return nil}
        return .init(session:s.id,moveNumber:s.moves.count,size:size,row:p/size,col:p%size,black:human == .white)
    }
    func placementLabel(at coordinate:String)->String {
        let color=human.opponent.rawValue.capitalized
        let pending="\(color) pending · \(coordinate)"
        guard !testingN11,let move=guidanceTarget else {return pending}
        guard laser.enabled else {return "Place \(color) at \(coordinate)"}
        func matches(_ point:PhysicalLaserGuidance.Target)->Bool {
            point.source=="ai" && point.purpose==nil && point.session==move.session &&
            point.moveNumber==move.moveNumber && point.size==move.size && point.black==move.black &&
            point.row==move.row && point.col==move.col &&
            point.decisionReceivedAtUnix==snapshot?.moves.last?.decisionReceivedAtUnix
        }
        if let point=laser.currentIndication,matches(point) {
            return "Dot confirmed · \(color) at \(coordinate)"
        }
        if case let .aiming(point)=laser.lifecyclePhase,matches(point) {
            return "Aiming · \(color) at \(coordinate)"
        }
        return pending
    }
    var canPass: Bool {canPass(at:ProcessInfo.processInfo.systemUptime)}
    func canPass(at now: Double)->Bool {phase == .human && lastMatch.map {(0..<1.5).contains(now-$0)} == true}
    var savedURL: URL? {snapshot.map {directory.appendingPathComponent($0.id.uuidString+".sgf")}}
    init(directory: URL? = nil, generate: Generate? = nil, laser: PhysicalLaserGuidance? = nil, testWorker: TestWorker? = nil,
         practiceStore:PhysicalAIPracticeStore?=nil,recognitionTrace:AIRecognitionTrace?=nil,
         uptime: @escaping ()->Double = {ProcessInfo.processInfo.systemUptime},
         wallTime: @escaping ()->Double = {PhysicalBridgeClock.now()}) {
        self.laser=laser ?? PhysicalLaserGuidance();self.uptime=uptime;self.wallTime=wallTime
        persistSettings=directory == nil
        self.directory=directory ?? FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("Physical Go/AI Games")
        self.practiceStore=practiceStore ?? PhysicalAIPracticeStore(directory:self.directory)
        self.recognitionTrace=recognitionTrace ?? (directory == nil ? AIRecognitionTrace(url:self.directory.appendingPathComponent("recognition-trace.json")):nil)
        let testWorker=testWorker ?? TestWorker();self.testWorker=testWorker
        allowsTestWorkerPrewarm=generate == nil
        self.generate=generate ?? {game,settings in
            if settings.fastTestMode == true {return try await testWorker.move(game)}
            return try await Self.kataMove(game,visits:settings.strength.visits,rank:settings.humanRank)
        }
        if persistSettings {centeringEnabled=UserDefaults.standard.bool(forKey:"PhysicalGo.laserAdjustmentBlinkV1")}
        self.laser.onHardFault = { [weak self] event in self?.pauseForGuidanceFault(event) }
        self.laser.onResumeWorkInvalidated = { [weak self] in self?.cancelResumePreparation() }
        let url=self.directory.appendingPathComponent("current.json")
        if FileManager.default.fileExists(atPath:url.path) {
            do {
                let savedData=try Data(contentsOf:url)
                let saved=try JSONDecoder().decode(Snapshot.self,from:savedData)
                guard saved.settings.valid else {throw Failure(message:"Invalid saved AI game settings.")}
                let player=SGFPlayer();var empty=Self.game(saved);empty.moves=[];player.load(game:empty)
                var before = [String]()
                for (index,move) in saved.moves.enumerated() {
                    if index == saved.moves.count-1 {
                        before=player.board.grid.flatMap{$0}.map{$0?.rawValue ?? "empty"}
                    }
                    if let p=move.point, !(0..<saved.settings.size*saved.settings.size).contains(p) {throw Failure(message:"Invalid saved AI move.")}
                    guard !player.lastTwoMovesWerePasses, player.tryPlayMove(color:player.turn,x:move.point.map{$0%saved.settings.size} ?? -1,y:move.point.map{$0/saved.settings.size} ?? -1) == nil else {throw Failure(message:"The saved AI game has invalid history.")}
                }
                currentSnapshotData=savedData
                snapshot=saved;draft=saved.settings
                let after=player.board.grid.flatMap{$0}.map{$0?.rawValue ?? "empty"}
                let legal=AIResumeCheckpoint.Board(before:saved.moves.isEmpty ? after:before,after:after)
                let checked=AIResumeCheckpoint.validated(in:self.directory,saved:saved,data:savedData,legal:legal)
                restoredCheckpoint = checked != nil
                // Even a missing hint need not replay the same legal game twice.
                refreshBoard(reusing:checked ?? legal)
                if let reason=saved.laserRecheckReason ?? saved.guidanceInterruption {self.laser.restoreGameFaultRequirement(reason)}
                if let verified=saved.verifiedPosition,verified.cells.count==cells.count,
                   verified.cells.allSatisfy({["empty","black","white"].contains($0)}),!verified.cameraContext.isEmpty {
                    verifiedCells=verified.cells;verifiedCameraContext=verified.cameraContext;verifiedManualOrigins=verified.manualOrigins ?? [];verifiedHistoryReason=verified.historyReason;verifiedSource=verifiedManualOrigins.isEmpty ? "restored_saved_position":"restored_user_confirmed_position";verifiedAtUptime=nil
                }
                timing=saved.timing?.saved ?? PhysicalAITiming(blackToPlay:player.turn == .black)
                phase=saved.ended ? .finished:.paused
                status=saved.ended ? "Game ended. SGF saved.":saved.guidanceInterruption != nil
                    ? "AI game preserved after a laser interruption. Resolve the issue and recheck the laser before Resume."
                    : "AI game restored. Resume to verify the physical board."
                if takeBackAwaitingBoard {status="Move taken back. Match the physical board to the game before resuming."}
                if !restoredCheckpoint { preparePausedGame() }
            } catch {self.error="Could not open saved AI game: \(error.localizedDescription)";loadFailed=true;phase = .failed}
        }
    }
    static func game(_ s: Snapshot)->SGFGame {
        var game=SGFGame();game.boardSize=s.settings.size
        game.info = .init(event:"Physical Go AI practice",playerBlack:s.settings.humanBlack ? "Human":"KataGo",playerWhite:s.settings.humanBlack ? "KataGo":"Human",result:s.result,komi:String(s.settings.komi),rules:s.settings.rules)
        game.moves=s.moves.enumerated().map {index,move in (index%2 == 0 ? Stone.black:.white,move.point.map {($0%s.settings.size,$0/s.settings.size)})}
        return game
    }
    static func sgf(_ s: Snapshot)->String {
        let g=game(s)
        var props=["GM":["1"],"FF":["4"],"CA":["UTF-8"],"SZ":[String(g.boardSize)],"RU":[s.settings.rules],"KM":[String(s.settings.komi)],"PB":[g.info.playerBlack!],"PW":[g.info.playerWhite!],"C":["KataGo AI practice; \(s.settings.opponentDescription). Untimed. HumanSL ranks are approximate; search effort is not a calibrated rank."]]
        if let test=s.practiceTest {
            props["EV"]=["Physical Go test position · "+test.position.title]
            props["C"]=[(props["C"]?.first ?? "")+" "+test.position.syntheticDetail+" Subsequent moves use normal physical confirmation."]
        }
        if let result=s.result {props["RE"]=[result]}
        let nodes=[SGFNode(props:props)]+g.moves.map {SGFNode(props:[$0.0 == .black ? "B":"W":[$0.1.map{SGFCoordinates.toSGF(x:$0.0,y:$0.1)} ?? ""]])}
        return SGFWriter.serialize(SGFTree(branches:[.init(sequence:nodes)]))
    }
    private func save(_ value: Snapshot,clock: PhysicalAITiming? = nil)throws {
        if testingN11 {throw Failure(message:"Cannot save during the N11 test.")}
        cancelResumePreparation()
        var s=value;s.timing=(clock ?? timing).saved(at:uptime())
        s.laserRecheckReason=laser.gameFaultRecheckReason
        s.verifiedPosition=s.takeBackNeedsBoardCheck == true ? nil : verifiedCells.flatMap {cells in
            verifiedCameraContext.map {VerifiedPosition(cells:cells,cameraContext:$0,manualOrigins:verifiedManualOrigins.isEmpty ? nil:verifiedManualOrigins,historyReason:verifiedHistoryReason)}
        }
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
        // current.json is authoritative. SGF is a derived export and can be retried.
        let data=try JSONEncoder().encode(s)
        try data.write(to:directory.appendingPathComponent("current.json"),options:.atomic)
        if let clock {timing=clock}
        // Identical legal moves and rules imply identical before/after
        // boards. Re-apply pending placement and cleanup from the NEW save.
        let reusable = snapshot.flatMap { previous -> AIResumeCheckpoint.Board? in
            guard previous.id == s.id, previous.settings == s.settings, previous.moves == s.moves,
                  previous.takeBackNeedsBoardCheck != true, s.takeBackNeedsBoardCheck != true else { return nil }
            return lastBoard
        }
        currentSnapshotData=data;snapshot=s;refreshBoard(reusing:reusable)
        try Self.sgf(s).write(to:directory.appendingPathComponent(s.id.uuidString+".sgf"),atomically:true,encoding:.utf8)
    }
    private func refreshBoard(reusing prepared:AIResumeCheckpoint.Board?=nil) {
        guard let s=snapshot else {lastBoard=nil;return}
        let pair:AIResumeCheckpoint.Board
        if let prepared {
            pair=prepared
            boardReuses += 1
        } else {
            let player=SGFPlayer();player.load(game:Self.game(s))
            // Seek forward once. Seeking backward replays the whole history.
            player.seek(to:max(0,s.moves.count-1))
            let before=player.board.grid.flatMap{$0}.map{$0?.rawValue ?? "empty"}
            player.seek(to:s.moves.count)
            pair = .init(before:before,after:player.board.grid.flatMap{$0}.map{$0?.rawValue ?? "empty"})
        }
        lastBoard=pair
        cells=pair.after
        let before=pair.before
        lastCapturePoints=pair.captures
        referenceCells=s.pendingPlacement ? before:cells
        if let saved=s.captureIndication,saved.moveNumber==s.moves.count,!s.ended,!lastCapturePoints.isEmpty,
           saved.acceptedAtUnix.isFinite,saved.acceptedAtUnix>0 {
            captureGuidance.configure(identity:.init(session:s.id,moveNumber:s.moves.count),
                prisoners:Dictionary(uniqueKeysWithValues:lastCapturePoints.map {($0,before[$0])}),
                placement:s.pendingPlacement ? s.moves.last?.point.map {($0,cells[$0])}:nil,removed:saved.removed,evidenceAfter:uptime())
        } else {captureGuidance.clear()}
    }
    private var practiceUnresolvedGuidanceReason:String? {
        laser.controllerResetRequired ? "controller_fault":laser.gameFaultRecheckReason
    }
    var canLoadPracticePosition:Bool {
        !testingN11 && !loadFailed && !active && snapshot?.practiceTest==nil && (snapshot==nil || [.paused,.finished].contains(phase))
    }
    var canReturnFromPracticePosition:Bool {
        !loadFailed && !active && snapshot?.practiceTest != nil && [.paused,.finished].contains(phase)
    }
    @discardableResult func loadPracticePosition(_ position:PhysicalAIPracticePosition)->Bool {
        cancelResumePreparation()
        guard canLoadPracticePosition else {practiceError="Pause the game before loading a test position. Return from the current test before choosing another.";return false}
        do {
            let id=UUID(),prepared=try practiceStore.prepare(position:position,testID:id,previousGameID:snapshot?.id,
                previousCurrent:currentSnapshotData,draft:draft)
            var settings=PhysicalAISettings();settings.size=19;settings.humanBlack=position.humanBlack
            settings.fastTestMode=true;settings.humanRank=nil;settings.strength = .quick
            let test=Snapshot(id:id,settings:settings,moves:position.moves.map {SavedMove(point:$0)},
                timing:PhysicalAITiming(),guidanceInterruption:practiceUnresolvedGuidanceReason ?? snapshot?.guidanceInterruption ?? snapshot?.laserRecheckReason,
                laserRecheckReason:practiceUnresolvedGuidanceReason ?? snapshot?.laserRecheckReason,practiceTest:prepared.context)
            let data=try JSONEncoder().encode(test)
            try practiceStore.activate(prepared,current:data,sgf:Data(Self.sgf(test).utf8))
            installPracticeSnapshot(test,data:data,draft:settings)
            status="Test position loaded and paused. Match the indicated board, then Resume for normal camera verification."
            return true
        } catch {practiceError="Could not load test position. The current game is unchanged. "+error.localizedDescription;return false}
    }
    @discardableResult func returnFromPracticePosition()->Bool {
        cancelResumePreparation()
        guard canReturnFromPracticePosition,let current=snapshot,let context=current.practiceTest,
              context.testID==current.id,let currentData=currentSnapshotData else {practiceError="Pause the current test before returning to its saved game.";return false}
        do {
            let backup=try practiceStore.readBackup(context)
            var restored=try backup.previousCurrent.map {try JSONDecoder().decode(Snapshot.self,from:$0)}
            guard restored?.id==backup.previousGameID,restored?.practiceTest==nil else {throw Failure(message:"The prior game backup does not match this test.")}
            if restored==nil,laser.gameFaultNeedsRecheck || laser.controllerResetRequired {
                throw Failure(message:"Recheck the laser before returning to an empty setup. The test and fault remain saved.")
            }
            var restoredData=backup.previousCurrent
            if var prior=restored {
                let unresolved=practiceUnresolvedGuidanceReason ?? (laser.gameFaultNeedsRecheck ? current.guidanceInterruption:nil)
                let recheck=unresolved ?? prior.laserRecheckReason
                let interruption=unresolved ?? prior.guidanceInterruption ?? prior.laserRecheckReason
                if recheck != prior.laserRecheckReason || interruption != prior.guidanceInterruption {
                    prior.laserRecheckReason=recheck;prior.guidanceInterruption=interruption
                    restored=prior
                    // Overlay only fault fields; preserve unknown original JSON
                    // metadata as well as the known history and elapsed clocks.
                    var fields=try JSONSerialization.jsonObject(with:backup.previousCurrent!) as! [String:Any]
                    if let recheck {fields["laserRecheckReason"]=recheck} else {fields.removeValue(forKey:"laserRecheckReason")}
                    if let interruption {fields["guidanceInterruption"]=interruption} else {fields.removeValue(forKey:"guidanceInterruption")}
                    restoredData=try JSONSerialization.data(withJSONObject:fields,options:[.sortedKeys])
                }
            }
            try practiceStore.restore(context,expectedCurrent:currentData,replacement:restoredData)
            installPracticeSnapshot(restored,data:restoredData,draft:backup.previousDraft)
            status=restored==nil ? "Test closed. Your previous setup is restored.":restored?.ended==true ? "Finished game restored.":"Saved game restored and paused. Match its board before Resume."
            return true
        } catch {practiceError="Could not return to the saved game. The current test is unchanged. "+error.localizedDescription;return false}
    }
    private func installPracticeSnapshot(_ saved:Snapshot?,data:Data?,draft restoredDraft:PhysicalAISettings) {
        phase = .paused // Prevent reentrant guidance callbacks during cancellation.
        cancel();captureGuidance.clear();verifiedCells=nil;verifiedCameraContext=nil;verifiedSource="none";verifiedManualOrigins=[];verifiedHistoryReason=nil;appearanceAnchor=nil;verifiedAtUptime=nil;observationChallenges.removeAll();observationWeakWhiteChallenges.removeAll()
        snapshot=saved;currentSnapshotData=data;draft=restoredDraft
        timing=saved?.timing?.saved ?? PhysicalAITiming(blackToPlay:(saved?.moves.count ?? 0)%2==0)
        cells=[];referenceCells=[];lastCapturePoints=[];error=nil;practiceError=nil
        if let saved {
            refreshBoard()
            if let reason=saved.laserRecheckReason ?? saved.guidanceInterruption {laser.restoreGameFaultRequirement(reason)}
            phase=saved.ended ? .finished:.paused
        } else {phase = .idle}
        syncGuidance()
    }
    @discardableResult func start(startPaused:Bool=false)->Bool {
        cancelResumePreparation()
        if let blocker=setupPlayBlocker?() {status=blocker;return false}
        defer {syncGuidance()}
        guard snapshot?.practiceTest==nil else {status="Return from the test position before starting another game.";return false}
        guard draft.valid,!loadFailed, !hasGame || phase == .finished else {return false}
        // A first snapshot makes an idle game active unless it is already paused.
        if startPaused {phase = .paused}
        let wantsCalibration = !startPaused && draft.size == 19 && laser.enabled && laser.standbyEnabled
        cancel();timing=PhysicalAITiming();verifiedCells=nil;verifiedCameraContext=nil;verifiedSource="none";verifiedManualOrigins=[];verifiedHistoryReason=nil;appearanceAnchor=nil;verifiedAtUptime=nil;observationChallenges.removeAll();observationWeakWhiteChallenges.removeAll();error=nil
        clockEvidenceSince=uptime()
        do {
            try save(Snapshot(id:UUID(),settings:draft))
            calibrateAtStart=wantsCalibration
            if !startPaused {phase = .checking}
            if !startPaused && fastTestMode && allowsTestWorkerPrewarm && !laser.gameFaultNeedsRecheck {
                testWorker.prewarm(session:snapshot?.id,moveNumber:(snapshot?.moves.count ?? 0)+1)
            }
            status=startPaused ? "AI game saved. Resume when the empty board is ready.":"Clear the board. Waiting for a verified empty position."
            return true
        } catch {fail(error.localizedDescription);return false}
    }
    private func pauseForGuidanceFault(_ event:PhysicalLaserGuidance.HardFault) {
        if testingN11 {stopN11();return}
        guard active,laser.enabled,event.session.source=="ai",var saved=snapshot,
              event.session.session==saved.id,event.session.size==saved.settings.size else {return}
        // Freeze at detection, before process cancellation or file IO can add
        // downtime. Phase changes first prevent reentrant laser ticks pausing twice.
        phase = .paused;timing.pause(at:event.detectedAtUptime)
        saved.guidanceInterruption=event.reason
        cancel(preserveHumanClockPress:true)
        do {try save(saved)} catch {fail(error.localizedDescription);return}
        status="AI game paused after a laser interruption. History, placement and clocks are preserved. Resolve the issue, recheck the laser, then Resume."
    }
    func pause() {
        if testingN11 {stopN11();return}
        defer {syncGuidance()}
        guard active else {return}
        // Manual pause and shutdown share the fault path's timing boundary:
        // cancellation can publish requests or wait for a worker. Freeze first
        // so that work cannot charge the player or reenter an active game.
        phase = .paused;timing.pause(at:uptime())
        cancel(preserveIdleTestWorker:true,preserveAppearance:true,preserveHumanClockPress:true)
        if let s=snapshot {do {try save(s)} catch {fail(error.localizedDescription);return}}
        status="AI game paused. Resume when the board is ready."
        preparePausedGame()
    }
    func shutdown() {pause();cancelResumePreparation();humanClockPress=nil;testWorker.stop()}
    var canTakeBack: Bool {
        guard !testingN11 else {return false}
        guard let snapshot,!snapshot.ended,!snapshot.moves.isEmpty,!loadFailed else {return false}
        return active || phase == .paused
    }
    var takeBackAwaitingBoard: Bool {snapshot?.takeBackNeedsBoardCheck == true && snapshot?.ended == false}
    var canResumeAfterTakeBack: Bool {verifiedTakeBackAuthority != nil}
    private var verifiedTakeBackAuthority: PhysicalGuidanceCoordinator.TakeBackAuthority? {
        guard takeBackVerification == .ready,let saved=snapshot,let stamp=takeBackEvidence.lastCapture,
              let authority=laser.takeBackAuthority(session:.init(source:"ai",session:saved.id,size:size),capturedAt:stamp),
              authority==takeBackEvidence.authority else {return nil}
        return authority
    }

    @discardableResult func takeBack() -> Bool {
        guard canTakeBack else {return false}
        if active {pause()}
        cancelResumePreparation()
        guard phase == .paused,var saved=snapshot,let currentSnapshotData else {return false}
        let current=directory.appendingPathComponent("current.json")
        let beforeCount=saved.moves.count
        do {
            guard try Data(contentsOf:current)==currentSnapshotData else {
                throw Failure(message:"The saved game changed. Reopen it before taking back a move.")
            }
            let backup=directory.appendingPathComponent("Take Backs",isDirectory:true)
                .appendingPathComponent(UUID().uuidString,isDirectory:true)
            try FileManager.default.createDirectory(at:backup,withIntermediateDirectories:true)
            try currentSnapshotData.write(to:backup.appendingPathComponent("before.json"),options:.atomic)
            try Self.sgf(saved).write(to:backup.appendingPathComponent("before.sgf"),atomically:true,encoding:.utf8)
        } catch {
            self.error="Could not preserve the game before take-back. \(error.localizedDescription)"
            return false
        }

        saved.moves.removeLast()
        saved.pendingPlacement=false
        saved.pendingCaptureCleanup=false
        saved.captureIndication=nil
        saved.manualPlacementReceipts=saved.manualPlacementReceipts?.filter {$0.moveNumber<=saved.moves.count}
        saved.takeBackNeedsBoardCheck=true
        var stopped=timing.saved
        stopped.blackToPlay=saved.moves.count%2==0
        error=nil
        do {try save(saved,clock:stopped)}
        catch {
            if snapshot?.moves.count != beforeCount-1 {
                self.error="Could not save the take-back. \(error.localizedDescription)"
                return false
            }
            // The authoritative history is already saved. Resume retries the
            // derived SGF export. Never remove another move for this click.
            self.error="Take-back saved. Resume will retry writing the SGF. \(error.localizedDescription)"
        }
        cancelManualPlacement()
        humanClockPress=nil;clockPlacementFirstSeen.removeAll()
        verifiedCells=nil;verifiedCameraContext=nil;verifiedAtUptime=nil;verifiedSource="none"
        verifiedManualOrigins=[];verifiedHistoryReason=nil;appearanceAnchor=nil
        observationChallenges.removeAll();observationWeakWhiteChallenges.removeAll()
        takeBackAfterUptime=uptime()
        interruptObservation(reason:"take_back")
        status="Move \(beforeCount) taken back. \(turn.rawValue.capitalized) to play after the board matches."
        traceRecognition("move_taken_back",details:["removedMoveNumber":beforeCount])
        return true
    }

    func observeTakeBack(_ observation: BoardObservation,now: Double) {
        guard takeBackAwaitingBoard,phase == .paused,let saved=snapshot else {return}
        guard let stamp=observation.capturedAt,stamp>takeBackAfterUptime,(0..<1.5).contains(now-stamp),
              observation.size==size,!observation.lightingBlocked,observation.handObstructed==false,
              observation.manualPoints.isEmpty,observation.readings.count==cells.count,
              observation.readings.enumerated().allSatisfy({
                  $0.element.row==$0.offset/size && $0.element.col==$0.offset%size
              }),let authority=laser.takeBackAuthority(
                  session:.init(source:"ai",session:saved.id,size:size),capturedAt:stamp) else {
            invalidateTakeBackEvidence()
            return
        }
        let target=cells.map {Occupancy(rawValue:$0)!}
        let readings=observation.readings.map {$0.confidence>=0.8 ? $0.occupancy:.uncertain}
        if let last=takeBackEvidence.lastCapture,stamp<=last {return}
        takeBackEvidence.observe(readings:readings,target:target,authority:authority,stamp:stamp)
        let observed=readings.enumerated().map {index,reading in reading == .uncertain ? cells[index]:reading.rawValue}
        let difference:PhysicalBoardMismatch? = observed == cells ? nil:.init(expected:cells,observed:observed)
        if mismatch != difference {mismatch=difference}
        if takeBackVerification != takeBackEvidence.status {takeBackVerification=takeBackEvidence.status}
    }

    private func invalidateTakeBackEvidence() {
        takeBackEvidence = .init()
        if takeBackVerification != .waitingForCamera {takeBackVerification = .waitingForCamera}
    }
    private var hasPendingWhiteDecision:Bool {
        guard let s=snapshot,!s.ended,s.settings.humanBlack,s.pendingPlacement,
              !s.moves.isEmpty,s.moves.count%2==0,
              let p=pendingPoint,cells.indices.contains(p),cells[p]=="white",
              let decision=s.moves.last?.decisionReceivedAtUnix,decision.isFinite,decision>0 else {return false}
        return true
    }
    /// The unchanged-board assertion applies only to noncapturing White moves.
    var canManuallyConfirmPendingWhite:Bool {
        !takeBackAwaitingBoard && hasPendingWhiteDecision && [.paused,.placing].contains(phase) && lastCapturePoints.isEmpty &&
            snapshot?.pendingCaptureCleanup != true && snapshot?.captureIndication==nil
    }
    var canConfirmLaserPhysicallyOff:Bool {
        guard phase == .paused,let saved=snapshot else {return false}
        return takeBackAwaitingBoard || saved.guidanceInterruption != nil || hasPendingWhiteDecision ||
            saved.manualPlacementReceipts?.contains(where:{$0.session==saved.id})==true ||
            saved.verifiedPosition?.historyReason=="pending_target_visually_confirmed_unchanged_cells_from_game_history"
    }
    var hasManualPhysicalOff:Bool {
        guard let s=snapshot else {return false}
        return laser.hasManualPhysicalOff(session:.init(source:"ai",session:s.id,size:s.settings.size))
    }
    private var manualHistoryIdentity:String? {
        guard let s=snapshot else {return nil}
        struct History:Encodable {let session:UUID;let settings:PhysicalAISettings;let moves:[SavedMove]}
        let encoder=JSONEncoder();encoder.outputFormatting=[.sortedKeys]
        return (try? encoder.encode(History(session:s.id,settings:s.settings,moves:s.moves))).map(PhysicalAIPracticeStore.digest)
    }
    private var manualPositionIdentity:String {
        PhysicalAIPracticeStore.digest(Data((String(size)+":"+cells.joined(separator:",")).utf8))
    }
    private var reviewedManualAuthority:PhysicalGuidanceCoordinator.ManualPlacementAuthority? {
        guard canManuallyConfirmPendingWhite,let s=snapshot,let review=manualReview,
              let current=laser.manualPlacementAuthority(session:.init(source:"ai",session:s.id,size:s.settings.size),capturedAt:review.capturedAt),
              current==review else {return nil}
        return current
    }
    private func validAppearance(_ input:AppearanceFrame?,capturedAt:Double)->AppearanceFrame? {
        guard let input,input.calibration.size==size,abs(input.capturedAt-capturedAt)<0.000001,
              input.epoch==laser.frames.streamEpoch,let metadata=laser.diagnosticFrame(capturedAt:capturedAt),
              metadata.streamEpoch==input.epoch,metadata.frameID==input.frameID,
              metadata.timestampSource=="cameraPresentation" else {return nil}
        return input
    }
    private func manualCameraAuthority(capturedAt:Double)->PhysicalGuidanceCoordinator.ManualPlacementAuthority? {
        guard let s=snapshot,s.settings.humanBlack,
              let authority=laser.manualPlacementAuthority(session:.init(source:"ai",session:s.id,size:s.settings.size),capturedAt:capturedAt),
              abs(authority.capturedAt-capturedAt)<0.000001 else {return nil}
        return authority
    }
    func opticalHistoryEvidence(_ observation:BoardObservation,image:AppearanceFrame,weak:Set<Int>)
        ->(empty:Set<Int>,occupied:Set<Int>,marked:Set<Int>) {
        if let cached=opticalProofCache,cached.frameID==image.frameID,cached.epoch==image.epoch,cached.cells==cells,cached.weak==weak {
            return (cached.empty,cached.occupied,cached.marked)
        }
        var empty=Set<Int>(),occupied=Set<Int>(),marked=Set<Int>()
        for reading in observation.readings {
            let p=reading.row*size+reading.col
            guard cells.indices.contains(p),cells[p]=="empty",
                  reading.occupancy == .white || reading.occupancy == .uncertain || reading.confidence<0.8 else {continue}
            guard let surface=KnownPendingWhiteEvidence.surface(image.frame,image.calibration,at:p) else {continue}
            if surface.supportsWhite {occupied.insert(p)}
            else if (reading.occupancy == .white && reading.confidence>=0.8 || weak.contains(p)) &&
                KnownPendingWhiteEvidence.hasMarkedWhiteBody(image.frame,image.calibration,at:p) {
                occupied.insert(p)
                marked.insert(p)
            }
            if KnownPendingWhiteEvidence.supportsExposedBoard(image.frame,image.calibration,at:p) {empty.insert(p)}
        }
        opticalProofCache=(image.frameID,image.epoch,cells,weak,empty,occupied,marked)
        return (empty,occupied,marked)
    }
    private func bindAppearance(_ image:AppearanceFrame,reason:String) {
        guard let s=snapshot,let context=laser.cameraContext else {return}
        appearanceAnchor = .init(image:image.forHistory,cells:cells,session:s.id,context:context,epoch:laser.frames.streamEpoch)
        appearanceRecovery=nil;appearanceNeedsRequalification=false
        verifiedHistoryReason=reason
    }
    private func changedEmptyWhiteTarget(_ observation:BoardObservation,image:AppearanceFrame)
        ->KnownPendingWhiteEvidence.OpticalTargetWitness? {
        guard let point=pendingPoint,let anchor=appearanceAnchor,let s=snapshot,
              anchor.session==s.id,anchor.context==laser.cameraContext,anchor.epoch==laser.frames.streamEpoch,
              verifiedCameraContext==anchor.context,verifiedCells?.indices.contains(point)==true,
              verifiedCells?[point]=="empty",anchor.cells.indices.contains(point),anchor.cells[point]=="empty",
              anchor.image.capturedAt<image.capturedAt else {return nil}
        return KnownPendingWhiteEvidence.changedEmptyTarget(observation:observation,expected:cells,point:point,
            frame:image.frame,calibration:image.calibration,priorFrame:anchor.image.frame,
            priorCalibration:anchor.image.calibration,priorExpected:anchor.cells)
    }
    private func corroboratedBlackPlacement(_ observation:BoardObservation,image:AppearanceFrame)->Int? {
        guard let verifiedCells,verifiedCameraContext==laser.cameraContext,observation.manualPoints.isEmpty else {return nil}
        let additions=observation.readings.filter {reading in
            let p=reading.row*size+reading.col
            return reading.occupancy == .black && reading.confidence>=0.8 &&
                cells.indices.contains(p) && cells[p]=="empty"
        }
        guard additions.count==1,let reading=additions.first,reading.confidence>=0.94 else {return nil}
        let p=reading.row*size+reading.col
        let crossing=ImagePoint(x:Double(reading.col),y:Double(reading.row))
        guard verifiedCells[p]=="empty",!observation.coveredGridPoints.contains(p),
              (observation.footprints+observation.placementFits).contains(where:{
                  $0.row==reading.row && $0.col==reading.col &&
                      PhysicalBoardTransitionEvidence.supportsCenteredOutline($0,at:crossing)
              }),
              let surface=KnownPendingWhiteEvidence.surface(image.frame,image.calibration,at:p),
              surface.mean<=0.45*255,!KnownPendingWhiteEvidence.hasExposedRail(image.frame,image.calibration,at:p),
              let rim=OccupiedStoneOutline.fit(frame:image.frame,calibration:image.calibration,point:p,minimumContrast:0.018),
              rim.quality>=11.0/12,PhysicalBoardTransitionEvidence.supportsCenteredOutline(rim,at:crossing) else {return nil}
        return p
    }
    private func centeredBlackPlacementNearExposedCrossings(_ observation:BoardObservation,image:AppearanceFrame)->Int? {
        guard observation.handObstructed==false,!observation.lightingBlocked,observation.manualPoints.isEmpty else {return nil}
        let additions=observation.readings.filter {
            $0.occupancy == .black && $0.confidence>=0.8 && cells[$0.row*size+$0.col]=="empty"
        }
        guard additions.count==1,let reading=additions.first,reading.confidence>=0.94,
              (1..<(size-1)).contains(reading.row),(1..<(size-1)).contains(reading.col) else {return nil}
        let point=reading.row*size+reading.col
        let aliases=Set(observation.trackedAssignments.keys).union(observation.trackedAssignments.values)
        let footprints=observation.footprints+observation.placementFits
        let crossing=ImagePoint(x:Double(reading.col),y:Double(reading.row))
        guard !aliases.contains(point),!observation.coveredGridPoints.contains(point),
              !footprints.contains(where: {
                  let owner=$0.row*size+$0.col
                  return owner==point ? !PhysicalBoardTransitionEvidence.supportsCenteredOutline($0,at:crossing) :
                      $0.contains(crossing,padding:0.08)
              }),
              !observation.centeringEvidence.contains(where: {
                  $0.shape.row*size+$0.shape.col==point || $0.shape.contains(crossing,padding:0.08)
              }) else {return nil}

        var hasWeakNeighbor=false
        for row in (reading.row-1)...(reading.row+1) {
            for col in (reading.col-1)...(reading.col+1) {
                let neighbor=row*size+col
                let sample=observation.readings[neighbor]
                guard neighbor != point,cells[neighbor]=="empty",
                      sample.occupancy == .uncertain || sample.confidence<0.8 else {continue}
                let neighborCrossing=ImagePoint(x:Double(col),y:Double(row))
                guard sample.occupancy == .empty || sample.occupancy == .uncertain,
                      !aliases.contains(neighbor),!observation.coveredGridPoints.contains(neighbor),
                      !observation.centeringEvidence.contains(where: {
                          $0.shape.row*size+$0.shape.col==neighbor || $0.shape.contains(neighborCrossing,padding:0.08)
                      }),
                      !footprints.contains(where: {
                          $0.row*size+$0.col==neighbor || $0.contains(neighborCrossing,padding:0.08)
                      }),
                      KnownPendingWhiteEvidence.showsExposedCrossing(image.frame,image.calibration,at:neighbor)
                      else {return nil}
                hasWeakNeighbor=true
            }
        }
        guard hasWeakNeighbor,
              let surface=KnownPendingWhiteEvidence.surface(image.frame,image.calibration,at:point),surface.mean<=0.40*255,
              !KnownPendingWhiteEvidence.hasExposedRail(image.frame,image.calibration,at:point),
              OccupiedStoneOutline.centeredDarkRim(frame:image.frame,calibration:image.calibration,point:point) != nil else {return nil}
        return point
    }

    private func requalifyAppearance(_ image:AppearanceFrame,observation:BoardObservation)->Bool {
        guard let anchor=appearanceAnchor,anchor.epoch != image.epoch || appearanceNeedsRequalification else {return true}
        guard anchor.session==snapshot?.id,anchor.context==laser.cameraContext,
              verifiedCameraContext==anchor.context,verifiedHistoryReason != nil,
              let agreement=AppearanceAnchorRecovery.compare(previous:anchor.image.frame,
                previousGrid:anchor.image.calibration,previousCells:anchor.cells,
                current:image.frame,currentGrid:image.calibration,currentCells:cells),agreement.qualifies else {
            appearanceAnchor=nil;appearanceRecovery=nil
            traceRecognition("appearance_history_requalification_rejected")
            return false
        }
        // Existing known stones cannot contradict their labels while a broad
        // background comparison happens to agree. New objects still pass the
        // ordinary transition/strong-challenge rules after requalification.
        guard !observation.readings.contains(where:{r in
            let p=r.row*size+r.col
            guard cells.indices.contains(p),anchor.cells[p]==cells[p],cells[p] != "empty",
                  r.occupancy != .uncertain,r.confidence>=0.8,r.occupancy.rawValue != cells[p] else {return false}
            if anchor.recheckAfterEngineFailure,cells[p]=="white",r.occupancy == .empty,
               !observation.hasFreshEmptyCrossingEvidence(at:p),
               let before=HistoryAppearancePatch.sample(anchor.image.frame,anchor.image.calibration,p),
               let after=HistoryAppearancePatch.sample(image.frame,image.calibration,p),before.matches(after),
               KnownPendingWhiteEvidence.surface(anchor.image.frame,anchor.image.calibration,at:p)?.supportsWhite==true,
               KnownPendingWhiteEvidence.surface(image.frame,image.calibration,at:p)?.supportsWhite==true {return false}
            return true
        }) else {appearanceAnchor=nil;appearanceRecovery=nil;return false}
        let stamp=image.capturedAt
        if let old=appearanceRecovery,old.epoch==image.epoch,stamp>old.last,stamp-old.last<=0.6 {
            appearanceRecovery=(image.epoch,old.first,stamp,old.count+1)
        } else {appearanceRecovery=(image.epoch,stamp,stamp,1)}
        guard let recovery=appearanceRecovery,recovery.count>=3,stamp-recovery.first>=0.45 else {return false}
        // Keep the original pixels and labels. Only the comparison's authority
        // epoch changes; neither the broker nor physical-OFF proof is modified.
        appearanceAnchor?.samples=nil
        appearanceAnchor?.epoch=image.epoch;appearanceRecovery=nil;appearanceNeedsRequalification=false
        traceRecognition("appearance_history_requalified",details:["matchingPoints":agreement.matching,
            "comparedPoints":agreement.compared,"maximumGridDisplacementCells":agreement.maximumGridDisplacementCells])
        return true
    }
    /// Compare each crossing with its own last verified physical label. A
    /// changed patch at one intersection cannot revoke history elsewhere.
    private func compareVerifiedPosition(_ observation:BoardObservation,image:AppearanceFrame,
                                         exposed:Set<Int>) -> PhysicalBoardTransitionEvidence.AppearanceComparison? {
        guard let anchor=appearanceAnchor,anchor.session==snapshot?.id,anchor.context==laser.cameraContext,
              anchor.epoch==image.epoch,verifiedCameraContext==anchor.context,let verifiedCells,
              verifiedCells.count==cells.count,anchor.cells.count==cells.count else {return nil}
        var result=PhysicalBoardTransitionEvidence.AppearanceComparison()
        let shapes=observation.footprints+observation.placementFits
        let challengedWhiteFits=Dictionary(grouping:shapes.filter {shape in
            (0..<size).contains(shape.row) && (0..<size).contains(shape.col) && shape.quality>=0.90 &&
                observationChallenges.contains(shape.row*size+shape.col) &&
                max(abs(shape.center.x-Double(shape.col)),abs(shape.center.y-Double(shape.row)))>=0.30
        },by:{$0.row*size+$0.col})
        for reading in observation.readings {
            let point=reading.row*size+reading.col
            guard cells.indices.contains(point),anchor.cells[point]==verifiedCells[point] else {continue}
            let prior=verifiedCells[point]
            if prior=="empty",cells[point]=="empty",reading.occupancy == .empty,reading.confidence>=0.8,
               !observationWeakWhiteChallenges.contains(point) {continue}
            guard let before=anchor.samples?.patch(anchor.image,point) ??
                    HistoryAppearancePatch.sample(anchor.image.frame,anchor.image.calibration,point),
                  let after=HistoryAppearancePatch.sample(image.frame,image.calibration,point) else {continue}
            let matches=before.matches(after)
            func hasLocalChange(toward color:Occupancy?=nil) -> Bool {
                guard !matches, before.hasCoherentChange(to:after,toward:color) else {return false}
                let shift=HistoryAppearancePatch.surroundingBrightnessShift(previous:anchor.image.frame,
                    previousGrid:anchor.image.calibration,current:image.frame,currentGrid:image.calibration,point:point)
                return before.hasCoherentChange(to:after,surroundingShift:shift,toward:color)
            }
            if prior=="empty" {
                if !matches && reading.occupancy.stone != nil && reading.confidence>=0.94 {
                    result.changedTargets.insert(point)
                }
                // The predicted board already contains a pending AI move.
                // Compare it against the last *physical* position as well.
                if matches {result.matchedEmpty.insert(point)}
                else if reading.occupancy.stone != nil,reading.confidence>=0.8,
                        anchor.image.capturedAt<image.capturedAt,hasLocalChange(toward:reading.occupancy) {
                    result.stoneChanges.insert(point)
                }
                guard cells[point]=="empty" else {continue}
                if matches || exposed.contains(point) {
                    result.supportedEmpty.insert(point)
                } else if reading.occupancy == .uncertain || reading.confidence<0.8 {
                    // A real local surface change can be an unclassified extra
                    // stone. A noisy label alone gives no such evidence.
                    if hasLocalChange() {result.possibleChanges.insert(point)}
                }
                // A shared printed rail distinguishes a restored crossing
                // from a classifier that simply stopped seeing an object.
                if observationChallenges.contains(point),matches,anchor.image.capturedAt<image.capturedAt,
                   point != pendingPoint,observation.manualPoints.isEmpty,
                   observation.handObstructed==false,!observation.lightingBlocked,
                   reading.occupancy == .uncertain || (reading.occupancy == .empty && reading.confidence<0.8),
                   KnownPendingWhiteEvidence.supportsRestoredCrossing(previous:anchor.image.frame,
                       previousGrid:anchor.image.calibration,current:image.frame,
                       currentGrid:image.calibration,at:point) {
                    result.emptyRestorationCandidates.insert(point)
                }
            } else if prior==cells[point] {
                if prior=="white",matches {
                    if reading.occupancy == .empty || reading.occupancy == .uncertain {
                        if KnownPendingWhiteEvidence.surface(image.frame,image.calibration,at:point)?.supportsWhite==true &&
                            KnownPendingWhiteEvidence.surface(anchor.image.frame,anchor.image.calibration,at:point)?.supportsWhite==true {
                            result.matchedWhiteSurface.insert(point)
                        }
                    } else if reading.occupancy == .white,reading.confidence>=0.95,
                              let fits=challengedWhiteFits[point],fits.contains(where:{shape in
                                  KnownPendingWhiteEvidence.surface(image.frame,image.calibration,at:shape.center)?.supportsWhite==true &&
                                  KnownPendingWhiteEvidence.surface(anchor.image.frame,anchor.image.calibration,at:shape.center)?.supportsWhite==true
                              }) {
                        // Sample the actual dome in both images. A disk near
                        // the rim of its intersection can leave wood inside a
                        // crossing-centered stencil. Geometry is checked again
                        // by the reconciler before this can clear a challenge.
                        result.matchedWhiteSurface.insert(point)
                    }
                }
                guard hasLocalChange() else {continue}
                // Check a possible disappearance even if the classifier repeats
                // the old color. A centered outline at this point corroborates it.
                let center=ImagePoint(x:Double(reading.col),y:Double(reading.row))
                let corroborated=reading.occupancy.rawValue==prior && reading.confidence>=0.8 &&
                    shapes.contains { $0.row==reading.row && $0.col==reading.col &&
                        PhysicalBoardTransitionEvidence.supportsCenteredOutline($0,at:center) }
                if !corroborated {result.possibleChanges.insert(point)}
            }
        }
        return result
    }
    private func exposedCornerBesideAcceptedBlack(_ point:Int,observation:BoardObservation,
                                                    verified:[String],image:AppearanceFrame)->Bool {
        let row=point/size,col=point%size,end=size-1
        guard size>2,(row==0 || row==end),(col==0 || col==end) else {return false}
        let insideRow=row+(row==0 ? 1:-1),insideCol=col+(col==0 ? 1:-1)
        let neighbors=[insideRow*size+col,row*size+insideCol]
        return neighbors.allSatisfy {p in
            let reading=observation.readings[p]
            return cells[p]=="black" && verified[p]=="black" &&
                reading.occupancy == .black && reading.confidence>=0.8
        } && KnownPendingWhiteEvidence.showsExposedCorner(image.frame,image.calibration,at:point)
    }

    /// A dark, unclassified change beside a lost Black reading can be
    /// displacement between intersections. Without a prior image, require
    /// both local signals before withholding the saved empty label.
    private func possibleBlackDisplacements(_ observation:BoardObservation,verified:[String],
                                            image:AppearanceFrame)->Set<Int> {
        Set(observation.readings.compactMap {reading -> Int? in
            let p=reading.row*size+reading.col
            guard reading.occupancy == .uncertain,reading.delta < -0.25,
                  cells[p]=="empty",verified[p]=="empty" else {return nil}
            let row=reading.row,col=reading.col
            let neighbors=[(row-1,col),(row+1,col),(row,col-1),(row,col+1)]
            guard neighbors.contains(where: {r,c in
                guard (0..<size).contains(r),(0..<size).contains(c) else {return false}
                let q=r*size+c
                return cells[q]=="black" && verified[q]=="black" && observation.readings[q].occupancy == .uncertain
            }), !KnownPendingWhiteEvidence.showsExposedCrossing(image.frame,image.calibration,at:p) else {return nil}
            return p
        })
    }

    private func stableRestoredCrossings(_ points:Set<Int>,image:AppearanceFrame?) -> Set<Int> {
        guard let image else {emptyRestorationWitnesses.removeAll();return []}
        emptyRestorationWitnesses=emptyRestorationWitnesses.filter {points.contains($0.key)}
        let stamp=image.capturedAt
        var restored=Set<Int>()
        for point in points {
            if var old=emptyRestorationWitnesses[point],old.epoch==image.epoch,
               stamp>=old.last,stamp-old.last<=0.6 {
                if stamp>old.last {old.last=stamp;old.count+=1;emptyRestorationWitnesses[point]=old}
                if old.count>=3,old.last-old.first>=0.45 {restored.insert(point)}
            } else {
                emptyRestorationWitnesses[point]=(image.epoch,stamp,stamp,1)
            }
        }
        return restored
    }
    private func reviewManualPlacement(_ observation:BoardObservation,now:Double,appearance:AppearanceFrame?) {
        manualReview=nil;manualReviewAppearance=nil
        defer {
            let available=manualReview != nil
            if manualPlacementAvailable != available {manualPlacementAvailable=available}
        }
        guard canManuallyConfirmPendingWhite,let s=snapshot,
              let authority=laser.manualPlacementAuthority(session:.init(source:"ai",session:s.id,size:s.settings.size),capturedAt:observation.capturedAt),
              observation.capturedAt.map({abs($0-authority.capturedAt)<0.000001})==true,
              now.isFinite,(0..<1.5).contains(now-authority.capturedAt),
              observation.size==size,observation.handObstructed==false,!observation.lightingBlocked,
              observation.manualPoints.isEmpty else {return}
        if manualReviewContext != authority.context || manualReviewEpoch != authority.epoch {
            manualReviewChallenges.removeAll();manualReviewWeakWhiteChallenges.removeAll();manualReviewContext=authority.context;manualReviewEpoch=authority.epoch
        }
        // Counterfactual reconciliation tests contradictions against what the
        // user would assert. It does not make these labels camera evidence.
        let image=validAppearance(appearance,capturedAt:authority.capturedAt)
        let proof=image.map {opticalHistoryEvidence(observation,image:$0,weak:manualReviewChallenges)}
        let evidence=PhysicalBoardTransitionEvidence.reconcile(observation:observation,expected:cells,
            accepted:cells,pendingPoint:pendingPoint,expectedPlacementColor:.white,quarantined:manualReviewChallenges,
            weakWhiteChallenges:manualReviewWeakWhiteChallenges,
            retainedEmpty:proof.map {.init(points:$0.empty,source:.explicitUserReview)},
            independentlyOccupied:proof?.occupied ?? [])
        guard evidence.valid else {return}
        manualReviewChallenges=evidence.challengePoints;manualReviewWeakWhiteChallenges=evidence.weakWhiteChallengePoints
        // UNKNOWN alone is allowed by the explicit unchanged-rest assertion.
        // Positive contradictions and independently located objects are not.
        guard evidence.changedPoints.isEmpty,evidence.challengePoints.isEmpty else {return}
        manualReview=authority;manualReviewAppearance=image?.forHistory
    }
    private func manualOfferMatches(_ offer:ManualPlacementOffer,orientation:Int)->Bool {
        guard canManuallyConfirmPendingWhite,let s=snapshot,
              let authority=laser.manualPhysicalOffScope(session:.init(source:"ai",session:s.id,size:s.settings.size)) else {return false}
        return offer.generation==generation && offer.session==s.id && offer.moveNumber==s.moves.count &&
            offer.point==pendingPoint && offer.decisionReceivedAtUnix==s.moves.last?.decisionReceivedAtUnix &&
            offer.historyIdentity==manualHistoryIdentity && offer.expectedPositionIdentity==manualPositionIdentity &&
            offer.phase==phase.rawValue && offer.orientation==orientation &&
            offer.cameraContext==authority.context && offer.streamEpoch==authority.epoch &&
            offer.physicalOffConfirmationID==authority.confirmationID
    }
    @discardableResult func beginManualPlacement(orientation:Int)->ManualPlacementOffer? {
        cancelResumePreparation()
        cancelManualPlacement()
        guard let s=snapshot,let p=pendingPoint,let decision=s.moves.last?.decisionReceivedAtUnix,
              let history=manualHistoryIdentity,let authority=reviewedManualAuthority else {
            if canManuallyConfirmPendingWhite {status="Waiting for a fresh clear board view before confirming placement."}
            return nil
        }
        let offer=ManualPlacementOffer(id:UUID(),generation:generation,session:s.id,moveNumber:s.moves.count,
            point:p,decisionReceivedAtUnix:decision,historyIdentity:history,expectedPositionIdentity:manualPositionIdentity,
            phase:phase.rawValue,openingFrameID:authority.frameID,openingCapturedAt:authority.capturedAt,orientation:orientation,cameraContext:authority.context,streamEpoch:authority.epoch,
            physicalOffConfirmationID:authority.confirmationID)
        manualPlacementOffer=offer;return offer
    }
    func cancelManualPlacement() {if manualPlacementOffer != nil {manualPlacementOffer=nil}}
    @discardableResult func confirmManualPlacement(_ offer:ManualPlacementOffer,orientation:Int)->Bool {
        cancelResumePreparation()
        defer {syncGuidance()}
        guard manualPlacementOffer==offer,manualOfferMatches(offer,orientation:orientation),
              let authority=reviewedManualAuthority,authority.frameID>=offer.openingFrameID,
              authority.capturedAt>=offer.openingCapturedAt,var saved=snapshot else {
            cancelManualPlacement()
            if canManuallyConfirmPendingWhite {status="Placement confirmation was not saved. Review the current clear board view and try again."}
            return false
        }
        cancelManualPlacement() // Consume the one-shot token before any persistence or callback.
        let receipt=ManualPlacementReceipt(id:offer.id,assertionKind:"pending_white_placed_other_stones_unchanged",
            session:offer.session,moveNumber:offer.moveNumber,point:offer.point,decisionReceivedAtUnix:offer.decisionReceivedAtUnix,
            historyIdentity:offer.historyIdentity,expectedPositionIdentity:offer.expectedPositionIdentity,
            confirmedAtUnix:wallTime(),cameraContext:offer.cameraContext,streamEpoch:offer.streamEpoch,
            physicalOffConfirmationID:offer.physicalOffConfirmationID)
        let oldCells=verifiedCells,oldContext=verifiedCameraContext,oldSource=verifiedSource
        let oldAt=verifiedAtUptime,oldOrigins=verifiedManualOrigins,oldReason=verifiedHistoryReason
        let oldAnchor=appearanceAnchor
        let acceptedPointTarget=acceptedPendingPointTarget()
        verifiedCells=cells;verifiedCameraContext=offer.cameraContext;verifiedSource="user_asserted_expected_position"
        verifiedAtUptime=nil;verifiedManualOrigins.append(receipt);verifiedHistoryReason="user_asserted_expected_position"
        if let image=manualReviewAppearance {bindAppearance(image,reason:verifiedHistoryReason!)}
        saved.manualPlacementReceipts=(saved.manualPlacementReceipts ?? [])+[receipt]
        saved.pendingPlacement=false
        do {try save(saved)} catch {
            // current.json commits before the derived SGF export. Never roll
            // back a receipt already durably accepted, or retry it as a move.
            if snapshot?.manualPlacementReceipts?.contains(where:{$0.id==receipt.id}) != true {
                verifiedCells=oldCells;verifiedCameraContext=oldContext;verifiedSource=oldSource
                verifiedAtUptime=oldAt;verifiedManualOrigins=oldOrigins;verifiedHistoryReason=oldReason;appearanceAnchor=oldAnchor
            }
            fail(error.localizedDescription);return false
        }
        if let acceptedPointTarget {laser.confirmAcceptedPoint(acceptedPointTarget)}
        observationChallenges.removeAll();observationWeakWhiteChallenges.removeAll();manualReviewChallenges.removeAll();manualReviewWeakWhiteChallenges.removeAll();mismatch=nil
        interruptObservation();manualReview=nil;if manualPlacementAvailable {manualPlacementAvailable=false}
        if phase == .paused {status="White placement and unchanged board confirmed by you. Game remains paused."}
        else {advance(at:uptime())}
        traceRecognition("user_confirmed_pending_white",details:["receiptID":receipt.id.uuidString,"assertionKind":receipt.assertionKind])
        return true
    }
    func confirmLaserPhysicallyOff() {
        cancelResumePreparation()
        guard canConfirmLaserPhysicallyOff,let saved=snapshot else {return}
        laser.setEnabled(false) // User confirmation is distinct from a driver OFF receipt.
        if laser.canConfirmPhysicalOffWithCamera(),
           laser.confirmPhysicalLaserOff(session:.init(source:"ai",session:saved.id,size:saved.settings.size)) {
            status="Laser power-off confirmed by you. Waiting for a new clear camera frame before Resume; driver OFF remains unconfirmed."
        } else {status="Wait for a fresh, clear camera view, then choose Continue without laser again. The game remains paused."}
    }
    func resume() {
        guard !testingN11 else {return}
        cancelResumePreparation()
        if let blocker=setupPlayBlocker?() {status=blocker;return}
        defer {syncGuidance()}
        guard var s=snapshot,[.paused,.failed].contains(phase),!loadFailed else {return}
        let takeBackAuthority:PhysicalGuidanceCoordinator.TakeBackAuthority?
        if takeBackAwaitingBoard {
            guard let authority=verifiedTakeBackAuthority else {
                invalidateTakeBackEvidence()
                status="Match the physical board to the game and wait for the camera before resuming."
                return
            }
            takeBackAuthority=authority
        } else {takeBackAuthority=nil}
        if s.guidanceInterruption != nil,!laser.readyToResumeFaultPausedGame(session:s.id) {
            status="AI game remains paused. Resolve and recheck the laser before Resume, or explicitly continue without laser guidance."
            return
        }
        let preserveIdle = phase == .paused && s.guidanceInterruption == nil
        s.guidanceInterruption=nil
        cancel(preserveIdleTestWorker:preserveIdle,preserveAppearance:true,preserveHumanClockPress:phase == .paused);error=nil
        if let takeBackAuthority {
            verifiedCells=cells;verifiedCameraContext=takeBackAuthority.context;verifiedSource="camera_verified_take_back"
            verifiedManualOrigins=s.manualPlacementReceipts ?? []
            verifiedHistoryReason="camera_verified_take_back"
            s.takeBackNeedsBoardCheck=nil
        }
        if s.moves.count>=2,s.moves.suffix(2).allSatisfy({$0.point == nil}) {s.ended=true}
        if s.pendingCaptureCleanup == true,lastCapturePoints.count<2 {s.pendingCaptureCleanup=false}
        clockEvidenceSince=uptime()
        if !s.ended,s.pendingPlacement,!captureCleanupPending,resumeAfterRecalibration?() != true {
            timing.resume(at:clockEvidenceSince)
        }
        do {
            try save(s);phase=s.ended ? .finished:s.pendingPlacement ? .placing:.checking
            status=s.ended ? "Both players passed. Game saved; no score has been agreed.":"Match the physical board to the saved position."
            if !s.ended && fastTestMode && allowsTestWorkerPrewarm && !laser.gameFaultNeedsRecheck {
                testWorker.prewarm(session:s.id,moveNumber:s.moves.count+1)
            }
        }
        catch {
            if takeBackAuthority != nil {
                self.error="Could not finish resuming after Take Back. \(error.localizedDescription)"
                status="AI game remains paused."
            } else {fail(error.localizedDescription)}
        }
    }
    func finish(resign: Bool = false) {
        guard !testingN11 else {return}
        cancelResumePreparation()
        defer {syncGuidance()}
        guard var s=snapshot,!s.ended else {return}
        cancel();timing.pause(at:uptime());s.ended=true;s.pendingPlacement=false;s.pendingCaptureCleanup=false;s.captureIndication=nil
        s.takeBackNeedsBoardCheck=nil
        if resign {s.result=human == .black ? "W+R":"B+R"}
        do {try save(s);phase = .finished;status=resign ? "You resigned. SGF saved.":"Game ended. SGF saved without an agreed score."}
        catch {fail(error.localizedDescription)}
    }
    func interruptObservation(reason:String="state_reset",preserveGuidance:Bool=false) {
        if testingN11 {n11WaitingForDarkFrame = reason=="camera_waiting_for_dark_evidence"}
        cancelResumePreparation()
        invalidateTakeBackEvidence()
        resetBoardWitness(reason:reason,preserveGuidance:preserveGuidance)
        emptyRestorationWitnesses.removeAll()
    }
    private func resetBoardWitness(reason:String,preserveGuidance:Bool) {
        appearanceRecovery=nil
        if reason=="manual_corrections" {
            humanClockPress=nil;clockPlacementFirstSeen.removeAll();clockUnchangedAt=uptime()
        }
        if appearanceAnchor != nil,["camera_alignment_rejected","camera_waiting_for_dark_evidence"].contains(reason) {
            appearanceNeedsRequalification=true
        }
        if ["manual_corrections","camera_hand_obstruction","camera_waiting_for_dark_evidence","camera_alignment_rejected",
            "hand_or_unknown_hand","lighting_blocked","invalid_or_stale_frame"].contains(reason) {
            manualReview=nil;if manualPlacementAvailable {manualPlacementAvailable=false}
            if reason=="manual_corrections" {cancelManualPlacement()}
        }
        if ["hand_or_unknown_hand","waiting_for_dark_laser_evidence","invalid_or_stale_frame","lighting_blocked","manual_corrections",
            "camera_hand_obstruction","camera_waiting_for_dark_evidence","camera_alignment_rejected"].contains(reason) {clearCheckingProgress()}
        clearIllegalMoveWarning()
        if reason != "state_reset" {centeringWitness=nil}
        if reason != "waiting_for_dark_laser_evidence" && reason != "state_reset" {clearCentering()}
        // Illuminated/buffered frames are deliberately not new capture evidence;
        // retain the selected operation until hand/positive-removal OFF occurs.
        if reason != "waiting_for_dark_laser_evidence" {captureGuidance.invalidate(after:uptime())}
        if active {traceRecognition(reason,details:["witnessesBeforeReset":witnesses])}
        witness=nil;witnessCameraContext=nil;witnessStreamEpoch=nil;witnesses=0;lastFrame=nil;lastMatch=nil
        if !takeBackAwaitingBoard || reason=="take_back" {mismatch=nil}
        if !preserveGuidance {laser.resetHandRecoveryEvidence()}
    }
    func noteHandClearanceStall(_ evidence:HandOutlineTracker.StallEvidence,calibration:BoardCalibration) {
        guard let snapshot else {return}
        recognitionTrace?.recordHandStall(evidence,calibration:calibration,session:snapshot.id,
            moveNumber:snapshot.moves.count,atUnix:wallTime())
        traceRecognition("hand_clearance_delayed",details:["seconds":evidence.disagreementSeconds,
            "edge":evidence.result.edge ?? -1,"outlineReason":evidence.result.reason])
    }
    private func traceRecognition(_ reason:String,details:[String:Any]=[:]) {
        var event=details
        event["atUnix"]=wallTime();event["reason"]=reason;event["phase"]=phase.rawValue
        event["moveNumber"]=snapshot?.moves.count;event["session"]=snapshot?.id.uuidString
        recognitionTrace?.record(event)
    }
    private func clearCheckingProgress() {
        checkingProgress.reset()
        if checkingHelp != nil {checkingHelp=nil}
    }
    private func updateCheckingProgress(outcome:String,points:[Int],locatedStone:Bool,capturedAt:Double,now:Double) {
        guard active,let snapshot else {clearCheckingProgress();return}
        let reason:PhysicalAICheckingProgress.Reason
        switch outcome {
        case "uncertain_required_intersection":reason = .requiredIntersections
        case "ambiguous_new_stone":reason = locatedStone ? .neighboringIntersections:.ambiguousPlacement
        case "waiting_for_stable_position":reason = .stablePosition
        case "position_mismatch":reason = .positionMismatch
        case "duplicate_frame":return
        default:clearCheckingProgress();return
        }
        // Checking covers startup/resume. During either player's placement,
        // explain only observed ambiguity and its subsequent confirmation wait.
        guard phase == .checking || (phase == .human || phase == .placing) &&
                (reason == .ambiguousPlacement || reason == .neighboringIntersections || checkingProgress.followsAmbiguousPlacement) else {
            clearCheckingProgress();return
        }
        let scope="\(snapshot.id)/\(snapshot.moves.count)/\(generation)/\(laser.cameraContext ?? "unknown")/\(laser.frames.streamEpoch)"
        let help=checkingProgress.observe(scope:scope,reason:reason,points:points,size:size,
            emptyGame:phase == .checking && snapshot.moves.isEmpty,capturedAt:capturedAt,now:now)
        if checkingHelp != help {checkingHelp=help}
    }
    private func clearCentering() {centeringStone=nil;centeringTarget=nil;centeringWitness=nil}
    private var humanClockPressIsCurrent:Bool {
        guard let press=humanClockPress,let snapshot,!press.contradicted else {return false}
        return press.session==snapshot.id && press.moveCount==snapshot.moves.count &&
            press.context==laser.cameraContext && press.epoch==laser.frames.streamEpoch &&
            !handClock.entered(after:press.observedAt)
    }
    // Shared by direct acceptance and the evidence saved across a pause.
    private func supportedDeparture(since start:Double,through stamp:Double,epoch:UUID,context:String?)->ClockPressEstimate? {
        guard let exit=handClock.withdrawal(since:start,through:stamp,epoch:epoch,context:context),
              laser.permitsDeparture(exit,through:stamp,epoch:epoch,context:context) else{return nil}
        return exit
    }
    private func observeHumanClockPress(_ transition:PhysicalBoardTransitionEvidence.Result,stamp:Double) {
        guard let snapshot,turn==human,[.human,.checking,.placing].contains(phase),
              let context=laser.cameraContext else {return}
        if transition.changedPoints.isEmpty && transition.unresolvedPoints.isEmpty && !transition.freshPoints.isEmpty {
            clockUnchangedAt=stamp
        }
        let added=transition.candidatePoints.filter {cells[$0]=="empty"}
        for point in added where transition.uniquelyLocatedPoints.contains(point) && transition.freshPoints.contains(point) {
            if clockPlacementFirstSeen[point]==nil {clockPlacementFirstSeen[point]=stamp}
        }
        if let press=humanClockPress {
            // A later visit, an observed vacancy or a competing change breaks the
            // link. Wait for an unchanged board or a new turn before binding again.
            if !humanClockPressIsCurrent || transition.ambiguousPoints.contains(press.point) ||
                (transition.freshPoints.contains(press.point) && transition.values[press.point] != human.rawValue) ||
                !transition.changedPoints.allSatisfy({ $0==press.point ||
                    (press.captures.contains($0) && transition.values[$0]=="empty") }) {
                humanClockPress?.contradicted=true
            }
            return
        }
        guard let anchor=timing.anchor else {return}
        let epoch=laser.frames.streamEpoch
        guard let exit=supportedDeparture(since:max(clockEvidenceSince,anchor),through:stamp,epoch:epoch,context:context),
              let upper=exit.observedUpper,upper>clockUnchangedAt,stamp-upper<=AIHandClock.maximumEvidenceGap else {return}
        guard added.count==1,let point=added.first,transition.uniquelyLocatedPoints.contains(point),
              transition.freshPoints.contains(point),transition.values[point]==human.rawValue,
              let firstSeen=clockPlacementFirstSeen[point],firstSeen>=upper else {return}
        if let pendingPoint {
            guard transition.earlyReplyPoints.contains(point),transition.freshPoints.contains(pendingPoint),
                  transition.values[pendingPoint]==cells[pendingPoint],
                  lastCapturePoints.allSatisfy({transition.freshPoints.contains($0) && transition.values[$0]=="empty"}) else {return}
        }
        let trial=player()
        guard trial.tryPlayMove(color:human,x:point%size,y:point/size)==nil else {return}
        let after=trial.board.grid.flatMap{$0}
        let captures=Set(cells.indices.filter {cells[$0] != "empty" && after[$0]==nil})
        guard transition.changedPoints.allSatisfy({ $0==point ||
            (captures.contains($0) && transition.values[$0]=="empty") }) else {return}
        humanClockPress=HumanClockPress(point:point,captures:captures,session:snapshot.id,moveCount:snapshot.moves.count,
            context:context,epoch:epoch,estimate:exit,observedAt:stamp,elapsed:timing.elapsed(black:human == .black,at:exit.time))
    }
    private func cancel(preserveIdleTestWorker:Bool=false,preserveAppearance:Bool=false,preserveHumanClockPress:Bool=false) {
        cancelResumePreparation()
        if !preserveHumanClockPress || !humanClockPressIsCurrent {humanClockPress=nil}
        if !preserveHumanClockPress {clockPlacementFirstSeen.removeAll();clockUnchangedAt = -Double.infinity}
        let keep=preserveAppearance && appearanceAnchor?.context==laser.cameraContext && appearanceAnchor?.session==snapshot?.id
        let wasCurrent=keep && appearanceAnchor?.epoch==laser.frames.streamEpoch
        if !keep {appearanceAnchor=nil}
        appearanceRecovery=nil
        manualReviewAppearance=nil
        cancelManualPlacement();manualReview=nil;if manualPlacementAvailable {manualPlacementAvailable=false}
        manualReviewChallenges.removeAll();manualReviewWeakWhiteChallenges.removeAll();manualReviewContext=nil;manualReviewEpoch=nil
        clearCheckingProgress()
        calibrateAtStart=false
        calibrationTarget=nil
        laser.setPlaySession(nil);captureGuidance.invalidate(dropPlacement:true,after:uptime());clearCentering()
        generation=UUID();task?.cancel();task=nil
        if preserveIdleTestWorker && fastTestMode {testWorker.cancelKeepingIdle()} else {testWorker.stop()}
        laser.setTarget(nil);laser.clearAlignmentPreparation();laser.invalidateCamera();interruptObservation()
        if wasCurrent {appearanceAnchor?.epoch=laser.frames.streamEpoch}
        if let press=humanClockPress,press.context==laser.cameraContext {
            humanClockPress?.epoch=laser.frames.streamEpoch
            humanClockPress?.crossedPause=true
        }
    }
    // Adjustment is a cue about a newly observed disk, never an assignment.
    // Require two plausible, unresolved neighboring crossings on accepted empty wood.
    private func observeCentering(_ observation:BoardObservation,ambiguous:Set<Int>,
                                  neighbors:[Int:[Int]],stamp:Double,now:Double) {
        guard centeringEnabled,laser.enabled,active,turn==human,[.human,.checking].contains(phase),
              pendingPoint==nil,!captureCleanupPending,!captureGuidance.pending,
              let snapshot,!snapshot.pendingPlacement,neighbors.isEmpty,
              observation.handObstructed==false,!observation.lightingBlocked,
              observation.manualPoints.isEmpty,observation.capturedAt==stamp,
              (0..<0.25).contains(now-stamp),let context=laser.cameraContext,
              let disk=Self.adjustmentDisk(observation,cells:cells,color:human.rawValue,ambiguous:ambiguous)
        else {clearCentering();return}
        let scope="\(snapshot.id)/\(snapshot.moves.count)/\(context)/\(laser.frames.streamEpoch)"
        let center=disk.shape.center
        if let aim=centeringStone,hypot(aim.x-center.x,aim.y-center.y)>=0.08 {
            clearCentering()
            return
        }
        if let old=centeringWitness,old.scope==scope,
           hypot(old.center.x-center.x,old.center.y-center.y)<0.08,
           stamp>old.last,stamp-old.last<=0.5 {
            centeringWitness=(scope,old.center,old.first,stamp,old.count+1)
        } else {
            clearCentering()
            centeringWitness=(scope,center,stamp,stamp,1)
        }
        guard let witness=centeringWitness,witness.count>=3,stamp-witness.first>=0.45 else {return}
        if centeringTarget==nil {
            // A lost reply, occlusion or another frame cannot start a second burst.
            guard adjustmentOffered != scope else {return}
            adjustmentOffered=scope
            centeringStone=center
            centeringTarget = .init(source:"ai",session:snapshot.id,moveNumber:snapshot.moves.count+1,size:size,
                row:Int(floor(center.y)),col:Int(floor(center.x)),black:disk.color == .black,
                decisionReceivedAtUnix:wallTime(),purpose:"adjustment",stoneCenter:center)
            syncGuidance()
        }
        laser.verifyCenteringTarget(capturedAt:stamp,now:now)
    }

    static func adjustmentDisk(_ observation:BoardObservation,cells:[String],color:String,
                               ambiguous:Set<Int>)->StoneCenteringEvidence? {
        let size=observation.size
        guard [9,13,19].contains(size),cells.count==size*size,
              observation.readings.count==cells.count,
              let disk=observation.centeringEvidence.max(by:{$0.shape.quality<$1.shape.quality}),
              disk.color.rawValue==color,disk.color.stone != nil else {return nil}
        let c=disk.shape.center
        guard c.x.isFinite,c.y.isFinite,(0...Double(size-1)).contains(c.x),
              (0...Double(size-1)).contains(c.y) else {return nil}
        // Multiple fits may describe one disk. A second physical candidate vetoes the cue.
        for fit in observation.centeringEvidence {
            let f=fit.shape
            guard fit.color==disk.color,(0.94...1).contains(f.quality),
                  (0.36...0.65).contains(f.radiusCol),(0.33...0.65).contains(f.radiusRow),
                  hypot(c.x-f.center.x,c.y-f.center.y)<0.08,
                  abs(f.radiusCol-disk.shape.radiusCol)<0.08,abs(f.radiusRow-disk.shape.radiusRow)<0.08
            else {return nil}
        }
        var candidates=[Int]()
        for (i,r) in observation.readings.enumerated() {
            guard r.row==i/size,r.col==i%size else {return nil}
            let distance=hypot(c.x-Double(r.col),c.y-Double(r.row))
            if cells[i] != "empty" {
                guard distance>0.85,r.occupancy.rawValue==cells[i] else {return nil}
            } else if distance<0.68 && (r.occupancy == .uncertain ||
                      (ambiguous.contains(i) && r.occupancy==disk.color)) {
                candidates.append(i)
            } else if r.occupancy != .empty || ambiguous.contains(i) {return nil}
        }
        guard candidates.count==2 else {return nil}
        let a=candidates[0],b=candidates[1]
        guard abs(a/size-b/size)+abs(a%size-b%size)==1,
              abs(hypot(c.x-Double(a%size),c.y-Double(a/size)) -
                  hypot(c.x-Double(b%size),c.y-Double(b/size)))<=0.25 else {return nil}
        return disk
    }
    private var currentIllegalMoveContext: String {
        "\(snapshot?.id.uuidString ?? "none")/\(snapshot?.moves.count ?? 0)/\(snapshot?.settings.rules ?? "none")/\(generation)/\(laser.cameraContext ?? "board-only")/\(laser.frames.streamEpoch)"
    }
    private func clearIllegalMoveWarning() {
        illegalMoveTracker.clear();illegalMoveContext=nil;illegalMovePlayer=nil
        if illegalMoveWarning != nil {
            illegalMoveWarning=nil;mismatch=nil
            status="Checking the physical board."
        }
    }
    /// This diagnostic uses raw positive readings and never changes legal-move
    /// acceptance. In particular, suicide does not pass the legal candidate filter.
    private func observeIllegalMove(_ observation:BoardObservation,ambiguous:Set<Int>,stamp:Double,now:Double)->PhysicalIllegalMoveWarning.Candidate? {
        let acceptsAttempt=phase == .human || (phase == .checking && snapshot?.moves.isEmpty == false)
        guard acceptsAttempt,turn==human,pendingPoint==nil,let snapshot,!snapshot.pendingPlacement,
              observation.capturedAt != nil,observation.manualPoints.isEmpty,ambiguous.isEmpty,
              observation.readings.allSatisfy({$0.occupancy != .uncertain && $0.confidence>=0.8}) else {
            clearIllegalMoveWarning();return nil
        }
        let added=observation.readings.filter {cells[$0.row*size+$0.col]=="empty" && $0.occupancy.rawValue==human.rawValue}
        guard added.count==1,let point=added.first.map({$0.row*size+$0.col}),
              captureGuidance.permitsReply(at:point) else {clearIllegalMoveWarning();return nil}
        var raw=Array<String?>(repeating:nil,count:cells.count),confidence=Array(repeating:0.0,count:cells.count)
        for reading in observation.readings {
            let p=reading.row*size+reading.col;raw[p]=reading.occupancy.rawValue;confidence[p]=reading.confidence
        }
        let context=currentIllegalMoveContext;illegalMoveContext=context
        if illegalMovePlayer==nil {illegalMovePlayer=player()}
        guard let diagnosticPlayer=illegalMovePlayer else {return nil}
        // consume's admission above already established clear, calibrated,
        // dark-safe input; this tracker independently requires unique fresh stamps.
        let candidate=illegalMoveTracker.observe(player:diagnosticPlayer,context:context,human:human,
            acceptsHumanAttempt:true,pendingAIPlacement:false,
            evidence:.init(frameID:String(stamp.bitPattern),capturedAt:stamp,cells:raw,confidence:confidence,
                           ambiguous:ambiguous,hand:observation.handObstructed,aligned:true,confirmedDark:true),
            now:now,permitsReply:{[captureGuidance] in captureGuidance.permitsReply(at:$0)})
        if candidate==nil,illegalMoveWarning != nil {illegalMoveWarning=nil;mismatch=nil;status="Checking the physical board."}
        illegalMoveWarning=candidate
        return candidate
    }
    private func fail(_ message:String,preserveVerifiedBoard:Bool=false) {
        phase = .failed
        timing.pause(at:uptime())
        cancel(preserveAppearance:preserveVerifiedBoard)
        if preserveVerifiedBoard,appearanceAnchor != nil {
            appearanceAnchor?.recheckAfterEngineFailure=true
            appearanceNeedsRequalification=true
        }
        error=message;status="AI game paused. Resolve the issue, then Retry."
        guard preserveVerifiedBoard,let saved=snapshot else {return}
        // A failed search ends the engine clock at detection. Save through the
        // normal game path so a restart uses the same paused balance as Retry.
        do {try save(saved)}
        catch {self.error=message+"\nCould not save the paused game: "+error.localizedDescription}
    }
    private func player()->SGFPlayer {
        let p=SGFPlayer();if let s=snapshot {p.load(game:Self.game(s));p.seek(to:s.moves.count)};return p
    }
    /// Raw/lit candidates may only request inhibition. A newly arriving dark
    /// receipt cannot turn this call into move acceptance or manual review.
    func observeForInhibition(_ observation:BoardObservation,now:Double) {
        guard active else {return}
        let stamp=observation.capturedAt ?? now
        // During a verified hold an unchanged same-frame crop outranks a
        // raw lit stone guess. Dark recognition and capture cues are separate.
        if laser.hasSteadyPlacementCue(at:stamp) {return}
        if observation.handObstructed == true {laser.suppress("hand_entered_board")}
        // Late recognition cannot latch a stone on the new target.
        guard laser.belongsToCurrentTarget(stamp) else {return}
        if calibrationTarget != nil, now>=stamp,now-stamp<1.5,observation.size==size,
           !observation.lightingBlocked, observation.readings.contains(where: {
               $0.occupancy.stone != nil && $0.confidence >= 0.8
           }) {
            laser.suppress("stone_seen_at_target")
        }
        if let target=laser.target,target.purpose==nil,let point=pendingPoint, now>=stamp,now-stamp<1.5,
           observation.size==size,!observation.lightingBlocked,
           observation.readings.contains(where:{(0..<size).contains($0.row) && (0..<size).contains($0.col) && $0.row*size+$0.col==point && ($0.occupancy == .black || $0.occupancy == .white) && $0.confidence>=0.8}) {
            laser.suppress("stone_seen_at_target")
        }
    }
    /// A timed resume can read one exposure before general game admission.
    /// This read-only reconciliation cannot consume a move or update history.
    func checkTimedVacancy(_ raw:BoardObservation,frame:PhysicalLaserFrameBroker.Frame,
                           image:CGImage,grid:BoardCalibration) {
        guard active,!testingN11,!takeBackAwaitingBoard,phase == .placing,
              raw.capturedAt==frame.capturedAtUptime,raw.size==size,raw.manualPoints.isEmpty,
              raw.handObstructed==false,!raw.lightingBlocked,
              let target=laser.timedTarget(frame),let point=pendingPoint,cells.indices.contains(point),
              target.row*size+target.col==point,!raw.coveredGridPoints.contains(point),
              raw.trackedAssignments[point]==nil,!raw.trackedAssignments.values.contains(point),
              let patch=VerifiedDotMonitor.Patch(image,calibration:grid,target:target),
              patch.noResidualCore else {return}
        let result=PhysicalBoardTransitionEvidence.reconcile(observation:raw,expected:cells,
            accepted:verifiedCells,pendingPoint:point,expectedPlacementColor:Occupancy(rawValue:cells[point]),
            quarantined:observationChallenges,weakWhiteChallenges:observationWeakWhiteChallenges,
            prisonerPoints:Set(lastCapturePoints))
        guard result.valid,result.freshPoints.contains(point),result.values[point]=="empty",
              result.freshPoints.allSatisfy({$0==point || result.values[$0]==cells[$0] ||
                  (lastCapturePoints.contains($0) && referenceCells.indices.contains($0) &&
                   result.values[$0]==referenceCells[$0])}) else {return}
        laser.verifyTimedVacancy(target,frame:frame)
    }
    func consume(_ observation: BoardObservation, now: Double,appearance:AppearanceFrame?=nil) {
        if testingN11 {
            guard laser.observingN11,observation.manualPoints.isEmpty,n11CameraReady?()==true else {stopN11();return}
            if setupPlayBlocker?() != nil {pollN11();return}
            n11WaitingForDarkFrame=false
        }
        if observation.handObstructed != false || observation.lightingBlocked || !observation.manualPoints.isEmpty {
            cancelResumePreparation()
        }
        defer {syncGuidance()}
        guard !takeBackAwaitingBoard else {return}
        opticalProofCache=nil
        if let anchor=appearanceAnchor,(anchor.context != laser.cameraContext || anchor.session != snapshot?.id) {
            appearanceAnchor=nil
        }
        reviewManualPlacement(observation,now:now,appearance:appearance)
        if (active || phase == .paused),let captured=observation.capturedAt {
            handClock.observe(observation.handObstructed,at:captured,now:now,
                epoch:laser.frames.streamEpoch,context:laser.cameraContext)
        }
        guard active else {return}
        let observationGeneration=generation
        if let context=illegalMoveContext,context != currentIllegalMoveContext {clearIllegalMoveWarning()}
        let stamp=observation.capturedAt ?? now
        // Placement witnesses belong to one camera/grid context even before
        // any board is fully verified. Repeated context changes must not pool
        // partial evidence merely because all reported cell values match.
        if witness != nil,(witnessCameraContext != laser.cameraContext || witnessStreamEpoch != laser.frames.streamEpoch) {
            interruptObservation(reason:"witness_camera_authority_changed")
        }
        // Retain only previously observed cells in the same camera/grid context.
        // Fresh positive contradictions still override this history below;
        // new stones and capture removals cannot borrow an unchanged-cell label.
        if let context=verifiedCameraContext,laser.cameraContext != context {
            verifiedCells=nil;verifiedCameraContext=nil;verifiedSource="none";verifiedManualOrigins=[];verifiedHistoryReason=nil;appearanceAnchor=nil;verifiedAtUptime=nil;observationChallenges.removeAll();observationWeakWhiteChallenges.removeAll()
            traceRecognition("verified_context_changed")
        }
        var outcome="observation_rejected",detail=[String:Any](),checkingPoints=[Int]()
        var checkingLocatedStone=false
        if stamp.isFinite,now.isFinite {detail["capturedAtUptime"]=stamp;detail["ageSeconds"]=now-stamp}
        defer {
            detail["witnesses"]=witnesses;traceRecognition(outcome,details:detail)
            updateCheckingProgress(outcome:outcome,points:checkingPoints,locatedStone:checkingLocatedStone,capturedAt:stamp,now:now)
        }
        observeForInhibition(observation,now:now)
        guard active,generation==observationGeneration else {return}
        guard laser.acceptsObservation(capturedAt:stamp,now:now) else {outcome="waiting_for_dark_laser_evidence";interruptObservation(reason:outcome);return}
        guard stamp.isFinite,now-stamp>=0,now-stamp<1.5,
              observation.size==size,!observation.lightingBlocked,observation.handObstructed == false,
              observation.readings.count==size*size else {
            outcome=observation.handObstructed != false ? "hand_or_unknown_hand":observation.lightingBlocked ? "lighting_blocked":"invalid_or_stale_frame"
            interruptObservation(reason:outcome);return
        }
        if let lastFrame, stamp<=lastFrame {outcome="duplicate_frame";return}
        if let lastFrame,stamp-lastFrame>Self.stablePositionMaximumGap {detail["frameGapSeconds"]=stamp-lastFrame;interruptObservation(reason:"frame_gap")}
        lastFrame=stamp
        let placementColor=pendingPoint.flatMap {Occupancy(rawValue:cells[$0])}
            ?? Occupancy(rawValue:human.rawValue)
        let image=validAppearance(appearance,capturedAt:stamp)
        let cameraOnly=manualCameraAuthority(capturedAt:stamp) != nil
        if let anchor=appearanceAnchor,let image,
           (anchor.image.frame.width != image.frame.width || anchor.image.frame.height != image.frame.height ||
            AppearanceAnchorRecovery.gridDisplacement(previousGrid:anchor.image.calibration,currentGrid:image.calibration,
                width:image.frame.width,height:image.frame.height).map{$0>0.20} != false) {
            appearanceAnchor=nil;appearanceRecovery=nil;appearanceNeedsRequalification=false
            traceRecognition("appearance_history_pose_changed")
        }
        if let anchor=appearanceAnchor,anchor.epoch != laser.frames.streamEpoch || appearanceNeedsRequalification {
            if appearanceRecovery==nil {interruptObservation(reason:"appearance_authority_changed")}
            guard let image else {appearanceRecovery=nil;outcome="appearance_history_waiting_for_fresh_camera";return}
            guard requalifyAppearance(image,observation:observation) else {
                outcome="appearance_history_requalifying";return
            }
        }
        let capturePoints=phase == .placing || captureGuidance.pending || captureCleanupPending ? Set(lastCapturePoints):[]
        let knownWhiteScope=phase == .placing && hasPendingWhiteDecision && cameraOnly
        let opticalTarget=knownWhiteScope ? image.flatMap {image in
            if let changed=changedEmptyWhiteTarget(observation,image:image) {return changed}
            if capturePoints.isEmpty,!captureCleanupPending,let point=pendingPoint,let verifiedCells,
               verifiedCameraContext==laser.cameraContext,
               let aligned=KnownPendingWhiteEvidence.locallyAlignedWhiteTarget(observation:observation,point:point,
                   verified:verifiedCells,frame:image.frame,calibration:image.calibration,
                   prior:appearanceAnchor.map{($0.image.frame,$0.image.calibration)},
                   decision:{detail["pendingWhiteDecision"]=$0}) {return aligned}
            // A cold camera context has no prior local image. Require a current
            // White body and independent centered rim at the known empty target.
            guard appearanceAnchor==nil,let point=pendingPoint,
                  verifiedCells?[point]=="empty",verifiedCameraContext==laser.cameraContext else {return nil}
            return KnownPendingWhiteEvidence.centeredWhiteTarget(observation:observation,point:point,
                frame:image.frame,calibration:image.calibration)
        }:nil
        let naturalWhite: Set<Int>? = knownWhiteScope ? image.flatMap {image in
            if opticalTarget != nil {return KnownPendingWhiteEvidence.unsupportedWhitePoints(observation:observation,
                expected:cells,frame:image.frame,calibration:image.calibration)}
            return pendingPoint.flatMap {KnownPendingWhiteEvidence.assess(observation:observation,
                expected:cells,point:$0,frame:image.frame,calibration:image.calibration)}
        }:nil
        let proof=image.map {opticalHistoryEvidence(observation,image:$0,weak:observationChallenges)}
        let anchoredComparison=image.flatMap {compareVerifiedPosition(observation,image:$0,exposed:proof?.empty ?? [])}
        let earlyReplyColor=phase == .placing && turn == human ? Occupancy(rawValue:human.rawValue):nil
        let coldPendingWhite=appearanceAnchor==nil && naturalWhite != nil && knownWhiteScope &&
            verifiedCameraContext==laser.cameraContext
        let standaloneHumanBlack=cameraOnly && [.human,.checking].contains(phase) &&
            turn == .black && human == .black && snapshot?.moves.isEmpty == false &&
            snapshot?.pendingPlacement == false && snapshot?.captureIndication==nil &&
            !captureCleanupPending && verifiedCameraContext==laser.cameraContext && verifiedCells==cells
        let corroboratedBlack=capturePoints.isEmpty ? image.flatMap { image -> Int? in
            if coldPendingWhite || (standaloneHumanBlack && appearanceAnchor==nil) ||
               (knownWhiteScope && earlyReplyColor == .black && opticalTarget?.resolvesAssignment==true),
               let point=corroboratedBlackPlacement(observation,image:image) {return point}
            if standaloneHumanBlack {return centeredBlackPlacementNearExposedCrossings(observation,image:image)}
            return nil
        }:nil
        let standaloneEdgeReply = [.human,.checking].contains(phase) &&
            snapshot?.pendingPlacement==false && verifiedCells==cells
        let earlyEdgeReply = knownWhiteScope && earlyReplyColor == .black &&
            pendingPoint.map {point in
                guard let verifiedCells,verifiedCells.indices.contains(point),verifiedCells[point]=="empty",
                      verifiedCells.count==cells.count,cells[point]=="white" else {return false}
                return cells.indices.allSatisfy {$0==point || verifiedCells[$0]==cells[$0]}
            } == true
        let edgeBlack: Int? = {
            guard [.placing,.human,.checking].contains(phase),turn == .black,human == .black,
                  snapshot?.moves.isEmpty == false else {return nil}
            guard cameraOnly else {detail["edgeReplyDecision"]="noCameraOnlyAuthority";return nil}
            guard snapshot?.captureIndication==nil,capturePoints.isEmpty,!captureCleanupPending else {
                detail["edgeReplyDecision"]="capturePending";return nil
            }
            guard verifiedCameraContext==laser.cameraContext,let verifiedCells else {
                detail["edgeReplyDecision"]="noVerifiedCameraPosition";return nil
            }
            guard standaloneEdgeReply || earlyEdgeReply else {
                detail["edgeReplyDecision"]="baselineMismatch";return nil
            }
            guard let image else {detail["edgeReplyDecision"]="noCurrentAppearance";return nil}
            let additions=observation.readings.filter {
                let p=$0.row*size+$0.col
                return $0.occupancy == .black && $0.confidence>=0.8 && cells.indices.contains(p) && cells[p]=="empty"
            }
            guard additions.count==1,let reading=additions.first else {
                if !additions.isEmpty {detail["edgeReplyDecision"]="competingBlackAdditions"}
                return nil
            }
            let point=reading.row*size+reading.col
            if EdgeBlackPlacementEvidence.supports(observation:observation,point:point,verified:verifiedCells,
                frame:image.frame,calibration:image.calibration) {
                detail["edgeReplyPoint"]=point
                detail["edgeReplyDecision"]="visibleCorner"
                return point
            }
            guard earlyEdgeReply else {return nil}
            let decision=EdgeBlackPlacementEvidence.occludedCornerReply(observation:observation,point:point,
                verified:verifiedCells,frame:image.frame,calibration:image.calibration,
                prior:appearanceAnchor.map{($0.image.frame,$0.image.calibration)})
            if decision != .awayFromCorner {
                detail["edgeReplyPoint"]=point
                detail["edgeReplyDecision"]=decision.rawValue
            }
            return decision == .confirmed ? point:nil
        }()
        let checkingEstablishedWhite=cameraOnly && [.human,.checking].contains(phase) &&
            snapshot?.pendingPlacement==false && snapshot?.captureIndication==nil && capturePoints.isEmpty &&
            verifiedCameraContext==laser.cameraContext && verifiedCells==cells && observation.manualPoints.isEmpty
        let placingWhiteCapture = !capturePoints.isEmpty && naturalWhite != nil
        var comparison=anchoredComparison
        if comparison==nil,checkingEstablishedWhite || placingWhiteCapture || coldPendingWhite,let image,let verifiedCells {
            // A visible centered dome and rim can confirm a White stone the
            // current classifier missed. The expected and verified labels
            // must both agree before considering this current optical proof.
            var current=PhysicalBoardTransitionEvidence.AppearanceComparison()
            for reading in observation.readings where reading.occupancy == .empty || reading.occupancy == .uncertain {
                let point=reading.row*size+reading.col
                guard cells.indices.contains(point),cells[point]=="white",verifiedCells[point]=="white",
                      KnownPendingWhiteEvidence.hasCenteredEstablishedWhiteBody(image.frame,image.calibration,at:point) else {continue}
                current.matchedWhiteSurface.insert(point)
            }
            // After the image anchor expires, game history still identifies an
            // established White stone. Sample its visible dome at the fitted
            // center. Reconciliation checks exclusive ownership of the crossing.
            if checkingEstablishedWhite && !observationChallenges.isEmpty {
                for shape in observation.footprints where shape.quality>=0.90 {
                    let point=shape.row*size+shape.col
                    guard cells.indices.contains(point),observationChallenges.contains(point),
                          cells[point]=="white",verifiedCells[point]=="white",
                          let reading=observation.readings.first(where:{$0.row==shape.row && $0.col==shape.col}),
                          reading.occupancy == .white,reading.confidence>=0.95,
                          KnownPendingWhiteEvidence.surface(image.frame,image.calibration,at:shape.center)?.supportsWhite==true
                    else {continue}
                    current.matchedWhiteSurface.insert(point)
                }
            }
            if !current.matchedWhiteSurface.isEmpty {comparison=current}
        }
        let revalidatingHistory=image != nil && appearanceAnchor==nil && phase == .checking &&
            snapshot?.pendingPlacement == false && snapshot?.captureIndication==nil && !captureCleanupPending &&
            verifiedHistoryReason != nil && verifiedCameraContext==laser.cameraContext && verifiedCells==cells
        // Recovery at an unchanged crossing needs its own current grid
        // evidence. The pending stone and prisoners still have to be seen
        // independently before the position or a reply can be accepted.
        let hasVerifiedGridScope=image != nil && verifiedCameraContext != nil &&
            verifiedCameraContext==laser.cameraContext && (pendingPoint==nil || cameraOnly) &&
            observation.manualPoints.isEmpty
        if hasVerifiedGridScope,let image,let verifiedCells {
            var current=comparison ?? .init()
            if knownWhiteScope && capturePoints.isEmpty && !captureCleanupPending {
                current.possibleChanges.formUnion(possibleBlackDisplacements(observation,verified:verifiedCells,image:image))
            }
            let aliases=Set(observation.trackedAssignments.keys).union(observation.trackedAssignments.values)
            for reading in observation.readings {
                let p=reading.row*size+reading.col
                guard cells.indices.contains(p),cells[p]=="empty",verifiedCells[p]=="empty",
                      p != pendingPoint,!capturePoints.contains(p),!current.possibleChanges.contains(p),
                      !aliases.contains(p),!observation.coveredGridPoints.contains(p),
                      reading.occupancy == .uncertain || (reading.occupancy == .empty && reading.confidence<0.8) ||
                      (reading.occupancy == .white && reading.confidence<0.94),
                      observationChallenges.contains(p) || emptyRestorationWitnesses[p] != nil || reading.occupancy == .white else {continue}
                let exposedCrossing=KnownPendingWhiteEvidence.showsExposedCrossing(image.frame,image.calibration,at:p)
                let mayRestoreCorner=cameraOnly && capturePoints.isEmpty && !captureCleanupPending &&
                    observationChallenges.contains(p) && (reading.occupancy == .uncertain || reading.occupancy == .empty)
                if exposedCrossing || (mayRestoreCorner &&
                    exposedCornerBesideAcceptedBlack(p,observation:observation,verified:verifiedCells,image:image)) {
                    current.exposedEmptyCrossings.insert(p)
                }
            }
            if cameraOnly && capturePoints.isEmpty && !captureCleanupPending && knownWhiteScope {
                for reading in observation.readings where reading.occupancy == .uncertain && reading.delta>=0.012 {
                    let p=reading.row*size+reading.col
                    guard cells.indices.contains(p),cells[p]=="empty",verifiedCells[p]=="empty",
                          p != pendingPoint,!aliases.contains(p),!observation.coveredGridPoints.contains(p),
                          let local=KnownPendingWhiteEvidence.surface(image.frame,image.calibration,at:p),
                          local.mean>=218,local.residual>=12,
                          KnownPendingWhiteEvidence.hasBrightDomeRim(image.frame,image.calibration,at:p) else {continue}
                    current.possibleChanges.insert(p)
                    current.exposedEmptyCrossings.remove(p)
                }
            }
            comparison=current
        }
        let retained:PhysicalBoardTransitionEvidence.RetainedEmptyEvidence?
        if let naturalWhite {
            retained = .init(points:naturalWhite.union(proof?.empty ?? []),source:.knownPendingWhiteHistory)
        } else if let anchoredComparison {
            retained = .init(points:anchoredComparison.supportedEmpty,source:.appearanceMatchedOrExposedBoard)
        } else if revalidatingHistory {
            retained = .init(points:proof?.empty ?? [],source:.revalidatedSavedHistory)
        } else {retained=nil}
        // A capture transition can reuse only previously verified unchanged
        // cells. Every prisoner must still be observed in the final position.
        let useExpectedBaseline=naturalWhite != nil && capturePoints.isEmpty
        let opticalObjects=proof?.occupied ?? []
        let independentlyOccupied=retained != nil ? opticalObjects :
            opticalObjects.intersection(comparison?.exposedEmptyCrossings ?? [])
        let priorChallenges=observationChallenges
        let priorWeakChallenges=observationWeakWhiteChallenges
        let capturedEdgeEmptyProof: Set<Int> = {
            guard cameraOnly,let image,!capturePoints.isEmpty,let verifiedCells,
                  verifiedCameraContext==laser.cameraContext,observation.manualPoints.isEmpty else {return []}
            return Set(capturePoints.filter {p in
                guard cells.indices.contains(p),verifiedCells.indices.contains(p),cells[p]=="empty",
                      verifiedCells[p] != "empty",
                      let reading=observation.readings.first(where:{$0.row*size+$0.col==p}),
                      reading.occupancy == .uncertain || reading.occupancy == .empty && reading.confidence<0.8
                      else {return false}
                return KnownPendingWhiteEvidence.showsExposedEdgeCrossing(image.frame,image.calibration,at:p)
            })
        }()
        // Only the matching admitted frame can establish a visible neighbor.
        // A human addition may already be on the board at Resume. Require
        // the same verified position and camera context in both phases.
        let checkingAddition = [.human,.checking].contains(phase) && turn==human &&
            snapshot?.pendingPlacement==false && verifiedCells==cells
        // A pending placement may also need to verify unchanged neighbors
        // while a prisoner is removed. The prisoner requires its own evidence.
        let placementImage = ((checkingAddition && capturePoints.isEmpty) || (phase == .placing && pendingPoint != nil)) &&
            !captureCleanupPending && verifiedCameraContext != nil &&
            verifiedCameraContext==laser.cameraContext
            ? image.map { (frame:capturePoints.isEmpty ? $0.frame:($0.currentPixels ?? $0.frame),grid:$0.calibration) } : nil
        // The history copy has no detector identity. Use only the pixels
        // delivered with this observation, never a prior or manually set board.
        let displacementImage = image.flatMap { view -> (frame:GrayFrame,grid:BoardCalibration)? in
            guard placementImage != nil, verifiedManualOrigins.isEmpty, !useExpectedBaseline,
                  let pixels=view.currentPixels else {return nil}
            return (pixels,view.calibration)
        }
        // Only compare pixels from the same qualified physical position.
        // A restored save can supply labels without supplying an earlier photo.
        let placementReference = anchoredComparison != nil && appearanceAnchor?.cells==verifiedCells
            ? appearanceAnchor.map { (frame:$0.image.frame,grid:$0.image.calibration) } : nil
        // The previous image belongs to this verified physical map. A saved
        // pending decision alone cannot supply either the map or the image.
        let ordinaryPosition: (cells:[String],frame:GrayFrame)? = {
            guard placementReference != nil, placementImage != nil, capturePoints.isEmpty,
                  verifiedManualOrigins.isEmpty, let verifiedCells, let image, let pixels=image.currentPixels,
                  let anchor=appearanceAnchor,anchor.image.capturedAt < image.capturedAt else {return nil}
            return (verifiedCells,pixels)
        }()
        func reconcile(restoredEmpty:Set<Int>=[]) -> PhysicalBoardTransitionEvidence.Result {
            PhysicalBoardTransitionEvidence.reconcile(observation:observation,
                expected:cells,accepted:useExpectedBaseline ? cells:verifiedCells,pendingPoint:pendingPoint,
                expectedPlacementColor:placementColor,quarantined:observationChallenges,
                weakWhiteChallenges:observationWeakWhiteChallenges,retainedEmpty:retained,
                independentlyVerifiedPendingWhite:naturalWhite != nil,
                independentlyOccupied:independentlyOccupied,
                appearance:comparison,opticalWhiteTarget:opticalTarget,placementImage:placementImage,
                displacementImage:displacementImage,placementReference:placementReference,
                ordinaryPosition:ordinaryPosition,
                prisonerPoints:capturePoints,
                capturedEdgeEmptyProof:capturedEdgeEmptyProof,
                stabilizedEmptyRestorations:restoredEmpty,markedWhiteFits:proof?.marked ?? [],
                earlyReplyColor:earlyReplyColor,opticallyCorroboratedBlack:corroboratedBlack,opticallyCorroboratedEdgeBlack:edgeBlack)
        }
        var transition=reconcile()
        guard transition.valid else {interruptObservation(reason:"invalid_or_stale_frame");return}
        let restored=stableRestoredCrossings(transition.emptyRestorationCandidates,image:image)
        if !restored.isEmpty {transition=reconcile(restoredEmpty:restored)}
        if recognitionTrace != nil {
            let added=transition.challengePoints.subtracting(priorChallenges).sorted()
            let cleared=priorChallenges.subtracting(transition.challengePoints).sorted()
            let changes=added.map {($0,"added")} + cleared.map {($0,"cleared")}
            if !changes.isEmpty {
                // Only challenge transitions pay for bounded shape inspection.
                // This captures the first producer facts before later UNKNOWN
                // frames can retain a challenge without its originating object.
                let metadata=laser.diagnosticFrame(capturedAt:stamp)
                let frame=metadata?.timestampSource=="cameraPresentation" ? metadata:nil
                let acceptedBaseline:[String]?=useExpectedBaseline ? cells:verifiedCells
                let proposals=(comparison?.emptyRestorationCandidates ?? []).union(comparison?.exposedEmptyCrossings ?? [])
                detail["challengeTransitions"]=changes.prefix(8).map {point,operation in
                    AIRecognitionTrace.challengeTransition(point:point,operation:operation,observation:observation,
                        expected:cells[point],accepted:acceptedBaseline?[point],
                        previousWeak:priorWeakChallenges.contains(point),
                        currentWeak:transition.weakWhiteChallengePoints.contains(point),
                        opticalOccupied:opticalObjects.contains(point),opticalMarked:proof?.marked.contains(point) == true,
                        reconcileOccupied:independentlyOccupied.contains(point),
                        appearanceChanged:comparison?.changedTargets.contains(point) == true,
                        appearancePossible:comparison?.possibleChanges.contains(point) == true,
                        appearanceExposed:comparison?.exposedEmptyCrossings.contains(point) == true,
                        restorationProposed:proposals.contains(point),
                        restorationQualified:transition.emptyRestorationCandidates.contains(point),
                        restored:transition.restoredEmptyPoints.contains(point),
                        weakRetired:transition.retiredWeakWhiteChallenges.contains(point),
                        fresh:transition.freshPoints.contains(point),positiveChanged:transition.changedPoints.contains(point),
                        capturedAt:stamp,frameID:frame?.frameID,streamEpoch:frame?.streamEpoch)
                }
                detail["challengeTransitionOverflow"]=max(0,changes.count-8)
            }
        }
        observationChallenges=transition.challengePoints;observationWeakWhiteChallenges=transition.weakWhiteChallengePoints
        let assignmentOffsets=transition.assignmentOffsets
        let ambiguous=transition.ambiguousPoints
        let unresolvedNeighbors=transition.unresolvedPlacementNeighbors
        let freshEmptyNeighbors=transition.freshEmptyPlacementNeighbors
        if let shift=transition.shiftedStone {
            detail["shiftedStone"]=["origin":shift.origin,"neighbor":shift.neighbor]
        }
        if !transition.retainedMoveHistory.isEmpty {
            detail["retainedMoveHistory"]=transition.retainedMoveHistory.sorted()
        }
        detail["retainedAcceptedCount"]=transition.retainedPoints.count
        detail["freshObservedCount"]=transition.freshPoints.count
        detail["pendingVisualChanges"]=observationChallenges.sorted()
        detail["retainedOffTurnNoisePoints"]=transition.retainedOffTurnNoisePoints.sorted()
        detail["retainedWhiteNoisePoints"]=transition.retainedWhiteNoisePoints.sorted()
        if !transition.retainedWhiteSurfacePoints.isEmpty {
            detail["retainedWhiteSurfacePoints"]=transition.retainedWhiteSurfacePoints.sorted()
        }
        if !transition.retainedCaptureNeighborPoints.isEmpty {
            detail["retainedCaptureNeighborPoints"]=transition.retainedCaptureNeighborPoints.sorted()
        }
        if !transition.restoredEmptyPoints.isEmpty {
            detail["restoredEmptyPoints"]=transition.restoredEmptyPoints.sorted()
        }
        detail["retiredWeakWhiteChallenges"]=transition.retiredWeakWhiteChallenges.sorted()
        detail["retainedEmptyEvidenceSource"]=retained?.source.rawValue ?? "none"
        detail["verifiedAppearanceComparisonAvailable"]=anchoredComparison != nil
        if hasVerifiedGridScope {
            detail["exposedGridRestorationScope"]=anchoredComparison != nil ? "anchored":
                pendingPoint != nil ? "cold_pending_white":"cold_saved_position"
        } else {detail["exposedGridRestorationScope"]="none"}
        detail["cameraOnlyAuthority"]=cameraOnly
        let exposedProposals=(comparison?.emptyRestorationCandidates ?? []).union(comparison?.exposedEmptyCrossings ?? [])
        if !exposedProposals.isEmpty {detail["exposedGridProposedPoints"]=exposedProposals.sorted()}
        if !transition.emptyRestorationCandidates.isEmpty {
            detail["exposedGridQualifiedPoints"]=transition.emptyRestorationCandidates.sorted()
        }
        detail["independentPendingWhiteWitness"]=naturalWhite != nil
        detail["freshOpticalTargetPoints"]=transition.freshOpticalTargetPoints.sorted()
        if !transition.freshCapturedEdgeEmptyPoints.isEmpty {
            detail["freshCapturedEdgeEmptyPoints"]=transition.freshCapturedEdgeEmptyPoints.sorted()
        }
        detail["locatedPlacementPoints"]=transition.uniquelyLocatedPoints.sorted()
        detail["possibleAppearanceChanges"]=comparison?.possibleChanges.sorted() ?? []
        detail["candidatePoints"]=transition.candidatePoints.sorted()
        detail["expectedPlacementColor"]=placementColor?.rawValue ?? "none"
        if !transition.reusedPlacementNeighbors.isEmpty {
            detail["retainedPlacementNeighbors"]=transition.reusedPlacementNeighbors.map {
                ["point":$0.key,"neighbors":$0.value] as [String:Any]
            }
        }
        detail["ambiguousPoints"]=ambiguous.sorted()
        if !unresolvedNeighbors.isEmpty {
            detail["unresolvedPlacementNeighbors"]=unresolvedNeighbors.map { ["point":$0.key,"neighbors":$0.value] as [String:Any] }
        }
        if let support=transition.placementSupport {
            var evidence:[String:Any]=["point":support.point,"inner":support.inner,"extent":support.extent,
                "boundaries":support.boundaries,"oppositePairs":support.oppositePairs,
                "changed":support.changed,"score":support.score,"sufficient":support.sufficient]
            if let change=support.change {
                evidence["signedTarget"]=change.signedTarget
                evidence["strongestOther"]=change.strongestOther
                evidence["dominantChange"]=support.dominantChange
            }
            detail["placementSupport"]=evidence
        }
        if !transition.edgeProfiles.isEmpty {
            detail["edgeProfiles"]=transition.edgeProfiles.map {["point":$0.key,"profile":$0.value.rawValue] as [String:Any]}
            detail["projectedEmptyNeighbors"]=transition.projectedEmptyNeighbors.sorted()
        }
        if !freshEmptyNeighbors.isEmpty {
            detail["freshEmptyPlacementNeighbors"]=freshEmptyNeighbors.map { ["point":$0.key,"neighbors":$0.value] as [String:Any] }
        }
        detail["readingsOfInterest"]=observation.readings.filter {
            $0.occupancy.rawValue != cells[$0.row*size+$0.col] || $0.confidence<0.8 || $0.row*size+$0.col==pendingPoint
        }.prefix(40).map { ["point":$0.row*size+$0.col,"occupancy":$0.occupancy.rawValue,"confidence":$0.confidence] as [String:Any] }
        // A return from hand obstruction needs an actual vacant target. Other
        // weak readings may retain their existing labels. Fresh contradictions
        // elsewhere can signal that the player did change the board.
        let pendingMoveCue=pendingPoint != nil && laser.target.map {$0.purpose==nil}==true
        if pendingMoveCue,let point=pendingPoint {
            let vacant=transition.freshPoints.contains(point) && transition.values[point]=="empty" &&
                observation.trackedAssignments[point]==nil && !observation.trackedAssignments.values.contains(point)
            let boardConsistent=transition.freshPoints.allSatisfy {p in
                p==point || transition.values[p]==cells[p] ||
                    (capturePoints.contains(p) && transition.values[p]==referenceCells[p])
            }
            if testingN11 {
                // No uncertain-target fallback. Outside the saved position,
                // never invoke capture, clock or move-acceptance consumers.
                guard vacant,boardConsistent,transition.unresolvedPoints.isEmpty,
                      transition.values==referenceCells,!observation.coveredGridPoints.contains(point)
                else {outcome="n11_position_unverified";stopN11();return}
                n11VacancySubmitted=true
                laser.verifyEmptyTarget(capturedAt:stamp,now:now)
                outcome="n11_vacancy_only"
                return
            }
            if vacant && boardConsistent {laser.verifyEmptyTarget(capturedAt:stamp,now:now)}
            else {laser.verifyMoveTarget(capturedAt:stamp,now:now)}
        } else if laser.target?.purpose==nil {laser.resetHandRecoveryEvidence()}
        guard active,generation==observationGeneration else {return}
        if testingN11 {stopN11();return}
        observeCaptures(transition,stamp:stamp,now:now)
        guard active,generation==observationGeneration else {return}
        if let warning=observeIllegalMove(observation,ambiguous:ambiguous,stamp:stamp,now:now) {
            clearCentering()
            outcome="illegal_move";detail["rejection"]=warning.rejection.rawValue;detail["point"]=warning.point
            witness=nil;witnesses=0;lastMatch=nil
            var raw=cells
            for reading in observation.readings {raw[reading.row*size+reading.col]=reading.occupancy.rawValue}
            mismatch = .init(expected:cells,observed:raw)
            status=warning.rejection.rawValue+(warning.restorePoints.isEmpty
                ? " Remove the stone marked ×."
                : " Remove the stone marked × and restore the stones at the blue rings.")
            return
        }
        observeCentering(observation,ambiguous:ambiguous,neighbors:unresolvedNeighbors,stamp:stamp,now:now)
        guard active,generation==observationGeneration else {return}
        if observation.capturedAt != nil {observeHumanClockPress(transition,stamp:stamp)}
        for r in observation.readings {
            let index=r.row*size+r.col
            if ambiguous.contains(index),r.occupancy.stone != nil,r.confidence>=0.8,
               r.occupancy.rawValue != cells[index] || unresolvedNeighbors[index] != nil {
                // Verified history may retain an obscured unchanged stone;
                // it must not erase a positively seen, unresolved new stone.
                outcome="ambiguous_new_stone";detail["blockingPoint"]=index
                // The outline can identify this stone while adjacent readings
                // still fail the independent extra-stone check. Explain that
                // distinction without changing admission or using the AI target.
                checkingLocatedStone=assignmentOffsets[index]==0 && r.confidence>=0.94 &&
                    (observation.footprints+observation.placementFits).contains {
                        $0.row==r.row && $0.col==r.col && $0.quality>=0.94
                    } && !(unresolvedNeighbors[index] ?? []).isEmpty
                checkingPoints=checkingLocatedStone ? unresolvedNeighbors[index]!:
                    Array(ambiguous.union(unresolvedNeighbors[index] ?? [])).sorted()
                if let recognitionTrace,let snapshot {
                    let frame=laser.diagnosticFrame(capturedAt:stamp).map {
                        PlacementAmbiguityDiagnostic.FrameIdentity(streamEpoch:$0.streamEpoch.uuidString,frameID:$0.frameID,
                            capturedAtUptime:$0.capturedAtUptime,arrivedAtUptime:$0.arrivedAtUptime,
                            capturedAtUnix:$0.capturedAtUnix,timestampSource:$0.timestampSource)
                    }
                    recognitionTrace.recordPlacementAmbiguity(.capture(observation:observation,point:index,
                        unresolvedNeighbors:unresolvedNeighbors[index] ?? [],expected:cells,verified:verifiedCells,
                        cameraContext:laser.cameraContext,verifiedContext:verifiedCameraContext,
                        verifiedSource:verifiedSource,verifiedAt:verifiedAtUptime,session:snapshot.id,
                        moveNumber:snapshot.moves.count,generation:generation,phase:phase.rawValue,
                        now:now,wall:wallTime(),witnesses:witnesses,frame:frame,assignmentOffsets:assignmentOffsets))
                }
                witness=nil;witnesses=0;lastMatch=nil;mismatch=nil
                status=checkingLocatedStone
                    ? "The new stone is located. Nearby intersections are still unclear."
                    : "A new stone is visible, but its intersection is unclear. Checking its position."
                // The camera frame is valid. Keep the centering hint's own
                // temporal and hand-clearance evidence while game assignment
                // waits; resetting it here would prevent the hint ever starting.
                return
            }
        }
        // Only a required change or a current contradictory observation can
        // prevent reconciliation. Weak unchanged cells retain accepted labels;
        // there is no whole-board uncertainty-count cliff during play.
        guard transition.unresolvedPoints.isEmpty,!transition.freshPoints.isEmpty else {
            outcome="uncertain_required_intersection"
            checkingPoints=transition.unresolvedPoints.isEmpty ? Array(cells.indices):transition.unresolvedPoints.sorted()
            detail["blockingPoint"]=checkingPoints.first
            detail["unknownCount"]=checkingPoints.count
            // Local optical restoration has its own witness. An unresolved
            // crossing cannot supply a board witness while that run completes.
            resetBoardWitness(reason:"state_reset",preserveGuidance:pendingMoveCue)
            if !emptyRestorationWitnesses.isEmpty {lastFrame=stamp}
            return
        }
        let values=transition.values.map {$0!}
        if values != cells {lastMatch=nil}
        if witness != values {detail["changedWitnessPoints"]=witness.map {old in values.indices.filter{old[$0] != values[$0]}} ?? [];witness=values;witnessCameraContext=laser.cameraContext;witnessStreamEpoch=laser.frames.streamEpoch;witnessStart=stamp;witnesses=0}
        witnesses+=1
        detail["stableSeconds"]=stamp-witnessStart
        guard witnesses>=Self.stablePositionFrameCount,stamp-witnessStart>=Self.stablePositionSpan else {outcome="waiting_for_stable_position";return}
        if values == cells {
            // An unchanged board retires an empty withdrawal or the hand
            // used to mirror the AI stone, even if the turn stays the same.
            clockEvidenceSince=max(clockEvidenceSince,stamp)
            humanClockPress=nil
            clockPlacementFirstSeen.removeAll()
            outcome="board_confirmed"
            mismatch=nil;lastMatch=now;verifiedCells=cells;verifiedCameraContext=laser.cameraContext
            // A displaced disk covers part of a logically empty neighbor.
            // Do not teach that patch as a new empty appearance baseline.
            if transition.shiftedStone == nil,naturalWhite != nil,let image {
                bindAppearance(image,reason:"pending_target_visually_confirmed_unchanged_cells_from_game_history")
            } else if transition.shiftedStone == nil,let image,appearanceAnchor?.cells != cells || pendingPoint != nil {
                bindAppearance(image,reason:verifiedHistoryReason ?? "camera_verified_position")
            }
            appearanceAnchor?.recheckAfterEngineFailure=false
            verifiedSource=verifiedHistoryReason ?? (verifiedManualOrigins.isEmpty ? (transition.retainedPoints.isEmpty ? "fresh_board_confirmed":"accepted_board_revalidated"):"camera_revalidated_user_asserted_baseline")
            verifiedAtUptime=stamp;observationChallenges.removeAll();observationWeakWhiteChallenges.removeAll()
            if phase == .human {status="Your turn · \(human.rawValue.capitalized) to play."}
            if phase == .checking || phase == .placing {
                if phase == .checking,calibrateAtStart,let s=snapshot,s.moves.isEmpty {
                    if laser.enabled && laser.standbyEnabled && laser.adaptiveCalibrationResult == nil &&
                       (calibrationTarget != nil || laser.adaptiveCalibrationAvailable) {
                        if calibrationTarget == nil {
                            calibrationTarget = .init(source:"ai",session:s.id,moveNumber:1,size:19,
                                row:9,col:9,black:false,decisionReceivedAtUnix:wallTime(),purpose:"adaptiveCalibration")
                            syncGuidance()
                        }
                        status="Calibrating the laser. Keep the board clear."
                        laser.verifyCalibration(capturedAt:stamp,now:now)
                        return
                    }
                    calibrationTarget=nil
                    calibrateAtStart=false
                }
                if var s=snapshot,s.pendingPlacement || captureCleanupPending || s.captureIndication != nil {
                    let acceptedPointTarget=s.pendingPlacement ? acceptedPendingPointTarget():nil
                    s.pendingPlacement=false;s.pendingCaptureCleanup=false;s.captureIndication=nil
                    do {try save(s)} catch {fail(error.localizedDescription);return}
                    if let acceptedPointTarget {laser.confirmAcceptedPoint(acceptedPointTarget)}
                }
                advance(at:now)
            }
            return
        }
        // A fully observed legal human move may already be on the board when
        // resuming a saved game. Startup still requires a verified empty board.
        let resumingHumanMove=phase == .checking && turn == human &&
            snapshot?.moves.isEmpty == false && snapshot?.pendingPlacement == false
        // The player may place the AI stone and reply before an intermediate
        // frame is confirmed. Require fresh positive evidence for the AI stone
        // and an otherwise exact legal human transition; never infer placement
        // solely from the saved game or a retained uncertain reading. Use the
        // same 0.8 threshold as standalone placement confirmation above; an
        // already-present reply must not make an otherwise accepted stone fail.
        let pendingAIPlaced=phase == .placing && turn == human && pendingPoint.map {point in
            // When only the optical witness resolved nearby uncertainty for
            // a capture placement, require the matching board first. A legal
            // reply on a previously removed prisoner could be a returned stone.
            let needsCapturePlacementCheck = !capturePoints.isEmpty && naturalWhite != nil &&
                transition.reusedPlacementNeighbors[point] != nil &&
                !transition.uniquelyLocatedPoints.contains(point)
            return !needsCapturePlacementCheck && transition.freshPoints.contains(point) &&
                observation.trackedAssignments[point]==nil && !observation.trackedAssignments.values.contains(point) &&
                capturePoints.allSatisfy {transition.freshPoints.contains($0) && transition.values[$0]=="empty"} &&
                !ambiguous.contains(point) && (transition.freshOpticalTargetPoints.contains(point) || observation.readings.contains {
                $0.row*size+$0.col==point && $0.occupancy.rawValue==cells[point] && $0.confidence>=0.8
            })
        } == true
        if (phase == .human || resumingHumanMove || pendingAIPlaced),
           let p=PhysicalMoveInference.candidate(board:cells,observed:values,size:size,color:human.rawValue),
           (!pendingAIPlaced || transition.earlyReplyPoints.contains(p)),
           captureGuidance.permitsReply(at:p) {
            let trial=player()
            if let rejection=trial.moveRejection(color:human,x:p%size,y:p/size) {
                outcome="illegal_move";detail["rejection"]=rejection.rawValue
                status=rejection.rawValue;mismatch = .init(expected:cells,observed:values);return
            }
            // Persist the actually accepted physical position. Captured stones
            // still present remain here until their expected removal is seen.
            verifiedCells=values;verifiedCameraContext=laser.cameraContext
            verifiedSource=verifiedHistoryReason != nil ? "camera_transition_with_retained_history":verifiedManualOrigins.isEmpty ? "fresh_accepted_transition":"camera_transition_with_user_asserted_baseline";verifiedAtUptime=stamp
            observationChallenges.removeAll();observationWeakWhiteChallenges.removeAll()
            outcome="human_move_accepted";detail["point"]=p;detail["combinedAIPlacement"]=pendingAIPlaced
            let countBefore=snapshot?.moves.count
            let interrupted=humanClockPressIsCurrent && humanClockPress?.crossedPause == true && humanClockPress?.point==p
                ? humanClockPress:nil
            let exit=interrupted?.estimate ?? supportedDeparture(since:max(clockEvidenceSince,timing.anchor ?? 0),through:stamp,
                epoch:laser.frames.streamEpoch,context:laser.cameraContext)
            let press=exit?.time ?? now
            detail["clockPressSource"]=exit?.method.rawValue ?? "acceptance"
            detail["clockPressUptime"]=press
            if interrupted != nil {detail["clockPressCrossedPause"]=true}
            commit(p,ai:false,at:now,press:press,elapsedAtInterruptedPress:interrupted?.elapsed,
                acceptedPlacementTarget:pendingAIPlaced ? acceptedPendingPointTarget():nil)
            if transition.shiftedStone == nil,let image,let countBefore,snapshot?.moves.count==countBefore+1,snapshot?.moves.last?.point==p,
               phase == .checking,cells==values,verifiedCells==values,image.epoch==laser.frames.streamEpoch {
                bindAppearance(image,reason:verifiedHistoryReason ?? "camera_verified_transition")
            }
        } else {
            outcome="position_mismatch";detail["mismatchPoints"]=values.indices.filter{values[$0] != cells[$0]}
            checkingPoints=values.indices.filter{values[$0] != cells[$0]}
            mismatch = .init(expected:cells,observed:values)
            status=phase == .placing ? "Checking the AI move and any captures.":"Match the physical board to the game before continuing."
        }
    }
    func pass(now: Double = ProcessInfo.processInfo.systemUptime) {guard canPass(at:now) else {return};commit(nil,ai:false,at:now)}
    private func commit(_ point: Int?, ai: Bool, at now: Double, receivedAt: Double? = nil,
                        press: Double? = nil,elapsedAtInterruptedPress:Double?=nil,
                        acceptedPlacementTarget:PhysicalGuidanceContract.Target?=nil) {
        defer {syncGuidance()}
        clearCentering()
        guard var s=snapshot,turn == (ai ? human.opponent:human) else {return}
        let p=player()
        if let point,!(0..<size*size).contains(point) {fail("AI returned an off-board move.");return}
        if let rejection=p.tryPlayMove(color:p.turn,x:point.map{$0%size} ?? -1,y:point.map{$0/size} ?? -1) {fail(rejection.rawValue);return}
        let after=p.board.grid.flatMap{$0}.map{$0?.rawValue ?? "empty"}
        let capturedCount=cells.indices.filter {cells[$0] != "empty" && after[$0] == "empty"}.count
        // Only acceptance starts the engine's side if the practice turn was
        // suspended. The earlier press yields the human's accrued balance.
        let boundary=elapsedAtInterruptedPress == nil ? press ?? now:now
        var clock=timing
        clock.move(black:turn == .black,at:boundary,elapsedAtPress:elapsedAtInterruptedPress)
        s.moves.append(.init(point:point,decisionReceivedAtUnix:receivedAt));s.pendingPlacement=ai && point != nil;s.ended=p.lastTwoMovesWerePasses
        // Multi-stone cleanup stops both clocks. The acceptance boundary can
        // precede processing, so pause at that same boundary too.
        s.pendingCaptureCleanup=capturedCount>=2
        s.captureIndication=capturedCount>0 ? .init(moveNumber:s.moves.count,acceptedAtUnix:receivedAt ?? wallTime()):nil
        if s.ended || capturedCount>=2 {clock.pause(at:boundary)}
        do {try save(s,clock:clock)} catch {fail(error.localizedDescription);return}
        clockEvidenceSince=now
        humanClockPress=nil
        clockPlacementFirstSeen.removeAll()
        if let acceptedPlacementTarget {laser.confirmAcceptedPoint(acceptedPlacementTarget)}
        interruptObservation()
        if s.ended {testWorker.stop();phase = .finished;status="Both players passed. Game saved; no score has been agreed."}
        else if ai,point != nil {phase = .placing;status="The blue ring marks the AI move. The camera will confirm placement."}
        else {phase = .checking;status=ai ? "AI passes. Checking the board before your turn.":"Move saved. Checking the board and capture removal."}
    }
    private func advance(at now: Double) {
        guard let s=snapshot,!s.ended else {return}
        timing.resume(at:now)
        if turn == human {
            phase = .human;status="Your turn · \(human.rawValue.capitalized) to play."
            if fastTestMode && allowsTestWorkerPrewarm && !laser.gameFaultNeedsRecheck {
                testWorker.prewarm(session:snapshot?.id,moveNumber:(snapshot?.moves.count ?? 0)+1)
            }
            return
        }
        phase = .thinking;status=s.settings.fastTestMode == true ? "KataGo test move…":"KataGo is thinking…";let token=UUID();generation=token
        let trace=PhysicalLatencyTrace.shared
        let traceFields=["session":s.id.uuidString,"moveNumber":String(s.moves.count+1),"source":"ai","generation":token.uuidString]
        trace?.record("ai_thinking_requested",fields:traceFields)
        task=Task { [weak self, generate] in
            let began=ProcessInfo.processInfo.systemUptime
            trace?.record("ai_engine_started",fields:traceFields)
            do {
                let move=try await generate(Self.game(s),s.settings)
                trace?.record("ai_engine_returned",fields:traceFields,metrics:["durationSeconds":ProcessInfo.processInfo.systemUptime-began])
                guard let self,!Task.isCancelled,self.generation==token,self.phase == .thinking else {return}
                let received=self.uptime(),receivedWall=self.wallTime()
                trace?.record("ai_decision_received",fields:traceFields.merging(["decisionReceipt":String(receivedWall)],uniquingKeysWith:{$1}))
                if move.lowercased()=="pass" {self.commit(nil,ai:true,at:received,receivedAt:receivedWall);return}
                guard let point=Self.point(move,size:s.settings.size) else {self.fail("KataGo returned an invalid coordinate: \(move)");return}
                self.commit(point,ai:true,at:received,receivedAt:receivedWall)
            } catch {
                guard let self,!Task.isCancelled,self.generation==token else {return}
                self.fail(error.localizedDescription,preserveVerifiedBoard:true)
            }
        }
    }
    private func observeCaptures(_ transition:PhysicalBoardTransitionEvidence.Result,stamp:Double,now:Double) {
        guard var saved=snapshot,captureGuidance.pending else {return}
        // consume already admitted this observation through game/hand/dark gates.
        // Board-only play still needs cleanup evidence when the laser is disabled;
        // this local cohort is never published as an optical camera binding.
        let context=laser.cameraContext.map {$0+"/"+laser.frames.streamEpoch.uuidString}
            ?? "board-only/"+generation.uuidString
        var positive=[String?](repeating:nil,count:size*size)
        for p in transition.freshPoints {
            positive[p]=transition.values[p]
        }
        let placementWasConfirmed=captureGuidance.placementConfirmed
        _=captureGuidance.observe(identity:.init(session:saved.id,moveNumber:saved.moves.count),
            values:positive,stamp:stamp,now:now,context:context)
        if saved.captureIndication?.removed != captureGuidance.removed.sorted() {
            saved.captureIndication?.removed=captureGuidance.removed.sorted()
            do {try save(saved)} catch {fail(error.localizedDescription);return}
        }
        if !placementWasConfirmed,captureGuidance.placementConfirmed,let target=acceptedPendingPointTarget() {
            laser.confirmCapturePlacement(target,capturedAt:stamp,now:now)
        }
    }
    private func syncGuidance() {
        guard !testingN11 else {return}
        if let offer=manualPlacementOffer,!manualOfferMatches(offer,orientation:offer.orientation) {cancelManualPlacement()}
        if !canManuallyConfirmPendingWhite {if manualPlacementAvailable {manualPlacementAvailable=false};manualReview=nil}
        laser.setPlaySession(active ? snapshot.map {.init(source:"ai",session:$0.id,size:$0.settings.size)}:nil)
        if let s=snapshot,phase == .thinking {
            laser.prepareAlignment(session:s.id,moveNumber:s.moves.count+1,size:s.settings.size)
        } else if phase != .placing {
            // Release the accepted cue against the dark receipt that actually
            // verified it, before clearing preparation advances the revision.
            if active,phase == .human,let target=laser.target,target.purpose==nil {laser.setTarget(nil)}
            laser.clearAlignmentPreparation()
        }
        guard active else {laser.setTarget(nil);return}
        if phase == .checking,let calibrationTarget {laser.setTarget(calibrationTarget);return}
        // Placement confirmation selects guidance only. pendingPlacement and all
        // clock transitions still require the existing whole-board path.
        if let target=guidanceTarget,let received=snapshot?.moves.last?.decisionReceivedAtUnix,
           !captureGuidance.pending || !captureGuidance.placementConfirmed {
            laser.setTarget(.init(source:"ai",session:target.session,moveNumber:target.moveNumber,size:target.size,
                row:target.row,col:target.col,black:target.black,decisionReceivedAtUnix:received));return
        }
        if captureGuidance.pending {
            // Only the ordinary placement has an optical target. Keep the
            // supervised standby available while the camera checks removal.
            laser.setTarget(nil,allowTargetlessStandby:captureGuidance.placementConfirmed)
            laser.clearAlignmentPreparation()
            if captureGuidancePoint != nil {status="Remove captured stones · \(captureGuidance.remainingCount) remaining."}
            return
        }
        let verifiedTurn=[.human,.thinking].contains(phase) && snapshot?.pendingPlacement==false && !captureCleanupPending
        laser.setTarget(centeringEnabled && laser.enabled && [.human,.checking].contains(phase) ? centeringTarget:nil,
            allowTargetlessStandby:verifiedTurn)
    }
    private func acceptedPendingPointTarget()->PhysicalGuidanceContract.Target? {
        guard let s=snapshot,s.pendingPlacement,let point=pendingPoint,
              let target=laser.target,target.purpose==nil,target.session==s.id,
              target.moveNumber==s.moves.count,target.size==size,
              target.row*size+target.col==point else {return nil}
        return target
    }
    static func point(_ coordinate: String,size: Int)->Int? {
        let chars=Array(coordinate.uppercased()),letters=Array("ABCDEFGHJKLMNOPQRST")
        guard let first=chars.first,let col=letters.firstIndex(of:first),col<size,let row=Int(String(chars.dropFirst())),(1...size).contains(row) else {return nil}
        return (size-row)*size+col
    }
    static var humanModelURL: URL? {
        let bundled=Bundle.main.url(forResource:"b18c384nbt-humanv0",withExtension:"bin.gz")
        let source=URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Resources/AI/b18c384nbt-humanv0.bin.gz")
        return bundled ?? (FileManager.default.fileExists(atPath:source.path) ? source:nil)
    }
    /// Sample the raw human policy at temperature 1, not the searched best move.
    /// The final element is pass; all other elements are row-major from top-left.
    static func sampledHumanMove(_ policy: [Double],player: SGFPlayer,unit: Double)->String? {
        let n=player.board.size
        guard policy.count==n*n+1,policy.allSatisfy({$0.isFinite && (-1...1).contains($0)}),(0..<1).contains(unit) else {return nil}
        let options=policy.indices.filter {i in policy[i]>0 && player.moveRejection(color:player.turn,x:i==n*n ? -1:i%n,y:i==n*n ? -1:i/n)==nil}
        let total=options.reduce(0.0) {$0+policy[$1]};guard total>0 else {return nil}
        var threshold=unit*total
        for i in options {
            threshold-=policy[i]
            if threshold<0 {return i==n*n ? "pass":"\(Array("ABCDEFGHJKLMNOPQRST")[i%n])\(n-i/n)"}
        }
        return nil
    }
    @MainActor final class TestWorker {
        private var engine:PhysicalAITestBackend?
        private var activeRequest:UUID?
        private var warmTask:Task<Void,Never>?
        private var warmRequest:UUID?
        private let makeEngine:@MainActor ()->PhysicalAITestBackend
        init(makeEngine:@escaping @MainActor ()->PhysicalAITestBackend = {KataBackend()}) {self.makeEngine=makeEngine}
        var isRunning:Bool {engine?.isRunning == true}
        func prewarm(session:UUID?=nil,moveNumber:Int?=nil) {
            guard activeRequest == nil, warmTask == nil else {return}
            if let engine {
                if engine.reusableConfiguration {return}
                stop()
            }
            engine=makeEngine()
            guard let backend=engine else {return}
            let token=UUID();warmRequest=token
            let fields=["source":"fast_test","session":session?.uuidString ?? "none","moveNumber":String(moveNumber ?? 0)]
            let trace=PhysicalLatencyTrace.shared,began=ProcessInfo.processInfo.systemUptime
            trace?.record("ai_test_worker_prewarm_started",fields:fields)
            warmTask=Task { [weak self] in
                guard let self else {return}
                do {
                    try await backend.prepareForIdle()
                }
                catch {
                    if self.warmRequest==token {
                        if self.activeRequest==nil {
                            backend.stop()
                            if self.engine === backend {self.engine=nil}
                        }
                        self.warmTask=nil;self.warmRequest=nil
                    }
                    trace?.record("ai_test_worker_prewarm_finished",fields:fields.merging(["outcome":"failed"],uniquingKeysWith:{$1}),
                                  metrics:["durationSeconds":ProcessInfo.processInfo.systemUptime-began])
                    return
                }
                let current=self.warmRequest==token
                if current {
                    self.warmRequest=nil
                    if self.activeRequest==nil {self.warmTask=nil}
                }
                trace?.record("ai_test_worker_prewarm_finished",fields:fields.merging(["outcome":current ? "ready":"superseded"],uniquingKeysWith:{$1}),
                              metrics:["durationSeconds":ProcessInfo.processInfo.systemUptime-began])
            }
        }
        func move(_ game:SGFGame) async throws -> String {
            try Task.checkCancellation()
            guard activeRequest == nil else {throw Failure(message:"A test search is already running.")}
            // Recheck path preferences and launch-time asset metadata before
            // using a retained worker. A paused engine never starts new work.
            if let engine,!engine.reusableConfiguration {stop()}
            if engine == nil {engine=makeEngine()}
            guard engine != nil else {throw Failure(message:"Test engine is unavailable.")}
            let token=UUID();activeRequest=token
            defer {if activeRequest == token {activeRequest=nil}}
            do {
                if let warmTask {
                    if warmRequest != nil {warmTask.cancel()}
                    await warmTask.value
                    if activeRequest==token {self.warmTask=nil;warmRequest=nil}
                }
                try Task.checkCancellation()
                guard activeRequest==token else {throw CancellationError()}
                if self.engine == nil {self.engine=makeEngine()}
                guard let backend=self.engine else {throw Failure(message:"Test engine is unavailable.")}
                try await backend.prepare()
                try Task.checkCancellation()
                guard activeRequest==token,self.engine === backend else {throw CancellationError()}
                let move=try await backend.move(game)
                try Task.checkCancellation()
                guard activeRequest == token else {throw CancellationError()}
                return move
            } catch {
                // An obsolete completion must not stop a replacement worker.
                if activeRequest == token {stop()}
                throw error
            }
        }
        func cancelKeepingIdle() {
            // No metadata IO on Pause. Revalidation happens before next use.
            if activeRequest != nil || warmRequest != nil {stop()}
        }
        func stop() {
            activeRequest=nil;warmRequest=nil;warmTask?.cancel();warmTask=nil
            engine?.stop();engine=nil
        }

        private final class KataBackend:PhysicalAITestBackend {
            private let engine:KataGoEngine
            private let preferences:[String?]
            init() {preferences=Self.currentPreferences();engine=PhysicalScoring.makeWorker()}
            private static func currentPreferences()->[String?] {
                let defaults=UserDefaults(suiteName:"com.davemarvit.SGFPlayerClean")
                return [defaults?.string(forKey:"customKataGoPath"),defaults?.string(forKey:"customAIModelPath")]
            }
            var isRunning:Bool {engine.isEngineRunning}
            var reusableConfiguration:Bool {
                preferences == Self.currentPreferences() && engine.canReuseCurrentConfiguration()
            }
            func prepare() async throws {
                try Task.checkCancellation()
                if !engine.isEngineRunning {engine.start()}
                if let error=engine.engineStartupError {throw Failure(message:error)}
                guard engine.isEngineRunning else {throw CancellationError()}
                if engine.isReadyForPhysicalPlay {return}
                engine.requestPhysicalPlayReadiness()
                let deadline=ProcessInfo.processInfo.systemUptime+180
                while !engine.isReadyForPhysicalPlay {
                    try Task.checkCancellation()
                    if let error=engine.engineStartupError {throw Failure(message:error)}
                    guard engine.isEngineRunning else {throw CancellationError()}
                    guard ProcessInfo.processInfo.systemUptime<deadline else {
                        throw Failure(message:"KataGo did not finish starting within 180 seconds. Check its configuration and Retry.")
                    }
                    try await Task.sleep(nanoseconds:100_000_000)
                }
            }
            func prepareForIdle() async throws {
                try await prepare()
                try Task.checkCancellation()
                engine.primePhysicalPlayIfIdle()
            }
            func move(_ game:SGFGame) async throws -> String {
                try await PhysicalAI.kataMove(game,visits:PhysicalAISettings.Strength.quick.visits,worker:engine)
            }
            func stop() {engine.stop()}
        }
    }
    static func kataMove(_ game: SGFGame, visits: Int, rank: String? = nil, worker: KataGoEngine? = nil,
                         uptime: () -> Double = { ProcessInfo.processInfo.systemUptime },
                         sleep: (UInt64) async throws -> Void = { try await Task.sleep(nanoseconds: $0) }) async throws -> String {
        try Task.checkCancellation()
        if let rank,!PhysicalAISettings.ranks.contains(rank) {throw Failure(message:"Unsupported human rank.")}
        if rank != nil && humanModelURL == nil {throw Failure(message:"HumanSL model is missing. Reinstall Physical Go or choose Search effort in Setup.")}
        let engine = worker ?? PhysicalScoring.makeWorker(humanModelURL: rank == nil ? nil : humanModelURL)
        let request = "physical-play-" + UUID().uuidString
        engine.currentGameId = request
        let trace = PhysicalLatencyTrace.shared
        let fields = ["request": request, "moveNumber": String(game.moves.count + 1)]
        let startupBegan = uptime()
        let isWarm = engine.isReadyForPhysicalPlay
        if !engine.isEngineRunning { engine.start() }
        defer { if worker == nil { engine.stop() } }
        if let error = engine.engineStartupError { throw Failure(message: error) }
        if !isWarm {
            trace?.record("ai_katago_startup_wait", fields: fields, metrics: ["launchSeconds": uptime() - startupBegan])
            engine.requestPhysicalPlayReadiness()
            let startupDeadline = uptime() + 180
            while !engine.isReadyForPhysicalPlay {
                try Task.checkCancellation()
                if let error = engine.engineStartupError { throw Failure(message: error) }
                guard engine.isEngineRunning, engine.currentGameId == request else { throw CancellationError() }
                guard uptime() < startupDeadline else {
                    trace?.record("ai_katago_startup_timeout", fields: fields, metrics: ["durationSeconds": uptime() - startupBegan])
                    throw Failure(message: "KataGo did not finish starting within 180 seconds. Check its configuration and Retry.")
                }
                try await sleep(100_000_000)
            }
        }
        try Task.checkCancellation()
        guard engine.isEngineRunning, engine.currentGameId == request else { throw CancellationError() }
        trace?.record("ai_katago_ready", fields: fields.merging(["reused": isWarm ? "true" : "false"]) { _, new in new },
                      metrics: ["durationSeconds": uptime() - startupBegan])
        let p=SGFPlayer();p.load(game:game);p.seek(to:game.moves.count);let payload=p.getCurrentAIPayload()
        engine.analyzeGame(id:request,initialStones:payload.initial,moves:payload.moves,size:game.boardSize,maxVisits:rank == nil ? visits:60,settings:p.analysisSettings,humanSLProfile:rank.map {"rank_"+$0})
        let searchBegan = uptime()
        trace?.record("ai_katago_search_requested", fields: fields)
        while uptime() - searchBegan < 90 {
            try await sleep(worker == nil ? 200_000_000 : 20_000_000)
            try Task.checkCancellation()
            if let error=engine.analysisError ?? engine.engineStartupError {throw Failure(message:error)}
            guard engine.isEngineRunning, engine.currentGameId == request else { throw CancellationError() }
            if let analysis=engine.currentAnalysisData[game.moves.count],analysis.isDuringSearch != true {
                guard let move=AIMovePresentation.ranked(analysis.moveInfos ?? []).first?.move else {throw Failure(message:"KataGo returned no move. Retry the search.")}
                if rank != nil {
                    // The normal engine decides when passing is sensible, as in
                    // KataGo's documented human-play recipe. Its searched moves
                    // never replace the human policy for ordinary stone placement.
                    if move.lowercased()=="pass" {return "pass"}
                    guard var policy=analysis.humanPolicy,policy.count==game.boardSize*game.boardSize+1 else {throw Failure(message:"KataGo did not return a human policy. Check the HumanSL model.")}
                    policy[policy.count-1]=0
                    guard let sampled=Self.sampledHumanMove(policy,player:p,unit:Double.random(in:0..<1)) else {throw Failure(message:"KataGo returned no legal human-style move.")}
                    return sampled
                }
                return move
            }
        }
        trace?.record("ai_katago_search_timeout", fields: fields, metrics: ["durationSeconds": uptime() - searchBegan])
        throw Failure(message: "KataGo did not finish searching within 90 seconds. Check its configuration and Retry.")
    }
}
