# Architecture and state ownership

## December 20 · Separate light expiry from motor authority

During a routine interruption of a verified stationary cue, keep the motors powered and holding the same position. Extinguish the beam immediately for an obstructing hand, another safety veto or expired light permission. An interruption alone must not release torque, start a new motor engagement or cause travel. Retain torque only while the independent motor permission, controller heartbeat, stationary pose, thermal evidence and bounded recovery window remain valid. Preserve full OFF for explicit shutdown, loss of safe motor supervision, hard faults and exhausted recovery. A dark hold cannot authorize movement or relighting.

[368 interruption replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/n11-replay368/Result.md>) · In staged d935258, both the local deadline check in bridge_gameplay.py and the controller report in bridge_thermal.py can raise LightAuthorityExpired. The current bridge_runtime.py recovery check accepts only GameplayCameraExpired and GameplayCameraUnknown. The unhandled expiry reaches gate.cancel and OFF. Trace both arrival orders, the native camera-stale response and serial authority retirement. Preserve the controller expiry latch and independently validate the motor hold. A blanket exception change would miss the required owner, telemetry, pose and dark-receipt checks. [Installation and physical state](</Users/Dave/SGFPlayerClean/PhysicalGo/Documentation/IntegrationChecklist.md>)

[Resume checkpoint and timing](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/n11-363/resume/Result.md>) · **Isolated d1c693e only.** PhysicalAI owns the save, game, clocks and pending move. The disposable local record must agree with a legal replay. Camera analysis has priority over optional reference sums. Resume does not wait for idle work. Current camera, target and safety evidence remain independent. The launcher and supervisor experiments are separate.

[Parallel architecture work](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/hold171/architecture/parallel/Result.md>) · Isolated prototypes only. PhysicalGuidanceCoordinator explains frame-sequence retirement in PhysicalLatencyTrace. PhysicalBoardTransitionComparison compares admitted labels while PhysicalAI owns placement, clocks and the authoritative ordinary save. The experimental host attaches competing-light provenance in acquire_spot. The offline comparator and release verifier have no control path. Keep the installed and candidate states in the shared checklist.

**Recorded Q17 and attended hand review.** Start with the common attended owner, the sampled typed point and original camera-safety evidence, and the selected stationary or hand policy. The recorder independently checks saved-frame progress. One cue worker owns its original-frame check, claim and speech child. The common stop owner verifies causal controller closure before recorder drain. For the current installed pair and physical gates, use the checklist. [Independent process flowchart](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/pgw03-hand-adapter-qualification-20261207/hand-process-flowchart.md>) · [Hand trial usage](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/pgw03-hand-adapter-20261207/Usage.md>) · [Integration checklist](../IntegrationChecklist.md)

<!-- native-scheduling-isolation-20261204 -->
**December 4 architecture source checkpoint:** automatic control, capture safety submission and publication completion now run independently of MainActor. Full recognition joins exact scoped safety without replacing current control evidence. See [ownership and contracts](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/pgw14-prereview-export-20261207/PhysicalGo/Documentation/NativeSchedulingIsolation.md>); installation and physical acceptance remain separate gates in the canonical checklist.

**November 30 camera-only continuation candidate:** real broker and model regressions exposed two manual-dark ordering/scope failures plus disabled fault-recheck publication starvation. Stream reset now renews the camera barrier, current-frame safety precedes darkness checks, and awaiting fault Resume can publish metadata while output remains disabled. These are offline repairs, not physical acceptance; the separate alignment/epoch loop remains unresolved. See [the investigation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/pgw14-prereview-export-20261207/PhysicalGo/Documentation/CameraOnlyContinuationInvestigation.md>).

**November29 offline follow-up:** guidance transition ownership did not fully isolate input progress from UI completion or final filesystem rename. The pending-safety and host publication candidates explicitly cover those scheduling boundaries. Synthetic placement tests also exposed a separate recognition-history boundary: partial witnesses must retain their own camera/stream scope, including before any board is fully verified. See [the investigation](../O15SyntheticReliabilityInvestigation.md) for causal evidence, bounded fixes and what remains unproved. These candidates are not installed; physical acceptance remains pending.

