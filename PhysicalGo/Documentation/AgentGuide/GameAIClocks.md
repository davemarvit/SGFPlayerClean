# Game decisions, AI, clocks and saved state

[Start here](README.md) · [Current status](../IntegrationChecklist.md)

Local recording, AI practice and online play share vision and Go models but have
different acceptance, timing and persistence owners. Check the selected play mode
before changing a clock, save or recovery policy.

## Recognizing a move from a verified position

Use the last physically verified position and the color to play as the starting
point. For an engine or server move the coordinate is also known. A credible
stone of the other color is a discrepancy to resolve. An unsupported color label
at an unchanged empty intersection cannot supply a move. An intersection
keeps its recorded state while its current reading is unclear and there is no
credible evidence of a change there. For example, a centered new Black stone at
B6 can be accepted while glare obscures a neighboring intersection that was
verified empty. A second disk at that neighbor, a displaced stone or an observed
removal challenges that intersection and must be reconciled with the move.

Require current evidence for the played intersection, for physical placement of
an engine or online move, and for required capture cleanup. A logical move in
the game history can still be awaiting physical placement. Keep raw readings,
inferred continuity and explicit player confirmations distinguishable. Recheck
the camera pose and position when the board or camera has moved.

In local recording, a synchronized position and a current clear-hand observation
allow scattered unreadable empty intersections to keep their history. Multiple
new readings in a substantially obscured view can still leave move order open.
The recorder keeps the sightings until the order can be established. Older
journals with no hand measurement use their original visibility checks.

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
Physical play waits for KataGo’s version response before submitting the first
search to a process. Startup has a 180-second deadline and the subsequent search
has a 90-second deadline. The retained fast-test worker reuses readiness only
for the same process and configuration. Startup and search have separate trace
events. During either stage, the elapsed practice clock follows the existing
turn and pause rules. Scoring and review workers keep their existing behavior.

Sources: [PhysicalAI.swift](../../Sources/PhysicalAI.swift) (`TestWorker`,
`setFastTestMode`, `kataMove`), [KataGoEngine.swift](../../../SGFPlayerClean/Services/KataGoEngine.swift)
and [AIModels.swift](../../../SGFPlayerClean/Models/AIModels.swift).

## AI play presentation

[PhysicalAIClockView.swift](../../Sources/PhysicalAIClockView.swift) displays the
same large two-clock layout used by local play, with You/KataGo labels and
Pause/Resume. Values and running-side emphasis read `PhysicalAITiming`; viewing,
resizing, switching sides or opening the large clock cannot change time or turn
ownership. `PhysicalAIMoveClick` supplies the separate AI first-light sound
preference; its test button only plays audio, and warning/clock-volume settings
do not override it. These controls are installed in 0.260; see
[AI clock layout](../AIPlayClockLayout.md) for offline and first-launch evidence.
Actual AirPod Pro 3 audibility remains to be checked with Dave present.

## Known pending White camera evidence

In camera-only play with the human as Black, `KnownPendingWhiteEvidence` can
verify the recorded White move using a fresh high-confidence reading and a
White surface at that crossing. An UNKNOWN color score can be resolved by a
transient same-session, same-context accepted image showing the exact crossing
empty. The current image must show a White dome and a changed local patch with
at least four unchanged neighboring patches in agreement, or the available
corner neighbors. `OpticalTargetWitness` supplies that crossing's effective
optical value, recorded in `freshOpticalTargetPoints`. The raw classification
and its confidence remain available for diagnostics.

For a pending White capture whose earlier image is unavailable, a same-context
verified prior empty label permits a current-image check for a White dome and a
centered rim. A visible printed rail defeats this check. The same current
dome and rim can resolve a false empty or uncertain reading on an established
White crossing when the verified label agrees. The capture path borrows only
previously verified unchanged labels. Every prisoner needs current positive
empty evidence for the matching position, including prisoners already marked
removed. A capture placement that depends on optical neighbor fallback must
reach the matching board before the controller can accept a Black reply.

The three-frame witness window and the usual hand, camera and dark-frame
requirements apply to both paths. Manual corrections, competing objects and
unsupported assignment continue to block camera reconciliation. Successful
target verification records `VerifiedPosition.historyReason` with camera
provenance. Explicit manual placement confirmation remains limited to
noncapturing White moves and has its own receipt.

A verified board or move may retain one immutable grayscale frame and its
analysis calibration for the next physical transition. Later unsupported White readings at expected
empty cells may retain their historical labels only when registered patches
match that fixed frame and current object evidence does not contradict them.
The retained cells are not fresh Empty witnesses. This supports the following
Black move and board check without teaching glare to the camera/reference model.
Weak White-only quarantine reasons may retire with scoped empty/appearance
proof; independently corroborated objects remain sticky through UNKNOWN.

Appearance evidence is bound to the admitted frame, camera context and grid
pose. Manual confirmation also requires physical-OFF authority. Following a
stream interruption, the app must requalify the same pose and board before it
can use the earlier image. A changed camera context invalidates that image. Pixels are never restored from
saved receipt metadata. Restored same-context verified history can re-earn a new
anchor only through a normal three-witness board check using current positive
exposed-board evidence and a new explicit physical-OFF assertion. A new Black
beside unreadable old empty cells may additionally use a centered, independently
visible current outline, changed candidate appearance and individually matching
neighbor patches; this leaves the generic outline threshold unchanged. The model supplies them only from the admitted worker
analysis, not from a stale preview or the illuminated raw fallback. Validate via
`--ai-history-continuation-test` and `--known-pending-white-evidence-test`, plus
actual saved-image composed and adversarial review before release.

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
explicit human assertion. Other automatic recognition paths remain unchanged.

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
It is separate from the threshold for a clock pause. See [Markers](Markers.md).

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
