import AppKit
import SwiftUI

@main @MainActor struct PhysicalGoApp: App {
    @NSApplicationDelegateAdaptor(DiagnosticAppDelegate.self) private var delegate
    @StateObject private var model: ExperimentModel
    @StateObject private var captureArchive: CaptureArchiveMonitor
    @State private var showsStorageStatus=false
    private let startsCamera:Bool
    init() {
        let arguments = ProcessInfo.processInfo.arguments
        let model = ExperimentModel(incidentRecordingRunID:IncidentCameraRecording.launchRunID(arguments:arguments))
        let captureArchive=CaptureArchiveMonitor(captures:CaptureFolders.root)
        _captureArchive=StateObject(wrappedValue:captureArchive)
        model.diagnostics.onClosed={captureArchive.recordClosed(.capture,folder:$0)}
        model.incidentRecording?.onClosed={captureArchive.recordClosed(.incident,folder:$0)}
        startsCamera = !arguments.contains("--open-sample") && !arguments.contains("--no-camera")
        if let index = arguments.firstIndex(of:"--open-sample"), index+1 < arguments.count {
            do { try model.openSample(from:URL(fileURLWithPath:arguments[index+1])) }
            catch { model.message = "Could not open sample: \(error.localizedDescription)" }
        }
        if let index=arguments.firstIndex(of:"--review-recording"),index+1<arguments.count {
            do {
                try model.recorder.restoreSavedGame(from:URL(fileURLWithPath:arguments[index+1]))
                if model.size != model.recorder.game.boardSize { model.size=model.recorder.game.boardSize;model.boardSizeChanged() }
            } catch { model.message="Could not restore recording: \(error.localizedDescription)" }
        } else if startsCamera {
            model.restoreLastLocalGame()
        }
        _model = StateObject(wrappedValue:model)
    }
    var body: some Scene {
        WindowGroup("Physical Go") {
            VStack(spacing:0) {
                CaptureArchiveWarning(monitor:captureArchive,showsStatus:$showsStorageStatus)
                ExperimentView(model: model)
            }
                .frame(minWidth: 1060, minHeight: 740)
                .toolbar {
                    ToolbarItem {
                        Button("Recording storage",systemImage:"externaldrive") {
                            showsStorageStatus.toggle()
                        }
                        .popover(isPresented:$showsStorageStatus) {
                            CaptureArchiveDetails(monitor:captureArchive)
                        }
                    }
                }
                .task {
                    captureArchive.refresh()
                    model.scoring.startMonitoring(recorder:model.recorder,isLocal:{[weak model] in model?.playMode == .local})
                    delegate.recorder=model.recorder;delegate.scoring=model.scoring;delegate.diagnostics=model.diagnostics
                    delegate.onlineBoard=model.onlineBoard;delegate.moveEvidence=model.moveEvidenceCapture
                    delegate.incidentRecording=model.incidentRecording
                    delegate.beginIncidentExit={ [weak model] in model?.ai.shutdown() }
                    model.incidentRecording?.start()
                    if startsCamera {model.startCameraOnLaunch()}
                }
                .onReceive(NotificationCenter.default.publisher(for:NSApplication.didBecomeActiveNotification)) {_ in
                    captureArchive.refresh()
                }
                .onReceive(NSWorkspace.shared.notificationCenter.publisher(for:NSWorkspace.didMountNotification)) {_ in
                    captureArchive.refresh()
                }
                .onReceive(NSWorkspace.shared.notificationCenter.publisher(for:NSWorkspace.didUnmountNotification)) {_ in
                    captureArchive.refresh()
                }
                .onDisappear { model.scoring.shutdown();model.stop() }
        }.defaultSize(width: 1280, height: 880)
        .commands { CommandGroup(replacing: .newItem) {} }
    }
}
