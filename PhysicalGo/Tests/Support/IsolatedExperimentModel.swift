import Foundation

/// UI/recording regression fixtures must not restore the user's AI game, publish
/// to their bridge, or write their settings/reference/evidence directories.
/// This helper keeps the real model and algorithms, with private external state.
@MainActor enum IsolatedExperimentModel {
    private static var ownedRoots=[URL]()
    private static var ownedDefaults=[(UserDefaults,String)]()
    private final class SilentRecovery:RecoverySpeechOutput {
        var hasStartedSpeech=false
        var onSpeechFinished:(()->Void)?
        var onSpeechEvent:SpeechEventHandler?
        func say(_ text:String,settings:LocalClockSounds,announcement:Bool) {}
        func stop(reason:String) {hasStartedSpeech=false}
    }
    private static func privatePath(_ url:URL?) {
        guard let url else {return}
        let path=url.standardizedFileURL.resolvingSymlinksInPath().path
        let real=FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0]
            .appendingPathComponent("Physical Go").standardizedFileURL.resolvingSymlinksInPath().path
        precondition(path != real && !path.hasPrefix(real+"/"),"Test attempted to use the installed Physical Go state")
    }
    static func make(discoverCameras:Bool=false,automaticGridDetection:Bool=true,
                     restoreViewSettings:Bool=true,referenceArchive:ReferenceArchive?=nil,
                     recordingStorage:URL?=nil,settings suppliedSettings:UserDefaults?=nil,
                     diagnosticRoot:URL?=nil,moveEvidenceRoot:URL?=nil,
                     recoveryAudio:(any RecoverySpeechOutput)?=nil,ai suppliedAI:PhysicalAI?=nil,
                     cameraAnalysis:CameraAnalysisPipeline?=nil,
                     incidentRecording:IncidentCameraRecording?=nil)->ExperimentModel {
        precondition(!discoverCameras,"Offline regression cannot discover camera devices")
        [referenceArchive?.url,recordingStorage,diagnosticRoot,moveEvidenceRoot,suppliedAI?.savedURL,suppliedAI?.laser.directory].forEach(privatePath)
        let root=FileManager.default.temporaryDirectory.appendingPathComponent("isolated-model-"+UUID().uuidString)
        try! FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        ownedRoots.append(root)
        let settings:UserDefaults
        if let suppliedSettings {
            precondition(suppliedSettings !== UserDefaults.standard,"Use a private defaults suite in regression tests")
            settings=suppliedSettings
        } else {
            let name="PhysicalGo.IsolatedModel."+UUID().uuidString
            settings=UserDefaults(suiteName:name)!
            ownedDefaults.append((settings,name))
        }
        let laser=PhysicalLaserGuidance(directory:root.appendingPathComponent("LaserBridge"),automatic:false)
        let ai=suppliedAI ?? PhysicalAI(directory:root.appendingPathComponent("AI Games"),generate:{_,_ in
            throw NSError(domain:"IsolatedExperimentModel",code:1,
                          userInfo:[NSLocalizedDescriptionKey:"This UI fixture must not start an AI engine"])
        },laser:laser)
        let online=PhysicalOnlineBoard(directory:root.appendingPathComponent("Online Bridge"),announceOpponent:{},announceCorrection:{})
        let model=ExperimentModel(discoverCameras:false,automaticGridDetection:automaticGridDetection,
            restoreViewSettings:restoreViewSettings,referenceArchive:referenceArchive,recordingStorage:recordingStorage,
            settings:settings,diagnosticRoot:diagnosticRoot ?? root.appendingPathComponent("Diagnostics"),
            moveEvidenceRoot:moveEvidenceRoot ?? root.appendingPathComponent("Move Evidence"),
            recoveryAudio:recoveryAudio ?? SilentRecovery(),stoneSetLibraryURL:root.appendingPathComponent("stone-sets.json"),
            ai:ai,onlineBoard:online,woodenBoardPerimeterURL:nil,
            stoneCalibrationArchiveRoot:root.appendingPathComponent("Stone Calibration"),
            occupiedReferenceRoot:root.appendingPathComponent("Occupied References"),cameraAnalysis:cameraAnalysis,
            incidentRecording:incidentRecording)
        return model
    }
    static func cleanup() {
        for (defaults,name) in ownedDefaults {defaults.removePersistentDomain(forName:name)}
        ownedDefaults=[]
        for root in ownedRoots {try? FileManager.default.removeItem(at:root)}
        ownedRoots=[]
    }
}