**November29 physical follow-up:** paused-Retry repair is now installed in0.276/build277. Healthy paused Retry→Resume succeeded; no paused lease expiry occurred, so that specific branch remains offline-validated only. Active O15 camera-fault recovery reacquired twice, but intermittent freshness failures still prevent reliable holding. Current fault trace shows native publication continuing and a545.7ms status read; exact host delay remains unproved. See [current issue register](../IntegrationChecklist.md) for installed identity, preserved game and actual OFF receipt. Earlier candidate wording below describes its implementation checkpoint.

## Paused-Retry OFF lease recovery (November 29, candidate not installed)

This failure belongs to lifecycle recovery and should have been covered by the
redesign's transition model. Centralizing ownership made the fix local, but did
not make the eligibility predicate complete. `showAgain()` clears the fault
recheck and retains `awaitingFaultResume`; the game deliberately has no target or
play session until explicit Resume. `beginTransientRecovery` required one of
those absent values, so a legitimate rejected OFF revision was renewed forever.
Resume correctly refused the rejected receipt, leaving no progress path.

The generated tests had two concrete blind spots: `validFinale` restored a play
session before Retry, and `receipt` derived `requiresNewRevision` only from
`state == fault`. The actual host response was `state == off` with
`requiresNewRevision == true`. Existing active-session recovery and ordinary
Retry/Resume checks therefore did not exercise their combination. Large event
counts established only the modeled cases, not completeness of product states.
This was a missing progress property as well as a receipt-generation limitation.

The candidate adds the already-recorded explicit Retry intent to recovery
eligibility and excludes pending recovery from Resume readiness. It uses the
existing reducer, scoped receipt checks, new revision, full-OFF watermark,
300ms flush and multi-frame recovery streak. It grants no new target/session or
motor authority. Invalid/stale receipts, ordinary pause and unrechecked hard
faults remain excluded. The game stays paused and clocks stay frozen; explicit
Resume and new target evidence are still required to aim the preserved move.

The regression uses the saved first expired-OFF receipt, including its missing
watermark, with only identity/time rebinding for an isolated synthetic game.
Generated coverage now includes 256 paused-Retry schedules across all four
transient reasons and both receipt/frame arrival orders, plus the original256
randomized schedules. Progress to eligible Resume is asserted alongside OFF-only
safety, duplicate rejection stability, fresh witnesses and preserved O15 target.
Both new regressions fail against installed source and pass on the candidate.
This is offline validation, not physical acceptance or full state-space proof.

The preceding1.093s heartbeat gap overlapped a1.014s main-thread delivery delay.
Centralized synchronous lifecycle decisions do not isolate heartbeat scheduling
from main-thread stalls. The architecture should recover correctly after such a
transient stall, which this change addresses; preventing its trigger is a separate
scheduling/performance question still open. Enabling recording/settings overlapped
the delay, but its exact blocking cause is unproved. No timeout was relaxed and
no unmeasured heartbeat/recording redesign is claimed. See the
[validation](</Users/Dave/Documents/SGF PLayer/work/off-lease-repair-20261129/validation.json>).

## Guidance lifecycle redesign (November 29, installed 0.275; physical acceptance pending)

Installed 0.275 replaces the native guidance facade's nested decision/callback
flow with one synchronous coordinator and a queued IO adapter. Source changes are
on `codex/guidance-coordinator-20261129`; installed app state remains authoritative
in IntegrationChecklist. No physical acceptance is implied by this section.

- `PhysicalGuidanceContract.swift` holds the unchanged wire and evidence values.
- `PhysicalGuidanceCoordinator.swift` owns intent, phase, operation identity,
  request revision, recovery, admission and pending publication. Events commit
  before effects are returned; no file IO, timers or callbacks occur inside it.
- `PhysicalLaserGuidance.swift` queues reentrant inputs and performs still-current
  effects after commitment. Old completions cannot alter successor operations.
  Indication/fault delivery is acknowledged only when dispatched; dropped effects
  cannot silently consume a future cue or fault notification.
- Motor negotiation/readiness/closure are one associated-value state. Optical
  contamination, physical motor uncertainty and uncompleted publication are
  separate facts with distinct evidence for clearing them. An actual OFF receipt
  does not bypass post-OFF camera flush. Settled disabled guidance performs no IO.

