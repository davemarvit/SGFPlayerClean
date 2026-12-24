"""One dependency closure for app builds, regression suites and replay tools."""
from pathlib import Path

DEPENDENCIES = {
    'Sources/CameraRecognitionShadow.swift': ('Sources/RecognitionShadowLog.swift','Sources/CameraBoardAudit.swift',
        'Sources/CameraTileDifference.swift','Sources/CameraAnalysisPipeline.swift','Sources/AutoGridDetector.swift',
        'Sources/EstablishedStoneTracker.swift','Sources/BoardRectifier.swift','Sources/StoneAspectEstimator.swift',
        'Sources/LatestCameraDelivery.swift'),
    'Sources/CameraAuditPair.swift': ('Sources/CameraRecognitionDemand.swift','Sources/CameraAuditSchedule.swift',
        'Sources/CameraAnalysisPipeline.swift','Sources/AutoGridDetector.swift','Sources/EstablishedStoneTracker.swift',
        'Sources/BoardRectifier.swift','Sources/StoneAspectEstimator.swift','Sources/LatestCameraDelivery.swift'),
    'Sources/CameraAuditSchedule.swift': ('Sources/CameraAuditWorker.swift', 'Sources/CameraTileDifference.swift', 'Sources/CameraBoardAudit.swift'),
    'Sources/PhysicalGuidanceCoordinator.swift': ('Sources/VerifiedDotMonitor.swift','Sources/CameraFrameTimestamp.swift'),
    'Sources/PhysicalGuidanceContract.swift': ('Sources/CameraFrameTimestamp.swift',),
    'Sources/PhysicalGuidanceRecovery.swift': ('Sources/CameraFrameTimestamp.swift',),
    'Sources/AutoGridDetector.swift': ('Sources/PrintedGridPrecision.swift', 'Sources/PrintedGridJunctions.swift'),
    'Sources/HandMotionTiming.swift': ('Sources/HandBoardBoundary.swift',),
    'Sources/WoodenBoardPerimeter.swift': ('Sources/HandBoardBoundary.swift','Sources/BoardVision.swift'),
    'Sources/PhysicalLaserFrameBroker.swift': ('Sources/QualificationLossCapture.swift',),
    'Sources/PhysicalLaserGuidance.swift': ('Sources/PhysicalGuidanceCoordinator.swift','Sources/PhysicalGuidanceContract.swift','Sources/PhysicalGuidanceRecovery.swift','Sources/PhysicalMotorAdmission.swift','Sources/PhysicalLatencyTrace.swift','Sources/LaserLiveExchange.swift','Sources/PausedImageDemand.swift','Sources/LatestCameraDelivery.swift'),
    'Sources/AIRecognitionTrace.swift': ('Sources/HandOutlineTracker.swift','Sources/BoardVision.swift','Sources/PlacementAmbiguityDiagnostic.swift'),
    'Sources/PhysicalBoardTransitionEvidence.swift': ('Sources/KnownPendingWhiteEvidence.swift','Sources/ShiftedStoneEvidence.swift','Sources/OrdinaryMoveHistory.swift'),
    'Sources/KnownPendingWhiteEvidence.swift': ('Sources/BoardVision.swift','Sources/HistoryAppearancePatch.swift'),
    'Sources/PhysicalAI.swift': ('Sources/AIResumeCheckpoint.swift','Sources/EdgeBlackPlacementEvidence.swift','Sources/AppearanceAnchorRecovery.swift','Sources/HistoryAppearancePatch.swift','Sources/KnownPendingWhiteEvidence.swift','Sources/PhysicalAICheckingProgress.swift','Sources/AIRecognitionTrace.swift','Sources/PhysicalCaptureGuidance.swift','Sources/PhysicalLatencyTrace.swift','Sources/PhysicalIllegalMoveWarning.swift','Sources/PhysicalAIPracticePosition.swift','Sources/PhysicalAITakeBack.swift'),
    'Sources/PhysicalAITakeBack.swift': ('Sources/BoardRestorationPlan.swift',),
    'Sources/ExperimentModel.swift': ('Sources/PhysicalAIMoveClick.swift','Sources/WoodenBoardPerimeter.swift'),
    'Sources/PhysicalAIMoveClick.swift': ('Sources/StonePlacementAudio.swift','Sources/PhysicalLatencyTrace.swift'),
    'Sources/AutomaticCapture.swift': ('Sources/PlacementAlternatives.swift','Sources/CandidateMoveHistory.swift','Sources/StoneTurnAppearance.swift'),
    'Sources/HandOutlineTracker.swift': ('Sources/HandOutlineTiming.swift','Sources/HandMotionTiming.swift'),
    'Sources/HandOutlineSampling.swift': ('Sources/HandOutlineTracker.swift','Sources/BoardVision.swift','Sources/StationaryPixels.swift','Sources/StationaryRim.swift'),
    'Sources/StationaryPixels.swift': ('Sources/StationaryBoardEdges.swift',),
    'Sources/StationaryScene.swift': ('Sources/DiagnosticArchiveStorage.swift','Sources/PhysicalLaserFrameBroker.swift','Sources/PhysicalLatencyTrace.swift','Sources/StationaryPixels.swift','Sources/StationaryRim.swift','Sources/CameraTileDifference.swift','Sources/HandOutlineTracker.swift'),
    'Sources/DiagnosticRecorder.swift': ('Sources/DiagnosticArchiveStorage.swift','Sources/DiagnosticManifest.swift'),
    'Sources/CameraCapture.swift': ('Sources/BoardHandDetector.swift','Sources/CameraFrameImage.swift','Sources/LatestCameraDelivery.swift','Sources/CameraFrameTimestamp.swift','Sources/CameraProcessingCadence.swift','Sources/CameraFeedHealth.swift','Sources/PhysicalLatencyTrace.swift'),
    'Sources/CameraProcessingCadence.swift': ('Sources/LocalClockEngine.swift',),
    'Sources/BoardHandDetector.swift': ('Sources/HandMotionTiming.swift','Sources/PhysicalLatencyTrace.swift'),
    'Sources/LocalClockEngine.swift': ('Sources/HandMotionTiming.swift',),
    'Sources/RecordingRecoveryGuidance.swift': ('Sources/BoardCoordinates.swift', 'Sources/BoardOrientation.swift'),
    'Sources/CameraAnalysisPipeline.swift': ('Sources/CameraFrameTimestamp.swift','Sources/StationaryScene.swift','Sources/BoardHandDetector.swift','Sources/HandOutlineSampling.swift','Sources/BoardAlignmentGate.swift','Sources/KnownEmptyLighting.swift','Sources/WoodenBoardPerimeter.swift','Sources/PhysicalLatencyTrace.swift'),
    'Sources/BoardVision.swift': ('Sources/BoardAppearanceDetector.swift', 'Sources/LightingCompensation.swift', 'Sources/HandMotionTiming.swift'),
    'Sources/HistoricalMoveEvidence.swift': ('Sources/BoardUncertainty.swift',),
    'Sources/MoveObservationHistory.swift': ('Sources/PlacementAlternatives.swift','Sources/BoardUncertainty.swift'),
    'Sources/BoardRectifier.swift': ('Sources/GridLineAspectEstimator.swift',),
    'Sources/PhysicalOnlineBoard.swift': (
        'Sources/HistoricalMoveEvidence.swift', 'Sources/PhysicalMoveTiming.swift', 'Sources/ManualBoardCorrections.swift',
        'Sources/PhysicalUndoController.swift', 'Sources/PhysicalUndoView.swift'),
    'Sources/RecordingStoneLedger.swift': ('Sources/LocalClockEngine.swift', 'Sources/BoardVision.swift','Sources/StoneTurnAppearance.swift'),
    'Sources/StoneTurnAppearance.swift': ('Sources/BoardVision.swift',),
    'Sources/RecordingStore.swift': ('Sources/RecordingStoneLedger.swift',),
    'Sources/GameRecorder.swift': tuple('Sources/' + name for name in (
        'RecordingStoneLedger.swift',
        'ReviewRevision.swift', 'LivePositionIssue.swift', 'LocalPlayFlow.swift', 'PlacementAmbiguity.swift', 'ProvisionalPlay.swift', 'RecordingRecoveryGuidance.swift', 'ReviewObservationEdit.swift', 'HistoricalMoveCorrection.swift', 'RecordingIdentity.swift', 'RecordingStore.swift', 'ReviewHistoryCoordinator.swift',
        'AutomaticCapture.swift', 'ShadowEvidence.swift', 'ObservationEvidence.swift', 'HandOutlineTracker.swift', 'AccidentalStoneWithdrawal.swift', 'CaptureReviewPlan.swift', 'CheckedReviewPhoto.swift', 'BoardRestorationPlan.swift', 'BoardAdjustmentMonitor.swift', 'LocalClockEngine.swift',
        'LocalGameClock.swift', 'LocalClockAudio.swift', 'LocalTakeBackVerification.swift', 'DeferredMoveHistory.swift', 'ReviewOrderRecovery.swift', 'RetainedTurnPosition.swift')),
    'Sources/LocalGameClock.swift': ('Sources/DiagnosticSettings.swift','Sources/RecordingStorage.swift'),
    'Sources/LocalClockAudio.swift': ('Sources/KokoroSpeech.swift',),
    'Sources/PhysicalScoring.swift': tuple('../SGFPlayerClean/' + name for name in (
        'Models/AIModels.swift', 'Models/LocalScoring.swift', 'Services/KataGoEngine.swift',
        'Services/Networking/OGSConnectionController.swift')),
}

def resolve_sources(root: Path, sources: list[Path]) -> list[Path]:
    dependencies = {(root / source).resolve(): [root / item for item in items]
                    for source, items in DEPENDENCIES.items()}
    dependencies[(root / 'Sources/KokoroSpeech.swift').resolve()] = sorted(
        (root / 'Vendor/KokoroCoreML/Sources').rglob('*.swift'))
    resolved = []
    seen = set()
    pending = list(sources)
    for source in pending:
        source = source.resolve()
        if source in seen:
            continue
        if not source.is_file():
            raise FileNotFoundError(f'Missing build source: {source}')
        seen.add(source)
        resolved.append(source)
        pending.extend(dependencies.get(source, ()))
    return resolved
