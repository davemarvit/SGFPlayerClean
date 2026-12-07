import SwiftUI
import AppKit

struct DiagnosticControls:View {
    @ObservedObject var model:ExperimentModel
    @ObservedObject var diagnostics:DiagnosticRecorder
    @State private var confirmClear=false
    @State private var clearing=false
    @State private var clearMessage:String?
    @State private var folderError:String?
    var body:some View {
        VStack(alignment:.leading,spacing:16) {
            Text("Advanced settings").font(.title2.bold())
            Toggle("Diagnostics mode",isOn:$model.diagnosticSettings.enabled).toggleStyle(.switch)
            Text("Diagnostics mode is for troubleshooting and development and is off by default. It enables optional camera clips and keeps detailed game logs. With it off, a finished game's observation log is deleted after successful SGF export; unfinished games keep their recovery evidence. Game moves and clock state stay. Turning the mode off stops image collection; closing these settings leaves it unchanged.")
                .font(.callout).foregroundStyle(.secondary)
            GroupBox("Automatic camera clips") {
                VStack(alignment:.leading,spacing:10) {
                    Toggle("Save a clip when a byoyomi period is lost",isOn:$model.diagnosticSettings.byoyomiLosses)
                    Text("Includes the final period expiring. Clips keep clock states, hand-clear estimates and any automatic restoration of the period. Works with speech off.")
                        .font(.caption).foregroundStyle(.secondary)
                    Toggle("Save uncertain or delayed moves",isOn:$model.diagnosticSettings.unusualMoves)
                    Text("Saves recognition problems, not unusual Go strategy. Local clips cover moves uncertain for 2 seconds, delays of at least 5 seconds, unrecorded-stones warnings, and move-order reviews or recovery. Online clips also include low-confidence or off-center detections.")
                        .font(.caption).foregroundStyle(.secondary)
                    Picker("Before the event",selection:$model.diagnosticSettings.beforeSeconds) {
                        ForEach([2,4,6],id:\.self) {Text("\($0) seconds").tag($0)}
                    }
                    Picker("After the event",selection:$model.diagnosticSettings.afterSeconds) {
                        ForEach([3,5,8],id:\.self) {Text("\($0) seconds").tag($0)}
                    }
                    Picker("Clip frame rate",selection:$model.diagnosticSettings.framesPerSecond) {
                        ForEach([2,5,10],id:\.self) {Text("Up to \($0) fps").tag($0)}
                    }
                    Text("Collection is inactive when Diagnostics mode is off. Full-resolution images. Actual coverage depends on camera delivery and the 256 MB buffer; higher rates use more memory and disk. This setting does not change recognition or clock timing.")
                        .font(.caption).foregroundStyle(.secondary)
                    MoveEvidenceControls(capture:model.moveEvidenceCapture,textScale:model.interfaceScale)
                }.padding(6)
            }
            GroupBox("Continuous diagnostics") {
                VStack(alignment:.leading,spacing:10) {
                    Toggle("Record continuous camera images",isOn:Binding(get:{diagnostics.isCapturing},set:{enabled in
                        if enabled {model.startDiagnostics()} else {diagnostics.stop()}
                    })).toggleStyle(.switch).disabled(!model.diagnosticSettings.enabled || (!diagnostics.isCapturing && !diagnostics.canStart))
                    Toggle("Start continuous recording with next game",isOn:Binding(
                        get:{diagnostics.startWithNextGame},set:{model.armDiagnosticsForNextGame($0)}))
                        .toggleStyle(.switch)
                        .disabled(!model.diagnosticSettings.enabled || !diagnostics.canStart || model.playMode != .local)
                    Picker("Maximum continuous recording",selection:$diagnostics.limitGB) {
                        ForEach(DiagnosticRecordingLimits.recordingGB,id:\.self) {Text("\($0) GB").tag($0)}
                    }.disabled(!diagnostics.canStart)
                    Text("Start recording now, or arm it for the next game's Start button. Saving game setup does not start an armed recording. Once started, recording continues while play is paused. Arming resets when the app closes.").font(.caption).foregroundStyle(.secondary)
                    Text(diagnostics.startWithNextGame ? "Recording is ready. No continuous images are saved until you press Start for the new game." : diagnostics.status)
                        .foregroundStyle(diagnostics.state == .failed ? Color.red:Color.secondary)
                    KeepDiagnosticCapture(folder:diagnostics.folder)
                    Button("Show continuous recordings") {
                        let folder=diagnostics.folder ?? CaptureFolders.root
                        do {
                            try CaptureFolders.prepareDirectory(folder)
                            folderError=NSWorkspace.shared.open(folder) ? nil : "Could not open the recording folder."
                        } catch {folderError="Could not open the recording folder: \(error.localizedDescription)"}
                    }
                    if let folderError {Text(folderError).foregroundStyle(.red)}
                }.padding(6)
            }
            Picker("Shared camera archive allowance",selection:$diagnostics.archiveLimitGB) {
                ForEach(DiagnosticRecordingLimits.archiveGB,id:\.self) {Text("\($0) GB").tag($0)}
            }.disabled(!diagnostics.canStart || !model.moveEvidenceCapture.recorder.canStart)
            if let requested=diagnostics.requestedRecordingBytes,let granted=diagnostics.grantedRecordingBytes {
                Text("Recording budget: selected maximum \(DiagnosticRecordingLimits.format(requested)); granted allowance \(DiagnosticRecordingLimits.format(granted)).").font(.caption)
            }
            if let capacity=diagnostics.storageCapacity {
                Text("Storage checked \(Date(timeIntervalSince1970:capacity.checkedAt).formatted(date:.omitted,time:.standard)): immediate free \(capacity.immediateBytes.map(DiagnosticRecordingLimits.format) ?? "unknown"); OS important-use estimate \(capacity.importantBytes.map(DiagnosticRecordingLimits.format) ?? "unavailable").").font(.caption).textSelection(.enabled)
            }
            if let error=diagnostics.storageCheckError {Text("Storage check unavailable: \(error)").font(.caption)}
            Button("Refresh storage available") {diagnostics.refreshStorageCapacity()}
            Text("Selected maxima are software allowances, not disk reservations. Active or kept archives can reduce a new recording’s grant. Recording keeps a 2 GB reserve of immediate free disk space; the OS estimate can include reclaimable space and does not guarantee a write will succeed. Changes apply to future recordings.").font(.caption).foregroundStyle(.secondary)
            Text("Camera archives share the selected allowance. Oldest inactive clips rotate automatically. Keep a recording to exclude it from rotation. If image writing falls behind, recording resumes after a logged gap; play and clocks are unaffected.")
                .font(.caption).foregroundStyle(.secondary)
            Button(clearing ? "Clearing diagnostic data…":"Clear diagnostic data…",role:.destructive) {confirmClear=true}
                .disabled(clearing)
                .alert("Clear diagnostic data?",isPresented:$confirmClear) {
                    Button("Cancel",role:.cancel) {}
                    Button("Delete camera archives",role:.destructive) {clearArchives()}
                } message: {
                    Text("Permanently delete completed automatic clips and continuous camera recordings, including their diagnostic logs. Recordings marked Keep and active recordings stay. Saved games, game and clock history, calibration and photo samples stay. Diagnostics settings are unchanged; enabled collection can save new clips. This cannot be undone.")
                }
            if let clearMessage {Text(clearMessage).font(.callout).textSelection(.enabled)}
            Toggle("Show diagnostic data and detection tools in the main window",isOn:$model.showDiagnostics)
        }.frame(maxWidth:.infinity,alignment:.leading).onAppear {diagnostics.refreshStorageCapacity()}
    }
    private func clearArchives() {
        clearing=true;clearMessage=nil
        let roots=DiagnosticArchiveStorage.shared.roots
        Task { @MainActor in
            do {
                let result=try await Task.detached(priority:.utility) {try DiagnosticArchiveStorage.clearInactive(roots:roots)}.value
                clearMessage=result.message
            } catch {clearMessage="Could not clear diagnostic data: \(error.localizedDescription)"}
            clearing=false
        }
    }
}

