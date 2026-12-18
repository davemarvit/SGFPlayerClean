# Game decisions, AI, clocks and saved state

[Start here](README.md) · [Current status](../IntegrationChecklist.md)

Local recording, AI practice and online play share vision and Go models but have
different acceptance, timing and persistence owners. Check the selected play mode
before changing a clock, save or recovery policy.

## Mode boundaries

| Mode | Owner | Timing and authority |
|---|---|---|
| Local two-player recording | [GameRecorder.swift](../../Sources/GameRecorder.swift) | [LocalGameClock.swift](../../Sources/LocalGameClock.swift) coordinates pure [LocalClockEngine.swift](../../Sources/LocalClockEngine.swift) arithmetic, capture pauses and review. Supports several configured clock types. |
| AI practice | [PhysicalAI.swift](../../Sources/PhysicalAI.swift) | [PhysicalAITiming.swift](../../Sources/PhysicalAITiming.swift) measures elapsed practice time. It does not adjudicate time loss. |
| Online physical board | [PhysicalOnlineBoard.swift](../../Sources/PhysicalOnlineBoard.swift) | SGF Player/OGS retains server state and clock authority. Physical cleanup policy must not rewrite server clocks. |

Local uncertain chronology and review are handled by
[MoveObservationHistory.swift](../../Sources/MoveObservationHistory.swift),
[LocalMoveEvidence.swift](../../Sources/LocalMoveEvidence.swift),
[DeferredMoveHistory.swift](../../Sources/DeferredMoveHistory.swift) and
[ReviewHistoryCoordinator.swift](../../Sources/ReviewHistoryCoordinator.swift).
Do not replace their evidence with whichever frame arrived last or recompute
recorded turn times simply because a stone's location is resolved later.

## AI lifecycle and fast testing

`PhysicalAI` phases are idle, checking, human, thinking, placing, paused, finished
and failed. An AI answer is checked and committed to legal history before the
human physically mirrors it. `pendingPlacement` records that physical work;
`referenceCells` preserves the pre-placement recognition reference.

Fast test mode uses eight visits, no HumanSL and a retained warm KataGo worker.
It preserves normal strength/rank settings and changes thinking time, not camera
clearance or move confirmation. Mode changes are allowed before a game or while
paused/finished/failed. Installed [idle reuse](../FastTestIdleReuse.md) retains only
completed idle test workers across ordinary pause/resume, with cancellation and
asset revalidation guards. Active work, faults and shutdown invalidate the worker.
First-use latency includes startup; report cold and warm timings separately.

Sources: [PhysicalAI.swift](../../Sources/PhysicalAI.swift) (`TestWorker`,
`setFastTestMode`, `kataMove`), [KataGoEngine.swift](../../../SGFPlayerClean/Services/KataGoEngine.swift)
and [AIModels.swift](../../../SGFPlayerClean/Models/AIModels.swift).

## Accepted-transition diagnostic ownership

The separate native candidate [PhysicalAITransitionDiagnostic.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/native-transition-diagnostic-20261205/PhysicalGo/Sources/PhysicalAITransitionDiagnostic.swift>) distinguishes logical AI decisions from accepted physical placements. `PhysicalAI` updates its optional accepted-prefix lineage and last two acceptance records in the same authoritative `current.json` transaction. Current decision identity includes its original receipt time and accepted input prefix. Camera, explicit manual assertion and pass provenance remain distinct; clearing a pending flag on finish is not acceptance. Practice restore rotates existing diagnostic lineage durably; legacy metadata is not fabricated or written on load.

A pure serialized setter passes the committed value to `PhysicalGuidanceCoordinator`; request assembly includes it only for matching session/decision scope. This does not reconcile control state, read the driver or advance Request.sequence. Oversized optional annotation is omitted before publication under the unchanged packet cap, preserving callback/file/datagram agreement. The host [feedback_native_transition.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/host/Firmware/feedback_native_transition.py>) now seals exact raw request publications after gate admission, carries the original activation receipt into retained center data and checks the bounded White8→accepted8→Black9 stone/pass→pendingWhite10 linkage. Its result is diagnostic consistency, with exact source/current owner and original deadline fences; it does not recompute unavailable full history or grant motion, light or learning permission. Missing source remains unavailable. The separately qualified warm ledger does not yet supply a successor-origin consumer. Use the [current checklist](../IntegrationChecklist.md) for installation and qualification state, and the [producer plan](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/native-accepted-transition-publication-plan.md>) for actual acceptance/save/publication seams.