```mermaid
flowchart TD
    Inputs[User intent, accepted game target, camera verdict, driver status] --> Queue[Event queue]
    Queue --> Core[One synchronous lifecycle decision]
    Core --> State[Commit phase and operation identity]
    State --> Effects[Dispatch current effects]
    Effects --> Request[Publish leased request]
    Request --> Host[Host operation owner and revocable workers]
    Host --> Device[Controller and independent watchdog]
    Host --> Status[Scoped status and optical or OFF evidence]
    Status --> Queue
    Effects --> UI[UI and game callbacks]
    UI --> Queue
```

Native phases are disabled, waiting for OFF, waiting for evidence, recovering,
standby, aiming, indicating and stopped. The game remains authoritative for legal
moves, placement and clocks; the host remains authoritative for physical operation
and receipts. This consolidates lifecycle ownership without collapsing those
separate responsibilities into a shared flag.

At its starting checkpoint, the regression campaign indexed all 37 open issues,
103 fixture directories,
31 diagnostic archives and 70 saved-game groups. Its 112-suite selected execution
covers existing fixture tests and independently generated event schedules. The inventory is broader than the executed coverage: whole diagnostic archives
and saved games were not all replayed end to end. Some specific failures lack
exact images or control snapshots; other archives remain unexercised despite
having useful initial state. Recorded images are not a simulation of alternate
physical trajectories. See
[the campaign](</Users/Dave/SGFPlayerClean-worktrees/guidance-coordinator-20261129/PhysicalGo/Experiments/GuidanceCoordinator/CorpusREADME.md>).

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

## Board sensing, mapping and learning

The installed c64e496 host includes measured-local startup and ray/plane refinement with fresh-anchor transfer. Useful observed correction can start without a complete broad map. In-app startup, Resume and first Black placement are physically verified; later physical learned-revision use remains open. The current native White-acceptance repair is a separate reconciliation change; see the checklist for its exact release state. [Current handoff](../NextConversationHandoff.md) [Installed binding and runtime audit](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/calibration-after-grid-recovery-20261210/sparse-ray-plane-20261210/attended-20261210/skip-ambiguous/recenter/boardwide/startup-admission.json>)

Dave proposed these four boundaries on December 10. They describe how the existing pieces should fit together. The table links to implementations where they exist. The [adaptive map specification](../AdaptiveBoardMapSpecification.md) defines behavior and acceptance, the [roadmap](../ImplementationRoadmap.md) owns the work order, and the [checklist](../IntegrationChecklist.md) owns installed and physical status.

| Component | Owns and publishes | Existing entry points and proposed boundary |
|---|---|---|
| Board observation | A read-only, timestamped view of the physical board. Each intersection has empty, black, white, or uncertain occupancy and confidence. A separate optional laser observation has a continuous board position, footprint, surface and confidence. Each layer carries its own original source identity and time. | Native `BoardObservation` already has per-intersection readings and uncertainty. The host already measures the dot. Publish a composite view that can show both with their provenance. A dot can coexist with a stone or fall between intersections. Keep requested intersection, measured dot, and accepted game position distinct. [Board observation source](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/native-grid-recovery-20261210/PhysicalGo/Sources/BoardVision.swift:327>) |
| Geometry and aiming map | Two separately versioned relationships. Camera geometry maps board coordinates to image pixels and back. Pointer geometry maps settled pan/tilt encoders to a predicted continuous board point. Each snapshot exposes support and uncertainty. The pointer map can propose a pose for a requested point or return unsupported within the admissible range. | Native and host already fit the printed grid. The host has a physical ray/plane model and an adaptive forward map. Use their existing coordinate conventions through explicit orientation and unit transforms. A camera-to-board fit answers where the observed dot landed. A pointer model predicts where a future dot will land. The host and controller continue to own motion admission. [Forward snapshot and prediction](</Users/Dave/Library/Application Support/Physical Go/LaserDriver/c64e496e572b3f9d36a1f44a6d1c374101f81565-app323-observed-play-v1/Firmware/adaptive_board_map.py:236>) |
| Calibration and learning | One qualified observation contract for startup and play. Record actual settled encoders, measured landing, surface and measurement uncertainty, timestamp, setup, and the map version used to predict. Produce candidate revisions, with evidence and coverage. | The host already has qualification, startup selection, bounded retention and refinement. Startup chooses informative measurements until coarse acquisition is supported. Play feeds qualified first landings and corrections, including misses. A prospective comparison scores the frozen prediction before the sample enters training. Publish a new revision only after validation. [Observation intake](</Users/Dave/Library/Application Support/Physical Go/LaserDriver/c64e496e572b3f9d36a1f44a6d1c374101f81565-app323-observed-play-v1/Firmware/adaptive_map_intake.py:25>) |
| Scheduling and publication | Admission of optional work, bounded retention and computation, interruption, and publication of a scoped immutable map. Camera and hand evidence, controller supervision, and game or UI responses have priority. Startup acquisition follows the guarded calibration workflow. Optional fitting during play uses eligible idle intervals. | The host already has an idle-admitted worker, service and map pinning. Keep foreground operations free of fitting, waits on canceled jobs, and writer locks. Scope canceled or late results so they cannot update a successor session. Measure contention before moving work across threads or processes. [Map service](</Users/Dave/Library/Application Support/Physical Go/LaserDriver/c64e496e572b3f9d36a1f44a6d1c374101f81565-app323-observed-play-v1/Firmware/adaptive_map_service.py:125>) |