struct DiagnosticIndicator:View {
    @ObservedObject var diagnostics:DiagnosticRecorder
    var body:some View {
        if diagnostics.isCapturing {
            Label("Saving diagnostics · \(diagnostics.savedFrames) images",systemImage:"circle.inset.filled")
                .foregroundStyle(.orange).accessibilityLabel("Diagnostic image recording active")
        } else if diagnostics.startWithNextGame {
            Label("Recording ready · starts with game",systemImage:"camera")
        } else if diagnostics.state == .failed {
            Label(diagnostics.status,systemImage:"exclamationmark.triangle.fill").foregroundStyle(.red).fixedSize(horizontal:false,vertical:true)
        } else if diagnostics.state == .finishing {
            Text("Finishing diagnostics…").foregroundStyle(.secondary)
        }
    }
}

@MainActor final class DiagnosticAppDelegate:NSObject,NSApplicationDelegate {
    weak var recorder:GameRecorder?
    weak var scoring:PhysicalScoring?
    weak var diagnostics:DiagnosticRecorder?
    weak var onlineBoard:PhysicalOnlineBoard?
    weak var moveEvidence:MoveEvidenceCapture?
    weak var incidentRecording:IncidentCameraRecording?
    var beginIncidentExit:(()->Void)?
    func applicationShouldTerminate(_ sender:NSApplication)->NSApplication.TerminateReply {
        guard recorder?.flushForExit() != false else {return .terminateCancel}
        if incidentRecording != nil {beginIncidentExit?()}
        scoring?.shutdown()
        diagnostics?.closeForExit()
        onlineBoard?.flushTiming()
        moveEvidence?.closeForExit()
        if let incidentRecording {
            DispatchQueue.main.async {
                incidentRecording.finishForExit {sender.reply(toApplicationShouldTerminate:true)}
            }
            return .terminateLater
        }
        return .terminateNow
    }
}