## AI play presentation

[PhysicalAIClockView.swift](</Users/Dave/SGFPlayerClean-worktrees/gameplay-ui-and-delivery/PhysicalGo/Sources/PhysicalAIClockView.swift>) displays the
same large two-clock layout used by local play, with You/KataGo labels and
Pause/Resume. Values and running-side emphasis read `PhysicalAITiming`; viewing,
resizing, switching sides or opening the large clock cannot change time or turn
ownership. `PhysicalAIMoveClick` supplies the separate AI first-light sound
preference; its test button only plays audio, and warning/clock-volume settings
do not override it. These controls are installed in 0.260; see
[AI clock layout](../AIPlayClockLayout.md) for offline and first-launch evidence.
Actual AirPod Pro 3 audibility remains to be checked with Dave present.

## Explicit pending White confirmation

`PhysicalAI` also owns a narrow attended fallback for an existing pending AI
White move, with the human playing Black and no captures. In camera-only mode,
the user can select **Confirm White placement…** and explicitly assert:
“White [coordinate] is placed; all other stones are unchanged.” This supplies a
human-confirmed expected-position baseline when camera occupancy or assignment
is uncertain. It does not edit history, add a move, replace the original AI
decision time or ask the engine again.

The action requires current clear, aligned camera-presentation evidence and an
explicit physical-power-OFF assertion for this same game. Disabled guidance or
an absent controller is insufficient. The dialog token binds the exact pending
game/history/decision, phase, orientation, camera context/epoch and OFF assertion;
final evidence cannot predate the dialog. A newer safety frame awaiting board
analysis temporarily withholds confirmation without dismissing the dialog.
Existing `PhysicalBoardTransitionEvidence` changed/challenge sets still reject
positive contradictions, displaced/spanning stones and independently visible
objects at expected-empty points. Unresolved assignment alone does not veto an
explicit human assertion. Ordinary automatic recognition is unchanged.

`Snapshot.manualPlacementReceipts` stores the assertion kind, scoped identities
and actual confirmation time. `VerifiedPosition.manualOrigins` preserves human
or mixed provenance through later camera transitions and reload. Raw readings,
confidence, geometry and reference pixels are not relabeled as camera proof;
automatic occupied-reference learning still requires independent visual evidence.
A new camera context invalidates the active baseline while retaining audit
receipts. Physical-OFF authority itself is runtime-only: a paused restored game
with a receipt exposes the existing **Continue without laser** control for a new
explicit assertion, rather than restoring permission from disk.

Paused confirmation leaves clocks paused and unchanged. Active confirmation uses
the existing placement-completion event, with no additional side switch. The
next Black move still needs fresh, stable, legal camera evidence, followed by the
normal board check before the next AI request. `current.json` commits the receipt
and baseline atomically; a failed derived SGF export cannot erase an already
committed receipt or permit a duplicate confirmation. This remains a separate
provenance path from automatic camera acceptance and from controller OFF receipts.

Validate with `--ai-manual-placement-test`, including private model routing,
next-Black/engine-request counts, reload/OFF reassertion, dialog races, clock and
save-failure boundaries, independent-object negatives and reference-learning
negatives. Offline tests do not establish physical acceptance; root owns
installation and the attended confirmation of the actual pending stone.

## Clock events in AI practice

- Accepting a human move or receiving/committing the AI answer changes the side
  to play. AI decision receipt time is recorded before pointing begins.
- Laser dispatch, first visible light, final optical refinement, hand entry and
  a thermal acknowledgement do not switch clock ownership.
- A current scoped hard guidance fault pauses the game and clock. 0.260 also
  pauses on invalid/overlong transitions and unrecoverable own-game link loss.
  Classified transient camera/lease recovery remains separate; neither a new
  heartbeat nor a hardware recovery automatically resumes a paused game.
