import SwiftUI
import AVFoundation

@MainActor struct LocalPlayPresentation {
    struct Correction {
        let id:UUID
        let title:String
        let guidance:String
    }
    let correction:Correction?
    let automaticHold:Bool
    let captureHold:Bool
    let transportTitle:String
    let showsIndependentPause:Bool
    let title:String
    init(recorder:GameRecorder,clock:LocalGameClock) {
        // A review or storage gate must not hide the ability to stop checking.
        showsIndependentPause = recorder.hasGame && recorder.state != .finished &&
            (clock.running || recorder.state == .recording || recorder.state == .verifying) &&
            [.clockReview,.storageBlocked].contains(recorder.playFlow)
        if !clock.running,recorder.state != .finished,let plan=recorder.pendingCaptureReview {
            correction=Correction(id:plan.id,title:"Finish capture…",
                guidance:"The capturing move has not been saved. Choose Finish capture to verify the removal and confirm it, then Resume. Clocks stay stopped until then.")
        } else if !clock.running,recorder.state != .finished,let plan=recorder.pendingBoardRestoration {
            correction=Correction(id:plan.id,title:"Check moved stones…",
                guidance:"The physical board needs checking against the saved position. Choose Check moved stones before resuming the clocks.")
        } else {correction=nil}
        automaticHold = recorder.playFlow == .checking && correction==nil
        captureHold = recorder.playFlow == .removingCapturedStones && correction==nil
        transportTitle = correction?.title ?? (captureHold
            ? (recorder.automaticCaptureConflictPoints.isEmpty ? "Paused for stone removal":"Paused for board check")
            : automaticHold ? "Pause checking" : [.playing,.removingCapturedStones].contains(recorder.playFlow) ? "Pause"
            : recorder.playFlow == .clockReview ? "Review & resume…" : recorder.awaitingFirstStart ? "Start":"Resume")
        if let correction {title=correction.title.replacingOccurrences(of:"…",with:"")+" · clocks stopped"}
        else if recorder.awaitingFirstStart && recorder.state == .paused {title="Ready to start"}
        else if recorder.state == .finished {title="Game finished"}
        else if recorder.playFlow == .storageBlocked {title="Saving needs attention · clocks stopped"}
        else if recorder.playFlow == .clockReview {title="Review clock times · clocks stopped"}
        else if recorder.state == .paused {title="Game paused"}
        else if !recorder.automaticCaptureConflictPoints.isEmpty {title="Check board · clocks stopped"}
        else if recorder.automaticCaptureStatus != nil {title="Removing captured stones · clocks stopped"}
        else if automaticHold {title="Checking board · clocks stopped"}
        else if clock.enabled && !clock.running {title="Clocks paused"}
        else if clock.running && !clock.provisionalMoves.isEmpty {title="Playing"}
        else if !recorder.synchronized {title="Checking board"}
        else {title="Playing"}
    }
}