```mermaid
flowchart LR
    C[Camera frame] --> B[Board and surface observations]
    C --> G[Camera geometry]
    O[Optical dot and settled encoders] --> Q[Qualified landing]
    B --> Q
    G --> Q
    Q --> L[Calibration and learning]
    S[Idle and resource admission] --> L
    L --> M[Validated map snapshot]
    M --> A[Aim using a pinned map]
    A --> O
```

The interfaces can be developed in parallel once the sample and snapshot fields are agreed. Vision can supply read-only board and surface evidence from existing frames. Modeling can replay an immutable observation list. Scheduling can use a deterministic stand-in that finishes late or stalls. The integration test then joins the real paths and checks generation changes, backlog, publication order and first-aim latency under load.

The current worker admits refinement during monitored DARK standby. Its existing focused tests exercise interruption, late publication, pinned aims and shutdown while a fit is stalled. A representative game-load comparison still needs to establish how often fitting gets an idle window, including time spent fully OFF, and how much CPU and memory compete with foreground work. Existing drop and cancellation counters can seed the measurement. [Worker and service tests](</Users/Dave/Library/Application Support/Physical Go/LaserDriver/c64e496e572b3f9d36a1f44a6d1c374101f81565-app323-observed-play-v1/Firmware/Host tests/test_adaptive_map_service.py:63>)

For the first slice, use one intact setup and a continuous game. Defer automatic recovery after the board, camera or pointer moves. Keep compatibility and invalidation at the boundaries now so a later recovery component can produce fresh evidence for the relationship that moved. Geometry, a measured dot, an expected game move and a motor acknowledgement each have distinct lifetimes. A map snapshot pinned by an aim is immutable even if other evidence or later fits continue to arrive.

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

## Installed0.274 queue and ownership repairs

Each host admission owns independent camera and configuration witness slots. Successful camera acquisition/publication runs without the command gate or setup-file hashing; configuration has a separate file-only worker. The actual command guard still selects the current admission under the lease gate and checks each original600ms bound. Camera refresh cannot renew configuration age; configuration uses read-start time. Late reads can populate only their captured admission, and failure invalidation retains current generation/request/admission fences. Evidence acquisition grants no motion/light permission.

Cold admission privately prepares the complete configuration fingerprint, reader and camera metadata in one bounded preparation slot before gate installation. The install callback does no file I/O or raw-lock work: it rechecks stop/current producer-sequence-session, commissioned fingerprint/setup identity and all original configuration/camera ages. Cancellation between preparation and installation cannot revive a retired session. The preparation slot owns no command/publication authority; cancellation releases the waiting command owner without claiming blocked OS work ended. An abandoned job occupies the sole slot until it finishes, preventing an accumulating replacement queue. Verified shutdown still requires true command-owner quiescence and an actual causal OFF acknowledgement.