- Captures of two or more stones pause elapsed practice time until the played
  stone and complete capture cleanup are physically verified. A single-stone
  capture keeps the clock running under the accepted AI-practice policy.
- Partial removal, uncertainty or a dark receipt cannot finish cleanup. Pause
  freezes elapsed time; restart restores accumulated time without charging app
  downtime.

The capture-indication ledger covers all legal captures, including single stones.
The placement laser can finish before the saved move is complete. Screen prompts
and camera-verified cleanup keep the same threshold for a clock pause. See [Markers](Markers.md).

## Rules and illegal input

[SGFPlayerEngine.moveRejection](../../../SGFPlayerClean/Models/SGFPlayerEngine.swift)
distinguishes occupied/outside, suicide, ko and superko. It uses
`GoRulePolicy` in [OGSModels.swift](../../../SGFPlayerClean/Models/OGSModels.swift).
Recorded/server-confirmed history remains replayable; legality checks apply to
new input. Do not rewrite history to make a current camera observation legal.

At this guide's code review, Physical AI settings expose Japanese and Chinese.
The current local policy maps those names to simple ko and no self-capture;
Chinese-OGS/Chinese-KGS map to positional superko. This describes the code, not a
claim that all events using the word “Chinese” have identical rules. Consult the
actual active settings/overrides before presenting an illegal-move explanation.

`PhysicalMoveInference` in [PhysicalOnlineBoard.swift](../../Sources/PhysicalOnlineBoard.swift)
infers one added stone with optional partial capture removal; it rejects
no-liberty placements before returning a candidate. Therefore a physical suicide
used to become a generic mismatch before the AI controller reached its specific
legality message. The separate installed `PhysicalIllegalMoveWarning` diagnostic
now evaluates stable qualified illegal additions without broadening legal move
acceptance. It supplies screen reasons/removal/restoration marks only. A distinct
illegal-move laser pattern is still a proposal; ambiguous vision is not illegality.

## Persistence and recovery

| Data | Location/owner |
|---|---|
| AI snapshot | `~/Library/Application Support/Physical Go/AI Games/current.json`; authoritative `PhysicalAI.Snapshot`. The UUID SGF is a derived export. |
| AI recognition trace | `AI Games/recognition-trace.json`; diagnostic, not legal history. |
| Local recordings | `~/Library/Application Support/Physical Go/Recordings/`; SGF and matching clock/review/pending sidecars. |
| Last local session | Explicit `PhysicalGo.lastLocalGame` preference via [LastLocalGame.swift](../../Sources/LastLocalGame.swift), not “newest SGF”. |
| Online bridge | `~/Library/Application Support/Physical Go/Online Bridge/`; `state.json`, `move.json`, timing/decision diagnostics. |

[RecordingStore.swift](../../Sources/RecordingStore.swift) validates sidecars
against the accepted SGF signature. A failed sidecar load blocks writes to
preserve the originals. [RecordingStorage.swift](../../Sources/RecordingStorage.swift)
orders background writes and stops dependent writes on failure. Ordinary atomic
file replacement is not a multi-file crash transaction.

AI saves predating capture-indication context do not gain prisoner markers from
stale history. When the real board is cleared, preserve the old game and clocks
and explicitly establish the intended new or restored game.

## Reversible practice positions

Introduced in 0.258 and retained in 0.260, four paused fast-mode positions use
[PhysicalAIPracticePosition.swift](../../Sources/PhysicalAIPracticePosition.swift)
and the ordinary AI Setup/Play controls. The loader stores an immutable original
snapshot backup, writes the new SGF before atomically replacing current.json, and
preserves fault requirements. Return checks identity, original bytes/hash and
current-file authority. Load/return stop retained workers and clear observations;
Resume still requires fresh physical-board verification. See
[practice controls and persistence](../PracticeTestPositions.md) and
[the current test plan](../NextPhysicalTestPlan.md). Test via
`--practice-positions-test`; saved practice context also affects rollback.

Fast-test worker reuse retains only completed idle work across ordinary pause;
active requests, faults and shutdown invalidate it. The combined recovery test
requires fresh post-human-move board evidence before expecting the next AI search.
Screen illegal feedback is diagnostic only and cannot change accepted history,
clocks or laser targets; exercise `--ai-illegal-move-test`.