private struct MoveEvidenceControls:View {
    @ObservedObject var capture:MoveEvidenceCapture
    let textScale:Double
    var body:some View {
        VStack(alignment:.leading,spacing:5) {
            Text(capture.recorder.state == .failed ? capture.recorder.status:capture.status)
                .foregroundStyle(capture.recorder.state == .failed ? Color.red:Color.secondary)
            KeepDiagnosticCapture(folder:capture.recorder.folder)
            Button("Show saved clips") {
                do {
                    try FileManager.default.createDirectory(at:capture.root,withIntermediateDirectories:true)
                    NSWorkspace.shared.open(capture.root)
                } catch {NSLog("Could not open move captures: %@",error.localizedDescription)}
            }
        }.font(.system(size:12*textScale))
    }
}


/// Visible even when the diagnostic controls are collapsed.
struct MoveCaptureIndicator:View {
    @ObservedObject var capture:MoveEvidenceCapture
    var body:some View {
        if capture.storageBlocked {
            Label(capture.status,systemImage:"exclamationmark.triangle.fill").foregroundStyle(.orange)
        } else if capture.enabled && capture.recorder.state != .failed {
            Label("Automatic diagnostic clips enabled",systemImage:"camera.badge.ellipsis")
                .font(.caption).foregroundStyle(.secondary)
        }
        if capture.recorder.state == .failed {
            Label(capture.recorder.status,systemImage:"exclamationmark.triangle.fill").foregroundStyle(.red)
        }
    }
}


private struct KeepDiagnosticCapture:View {
    let folder:URL?
    @State private var kept=false
    @State private var error:String?
    var body:some View {
        Group {
            if let folder {
                Toggle("Keep this recording — exclude from rotation",isOn:Binding(get:{kept},set:{value in
                    do {
                        try DiagnosticArchiveStorage.setKept(value,folder:folder)
                        kept=value;error=nil
                    } catch {self.error="Could not change recording retention: \(error.localizedDescription)"}
                })).disabled(!FileManager.default.fileExists(atPath:folder.path))
                if let error {Text(error).foregroundStyle(.red)}
            }
        }.onAppear {refresh()}.onChange(of:folder) {_,_ in refresh()}
    }
    private func refresh() {
        do {kept=try folder.map {try DiagnosticArchiveStorage.isKept($0)} ?? false;error=nil}
        catch {kept=false;self.error="Could not check recording retention: \(error.localizedDescription)"}
    }
}