The offline-qualified `c3acccb` host extends this ownership boundary to modern feedback prelight. The existing slot owns private frame reads and geometry, and the command owner adopts only fresh scoped evidence. A separate exact child owner retires DARK classification. The passive writer handles reports and post-OFF archives independently of verified controller closure. [Private prelight source](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_prelight_analysis.py>) · [Classifier owner](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/feedback_sparse_occupancy.py>) · [Passive writer](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/feedback_report_writer.py>) · [Final source scope](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/forced-separation-20261207/README.md>)

Native `LatestCameraDelivery` retains one replaceable pending payload and one scheduled callback per generation. Taking a payload releases the slot, allowing one successor while a callback runs; reset invalidates old generations. Original capture/arrival/epoch identity survives. This is separate from the recognition latest-input slot. Main still consumes camera delivery and owns ticket admission, game/UI and request heartbeat. A main/global stall, blocked filesystem or stale source can still expire unchanged600ms checks; this is no general stall-proof guarantee.

Click-at-confirmed-target and practice/keep-stones text fixes are installed UI changes. Blink modeleaa14b6 remains dormant: firmwarev44 cannot express the requested budget-preserving phase. Retained-dark-hold analysis is proposal only. Neither changes runtime indication or safety behavior.

Source reviewd450c8d9 and final gates addendum87557228 cover installed nativeccc18c6/host127d013 (0.274/build275). All25 native suites passed in their appropriate modes; the initial forced-debug worker failure remains recorded, with the unchanged optimized37-worker acceptance and600ms policy retained. Host1359 passed/57 skipped,17 exported worker fixtures,8 renewal replays,fresh mandatory paired acceptance and signed build passed. These are offline checks, not physical reliability validation.

## Offline candidate for ordinary moves

[Ordinary move history](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/shared-board/ordinary/Result.md>) · In native 1054c2b, PhysicalAI supplies the verified map, its registered appearance and the current detector image. PhysicalBoardTransitionEvidence calls OrdinaryMoveHistory for a direct noncapturing change and records retainedMoveHistory separately from fresh points. The controller still owns repeated observations, legality, game state and clocks. GameRecorder and the independent restart comparison are separate consumers.

## Installed accepted-board recognition

**December 11 installed centering policy (host5257701).** Final0.30-cell acceptance and a single10-second optional correction-start window live in the existing feedback operation and target work ledger. They do not add another motion owner or background correction loop. Each step still uses independent current optical and measured-pose evidence; hold/adequate publication receives the latest measured sample. The coarse-advice trigger and map-quality policy remain separate. This is installed and offline-tested; physical centering awaits the next attended Resume. [Policy and verification](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/centering/Result.md>)

**December 11 placement repair and architectural boundary.** Raw `BoardObservation` remains immutable evidence; `PhysicalBoardTransitionEvidence` reconciles it with accepted history, and `PhysicalAI`/the legal engine own the actual move transition. Installed native621fd0b (0.323/build324) corrects a contradiction: independent body evidence for an ordinary uniquely located positive placement must not itself make that same placement geometrically unresolved. Quarantine and later geometric/ambiguity checks remain, and stability/legal inference still decide acceptance. This is generic to ordinary expected-color placements, with no Q4 coordinate exception. It neither changes detector output nor creates a new board-state store, fit, synchronization dependency or laser authority. Exact recorded White-Q4 replay, cold Resume replay and173 transition checks pass. Physical Resume accepted WhiteQ4 in11.411s, then KataGo issued its actual legal reply17.640s later. PLAY-02 / ARCH-02.


Introduced in native4cbe814 (0.273/build274;host936bf10) and retained in0.274, reconciliation is consolidated reconciliation in pure `PhysicalBoardTransitionEvidence`. PhysicalAI retains its existing verified physical cells and context separately from expected legal cells; there is no second persisted board-state store. One validated geometry interpretation feeds behavior and diagnostics. Weak unchanged readings may retain unchallenged accepted labels, without the previous72-cell cliff. Pending placement and current strong/unassigned/displaced/crossing-covering evidence cannot be hidden by weak subsequent readings; challenges block fallback until positive restoration or accepted transition.