/// Current instructions come from current state, never from an old pause reason.
@MainActor struct LocalPlayStatus {
    let title:String
    let detail:String
    let nextStep:String
    init(recorder:GameRecorder,orientation:BoardOrientation = .init(0)) {
        let clock=recorder.clock
        let presentation=LocalPlayPresentation(recorder:recorder,clock:clock)
        let clocks=clock.enabled ? (clock.running ? "Clock running.":"Clocks stopped."):""
        if let error=recorder.saveError ?? recorder.pendingSaveError ?? recorder.reviewSaveError ?? clock.saveError {
            title="Saving needs attention";detail=error;nextStep="Retry saving before continuing."
        } else if recorder.state == .finished {
            title="Game finished";detail="\(recorder.moveCount) moves saved. \(clocks)"
            nextStep=recorder.hasUnfinishedReviews ? "Resolve the remaining reviews before exporting the complete game.":"The saved game is ready for scoring or export."
        } else if recorder.isCheckingTakeBack,let verification=recorder.takeBackVerification {
            title="Match the physical board"
            detail="Move \(recorder.moveCount) is the target. \(clocks)"
            let size=recorder.game.boardSize
            let status=verification.status()
            nextStep=status == .ready
                ? "The camera confirms the target. Press Resume for \(recorder.nextPlayer.rawValue.capitalized) to play."
                : status.guidance {BoardCoordinates.name(point:$0,size:size,orientation:orientation)}
        } else if let correction=presentation.correction {
            title=correction.title.replacingOccurrences(of:"…",with:"")
            detail="\(clocks) The saved game is preserved.";nextStep=correction.guidance
        } else if clock.requiresReview {
            if let section=recorder.reviewHistory.sections.last(where:{!$0.committed && $0.moves==nil && ($0.suggestedOrders?.count ?? 0)>1 && ReviewChangeKind.classify(before:$0.before,after:$0.after) == .additions}) {
                let count=section.before.indices.filter{section.before[$0] != section.after[$0]}.count
                title="Move order and clock times need review"
                detail="\(clocks) \(count) marked stones are detected; their move order is uncertain."
                nextStep="Open Review \(section.reviewNumber ?? 1) to confirm the sequence. Review & resume checks both clock times."
            } else {
                title="Check clock times";detail="\(clocks) The saved game is preserved."
                nextStep="Choose Review & resume to check both times before continuing."
            }
        } else if let capture=recorder.automaticCaptureStatus {
            title=recorder.automaticCaptureConflictPoints.isEmpty ? "Removing captured stones":"Check board before resuming"
            detail="Both clocks stopped. The capture is being checked."
            nextStep=recorder.state == .paused ? "Press Resume to continue checking the capture. Both clocks stay stopped until removal is verified.":capture
        } else if recorder.visibilityWarning {
            title="Clear the board view";detail="\(clocks) \(recorder.moveCount) moves saved."
            nextStep=GameRecorder.visibilityGuidance
        } else if recorder.handOverBoard && recorder.state == .recording {
            title="Waiting for hands to clear";detail="\(clocks) The move will be confirmed after the board is clear."
            nextStep="Keep the stones in place. Timing uses the first clear frame of the completed move."
        } else if recorder.needsTurnConfirmation {
            title="Confirm who plays next";detail="\(clocks) Earlier moves remain in the review history."
            nextStep="Choose Black or White below."
        } else if recorder.awaitingFirstStart && recorder.state == .paused {
            title="Ready to start";detail="Game setup saved. Timing and move recording have not started."
            nextStep="Press Start when both players are ready."
        } else if recorder.state == .paused {
            title="Game paused";detail="\(clocks) New moves are not being recorded."
            let turn=(recorder.liveNextPlayer ?? recorder.nextPlayer).rawValue.capitalized
            nextStep=recorder.pendingMoveCount>0
                ? "Press Resume to recheck \(recorder.pendingMoveCount) pending moves. Keep the stones in place."
                : "\(turn) plays next. Press Resume when ready; the board is verified before play continues."
        } else if recorder.state == .idle {
            title="Camera preview";detail="No game is being recorded.";nextStep="Save a game setup to begin."
        } else if !recorder.additionalUntimedPoints.isEmpty {
            title="Check unrecorded turns";detail="\(clocks) Earlier move times are retained."
            nextStep=recorder.spokenRecoveryInstruction(orientation:orientation)
        } else if let instruction=recorder.captureRemovalInstruction(orientation:orientation) {
            title="Remove captured stones";detail="\(clocks) Original move times are retained."
            nextStep=instruction
        } else if clock.running && !clock.provisionalMoves.isEmpty && !recorder.needsAttention {
            title="Playing";detail="Clock running. \(recorder.moveCount) moves saved."
            nextStep="\(recorder.placementAmbiguities.count) ambiguous placements retained. Click an ambiguity count to review earlier positions."
        } else if !recorder.synchronized || recorder.needsAttention || recorder.pendingMoveCount>0 {
            title="Checking the board";detail="\(clocks) \(recorder.moveCount) moves saved."
            nextStep=recorder.status
        } else {
            title="Playing";detail="\(clocks) \(recorder.moveCount) moves saved."
            nextStep="\((recorder.liveNextPlayer ?? recorder.nextPlayer).rawValue.capitalized) to play."
        }
    }
}

