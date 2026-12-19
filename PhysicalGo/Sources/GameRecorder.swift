import Foundation
import Combine

/// Fixed handicap setup uses setup stones, never numbered moves.
enum LocalGameSetup {
    static let rules = ["Japanese", "Chinese", "AGA", "Korean", "New Zealand", "Tromp-Taylor"]
    static func stones(size:Int,handicap:Int)->[(Stone,Int,Int)] {
        guard [9,13,19].contains(size),(2...9).contains(handicap) else {return []}
        let low=size == 9 ? 2:3, high=size-1-low, middle=size/2
        var points=[(high,low),(low,high)]
        if handicap>=3 {points.append((high,high))}
        if handicap>=4 {points.append((low,low))}
        if handicap>=6 {points += [(low,middle),(high,middle)]}
        if handicap>=8 {points += [(middle,low),(middle,high)]}
        if [5,7,9].contains(handicap) {points.append((middle,middle))}
        return points.map {(.black,$0.0,$0.1)}
    }
}

/// A user-reviewed proposal, isolated from the recording and its pending history.
@MainActor struct MoveRecoveryDraft:Identifiable {
    let id=UUID()
    let baseRecord:String
    let baseGame:SGFGame
    let observation:BoardObservation?
    let snapshotHeldAt=Date().timeIntervalSince1970
    private(set) var moves:[BoardPosition?]=[]
    private(set) var retainedMoveCount=0
    init(recorder:GameRecorder,observation:BoardObservation?) {
        baseRecord=recorder.sgf();baseGame=recorder.game;self.observation=observation
        // Preserve observed chronology when the remaining candidates differ only
        // in how much of the same sequence they have witnessed. Never choose
        // between genuinely competing locations or orders on the user's behalf.
        let paths=recorder.tentativeHistory.tentativeSequences
        if let longest=paths.max(by:{$0.count<$1.count}),paths.allSatisfy({longest.starts(with:$0)}) {
            moves=longest.map{BoardPosition($0/baseGame.boardSize,$0%baseGame.boardSize)}
            retainedMoveCount=moves.count
        }
    }
    var trial:SGFPlayer {
        let player=SGFPlayer();player.load(game:baseGame);player.seek(to:baseGame.moves.count)
        for point in moves {player.tryPlayMove(color:player.turn,x:point?.col ?? -1,y:point?.row ?? -1)}
        return player
    }
    init(game:SGFGame,observation:BoardObservation?) {
        baseRecord="section";baseGame=game;self.observation=observation
    }
    var nextPlayer:Stone {trial.turn}
    var board:BoardSnapshot {trial.board}
    mutating func add(_ point:BoardPosition?,checkCameraColor:Bool=true)->String? {
        let player=trial
        if player.lastTwoMovesWerePasses {return "Two passes end the game. Undo the last selection to continue."}
        if let rejection=player.moveRejection(color:player.turn,x:point?.col ?? -1,y:point?.row ?? -1) {return rejection.rawValue}
        if checkCameraColor,let point,let observation,observation.size==baseGame.boardSize,
           let reading=observation.readings.first(where:{$0.row==point.row && $0.col==point.col}),
           let color=reading.occupancy.stone,color != player.turn {
            return "\(player.turn.rawValue.capitalized) is next, but the camera sees \(color.rawValue) here. Choose the next stone, or override the camera color below."
        }
        moves.append(point);return nil
    }
    mutating func undo() {if !moves.isEmpty {moves.removeLast()}}
    mutating func clear() {moves=[]}
}

/// Accepted history is independent of camera observations and the review cursor.
/// Only fresh, stable, legal transitions can extend it automatically.
/// Short observation history preserves tentative chronology until moves are confirmed.
@MainActor final class GameRecorder: ObservableObject {
    enum State { case idle, verifying, recording, paused, finished }
    @Published private(set) var state: State = .idle
    @Published private(set) var status = "Start with an empty board. Black plays first."
    @Published private(set) var reviewNotice:String?
    @Published private(set) var reviewIndex = 0
    private var browsingHistory=false
    @Published private(set) var positions = [BoardSnapshot]()
    @Published private(set) var game = SGFGame()
    @Published private(set) var saveError: String?
    @Published private(set) var autosaveURL: URL?
    private let storage: URL?
    private let recordingStore: RecordingStore
    let storageWriter: RecordingStorage
    @Published private(set) var pendingSaveError: String?
    var recoveryReadBlocked: Bool { recordingStore.isReadBlocked }
    private let player = SGFPlayer()
    let clock: LocalGameClock
    /// Enabled only in the release candidate or explicitly in connected tests.
    let deferredLocationsEnabled: Bool
    @Published private(set) var stoneLedger: RecordingStoneLedger?
    private var cleanupExcludedPoints = Set<Int>()
    var deferredLocationPoints: Set<Int> { deferredLocationsEnabled ? stoneLedger?.markerPoints ?? [] : [] }
    @Published private(set) var synchronized = false
    @Published private(set) var verificationFrames = 0
    private var emptyViewSize = 0
    private var emptyViews: [(time: Double, unknown: Set<Int>)] = []
    private var emptyViewLast:Double?
    private var emptyViewVerified = false
    private var handicapViews: [(time:Double, readings:[Occupancy])] = []
    private var boardReadyForPass = false
    @Published private(set) var needsAttention = false
    @Published private(set) var visibilityWarning=false
    private var visibilityMonitor=BoardVisibilityWarning()
    static let visibilityGuidance="The camera has not had a clear board view for several seconds. Pause play and clear hands and shadows before another move; otherwise move order may be lost."
    @Published private(set) var attentionMessage:String?
    @Published private(set) var unclearPointCount=0
    @Published private(set) var reviewCameraPosition:[Occupancy]?
    @Published private(set) var reviewCameraRevision=0
    private var reviewCameraWitnesses:[(time:Double,position:[Occupancy])]=[]
    private func noteReviewCamera(_ observation:BoardObservation,now:Double) {
        guard hasDeferredMoves else {return}
        guard !observation.lightingBlocked,observation.size==game.boardSize,
              observation.readings.count==game.boardSize*game.boardSize,now.isFinite else {
            reviewCameraWitnesses=[];reviewCameraPosition=nil;reviewCameraRevision += 1
            return
        }
        let stamp=observation.capturedAt ?? now
        guard stamp.isFinite,stamp<=now,now-stamp<1.5,
              reviewCameraWitnesses.last.map({stamp>$0.time}) ?? true else {return}
        if let last=reviewCameraWitnesses.last,stamp-last.time>0.5 {reviewCameraWitnesses=[]}
        let position=observation.signature
        reviewCameraWitnesses.append((stamp,position));reviewCameraWitnesses.removeAll{stamp-$0.time>2}
        if reviewCameraWitnesses.count>120 {reviewCameraWitnesses.removeFirst(reviewCameraWitnesses.count-120)}
        if reviewCameraPosition != position {reviewCameraPosition=position}
        reviewCameraRevision += 1
    }
    func accidentalWithdrawalPlan(_ id:UUID)->AccidentalStoneWithdrawal? {
        guard let context=contextForReview(id),context.turnKnown else {return nil}
        return AccidentalStoneWithdrawal.make(history:reviewHistory,id:id,context:context.game)
    }
    func captureReviewPlan(_ id:UUID)->CaptureReviewPlan? {
        // Only the first unresolved section has a known legal turn/history.
        guard let section=reviewHistory.sections.first(where:{!$0.committed && $0.moves == nil}),
              let context=contextForReview(section.id),context.turnKnown,
              let plan=CaptureReviewPlan.make(history:reviewHistory,id:section.id,context:context.game),
              plan.sectionIDs.contains(id) else {return nil}
        return plan
    }
    var pendingCaptureReview:CaptureReviewPlan? {
        guard let section=reviewHistory.sections.last,!section.committed else {return nil}
        return captureReviewPlan(section.id)
    }
    func captureRemovalVerified(_ plan:CaptureReviewPlan,now:Double=ProcessInfo.processInfo.systemUptime)->Bool {
        captureVerificationStatus(plan,now:now) == .ready
    }
    func captureVerificationStatus(_ plan:CaptureReviewPlan,now:Double=ProcessInfo.processInfo.systemUptime)->ReviewBoardVerification.Status {
        reviewVerificationStatus(target:plan.target,requiredClear:plan.captured.union([plan.point]),now:now)
    }
    private func reviewVerificationStatus(target:[Occupancy],requiredClear:Set<Int>,now:Double)->ReviewBoardVerification.Status {
        guard let last=reviewCameraWitnesses.last,now>=last.time,now-last.time<1.5 else {return .waitingForCamera}
        let status=ReviewBoardVerification.status(last.position,target:target,requiredClear:requiredClear)
        guard status == .ready else {return status}
        let matching=reviewCameraWitnesses.reversed().prefix {ReviewBoardVerification.matches($0.position,target:target,requiredClear:requiredClear)}
        return matching.count>=5 && last.time-(matching.last?.time ?? last.time)>=0.8 ? .ready:.checking
    }
    func boardRestorationPlan(_ id:UUID)->BoardRestorationPlan? {
        guard let context=contextForReview(id),context.turnKnown else {return nil}
        return BoardRestorationPlan.make(history:reviewHistory,id:id,context:context.game)
    }
    var pendingBoardRestoration:BoardRestorationPlan? {
        guard let section=reviewHistory.sections.last,!section.committed else {return nil}
        return boardRestorationPlan(section.id)
    }
    func boardRestorationVerified(_ plan:BoardRestorationPlan,now:Double=ProcessInfo.processInfo.systemUptime)->Bool {
        boardRestorationVerificationStatus(plan,now:now) == .ready
    }
    /// A lone missing-only review can close without editing history when fresh
    /// views show the complete saved position again. Preserve its camera evidence
    /// as a resolved zero-move section; never run the clock-changing approval path.
    private func reconcileRestoredMissingStones(_ observation:BoardObservation,now:Double) {
        guard [.paused,.recording].contains(state),!reviewing,!observation.lightingBlocked,
              observation.handObstructed == false,
              !clock.requiresReview,!clock.liveReviewActive,clock.liveEvents.isEmpty,
              clock.provisionalMoves.isEmpty,pendingMoveCount==0,automaticCapture==nil,
              saveError==nil,pendingSaveError==nil,reviewSaveError==nil,clock.saveError==nil,
              !reviewHistory.endRequested,reviewHistory.scoredPosition==nil,
              reviewHistory.anchorSignature==checkpointSignature,reviewHistory.baseMove==moveCount,
              reviewHistory.sections.filter({!$0.committed}).count==1,
              let plan=pendingBoardRestoration,case .missing=plan.kind,
              let index=reviewHistory.sections.firstIndex(where:{$0.id==plan.id}),
              (reviewHistory.sections[index].suggestedOrders ?? []).allSatisfy({$0.isEmpty}),
              reviewHistory.nextColor==nextPlayer,
              !clock.enabled || clock.engine.blackToPlay==(nextPlayer == .black),
              observation.signature==plan.target,
              let last=reviewCameraWitnesses.last else {return}
        // Require exact, independent, continuous views, including unaffected
        // intersections. Partial uncertainty must not erase an unresolved review.
        let matching=reviewCameraWitnesses.reversed().prefix{$0.position==plan.target}
        guard matching.count>=5,last.time-(matching.last?.time ?? last.time)>=0.8 else {return}
        reviewHistory.sections[index].moves=[]
        reviewHistory.sections[index].resolvedAfter=plan.target
        reviewHistory.sections[index].resolvedAt=Date().timeIntervalSince1970
        reviewHistory.sections[index].recoverySource="Fresh clear camera views verified the complete saved position after missing stones returned. No move or clock change."
        reviewHistory.sections[index].savedStart=moveCount
        reviewHistory.sections[index].committed=true
        reviewHistory.anchorSignature=nil;reviewHistory.baseMove=nil;reviewHistory.turnOverride=nil
        reviewHistory.interrupt()
        saveReviewHistory()
        resetObservationHistory();resetWarningMonitor();clearBlock();resetPending()
        pausedProblem=nil;resolveAdjustmentGuidance(plan.changed)
        status=state == .paused ? "Board position verified. Clocks remain paused." : "Recording · \(nextPlayer.rawValue.capitalized) to play."
        trace(event:"missing-stone review automatically resolved",now:now,extra:["reviewID":plan.id.uuidString])
    }
    func boardRestorationVerificationStatus(_ plan:BoardRestorationPlan,now:Double=ProcessInfo.processInfo.systemUptime)->ReviewBoardVerification.Status {
        reviewVerificationStatus(target:plan.target,requiredClear:plan.changed,now:now)
    }
    @discardableResult func confirmBoardRestoration(_ id:UUID,now:Double=ProcessInfo.processInfo.systemUptime,checkedPhoto:CheckedReviewPhoto?=nil)->String? {
        guard hasGame,state != .finished,!reviewing,!recoveryReadBlocked,
              let plan=boardRestorationPlan(id),let context=contextForReview(id) else {
            return "This position needs another review before restoration can be confirmed."
        }
        guard checkedPhoto.map({$0.verifies(id:id,target:plan.target,requiredClear:plan.changed,now:now)}) ?? boardRestorationVerified(plan,now:now) else {
            return "Restore the marked stones to their recorded intersections and wait for a fresh clear view."
        }
        holdForReviewMutation()
        let error=resolveReview(id,draft:MoveRecoveryDraft(game:context.game,observation:nil),overrideCamera:true,
            resolutionReason:checkedPhoto == nil ? "Player restored accidentally moved or removed stones; fresh camera views verified the recorded position. No move was added." : "Player confirmed restoration from a checked camera photograph. No move was added; photo labels do not override live recognition.")
        if error == nil {clock.queueResumeAnnouncement("Board position restored.")}
        return error
    }
    @discardableResult func confirmCaptureReview(_ id:UUID,now:Double=ProcessInfo.processInfo.systemUptime,checkedPhoto:CheckedReviewPhoto?=nil)->String? {
        guard hasGame,state != .finished,!reviewing,!recoveryReadBlocked,
              let plan=captureReviewPlan(id),let context=contextForReview(plan.id) else {
            return "This position needs another review before the capture can be confirmed."
        }
        guard checkedPhoto.map({$0.verifies(id:id,target:plan.target,requiredClear:plan.captured.union([plan.point]),now:now)}) ?? captureRemovalVerified(plan,now:now) else {
            return "Remove the remaining captured stones, keep the capturing stone in place, and wait for a fresh clear view."
        }
        var draft=MoveRecoveryDraft(game:context.game,observation:nil)
        if let error=draft.add(plan.move.point,checkCameraColor:false) {return error}
        holdForReviewMutation()
        if plan.sectionIDs.count>1 {
            let previous=reviewHistory
            for i in reviewHistory.sections.indices where plan.sectionIDs.contains(reviewHistory.sections[i].id) {
                reviewHistory.sections[i].moves=reviewHistory.sections[i].id == plan.id ? [plan.move]:[]
                reviewHistory.sections[i].resolvedAfter=plan.target
                reviewHistory.sections[i].resolvedAt=Date().timeIntervalSince1970
                reviewHistory.sections[i].recoverySource="Single legal capture and its later prisoner removals confirmed together; original camera snapshots preserved."
            }
            saveReviewHistory()
            if let error=reviewSaveError {reviewHistory=previous;return error}
            let error=finalizeReviews()
            if error==nil {clock.queueResumeAnnouncement("Capture complete.")}
            return error
        }
        let error=resolveReview(plan.id,draft:draft,overrideCamera:true,
            resolutionReason:checkedPhoto == nil ? "Single legal capture confirmed after fresh camera views verified removal of the captured stones." : "Player confirmed a single legal capture from a checked camera photograph. Photo labels do not override live recognition.")
        if error == nil {clock.queueResumeAnnouncement("Capture complete.")}
        return error
    }
    func accidentalRemovalVerified(_ plan:AccidentalStoneWithdrawal,now:Double=ProcessInfo.processInfo.systemUptime)->Bool {
        guard let last=reviewCameraWitnesses.last,now>=last.time,now-last.time<1.5 else {return false}
        let matching=reviewCameraWitnesses.reversed().prefix {view in
            plan.verificationPoints.allSatisfy{view.position[$0]==plan.target[$0]}
        }
        return matching.count>=5 && last.time-(matching.last?.time ?? last.time)>=0.8
    }
    @Published private(set) var adjustmentIssues:[Int:BoardAdjustmentMonitor.Kind]=[:]
    @Published private(set) var positionAcknowledgments:[Int:PositionAcknowledgment]=[:]
    private var adjustmentObservation:[Occupancy]?
    var liveIssueHold:LivePositionIssue.Hold? {
        switch playFlow {
        case .storageBlocked:return .storage
        case .clockReview:return .timing
        case .removingCapturedStones:return .capture
        case .paused:return .manual
        case .checking:return .observationGap
        default:return nil
        }
    }
    var issuePositionSignature:String {
        let states=interpretedBoard.map{DeferredMoveHistory.states($0)} ?? []
        let board=states.map{value in value.rawValue}.joined(separator:",")
        return [autosaveURL?.path ?? "local",checkpointSignature,board].joined(separator:":")
    }
    func discrepancyObservation(at point:Int)->Occupancy? {
        guard let observed=adjustmentObservation,observed.indices.contains(point) else {return nil}
        return observed[point]
    }
    @discardableResult func acknowledgeRecordedPosition(point:Int,position:String,observed expected:Occupancy?=nil)->String? {
        guard position==issuePositionSignature,
              adjustmentIssues[point] != nil || pendingBoardRestoration?.changed.contains(point)==true,
              let observed=adjustmentObservation,observed.indices.contains(point),
              expected.map({$0==observed[point]}) ?? true,
              positions.last?.grid[point/game.boardSize][point%game.boardSize] != nil else {
            return "This issue changed or resolved. Check the current live position."
        }
        let confirmation=PositionAcknowledgment(position:position,point:point,observed:observed[point])
        guard positionAcknowledgments[point] != confirmation else {return nil}
        positionAcknowledgments[point]=confirmation
        reviewNotice="Recorded position confirmed. Clear the view so recognition can check it again; the game and clocks are unchanged."
        trace(event:"recorded position acknowledged",extra:["point":point,"position":position])
        return nil
    }
    private var adjustmentMonitor=BoardAdjustmentMonitor()
    private func resolveAdjustmentGuidance(_ points:Set<Int>) {
        adjustmentMonitor.resolve(points);adjustmentIssues=adjustmentMonitor.visible
        for point in points {positionAcknowledgments.removeValue(forKey:point)}
    }
    private func resetAdjustmentGuidance() {adjustmentMonitor=BoardAdjustmentMonitor();adjustmentIssues=[:];positionAcknowledgments=[:];adjustmentObservation=nil;unheldCaptureGuidance=nil}
    private func updateAdjustmentGuidance(_ observation:BoardObservation,now:Double) {
        guard hasGame,state != .finished,!awaitingFirstStart,!observation.lightingBlocked,
              observation.size==game.boardSize,observation.readings.count==game.boardSize*game.boardSize,
              let base=positions.last,let after=displayBoard else {return}
        func states(_ board:BoardSnapshot)->[Occupancy] {board.grid.flatMap{$0}.map { stone -> Occupancy in
            if stone == .black {return .black};if stone == .white {return .white};return .empty
        }}
        let stamp=observation.capturedAt ?? now
        guard stamp.isFinite,stamp<=now,now-stamp<1.5 else {return}
        let before=states(base),expected=states(after),readings=observation.signature
        adjustmentObservation=readings
        // Read-only removal guidance also applies with capture pausing off.
        // It never establishes timing, accepts a move, or creates a clock hold.
        updateUnheldCaptureGuidance(observation,before:before,now:stamp)
        positionAcknowledgments=positionAcknowledgments.filter {point,ack in
            ack.position==issuePositionSignature && (readings[point]==ack.observed || readings[point] == .uncertain) && readings[point] != before[point]
        }
        var issues=BoardAdjustmentMonitor.evidence(readings:readings,base:before,after:expected)
        for point in observation.centeringPoints(confirmedBoard:before)
            where before[point]==expected[point] && issues[point]==nil {
            issues[point] = .centering
        }
        let offsets=observation.assignmentOffsets(confirmedBoard:before)
        // Placement is an assignment question for a new stone. A recorded stone
        // keeps its known intersection; visible contradictions and captures
        // above still need attention.
        for p in expected.indices where expected[p].stone != nil && before[p] != expected[p] {
            if let offset=offsets[p],offset>=0.30 {issues[p] = .placement}
        }
        for evidence in pendingConfidence where evidence.placementUncertain {
            if let point=evidence.point {issues[point] = .placement}
        }
        let clear=Set(readings.indices.filter {readings[$0] != .uncertain && readings[$0]==expected[$0] && issues[$0]==nil})
        adjustmentMonitor.update(issues:issues,clear:clear,now:stamp)
        if adjustmentIssues != adjustmentMonitor.visible {adjustmentIssues=adjustmentMonitor.visible}
    }
    @Published private(set) var pausedProblem:String?
    @Published private(set) var takeBackVerification:LocalTakeBackVerification?
    var isCheckingTakeBack:Bool {state == .paused && takeBackVerification != nil}
    func takeBackResumeReady(now:Double=ProcessInfo.processInfo.systemUptime)->Bool {
        !isCheckingTakeBack || takeBackVerification?.status(now:now) == .ready
    }
    var takeBackUnavailableReason:String? {
        if recoveryReadBlocked {return "Reload the saved recording before taking back a move."}
        if storageWriter.error != nil || saveError != nil || pendingSaveError != nil ||
           reviewSaveError != nil || clock.saveError != nil {return "Retry saving the game before taking back another move."}
        if !hasGame || moveCount == 0 {return "There are no saved moves to take back."}
        if state == .finished {return "Take Back is available while the game is in progress."}
        if hasUnfinishedReviews {return "Resolve pending board changes before taking back a saved move."}
        return nil
    }
    @discardableResult func takeBack(now:Double=ProcessInfo.processInfo.systemUptime)->String? {
        if let reason=takeBackUnavailableReason {return reason}
        pause()
        returnToLatest()
        return undoLastMove(takeBackAt:now)
    }
    var recordingProblemTitle:String {
        unclearPointCount>unclearLimit ? "Camera cannot read the board reliably"
            : pendingMoveCount>0 ? "Move confirmation is delayed":"The next move could not be verified"
    }
    @Published private(set) var diagnosticError:String?
    var onGameStarted:(()->Void)?
    /// Accepted first Start request, before fresh-board verification or clock running.
    var onFirstStartRequested:(()->Void)?
    @Published private(set) var awaitingFirstStart=false
    private var announceFirstStart=false
    var onMoveAccepted:((Int,Stone)->Void)?
    var onObservationProcessed:((BoardObservation,Double)->Void)?
    var onAttention:(()->Void)?
    var onReviewNeeded:(()->Void)?
    var onPlacementChime: (([PlacementChimeMonitor.Issue]) -> Void)? {
        didSet { placementChimes.interrupt() }
    }
    private var placementChimes = PlacementChimeMonitor()
    var onDiagnosticEvent:(([String:Any])->Void)?
    var onEvidenceCapture:(([String:Any])->String?)?
    private var timingNeedsFreshEpoch=true
    private var timingEpoch=Double.infinity
    private var reviewTriggers=Set<String>()
    private var reviewStarts=[String:Double]()
    private let timingRun=UUID().uuidString

    private enum BlockKind { case conflict, settling }
    private var blockedKind:BlockKind?
    private var viewContinuity=CameraViewContinuity()
    private var blockedSince:Double?
    private var pendingUnknownCounts = [Int:Int]()
    private var journal: RecordingJournal?
    private var observationNumber=0
    private var unclearLimit:Int { max(2,Int(Double(game.boardSize*game.boardSize)*0.05)) }