Expected color comes from pending AI placement or human turn. All positive changes remain visible. Exact legal inference requires one expected-color addition and the corresponding capture pattern; it does not discard another addition by confidence or raw delta. Existing dark/hand/context and temporal witnesses still own acceptance. The narrow BoardVision mixed-white-window EMPTY producer uses current pixels and located-neighbor geometry with unchanged thresholds/dependency invalidation, separately from accepted-state retention.

BoardVision remains full-frame analysis. This is accepted-state simplification, not temporal frame-difference acceleration; the empty-board reference is not a last-accepted-pixel delta. Final review661b4e3,18 combined native suites,fresh paired acceptance and signed build passed; offline installation is complete. That release later verifiedO16 and acceptedF3; current13-stone state is paused White to play before AI reply. App/camera and driver are closed; user power-OFF is confirmed but the latest controller OFF receipt is unverified. No0.274 physical test occurred. Aim-blink remains dormant model work. See the [installed source map](../ProcessMaps20261125/gameplay.svg) and [evidence audit](../ProcessMaps20261125/Audit20261126.md).

## Installed timing-repair scope

Introduced in0.272/build273 with native26164e4 / host936bf10, approved45df447f after19 combined native suites,fresh paired acceptance and signed build PASS. The status-reader and recorder sidecar below are installed; worker-to-broker safety publication from0.271 is retained. Physical reliability is open; the current stopped state is recorded above. The [process maps](../ProcessMaps20261125/index.html) separate source/install/physical evidence; the current register owns later installation status.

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

The November 29 native recording-start candidate also moves the initial full
hand-outline checkpoint conversion onto that writer queue. MainActor captures
only its immutable value snapshot. The initial event retains request-time clocks
and complete replay context and is queued before frames/Stop. This closes a
preparation gap outside the existing asynchronous writer: the retained checkpoint
blocked MainActor for 760–812 ms in offline reproduction. Guidance state-machine
ownership did not itself isolate unrelated main work. Candidate evidence and
limits: [diagnostic startup stall](../DiagnosticStartupStall.md).

Recording PNGs and exact frame/gap events use the existing asynchronous diagnostic writer. It publishes small atomic `progress.json` every25 saved frames. Full schema1 `session.json` with inline replay context remains initial/final/abort. Progress is advisory and identity-bound; replay/recovery enumerate `events.jsonl`. A `finishing` sidecar may appear before slow final work, but terminal `complete`/`failed` requires the full terminal manifest and journal sync. Interrupted snapshots may lag; sidecar presence alone is not clean-close proof. Active writer locks/KEEP and actual-byte directory accounting remain unchanged. Image admission is bounded; metadata queue and duplicate broker/recording PNG work remain. See [recording-progress contract](</Users/Dave/SGFPlayerClean-worktrees/requirements-integration-20261126/PhysicalGo/Experiments/RecordingProgressSidecar/README.md>).

Ephemeral publication uses [EphemeralAtomicFile.swift](/Users/Dave/SGFPlayerClean-worktrees/requirements-integration-20261126/PhysicalGo/Sources/EphemeralAtomicFile.swift). PNG preparation overlaps analysis, and checked safety publication has its own queue; optical evidence still requires its exact PNG. Independent queues reduce specific coupling but do not guarantee freshness under blocked storage/global scheduling stalls. No deadline, timestamp, recovery or physical acceptance change follows from the timing repairs.


## O15 recovery ordering: candidate, not installed (November 29)

The 0.274 run exposed a logical ordering race despite the facade already being
isolated on the main actor. Native camera admission expired first and advanced
request14 to OFF15. A host camera timeout for14 then arrived after that revision
was obsolete. A fresh camera verdict could start standby17, including a second
full geometry preparation, instead of preserving the pending target in the
existing transient recovery reducer.

The candidate in `codex/o15-timing-recovery-20261129` classifies a scoped local
camera expiry before advancing the request. Both native-first and host-first
orderings enter `PhysicalGuidanceRecovery` through one entry function. It keeps
the same target, requires the actual matching full-OFF receipt and existing
post-OFF fresh witnesses, then returns directly to target admission. It never
inserts targetless standby while target recovery is pending. Hand, controller,
setup, stream, thermal and manual-pause latches retain their existing authority.
This is a bounded consolidation, not a claim that the whole facade is now a
single explicit state machine or that retries skip optical qualification.