struct LocalPlayHeading:View {
    @ObservedObject var recorder:GameRecorder
    @ObservedObject var clock:LocalGameClock
    var body:some View {
        let state=LocalPlayPresentation(recorder:recorder,clock:clock)
        Text(state.title).font(.largeTitle.bold()).foregroundStyle(state.automaticHold ? Color.orange:Color.primary)
    }
}

struct LocalClockSettingsView:View {
    @Binding var settings:LocalClockSettings
    private func number(_ title:String,_ key:WritableKeyPath<LocalClockSettings,Int>)->some View {
        HStack {
            Text(title);Spacer()
            TextField(title,value:Binding(get:{settings[keyPath:key]},set:{settings[keyPath:key]=$0}),format:.number.grouping(.never))
                .frame(width:90).multilineTextAlignment(.trailing).accessibilityLabel(title)
        }
    }
    private func duration(_ title:String,_ key:WritableKeyPath<LocalClockSettings,Int>)->some View {
        HStack {
            Text(title);Spacer()
            TextField("Minutes",value:Binding(get:{settings[keyPath:key]/60},set:{settings[keyPath:key]=min(10080,max(0,$0))*60+max(0,settings[keyPath:key]%60)}),format:.number.grouping(.never))
                .frame(width:55).multilineTextAlignment(.trailing).accessibilityLabel(title+" minutes")
            Text("min").foregroundStyle(.secondary)
            TextField("Seconds",value:Binding(get:{settings[keyPath:key]%60},set:{settings[keyPath:key]=max(0,settings[keyPath:key]/60)*60+min(59,max(0,$0))}),format:.number.grouping(.never))
                .frame(width:45).multilineTextAlignment(.trailing).accessibilityLabel(title+" seconds")
            Text("sec").foregroundStyle(.secondary)
        }
    }
    var body:some View {
        VStack(alignment:.leading,spacing:8) {
            Picker("Clock",selection:$settings.kind) {
                ForEach(LocalClockSettings.Kind.allCases,id:\.self) {Text($0.label).tag($0)}
            }
            if settings.kind != .none {
                if settings.kind != .simple {duration(settings.kind == .fischer ? "Initial time":"Main time",\.mainSeconds)}
                switch settings.kind {
                case .byoyomi:
                    duration("Time per period",\.periodSeconds)
                    number("Byoyomi periods",\.periods)
                case .canadian:
                    duration("Time per overtime block",\.periodSeconds)
                    number("Moves per overtime block",\.stonesPerPeriod)
                case .fischer:
                    duration("Increment",\.incrementSeconds)
                    duration("Maximum time",\.maximumSeconds)
                case .simple:duration("Time per move",\.periodSeconds)
                default:EmptyView()
                }
                Picker("Automatically pause for captures",selection:Binding(get:{settings.capturePauseMinimum},set:{settings.automaticCaptureMinimum=$0})) {
                    Text("Off").tag(0)
                    Text("2 or more stones (AGA)").tag(2)
                    Text("3 or more stones").tag(3)
                    Text("5 or more stones").tag(5)
                }
                Text("Both clocks pause during removal. The opponent’s clock resumes after the cleared board is verified. A manual pause always stays paused.").font(.caption).foregroundStyle(.secondary)
                Text(settings.summary).font(.caption).foregroundStyle(.secondary)
                Text("The clock starts after the starting board is verified. A recognized legal move or Pass switches it to the other player.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let error=settings.validationError {Text(error).foregroundStyle(.red)}
        }
    }
}

/// The toolbar and detailed settings edit the same persisted audio level.
struct ClockVolumeControl:View {
    @ObservedObject var clock:LocalGameClock
    private var percentage:String {"\(Int((clock.sounds.volume*100).rounded()))%"}
    var body:some View {
        VStack(alignment:.leading,spacing:3) {
            Text("Voice & clock volume").font(.caption).foregroundStyle(.secondary)
            HStack(spacing:6) {
                Image(systemName:clock.sounds.volume==0 ? "speaker.slash.fill":"speaker.wave.2.fill")
                    .frame(width:20).accessibilityHidden(true)
                Slider(value:$clock.sounds.volume,in:0...1,step:0.01)
                    .accessibilityLabel("Voice and clock volume")
                    .accessibilityValue(percentage)
                Text(percentage).font(.caption.monospacedDigit()).frame(width:36,alignment:.trailing)
            }
        }.frame(width:190)
            .help("Adjust clock tones and spoken guidance. The level is saved automatically and does not change your Mac's system volume.")
    }
}

struct LocalClockSoundControls:View {
    @ObservedObject var clock:LocalGameClock
    var body:some View {
        VStack(alignment:.leading,spacing:8) {
            Toggle("Pause clock when the camera is interrupted",isOn:$clock.pauseOnInterruption)
            Toggle("Quiet beep when a move switches the clock",isOn:$clock.sounds.moveBeep)
            Toggle("Beep every second",isOn:$clock.sounds.tickEverySecond)
            Toggle("Beep during the final 10 seconds",isOn:$clock.sounds.tickFinalTen)
            Toggle("Speak the final 10 seconds",isOn:$clock.sounds.speakFinalTen)
            Toggle("Announce overtime and periods remaining",isOn:$clock.sounds.announcePeriods)
            Toggle("Announce 1:30 remaining without byoyomi",isOn:$clock.sounds.announceNinety)
            Toggle("Sound when time expires",isOn:$clock.sounds.timeoutSound)
            ClockVolumeControl(clock:clock)
            Picker("Voice",selection:$clock.sounds.voiceID) {
                Text("Amelia · Kokoro (included)").tag("")
                Text("System English voice").tag(KokoroSpeech.systemVoiceID)
                ForEach(AVSpeechSynthesisVoice.speechVoices().filter {$0.language.hasPrefix("en")},id:\.identifier) {voice in
                    Text("\(voice.name) (\(voice.language))").tag(voice.identifier)
                }
            }
            Text("Kokoro works offline. Countdown audio is cached; the speech model loads only when needed.").font(.caption).foregroundStyle(.secondary)
            Button("Preview voice") {clock.testSound()}
        }.toggleStyle(.checkbox)
    }
}

struct LocalClockPanel:View {
    @ObservedObject var clock:LocalGameClock
    @ObservedObject var recorder:GameRecorder
    var large=false
    var compact=false
    var showsStatus=true
    var onReview:(UUID)->Void = {_ in}
    var orientation=BoardOrientation(0)
    @AppStorage("PhysicalGo.clockSidesSwitched") private var sidesSwitched=false
    @State private var ambiguityColor:Stone?
    @State private var expanded=false
    @State private var correction=false
    @State private var resumeAfterReview=false
    private func review(resume:Bool) {
        recorder.pause()
        resumeAfterReview=resume;correction=true
    }
    var body:some View {
        let presentation=LocalPlayPresentation(recorder:recorder,clock:clock)
        VStack(alignment:.leading,spacing:large ? 18:8) {
            HStack {
                Text(clock.engine.settings.kind.label).font(large ? .title:.headline)
                Text(clock.engine.settings.summary).font(.callout).foregroundStyle(.secondary)
                Spacer()
                Menu("Clock options") {
                    Button("Switch sides",systemImage:"arrow.left.arrow.right") {sidesSwitched.toggle()}
                        .help("Swap the left and right clock displays to match where the players sit.")
                    if !large {Button("Large clock") {expanded=true}}
                    Button("Adjust clocks…") {review(resume:false)}.disabled(recorder.state == .finished)
                }.fixedSize()
                if large {
                    Button("\((recorder.liveNextPlayer ?? recorder.nextPlayer).rawValue.capitalized) pass") {recorder.pass()}.disabled(!recorder.canPass)
                }
            }
            HStack(spacing:16) {
                side(black:!sidesSwitched)
                side(black:sidesSwitched)
            }
            HStack(alignment:.center,spacing:16) {
                sideSummary(black:!sidesSwitched)
                transport.fixedSize(horizontal:true,vertical:false)
                sideSummary(black:sidesSwitched)
            }
            if showsStatus,recorder.needsTurnConfirmation,presentation.correction==nil {LiveTurnPrompt(recorder:recorder)}
            if showsStatus,let estimate=clock.latestPressEstimate {
                DisclosureGroup("Last virtual clock press") {
                    Text(estimate.summary).font(.callout)
                    if estimate.method == .handMotion,let lower=estimate.observedLower,let upper=estimate.observedUpper {
                        Text(String(format:"Observed interval %.2f s. The narrower error estimate is model-based and has not yet been calibrated against labeled video.",upper-lower)).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            if showsStatus,let note=clock.timingNote {
                DisclosureGroup("Earlier clock timing") {Text(note).font(.callout)}
            }
            if showsStatus {
                let message=LocalPlayStatus(recorder:recorder,orientation:orientation)
                VStack(alignment:.leading,spacing:6) {
                    Text(message.title).font(.headline)
                    Text(message.detail).font(.callout)
                    if !message.nextStep.isEmpty {Text(message.nextStep).font(.callout)}
                    if let notice=recorder.reviewNotice {Label(notice,systemImage:"checkmark.circle.fill").foregroundStyle(.green)}
                    if let error=clock.saveError {Text(error).foregroundStyle(.red)}
                }
            }
            if large {
                Text("Move recognition switches the clock automatically. Use the recording controls to pass. Countdown numbers show seconds remaining; byoyomi counts include the current period.")
                    .foregroundStyle(.secondary)
                Text("Clock and sound settings are under Info.").foregroundStyle(.secondary)
            }
        }.padding(large ? 24:12)
            .background(.quaternary.opacity(0.35),in:RoundedRectangle(cornerRadius:14))
            .sheet(isPresented:$expanded) {
                VStack {
                    HStack {Spacer();Button("Close large clock") {expanded=false}.keyboardShortcut(.cancelAction)}.padding([.top,.horizontal])
                    LocalClockPanel(clock:clock,recorder:recorder,large:true,onReview:onReview,orientation:orientation)
                }.frame(minWidth:960,minHeight:540)
            }
            .sheet(isPresented:Binding(get:{ambiguityColor != nil},set:{if !$0 {ambiguityColor=nil}})) {
                if let color=ambiguityColor {AmbiguityReviewView(recorder:recorder,orientation:orientation,color:color,onReview:onReview)}
            }
            .sheet(isPresented:$correction) {LocalClockCorrection(clock:clock,recorder:recorder,resumeAfterReview:resumeAfterReview)}
    }
    // One shared transport: recognizing a move, not pressing this button,
    // switches players. Keep the clock-review gate on every resume path.
    @ViewBuilder private var transport:some View {
        if recorder.isCheckingTakeBack {
            TimelineView(.periodic(from:.now,by:0.5)) { _ in clockTransport }
        } else {clockTransport}
    }
    private var clockTransport:some View {
        let presentation=LocalPlayPresentation(recorder:recorder,clock:clock)
        let waiting=presentation.automaticHold,holding=presentation.captureHold,correction=presentation.correction
        let reviewing = recorder.playFlow == .clockReview
        let pausing = [.playing,.removingCapturedStones].contains(recorder.playFlow)
        let title=presentation.transportTitle
        return VStack(spacing:4) {
            HStack {
            Spacer(minLength:0)
            Button {
                if let correction {onReview(correction.id)}
                else if waiting || holding || pausing {
                    recorder.pause()
                } else if clock.requiresReview {
                    review(resume:true)
                } else {
                    if recorder.resume() == .clockReview {review(resume:true)}
                }
            } label: {
                HStack(spacing:14) {
                    Image(systemName:correction != nil ? "checkmark.circle.fill":waiting || holding ? "hourglass.circle.fill":pausing ? "pause.circle.fill":"play.circle.fill")
                        .font(.system(size:large ? 56:compact ? 28:44,weight:.semibold))
                    VStack(alignment:.leading,spacing:2) {
                        Text(title).font(.system(size:large ? 28:compact ? 20:24,weight:.semibold))
                        Text(holding ? "Pause automatic checking":waiting || correction != nil || reviewing ? "Clocks stay stopped":"Clock & recording").font(.callout)
                    }
                    if reviewing {Image(systemName:"exclamationmark.triangle.fill").font(.title2)}
                }.padding(.horizontal,compact ? 12:20).padding(.vertical,compact ? 4:8)
                    .frame(minWidth:compact ? 210:250,minHeight:compact ? 44:64)
                    .contentShape(Rectangle())
            }.buttonStyle(.borderedProminent).tint(reviewing ? .red:waiting || holding || correction != nil ? .orange:.accentColor)
                .actionAttention(reviewing || correction != nil ? .required:.none)
                .disabled([.idle,.finished,.storageBlocked].contains(recorder.playFlow) || !recorder.takeBackResumeReady())
                .accessibilityLabel(correction?.title ?? (holding ? "\(title). Pause automatic checking":waiting ? "Pause board checking and keep clocks stopped":reviewing ? "Review clocks and resume" : pausing ? "Pause clock and recording":recorder.awaitingFirstStart ? "Start game and clocks":"Resume clock and recording"))
                .help(correction?.guidance ?? (holding ? "Both clocks are stopped for this capture. Removal is checked automatically. Click to pause checking and prevent automatic resumption.":waiting ? "Clocks are stopped while the board is checked. Pause checking prevents automatic resumption when the view recovers.":reviewing ? "Check both times before resuming." : "Pauses or resumes both the clock and recording. Recognized moves switch players automatically."))
            Spacer(minLength:0)
            }
            if presentation.showsIndependentPause {
                Button(clock.running ? "Pause clocks & recording":"Pause board checking",systemImage:"pause.fill") {recorder.pause()}
                    .help("Stop checking now and keep the clocks stopped. Clock review is still required before resuming.")
            }
        }.padding(.vertical,4)
    }
    private func side(black:Bool)->some View {
        let state=black ? clock.engine.black:clock.engine.white
        let active = !recorder.needsTurnConfirmation && clock.engine.blackToPlay==black
        let urgent=active && state.remaining<=10
        let player=black ? recorder.game.info.playerBlack:recorder.game.info.playerWhite
        return VStack(alignment:.leading,spacing:compact ? 4:12) {
            HStack {
                Circle().fill(black ? Color.black:Color.white).overlay(Circle().stroke(.gray,lineWidth:1)).frame(width:22,height:22)
                Text((black ? "Black":"White")+(player.map{ $0.isEmpty ? "":" · "+$0 } ?? "")).font(.system(size:large ? 28:compact ? 17:22,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                Spacer()
                Text(recorder.needsTurnConfirmation ? (LocalPlayPresentation(recorder:recorder,clock:clock).correction != nil ? "REVIEW PENDING":"CONFIRM TURN"):active ? (recorder.awaitingFirstStart ? "READY":clock.running ? "TO PLAY":"PAUSED"):"Waiting").font(.headline)
            }
            Text(LocalClockEngine.display(state.remaining))
                .font(.system(size:large ? 180:compact ? 68:160,weight:.bold,design:.rounded)).monospacedDigit()
                .minimumScaleFactor(0.5).lineLimit(1)
                .foregroundStyle(urgent ? Color.red:Color.primary)
                .accessibilityLabel("\(black ? "Black":"White") time \(LocalClockEngine.display(state.remaining))")
            Text(compact ? detail(state).replacingOccurrences(of:"\n",with:" · "):detail(state))
                .font(.system(size:large ? 32:compact ? 14:28,weight:.medium))
                .lineLimit(compact ? 1:2,reservesSpace:true).minimumScaleFactor(0.7)
            if clock.engine.settings.kind == .byoyomi {
                ByoyomiPeriodBars(settings:clock.engine.settings,side:state,active:active,large:large)
                    .accessibilityLabel("\(black ? "Black":"White") byoyomi periods")
            }
        }.padding(large ? 24:compact ? 10:20).frame(maxWidth:.infinity,alignment:.leading)
            .background(active ? (urgent ? Color.red:Color.accentColor).opacity(0.15):Color.secondary.opacity(0.06),in:RoundedRectangle(cornerRadius:12))
            .overlay(RoundedRectangle(cornerRadius:12).stroke(active ? (urgent ? Color.red:Color.accentColor):Color.clear,lineWidth:urgent ? 4:3))
    }
    private func sideSummary(black:Bool)->some View {
        let count=recorder.recordedMoveCount(for:black ? .black:.white)
        let countLabel=recorder.moveCountsNeedReview
            ? "\(count) recorded \(count==1 ? "move":"moves") · review pending"
            : "\(count) \(count==1 ? "move":"moves") played"
        return VStack(spacing:compact ? 3:8) {
            let ambiguities=recorder.placementAmbiguities.filter{$0.color==(black ? .black:.white)}.count
            Button("Ambiguities: \(ambiguities)") {ambiguityColor=black ? .black:.white}
                .buttonStyle(.plain).font(.system(size:large ? 24:compact ? 13:20,weight:.medium)).monospacedDigit()
                .foregroundStyle(ambiguities==0 ? Color.secondary:Color.orange).disabled(ambiguities==0)
                .accessibilityLabel("\(black ? "Black":"White") ambiguities: \(ambiguities)")
                .help("Review this player’s unresolved stone placements, including earlier positions.")
            Text(countLabel).font(.system(size:large ? 24:compact ? 13:20,weight:.medium)).monospacedDigit()
                .foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.65)
                .frame(maxWidth:.infinity)
                .accessibilityLabel("\(black ? "Black":"White"): \(countLabel)")
                .help("Includes passes and excludes handicap setup stones. Captures do not reduce the count. Unresolved sequences are included after review.")
        }.frame(maxWidth:.infinity)
    }
    private func detail(_ side:LocalClockEngine.Side)->String {
        let settings=clock.engine.settings
        switch settings.kind {
        case .byoyomi:
            if side.overtime && side.remaining<=0 {return "Byoyomi · no periods left\nTime expired"}
            if side.overtime && side.periods==1 {return "Byoyomi · Final period\n\(settings.periodSeconds)s per move"}
            return side.overtime ? "Byoyomi · \(side.periods) \(side.periods==1 ? "period":"periods") left\nIncludes this \(settings.periodSeconds)s period" : "Main time\nThen \(side.periods) × \(settings.periodSeconds)s byoyomi"
        case .canadian:return side.overtime ? "Overtime\n\(side.stones) moves left in this block":"Main time\nThen \(settings.stonesPerPeriod) moves in \(settings.periodSeconds)s"
        case .fischer:return "+\(settings.incrementSeconds)s after each move\nMaximum \(LocalClockEngine.display(Double(settings.maximumSeconds)))"
        case .simple:return "Per move\nNew \(settings.periodSeconds)s allowance each turn"
        case .absolute:return "Main time\nNo overtime"
        case .none:return "Untimed"
        }
    }
}

struct LocalClockCorrection:View {
    @ObservedObject var clock:LocalGameClock
    @ObservedObject var recorder:GameRecorder
    var resumeAfterReview=false
    @Environment(\.dismiss) private var dismiss
    @State private var black=LocalClockEngine.Side(remaining:1,overtime:false,periods:1,stones:1)
    @State private var white=LocalClockEngine.Side(remaining:1,overtime:false,periods:1,stones:1)
    @State private var selectedTurn:Stone = .black
    private var valid:Bool {clock.canCorrect(black:black,white:white)}
    var body:some View {
        VStack(alignment:.leading,spacing:16) {
            Text(resumeAfterReview ? "Review clocks before resuming":"Adjust clocks").font(.title2.bold())
            Text("Check both times and overtime allowances. Keep them unchanged if both players agree, or edit them below. The next player follows the live board.")
            if resumeAfterReview {
                Text(recorder.isCheckingTakeBack
                     ? "Resume requires a current camera match. If the board changed, match the target and press Resume."
                     : "After confirmation, the camera checks the board. Clocks stay stopped until verification succeeds; no second Resume is needed.")
                    .font(.callout)
            } else {Text("Clocks stay paused after saving.").font(.callout)}
            if !recorder.hasDeferredMoves,recorder.pendingMoveCount>0 {
                Text("These times include the \(recorder.pendingMoveCount) pending moves already on the board. Their placements can be reviewed separately.").font(.callout)
            }
            if recorder.hasDeferredMoves {
                Picker("Next player",selection:$selectedTurn) {
                    Text("Black").tag(Stone.black);Text("White").tag(Stone.white)
                }
            }
            fields("Black",side:$black);fields("White",side:$white)
            HStack {
                Button("Cancel") {dismiss()}.keyboardShortcut(.cancelAction)
                Spacer()
                Button(resumeAfterReview ? "Confirm times & resume":"Save clock correction") {
                    guard recorder.confirmClockReview(black:black,white:white,resume:resumeAfterReview,turn:recorder.hasDeferredMoves ? selectedTurn:nil) else {return}
                    dismiss()
                }.disabled(!valid).keyboardShortcut(.defaultAction)
            }
            if !valid {Text("Enter positive time for both players and valid overtime allowances before continuing.").foregroundStyle(.red)}
            if let error=recorder.saveError ?? recorder.pendingSaveError ?? recorder.reviewSaveError ?? clock.saveError {
                Text(error).foregroundStyle(.red)
                Button("Retry saving") {recorder.retryRecordingSave()}
            }
        }.padding(24).frame(width:520)
            .onAppear {black=clock.engine.black;white=clock.engine.white;selectedTurn=recorder.liveNextPlayer ?? (clock.engine.blackToPlay ? .black:.white)}
    }
    private func fields(_ label:String,side:Binding<LocalClockEngine.Side>)->some View {
        GroupBox(label) {
            VStack(alignment:.leading) {
                HStack {Text("Seconds remaining");TextField("Seconds",value:side.remaining,format:.number)}
                if [.byoyomi,.canadian].contains(clock.engine.settings.kind) {Toggle("In overtime",isOn:side.overtime)}
                if clock.engine.settings.kind == .byoyomi {Stepper(side.wrappedValue.periods==1 ? "Final period":"\(side.wrappedValue.periods) periods left (including current)",value:side.periods,in:1...clock.engine.settings.periods)}
                if clock.engine.settings.kind == .canadian {Stepper("\(side.wrappedValue.stones) moves left",value:side.stones,in:1...clock.engine.settings.stonesPerPeriod)}
            }.padding(6)
        }
    }
}

/// Retain the initiating cause separately from the changing recovery status.
struct ClockPauseFeedback:View {
    let pause:LocalGameClock.AutomaticPause
    let paused:Bool
    let pendingMoves:Int
    let requiresReview:Bool
    let awaitingTurn:Bool
    var correctionGuidance:String?=nil
    var boardStatus:String?=nil
    var nextStep:String {
        if let correctionGuidance {return correctionGuidance}
        if requiresReview {return "Choose Review & resume to check both times before continuing."}
        if awaitingTurn {return "Choose Black or White above to confirm whose turn it is."}
        if pendingMoves>0 {
            let moves=pendingMoves==1 ? "the unconfirmed move":"the \(pendingMoves) unconfirmed moves"
            return paused ? "Press Resume to recheck \(moves). Keep the stones in place."
                : "Resume requested. Waiting to confirm \(moves); the clocks resume after verification. Check Live position below for highlighted intersections and instructions."
        }
        return paused ? "Press Resume when the whole board is visible and the camera is steady. The clocks start after verification."
            : "Checking the board. The clocks resume after verification. Choose Pause checking if you are not ready."
    }
    var body:some View {
        VStack(alignment:.leading,spacing:6) {
            Label("Clocks stopped automatically",systemImage:"pause.circle.fill").font(.headline).foregroundStyle(.orange)
            if correctionGuidance == nil {DisclosureGroup("Earlier pause details") {Text(pause.reason).font(.callout)}}
            Text(nextStep).font(.callout).fontWeight(.medium)
            if correctionGuidance==nil,!requiresReview,!awaitingTurn,let boardStatus,!boardStatus.isEmpty {
                Text(boardStatus).font(.callout)
            }
        }
        .frame(maxWidth:.infinity,alignment:.leading).padding(12)
        .background(Color.orange.opacity(0.12),in:RoundedRectangle(cornerRadius:8))
        .accessibilityElement(children:.combine)
    }
}