    private var pendingKey = ""
    private var pendingCount = 0
    private var pendingSince = 0.0
    private var lastTime: Double?
    private var lastConsumedCaptureTime:Double?
    private var lastCameraTime: Double?
    private var lastEstablishedViewAt:Double?
    private var manualMoves = Set<Int>()
    private var warningMonitor=RecordingWarningMonitor()
    @Published private(set) var unsavedStoneCount=0
    private func resetWarningMonitor() {warningMonitor.reset();unsavedStoneCount=0;visibilityMonitor.reset();visibilityWarning=false}
    private func observeVisibility(blocked:Bool,now:Double) {
        // Capture removal and manual pause have their own guidance. This alert
        // changes neither acceptance rules nor clock behavior.
        guard state == .recording,automaticCapture==nil,!clock.automaticCapturePaused else {
            visibilityMonitor.reset();visibilityWarning=false;return
        }
        let announce=visibilityMonitor.observe(blocked:blocked,now:now)
        visibilityWarning=visibilityMonitor.active
        if announce && !needsAttention {
            trace(event:"recording warning: prolonged blocked view",now:now)
            warningMonitor.noteSound(now:now)
            onAttention?()
        }
    }
    private func noteVisibilityProgress() {
        visibilityMonitor.reset();visibilityWarning=false
    }
    private var observationHistory=MoveObservationHistory()
    // A hand-occluded interval can hide the intermediate board states needed
    // to establish order. A later stable board may still match a legal path,
    // but that path is not evidence of the order actually played.
    private var handInterruptedTurnOrder=false
    private var pausedTentativeHistory:MoveObservationHistory?
    @Published private(set) var reviewHistory=DeferredMoveHistory()
    @Published private(set) var reviewSaveError:String?
    private var unresolvedSince:Double?
    private var reviewLoadFailed=false
    private var recoveredReviewCommit=false
    var activeReviewID:UUID?
    var hasDeferredMoves:Bool {reviewHistory.active}
    var hasUnfinishedReviews:Bool {automaticCapture != nil || pendingMoveCount>0 || !clock.provisionalMoves.isEmpty || hasDeferredMoves || reviewSaveError != nil || pendingSaveError != nil || recoveryReadBlocked}
    var liveNextPlayer:Stone? {
        if hasDeferredMoves,clock.needsCorrection {return reviewHistory.nextColor ?? clock.provisionalNextPlayer}
        return clock.provisionalNextPlayer ?? (hasDeferredMoves ? reviewHistory.nextColor : nextPlayer)
    }
    var needsTurnConfirmation:Bool {hasDeferredMoves && liveNextPlayer == nil && state != .finished}
    // Review sections retain a stable physical board even when its historical
    // move order is unknown. Only unsettled current placements block scoring;
    // territory scoring separately requires agreement on prisoner totals.
    var canScorePosition:Bool {placementAmbiguities.allSatisfy({$0.reviewID != nil}) && clock.provisionalMoves.isEmpty && automaticCapture == nil && !recoveryReadBlocked && hasGame && !awaitingFirstStart && state != .verifying && !reviewing && !reviewLoadFailed && (hasDeferredMoves || pendingMoveCount==0)}
    var scoringGame:SGFGame {
        guard let board=reviewHistory.latest else {return game}
        var live=DeferredMoveHistory.positionGame(board,size:game.boardSize,rules:game.info.rules,turn:liveNextPlayer ?? .black)
        live.info=game.info;live.handicap=game.handicap;return live
    }
    var scoringPositionKey:String {
        // Only Go inputs belong in the cache identity. Names, clocks and a
        // resignation result must not invalidate an already analyzed position.
        let position=scoringGame
        let encoder=JSONEncoder();encoder.outputFormatting = [.sortedKeys]
        let settings=(try? encoder.encode(position.analysisSettings)).flatMap {String(data:$0,encoding:.utf8)} ?? ""
        let setup=position.setup.map {"\($0.0.rawValue):\($0.1),\($0.2)"}.sorted().joined(separator:";")
        let moves=position.moves.map {"\($0.0.rawValue):"+($0.1.map {"\($0.0),\($0.1)"} ?? "pass")}.joined(separator:";")
        return [autosaveURL?.path ?? "",String(position.boardSize),String(position.handicap),settings,setup,moves].joined(separator:"/")
    }
    var knownPrisoners:(black:Int,white:Int) {
        var black=player.capturesByBlack,white=player.capturesByWhite
        for section in reviewHistory.sections where !section.committed && section.reviewNumber == nil {
            for i in section.before.indices where section.before[i] != section.after[i] {
                if section.before[i] == .white && section.after[i] == .empty {black += 1}
                if section.before[i] == .black && section.after[i] == .empty {white += 1}
            }
        }
        return (black,white)
    }
    @Published private(set) var pendingMoveCount=0
    @Published private(set) var retainingTentativeMoves=false
    var tentativeHistory:MoveObservationHistory {pausedTentativeHistory ?? observationHistory}
    var onAmbiguity:(()->Void)?
    private var announcedAmbiguities=Set<String>()
    var pendingConfidence:[MoveObservationHistory.MoveConfidence] {
        var result=(pausedTentativeHistory ?? observationHistory).moveConfidence
        if deferredLocationsEnabled {
            for r in stoneLedger?.records.filter({$0.number>moveCount}) ?? [] where r.number-moveCount>result.count {
                let uncertain=r.locationUnresolved || r.candidates.count != 1
                let point=r.physicalPoint ?? r.candidates.sorted().first
                result.append(.init(point:point,level:uncertain ? "unresolved":"high",clearSightings:0,requiredSightings:3,
                    orderSupported:true,alternatives:r.candidates.filter{$0 != point}.sorted(),placementUncertain:uncertain))
            }
        }
        return result
    }
    var deferredPendingRecords:[RecordingStoneLedger.Record] {
        deferredLocationsEnabled ? stoneLedger?.records.filter{$0.number>moveCount} ?? [] : []
    }
    var needsIndependentPlacementReview:Bool {
        deferredLocationsEnabled && !deferredPendingRecords.isEmpty && tentativeHistory.pendingCount<deferredPendingRecords.count
    }
    /// Display proposal only; never used to confirm or export moves.
    var interpretedBoard:BoardSnapshot? {
        if let latest=reviewHistory.latest {return DeferredMoveHistory.board(latest,size:game.boardSize)}
        return (pausedTentativeHistory ?? observationHistory).bestCandidate?.boards.last ?? positions.last
    }
    /// Presentation only. Detector expectations, legal captures and SGF continue
    /// to use interpretedBoard/positions, never this marked physical hypothesis.
    var displayBoard:BoardSnapshot? {
        guard deferredLocationsEnabled,let board=interpretedBoard else {return interpretedBoard}
        var values=DeferredMoveHistory.states(board)
        // With no candidate history, the fallback board still contains saved
        // stones captured by a uniquely located, independently timed prefix.
        // Its legal capture facts affect presentation without finalizing SGF.
        if tentativeHistory.bestCandidate==nil,!hasDeferredMoves {
            for r in stoneLedger?.records ?? [] where (r.capturedBy ?? 0)>moveCount {
                if let p=r.historicalPoint,values[p].stone==r.color {values[p] = .empty}
            }
        }
        let active=(stoneLedger?.records ?? []).filter{$0.capturedBy==nil && !$0.pass}
        for group in Set(active.compactMap(\.physicalGroup)) {
            let members=active.filter{$0.physicalGroup==group}
            guard members.count==group.count,let color=members.first?.color,members.allSatisfy({$0.color==color}),
                  group.allSatisfy({values[$0] == .empty || values[$0].stone==color}),
                  !active.contains(where:{$0.physicalGroup != group && ($0.historicalPoint.map{group.contains($0)} ?? false)}) else {continue}
            for member in members {
                if let old=member.historicalPoint,values[old].stone==color {values[old] = .empty}
            }
            for p in group {values[p]=color == .black ? .black:.white}
        }
        for r in stoneLedger?.records ?? [] where r.capturedBy==nil && !r.pass {
            guard let p=r.physicalPoint,p != r.historicalPoint,values[p] == .empty || values[p].stone==r.color,
                  !(stoneLedger?.records.contains(where:{$0.id != r.id && $0.capturedBy==nil && ($0.historicalPoint==p || $0.physicalPoint==p)}) ?? false) else {continue}
            let offset=r.number-moveCount-1
            let tentative=tentativeHistory.bestCandidate.flatMap {path in path.moves.indices.contains(offset) ? path.moves[offset] : nil}
            if let old=r.historicalPoint ?? tentative,values[old].stone==r.color {
                values[old] = .empty
            }
            values[p] = r.color == .black ? .black:.white
        }
        return DeferredMoveHistory.board(values,size:game.boardSize)
    }
    var interpretationWarnings:Set<Int> {
        Set(pendingConfidence.filter{$0.level != "high"}.compactMap(\.point))
    }
    var lastInterpretedPoint:Int? {
        if hasDeferredMoves {
            return reviewHistory.sections.last(where:{!$0.committed})?.moves?.last?.point.map{$0.row*game.boardSize+$0.col}
        }
        if let point=(pausedTentativeHistory ?? observationHistory).bestCandidate?.moves.last {return point}
        return game.moves.last?.1.map{$0.1*game.boardSize+$0.0}
    }
    var tentativeNextPlayer:Stone? {
        if hasDeferredMoves {return reviewHistory.nextColor}
        guard pendingMoveCount>0 else {return nil}
        let parities=Set((pausedTentativeHistory ?? observationHistory).tentativeSequences.map{$0.count%2})
        guard parities.count==1 else {return nil}
        return parities.first==0 ? nextPlayer : nextPlayer.opponent
    }
    private func resetObservationHistory() {
        observationHistory.reset();pausedTentativeHistory=nil;pendingMoveCount=0;retainingTentativeMoves=false
        // A discarded candidate must not lend its elapsed uncertainty to a
        // later flicker after the board has matched the saved position again.
        provisionalTimingBlockedSince=nil
    }
    var localEvidenceRunCount:Int { observationHistory.localEvidence.runCount }
    var localEvidenceSampleCount:Int { observationHistory.localEvidence.sampleCount }
    var hasGame: Bool { state != .idle }
    var moveCount: Int { game.moves.count }
    /// Count plays (including passes), not stones remaining after captures.
    /// Deferred moves leave this journal when committed, so finalization never
    /// counts them twice. Unknown sequences are flagged by the clock label.
    func recordedMoveCount(for color:Stone)->Int {
        game.moves.filter{$0.0==color}.count + reviewHistory.sections.filter{!$0.committed}.reduce(0) {
            $0 + ($1.moves?.filter{$0.color==color}.count ?? 0)
        }
    }
    var moveCountsNeedReview:Bool {hasUnfinishedReviews || pendingMoveCount>0}
    var nextPlayer: Stone { player.turn }
    var reviewing: Bool { reviewIndex != moveCount }
    var reviewedBoard: BoardSnapshot? { positions.indices.contains(reviewIndex) ? positions[reviewIndex] : nil }
    var canEdit: Bool { !isCheckingTakeBack && automaticCapture == nil && !recoveryReadBlocked && !awaitingFirstStart && state == .paused && !reviewing && !hasDeferredMoves }
    var canPass: Bool {
        guard !recoveryReadBlocked, !awaitingFirstStart, !isCheckingTakeBack else {return false}
        if hasDeferredMoves {return reviewHistory.nextColor != nil && !reviewing && (state == .recording || state == .paused)}
        return pendingMoveCount==0 && clock.provisionalMoves.isEmpty && !reviewing && (state == .paused || (state == .recording && synchronized && boardReadyForPass))
    }
    nonisolated static var recordingsDirectory: URL {
        FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0]
            .appendingPathComponent("Physical Go/Recordings",isDirectory:true)
    }
    init(storage:URL? = GameRecorder.recordingsDirectory, storageWriter:RecordingStorage = RecordingStorage(),
         deferredLocations:Bool = (Bundle.main.object(forInfoDictionaryKey:"PhysicalGoDeferredLocations") as? Bool ?? false) || ProcessInfo.processInfo.environment["PHYSICAL_GO_DEFERRED_LOCATIONS"] == "1") {
        deferredLocationsEnabled=deferredLocations
        self.storage = storage; self.storageWriter = storageWriter
        recordingStore = RecordingStore(writer:storageWriter)
        clock = LocalGameClock(storageWriter:storageWriter)
        storageWriter.onFailure = { [weak self] failure in self?.storageFailed(failure) }
    }
    private func storageFailed(_ failure:RecordingStorage.Failure) {
        if state == .recording || state == .verifying {pause()}
        saveError=failure.message
        if failure.component == .pending {pendingSaveError=failure.message}
        if failure.component == .reviews {reviewSaveError=failure.message}
        status="Saving needs attention. Play is paused; retry saving before resuming."
    }
    /// Explicit read/export/edit boundary. Live processing only enqueues snapshots.
    func flushStorage() throws {
        do {try storageWriter.flush()}
        catch {storageFailed(storageWriter.currentFailure ?? .init(message:error.localizedDescription));throw error}
    }
    func flushDiagnostics() {journal?.flush()}


    func hasVerifiedEmptyBoard(size:Int,now:Double = ProcessInfo.processInfo.systemUptime)->Bool {
        emptyViewVerified && emptyViewSize==size && emptyViewLast.map {now >= $0 && now-$0<=1} == true
    }
    var setupPlayBlocker:(()->String?)?

    func start(size:Int, now:Double = ProcessInfo.processInfo.systemUptime,info:SGFGame.Info?=nil,handicap:Int=0,clockSettings:LocalClockSettings = .init(kind:.none),startPaused:Bool=false) {
        if let blocker=setupPlayBlocker?() {status=blocker;return}
        guard !recoveryReadBlocked,clockSettings.validationError==nil,[9,13,19].contains(size), handicap == 0 || (2...9).contains(handicap),
              info?.rules == nil || LocalGameSetup.rules.contains(info!.rules!) else { return }
        // Each new session has a separate file. Never overwrite the previous game.
        if hasGame,saveSession() != nil {return}
        takeBackVerification=nil
        let ready=handicap == 0 && hasVerifiedEmptyBoard(size:size,now:now)
        reviewNotice=nil;resetAutomaticCapture();handInterruptedTurnOrder=false
        timingNeedsFreshEpoch=true;reviewTriggers=[];reviewStarts=[:]
        placementChimes = PlacementChimeMonitor()
        var fresh=SGFGame(); fresh.boardSize=size; fresh.initialPlayer = handicap>0 ? .white:.black
        fresh.handicap=handicap;fresh.setup=LocalGameSetup.stones(size:size,handicap:handicap)
        fresh.info=info ?? SGFGame.Info(date:SGFGame.Info.formattedGameDate(Date()),rules:"Japanese")
        if fresh.info.rules == nil {fresh.info.rules="Japanese"}
        clock.configure(clockSettings,blackToPlay:fresh.initialPlayer != .white)
        reviewHistory=DeferredMoveHistory();reviewHistory.size=size;reviewSaveError=nil;unresolvedSince=nil;reviewLoadFailed=false;recoveredReviewCommit=false
        resetAdjustmentGuidance()
        browsingHistory=false;game=fresh; player.load(game:fresh); positions=[player.board]; reviewIndex=0; manualMoves=[];announcedAmbiguities=[]
        stoneLedger=nil;cleanupExcludedPoints=[]
        autosaveURL=storage?.appendingPathComponent("Physical Go \(UUID().uuidString).sgf")
        recordingStore.bind(to: autosaveURL); pendingSaveError=nil
        awaitingFirstStart=startPaused;announceFirstStart=false
        state = startPaused ? .paused : ready ? .recording : .verifying; synchronized=ready; boardReadyForPass=ready
        clearBlock(); resetPending(); handicapViews=[]; viewContinuity.reset(); resetObservationHistory(); resetWarningMonitor(); lastTime=nil;lastCameraTime=nil; verificationFrames=ready ? 5 : 0
        status=ready ? "Ready · Black to play. Moves are saved as the camera confirms them."
            : handicap>0 ? "Place the \(handicap) black handicap stones shown on the setup board. Wait for verification before White plays." : "Not recording yet. Clear the board and wait for Ready before playing Black."
        if startPaused {
            clock.pause("Setup saved · press Start when both players are ready",at:now)
            status="Game setup saved. Press Start when both players are ready; clocks and recording have not started."
        } else if ready {clock.ready(at:now)}
        persist(); beginTrace()
        trace(event:"start")
    }
    private func initialPositionReady(at now:Double) {
        defer {checkpointPendingMoves()}
        awaitingFirstStart=false
        clock.ready(at:now)
        if announceFirstStart {announceFirstStart=false;onGameStarted?();trace(event:"game started",now:now)}
    }
    enum RestoreError:LocalizedError {
        case unsupported,invalidMove(Int)
        var errorDescription:String? {
            switch self {
            case .unsupported:return "Open a Physical Go recording with a supported starting position and one move sequence."
            case .invalidMove(let number):return "The saved record contains an illegal move at move \(number)."
            }
        }
    }
    /// Restore accepted history for review/update without deriving moves from a photo.
    func restoreSavedGame(from url:URL)throws {
        let tree=try SGFParser.parse(text:storageWriter.perform {try String(contentsOf:url,encoding:.utf8)})
        let loaded=SGFGame.from(tree:tree)
        guard tree.branches.count==1,tree.mainLineNodes.first?.props["AP"]?.first?.hasPrefix("PhysicalGo:")==true,
              [9,13,19].contains(loaded.boardSize),loaded.analysisSettings.playRules != nil,
              (loaded.handicap == 0 && loaded.setup.isEmpty && loaded.initialPlayer != .white) ||
              ((2...9).contains(loaded.handicap) && loaded.initialPlayer == .white &&
               loaded.setup.map {"\($0.0.rawValue):\($0.1),\($0.2)"}.sorted() == LocalGameSetup.stones(size:loaded.boardSize,handicap:loaded.handicap).map {"\($0.0.rawValue):\($0.1),\($0.2)"}.sorted()) else { throw RestoreError.unsupported }
        var initial=loaded;initial.moves=[];initial.sourceTree=nil
        let validation=SGFPlayer();validation.load(game:initial)
        var restored=[validation.board]
        for (index,move) in loaded.moves.enumerated() {
            guard validation.tryPlayMove(color:move.0,x:move.1?.0 ?? -1,y:move.1?.1 ?? -1)==nil else { throw RestoreError.invalidMove(index+1) }
            restored.append(validation.board)
        }
        if hasGame,let error=saveSession() {
            throw NSError(domain:"PhysicalGo",code:1,userInfo:[NSLocalizedDescriptionKey:error])
        }
        reviewNotice=nil;resetAutomaticCapture()
        awaitingFirstStart=false;announceFirstStart=false
        placementChimes = PlacementChimeMonitor()
        resetAdjustmentGuidance()
        browsingHistory=false;game=loaded;positions=restored;reviewIndex=loaded.moves.count;manualMoves=[]
        stoneLedger=nil;cleanupExcludedPoints=[]
        var number=0
        for node in tree.mainLineNodes where node.props["B"] != nil || node.props["W"] != nil {
            number += 1
            if node.props["C"]?.contains("Entered manually.")==true { manualMoves.insert(number) }
        }
        player.load(game:loaded);player.seek(to:moveCount)
        handInterruptedTurnOrder=false
        resetObservationHistory()
        autosaveURL=url
        recordingStore.bind(to: url,savedSignature:checkpointSignature); pendingSaveError=nil
        reviewHistory=DeferredMoveHistory();reviewHistory.size=game.boardSize
        reviewSaveError=nil;reviewLoadFailed=false;recoveredReviewCommit=false
        state=player.lastTwoMovesWerePasses ? .finished : .paused
        takeBackVerification=nil
        if state == .paused,tree.mainLineNodes.first?.props["PGTAKEBACK"] == ["1"] {
            takeBackVerification=LocalTakeBackVerification(target:DeferredMoveHistory.states(player.board))
        }
        clearBlock();resetWarningMonitor();suspendVision("",checkpoint:false)
        status="Restored \(moveCount) recorded moves. Review them, or resume recording when the live board is ready."
        clock.restore(from:url,signature:checkpointSignature,moveCount:moveCount,blackToPlay:nextPlayer == .black)
        try restoreChronology()
        if let source=clock.automaticCapturePosition {
            if clock.provisionalCapturePaused {automaticCaptureStatus="Remove captured stones, then move hands clear. Provisional history and clocks are preserved."}
            else if !hasDeferredMoves,let capture=AutomaticCapture.find(game:game,readings:source,minimum:2) {
                automaticCapture=capture
                automaticCaptureStatus="Capture removal was paused. Press Resume to continue checking it."
            } else {clock.releaseAutomaticCapture()}
        }
        beginTrace(append:true);trace(event:"restored saved game")
    }
    private func restoreChronology()throws {
        try restoreReviewHistory()
        if hasDeferredMoves || recoveredReviewCommit {
            // Keep known stone identities even when generic order-review sections
            // supersede candidate paths. Never discard their sidecar on reopen.
            if !recoveredReviewCommit {
                let saved=try recordingStore.loadPending(game:game,now:ProcessInfo.processInfo.systemUptime)
                stoneLedger=saved.stoneLedger;stoneLedger?.interrupt()
                handInterruptedTurnOrder=saved.handInterruptedOrder
            }
            resetObservationHistory()
            try savePendingCheckpoint()
            if recoveredReviewCommit {
                let mapping=Dictionary(uniqueKeysWithValues:reviewHistory.sections.compactMap {s -> (UUID,Int)? in
                    guard s.committed,s.moves?.count==1,let start=s.savedStart else {return nil}
                    return (s.id,start+1)
                })
                clock.finalizeLiveHistory(mapping:mapping,moveCount:moveCount,blackToPlay:nextPlayer == .black)
                persist();saveReviewHistory()
            }
        } else {try restorePendingCheckpoint()}
        // Load retained candidates before restoring the ended state: finished
        // sessions must not skip their pending-move sidecar on reopening.
        if reviewHistory.endRequested {
            state = .finished
            status="Game ended. Pending history is retained. Choose Review unfinished moves to check it; clocks remain stopped."
        }
    }
    private var checkpointSignature:String {RecordingIdentity.signature(for:game)}
    private func signature(for game:SGFGame)->String {RecordingIdentity.signature(for:game)}
    private func synchronizeStoneLedger() throws {
        guard deferredLocationsEnabled || stoneLedger != nil else {return}
        var ledger=stoneLedger ?? RecordingStoneLedger(size:game.boardSize)
        let presses=clock.moves+clock.provisionalMoves
        func receipt(_ number:Int,_ color:Stone)->RecordingStoneLedger.Press? {
            guard let p=presses.first(where:{$0.number==number && $0.black==(color == .black)}) else {return nil}
            return .init(time:p.estimate?.time ?? p.after.anchor,estimate:p.estimate,before:p.before,after:p.after)
        }
        var inputs=game.moves.enumerated().map {i,move in
            RecordingStoneLedger.Input(number:i+1,color:move.0,pass:move.1==nil,
                point:move.1.map{$0.1*game.boardSize+$0.0},candidates:Set(move.1.map{[$0.1*game.boardSize+$0.0]} ?? []),press:receipt(i+1,move.0))
        }
        for p in clock.provisionalMoves.sorted(by:{$0.number<$1.number}) where p.number>moveCount {
            let offset=p.number-moveCount-1
            let candidates=tentativeHistory.candidates.reduce(into:Set(p.observedLocations ?? [])) {points,path in
                if path.moves.indices.contains(offset) {points.insert(path.moves[offset]);points.formUnion(path.locationChoices[offset] ?? [])}
            }
            inputs.append(.init(number:p.number,color:p.black ? .black:.white,pass:false,point:nil,candidates:candidates,press:receipt(p.number,p.black ? .black:.white)))
        }
        var owners=[Int:Int](),captures=[Int:Int]()
        var setup=[Int:Stone]()
        for (color,x,y) in game.setup {setup[y*game.boardSize+x]=color}
        for n in positions.indices.dropFirst() {
            let before=DeferredMoveHistory.states(positions[n-1]),after=DeferredMoveHistory.states(positions[n])
            for p in before.indices where before[p].stone != nil && before[p] != after[p] {
                if let old=owners.removeValue(forKey:p) {captures[old]=n}
                setup.removeValue(forKey:p)
            }
            if let point=game.moves[n-1].1 {owners[point.1*game.boardSize+point.0]=n}
        }
        // Native legal candidates can supply capture facts only when ALL retained
        // positions agree. A guessed physical center never authorizes removal.
        let paths=tentativeHistory.candidates
        if paths.isEmpty {
            let trial=SGFPlayer();trial.load(game:game);trial.seek(to:moveCount)
            var number=moveCount+1
            // No tree or best-guess capture: stop at the first ambiguous turn.
            // Every preceding move must have one original location and be legal.
            for press in clock.provisionalMoves.sorted(by:{$0.number<$1.number}) {
                let resolved=ledger.records.first(where:{$0.number==press.number})?.resolvedPoint
                guard press.number==number,press.estimate?.valid == true || press.reviewed == true,
                      let choices=resolved.map{[$0]} ?? press.observedLocations,choices.count==1,let p=choices.first,
                      (0..<game.boardSize*game.boardSize).contains(p),
                      trial.turn == (press.black ? .black:.white) else {break}
                let before=DeferredMoveHistory.states(trial.board)
                guard trial.tryPlayMove(color:trial.turn,x:p%game.boardSize,y:p/game.boardSize)==nil else {break}
                let after=DeferredMoveHistory.states(trial.board)
                for victim in before.indices where before[victim].stone != nil && after[victim] == .empty {
                    if let old=owners.removeValue(forKey:victim) {captures[old]=number}
                    setup.removeValue(forKey:victim)
                }
                owners[p]=number;number+=1
            }
        }
        for p in clock.provisionalMoves.sorted(by:{$0.number<$1.number}) {
            let offset=p.number-moveCount-1
            guard offset>=0,!paths.isEmpty,paths.allSatisfy({$0.boards.indices.contains(offset)}) else {continue}
            let victims=paths.map {path -> Set<Int> in
                let before=DeferredMoveHistory.states(offset==0 ? positions.last!:path.boards[offset-1])
                let after=DeferredMoveHistory.states(path.boards[offset])
                return Set(before.indices.filter{before[$0].stone != nil && after[$0] == .empty})
            }
            if let first=victims.first,victims.allSatisfy({$0==first}) {
                for point in first {if let old=owners.removeValue(forKey:point) {captures[old]=p.number};setup.removeValue(forKey:point)}
            }
            let choices=Set(paths.map{$0.moves[offset]})
            if choices.count==1,let point=choices.first {owners[point]=p.number}
        }
        try ledger.reconcile(inputs,captures:captures,setup:setup)
        stoneLedger=ledger
    }
    /// Native candidate history resolves its own alternatives. When that history
    /// is unavailable, sustained physical evidence can resolve the retained
    /// ledger's alternatives without requiring a user review or another press.
    private func resolveObservedLocations(at time:Double) throws {
        guard deferredLocationsEnabled,!hasDeferredMoves,tentativeHistory.candidates.isEmpty,
              !clock.requiresReview,var ledger=stoneLedger,!ledger.locationProposals.isEmpty else {return}
        let trial=SGFPlayer();trial.load(game:game);trial.seek(to:moveCount)
        var number=moveCount+1,edits=[Int:Int](),affected=Set<Int>()
        for press in clock.provisionalMoves.sorted(by:{$0.number<$1.number}) {
            guard press.number==number,press.estimate?.valid == true || press.reviewed == true,
                  let record=ledger.records.first(where:{$0.number==number}),
                  trial.turn == record.color else {break}
            let choices=(record.resolvedPoint ?? ledger.locationProposals[number]).map{[$0]} ?? press.observedLocations ?? []
            guard choices.count==1,let point=choices.first,
                  trial.tryPlayMove(color:trial.turn,x:point%game.boardSize,y:point/game.boardSize)==nil else {break}
            if ledger.locationProposals[number]==point {
                edits[number]=point;affected.formUnion(record.candidates)
            }
            number+=1
        }
        guard !edits.isEmpty else {return}
        try ledger.resolveOriginalLocations(edits,at:time)
        stoneLedger=ledger
        resolveAdjustmentGuidance(affected)
        trace(event:"stone locations resolved by sustained observation",now:time,
            extra:["locations":Dictionary(uniqueKeysWithValues:edits.map{(String($0.key),$0.value)}),"originalTimesPreserved":true])
    }
    /// A separate internal file; pending moves never enter SGF prematurely.
    func savePendingCheckpoint(wait:Bool=true)throws {
        let history=pausedTentativeHistory ?? observationHistory
        do {
            try synchronizeStoneLedger()
            try recordingStore.savePending(.init(version:1,signature:checkpointSignature,
                history:history.checkpoint,awaitingFirstStart:awaitingFirstStart,stoneLedger:stoneLedger,
                handInterruptedOrder:handInterruptedTurnOrder),wait:wait)
            pendingSaveError=nil
        } catch {
            pendingSaveError="Could not save pending moves: \(error.localizedDescription). Keep the app open and retry saving."
            throw error
        }
    }
    private func checkpointPendingMoves() {
        guard hasGame,!recoveryReadBlocked,saveError==nil,recordingStore.canCheckpoint(signature:checkpointSignature) else {return}
        do {try savePendingCheckpoint(wait:false)}
        catch { /* savePendingCheckpoint publishes the error for retry. */ }
    }
    private func restorePendingCheckpoint()throws {
        guard autosaveURL != nil,state != .finished else {return}
        do {
            let saved=try recordingStore.loadPending(game:game,now:ProcessInfo.processInfo.systemUptime)
            stoneLedger=saved.stoneLedger
            stoneLedger?.interrupt()
            handInterruptedTurnOrder=saved.handInterruptedOrder
            try synchronizeStoneLedger()
            if deferredLocationsEnabled {pendingMoveCount=max(pendingMoveCount,clock.provisionalMoves.count)}
            awaitingFirstStart=saved.awaitingStart;pendingSaveError=nil
            if awaitingFirstStart {status="Game setup saved. Press Start when both players are ready."}
            guard clock.provisionalMoves.count <= (saved.history?.pendingCount ?? 0) ||
                    clock.provisionalMoves.allSatisfy({press in
                        guard let locations=press.observedLocations else {return false}
                        return !locations.isEmpty && locations.allSatisfy{(0..<game.boardSize*game.boardSize).contains($0)}
                    }) else {
                throw RecordingStore.Failure(message:"The provisional clock presses have no matching retained moves. Keep the files and review this recording.")
            }
            guard let retained=saved.history else {return}
            pausedTentativeHistory=retained
            pendingMoveCount=max(retained.pendingCount,deferredLocationsEnabled ? clock.provisionalMoves.count:0)
            status="Restored \(moveCount) saved and \(pendingMoveCount) pending moves. Red rings mark pending confirmation; Resume rechecks the physical board."
        } catch {recordingStore.failPendingRead(error);pendingSaveError=error.localizedDescription;throw error}
    }
    /// Flush game, pending chronology and clocks before leaving the session.
    /// A failed load has made no edits: leave its original files untouched.
    @discardableResult func flushForExit()->Bool {
        guard hasGame,!recoveryReadBlocked else {return true}
        pause();clock.pause("Recording closed · clocks paused")
        return saveSession()==nil
    }
    func retryRecordingSave() {
        if recoveryReadBlocked {retryReviewSave();return}
        _=saveSession()
    }
    /// Use one save boundary for shutdown, session replacement and retries.
    private func saveSession()->String? {
        // These are explicit leave/retry boundaries. Stop play before waiting for
        // durability; normal frame and timer callbacks never drain the writer.
        pause()
        storageWriter.retry()
        saveError=nil;pendingSaveError=nil;reviewSaveError=nil
        persist()
        saveReviewHistory()
        checkpointPendingMoves()
        do {try flushStorage()} catch {return error.localizedDescription}
        journal?.flush()
        return saveError ?? pendingSaveError ?? reviewSaveError ?? (clock.enabled ? clock.saveError:nil)
    }
    private func resetPending() { pendingKey=""; pendingCount=0; pendingSince=0; pendingUnknownCounts=[:] }
    private func stable(_ key:String, now:Double)->Bool {
        if pendingKey != key { pendingKey=key; pendingCount=1; pendingSince=now; pendingUnknownCounts=[:]; return false }
        pendingCount += 1
        return pendingCount >= 5 && now-pendingSince >= 0.8
    }
    func suspendVision(_ reason:String, preserveObservations:Bool=false, preserveOrder:Bool=false,
                       checkpoint:Bool=true,preservePausedClock:Bool=false) {
        invalidateTakeBackCamera()
        retainedTurnResumeViews=nil
        stoneLedger?.interrupt();cleanupExcludedPoints=[]
        // Restoration must validate sidecars before any checkpoint can replace them.
        defer {if checkpoint {checkpointPendingMoves()}}
        positionAcknowledgments=[:];adjustmentObservation=nil;unheldCaptureGuidance=nil;lastEstablishedViewAt=nil
        viewContinuity.reset();clearBoardTiming.reset();shadowEvidence.reset();unobservedTurnView=nil
        if !preservePausedClock {clock.pendingTurnEvidence=nil;clock.pendingUnaccountedInterval=nil}
        handMotionTiming.reset();captureCandidate=nil;captureTimingUnresolved=false;captureClearViews=[];handOverBoard=false
        visibilityMonitor.reset();visibilityWarning=false
        clearCaptureConflictEvidence();provisionalTimingBlockedSince=nil;provisionalCaptureEvidence=nil
        reviewHistory.interrupt();unresolvedSince=nil
        reviewCameraWitnesses=[];reviewCameraPosition=nil;reviewCameraRevision += 1
        if !preservePausedClock {
            if reason.isEmpty {clock.pause("Recording paused")} else {clock.interrupt(reason)}
        }
        timingNeedsFreshEpoch=true;reviewStarts=[:]
        placementChimes.interrupt()
        retainingTentativeMoves=false
        if preserveOrder {
            // The retained path already assumes logical grid coordinates stay
            // the same through reacquisition. Keep its bounded local chronology
            // too, including stones that could not yet extend that path.
            let retained=(pausedTentativeHistory ?? observationHistory).retainedForResume(preserveLocalEvidence:true)
            resetObservationHistory();resetWarningMonitor();clearBlock()
            if state == .paused {pausedTentativeHistory=retained}
            else if let retained {observationHistory=retained}
            pendingMoveCount=retained?.pendingCount ?? 0
        } else if preserveObservations {
            // Alignment checks continue while paused. Preserve its retained
            // history as well as an actively recording observation queue.
            observationHistory.interruptLocally()
        } else {resetObservationHistory();resetWarningMonitor();clearBlock()}
        emptyViewVerified=false; emptyViews.removeAll(); handicapViews=[]; emptyViewLast=nil; verificationFrames=0
        synchronized=false; boardReadyForPass=false; resetPending(); lastTime=nil;lastCameraTime=nil
        if state == .recording || state == .verifying { status=reason; trace(event:"vision interrupted: \(reason)") }
    }
    func pause() {
        defer {checkpointPendingMoves()}
        guard state == .recording || state == .verifying else {
            if state == .paused {clock.pause("Clock and recording paused")}
            return
        }
        let retained=observationHistory.retainedForResume()
        let problem=needsAttention ? status:nil
        state = .paused; resetWarningMonitor(); suspendVision("",preserveOrder:true)
        pausedProblem=problem
        pausedTentativeHistory=retained;pendingMoveCount=retained?.pendingCount ?? 0
        status=awaitingFirstStart ? "Game setup saved. Press Start when both players are ready." : retained == nil ? "Paused. Review the moves, or correct a missed move at the latest position."
            : "Paused. \(pendingMoveCount) tentative moves are retained; Resume will recheck the physical board."
        trace(event:"paused")
    }
    func invalidateTakeBackCamera() {
        guard let verification=takeBackVerification,verification.camera != nil else {return}
        var cleared=verification
        cleared.invalidate()
        takeBackVerification=cleared
    }
    enum ResumeOutcome { case checking, clockReview, unavailable }
    /// The only recording resume command. All callers get the same review gate,
    /// manual-pause release and fresh-board verification; none starts a clock here.
    @discardableResult func resume(now:Double=ProcessInfo.processInfo.systemUptime)->ResumeOutcome {
        if let blocker=setupPlayBlocker?() {status=blocker;return .unavailable}
        guard !recoveryReadBlocked,storageWriter.error==nil,saveError==nil,pendingSaveError==nil,reviewSaveError==nil,
              state == .paused,takeBackResumeReady(now:now) else {return .unavailable}
        guard !clock.requiresReview else {return .clockReview}
        if takeBackVerification != nil {
            guard clock.saveError==nil else {return .unavailable}
            takeBackVerification=nil
            persist()
            guard saveError==nil else {
                takeBackVerification=LocalTakeBackVerification(target:DeferredMoveHistory.states(player.board),after:now)
                return .unavailable
            }
            returnToLatest();pausedProblem=nil;reviewNotice=nil
            resetWarningMonitor();resetPending()
            state = .recording;synchronized=true;boardReadyForPass=true;verificationFrames=5
            lastEstablishedViewAt=now;timingEpoch=now;timingNeedsFreshEpoch=false
            clock.requestResume();clock.ready(at:now)
            status="Recording · \(nextPlayer.rawValue.capitalized) to play."
            trace(event:"resumed after take back",now:now)
            return .checking
        }
        if awaitingFirstStart {onFirstStartRequested?()}
        if journal==nil {beginTrace(append:true,createIfMissing:true)}
        else {journal?.ensureOpen { [weak self] message in self?.diagnosticError=message }}
        reviewNotice=nil
        defer {checkpointPendingMoves()}
        clock.requestResume()
        if awaitingFirstStart {announceFirstStart=true}
        pausedProblem=nil;browsingHistory=false;reviewIndex=moveCount
        if hasDeferredMoves {
            state = .recording;suspendVision("Checking the live board before continuing; earlier placements remain under review.")
            status="Checking the live board · clocks stopped. Earlier review sections can be resolved after play."
            trace(event:"resumed after review gap");return .checking
        }
        let retained=pausedTentativeHistory
        resetWarningMonitor()
        state = retained != nil ? .recording : positions.count == 1 && moveCount == 0 ? .verifying : .recording
        suspendVision("Checking that the physical board matches the recorded position before continuing.",preserveOrder:retained != nil)
        if let retained {observationHistory=retained;pendingMoveCount=retained.pendingCount}
        trace(event:"resumed")
        return .checking
    }
    /// Explicit player confirmation clears the timing-review gate. Recording
    /// resumes through normal board verification; this does not start a clock
    /// against an unverified camera position.
    @discardableResult func confirmClockReview(black:LocalClockEngine.Side,white:LocalClockEngine.Side,resume:Bool,turn:Stone?=nil)->Bool {
        // This is the position evidence used by explicit clock review, not the
        // displayed total (which also includes independent clock receipts).
        // A receipt without a retained position must still follow the existing
        // agreed-balances + fresh-board verification recovery path.
        let count=hasDeferredMoves ? 0:tentativeHistory.pendingCount
        let locations=(0..<count).map {offset in
            tentativeHistory.candidates.reduce(into:Set<Int>()) {points,path in
                if path.moves.indices.contains(offset) {
                    points.insert(path.moves[offset]);points.formUnion(path.locationChoices[offset] ?? [])
                }
            }
        }
        let pendingNext=count%2==0 ? nextPlayer:nextPlayer.opponent
        guard !recoveryReadBlocked,storageWriter.error==nil,saveError==nil,pendingSaveError==nil,reviewSaveError==nil,state == .paused,locations.allSatisfy({!$0.isEmpty}),
              let next=hasDeferredMoves ? (turn ?? liveNextPlayer):pendingNext,
              clock.correct(black:black,white:white,blackToPlay:next == .black,moveCount:moveCount) else {return false}
        if !hasDeferredMoves {clock.acknowledgePendingTurns(locations,firstBlack:nextPlayer == .black,moveCount:moveCount)}
        if hasDeferredMoves {reviewHistory.turnOverride=next;saveReviewHistory();clock.followLiveTurn(next,at:ProcessInfo.processInfo.systemUptime)}
        do {try flushStorage()} catch {return false}
        if resume {self.resume()}
        return true
    }
    func confirmLiveTurn(_ color:Stone,at now:Double=ProcessInfo.processInfo.systemUptime) {
        guard !recoveryReadBlocked,hasDeferredMoves,state != .finished else {return}
        reviewHistory.turnOverride=color;saveReviewHistory()
        clock.followLiveTurn(color,at:now,resumeIfReady:state == .recording)
        trace(event:"live turn confirmed",now:now,extra:["nextPlayer":color.rawValue])
    }
    func noteScoredPosition(_ board:BoardSnapshot) {
        guard hasDeferredMoves else {return}
        reviewHistory.scoredPosition=DeferredMoveHistory.states(board);saveReviewHistory()
    }
    func updateInfo(_ info:SGFGame.Info) {
        guard hasGame,!recoveryReadBlocked else {return}
        let rules=game.info.rules
        game.info=info;game.info.rules=rules
        persist()
        trace(event:"game info updated")
    }
    var canEndKeepingPending:Bool {
        hasGame && state != .finished && !recoveryReadBlocked &&
        (pendingMoveCount>0 || !clock.provisionalMoves.isEmpty || hasDeferredMoves || automaticCapture != nil)
    }
    /// End play without certifying uncertain moves or discarding their receipts.
    /// This is an explicit alternative to completing verification on the board.
    func archiveForNewSetup()->Bool {
        guard hasGame else {return true}
        if state != .finished {finish(retainingPending:canEndKeepingPending)}
        guard state == .finished,!recoveryReadBlocked else {return false}
        reviewHistory.endRequested=true
        if let error=saveSession() {status="Could not archive the ended game: "+error;return false}
        return true
    }

    func finish(retainingPending:Bool=false) {
        guard !recoveryReadBlocked else {return}
        if retainingPending {
            guard canEndKeepingPending else {return}
            if automaticCapture != nil,prepareAutomaticCaptureReview()==nil {return}
            pause();clock.finish()
            reviewHistory.endRequested=true
            if let error=saveSession() {
                status="Game stopped, but the pending history could not be saved. Keep the app open and retry ending the game. \(error)"
                return
            }
            state = .finished
            status="Game ended. Pending history is retained. Choose Review unfinished moves to check it; clocks remain stopped."
            trace(event:"finished with pending history")
            return
        }
        if automaticCapture != nil {
            if prepareAutomaticCaptureReview() != nil {status="Finish reviewing the capture before ending the game. Both clocks remain stopped."}
            return
        }
        if hasDeferredMoves {
            pause();clock.finish();state = .finished;reviewHistory.endRequested=true;saveReviewHistory()
            status="Game ended. Scoring is available; resolve the red reviews before exporting the complete SGF."
            return
        }
        guard hasGame else { return }
        let unresolved=max(pendingMoveCount,unsavedStoneCount)
        if unresolved>0 {
            pause()
            status="Not finished: \(unresolved) move\(unresolved==1 ? "":"s") still need verification. Review the retained moves, or choose End and review later to stop this game without discarding them."
            trace(event:"finish needs unresolved moves")
            return
        }
        awaitingFirstStart=false;announceFirstStart=false
        clock.finish()
        state = .finished; resetPending(); resetObservationHistory(); resetWarningMonitor(); status="Recording finished. Review or save the game; no result has been inferred."; persist();trace(event:"finished")
    }
    /// Reopen only the review controls. Live recording still requires Resume
    /// and the existing clock-review and fresh-board verification checks.
    func reopenUnfinishedReview() {
        guard state == .finished,hasUnfinishedReviews,!recoveryReadBlocked else {return}
        let previous=reviewHistory.endRequested
        reviewHistory.endRequested=false
        saveReviewHistory(wait:true)
        guard reviewSaveError==nil else {reviewHistory.endRequested=previous;return}
        clock.pause("Reviewing unfinished moves · clocks stopped")
        state = .paused;browsingHistory=false;reviewIndex=moveCount
        status="Review the retained moves. Clocks remain stopped; Resume requires clock review and a fresh board check when needed."
        trace(event:"unfinished review reopened")
    }
    func seek(_ index:Int) {
        guard hasGame else { return }
        pause(); reviewIndex=max(0,min(index,moveCount))
    }
    func browse(_ index:Int) {
        guard hasGame else {return}
        browsingHistory=true;reviewIndex=max(0,min(index,moveCount))
    }
    func returnToLatest() {browsingHistory=false;if hasGame {reviewIndex=moveCount}}
    private func clearBlock() { blockedSince=nil; blockedKind=nil; needsAttention=false; attentionMessage=nil }
    func acknowledgeAttention() { attentionMessage=nil }
    private func reject(_ message:String,kind:BlockKind = .conflict) {
        resetPending(); verificationFrames=0; boardReadyForPass=false; status=message
        guard state == .recording, let now=lastTime else { return }
        if blockedSince == nil || blockedKind != kind { blockedSince=now; blockedKind=kind }
        let delay = kind == .settling ? 10.0 : 3.0
        if now-blockedSince!>=delay && !needsAttention {
            needsAttention=true
            attentionMessage=kind == .settling
                ? "\(message) Observations are being retained."
                : "Please stop playing. Last saved: move \(moveCount). \(message)"
            warningMonitor.noteSound(now:now)
            trace(event:"recording warning: persistent blockage",now:now)
            onAttention?()
        }
    }
    private func stableEvidence(_ key:String,unknown:Set<Int>,now:Double)->Bool {
        let ready=stable(key,now:now)
        for index in unknown { pendingUnknownCounts[index,default:0] += 1 }
        // Empty points seen clearly at least twice in this same candidate window
        // are resolved. A moving fringe of empty-point flicker must not accumulate
        // forever; every occupied/captured point is still checked on every frame.
        let unresolved=pendingUnknownCounts.values.filter { pendingCount-$0<2 }.count
        if ready && unresolved>unclearLimit {
            reject("Too many intersections became uncertain during this move. Keep hands out of view.",kind:.settling)
            return false
        }
        // Clear evidence breaks a continuous blockage even while the move is
        // still accumulating confirmation frames. Do not carry a hand's earlier
        // obscuration time into a later one-frame glitch.
        blockedSince=nil; blockedKind=nil
        return ready
    }
    private func beginTrace(append:Bool=false,createIfMissing:Bool=false) {
        journal?.close();journal=nil;diagnosticError=nil;observationNumber=0
        guard let url=autosaveURL?.deletingPathExtension().appendingPathExtension("observations.jsonl") else {return}
        journal=RecordingJournal(url:url,append:append,createIfMissing:createIfMissing) { [weak self] message in
            guard self?.journal?.url==url else {return}
            self?.diagnosticError="Could not save recording diagnostics: \(message)"
        }
    }
    /// Only a successful export of this exact, finished game releases diagnostics.
    @discardableResult func discardFinishedObservationLog(exportedSGF:String,keepDiagnostics:Bool)throws->Bool {
        guard !keepDiagnostics,state == .finished,!hasUnfinishedReviews,!recoveryReadBlocked,
              exportedSGF==sgf(),let url=autosaveURL?.deletingPathExtension().appendingPathExtension("observations.jsonl") else {return false}
        if let journal {try journal.discard();self.journal=nil}
        else {try storageWriter.perform {if FileManager.default.fileExists(atPath:url.path) {try FileManager.default.removeItem(at:url)}}}
        return true
    }
    func logAutomaticClockPause(_ pause:LocalGameClock.AutomaticPause) {
        guard hasGame else {return}
        trace(event:"clock automatically paused",extra:["pauseReason":pause.reason,"pauseStartedAt":pause.recordedAt.timeIntervalSince1970])
    }
    func logAlignmentCheck(_ report:[String:Any],decision:String,now:Double) {
        guard hasGame else {return}
        trace(event:"grid alignment check",now:now,extra:["alignment":report,"alignmentDecision":decision])
    }
    func logAutomaticClockResume() {
        guard hasGame else {return}
        trace(event:"clock automatically resumed",extra:["playerToPlay":clock.engine.blackToPlay ? "Black":"White"])
    }
    func logClockDiagnostic(_ details:[String:Any],now:Double) {
        trace(event:details["event"] as? String ?? "clock diagnostic",now:now,extra:["periodChange":details])
    }
    func logSpeech(_ event:String,details:[String:Any]) {
        guard hasGame else {return}
        trace(event:"speech "+event,extra:details)
    }
    private func trace(event:String,observation:BoardObservation?=nil,now:Double?=nil,extra:[String:Any]=[:]) {
        let history=pausedTentativeHistory ?? observationHistory
        var entry:[String:Any] = ["event":event,"time":Date().timeIntervalSince1970,"state":String(describing:state),
            "moveCount":moveCount,"synchronized":synchronized,"pendingFrames":pendingCount,"status":status,"unconfirmedMoves":pendingMoveCount,"bufferedFrames":observationHistory.frameCount,"unsavedStoneCandidates":unsavedStoneCount,"needsAttention":needsAttention,"unclearPointCount":unclearPointCount,"adjustmentPoints":adjustmentIssues.keys.sorted(),"recordingProblem":needsAttention ? recordingProblemTitle:"","localEvidenceRuns":localEvidenceRunCount,"localEvidenceSamples":localEvidenceSampleCount,"usedLocalEvidence":observationHistory.usedLocalEvidence,
            "tentativeSequences":history.tentativeSequences,"awaitingClarity":history.awaitingClarity,
            "retainedWitnesses":history.retainedWitnessCount,
            "localCandidatePoints":history.localEvidence.unresolvedPoints(base:player.board.grid.flatMap{$0}.map{$0 == .black ? .black : $0 == .white ? .white : .empty}).sorted(),
            "tentativeConfidence":history.moveConfidence.map{["point":$0.point as Any? ?? NSNull(),"level":$0.level,"clearSightings":$0.clearSightings,"requiredSightings":$0.requiredSightings,"orderSupported":$0.orderSupported,"alternatives":$0.alternatives,"placementUncertain":$0.placementUncertain]}]
        entry["visibilityWarning"]=visibilityWarning
        if let now { entry["uptime"]=now }
        if let observation {
            if let hand=observation.handObstructed {entry["handObstructed"]=hand}
            if let stamp=observation.capturedAt {entry["captureUptime"]=stamp}
            entry["lightingBlocked"]=observation.lightingBlocked
            // Occupancy is already preserved in position. Parallel numeric
            // arrays retain raw quality without 361 repeated field dictionaries.
            entry["evidenceSchemaVersion"]=1
            entry["readingConfidence"]=observation.readings.map(\.confidence)
            entry["readingDelta"]=observation.readings.map(\.delta)
            if observation.size<=0 || observation.readings.enumerated().contains(where:{$0.element.row != $0.offset/observation.size || $0.element.col != $0.offset%observation.size}) {
                entry["readingCoordinates"]=observation.readings.map{[$0.row,$0.col]}
            }
            if let estimate=observation.clockPressEstimate,let data=try? JSONEncoder().encode(estimate),let value=try? JSONSerialization.jsonObject(with:data) {entry["clockPressEstimate"]=value}
            if let notice=observation.notice { entry["detectionNotice"]=notice }
            observationNumber += 1; entry["observation"]=observationNumber; entry["size"]=observation.size
            let candidates=Set(history.tentativeSequences.flatMap{$0})
            if !candidates.isEmpty {
                entry["assignmentOffsets"]=Dictionary(uniqueKeysWithValues:observation.assignmentOffsets.map{(String($0.key),$0.value)})
                entry["candidateReadings"]=observation.readings.filter {reading in
                    candidates.contains{abs($0/observation.size-reading.row)+abs($0%observation.size-reading.col)<=1}
                }.map{["point":$0.row*observation.size+$0.col,"occupancy":$0.occupancy.rawValue,"confidence":$0.confidence] as [String:Any]}
            }
            entry["trackedAssignments"]=Dictionary(uniqueKeysWithValues:observation.trackedAssignments.map{(String($0.key),$0.value)})
            if !observation.centeringEvidence.isEmpty,
               let data=try? JSONEncoder().encode(observation.centeringEvidence),
               let value=try? JSONSerialization.jsonObject(with:data) {entry["centeringEvidence"]=value}
            entry["position"]=observation.signature.map { $0 == .black ? "B" : $0 == .white ? "W" : $0 == .empty ? "." : "?" }.joined()
        }
        entry.merge(extra) {_,new in new}
        if clock.enabled {
            entry["clock"]=["running":clock.running,"blackSeconds":clock.engine.black.remaining,"whiteSeconds":clock.engine.white.remaining,
                "blackToPlay":clock.engine.blackToPlay,"blackPeriods":clock.engine.black.periods,"whitePeriods":clock.engine.white.periods,
                "needsCorrection":clock.needsCorrection,"notice":clock.notice,"automaticPauseReason":clock.automaticPause?.reason ?? ""]
        }
        if event == "observation",state == .recording,let now,let path=observationHistory.bestCandidate {
            for (offset,evidence) in pendingConfidence.enumerated() {
                guard let point=evidence.point,path.moves.indices.contains(offset),path.moves[offset]==point,
                      let first=path.witnesses.first(where:{$0.depth>offset && !$0.unknown.contains(point)}) else {continue}
                let candidateKey="\(moveCount+offset+1)/\(point)"
                if reviewStarts[candidateKey] == nil {reviewStarts[candidateKey]=first.time>=timingEpoch ? first.time:now}
                let elapsed=now-reviewStarts[candidateKey]!
                let reason=elapsed>=5 ? "slow move" : elapsed>=2 && (evidence.level != "high" || evidence.placementUncertain) ? "uncertain move" : nil
                guard let reason else {continue}
                let key="\(moveCount+offset+1)/\(point)/\(reason)"
                guard reviewTriggers.insert(key).inserted else {continue}
                var review:[String:Any]=["event":"local move review","reason":reason,"uptime":now,"time":Date().timeIntervalSince1970,
                    "game":autosaveURL?.lastPathComponent ?? timingRun,"mode":"local","point":point,"size":game.boardSize,
                    "moveNumber":moveCount+offset+1,"elapsedSeconds":elapsed,"confidenceLevel":evidence.level,
                    "placementUncertain":evidence.placementUncertain,"labelsAreGroundTruth":false]
                if let folder=onEvidenceCapture?(review) {review["evidenceCaptureFolder"]=folder}
                var reviews=entry["moveReviews"] as? [[String:Any]] ?? [];reviews.append(review);entry["moveReviews"]=reviews
            }
        }
        for value in entry["moveTimings"] as? [[String:Any]] ?? [] {
            guard let seconds=value["seconds"] as? Double,seconds>=5,
                  let number=value["moveNumber"] as? Int,let point=value["point"] as? Int,
                  reviewTriggers.insert("\(number)/\(point)/slow move").inserted else {continue}
            var review:[String:Any]=["event":"local move review","reason":"slow move","uptime":now ?? ProcessInfo.processInfo.systemUptime,
                "time":Date().timeIntervalSince1970,"game":autosaveURL?.lastPathComponent ?? timingRun,"mode":"local",
                "size":game.boardSize,"point":point,"moveNumber":number,"elapsedSeconds":seconds,"labelsAreGroundTruth":false]
            if let folder=onEvidenceCapture?(review) {review["evidenceCaptureFolder"]=folder}
            var reviews=entry["moveReviews"] as? [[String:Any]] ?? [];reviews.append(review);entry["moveReviews"]=reviews
        }
        if event.hasPrefix("recording warning:"),state == .recording,reviewTriggers.insert("warning/\(moveCount)").inserted {
            var review:[String:Any]=["event":"local move review","reason":"Unrecorded stones warning","uptime":now ?? ProcessInfo.processInfo.systemUptime,
                "time":Date().timeIntervalSince1970,"game":autosaveURL?.lastPathComponent ?? timingRun,"mode":"local",
                "size":game.boardSize,"moveNumber":moveCount+1,"labelsAreGroundTruth":false]
            if let folder=onEvidenceCapture?(review) {review["evidenceCaptureFolder"]=folder}
            entry["moveReviews"]=[review]
        }
        onDiagnosticEvent?(entry)
        let url=journal?.url
        journal?.append(entry) { [weak self] message in
            guard self?.journal?.url==url else {return}
            self?.diagnosticError="Could not save recording diagnostics: \(message)"
        }
    }

    private func observeEmptyView(_ observation:BoardObservation, now:Double) {
        if let last=emptyViewLast, now<=last { return }
        emptyViewVerified = false
        let readings = observation.readings
        let unknown = Set(readings.indices.filter { readings[$0].occupancy == .uncertain })
        guard [9,13,19].contains(observation.size), readings.count == observation.size * observation.size,
              unknown.count <= max(2,readings.count/20),
              readings.enumerated().allSatisfy({ $0.element.row == $0.offset/observation.size &&
                  $0.element.col == $0.offset%observation.size && $0.element.occupancy.stone == nil }) else {
            emptyViews.removeAll(); emptyViewLast = now; return
        }
        if emptyViewSize != observation.size { emptyViews.removeAll() }
        emptyViewSize = observation.size
        emptyViewLast = now
        emptyViews.removeAll { now-$0.time > 1.5 }
        emptyViews.append((now,unknown))
        guard emptyViews.count >= 5, let first=emptyViews.first, now-first.time >= 0.8 else {return}
        // Shadows can flicker at different points in successive frames. Every
        // point still needs repeated positive empty readings, including a recent one.
        let questionable = emptyViews.reduce(into:Set<Int>()) { $0.formUnion($1.unknown) }
        emptyViewVerified = questionable.allSatisfy { point in
            let clear = emptyViews.filter { !$0.unknown.contains(point) }
            return clear.count >= 3 && clear.last.map { now-$0.time <= 0.8 } == true
        }
    }
    /// Like empty-board setup, assemble fresh positive evidence across frames.
    /// Unknown is never evidence of empty. A concrete contradiction invalidates
    /// that point's earlier evidence; every handicap stone must stay visible.
    private func handicapSetupVerified(_ readings:[Occupancy],expected:[Occupancy],now:Double)->Bool {
        guard readings.filter({$0 == .uncertain}).count <= max(2,readings.count/20),
              readings.indices.allSatisfy({expected[$0] != .black || readings[$0] == .black}) else {
            handicapViews=[];return false
        }
        handicapViews.removeAll {now-$0.time > 1.5}
        handicapViews.append((now,readings))
        guard handicapViews.count>=5,let first=handicapViews.first,now-first.time>=0.8 else {return false}
        return readings.indices.allSatisfy {point in
            if expected[point] == .black {return true}
            guard readings[point].stone == nil else {return false}
            let contradiction=handicapViews.lastIndex {$0.readings[point].stone != nil}
            let eligible=handicapViews.dropFirst(contradiction.map {$0+1} ?? 0)
            let clear=eligible.filter {$0.readings[point] == .empty}
            return clear.count>=3 && clear.last.map {now-$0.time<=0.8} == true
        }
    }
    var activityLabel:String {
        switch state {
        case .idle:return "Recording not started"
        case .verifying:return game.handicap>0 ? "Not recording yet · Verify handicap stones" : "Not recording yet · Waiting for empty board"
        case .recording:if hasDeferredMoves {return "Recording later moves · \(reviewHistory.unresolved) reviews needed"};if retainingTentativeMoves {return "Recording · \(moveCount) confirmed · \(pendingMoveCount) tentative"};if needsAttention { return "Recording blocked · \(moveCount) moves recorded" }; return synchronized ? "Recording · \(moveCount) moves recorded" : "Checking board · \(moveCount) moves recorded"
        case .paused:return "Paused · \(moveCount) saved · \(pendingMoveCount) pending"
        case .finished:return "Recording finished · \(moveCount) moves recorded"
        }
    }


    @Published private(set) var handOverBoard=false
    @Published private(set) var automaticCaptureStatus:String?
    @Published private(set) var automaticCaptureConflictPoints=[Int]()
    var onCaptureConflictChanged:((Bool)->Void)?
    private var captureConflictMonitor=CaptureConflictMonitor()
    private func clearCaptureConflictEvidence() {
        captureConflictMonitor.interrupt()
        if !automaticCaptureConflictPoints.isEmpty {
            automaticCaptureConflictPoints=[];onCaptureConflictChanged?(false)
        }
    }
    private func updateCaptureConflictEvidence(_ capture:AutomaticCapture,observation:BoardObservation,now:Double,readings:[Occupancy]?=nil) {
        guard observation.handObstructed == false else {clearCaptureConflictEvidence();return}
        let announce=captureConflictMonitor.update(capture.conflictingPoints(readings ?? observation.signature),now:now)
        if automaticCaptureConflictPoints != captureConflictMonitor.points || announce {
            automaticCaptureConflictPoints=captureConflictMonitor.points
            if announce {trace(event:"capture conflict warning",now:now,extra:["points":automaticCaptureConflictPoints])}
            onCaptureConflictChanged?(announce)
        }
    }
    private var automaticCapture:AutomaticCapture?
    private var captureReadings:[Occupancy]?
    private var provisionalRemovalPlan:AutomaticCapture? {
        guard clock.provisionalCapturePaused,let source=clock.automaticCapturePosition,
              case .capture(let plan,_)=ProvisionalPlay.removal(history:tentativeHistory,game:game,readings:source,
                minimum:clock.engine.settings.capturePauseMinimum,timedCount:clock.lastTimedMove-moveCount,includingCompleted:true) else {return nil}
        return plan
    }
    private var unheldCaptureGuidance:AutomaticCapture?
    private var unheldCaptureClearViews:[Double]=[]
    private func updateUnheldCaptureGuidance(_ observation:BoardObservation,before:[Occupancy],now:Double) {
        if hasDeferredMoves || unheldCaptureGuidance.map({$0.before != before}) == true {
            unheldCaptureGuidance=nil;unheldCaptureClearViews=[]
        }
        guard !hasDeferredMoves else {return}
        guard observation.handObstructed == false else {unheldCaptureClearViews=[];return}
        let readings=observation.signature
        if let capture=unheldCaptureGuidance {
            let later=clock.provisionalMoves.filter{$0.number>moveCount+1}.flatMap{$0.observedLocations ?? []}
            // A new identity on a captured intersection is not the old prisoner.
            let reused = !Set(later).isDisjoint(with:capture.captured.union([capture.point]))
            let conflict=capture.captured.contains{readings[$0] != .uncertain && readings[$0] != .empty && readings[$0] != capture.before[$0]}
                || (readings[capture.point] != .uncertain && readings[capture.point] != capture.target[capture.point])
            if reused {unheldCaptureGuidance=nil;unheldCaptureClearViews=[];return}
            if conflict {unheldCaptureGuidance=nil;unheldCaptureClearViews=[]}
            else if capture.captured.allSatisfy({readings[$0] == .empty && observation.readings[$0].confidence>=0.9}) {
                if let last=unheldCaptureClearViews.last,now-last>1.5 {unheldCaptureClearViews=[]}
                if unheldCaptureClearViews.last.map({now>$0}) ?? true {unheldCaptureClearViews.append(now)}
                if unheldCaptureClearViews.count>=5,let first=unheldCaptureClearViews.first,now-first>=0.8 {
                    unheldCaptureGuidance=nil;unheldCaptureClearViews=[]
                }
                return
            } else {unheldCaptureClearViews=[];return}
        }
        if let plan=AutomaticCapture.find(game:game,readings:readings,minimum:1)
            ?? AutomaticCapture.pendingGuidance(game:game,moves:clock.provisionalMoves,readings:readings),
           observation.readings[plan.point].confidence>=0.9,
           plan.captured.allSatisfy({observation.readings[$0].confidence>=0.9}) {
            unheldCaptureGuidance=plan;unheldCaptureClearViews=[]
        }
    }
    func captureRemovalInstruction(orientation:BoardOrientation)->String? {
        guard let plan=captureProgressPlan else {return nil}
        let remaining=Set(captureProgressRemaining ?? [])
        let places=remaining.sorted().map{BoardCoordinates.name(point:$0,size:game.boardSize,orientation:orientation)}.joined(separator:", ")
        let action=remaining.isEmpty ? "Captured intersections appear empty. Keep hands clear while removal is verified."
            : "Remove the captured \(plan.color == .white ? "black":"white") \(remaining.count == 1 ? "stone":"stones") at \(places). If already removed, keep hands clear for verification."
        return action + (clock.running ? " Play and clocks can continue. Original move times are retained.":" Original move times are retained.")
    }
    var captureProgressPlan:AutomaticCapture? {
        if let held=automaticCapture ?? provisionalRemovalPlan {return held}
        guard let plan=unheldCaptureGuidance,let board=positions.last,
              plan.before==DeferredMoveHistory.states(board) else {return nil}
        return plan
    }
    var captureProgressRemaining:[Int]? {
        guard let plan=captureProgressPlan else {return nil}
        let readings=adjustmentObservation ?? plan.source
        return plan.captured.filter{readings[$0] != .empty}.sorted()
    }
    var automaticCaptureIssuePoints:Set<Int>? {(automaticCapture ?? provisionalRemovalPlan).map{$0.captured.union([$0.point])}}
    var automaticCaptureRemainingPoints:[Int]? {
        guard let capture=automaticCapture ?? provisionalRemovalPlan else {return nil}
        let readings=captureReadings?.count==capture.source.count ? captureReadings!:capture.source
        return capture.captured.filter{readings[$0] != .empty}.sorted()
    }
    var automaticCaptureHasUncertainPoints:Bool {
        guard let capture=automaticCapture ?? provisionalRemovalPlan,let readings=captureReadings,
              readings.count==capture.source.count else {return false}
        return capture.captured.contains{readings[$0] == .uncertain}
    }
    private var captureCandidate:(plan:AutomaticCapture,first:Double,last:Double,samples:Int,completedViews:[Double])?
    private var captureClearViews:[Double]=[]
    private var clearBoardTiming=ClearBoardTiming()
    private var shadowEvidence=ShadowEvidence()
    private(set) var observationEvidence=ObservationEvidence()
    private var shadowProtectedPoints:Set<Int> {
        var points=Set(clock.provisionalMoves.flatMap{$0.observedLocations ?? []})
        for path in observationHistory.candidates {
            for index in path.locked.union(path.playerConfirmed) where path.moves.indices.contains(index) {points.insert(path.moves[index])}
            for index in path.moves.indices where index<clock.lastTimedMove-moveCount {points.insert(path.moves[index])}
        }
        return points
    }
    private var handMotionTiming=HandMotionTiming()
    func observeHandMotion(_ pose:HandMotionPose?,at time:Double,source:String,visual:HandOutlineTracker.Result?=nil)->ClockPressEstimate? {
        let estimate:ClockPressEstimate?
        if let visual {handMotionTiming.reset();estimate=visual.estimate}
        else {estimate=handMotionTiming.observe(pose,at:time,size:game.boardSize,source:source)}
        if let estimate,let data=try? JSONEncoder().encode(estimate),let json=try? JSONSerialization.jsonObject(with:data) {
            trace(event:"hand-clear clock boundary",now:time,extra:["clockPressEstimate":json])
        }
        return estimate
    }
    func noteHandClear() {
        if handOverBoard {trace(event:"hand obstruction cleared")}
        handOverBoard=false
    }
    func noteHandObstruction(now:Double = ProcessInfo.processInfo.systemUptime,capturedAt:Double?=nil) {
        invalidateTakeBackCamera()
        retainedTurnResumeViews=nil
        stoneLedger?.interrupt();cleanupExcludedPoints=[]
        clock.noteCameraObservation(at:capturedAt ?? now,now:now)
        if clock.takeObservationGapHold() {
            suspendVision("Board processing fell behind. Checking a fresh view before continuing.",preserveOrder:true)
        }
        guard now.isFinite,lastCameraTime.map({now>$0}) ?? true else {return}
        if state == .recording && !handInterruptedTurnOrder {
            handInterruptedTurnOrder=true
            checkpointPendingMoves()
        }
        if let lastCameraTime,now-lastCameraTime>1.5 {
            suspendVision("Checking the board after a camera interruption.",preserveOrder:true)
        }
        // A fresh obstructed frame proves camera continuity, never stone placement.
        lastCameraTime=now
        let shadowTime=capturedAt ?? now
        let discounts=shadowEvidence.noteHandSamples(at:shadowTime,protected:shadowProtectedPoints)
        let suspect=discounts.reduce(into:Set<Int>()){$0.formUnion($1.points)}
        if !suspect.isEmpty,state == .recording,automaticCapture==nil,!clock.provisionalCapturePaused,captureCandidate==nil {
            let since=shadowTime-ShadowEvidence.handLookback
            var revisions=[[String:Any]]()
            for discount in discounts {
                clearBoardTiming.discountDarkReadings(discount.points,at:discount.capturedAt)
                observationHistory.discountDarkReadings(discount.points,at:discount.processedAt)
                let id=observationEvidence.discount(capturedAt:discount.capturedAt,points:discount.points,reason:"subsequent hand entry",now:now)
                var revision:[String:Any]=["captureUptime":discount.capturedAt,"processedUptime":discount.processedAt,"points":discount.points.sorted()]
                if let id {revision["observationID"]=id};revisions.append(revision)
            }
            reviewHistory.interrupt()
            let base=reviewHistory.latest ?? DeferredMoveHistory.states(player.board)
            clock.pendingTurnEvidence=clearBoardTiming.pendingTurn(base:base,excluding:shadowProtectedPoints,
                color:clock.engine.blackToPlay ? .black:.white,after:timingEpoch)
            trace(event:"shadow evidence discounted retrospectively",now:now,
                  extra:["shadowPoints":suspect.sorted(),"shadowSinceUptime":since,"shadowThroughUptime":shadowTime,
                         "shadowSamples":revisions])
        }
        clearBoardTiming.noteHand(at:shadowTime)
        if !handOverBoard {trace(event:"hand obstruction began",now:now,extra:["captureUptime":capturedAt ?? now])}
        handOverBoard=true;captureClearViews=[];provisionalTimingBlockedSince=nil;unobservedTurnView=nil
        observeVisibility(blocked:true,now:capturedAt ?? now)
        clearCaptureConflictEvidence()
        // Hand re-entry proves continuity, not a contradiction of a placement
        // already seen. Preserve the candidate, but require fresh final views.
        if let candidate=captureCandidate,now-candidate.first>120 {captureCandidate=nil}
        captureCandidate?.completedViews=[]
        reviewCameraWitnesses=[];reviewCameraPosition=nil;reviewCameraRevision += 1
        if state == .recording {status="Waiting for hands to clear the board. Saved moves are preserved."}
    }
    /// Move an automatic hold into the existing explicit review/photo workflow.
    /// Persist that review before releasing the hold; failures remain retryable.
    func prepareAutomaticCaptureReview()->UUID? {
        guard let capture=automaticCapture,!hasDeferredMoves else {return nil}
        pause()
        let previous=reviewHistory
        reviewHistory.anchorSignature=checkpointSignature;reviewHistory.baseMove=moveCount
        let number=(reviewHistory.reviews.compactMap(\.reviewNumber).max() ?? 0)+1
        let now=ProcessInfo.processInfo.systemUptime
        let section=DeferredMoveHistory.Section(reviewNumber:number,before:capture.before,after:capture.source,
            reason:"Capture removal needs checking.",firstSeen:now,confirmedAt:now)
        reviewHistory.sections.append(section)
        saveReviewHistory()
        if reviewSaveError != nil {reviewHistory=previous;return nil}
        automaticCapture=nil;automaticCaptureStatus=nil;captureCandidate=nil;captureClearViews=[]
        clearCaptureConflictEvidence()
        clock.releaseAutomaticCapture()
        clock.recover(toBlack:nextPlayer == .black,reason:"Automatic capture switched to manual review. Check both clock times before resuming.",at:now)
        status="Check the capture or its camera photo. Both clocks remain stopped."
        return section.id
    }
    private func resetAutomaticCapture() {
        clearCaptureConflictEvidence()
        captureReadings=nil
        automaticCapture=nil;automaticCaptureStatus=nil;captureCandidate=nil;captureClearViews=[];clearBoardTiming.reset();shadowEvidence.reset();handMotionTiming.reset();handOverBoard=false
    }
    /// Manual pause stops acceptance and timing, not read-only removal guidance.
    /// Do not accumulate completion views here: Resume needs fresh verification.
    private func updatePausedCaptureGuidance(_ observation:BoardObservation) {
        guard state == .paused,let capture=automaticCapture ?? provisionalRemovalPlan,
              observation.handObstructed == false,!observation.lightingBlocked,
              observation.size==game.boardSize,observation.readings.count==capture.source.count,
              observation.readings.enumerated().allSatisfy({$0.element.row==$0.offset/game.boardSize && $0.element.col==$0.offset%game.boardSize}) else {return}
        let readings=observation.signature
        captureReadings=readings
        let remaining=capture.captured.filter{readings[$0] != .empty}.count
        automaticCaptureStatus = !automaticCaptureConflictPoints.isEmpty
            ? "Clocks remain paused. The camera and recorded board disagree. Compare the highlighted intersections before correcting anything."
            : automaticCaptureHasUncertainPoints
            ? "Some captured intersections are unclear. If the stones are already removed, keep hands clear while the camera checks. Both clocks remain paused. Press Resume to continue checking."
            : remaining>0
            ? "Remove the remaining \(remaining) captured \(remaining == 1 ? "stone" : "stones"), then move hands clear. Both clocks remain paused. Press Resume to continue checking."
            : "Captured points appear empty. Press Resume to verify the complete position. Both clocks remain paused."
    }
    /// Intercept a confidently identified removal before it becomes a generic
    /// chronology review. Only the fully verified target is eventually recorded.
    private func handleAutomaticCapture(_ observation:BoardObservation,now:Double)->Bool {
        let readings=observation.signature
        captureReadings=readings
        let stamp=observation.capturedAt.flatMap { $0.isFinite && $0<=now && now-$0<1.5 ? $0:nil } ?? now
        if let capture=automaticCapture {
            updateCaptureConflictEvidence(capture,observation:observation,now:now)
            let ready=observation.handObstructed == false && capture.matchesCompleted(readings)
            let cancelled=readings==capture.before
            if ready || cancelled {
                if let last=captureClearViews.last,stamp<=last {return true}
                if let last=captureClearViews.last,stamp-last>0.5 {captureClearViews=[]}
                // A base-position reading must not share target-position evidence.
                let key=cancelled ? "capture cancelled":"capture cleared"
                if pendingKey != key {captureClearViews=[];pendingKey=key}
                captureClearViews.append(stamp)
                if captureClearViews.count>=5,let first=captureClearViews.first,stamp-first>=0.8 {
                    automaticCapture=nil;automaticCaptureStatus=nil;captureClearViews=[];captureCandidate=nil
                    clearCaptureConflictEvidence()
                    if cancelled {
                        clock.abandonAutomaticCapture(blackToPlay:nextPlayer == .black,at:now)
                        status="The expected capture was not completed. Check clock times before continuing."
                    } else {
                        appendVerifiedSequence([capture.point],boards:[capture.board],now:now)
                        synchronized=true;boardReadyForPass=true
                        if saveError != nil || pendingSaveError != nil {clock.pause("Capture needs saving before clocks resume",at:now)}
                        clock.finishAutomaticCapture(at:first,now:now)
                        trace(event:"automatic capture removal complete",now:now,extra:["captured":capture.captured.count,"clearFrameTime":first])
                    }
                    return true
                }
            } else {captureClearViews=[]}
            let remaining=capture.captured.filter {readings[$0] != .empty}.count
            automaticCaptureStatus = !automaticCaptureConflictPoints.isEmpty
                ? "Clocks remain paused. The camera and recorded board disagree. Compare the highlighted intersections before correcting anything."
                : automaticCaptureHasUncertainPoints
                ? "Some captured intersections are unclear. If the stones are already removed, keep hands clear while the camera checks. Both clocks stay stopped."
                : remaining>0
                ? "Remove the remaining \(remaining) captured \(remaining == 1 ? "stone" : "stones"), then move hands clear. Both clocks stay stopped."
                : "Captured points are empty. Keep hands clear while the complete position is verified."
            status=automaticCaptureStatus!;return true
        }
        guard clock.canBeginAutomaticCapture,!hasDeferredMoves,observation.handObstructed == false else {
            captureCandidate=nil;return false
        }
        if let candidate=captureCandidate,stamp-candidate.first>120 {captureCandidate=nil}
        // A complete target can confirm an earlier incomplete capture even if
        // there was never time for three clear views between removal trips.
        let retained=captureCandidate.flatMap { candidate -> AutomaticCapture? in
            guard clock.engine.settings.capturePauseMinimum>=2,
                  candidate.plan.captured.count>=clock.engine.settings.capturePauseMinimum,
                  candidate.plan.matchesRemoval(readings) else {return nil}
            return candidate.plan
        }
        guard let plan=retained ?? AutomaticCapture.find(game:game,readings:readings,minimum:clock.engine.settings.capturePauseMinimum) else {
            if captureCandidate != nil {captureTimingUnresolved=true}
            captureCandidate=nil;return false
        }
        guard observation.readings[plan.point].confidence>=0.9,
              (observation.assignmentOffsets[plan.point] ?? 0)<0.24 else {captureCandidate=nil;return false}
        captureTimingUnresolved=false
        if let candidate=captureCandidate,candidate.plan.point==plan.point,candidate.plan.target==plan.target {
            guard stamp>candidate.last else {return true}
            captureCandidate=(plan,candidate.first,stamp,candidate.samples+1,candidate.completedViews)
        } else {captureCandidate=(plan,stamp,stamp,1,[])}
        if plan.matchesCompleted(readings) {
            if let last=captureCandidate?.completedViews.last,stamp-last>0.5 {captureCandidate?.completedViews=[]}
            captureCandidate?.completedViews.append(stamp)
        } else {captureCandidate?.completedViews=[]}
        guard let candidate=captureCandidate,candidate.samples>=3,stamp-candidate.first>=0.4 else {
            status="Checking the capture. Remove captured stones, then move hands clear.";return true
        }
        guard clock.beginAutomaticCapture(at:candidate.first,now:now,position:plan.source) else {captureCandidate=nil;return false}
        automaticCapture=plan;captureClearViews=candidate.completedViews;synchronized=false;boardReadyForPass=false
        clearCaptureConflictEvidence()
        resetObservationHistory();resetPending()
        if !captureClearViews.isEmpty {pendingKey="capture cleared"}
        automaticCaptureStatus="Remove the captured stones, then move hands clear. Both clocks are stopped."
        status=automaticCaptureStatus!
        trace(event:"automatic capture removal pause",now:now,extra:["captured":plan.captured.count,"firstFrameTime":candidate.first])
        return true
    }

    func consume(_ rawObservation:BoardObservation, now:Double) {
        var observation=rawObservation
        guard !recoveryReadBlocked,now.isFinite else {return}
        if let stamp=observation.capturedAt {
            guard stamp.isFinite,stamp<=now,now-stamp<1.5,
                  lastConsumedCaptureTime.map({stamp>$0}) ?? true else {return}
            lastConsumedCaptureTime=stamp
        }
        if isCheckingTakeBack,var verification=takeBackVerification {
            verification.observe(observation,now:now)
            takeBackVerification=verification
            trace(event:"take back observation",observation:observation,now:now)
            onObservationProcessed?(observation,now)
            return
        }
        let observationID=observationEvidence.append(rawObservation,processedAt:now)
        if observation.handObstructed == true {
            noteHandObstruction(now:now,capturedAt:observation.capturedAt);onObservationProcessed?(observation,now);return
        }
        var shadowPoints=Set<Int>()
        if state == .recording,automaticCapture==nil,!clock.provisionalCapturePaused,captureCandidate==nil,provisionalCaptureEvidence==nil {
            let base=reviewHistory.latest ?? DeferredMoveHistory.states(player.board)
            shadowPoints=shadowEvidence.discount(observation,base:base,protected:shadowProtectedPoints,at:observation.capturedAt ?? now,processedAt:now)
            observationEvidence.discount(capturedAt:observation.capturedAt ?? now,points:shadowPoints,reason:"shadow-prone reading",now:now)
            observation=observation.discountingDarkReadings(shadowPoints)
        }
        handOverBoard=false
        noteReviewCamera(observation,now:now)
        reconcileRestoredMissingStones(observation,now:now)
        // Let this fresh frame clear a resolved contradiction before deciding
        // whether the same frame confirms a move. Each timestamp is counted once.
        if deferredLocationsEnabled,hasGame,state != .finished {
            do {try synchronizeStoneLedger()}
            catch {pendingSaveError=error.localizedDescription;clock.pause("Recording identity needs review",at:now);return}
            let originalLocations=Dictionary(uniqueKeysWithValues:clock.provisionalMoves.map{($0.number,Set($0.observedLocations ?? []))})
            cleanupExcludedPoints=stoneLedger?.observe(observation.turnEvidenceObservation,now:now,originalLocations:originalLocations) ?? []
            do {try resolveObservedLocations(at:observation.capturedAt ?? now)}
            catch {pendingSaveError=error.localizedDescription;clock.pause("Recording identity needs review",at:now);return}
        }
        updateAdjustmentGuidance(observation,now:now)
        defer {
            checkpointPendingMoves()
            if deferredLocationsEnabled { pendingMoveCount=max(pendingMoveCount,clock.provisionalMoves.count) }
            onObservationProcessed?(observation,now)
            if hasGame {
                trace(event:"observation",observation:rawObservation,now:now,extra:["observationID":observationID,
                    "shadowPoints":shadowPoints.sorted(),
                    "interpretedPosition":observation.signature.map{$0 == .black ? "B":$0 == .white ? "W":$0 == .empty ? ".":"?"}.joined()])
            }
        }
        if timingNeedsFreshEpoch {timingEpoch=now;timingNeedsFreshEpoch=false}
        if observation.lightingBlocked {
            let reason = observation.notice ?? "Waiting for a readable board."
            if lastTime != nil || emptyViewLast != nil || ((state == .recording || state == .verifying) && status != reason) {
                suspendVision(reason,preserveObservations:true)
            }
            return
        }
        if let stamp=observation.capturedAt {clock.noteCameraObservation(at:stamp,now:now)}
        if clock.takeObservationGapHold() {
            suspendVision("Board processing fell behind. Checking a fresh view before continuing.",preserveOrder:true)
        }
        observeEmptyView(observation,now:now)
        updatePausedCaptureGuidance(observation)
        guard state == .verifying || state == .recording else { return }
        retainingTentativeMoves=false
        guard observation.size == game.boardSize, observation.readings.count == game.boardSize*game.boardSize,
              observation.readings.enumerated().allSatisfy({ $0.element.row == $0.offset/game.boardSize && $0.element.col == $0.offset%game.boardSize }) else {
            suspendVision("Board size or grid changed. Restore the recorded board before continuing."); return
        }
        if let lastCameraTime {
            guard now > lastCameraTime else { return } // Repeated redraws cannot make a move stable.
            if now-lastCameraTime > 1.5 {
                suspendVision("Checking the board after a processing or camera interruption.",preserveOrder:true)
            }
        }
        lastTime=now;lastCameraTime=now
        let readings=observation.signature
        let visibilityBase=reviewHistory.latest ?? positions.last.map{DeferredMoveHistory.states($0)} ?? readings
        observeVisibility(blocked:BoardVisibilityWarning.blocked(readings,expected:visibilityBase),now:observation.capturedAt ?? now)
        if let established=reviewHistory.latest ?? positions.last.map({DeferredMoveHistory.states($0)}),readings==established {
            lastEstablishedViewAt=observation.capturedAt ?? now
        }
        clearBoardTiming.observe(observation,now:now,rawObservation:rawObservation,observationID:observationID,shadowPoints:shadowPoints,
                                 allowWhiteOutlineEvidence:deferredLocationsEnabled)
        unclearPointCount=readings.filter{$0 == .uncertain}.count
        // Evaluate after acceptance so a move saved in this frame never gets a
        // failure sound. This runs even when global uncertainty blocks the move.
        defer {
            if state == .recording && !hasDeferredMoves {
                let fresh=placementAmbiguities.filter{!announcedAmbiguities.contains("\(autosaveURL?.path ?? "local"):\($0.id)")}
                if !fresh.isEmpty {
                    announcedAmbiguities.formUnion(fresh.map{"\(autosaveURL?.path ?? "local"):\($0.id)"})
                    onAmbiguity?();trace(event:"ambiguity tone",now:now,extra:["placements":fresh.compactMap(\.number)])
                }
                if onAmbiguity == nil {updatePlacementChime(observation,readings:readings,now:now)}
                updateRecordingWarning(readings,now:now)
                // A new ambiguity gets one tone; revisiting the same stone does not repeat it.
            }
        }
        if state == .verifying {
            if game.handicap>0 {
                let expected=positions[0].grid.flatMap {$0}.map {$0 == .black ? Occupancy.black:Occupancy.empty}
                let misplaced=readings.indices.filter {readings[$0].stone != nil && readings[$0] != expected[$0]}
                let missing=readings.indices.filter {expected[$0] == .black && readings[$0] != .black}
                if handicapSetupVerified(readings,expected:expected,now:now) {
                    state = .recording;synchronized=true;boardReadyForPass=true;verificationFrames=5;resetPending()
                    initialPositionReady(at:now)
                    status="Handicap verified · White to play. Moves are saved as the camera confirms them."
                    trace(event:"handicap verified",now:now)
                } else if !misplaced.isEmpty {
                    status="An extra or wrong-colored stone is visible. Match the black stones on the setup board; wait before White plays."
                } else if !missing.isEmpty {
                    status="Waiting for a clear view of all \(game.handicap) black handicap stones. Place them as shown and move your hands away."
                } else {
                    status="All \(game.handicap) handicap stones are in place. Checking the empty intersections; keep hands clear. White’s clock starts after verification."
                }
                return
            }
            if hasVerifiedEmptyBoard(size:game.boardSize,now:now) {
                state = .recording; synchronized=true; boardReadyForPass=true; verificationFrames=5; resetPending()
                initialPositionReady(at:now)
                status="Ready · Black to play. Moves are saved as the camera confirms them."
            } else {
                verificationFrames = min(5,emptyViews.count)
                let stones = readings.filter{$0.stone != nil}.count
                let unknown = readings.filter{$0 == .uncertain}.count
                if stones > 0 {
                    status = "Clear the board before Black’s first move. \(stones) possible \(stones == 1 ? "stone" : "stones") visible."
                } else if unknown > 0 {
                    status = "Checking the empty board: \(unknown) uncertain \(unknown == 1 ? "intersection" : "intersections"). Keep hands out of view."
                } else {status = "Checking the empty board. Keep your hands out of view and wait for Ready."}
            }
            return
        }
        let expected=player.board.grid.flatMap { $0 }.map { $0 == .black ? Occupancy.black : $0 == .white ? .white : .empty }
        // Capture validation can return before normal turn recognition. Retain
        // a possible press first, so that validation cannot race the timeout.
        if observation.handObstructed == false,clock.enabled,!clock.needsCorrection,!clock.automaticCapturePaused {
            clock.pendingTurnEvidence=clearBoardTiming.pendingTurn(base:reviewHistory.latest ?? expected,
                excluding:Set(clock.provisionalMoves.flatMap{$0.observedLocations ?? []}).union(cleanupExcludedPoints),
                color:clock.engine.blackToPlay ? .black:.white,after:timingEpoch)
        }
        if clock.enabled,!hasDeferredMoves,!hasIndependentTurnTiming {
            let newPoints=readings.indices.filter{expected[$0] == .empty && readings[$0].stone != nil && observation.readings[$0].confidence>=0.9}
            clock.pendingUnaccountedInterval=newPoints.count>1 ? lastEstablishedViewAt:nil
        } else {clock.pendingUnaccountedInterval=nil}
        if !hasDeferredMoves {
            if handleProvisionalCapture(rawObservation,now:now) {return}
            if handleAutomaticCapture(rawObservation,now:now) {return}
        }
        resumeRetainedTurns(observation,base:expected,now:now)
        if observation.handObstructed == false {recordObservedTurns(base:expected,readings:readings,now:now)}
        if hasDeferredMoves {
            let changed=retainDeferred(observation,now:now,allowStart:false)
            if !changed,!synchronized,observation.signature==reviewHistory.latest,stable("live sync",now:now) {
                synchronized=true;resetPending()
                if clock.provisionalMoves.isEmpty {clock.followLiveTurn(liveNextPlayer,at:now,resumeIfReady:true)}
            }
            status="Recording later moves · \(reviewHistory.unresolved) sections to review after play · \(reviewHistory.retainedMoveCount) ordered moves retained."
            return
        }
        guard observationHistory.noteFrame(now:now) else {return}
        let rawUnknown=Set(readings.indices.filter{readings[$0] == .uncertain})
        // Carry empty-point history only after live synchronization. A broad
        // hand or lighting loss over previously empty space still interrupts
        // chronology; uncertainty over an accepted old stone alone does not.
        let emptyUnknown=Set(rawUnknown.filter{expected[$0] == .empty})
        // Older recording journals can lack a hand measurement. Keep their
        // original visibility window when the camera cannot establish clearance.
        let retainVerifiedEmpty=synchronized && rawObservation.handObstructed == false
        let broadEmptyOcclusion=retainVerifiedEmpty && BoardUncertainty.blocks(emptyUnknown,size:game.boardSize)
        let retainedOld=MoveObservationHistory.confirmedOcclusions(readings,base:expected,after:expected,retainVerifiedEmpty:retainVerifiedEmpty)
        let unknown=rawUnknown.subtracting(retainedOld)
        // Broad obstruction can turn old white stones into false dark/empty
        // readings. Treat that frame as a chronology gap. Keep locally useful
        // views with only a few additions even if another region is obscured.
        // Diagnostic images/classifications remain unchanged in either case.
        let additions=readings.indices.filter{readings[$0].stone != nil && readings[$0] != expected[$0]}.count
        let broadlyObscured=broadEmptyOcclusion || (emptyUnknown.count>unclearLimit && additions>8)
        let localReadings=broadlyObscured ? Array(repeating:Occupancy.uncertain,count:readings.count) : readings
        observationHistory.retainLocalEvidence(localReadings,base:expected,now:now)
        pendingMoveCount=observationHistory.pendingCount
        let sustainedViewLoss=viewContinuity.observe(unverified:max(unknown.count,emptyUnknown.count),total:readings.count,now:now)
        // Recorded stone identities survive unreadable frames. New placements,
        // possible captures and clear contradictions are checked by legal candidates.
        // Broad uncertainty over previously empty space still suspends confirmation.
        // A frame with more than two unexplained additions exceeds an ordinary
        // move or alternating pair. Keep its local sightings, but do not use
        // unverified empty space to establish their chronological order.
        // The shadow filter may turn a cluster of new dark readings into
        // UNKNOWN. Those readings cannot become moves, but the cluster is
        // still evidence that the rest of this view may be disturbed.
        let competingAdditions=retainVerifiedEmpty && emptyUnknown.count>unclearLimit && rawObservation.readings.indices.lazy.filter {
            let raw=rawObservation.readings[$0]
            return expected[$0] == .empty && raw.occupancy.stone != nil && raw.confidence>=0.8
        }.prefix(3).count>2
        let unresolvedCount=(broadEmptyOcclusion || competingAdditions) ? emptyUnknown.count:unknown.count
        guard unresolvedCount<=unclearLimit,!broadEmptyOcclusion else {
            reviewHistory.interrupt()
            reject("Waiting for a readable view of \(unresolvedCount) intersections. Clear hands or glare; the saved position is preserved.",kind:.settling)
            // Partial uncertainty and unresolved move order are not a lost camera
            // view. Only a separate, sustained broad loss may stop the clock.
            if sustainedViewLoss,clock.running {
                trace(event:"sustained unreadable view",observation:observation,now:now,
                      extra:["unverifiedIntersections":max(unknown.count,emptyUnknown.count),"viewLossSeconds":viewContinuity.duration(at:now),
                             "viewLossFrames":viewContinuity.samples,"moveOrderIsNotPauseCause":true])
                synchronized=false
                clock.interrupt("Much of the board has been unreadable for 10 seconds. Clear the view so move timing can continue.",at:now)
            }
            return
        }
        let retained=MoveObservationHistory.confirmedOcclusions(readings,base:expected,after:expected,retainVerifiedEmpty:retainVerifiedEmpty)
        let matchesRest=observationHistory.canVerifyRest(readings,base:expected) && readings.indices.allSatisfy { readings[$0] == expected[$0] || (readings[$0] == .uncertain && (expected[$0] == .empty || retained.contains($0))) }
        func unresolvedContradiction(after:[Occupancy])->Bool {
            adjustmentIssues.contains {point,kind in
                kind == .conflict && expected[point].stone != nil && after[point]==expected[point]
            }
        }
        if matchesRest && unresolvedContradiction(after:expected) {
            reject("A marked recorded stone disagreed with the camera. Waiting for consistent agreement at that intersection.",kind:.conflict)
            return
        }
        if matchesRest && !clock.provisionalMoves.isEmpty {
            if deferredLocationsEnabled,clock.running,!clock.requiresReview {
                status="Playing · retained turn locations are still being checked."
                return
            }
            if clock.canResolveMissingProvisional && pendingMoveCount==0 {
                // Unknown is not proof that a timed stone is absent. Require a
                // stable, fully visible saved position after explicit review.
                guard readings==expected,observation.handObstructed == false else {
                    reject("Times confirmed. Clear the board view to verify the provisional move is absent.",kind:.settling);return
                }
                guard stableEvidence("reviewed provisional absence",unknown:[],now:now) else {
                    status="Times confirmed. Verifying the saved board before resuming.";return
                }
                let removed=clock.provisionalMoves.map(\.number)
                guard clock.resolveMissingProvisional(moveCount:moveCount,blackToPlay:nextPlayer == .black) else {return}
                trace(event:"reviewed absent provisional presses cleared",now:now,extra:["numbers":removed,"agreedTotalsPreserved":true])
                resetPending()
            } else {
                clock.recover(toBlack:clock.engine.blackToPlay,reason:"A timed provisional move is no longer visible. Check the placement before continuing.",at:now)
                reject("A timed provisional stone is missing. Review its location; clocks are paused.",kind:.conflict);return
            }
        }
        if matchesRest { resetObservationHistory();unresolvedSince=nil;captureTimingUnresolved=false;reviewHistory.interrupt() }
        if !synchronized && matchesRest {
            if stableEvidence("sync",unknown:unknown,now:now) {
                synchronized=true; boardReadyForPass=true; clearBlock(); resetPending(); status="Recording · \(nextPlayer.rawValue.capitalized) to play."
                clock.ready(at:now)
            }
            return
        }
        if matchesRest {
            // The board returned to its accepted state, so this hand gap hid
            // no move and cannot make a later independent turn ambiguous.
            // Uncertainty on previously empty points is allowed by matchesRest;
            // keep the gap marker until every intersection is actually visible.
            if readings == expected { handInterruptedTurnOrder=false }
            clock.ready(at:now)
            if stableEvidence("rest",unknown:unknown,now:now) { boardReadyForPass=true; clearBlock() }
            status="Recording · \(nextPlayer.rawValue.capitalized) to play."; return
        }
        boardReadyForPass=false
        let result=observationHistory.observe(readings:readings,game:game,base:player.board,now:now,
                                             recovering:!synchronized,unclearLimit:unclearLimit,observation:observation,
                                             retainVerifiedEmpty:retainVerifiedEmpty)
        if let revision=observationHistory.lastReconciliation {
            pendingMoveCount=observationHistory.pendingCount
            trace(event:"tentative adjustment reconciled",observation:observation,now:now,
                  extra:["previousTentativeSequences":revision.before,"revisedTentativeSequence":revision.after,
                         "labelsAreGroundTruth":false])
        }
        switch result {
        case .tracking(let count):
            if handInterruptedTurnOrder && count>1 && !observationHistory.hasDirectOrderedStageEvidence(count,base:player.board,requireAgreement:false) {
                if retainDeferred(observation,now:now,allowStart:true) {
                    handInterruptedTurnOrder=false
                    return
                }
                pendingMoveCount=count;retainingTentativeMoves=true
                reject("Move order needs review. A hand hid intermediate board states; keep the saved position and review the missing turns.",kind:.conflict)
                return
            }
            // One retained chronology remains useful while placement needs
            // clarity. Competing orders that cannot settle get a review section.
            if observationHistory.tentativeSequences.count>1 && observationHistory.candidates.allSatisfy({$0.locationChoices.isEmpty}) && clock.provisionalMoves.isEmpty {
                if unresolvedSince == nil {unresolvedSince=now}
                if now-(unresolvedSince ?? now)>12,retainDeferred(observation,now:now,allowStart:true) {return}
            } else {unresolvedSince=nil;reviewHistory.interrupt()}
            pendingMoveCount=count
            recordProvisionalTurns(readings:readings,now:now)
            retainingTentativeMoves=observationHistory.awaitingClarity
            blockedSince=nil;blockedKind=nil
            status = !clock.provisionalMoves.isEmpty
                ? "Playing · \(placementAmbiguities.count) ambiguous placements retained for later review."
                : observationHistory.awaitingClarity
                ? "Retaining \(count) tentative moves. An earlier stone is unclear; later moves are still tracked. SGF waits for confirmation."
                : "Tracking \(count) unconfirmed \(count == 1 ? "move" : "moves"). Earlier observations are retained while play continues."
        case .confirmed(let confirmation):
            // Never auto-append a reconstructed multi-ply legal path across a
            // hand-obstructed interval. The intermediate stages may contain
            // captures and recaptures whose order is not recoverable from the
            // final image. A single move remains eligible for ordinary
            // confirmation; only the missing-order case is diverted to review.
            if handInterruptedTurnOrder && confirmation.moves.count>1 && !observationHistory.hasDirectOrderedStageEvidence(confirmation.moves.count,base:player.board,requireAgreement:true) {
                if retainDeferred(observation,now:now,allowStart:true) {
                    handInterruptedTurnOrder=false
                    return
                }
                pendingMoveCount=max(pendingMoveCount,confirmation.moves.count)
                retainingTentativeMoves=true
                reject("Move order needs review. A hand hid intermediate board states; keep the saved position and review the missing turns.",kind:.conflict)
                return
            }
            if deferredLocationsEnabled,confirmation.moves.contains(where:{point in cleanupExcludedPoints.contains(point) &&
                !clock.provisionalMoves.contains(where:{$0.observedLocations?.contains(point) == true})}) {
                status="Playing · a moved stone's location remains unresolved."
                return
            }
            let proposed=confirmation.boards.last!.grid.flatMap{$0}.map {stone -> Occupancy in
                if stone == .black {return .black};if stone == .white {return .white};return .empty
            }
            if unresolvedContradiction(after:proposed) {
                reject("A marked recorded stone disagreed with the camera. Waiting for consistent agreement before saving the new move.",kind:.conflict)
                return
            }
            unresolvedSince=nil;reviewHistory.interrupt()
            synchronized=true
            appendVerifiedSequence(confirmation.moves,boards:confirmation.boards,now:now)
            let accepted=player.board.grid.flatMap{$0}.map{$0 == .black ? Occupancy.black : $0 == .white ? .white : .empty}
            if observationHistory.pendingCount==0 && observationHistory.canVerifyRest(readings,base:accepted) &&
                readings.indices.allSatisfy({readings[$0]==accepted[$0] || (readings[$0] == .uncertain && accepted[$0] == .empty)}) {
                resetObservationHistory()
                if readings==accepted {handInterruptedTurnOrder=false}
            }
        case .blocked(let message,let settling):
            if deferredLocationsEnabled,!clock.provisionalMoves.isEmpty,!clock.requiresReview {
                pendingMoveCount=max(observationHistory.pendingCount,clock.provisionalMoves.count)
                status="Playing · \(clock.provisionalMoves.count) turn locations retained for review."
                clearBlock();return
            }
            if unresolvedSince == nil {unresolvedSince=now}
            if !clock.provisionalMoves.isEmpty,!hasIndependentTurnTiming,now-(unresolvedSince ?? now)>2 {
                clock.recover(toBlack:clock.engine.blackToPlay,reason:"The board changes do not establish a reliable next clock press. Review the highlighted placements.",at:now)
            }
            if (clock.provisionalMoves.isEmpty || hasIndependentTurnTiming),((!settling && additions>=3 && observationHistory.pendingCount==0) || now-(unresolvedSince ?? now)>12),retainDeferred(observation,now:now,allowStart:true) {return}
            pendingMoveCount=observationHistory.pendingCount
            reject(message,kind:settling ? .settling : .conflict)
        }
    }
    /// Called only after a proposal has passed its revision and legality guards.
    func holdForReviewMutation() {
        guard state != .paused,state != .finished else {return}
        if clock.pendingTurnEvidence != nil {
            clock.recover(toBlack:clock.engine.blackToPlay,reason:"A correction overlaps an unresolved timed turn. Review the retained timing before resuming.",at:ProcessInfo.processInfo.systemUptime)
        }
        pause()
    }
    func applyPendingPlacements(_ edits:[Int:Int],expected:MoveObservationHistory.Checkpoint,revision:ReviewRevision?=nil)throws {
        if let revision,!revision.matches(self) {throw RecordingStore.Failure(message:"The position changed. Refresh the placement review.")}
        guard hasGame,state != .finished,!hasDeferredMoves,!recoveryReadBlocked,automaticCapture==nil else {throw RecordingStore.Failure(message:"This placement is no longer available for correction.")}
        guard ReviewRevision.placements(tentativeHistory.checkpoint)==ReviewRevision.placements(expected) else {throw RecordingStore.Failure(message:"The pending history changed. Reopen the placement review.")}
        let revised=try tentativeHistory.correcting(edits,game:game)
        holdForReviewMutation()
        var revisedLedger=stoneLedger
        let knownEdits=Dictionary(uniqueKeysWithValues:edits.compactMap {offset,point -> (Int,Int)? in
            let number=moveCount+offset+1
            return revisedLedger?.records.contains(where:{$0.number==number}) == true ? (number,point):nil
        })
        try revisedLedger?.confirmLocations(knownEdits)
        try recordingStore.savePending(.init(version:1,signature:checkpointSignature,history:revised.checkpoint,
            awaitingFirstStart:awaitingFirstStart,stoneLedger:revisedLedger,handInterruptedOrder:handInterruptedTurnOrder))
        stoneLedger=revisedLedger
        let affected=Set(edits.keys.flatMap{offset in
            tentativeHistory.candidates.flatMap{path -> [Int] in
                guard path.moves.indices.contains(offset) else {return []}
                return [path.moves[offset]] + Array(path.locationChoices[offset] ?? [])
            }
        }).union(edits.values)
        pausedTentativeHistory=revised;pendingMoveCount=revised.pendingCount
        resolveAdjustmentGuidance(affected)
        reviewNotice="Placements confirmed. Resume verifies the physical board; existing clock presses are preserved."
        trace(event:"pending placements corrected",extra:["moves":edits.keys.sorted().map{moveCount+$0+1}])
    }
    private var provisionalTimingBlockedSince:Double?
    private var unobservedTurnView:(position:[Occupancy],first:Double,last:Double,count:Int)?
    private var captureTimingUnresolved=false
    private var hasIndependentTurnTiming:Bool {clock.provisionalMoves.contains{$0.observedLocations != nil}}
    /// Shared presentation evidence. Never assigns intersections to history.
    var retainedTimedPositionMatchesCamera:Bool {adjustmentObservation.map{retainedTimedPositionMatches($0)} ?? false}
    func retainedTimedPositionMatches(_ readings:[Occupancy])->Bool {
        guard deferredLocationsEnabled,let board=positions.last,
              clock.provisionalMoves.first?.number==moveCount+1 else {return false}
        let capture=AutomaticCapture.pendingGuidance(game:game,moves:clock.provisionalMoves,readings:readings,includingCompleted:true)
        return RetainedTurnPosition.match(base:DeferredMoveHistory.states(board),moves:clock.provisionalMoves,
            capture:capture,readings:readings) != nil
    }
    var additionalUntimedPoints:[Int] {
        guard state == .recording,!clock.running,!clock.requiresReview,!handOverBoard,
              let readings=adjustmentObservation,let board=positions.last,!clock.provisionalMoves.isEmpty else {return []}
        let base=DeferredMoveHistory.states(board)
        let known=Set(base.indices.filter{base[$0].stone != nil}).union(clock.provisionalMoves.flatMap{$0.observedLocations ?? []})
        let extra=readings.indices.filter{!known.contains($0) && readings[$0].stone != nil}
        guard !extra.isEmpty else {return []}
        var projected=readings;for p in extra {projected[p] = .empty}
        return retainedTimedPositionMatches(projected) ? extra:[]
    }
    private var retainedTurnResumeViews:(position:[Occupancy],lastTurn:Int,first:Double,last:Double,count:Int)?
    private func resumeRetainedTurns(_ observation:BoardObservation,base:[Occupancy],now:Double) {
        guard deferredLocationsEnabled,state == .recording,clock.enabled,!clock.running,!hasDeferredMoves,
              !clock.requiresReview,!clock.awaitingTurn,!clock.automaticCapturePaused,
              !recoveryReadBlocked,!captureTimingUnresolved,storageWriter.error==nil,
              saveError==nil,pendingSaveError==nil,reviewSaveError==nil,
              clock.provisionalMoves.first?.number==moveCount+1,
              let last=clock.provisionalMoves.last,clock.engine.blackToPlay == !last.black,
              observation.handObstructed == false,!observation.lightingBlocked,
              let stamp=observation.capturedAt,stamp<=now,now-stamp<1.5 else {retainedTurnResumeViews=nil;return}
        let capture=unheldCaptureGuidance ?? AutomaticCapture.pendingGuidance(game:game,moves:clock.provisionalMoves,
            readings:observation.signature,includingCompleted:true)
        if let capture,clock.engine.settings.capturePauseMinimum>=2,
           capture.captured.count>=clock.engine.settings.capturePauseMinimum {retainedTurnResumeViews=nil;return}
        guard let position=RetainedTurnPosition.match(base:base,moves:clock.provisionalMoves,capture:capture,readings:observation.signature) else {
            retainedTurnResumeViews=nil;return
        }
        if var views=retainedTurnResumeViews,views.position==position,views.lastTurn==last.number,stamp-views.last<=0.5 {
            guard stamp>views.last else {return}
            views.last=stamp;views.count+=1;retainedTurnResumeViews=views
        } else {retainedTurnResumeViews=(position,last.number,stamp,stamp,1)}
        if let views=retainedTurnResumeViews,views.count>=5,stamp-views.first>=0.8 {
            clock.ready(at:now);retainedTurnResumeViews=nil
            trace(event:"retained timed position verified",now:now,extra:["timedMoves":last.number])
        }
    }
    private func recordObservedTurns(base:[Occupancy],readings:[Occupancy],now:Double) {
        // A resume/checking frame may show a stone being restored to its recorded
        // intersection. Only an uninterrupted turn can supply a new clock press.
        // Retained pending turns are revalidated separately below.
        guard clock.canBeginAutomaticCapture,!clock.needsCorrection,!clock.awaitingTurn,!clock.automaticCapturePaused,
              automaticCapture==nil,!hasDeferredMoves,!captureTimingUnresolved,!recoveryReadBlocked else {return}
        var excluded=cleanupExcludedPoints
        for press in clock.provisionalMoves {
            guard let locations=press.observedLocations else {continue}
            let present=locations.filter{readings.indices.contains($0) && readings[$0].stone == (press.black ? .black:.white)}
            // Alternatives describe one disk. Do not swallow a later adjacent
            // stone merely because its point was an earlier possible location.
            if present.count==1 {excluded.formUnion(present)}
            else if present.isEmpty {excluded.formUnion(locations)}
        }
        // Legacy provisional presses still have their identity in the saved paths.
        for press in clock.provisionalMoves where press.observedLocations==nil {
            let offset=press.number-moveCount-1
            for path in observationHistory.candidates where path.moves.indices.contains(offset) {
                excluded.insert(path.moves[offset]);excluded.formUnion(path.locationChoices[offset] ?? [])
            }
        }
        let turns=clearBoardTiming.observedTurns(base:base,excluding:excluded,after:timingEpoch)
        let color=clock.engine.blackToPlay ? Stone.black:.white
        clock.pendingTurnEvidence=clearBoardTiming.pendingTurn(base:base,excluding:excluded,color:color,after:timingEpoch)
        guard let first=turns.first else {unobservedTurnView=nil;return}
        // Repeated local sightings can still be a moving hand/shadow. A wrong
        // colour or simultaneous sightings cannot establish a press, but are
        // not yet proof of missed turns either. Require the same board across
        // five views spanning 0.8 seconds, as move-history confirmation does.
        // This also covers gaps behind an independently timed pending move.
        // Pending evidence still protects expiry before confirmation finishes.
        guard first.color==color,turns.dropFirst().allSatisfy({$0.estimate.time>first.estimate.time}) else {
            if let view=unobservedTurnView,view.position==readings,now>view.last,now-view.last<=1.5 {
                unobservedTurnView=(readings,view.first,now,view.count+1)
            } else {unobservedTurnView=(readings,now,now,1)}
            if let view=unobservedTurnView,view.count>=5,now-view.first>=0.8 {
                clock.holdForUnobservedTurns(lastReliableAt:lastEstablishedViewAt,next:nil,at:now)
            }
            return
        }
        unobservedTurnView=nil
        do {try savePendingCheckpoint(wait:false)} catch {clock.pause("Turn evidence needs saving before the clock can switch",at:now);return}
        let number=clock.lastTimedMove+1
        clock.recordMove(number:number,black:color == .black,at:now,observedAt:first.estimate.time,
                         estimate:first.estimate,provisional:true,observedLocations:first.locations.sorted())
        if clock.provisionalMoves.contains(where:{$0.number==number}) {
            noteVisibilityProgress()
            clearBoardTiming.consume(through:first.estimate.time)
            provisionalTimingBlockedSince=nil
            var candidateDetails:[String:Any]=[:]
            if let data=try? JSONEncoder().encode(first.history),let value=try? JSONSerialization.jsonObject(with:data) {candidateDetails["candidateHistory"]=value}
            trace(event:"observed turn clock press",now:now,extra:candidateDetails.merging(["number":number,"locations":first.locations.sorted(),"pressTime":first.estimate.time,"placementIndependent":true,
                "turnConfidence":first.confirmation.level.rawValue,"confirmationViews":first.confirmation.clearViews,
                "confirmationSpan":first.confirmation.span,"minimumStoneScore":first.confirmation.minimumScore]) {_,new in new})
        }
    }
    private var provisionalCaptureEvidence:(point:Int,captured:Set<Int>,first:Double,last:Double,count:Int)?
    private func handleProvisionalCapture(_ observation:BoardObservation,now:Double)->Bool {
        guard observation.handObstructed == false,!hasDeferredMoves,!clock.provisionalMoves.isEmpty else {return false}
        captureReadings=observation.signature
        if let plan=provisionalRemovalPlan,let path=observationHistory.candidates.first {
            updateCaptureConflictEvidence(plan,observation:observation,now:now,
                readings:ProvisionalPlay.normalized(observation.signature,path:path,target:plan.before))
        }
        let stamp=observation.capturedAt.flatMap{$0.isFinite && $0<=now && now-$0<1.5 ? $0:nil} ?? now
        if let evidence=provisionalCaptureEvidence,stamp-evidence.first>120 {provisionalCaptureEvidence=nil}
        let result=ProvisionalPlay.removal(history:observationHistory,game:game,readings:observation.signature,
            minimum:clock.engine.settings.capturePauseMinimum,timedCount:clock.lastTimedMove-moveCount,
            includingCompleted:provisionalCaptureEvidence != nil || clock.provisionalCapturePaused)
        switch result {
        case .none:
            provisionalCaptureEvidence=nil;return false
        case .uncertain:
            clock.recover(toBlack:clock.engine.blackToPlay,reason:"The ambiguous placement changes whether capture time should pause. Review its location before continuing.",at:now)
            status="Capture timing depends on an ambiguous placement. Review the ambiguity; clocks are paused."
            return true
        case .capture(let plan,let completed):
            if clock.provisionalCapturePaused {
                automaticCaptureStatus=completed ? "Keep hands clear while removal is verified. Both clocks are stopped.":"Remove the remaining captured stones, then move hands clear. Both clocks are stopped."
                return !completed
            }
            guard clock.canBeginAutomaticCapture,observation.readings[plan.point].confidence>=0.9,
                  (observation.assignmentOffsets[plan.point] ?? 0)<0.24 else {return false}
            if var evidence=provisionalCaptureEvidence,evidence.point==plan.point,evidence.captured==plan.captured {
                guard stamp>evidence.last else {return true}
                evidence.last=stamp;evidence.count+=1;provisionalCaptureEvidence=evidence
            } else {provisionalCaptureEvidence=(plan.point,plan.captured,stamp,stamp,1)}
            if let evidence=provisionalCaptureEvidence,evidence.count>=3,stamp-evidence.first>=0.4,
               clock.beginAutomaticCapture(at:evidence.first,now:now,position:plan.source,provisional:true) {
                automaticCaptureStatus="Remove captured stones, then move hands clear. Both clocks are stopped."
                trace(event:"provisional capture removal started",now:now,extra:["captured":plan.captured.count])
                return !completed
            }
            return true
        }
    }
    private func recordProvisionalTurns(readings:[Occupancy],now:Double) {
        guard !hasDeferredMoves,automaticCapture == nil,!recoveryReadBlocked,!clock.needsCorrection,!clock.awaitingTurn else {return}
        let offset=max(0,clock.lastTimedMove-moveCount)
        // Confirmation covers retained turns, not fresh presses. Verify a full
        // retained position even when shorter prefix candidates remain queued.
        if clock.provisionalMoves.contains(where:{$0.reviewed == true}),offset==observationHistory.pendingCount {
            for path in observationHistory.candidates where path.moves.count==offset && offset>0 {
                let target=DeferredMoveHistory.states(path.boards.last!)
                let base=DeferredMoveHistory.states(player.board)
                let changed=Set(target.indices.filter{target[$0] != base[$0]})
                let last=clock.provisionalMoves.last!
                if clearBoardTiming.provisionalEstimate(target:target,changed:changed,
                    locations:Set(last.observedLocations ?? [path.moves.last!]),color:last.black ? .black:.white,
                    aliases:Array(path.locationChoices.values),after:timingEpoch) != nil {
                    clock.ready(at:now);break
                }
            }
        }
        guard let turn=ProvisionalPlay.turn(history:observationHistory,game:game,base:player.board,offset:offset,now:now),
              let history=clearBoardTiming.provisionalHistory(target:turn.target,changed:turn.changed,locations:turn.locations,
                color:turn.color,aliases:turn.aliases,after:timingEpoch),
              history.confirmation(ignoring:Set(turn.aliases.flatMap{$0})) != nil,let estimate=history.pressEstimate else {
            // Reopening a retained position validates it without pressing again.
            if offset>0,offset==observationHistory.pendingCount,
               let last=ProvisionalPlay.turn(history:observationHistory,game:game,base:player.board,offset:offset-1,now:now),
               clearBoardTiming.provisionalEstimate(target:last.target,changed:last.changed,locations:last.locations,color:last.color,aliases:last.aliases,after:timingEpoch) != nil {clock.ready(at:now)}
            if clock.running,!hasIndependentTurnTiming,
               (offset<observationHistory.pendingCount && !placementAmbiguities.isEmpty ||
                !clock.provisionalMoves.isEmpty && ProvisionalPlay.hasDefiniteConflict(readings,history:observationHistory)) {
                if provisionalTimingBlockedSince == nil {provisionalTimingBlockedSince=now}
                if now-provisionalTimingBlockedSince!>2 {
                    clock.recover(toBlack:clock.engine.blackToPlay,reason:"A placement is visible, but its turn timing is unclear. Review the placement and clocks.",at:now)
                }
            } else {provisionalTimingBlockedSince=nil}
            return
        }
        provisionalTimingBlockedSince=nil
        if clock.provisionalCapturePaused {
            let views=observationHistory.candidates.first?.witnesses.filter{$0.depth==offset+1 && $0.complete && now-$0.time<=1.5} ?? []
            guard views.count>=5,let first=views.first,let last=views.last,last.time-first.time>=0.8 else {return}
        }
        do {try savePendingCheckpoint(wait:false)} catch {clock.pause("Pending moves need saving before the clock can switch",at:now);return}
        let press=clock.provisionalCaptureStart ?? estimate
        clock.recordMove(number:moveCount+offset+1,black:turn.color == .black,at:now,observedAt:press.time,estimate:press,provisional:true)
        if clock.provisionalMoves.contains(where:{$0.number==moveCount+offset+1}) {
            noteVisibilityProgress()
            clearBoardTiming.consume(through:estimate.time)
            if clock.provisionalCapturePaused {automaticCaptureStatus=nil;provisionalCaptureEvidence=nil;clearCaptureConflictEvidence();clock.finishAutomaticCapture(at:estimate.time,now:now)}
            var details:[String:Any]=["number":moveCount+offset+1,"locations":turn.locations.sorted(),"pressTime":estimate.time,"appliedPressTime":press.time]
            if let data=try? JSONEncoder().encode(history.snapshot(ignoring:Set(turn.aliases.flatMap{$0}))),
               let value=try? JSONSerialization.jsonObject(with:data) {details["candidateHistory"]=value}
            trace(event:"provisional clock press",now:now,extra:details)
        }
    }
    private func updatePlacementChime(_ observation: BoardObservation, readings: [Occupancy], now: Double) {
        guard let onPlacementChime else { return }
        let flagged = pendingConfidence.enumerated().filter { $0.element.placementUncertain || !$0.element.alternatives.isEmpty }
        guard !flagged.isEmpty,
              let currentBoard = observationHistory.bestCandidate?.boards.last else {
            placementChimes.interrupt()
            return
        }
        let base = player.board.grid.flatMap { $0 }.map { $0 == .black ? Occupancy.black : $0 == .white ? .white : .empty }
        let offsets = observation.assignmentOffsets(confirmedBoard:base)
        var visible = Set<PlacementChimeMonitor.Issue>(), displaced = visible
        for (index, flag) in flagged {
            guard let p=flag.point, let color=readings[p].stone,
                  currentBoard.grid[p/game.boardSize][p%game.boardSize] == color,
                  color == (index.isMultiple(of:2) ? nextPlayer : nextPlayer.opponent) else { continue }
            let issue = PlacementChimeMonitor.Issue(move:moveCount+index+1, point:p)
            visible.insert(issue)
            if let offset=offsets[p], offset>0.24+1e-9 { displaced.insert(issue) }
        }
        let due = placementChimes.update(visible:visible, displaced:displaced, now:now)
        if !due.isEmpty {
            trace(event:"placement chime",now:now)
            onPlacementChime(due)
        }
    }
    private func updateRecordingWarning(_ readings:[Occupancy],now:Double) {
        var accounted=player.board.grid.flatMap{$0}.map{$0 == .black ? Occupancy.black : $0 == .white ? .white : .empty}
        var knownPlacementWarnings=Set<Int>(),trackedMoves=Set<Int>()
        // Confirmation into SGF may wait on an earlier placement. A later
        // locked stone in the sole retained path has already been accounted for.
        if observationHistory.candidates.count==1, let path=observationHistory.candidates.first,
           let board=path.boards.last {
            trackedMoves=Set(path.moves)
            var seen=Set<Int>()
            for index in path.moves.indices.reversed() {
                let point=path.moves[index]
                // A capture and replay at the same point creates a new identity.
                guard seen.insert(point).inserted, let color=board.grid[point/game.boardSize][point%game.boardSize] else {continue}
                if path.locked.contains(index) {
                    accounted[point] = color == .black ? .black : .white
                } else if (path.placementConcerns.contains(index) || clock.provisionalMoves.contains(where:{$0.number==moveCount+index+1})), readings[point].stone == color || readings[point] == .uncertain {
                    knownPlacementWarnings.insert(point)
                }
            }
        }
        // A timed provisional turn has its own one-shot ambiguity cue. Do not
        // call it an unrecorded-move failure merely because SGF is waiting.
        // Account for exactly one visible stone; extra/wrong-coloured stones
        // still reach the ordinary warning monitor.
        for press in clock.provisionalMoves {
            let offset=press.number-moveCount-1
            let paths=observationHistory.candidates.filter{$0.moves.indices.contains(offset)}
            let locations=paths.reduce(into:Set<Int>()) {points,path in
                points.insert(path.moves[offset]);points.formUnion(path.locationChoices[offset] ?? [])
            }
            let color:Occupancy=press.black ? .black:.white
            let visible=locations.filter{readings[$0].stone != nil}
            guard visible.count==1,let point=visible.first,readings[point]==color,
                  paths.contains(where: {path in
                      guard let board=path.boards.last else {return false}
                      return locations.contains{board.grid[$0/game.boardSize][$0%game.boardSize] == color.stone}
                  }) else {continue}
            accounted[point]=color
            knownPlacementWarnings.formUnion(locations);trackedMoves.formUnion(locations)
        }
        if clock.provisionalCapturePaused,let source=clock.automaticCapturePosition {
            for point in source.indices where source[point].stone != nil && readings[point]==source[point] {
                accounted[point]=source[point]
            }
        }
        let signal=warningMonitor.update(readings:readings,accepted:accounted,now:now,blocked:needsAttention,
                                         knownPlacementWarnings:knownPlacementWarnings,trackedMoves:trackedMoves,
                                         coalesceEpisode:needsAttention || visibilityWarning,externalWarningActive:visibilityWarning)
        unsavedStoneCount=warningMonitor.outstandingCount
        if signal != nil || warningMonitor.hasWarnedOutstanding {
            needsAttention=true
        }
        guard let signal else {return}
        attentionMessage=retainingTentativeMoves
            ? "Board confirmation is incomplete. \(pendingMoveCount) tentative moves are retained locally; SGF waits for confirmation."
            : "Stop playing and check the board. Last saved: move \(moveCount). Detected stones have not been saved."
        trace(event:"recording warning: \(signal.rawValue)",now:now)
        onAttention?()
    }
    /// Confirm only the supported common prefix. Keep later tentative moves in
    /// memory, and preserve every intermediate board for ordinary SGF review.
    private func appendVerifiedSequence(_ indices:[Int],boards:[BoardSnapshot],now:Double) {
        // Prefer the first hand-clear frame of the completed legal position.
        // Legacy/replayed observations retain their existing candidate boundary.
        // Pauses, restored checkpoints and alignment interruptions start a fresh epoch.
        let matching=observationHistory.candidates.filter {Array($0.moves.prefix(indices.count))==indices}
        var estimates=[ClockPressEstimate?]()
        var afterBoundary=timingEpoch
        let timings:[[String:Any]]=indices.enumerated().map {offset,point in
            let starts=matching.compactMap {candidate in
                candidate.witnesses.first(where:{$0.depth>offset && !$0.unknown.contains(point)})?.time
            }
            let target=DeferredMoveHistory.states(boards[offset])
            let before=DeferredMoveHistory.states(offset==0 ? player.board:boards[offset-1])
            let changed=Set(before.indices.filter {before[$0] != target[$0]})
            let estimate=clearBoardTiming.estimate(target:target,changed:changed,after:afterBoundary)
            let candidate=target[point].stone.flatMap{clearBoardTiming.candidateHistory(locations:[point],color:$0,after:afterBoundary)?.snapshot()}
            estimates.append(estimate)
            if let estimate {afterBoundary=estimate.time+1e-6}
            let clear=estimate?.time
            let first=clear ?? starts.min()
            var value:[String:Any]=["moveNumber":moveCount+offset+1,"point":point,"size":game.boardSize,
                "color":boards[offset].grid[point/game.boardSize][point%game.boardSize]?.rawValue ?? "",
                "timingScope":clear == nil ? "first retained candidate to recorded":"first hand-clear completed-board frame to recorded","run":timingRun]
            if let candidate,let data=try? JSONEncoder().encode(candidate),let json=try? JSONSerialization.jsonObject(with:data) {value["candidateHistory"]=json}
            if let estimate,let data=try? JSONEncoder().encode(estimate) {value["clockPressEstimate"]=try? JSONSerialization.jsonObject(with:data)}
            if let first,first>=timingEpoch,now>=first {value["seconds"]=now-first}
            else {value["unavailableReason"]="No uninterrupted candidate timing (pause, recovery or missing evidence)."}
            return value
        }
        let firstNumber=moveCount+1
        var color=nextPlayer, colors=[Stone]()
        for index in indices {
            colors.append(color)
            game.moves.append((color,(index%game.boardSize,index/game.boardSize)))
            color=color == .black ? .white : .black
        }
        player.load(game:game);player.seek(to:moveCount)
        positions.append(contentsOf:boards);if !browsingHistory {reviewIndex=moveCount}
        warningMonitor.recorded(indices)
        if !indices.isEmpty {noteVisibilityProgress()}
        observationHistory.rebase(after:indices.count,now:now);pendingMoveCount=observationHistory.pendingCount
        boardReadyForPass=pendingMoveCount==0
        clearBlock();resetPending()
        status=pendingMoveCount>0
            ? "Recorded through move \(moveCount) · Tracking \(pendingMoveCount) later unconfirmed moves."
            : "Recorded move \(moveCount) · \(nextPlayer.rawValue.capitalized) to play."
        if indices.count==1 {
            clock.recordMove(number:moveCount,black:colors[0] == .black,at:now,observedAt:(timings[0]["seconds"] as? Double).map {now-$0},estimate:estimates[0])
        } else {
            clock.recordCatchUp(first:firstNumber,last:moveCount,blackToPlay:nextPlayer == .black,at:now,estimates:estimates)
        }
        if let last=estimates.last ?? nil {clearBoardTiming.consume(through:last.time)}
        else {clearBoardTiming.consume(through:now)}
        if clock.provisionalCapturePaused,pendingMoveCount==0 {
            automaticCaptureStatus=nil;provisionalCaptureEvidence=nil
            clock.finishAutomaticCapture(at:estimates.last.flatMap{$0?.time} ?? now,now:now)
        }
        clock.ready(at:now) // May resume an automatic view hold; never a manual pause/review.
        persist()
        trace(event:indices.count==1 ? "accepted move" : indices.count==2 ? "accepted two-move catch-up" : "accepted observed sequence",now:now,extra:["moveTimings":timings])
        for (offset,color) in colors.enumerated() { onMoveAccepted?(firstNumber+offset,color) }
    }
    private func append(position:BoardPosition?,manual:Bool) {
        let color=nextPlayer
        guard player.tryPlayMove(color:color,x:position?.col ?? -1,y:position?.row ?? -1) == nil else { return }
        resetObservationHistory()
        game.moves.append((color,position.map { ($0.col,$0.row) }))
        if manual { manualMoves.insert(moveCount) }
        positions.append(player.board); if !browsingHistory {reviewIndex=moveCount}; boardReadyForPass=true; clearBlock(); resetPending()
        status="Recorded move \(moveCount) · \(nextPlayer.rawValue.capitalized) to play."
        clock.recordMove(number:moveCount,black:color == .black,at:ProcessInfo.processInfo.systemUptime,manualCorrection:position != nil && manual)
        if player.lastTwoMovesWerePasses { finish() } else { persist() }
        trace(event:manual ? "manual move" : "accepted move"); onMoveAccepted?(moveCount,color)
    }
    func pass() {
        guard canPass else {return}
        if hasDeferredMoves,let color=reviewHistory.nextColor,let board=reviewHistory.latest {
            let now=ProcessInfo.processInfo.systemUptime
            let precedingWasPass=ReviewHistoryCoordinator.precedingWasPass(reviewHistory,game:game)
            reviewHistory.sections.append(.init(before:board,after:board,moves:[.init(color:color,point:nil)],manual:true,
                                                reason:"Pass entered by player",firstSeen:now,confirmedAt:now,liveNext:color.opponent))
            reviewHistory.turnOverride=nil
            clock.recordLiveMove(id:reviewHistory.sections.last!.id,black:color == .black,at:now,observedAt:now)
            reviewHistory.interrupt();saveReviewHistory();trace(event:"pass retained after gap")
            if precedingWasPass {finish()}
            return
        }
        resetObservationHistory();append(position:nil,manual:true)
    }
    func manualMove(at position:BoardPosition) {
        guard canEdit else { return }
        if let rejection=player.moveRejection(color:nextPlayer,x:position.col,y:position.row) { status=rejection.rawValue; return }
        resetObservationHistory();append(position:position,manual:true); synchronized=false
        status="Move entered manually. Check the physical board, then Resume recording."
    }
    /// Validate the entire proposal before saving any of it. A rejected or stale
    /// proposal leaves accepted and tentative history untouched.
    /// Review is an explicit mutation boundary; it never supplies new turn times.
    @discardableResult func resolveDeferredLocations(_ points:[Int:Int],identities:[UUID])->String? {
        let pending=deferredPendingRecords
        guard !pending.isEmpty,pending.map(\.id)==identities,points.count==pending.count,
              pending.allSatisfy({points[$0.number] != nil}),!clock.requiresReview else {return "The pending turns changed. Refresh the placement review."}
        var draft=MoveRecoveryDraft(recorder:self,observation:nil);draft.clear()
        for r in pending {
            let point=points[r.number]!
            guard (0..<game.boardSize*game.boardSize).contains(point) else {return "Choose an intersection on the board."}
            if let error=draft.add(BoardPosition(point/game.boardSize,point%game.boardSize),checkCameraColor:false) {return error}
        }
        return approveRecovery(draft,certifiedPlacements:identities)
    }
    @discardableResult func approveRecovery(_ draft:MoveRecoveryDraft,allowDeferred:Bool=false,manualMoveNumbers:Set<Int>?=nil,certifiedPlacements:[UUID]?=nil)->String? {
        guard !isCheckingTakeBack,!recoveryReadBlocked,!awaitingFirstStart,automaticCapture==nil,(canEdit || (!allowDeferred && state == .recording && !hasDeferredMoves && !reviewing) || (allowDeferred && [.paused,.finished].contains(state) && !reviewing)) else {return "Pause recording and return to the latest move before approving."}
        guard draft.baseRecord==sgf() else {return "The saved game changed. Cancel and start the sequence again."}
        guard !draft.moves.isEmpty else {return "Select at least one missed move."}
        if let identities=certifiedPlacements {
            guard deferredLocationsEnabled,identities==deferredPendingRecords.map(\.id),draft.moves.count==identities.count,
                  clock.provisionalMoves.count==identities.count else {return "The timed turns changed. Refresh the placement review."}
        }
        if !allowDeferred,pendingMoveCount>0,certifiedPlacements==nil {
            let proposed=draft.moves.map{$0.map{$0.row*game.boardSize+$0.col}}
            let paths=tentativeHistory.tentativeSequences.filter{$0.count==pendingMoveCount}
            guard paths.contains(where:{path in proposed.count>=path.count && zip(proposed,path).allSatisfy{$0.0==$0.1}}) else {
                return "This would discard or reorder pending moves. Keep the retained sequence first; use Confirm stone locations to correct its placements."
            }
        }
        let trial=SGFPlayer();trial.load(game:game);trial.seek(to:moveCount)
        var updated=game,boards=[BoardSnapshot]()
        for (offset,point) in draft.moves.enumerated() {
            guard !trial.lastTwoMovesWerePasses else {return "The sequence continues after two passes."}
            let color=trial.turn
            if let rejection=trial.tryPlayMove(color:color,x:point?.col ?? -1,y:point?.row ?? -1) {
                return "Selection \(offset+1): \(rejection.rawValue)"
            }
            updated.moves.append((color,point.map{($0.col,$0.row)}));boards.append(trial.board)
        }
        let timingAccounted = !clock.requiresReview && updated.moves.indices.dropFirst(moveCount).allSatisfy {offset in
            (clock.moves + clock.provisionalMoves).contains {$0.number==offset+1 && $0.black==(updated.moves[offset].0 == .black)}
        }
        holdForReviewMutation()
        let oldGame=game,oldPositions=positions,oldManual=manualMoves,oldIndex=reviewIndex
        let first=moveCount+1
        game=updated;positions.append(contentsOf:boards);reviewIndex=moveCount
        manualMoves.formUnion(manualMoveNumbers ?? Set(first...moveCount))
        persist(checkpoint:false,wait:true)
        if let error=saveError {
            game=oldGame;positions=oldPositions;manualMoves=oldManual;reviewIndex=oldIndex
            return error
        }
        player.load(game:game);player.seek(to:moveCount)
        let oldBoard=DeferredMoveHistory.states(oldPositions.last!),newBoard=DeferredMoveHistory.states(positions.last!)
        resolveAdjustmentGuidance(Set(oldBoard.indices.filter{oldBoard[$0] != newBoard[$0]}))
        resetObservationHistory();resetWarningMonitor();resetPending();clearBlock()
        synchronized=false;boardReadyForPass=false;timingNeedsFreshEpoch=true
        if !allowDeferred {
            // Attach existing timed turns to the approved moves without charging
            // again. Unknown extra turns still require explicit clock review.
            clock.finalizeLiveHistory(mapping:[:],moveCount:moveCount,blackToPlay:nextPlayer == .black)
            if !timingAccounted {
                clock.recover(toBlack:nextPlayer == .black,reason:"Missed moves entered manually without complete timing. Check both clocks before resuming.",at:ProcessInfo.processInfo.systemUptime)
            }
        }
        checkpointPendingMoves()
        status="Saved \(draft.moves.count) recovered moves. Check the board before resuming."
        let selected=game.moves.suffix(draft.moves.count).enumerated().map { offset,move -> [String:Any] in
            ["moveNumber":first+offset,"color":move.0.rawValue,"point":move.1.map{$0.1*game.boardSize+$0.0} as Any? ?? NSNull()]
        }
        let automatic=allowDeferred && manualMoveNumbers?.isEmpty==true
        var evidence:[String:Any]=["reason":automatic ? "saved observation sequence recovery":"manual sequence recovery","size":game.boardSize,"selectedMoves":selected,
            "orderSource":automatic ? "repeated local sightings":"reviewed sequence",
            "timingUnavailableReason":"Historical order recovery does not reconstruct clock presses."]
        evidence["game"]=autosaveURL?.lastPathComponent ?? "local"
        evidence["snapshotHeldAt"]=draft.snapshotHeldAt
        evidence["cameraClipScope"]="Around approval; the frozen interpretation may be older. This is a history recovery, not a training label for every intersection."
        if let observation=draft.observation {evidence["observedPosition"]=observation.signature.map(\.rawValue)}
        if let clip=onEvidenceCapture?(evidence) {evidence["evidenceCapture"]=clip}
        trace(event:"manual sequence approved",extra:evidence)
        if trial.lastTwoMovesWerePasses {finish()}
        do {try flushStorage()} catch {return error.localizedDescription}
        return nil
    }
    @discardableResult func undo(expectedSignature:String?=nil)->String? {
        undoLastMove(expectedSignature:expectedSignature)
    }
    private func undoLastMove(expectedSignature:String?=nil,takeBackAt:Double?=nil)->String? {
        guard !hasDeferredMoves else {status="Resolve the review sections before undoing saved moves.";return status}
        guard !recoveryReadBlocked,hasGame,moveCount>0 else { return "There is no editable saved move to undo." }
        if let expectedSignature {
            guard expectedSignature==RecordingIdentity.signature(for:game),pendingMoveCount==0,!hasUnfinishedReviews else {
                return "The saved game or pending board changes changed. Close this preview and review Undo move again."
            }
        }
        // Preserve the previous record before a correction changes the autosave.
        do {try recordingStore.preserveBeforeUndo(sgf())}
        catch {saveError="Could not preserve the game before undo: \(error.localizedDescription)";return saveError}
        for i in reviewHistory.sections.indices {
            guard reviewHistory.sections[i].committed,let start=reviewHistory.sections[i].savedStart,
                  let moves=reviewHistory.sections[i].moves,start<moveCount,moveCount<=start+moves.count,
                  reviewHistory.sections[i].undoneMoveNumbers?.contains(moveCount) != true else {continue}
            reviewHistory.sections[i].undoneMoveNumbers=(reviewHistory.sections[i].undoneMoveNumbers ?? [])+[moveCount]
        }
        placementChimes = PlacementChimeMonitor()
        manualMoves.remove(moveCount); game.moves.removeLast(); positions.removeLast(); reviewIndex=moveCount
        resetWarningMonitor()
        player.load(game:game);player.seek(to:moveCount);state = .paused
        suspendVision("",checkpoint:false)
        if let takeBackAt {
            takeBackVerification=LocalTakeBackVerification(target:DeferredMoveHistory.states(player.board),after:takeBackAt)
            clock.takeBack(to:moveCount,blackToPlay:nextPlayer == .black)
            status="Move taken back. Match the physical board to the recorded position, then Resume."
        } else {
            clock.undo(to:moveCount,blackToPlay:nextPlayer == .black)
            status="Last move undone. Restore the physical board to this position, then Resume recording."
        }
        persist()
        if !reviewHistory.sections.isEmpty {saveReviewHistory()}
        trace(event:takeBackAt == nil ? "undo":"take back")
        do {try flushStorage()} catch {return error.localizedDescription}
        return saveError ?? pendingSaveError ?? reviewSaveError ?? clock.saveError
    }
    func attachClock(_ settings:LocalClockSettings) {
        guard !recoveryReadBlocked,state == .paused,pendingMoveCount==0,!clock.enabled,settings.validationError==nil,settings.kind != .none else {return}
        clock.configure(settings,blackToPlay:nextPlayer == .black,baseMove:moveCount)
        persist();trace(event:"local clock attached")
    }
    func sgf()->String {
        var props=["GM":["1"],"FF":["4"],"CA":["UTF-8"],"SZ":[String(game.boardSize)],"RU":[game.info.rules ?? "Japanese"],"PL":[game.initialPlayer == .white ? "W":"B"],"AP":["PhysicalGo:0.134"],
            "C":["Physical Go camera recording. Review move history before sharing."]]
        for (tag,value) in [("DT",game.info.date),("PB",game.info.playerBlack),("PW",game.info.playerWhite),
            ("BR",game.info.blackRank),("WR",game.info.whiteRank),("KM",game.info.komi),("RE",game.info.result),("EV",game.info.event)] {
            if let value,!value.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty {props[tag]=[value]}
        }
        if game.handicap>0 {props["HA"]=[String(game.handicap)]}
        // Persist the restoration gate in the same write as the shortened history.
        if isCheckingTakeBack {props["PGTAKEBACK"]=["1"]}
        for stone in [Stone.black,.white] {
            let points=game.setup.filter {$0.0 == stone}.map {SGFCoordinates.toSGF(x:$0.1,y:$0.2)}
            if !points.isEmpty {props[stone == .black ? "AB":"AW"]=points}
        }
        props.merge(clock.engine.settings.sgfProperties) {_,new in new}
        if clock.enabled && clock.baseMove>0 {props["C",default:[]].append("Clock started or corrected after move \(clock.baseMove). Earlier times are not inferred.")}
        // Removal provenance belongs to the root even when no moves remain.
        let removalNotes=game.sourceTree?.mainLineNodes.first?.props["C"]?.filter{$0.hasPrefix("False detection removed:")} ?? []
        props["C",default:[]].append(contentsOf:removalNotes)
        var nodes=[SGFNode(props:props)]
        let sourceMoves=game.sourceTree?.mainLineNodes.filter{$0.props["B"] != nil || $0.props["W"] != nil} ?? []
        for (i,move) in game.moves.enumerated() {
            var node=[move.0 == .black ? "B" : "W":[move.1.map{SGFCoordinates.toSGF(x:$0.0,y:$0.1)} ?? ""]]
            let tag=move.0 == .black ? "B":"W"
            if sourceMoves.indices.contains(i),sourceMoves[i].props[tag]==node[tag] {
                // A restored clock may start after these moves. Keep their
                // recorded times even when the current clock has no entries.
                for property in ["C","BL","WL","OB","OW"] {node[property]=sourceMoves[i].props[property]}
            }
            node.merge(clock.sgfMoveProperties(i+1)) {_,new in new}
            if manualMoves.contains(i+1),node["C"]?.contains("Entered manually.") != true {node["C",default:[]].append("Entered manually.")}
            nodes.append(SGFNode(props:node))
        }
        return SGFWriter.serialize(SGFTree(branches:[.init(sequence:nodes)]))
    }
    /// Save a validated correction to new files before switching the open session.
    /// Cancellation, stale previews and write failures cannot alter accepted moves.
    func applyHistoricalCorrection(_ plan:HistoricalMoveCorrection)throws {
        guard hasGame,autosaveURL==plan.sourceURL,checkpointSignature==plan.sourceSignature,
              try HistoricalMoveCorrection.fingerprint(reviewHistory)==plan.sourceReviews else {
            throw RecordingStore.Failure(message:"The recording changed. Close this preview and check the move again.")
        }
        if let reason=HistoricalMoveCorrection.unavailableReason(self) {throw RecordingStore.Failure(message:reason)}
        holdForReviewMutation()
        if let error=saveSession() {throw RecordingStore.Failure(message:error)}
        let label=plan.edits.count==1 ? "move \(plan.number)":"\(plan.edits.count) moves"
        let file=plan.sourceURL.deletingLastPathComponent().appendingPathComponent("Physical Go corrected \(label) \(UUID().uuidString).sgf")
        let signature=RecordingIdentity.signature(for:plan.game)
        let store=RecordingStore();store.bind(to:file,savedSignature:signature)
        do {
            try store.saveReviews(plan.reviews)
            try clock.writeHistoricalCorrection(to:file,signature:signature,moveCount:plan.game.moves.count,
                blackToPlay:(plan.game.moves.last?.0.opponent ?? plan.game.initialPlayer ?? .black) == .black,
                discardedMoves:plan.discardedMoves,hasReviews:plan.reviews.active)
            if let ledger=stoneLedger {
                // Keep original IDs/receipts in the corrected copy. Reconciliation
                // on restore changes coordinates or archives a truncated suffix.
                try store.savePending(.init(version:1,signature:signature,history:MoveObservationHistory().checkpoint,stoneLedger:ledger))
            }
            // Publish the SGF last: an incomplete copy cannot appear as a game.
            try store.saveGame(plan.text,signature:signature)
        } catch {
            storageWriter.perform {
                for suffix in ["sgf","reviews.json","clock.json","pending.json"] {
                    try? FileManager.default.removeItem(at:file.deletingPathExtension().appendingPathExtension(suffix))
                }
            }
            throw error
        }
        try restoreSavedGame(from:file)
        reviewNotice=plan.removesFalseDetection
            ? "False move \(plan.number) removed. Original recording preserved. \(nextPlayer.rawValue.capitalized) still has this turn. Check the board and both clock times before resuming."
            : "\(plan.edits.count==1 ? "Move \(plan.number)":"\(plan.edits.count) moves") corrected. Original recording preserved. \(plan.discardedMoves==0 ? "Later moves retained.":"Later moves remain in the original recording.") Check the live board before resuming."
        trace(event:plan.removesFalseDetection ? "false detection removed":"historical move corrected",extra:["move":plan.number,"source":plan.sourceURL.lastPathComponent,"discardedMoves":plan.discardedMoves,
            "corrections":plan.edits.map { edit -> [String:Any] in
                ["move":edit.number,"point":edit.destination.map{$0.row*game.boardSize+$0.col} as Any? ?? NSNull(),"removed":edit.destination==nil]
            }])
    }
    private func persist(checkpoint:Bool=true,wait:Bool=false) {
        guard let autosaveURL else { return }
        do {
            try recordingStore.saveGame(sgf(),signature:checkpointSignature,wait:wait); saveError=nil
            clock.bind(to:autosaveURL,signature:checkpointSignature)
            if checkpoint {checkpointPendingMoves()}
        } catch { saveError="Game is in memory but autosave failed: \(error.localizedDescription)" }
    }
}


