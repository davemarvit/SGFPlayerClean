# Architecture and state ownership

[Start here](README.md) · [Current status](../IntegrationChecklist.md)

Physical Go is an independent SwiftUI macOS app inside the SGFPlayerClean
repository. It reuses authoritative Go models and engine code rather than
maintaining a second copy. The pointer is a separate firmware/Python project;
the app does not issue serial motor commands.

```mermaid
flowchart TD
    Camera[Selected AVFoundation camera] --> Capture[CameraCapture: timestamped frames]
    Capture --> Model[ExperimentModel: session and revision]
    Model --> Vision[CameraAnalysisPipeline: immutable analysis]
    Vision --> Model
    Model --> Local[GameRecorder: local recording and review]
    Model --> AI[PhysicalAI: practice game and KataGo]
    Model --> Online[PhysicalOnlineBoard: SGF Player bridge]
    AI --> Guidance[PhysicalLaserGuidance: intent and leases]
    Model -->|immutable frame ticket| Frames[PhysicalLaserFrameBroker: paired safety and optical admission]
    Vision -->|complete same-frame safety| Frames
    Guidance --> Driver[Python bridge: request/status files]
    Frames --> Driver
    Driver --> MCU[AimControl: motor and beam safeguards]
    MCU --> Driver
    Driver --> Status[LatestFileExchange: independent 100ms status reader]
    Status --> Guidance
```

The online physical-board bridge exists, but the authoritative online-opponent
laser target producer and camera/laser integration remain a separate work item.
The protocol accepting `source: online` does not establish that end-to-end path.

## Entry points by responsibility

| Owner | Main source | Boundary |
|---|---|---|
| App lifecycle | [PhysicalGoApp.swift](../../Sources/PhysicalGoApp.swift) | Constructs `ExperimentModel`, starts requested camera/session flows, and coordinates shutdown. |
| Session/presentation | [ExperimentModel.swift](../../Sources/ExperimentModel.swift), [ExperimentView.swift](../../Sources/ExperimentView.swift) | Selects mode, camera and references; dispatches immutable analysis; rejects results from old revisions. |
| Camera/vision | [CameraCapture.swift](../../Sources/CameraCapture.swift), [CameraAnalysisPipeline.swift](../../Sources/CameraAnalysisPipeline.swift) | Frame delivery and observation, not legal game decisions or clock ownership. |
| Local recording | [GameRecorder.swift](../../Sources/GameRecorder.swift) | Accepted game transitions, reconciliation, review and local clock coordination. |
| Scoring and game analysis | [PhysicalScoring.swift](../../Sources/PhysicalScoring.swift), [PhysicalGameReview.swift](../../Sources/PhysicalGameReview.swift) | Analysis and explicit scoring approval; never silently rewrites recorded moves. |
| AI practice | [PhysicalAI.swift](../../Sources/PhysicalAI.swift) | Legal AI/human turns, physical mirroring, capture guidance and AI snapshot persistence. |
| Online physical board | [PhysicalOnlineBoard.swift](../../Sources/PhysicalOnlineBoard.swift) | Local ephemeral bridge to SGF Player; credentials remain in SGF Player. |
| Legal board model | [SGFPlayerEngine.swift](../../../SGFPlayerClean/Models/SGFPlayerEngine.swift), [OGSModels.swift](../../../SGFPlayerClean/Models/OGSModels.swift) | Rules, placement/capture simulation, legal input and replay. |
| App laser contract | [PhysicalLaserGuidance.swift](../../Sources/PhysicalLaserGuidance.swift) | Requested indication/standby, lease/revision, status interpretation and dark-frame admission. |
| Optical frame broker | [PhysicalLaserFrameBroker.swift](../../Sources/PhysicalLaserFrameBroker.swift) | Latest checked image and exact timestamp/epoch identity; no second camera client. |
| Hardware orchestration | [bridge_runtime.py](</Users/Dave/DYNAMIXEL-Go-Pointer-worktrees/requirements-integration-20261126/Firmware/bridge_runtime.py>) | Independent request/status loops, generation cancellation, worker lifecycle and verified hardware status. |
| Motor controller | [AimControl.ino](</Users/dave/Personal/Fab Files/DYNAMIXEL Go Pointer/Firmware/AimControl/AimControl.ino>) | Actual motor/beam state and local hardware guards. Source version and installed firmware may differ. |

## Four states that must not be confused

1. **Observed board:** camera classifications, uncertainty, hand obstruction and
   alignment. An old expected label is not a fresh positive observation.
2. **Logical game:** accepted legal history, turn, captures and rules. An AI move
   is logically recorded before its stone is placed on the physical board.
3. **Physical guidance:** what the human must place, remove or center. A marker
   helps reconcile observation with the game; it does not commit a move.
4. **Hardware:** beam, motor torque and bus power. A command request is not a
   state acknowledgement. Darkness does not necessarily mean motor power is off.

Clock ownership follows game events, not image publication or pointing progress.
See [Game, AI and clocks](GameAIClocks.md) before changing acceptance or recovery.

## Installed accepted-board recognition

Installed native4cbe814 (0.273/build274;host936bf10) consolidates reconciliation in pure `PhysicalBoardTransitionEvidence`. PhysicalAI retains its existing verified physical cells and context separately from expected legal cells; there is no second persisted board-state store. One validated geometry interpretation feeds behavior and diagnostics. Weak unchanged readings may retain unchallenged accepted labels, without the previous72-cell cliff. Pending placement and current strong/unassigned/displaced/crossing-covering evidence cannot be hidden by weak subsequent readings; challenges block fallback until positive restoration or accepted transition.