```mermaid
stateDiagram-v2
    Indicating --> WaitingForOFF: native or host camera timeout
    WaitingForOFF --> CheckingFreshEvidence: matching full OFF receipt
    CheckingFreshEvidence --> Aiming: fresh clear target evidence
    CheckingFreshEvidence --> CheckingFreshEvidence: duplicate or insufficient evidence
    WaitingForOFF --> Stopped: hard fault, pause or changed scope
    CheckingFreshEvidence --> Stopped: hard fault, pause or changed scope
    Aiming --> Indicating: optical confirmation
```

Further consolidation should make a single synchronous coordinator own intent,
phase and operation identity. Workers return immutable results; only the
coordinator chooses effects. It must not await camera/file/serial work while
changing state. Effects carry an operation identity and return as events; stale
completions cannot advance a successor. Driver/firmware stop authority remains
independent. Test event-order permutations, cancellation, delayed receipts and
pause/retarget transitions with fake clocks, then run the real encoded
native/host contract tests. Adding another actor alone does not fix logical
ordering across suspension points: see [Swift data-race safety](https://www.swift.org/migration/documentation/swift-6-concurrency-migration-guide/dataracesafety/)
and [run-to-completion statechart semantics](https://www.w3.org/TR/scxml/).

Geometry reuse is a separate, unimplemented extension: four retained images
near this interruption passed both a full fit (1.5–2s) and checks against the
previous fixed anchor (13–19ms). The exact failed standby image was not retained
by that path, so this does not reproduce its rejection. Reuse must retain exact
camera/setup identity, unmodified baseline, fresh hand/target evidence and
movement/occlusion rejection; an old successful fit by itself grants no light.


## Offline-first lifecycle consolidation assessment (November 29)

Three independent read-only reviews support replacing the remaining native
guidance lifecycle flags with one explicit coordinator before further iterative
physical debugging. This is an assessed proposal, not an implemented full
replacement. Source rollback points are pushed: installed native `ccc18c6b`,
latest bounded repair `38fe268`, unchanged host `127d013c`. Git does not back up
ignored recordings or the installed bundle; preserve their manifests and exact
rollback artifacts separately before structural implementation.

Scope is the full guidance lifecycle: intent, phase, operation identity, request
revision and effects. Commit transitions before dispatching callbacks. Keep game
rules, recognition, optical algorithms, host command ownership and firmware
protection at their existing boundaries. Initially preserve thresholds/protocol;
do not combine this migration with geometry reuse or new motion policies.

Use one implementation/integration owner, plus independent owners for event
contract review, native event-order tests, recorded image regressions, host and
cross-language acceptance, and adversarial integration review. Agents may design
and implement tests concurrently; bound heavy builds/image replay on this Mac.
Run final combined acceptance against a single immutable candidate, not just
separate agent branches.

Recorded frames exercise perception. Existing full recording replay is chiefly
vision-to-recorder replay; it does not substitute for a whole guidance-controller
harness. Normalize recorded controller events and supplement them with fake-clock
reordering, delayed/duplicate/lost completions, stalled I/O and cancellation.
Check invariants after every event and test eventual progress as well as valid
stops. Compare intended behavior with baseline; do not preserve known bugs merely
for trace equality. Missing evidence remains uncovered, not a passing case.

After offline acceptance, batch physical acceptance: alignment, pending O15
acquisition and click, sustained hold through multiple geometry renewals,
placement/hand withdrawal and next move, applicable edge interaction, pause/resume
and final actual full-OFF receipt. A controller-only refactor does not inherently
require recalibration. Longer representative operation remains necessary to assess
intermittent real camera/USB/OS behavior; recordings cannot show the new physical
trajectory produced by a different sequence of commands. Do not follow the stale
November24 NextPhysicalTestPlan as a current run card. Current state remains in
IntegrationChecklist: thirteen stones, O15 unplaced, paused and controller OFF.