extension GameRecorder {
    func correctReviewObservation(_ edit:ReviewObservationEdit)throws {
        guard hasGame,!recoveryReadBlocked,autosaveURL==edit.recordingURL,
              checkpointSignature==edit.signature,edit.savedMoveNumber==nil else {
            throw RecordingStore.Failure(message:"The recording changed, or this correction belongs to a saved move. Reopen the preview.")
        }
        let changed=try edit.applying(to:reviewHistory)
        guard changed.validate(size:game.boardSize,signature:checkpointSignature) else {
            throw RecordingStore.Failure(message:"The corrected review could not be validated.")
        }
        holdForReviewMutation()
        // Retrying this explicit edit first repairs any failed queued session save.
        if storageWriter.error != nil,let error=saveSession() {throw RecordingStore.Failure(message:error)}
        // Persist before publishing; a failed write leaves the visible draft and
        // accepted game untouched. Original evidence is stored in the sidecar.
        try recordingStore.saveReviews(changed)
        reviewHistory=changed;reviewSaveError=nil
        reviewCameraWitnesses=[];reviewCameraPosition=nil;reviewCameraRevision += 1
        reviewNotice="Detected stone corrected. Check the remaining review changes before continuing."
        trace(event:"review observation corrected",extra:["reviewID":edit.reviewID.uuidString,"from":edit.from.row*game.boardSize+edit.from.col,"to":edit.to.row*game.boardSize+edit.to.col])
    }
    private func saveReviewHistory(wait:Bool=false) {
        do {try recordingStore.saveReviews(reviewHistory,wait:wait);reviewSaveError=nil}
        catch {reviewSaveError="Review history could not be saved: \(error.localizedDescription). Keep the app open and retry saving."}
    }
    func retryReviewSave() {
        if recoveryReadBlocked {
            do {
                try restoreChronology()
            } catch { /* The corresponding load error remains visible; no writes. */ }
        } else {retryRecordingSave()}
    }
    private func restoreReviewHistory()throws {
        do {
            let restored=try recordingStore.loadReviews(game:game)
            reviewHistory=restored.history;recoveredReviewCommit=restored.recoveredCommit
            reviewSaveError=nil;reviewLoadFailed=false
            if reviewHistory.active {
                resetObservationHistory();clock.pause("Saved live clock restored · paused")
                status="Restored \(reviewHistory.unresolved) reviews and \(reviewHistory.retainedMoveCount) later ordered moves. Resume recording to keep tracking."
            }
        } catch {reviewLoadFailed=true;reviewSaveError="Could not restore review history: \(error.localizedDescription)";throw error}
    }
    @discardableResult private func retainDeferred(_ observation:BoardObservation,now:Double,allowStart:Bool)->Bool {
        guard clock.provisionalMoves.isEmpty || hasIndependentTurnTiming else {return false}
        let wasActive=hasDeferredMoves
        let readings=observation.signature
        if !wasActive {
            let saved=DeferredMoveHistory.states(player.board)
            let hasAddition=observation.readings.enumerated().contains { point,reading in
                point<saved.count && reading.confidence>=0.8 && reading.occupancy.stone != nil
                    && reading.occupancy != saved[point]
            }
            // Missing recorded stones alone are recognition/restoration issues,
            // not evidence of a new move sequence. Let the existing discrepancy
            // guidance track them instead of starting a removal/reappearance queue.
            guard hasAddition else {reviewHistory.interrupt();return false}
        }
        let proposals=observationHistory.tentativeSequences
        let certified:ClearBoardTiming.ObservedTurn?
        if wasActive,observation.handObstructed == false,let baseline=reviewHistory.latest,let next=reviewHistory.nextColor,
           !readings.contains(.uncertain),baseline.indices.allSatisfy({baseline[$0] == .empty || baseline[$0]==readings[$0]}) {
            let additions=baseline.indices.filter{baseline[$0] == .empty && readings[$0].stone != nil}
            certified=additions.count==1 ? clearBoardTiming.observedTurns(base:baseline,excluding:[],after:timingEpoch)
                .first{$0.color==next && $0.locations==Set(additions)}:nil
        } else {certified=nil}
        guard reviewHistory.observe(observation,base:player.board,game:game,signature:checkpointSignature,now:now,allowStart:allowStart,
                                    certifiedPoint:certified?.locations.first,
                                    requiresTurnCertification:wasActive && observation.handObstructed == false && observation.capturedAt != nil) else {return false}
        if !wasActive {
            reviewHistory.sections[reviewHistory.sections.count-1].suggestedOrders=proposals.map {points in
                points.enumerated().map {offset,point in DeferredMoveHistory.Move(color:offset%2==0 ? nextPlayer:nextPlayer.opponent,point:BoardPosition(point/game.boardSize,point%game.boardSize))}
            }
            resetObservationHistory();resetWarningMonitor();clearBlock();resetPending()
            synchronized=false;boardReadyForPass=false
        }
        if let section=reviewHistory.sections.last {
            synchronized=true
            if wasActive,let move=section.moves?.first,section.moves?.count==1 {
                let changed=Set(section.before.indices.filter{section.before[$0] != section.after[$0]})
                let estimate=certified?.estimate ?? clearBoardTiming.estimate(target:section.after,changed:changed,after:timingEpoch)
                if let estimate {
                    clock.recordLiveMove(id:section.id,black:move.color == .black,at:now,observedAt:estimate.time,estimate:estimate)
                    clearBoardTiming.consume(through:estimate.time)
                    noteVisibilityProgress()
                } else {clock.holdForUnobservedTurns(lastReliableAt:lastEstablishedViewAt,next:reviewHistory.nextColor,at:now)}
            } else if !wasActive,hasIndependentTurnTiming {
                // The completed turns already have separate durable presses.
            } else if boardRestorationPlan(section.id) != nil || section.before.indices.allSatisfy({
                section.before[$0]==section.after[$0] || (section.before[$0].stone != nil && section.after[$0] == .empty)
            }) {
                // A supported physical disturbance is not another turn.
                let color=clock.engine.blackToPlay ? Stone.black:.white
                reviewHistory.sections[reviewHistory.sections.count-1].liveNext=color
            } else {
                clock.holdForUnobservedTurns(lastReliableAt:lastEstablishedViewAt,next:reviewHistory.nextColor,at:now)
            }
        }
        if let section=reviewHistory.sections.last,let number=section.reviewNumber {
            let event:[String:Any]=["game":autosaveURL?.lastPathComponent ?? "local","reason":"unresolved move-order section","reviewNumber":number,"reviewID":section.id.uuidString,"uptime":now,"labelsAreGroundTruth":false]
            reviewHistory.sections[reviewHistory.sections.count-1].evidenceFolder=onEvidenceCapture?(event)
        }
        saveReviewHistory()
        status="Recording continues · \(reviewHistory.unresolved) sections can be reviewed after play."
        trace(event:"review history extended",now:now,extra:["reviewCount":reviewHistory.reviews.count,"unresolvedReviews":reviewHistory.unresolved,"laterOrderedMoves":reviewHistory.retainedMoveCount])
        if let section=reviewHistory.sections.last,section.moves==nil {
            // A new review can arise while clocks are already paused; it needs
            // its own notice, independent of an automatic-pause transition.
            onReviewNeeded?()
            Task {await recoverSavedReviewOrder(section.id)}
        }
        return true
    }
    /// Recover without pausing live play or inventing historical clock presses.
    /// A unique legal sequence is retained automatically; ambiguity stays a review.
    func recoverSavedReviewOrder(_ id:UUID) async {
        guard let url=autosaveURL,
              let section=reviewHistory.sections.first(where:{$0.id==id}),!section.committed,section.moves==nil,
              let context=contextForReview(id),context.turnKnown else {return}
        let trial=SGFPlayer();trial.load(game:context.game);trial.seek(to:context.game.moves.count)
        let first=trial.turn,signature=checkpointSignature
        do {
            let result=try await Task.detached(priority:.utility) {
                try ReviewOrderRecovery.load(url:url.deletingPathExtension().appendingPathExtension("observations.jsonl"),
                    before:section.before,after:section.after,first:first,through:section.recordedAt)
            }.value
            guard autosaveURL==url,checkpointSignature==signature,
                  let index=reviewHistory.sections.firstIndex(where:{$0.id==id}),
                  reviewHistory.sections[index].moves==nil,!reviewHistory.sections[index].committed,
                  let current=contextForReview(id),current.turnKnown,
                  self.signature(for:current.game)==self.signature(for:context.game) else {return}
            var orders=[[DeferredMoveHistory.Move]]()
            for points in result.orders {
                trial.load(game:current.game);trial.seek(to:current.game.moves.count)
                var moves=[DeferredMoveHistory.Move]()
                for point in points {
                    let color=trial.turn
                    guard trial.tryPlayMove(color:color,x:point%game.boardSize,y:point/game.boardSize)==nil else {break}
                    moves.append(.init(color:color,point:BoardPosition(point/game.boardSize,point%game.boardSize)))
                }
                if moves.count==points.count,DeferredMoveHistory.states(trial.board)==section.after {orders.append(moves)}
            }
            reviewHistory.sections[index].suggestedOrders=orders
            if orders.count==1 {
                reviewHistory.sections[index].moves=orders[0]
                reviewHistory.sections[index].resolvedAfter=section.after
                reviewHistory.sections[index].resolvedAt=Date().timeIntervalSince1970
                reviewHistory.sections[index].recoverySource="repeated local sightings v1"
                reviewHistory.sections[index].reason="Recovered automatically from repeated sightings; checked against the Go rules and saved camera position."
                status="Recovered \(orders[0].count) moves from saved observations. \(reviewHistory.unresolved) sections still need review."
            }
            saveReviewHistory()
            trace(event:"saved observation order recovery",extra:["reviewID":id.uuidString,"legalOrders":orders.count,
                "automaticallyResolved":orders.count==1,"message":result.message,
                "placementIntervals":result.intervals.map{["point":$0.point,"emptyThrough":$0.emptyThrough,"presentBy":$0.presentBy] as [String:Any]}])
        } catch {trace(event:"saved observation recovery unavailable",extra:["reviewID":id.uuidString,"error":error.localizedDescription])}
    }
    /// Earlier resolved sections supply full ko history. When an earlier gap is
    /// unresolved, review uses a frozen position and full validation is deferred.
    func contextForReview(_ id:UUID)->(game:SGFGame,turnKnown:Bool)? {
        guard let index=reviewHistory.sections.firstIndex(where:{$0.id==id}) else {return nil}
        let section=reviewHistory.sections[index]
        if section.committed,let start=section.savedStart {
            var prefix=game;prefix.moves=Array(game.moves.prefix(start));return (prefix,true)
        }
        var prefix=game
        let trial=SGFPlayer();trial.load(game:prefix);trial.seek(to:prefix.moves.count)
        for earlier in reviewHistory.sections.prefix(index) where !earlier.committed {
            guard let moves=earlier.moves else {
                let previous=reviewHistory.sections.prefix(index).last?.moves?.last?.color.opponent ?? .black
                return (DeferredMoveHistory.positionGame(section.before,size:game.boardSize,rules:game.info.rules,turn:previous),false)
            }
            for move in moves {
                guard trial.tryPlayMove(color:move.color,x:move.point?.col ?? -1,y:move.point?.row ?? -1)==nil else {
                    return (DeferredMoveHistory.positionGame(section.before,size:game.boardSize,rules:game.info.rules,turn:moves.last?.color.opponent ?? .black),false)
                }
                prefix.moves.append((move.color,move.point.map{($0.col,$0.row)}))
            }
        }
        return (prefix,true)
    }
    func canWithdrawAccidentalMoves(_ id:UUID)->Bool {accidentalWithdrawalPlan(id) != nil}
    /// Resolve the addition and its later removal as one explicit cleanup,
    /// preserving every independently legal later move and all source snapshots.
    @discardableResult func withdrawAccidentalMoves(_ id:UUID,removedByPlayer:Bool,
                                                   now:Double=ProcessInfo.processInfo.systemUptime)->String? {
        guard hasGame,!recoveryReadBlocked,!reviewing,removedByPlayer,let plan=accidentalWithdrawalPlan(id) else {
            return "Choose the accidental stones to undo. Later moves must remain legal before this cleanup can be saved."
        }
        guard accidentalRemovalVerified(plan,now:now) else {
            return "The camera is still checking the cleanup. Remove only the marked extra stones and keep your hands clear."
        }
        holdForReviewMutation()
        let previous=reviewHistory
        for i in reviewHistory.sections.indices where plan.sectionIDs.contains(reviewHistory.sections[i].id) {
            let sectionID=reviewHistory.sections[i].id
            reviewHistory.sections[i].moves=plan.moves[sectionID]
            reviewHistory.sections[i].resolvedAfter=plan.results[sectionID]
            reviewHistory.sections[i].resolvedAt=Date().timeIntervalSince1970
            reviewHistory.sections[i].recoverySource="Player removed accidental out-of-turn stones; related removals resolved together and later legal moves preserved."
        }
        saveReviewHistory(wait:true)
        if let error=reviewSaveError {reviewHistory=previous;return error}
        trace(event:"accidental stones withdrawn",extra:["reviewIDs":plan.sectionIDs.map(\.uuidString),
            "removedPoints":plan.removedPoints.sorted(),"keptLaterMoves":plan.keptMoves.count])
        if reviewHistory.unresolved==0 {return finalizeReviews()}
        status="Accidental stones removed from the record. Later moves are preserved; \(reviewHistory.unresolved) reviews remain."
        reviewNotice="Cleanup saved. Later moves are preserved."
        return nil
    }
    @discardableResult func resolveReview(_ id:UUID,draft:MoveRecoveryDraft,overrideCamera:Bool,resolutionReason:String?=nil,revision:ReviewRevision?=nil)->String? {
        if let revision,!revision.matches(self) {return "This review changed. Close and reopen it before accepting."}
        guard hasGame,!recoveryReadBlocked,!reviewing,
              let index=reviewHistory.sections.firstIndex(where:{$0.id==id}),!reviewHistory.sections[index].committed else {return "Pause recording before resolving this section."}
        guard let context=contextForReview(id),
              context.game.moves.count==draft.baseGame.moves.count,
              context.game.moves.elementsEqual(draft.baseGame.moves,by:{$0.0==$1.0 && $0.1?.0==$1.1?.0 && $0.1?.1==$1.1?.1}) else {
            return "The review context changed. Close and reopen it before accepting."
        }
        let approvalStarted=ProcessInfo.processInfo.systemUptime
        trace(event:"section approval started",extra:["reviewID":id.uuidString])
        let after=DeferredMoveHistory.states(draft.board)
        guard after==reviewHistory.sections[index].after || overrideCamera else {
            return "Your sequence and the saved camera snapshot differ. Compare the pink-marked intersections below; correct the sequence or confirm that the camera snapshot is wrong."
        }
        let trial=SGFPlayer();trial.load(game:draft.baseGame);trial.seek(to:draft.baseGame.moves.count)
        var moves=[DeferredMoveHistory.Move]()
        for point in draft.moves {
            let color=trial.turn
            if let error=trial.tryPlayMove(color:color,x:point?.col ?? -1,y:point?.row ?? -1) {return error.rawValue}
            moves.append(.init(color:color,point:point))
        }
        holdForReviewMutation()
        reviewHistory.sections[index].moves=moves
        reviewHistory.sections[index].recoverySource=resolutionReason
        reviewHistory.sections[index].resolvedAfter=after
        reviewHistory.sections[index].resolvedAt=Date().timeIntervalSince1970
        saveReviewHistory(wait:true)
        if let reviewSaveError {return reviewSaveError}
        trace(event:"review section resolved",extra:["review":reviewHistory.sections[index].reviewNumber ?? 0,"approvalSeconds":ProcessInfo.processInfo.systemUptime-approvalStarted,"selectedMoves":moves.map{["color":$0.color.rawValue,"point":$0.point.map{$0.row*game.boardSize+$0.col} as Any? ?? NSNull()]}])
        if reviewHistory.unresolved==0 {return finalizeReviews()}
        status="Review saved. \(reviewHistory.unresolved) sections still need review. Later moves remain preserved."
        reviewNotice="Review \(reviewHistory.sections[index].reviewNumber ?? 0) saved."
        return nil
    }
    @discardableResult func finalizeReviews()->String? {
        guard [.paused,.finished].contains(state),hasDeferredMoves,reviewHistory.unresolved==0 else {return "Resolve every red review section first."}
        if let reviewSaveError {return reviewSaveError}
        guard reviewHistory.anchorSignature==checkpointSignature else {return "The saved game changed; the review history has been preserved separately."}
        var draft=MoveRecoveryDraft(recorder:self,observation:nil)
        let trial=SGFPlayer();trial.load(game:game);trial.seek(to:moveCount)
        var manual=Set<Int>(),number=moveCount
        for i in reviewHistory.sections.indices where !reviewHistory.sections[i].committed {
            let section=reviewHistory.sections[i]
            for move in section.moves ?? [] {
                let error=trial.tryPlayMove(color:move.color,x:move.point?.col ?? -1,y:move.point?.row ?? -1)
                if let error {
                    let reason="The complete sequence needs another look here: \(error.rawValue)"
                    reviewHistory.requireReview(at:i,reason:reason);saveReviewHistory(wait:true);return reason
                }
                _=draft.add(move.point,checkCameraColor:false);number += 1
                if (section.reviewNumber != nil && section.recoverySource==nil) || section.manual == true {manual.insert(number)}
            }
            if DeferredMoveHistory.states(trial.board) != (section.resolvedAfter ?? section.after) {
                let reason="Earlier corrections change the position here. Review this section against the corrected history."
                reviewHistory.requireReview(at:i,reason:reason);saveReviewHistory(wait:true);return reason
            }
        }
        // A false camera event may be resolved as no moves at all.
        if !draft.moves.isEmpty,let error=approveRecovery(draft,allowDeferred:true,manualMoveNumbers:manual) {return error}
        let scoreChanged=reviewHistory.scoredPosition.map{$0 != DeferredMoveHistory.states(player.board)} ?? false
        if scoreChanged {game.info.result=nil}
        var start=reviewHistory.baseMove ?? moveCount
        var clockMapping=[UUID:Int]()
        for i in reviewHistory.sections.indices where !reviewHistory.sections[i].committed {
            if reviewHistory.sections[i].moves?.count==1 {clockMapping[reviewHistory.sections[i].id]=start+1}
            reviewHistory.sections[i].savedStart=start;start += reviewHistory.sections[i].moves?.count ?? 0
            reviewHistory.sections[i].committed=true
        }
        clock.finalizeLiveHistory(mapping:clockMapping,moveCount:moveCount,blackToPlay:nextPlayer == .black)
        let ending=reviewHistory.endRequested || player.lastTwoMovesWerePasses
        handInterruptedTurnOrder=false
        reviewHistory.anchorSignature=nil;reviewHistory.baseMove=nil;reviewHistory.endRequested=false;reviewHistory.turnOverride=nil
        persist()
        saveReviewHistory(wait:true);resetObservationHistory();resetWarningMonitor()
        status="All reviews resolved. \(moveCount) moves saved; SGF is ready to export."
        trace(event:"review queue finalized",extra:["reviewHistory":((try? JSONSerialization.jsonObject(with:JSONEncoder().encode(reviewHistory))) ?? NSNull())])
        if ending {finish()}
        if scoreChanged {status="Reviews resolved. The corrected board differs from the scored board; score the game again before saving the result."}
        do {try flushStorage()} catch {return error.localizedDescription}
        if reviewSaveError==nil && saveError==nil {reviewNotice=scoreChanged ? status:"Review saved. All reviews resolved · \(moveCount) moves saved."}
        return reviewSaveError
    }
}

/// Clock continuity is independent of move-confirmation delays. A readable
/// region still supplies chronology even when the complete position is unclear.
struct CameraViewContinuity {
    private var began:Double?
    private var last:Double?
    private(set) var samples=0
    mutating func reset() {began=nil;last=nil;samples=0}
    func duration(at now:Double)->Double {began.map {max(0,now-$0)} ?? 0}
    mutating func observe(unverified:Int,total:Int,now:Double)->Bool {
        guard now.isFinite,total>0,unverified>=0,unverified<=total else {reset();return false}
        if let last,now<=last {return false}
        if let last,now-last>1.5 {reset()}
        last=now
        guard unverified>max(2,total/3) else {began=nil;samples=0;return false}
        if began==nil {began=now}
        samples += 1
        return samples>=5 && duration(at:now)>=10
    }
}