Expected color comes from pending AI placement or human turn. All positive changes remain visible. Exact legal inference requires one expected-color addition and the corresponding capture pattern; it does not discard another addition by confidence or raw delta. Existing dark/hand/context and temporal witnesses still own acceptance. The narrow BoardVision mixed-white-window EMPTY producer uses current pixels and located-neighbor geometry with unchanged thresholds/dependency invalidation, separately from accepted-state retention.

BoardVision remains full-frame analysis. This is accepted-state simplification, not temporal frame-difference acceleration; the empty-board reference is not a last-accepted-pixel delta. Final review661b4e3,18 combined native suites,fresh paired acceptance and signed build passed; offline installation is complete. App/camera closed,driverOFF,no new physical test; O16 remains pending confirmation. Deferred aim-blink/steady+click cue work is not implemented. See the [installed source map](../ProcessMaps20261125/gameplay.svg) and [evidence audit](../ProcessMaps20261125/Audit20261126.md).

## Installed timing-repair scope

Installed0.272/build273 uses native26164e4 / host936bf10, approved45df447f after19 combined native suites,fresh paired acceptance and signed build PASS. The status-reader and recorder sidecar below are installed; worker-to-broker safety publication from0.271 is retained. App/camera are closed and hardware remains verified OFF; physical reliability is open. The [process maps](../ProcessMaps20261125/index.html) separate source/install/physical evidence; the current register owns later installation status.

## Concurrency and stale work

Camera processing uses immutable inputs on a serial worker. The main owner issues a frame/authority ticket; completed exposure/alignment/hand/lighting safety goes directly from worker to paired broker admission. Main still owns capture delivery, latest-input admission/draining, request heartbeat and game/UI completion. Completion rechecks revision and stream epoch around synchronous authority changes. An in-flight old filesystem write may finish; the host rejects the old stream epoch once the new request arrives, with the existing request lease bounding the earlier interval. Pairing is not atomic two-file delivery.

[LatestAnalysisInput.swift](../../Sources/LatestAnalysisInput.swift) retains one replaceable waiting input. A long main stall can still prevent new analysis or heartbeat. This path does not renew capture timestamps or weaken600ms checks.

The laser has another identity boundary: app producer UUID, immutable request
revision, game session, camera context and stream epoch. The host invalidates an
old command generation before cancellation; a late worker result cannot authorize
a later request. Temperature and lease supervision must continue while optical
work is busy. See the [laser page](LaserControlCalibration.md) for protocol details.

Local storage uses ordered background writes through
[RecordingStorage.swift](../../Sources/RecordingStorage.swift). A storage failure
pauses dependent work and requires an explicit retry path; do not use diagnostic
text as the source of a domain or persistence decision.

## Scoped transient recovery

The installed recovery implementation places the classified transient OFF barrier, witness
streak and target-verifier handoff in the pure
[PhysicalGuidanceRecovery](../../Sources/PhysicalGuidanceRecovery.swift) reducer.
The existing guidance facade still authenticates receipts and owns wire/IO,
thermal, hard-fault and legacy-hand policy. See the
[origin and validation record](../GuidanceRecoveryExtraction.md). It is integrated
in the installed 0.260 lineage; later transition/link-loss policy remains owned by
the facade and AI controller, with coordinated host support.

Live request writes and status reads use separate queues in
[LatestFileExchange.swift](/Users/Dave/SGFPlayerClean-worktrees/requirements-integration-20261126/PhysicalGo/Sources/LatestFileExchange.swift). The live status reader polls every100ms independently of UI/recognition ticks, with one in-flight read and coalesced firings, not a catch-up queue. Consumer calls cannot force extra reads. Stop clears cached bytes and advances a read epoch; late old reads cannot republish after stop/resume, resume waits for an old read, and close is terminal. Disabled guidance continues reading until actual full OFF. Original payload timestamps and thermal/lease limits remain authority; acquisition/read clocks are diagnostic. Request heartbeat remains main-owned. See [thermal rejection and acquisition evidence](</Users/Dave/SGFPlayerClean-worktrees/requirements-integration-20261126/PhysicalGo/Documentation/NativeThermalFirstFault.md>). The lost live native snapshot is not reconstructed and automatic thermal recovery is not implemented by this change.

Recording PNGs and exact frame/gap events use the existing asynchronous diagnostic writer. It publishes small atomic `progress.json` every25 saved frames. Full schema1 `session.json` with inline replay context remains initial/final/abort. Progress is advisory and identity-bound; replay/recovery enumerate `events.jsonl`. A `finishing` sidecar may appear before slow final work, but terminal `complete`/`failed` requires the full terminal manifest and journal sync. Interrupted snapshots may lag; sidecar presence alone is not clean-close proof. Active writer locks/KEEP and actual-byte directory accounting remain unchanged. Image admission is bounded; metadata queue and duplicate broker/recording PNG work remain. See [recording-progress contract](</Users/Dave/SGFPlayerClean-worktrees/requirements-integration-20261126/PhysicalGo/Experiments/RecordingProgressSidecar/README.md>).

Ephemeral publication uses [EphemeralAtomicFile.swift](/Users/Dave/SGFPlayerClean-worktrees/requirements-integration-20261126/PhysicalGo/Sources/EphemeralAtomicFile.swift). PNG preparation overlaps analysis, and checked safety publication has its own queue; optical evidence still requires its exact PNG. Independent queues reduce specific coupling but do not guarantee freshness under blocked storage/global scheduling stalls. No deadline, timestamp, recovery or physical acceptance change follows from the timing repairs.
