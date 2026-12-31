# Camera, hand clearance and stone recognition

[Start here](README.md) · [Current status](../IntegrationChecklist.md)

## Stationary board alignment and stone layout

Board alignment locates the physical grid relative to the camera and pointer.
Stone layout records occupancy. A pending stationary cue uses a fixed original
scene. StationaryAlignmentWindow checks full rim coverage at five-second
intervals and expires after 30 seconds from the last verified capture. The
current two-axis displacement check remains independent. A lost redundant
side can defer full confirmation. A lost axis cannot establish a usable view.

A missed Vision reading with independently intact outline, surface and dot
can produce a supplemental surfaceHold comparison. The driver rechecks the
original optical proof and the current primary. This can support an existing
stationary light only. The hand remains unknown. Neither a move nor a hand
withdrawal can be inferred. The witness requires primary evidence. Hardware
expiry, motor authority and thermal checks are unchanged.

## Stationary Vision scheduling

A verified stationary placement can supply the camera worker with the driver’s
existing paired observation cutoff through the current ticket. When a prior
exposure shortens the early Vision job, allow at most 10 ms of additional
collection, ending at least 10 ms before both observation cutoffs. Keep the
100 ms inference limit and the current frame’s own 230 ms scheduling bound.
The ordinary path is unchanged without a qualifying cutoff. This only schedules
the same image’s job. It supplies no hand verdict, light permission or evidence
of controller receipt. Independent deadlines, obstruction, alignment and
publication checks still apply. The pose trace records the shorter ordinary
budget and whether the stationary cutoff was absent, limiting or used.


The app owns the selected AVFoundation camera. The pointer consumes app-published
pixels; starting another camera client can inspect the wrong feed or disturb the
active stream. Device identity, board geometry and laser calibration are separate
things to verify after equipment moves. The current AUSDOM camera ID is
`0x11000000bda0567`, normally 1920×1080. Verify it for each new acquisition.
Desktop screenshots are not board-camera evidence and require advance notice to
Dave because confidential information may be visible.

## Vision device selection

BoardHandDetector selects the CPU main stage when available. The previous GPU
selection still made Neural Engine requests and could stall alongside unrelated
clients. Each exposure still uses one Vision request with the same four-hand
capacity, joint cutoff, geometry and original absolute deadline. Warmup uses
the same selection. If a device lacks CPU support the previous GPU preference
applies. Failed or unavailable results leave hands unknown. Compare the full
distribution of pose times and the number of timely verdicts under ordinary
workloads. Check hand entry and withdrawal on recorded images and live play.

## Stationary camera delivery and supervision

The supervisor needs a current native safety verdict. It does not need to
receive image pixels. In a stationary scope, CameraProcessingCadence can
select one intermediate exposure after half a primary interval when the
worker is idle. CameraSafetyLane submits that exposure once for ordinary
analysis with its original timestamps, Vision, scene, hand and scope checks.
The broker sends only safety metadata for this refresh. The regular image
schedule stays in place. A delayed Vision result cannot be promoted to clear.

LaserLiveExchange records the primary verdict for the independent witness.
A stationary renewal can carry a pending Vision result or a cue-specific
reference. The monitor must not infer an ordinary verdict from that channel.

During an already confirmed elapsed hold, the attended monitor can poll
again if an otherwise valid clear record has aged out. The wait ends at
the earliest original light, request, status or camera wait deadline. No
wait can issue a command, grant light or make an old exposure fresh.
Each retry checks the guards, game and controller again. Retain witnessWait
and witnessResumed times separately from actual light transitions. Validate
retirement before following a supervised dark recovery. Terminal errors,
watchdog loss and operator stops remain independent.

## Scene clearance and approach timing

When a primary clear result reaches analysis but appears to miss delivery, correlate the stream epoch and frame ID across `camera_direct_safety_ready`, `camera_safety_applied` and `laser_safety_live_handoff`. With tracing enabled, `laser_primary_refusal` reports the rejecting stage and reason. Capture checks can run again before and after control. A capture rejection and a control rejection with `capture_scope` on one exposure describe the same refusal. Broker epochs, duplicates and older offers are recorded after unlocking. Check trace loss and broker replacement before inferring anything from a missing event. None of these records can authorize light or extend a wait.

For an established stationary cue, start in `CameraSafetyLane.boundInput`.
A nominated reference must be the original qualified exposure for the same
placement, revision and stream. If it is still being prepared, the primary
analysis worker can join that nomination once for up to 6 ms. Missing, stale
or replaced evidence cannot authorize light. Check scope again at publication.

`StationaryBoardEdges.boardEdges` treats rim and sparse tiles as locations
to investigate. For a disputed margin, inspect the wood directly inward
and both flanks against the fixed reference. A loss in the center cannot
be averaged away by strong detail on the sides. Positive support admits
review only. `CameraAnalysisPipeline` still needs current Vision, outline,
entry, strip, lighting, calibration and independent rim evidence. A missing
view, hidden detail or a displaced contour with a replaced region can
still withhold clearance. Never update the reference from this review.

During approach, `CameraProcessingCadence.advanceApproach` can move the next
primary forward using an available fresh exposure when a late primary missed
its optional slot. This consumes the slot. It never extends a deadline.
Distinguish native handoff, driver wake, camera expiry, controller OFF and
placement reconfirmation in the evidence.

## Stationary scene check in Build 368

[StationaryScene](../../Sources/StationaryScene.swift) compares a fresh camera exposure to a frozen reference without reading stone labels. [StationaryRim](../../Sources/StationaryRim.swift) measures the displacement of the outer wood edges independently of the tiled difference. Require distributed support on two adjacent sides and check all supported sides. The fixed camera, rigid 19-line board and unchanged setup are prerequisites. A missing reference, a changed scene, unavailable geometry or unresolved hand withholds clearance. A failed hold cannot realign itself.

The placement observer stores geometry separately from the raw board audit. Only the original host-nominated exposure can seed a lit comparison. The disconnected timing test uses a qualified dark reference instead. No reference changes camera age, supplies hand or dot evidence or confirms a move. Full recognition continues on its usual worker. See camera-recognition-shadow and supplemental-camera-safety tests and the current shared checklist.

## Placement comparisons in Build 367

[CameraRecognitionShadow.Placement](../../Sources/CameraRecognitionShadow.swift) observes the same pixels after the direct result is sent. [ExperimentModel](../../Sources/ExperimentModel.swift) binds the current game, pending point, sequence and calibration. The dark thinking-turn audit may transfer its one verified baseline on a matching transition. During acquisition the host must name the exact optical frame. A dark appearance sample and a verified optical image are distinct from a full board match. Retain the original capture clocks and require CameraBoardAudit before labeling an image board-verified. The frozen image and tile score never grant safety, confirm a move, change clocks or suppress recognition.

The stationary direct worker reports an unresolved fit immediately when current landmarks disagree. Full recognition continues independently. A later exposure must requalify. Exercise the two optical callback orders, expiry, interruption and refresh with the camera-recognition-shadow suite. See the shared checklist for installation and physical evidence.

## Offline background audit experiment

[CameraAuditSchedule](../../Sources/CameraAuditSchedule.swift) is exercised only by offline tests. The schedule holds one accepted comparison image. Ten quiet seconds on a human or AI turn make a full check due. The verified comparison image and the empty-board calibration reference have different purposes. A cancelled check cannot replace either one. A move, reach, changed camera, guidance request or other event must reach the owner before a queued publication. Resume against the retained comparison only when the foreground owner resolves the event in the same context. A different context requires fresh verification.

The worker checks for cancellation at detector stage boundaries and during a scan. Camera delivery, safety, recognition and incident recording remain on their existing paths. No audit is a camera safety verdict. Run the five `--camera-audit-*` suites listed by `python3 -B PhysicalGo/build.py --list-tests`. Run `--camera-raw-cache-test` optimized for the real capture deadline. See the shared roadmap under PG-W05-C5 for the integration boundary.

[Paired replay](../../Tests/CameraCadenceReplay/README.md) runs the candidate alongside the normal camera pipeline. Only the test attaches the optional observer after direct publication. A due audit can share a matching, already requested full reading. Scheduling without an existing job uses the cancellable worker. Keep every normal reading and compare a proposed deferral with its eventual raw result. Count contradictions and unresolved proposals even if the decision later reverts to foreground. Run `--camera-recorded-demand-test` to compare the recorder with a deliberately broken policy and a guarded simulation. The recorded signatures used in that simulation are unknown at scheduling time.

Global brightness and grid motion can coincide with a local change. Evaluate the remaining signal at every crossing. Treat uncertain motion as a reason to check alignment. Keep the accepted reference until a fresh full reading agrees. The exploratory scores have no authority to skip recognition, alter calibration or authorize guidance.

## Pending Black placement beside a weak crossing

In `PhysicalAI.consume`, a pending Black placement can supply the current aligned dark image to `PhysicalBoardTransitionEvidence.reconcile`. For a single strong addition beside a weak, previously empty crossing, `exposedBesideBlack` checks both centers, exposed wood and three printed arms away from the new stone. At a noncorner edge with the stone one line inward, check both halves of the perimeter line on one alignment and wood outside the grid. Sparse reference votes require all six line samples and nearly unchanged brightness. Success appears in `freshEmptyPlacementNeighbors`.

When thickness or perspective hides the crossing, inspect `edgeProfiles`. A stone on the edge should change a strip outside the line. The check samples 15 small patches there. Dark, bright, clipped or mixed exterior evidence blocks fallback to the old empty label. Wood alone cannot resolve an occlusion. The `inwardBlack` profile also requires a dark silhouette widening from the edge, spanning the gap and extending beyond the inner crossing. To resolve the assignment, a separate current strong Black reading and a fitted outline must favor the inward intersection over every rival. Inspect `projectedEmptyNeighbors` for that result. An uncertain target still waits.

The raw readings and offsets remain available. A competing stone, contradictory outline, covered view, unresolved prior challenge or another unresolved neighbor still blocks acceptance. This comparison has no authority to indicate a target, clear a hand, accept captures or advance a move by itself.

## Setup reset

The Setup screen offers Continue with recalibration, New game with a new setup,
and New game with the same setup through **Reset calibration or prepare a new
game…**. A full reset needs an idle bridge and a paused game. It keeps historical
files and selects a new generation of the active calibration stores. The
occupied continuation path finds the new printed grid with stones in place.
Both use [wooden board outline measurement](../WoodenBoardPerimeter.md) before
gameplay gets fresh qualified frames. When preparing either empty-board game,
the app saves a reference automatically after verifying empty, hand-clear frames.

## How game history guides ordinary recognition

Use the last camera-verified position, the legal move history and the side to play as the starting point for each observation. A new move needs fresh evidence of a stone of the expected color at a legal intersection. A capture also needs evidence that each prisoner left the board. Previously verified intersections outside that change can retain their labels through an uncertain reading.

In ordinary play, a pending White target on an interior crossing can qualify through agreeing ordinary contours and an independently measured rim at that crossing. The current image must also show a White dome and exclude neighboring ownership. A shared offset from neighboring White stones is still required when the target relies on the local alignment path.

A credible contradiction opens a local question. Keep it open while a physical change remains plausible. A later uncertain score alone cannot settle it. For an established empty intersection, clear the question when fresh, unobstructed frames repeatedly show the same exposed grid and wood at that intersection, with the camera and grid still aligned to the verified view. Reject that evidence when an object covers the crossing, the stone could belong to a neighbor, or a manual correction affects it. Apply the same rule across engine search, placement and ordinary play. F6 during the Q9 turn exposed a gap in 0.287.

The app can resolve a challenged crossing without a prior comparison image when fresh frames show two exposed grid lines and both the saved physical position and expected board mark the crossing empty in the same verified camera context. Recovery is local to that crossing. During pending placement the existing camera-only dark authority still applies, and the target needs independent placement evidence before the move or a reply can be accepted. A required prisoner observation cannot use exposed-grid recovery. A local contradiction from a current footprint, optical body, alias, manual edit, or comparable prior image remains a blocker.

Recognition traces record whether a prior image comparison was available, which recovery scope applied, and which crossings were proposed, qualified, and restored. A qualified crossing still needs the normal sequence of distinct frames before restoration.

For a new stone beside other stones, check both the location of the new stone and any genuinely competing intersection. Compare the current and verified camera patches when available. An uncertain neighboring label should block placement only while there is a plausible alternative location or another physical change. Exercise this rule with a centered stone, a stone between crossings, an actual extra stone and an absent target. Log the specific neighbor and the evidence that decided the move.

## Follow an observation

1. [CameraCapture.swift](../../Sources/CameraCapture.swift) configures the selected
   device, delivers advancing frames and handles bounded recovery. Preview
   visibility alone does not prove that a consumer received a fresh frame.
2. [CameraFrameTimestamp.swift](../../Sources/CameraFrameTimestamp.swift) converts
   a valid camera presentation time to host uptime. A delayed capture remains old;
   it is not relabelled with its arrival time. Callback time is an explicit fallback.
3. [ExperimentModel.swift](../../Sources/ExperimentModel.swift) supplies current
   calibration, reference, expected position and revision to the analysis worker.
4. [CameraAnalysisPipeline.swift](../../Sources/CameraAnalysisPipeline.swift)
   evaluates alignment, exposure, hand evidence, occupancy and tracking. Its early
   safety callback and final result must belong to the same current authority.
   The worker publishes paired broker evidence through an immutable frame ticket;
   model/reference/session changes revoke its consumer-visible stream epoch.
   Final main completion also checks that epoch before applying game evidence.
5. The selected game controller consumes admitted observations. AI evidence is
   additionally gated by the laser's verified darkness and camera watermark.

| Concern | Sources to inspect |
|---|---|
| Grid finding/tracking | [AutoGridDetector.swift](../../Sources/AutoGridDetector.swift), [BoardAlignmentGate.swift](../../Sources/BoardAlignmentGate.swift) |
| Occupancy and stone shape | [BoardVision.swift](../../Sources/BoardVision.swift), [StoneGeometry.swift](../../Sources/StoneGeometry.swift), [BoardAppearanceDetector.swift](../../Sources/BoardAppearanceDetector.swift) |
| Hands and delayed clearance | [BoardHandDetector.swift](../../Sources/BoardHandDetector.swift), [HandOutlineTracker.swift](../../Sources/HandOutlineTracker.swift), [HandOutlineSampling.swift](../../Sources/HandOutlineSampling.swift), [HandMotionTiming.swift](../../Sources/HandMotionTiming.swift) |
| Glare/lighting/reference evidence | [KnownEmptyLighting.swift](../../Sources/KnownEmptyLighting.swift), [LightingCompensation.swift](../../Sources/LightingCompensation.swift), [OccupiedReference.swift](../../Sources/OccupiedReference.swift), [OccupiedStoneOutline.swift](../../Sources/OccupiedStoneOutline.swift) |
| Established stones and uncertain positions | [EstablishedStoneTracker.swift](../../Sources/EstablishedStoneTracker.swift), [PlacementAmbiguity.swift](../../Sources/PlacementAmbiguity.swift), [RetainedTurnPosition.swift](../../Sources/RetainedTurnPosition.swift) |
| Cadence and backlog | [CameraProcessingCadence.swift](../../Sources/CameraProcessingCadence.swift), [LatestAnalysisInput.swift](../../Sources/LatestAnalysisInput.swift) |

## The laser frame broker

[PhysicalLaserFrameBroker.swift](../../Sources/PhysicalLaserFrameBroker.swift)
publishes immutable PNG names and atomically replaces `frames/latest.json` under
`~/Library/Application Support/Physical Go/LaserBridge/`. It has one replaceable
pending image and retains at most four published PNGs. These transient images
support optical alignment and spot measurement; they are not the same as a saved
diagnostic recording or a saved game.

Each manifest includes camera ID/context, calibration, hand/alignment verdicts,
stream epoch, frame ID, capture/arrival times and timestamp source. Prepared image
bytes are cached by **epoch plus frame ID**. Frame ID alone can repeat after a
restart and must never pair old pixels with new metadata.

The host [FrameReader](</Users/dave/Personal/Fab Files/DYNAMIXEL Go Pointer/Firmware/bridge_frames.py>)
checks identity and capture/publication/arrival ages. A recent manifest write
cannot make an old image fresh. Hardware dark evidence additionally needs a
post-receipt watermark and a presentation flush; callback timestamps require an
explicit measured flush bound. See [Laser control](LaserControlCalibration.md).

### Printed grid verification for laser calibration

Managed new-game 19×19 AI setups with a saved empty reference check the
printed grid automatically on current, aligned camera-presentation frames
with clear hands and readable lighting. The fit uses bounded junction shifts,
held-out intersections and separate samples along all four outer rails.
[PrintedGridJunctions.swift](../../Sources/PrintedGridJunctions.swift)

Recognition and hand clearance keep the retained camera alignment, including
the saved empty reference and its wooden perimeter. The broker can publish the
more precise printed grid as `currentCalibration` for those same pixels. With
zero to three known stones, absent printed proof withholds broker alignment.
With four or more known stones, verified retained alignment remains available
when the printed lines are covered. The host still checks optical geometry.

In the sparse setup, **Check alignment** waits for a presentation frame captured
after the press. It verifies the same printed evidence the broker uses. Setup
identity and stored calibration files still belong to the setup lifecycle.

## Freshness and optional difference analysis

Installed 0.261 publishes `safety.json` separately from the image-backed manifest.
The paired host uses it only for clearance supervision; optical reads still need
their own matching fresh pixels. [The contract and tests](../CameraSafetyDelivery.md)
cover unknown/stale/malformed metadata, unsafe fallback and stalled image writes. Background execution and latest-only work do not
guarantee a fresh frame within 600 ms. [Current timing evidence and next steps](../CameraFreshnessReliability.md)
separate analysis, IO and handoff failures. Regional/frame-difference work remains
an offline optimization candidate; unchanged appearance cannot create fresh hand
clearance, new stone witnesses or optical target measurements.

The [worker publication candidate](../../Experiments/WorkerSafetyPublication/README.md)
removes the main callback from same-frame safety publication. Its transition table
and real-host late-write tests describe revocation. Capture delivery, latest-slot
draining and request heartbeat remain main-owned; this does not guarantee 600 ms
freshness during a sustained main stall. Check the integration register for release status.

## Stationary cue safety cadence candidate

The [capture gate](../../Sources/CameraProcessingCadence.swift) keeps the normal 10 Hz schedule. During an existing verified stationary AI cue, it can take one additional hardware presentation frame before the next full slot. This uses the camera's detached BGRA path and current feed-health checks. A repeated, unqualified or over-budget exposure leaves the previous evidence to expire on its original clocks.

The [direct worker](../../Sources/CameraAnalysisPipeline.swift) gives the extra exposure a short analysis budget and separate pixel and pose slots. It uses the established direct alignment, light and hand checks and defers occupancy fits to the primary lane. The control owner checks the exact hold revision and both clocks, and compares the crop from the same exposure. The [broker](../../Sources/PhysicalLaserFrameBroker.swift) sends `stationarySafety` on its own live channel with producer and revision. It serves the current hold only. Primary safety, file mirror, optical PNGs, hand clocks, full recognition and shadow keep their normal input schedule and original captures.

The stage trace records observed delegate and presentation cadence, capture-to-delegate age, detach and feed-health stages and submission route. Use `--supplemental-camera-safety-test` for a hardware-free fixture, overload and freshness check. The fixture uses an injected pose and synthetic arrival times. Check the integration record for deployment status and measured camera delivery.

## Optional native stage profiling

`CameraStageTiming` in [PhysicalLatencyTrace.swift](../../Sources/PhysicalLatencyTrace.swift)
adds bounded stage wall/thread-CPU records only with the stage flag and trace
output configured. It separates capture preparation, latest-input residence,
recognition and post-safety completion without changing clearance semantics.
[Activation, event identities and interpretation limits](../../Experiments/CameraStageTiming/README.md)
explain why wall-minus-thread-CPU is not automatically scheduler delay. Root owns
any app installation or live collection; offline test timings do not prove a fix.

## Fresh empty-crossing proof

The PG23 candidate preserves the detector's existing unmasked reference-wood and
both-rail proof in `BoardObservation.emptyCrossingEvidence`. A heuristic score
below0.8 is not by itself a competing stone when that exact current-image proof
survives. Only the AI expected-empty neighbor veto consumes this receipt; it does
not authorize a move, capture, hand clearance or laser target.

`CameraAnalysisPipeline.Input.originalCaptureUptime` comes directly from the
capture, never the worker's tracking/processing-time fallback. Receipts bind the
immutable image/reference UUIDs, time, point and exact reading. Label replacement,
manual correction and tracker reassignment invalidate them. Geometry conflicts
and hand/lighting gates still prohibit their use. The trace key
`freshEmptyPlacementNeighbors` identifies the narrow exemption.

See [the candidate, negative controls and verification limits](../FreshEmptyEvidenceInvestigation.md).
Installation/physical validation status remains in the integration checklist.

## Expected position is useful context, not fresh evidence

Expected stones help tracking, but must not manufacture a newly placed stone or
erase uncertainty. `PhysicalAI.referenceCells` can describe the physical position
before an unplaced AI move even though the logical board already contains that
move and its captures. Preserve this distinction when optimizing recognition.

`ExperimentModel.recoveryExpected` excludes ended AI games from cleared-board
recovery while retaining expectations for unfinished/paused games. A historical
game is not automatically a valid setup constraint after the physical board is
cleared. Preserve the old save; do not repair setup by deleting game history.

## C07 · A hand appears to remain after two edge stones are removed

The frozen view can contain two dark stones whose projected outline crosses the measured wood edge. After removal, the exposed grid looks like a connected change entering the board. In the broad search for a lost hand, `HandOutlineTracker` checks for one narrow, two-lobed prior footprint at the tracked edge. The footprint only selects a region to examine. The registered empty-board reference, visible rim texture, wood color, both printed lines and the stroke between them must agree. An active track also treats a substantial relative drop in brightness over an already dark stone as possible foreground, so dark fabric can retain the crossing. If dark fabric blends into the stone, a continuous dark surface crossing the rim can still inhibit clearance. This requires newly dark pixels outside the board and a change inside. This inhibition drops the old motion fit.

“Confirming exposed grid after stone removal” still inhibits play. Two consistent observations must have advancing camera times, the same reference and geometry, reliable empty hand detections and no competing solid crossing. A duplicate adds no evidence. Movement, another hand or a changed reference interrupts confirmation. “Exposed grid and rim verified after stone removal” refreshes the background and retains the first qualifying observation for existing clock estimation. Board acceptance runs independently. No timeout or stillness rule grants clearance.

For a recurrence preserve both rotating hand-clearance stall snapshots, their camera timestamps and the original empty-board calibration. Check the current and frozen edges, reference availability, lighting, pose reliability and other crossings, including on distant edges. Replay with and without the reference. Use `--hand-outline-test`, `--hand-stone-pipeline-test`, `--hand-clock-test` and the recorded R13, A18 and A19 controls. A different stone arrangement or an obscured rim may still require waiting for a clear view.

## C08 and C09 · A missed fingertip or a lingering shadow

The follow-up after the build 331 trial uses a smaller color change as supporting evidence only within 0.45 cells of the measured wood edge. The ordinary mask still needs a solid crossing. The learned-color search and its fallback stay unchanged. When a moderate-contrast patch disagrees with the frozen background during a broad brightening, the independent reference can verify it. Require all 25 samples, no unexplained samples, a brighter mean and closely matching light levels and texture. All other rejection checks and both fresh observations remain mandatory. A stored outline can still take time to clear. See the [330 and 331 replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/rim331/Result.md>) and consult the checklist for installation status.

A stationary finger can have no recognized joints. At the calibrated wood edge a diagonal outline can lose one corner of its three-by-three neighborhood. The center, all four direct neighbors and three corners still have to be present. Away from that edge all nine samples are required. The broad search after losing a learned hand color also keeps all nine, since a diagonal fringe can join the previous two-stone outline to a shadow. When a shadow joins a finger, check the solid crossing near the last entry. The center of the combined shape can jump several cells.

A broad change after a shadow lifts can persist in the frozen comparison. The tracker checks independently registered wood along the affected rim, then overlapping half-cell patches across the unmasked board. Darkening, new stone-like patches, lost edges, insufficient coverage, unexplained color and flat strips can reject that explanation. “Confirming board texture after lighting change” still blocks play. Two consistent observations with fresh camera timestamps, reliable empty poses, the same reference and no learned hand appearance can verify the new background. No clock press is inferred. Silence, a long hold and stillness alone carry no clearance authority.

Preserve the original frames, timestamps, reference and both rotating checkpoints. Compare the safety callback with the complete analysis. Run the hand outline and photographed pipeline tests and the [December 15 replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/hand-recovery/Result.md>). For a missing cue after clearance, also check the [guidance sequence](LaserControlCalibration.md#l12--return-after-an-empty-hand-withdrawal).

### New image-only entry at the edge

[HandOutlineTracker](../../Sources/HandOutlineTracker.swift) uses the same footprint test for the unmasked stationary comparison and for starting an outline without a positive hand pose. First require a connected solid crossing of the physical wooden perimeter. From its inside samples follow the original foreground on the wood, before erosion or gap filling. A low-contrast wrist can have a thin solid core yet connect to a much larger hand. Only the connected area, strong changes and depth on the wood count. Do not join two interior patches through the table. A reach across the blank margin can qualify while the outermost printed line is still visible.

For a new track with reliable empty Vision, distinguish an obscured outline from a dark color sample. [HandOutlineSampling](../../Sources/HandOutlineSampling.swift) retains measured brightness separately when the color of a dark patch is unreliable. The ordinary sampler's outlineDark data stays separate from stationary visibility. The original sample stays invalid. An unavailable brightness reading, lost strong contrast or mixed channel movement disqualifies the shadow. Count distinct centers with intact outlines within the same connected change. Bound both the proportion of uncertain samples and their distance from supporting edges. The smooth texture fit requires valid observations throughout the change. A lighting decision freezes the reference. It cannot dismiss a crossing while Vision is pending.

Keep this test out of active tracking, pose recognition and exit confirmation. A negative crossing result alone cannot establish clearance or permit illumination. To reproduce the acceptance examples see [the delayed Vision replay](../../Tests/DelayedVision/README.md). Check the full sequence for learning a changing reference, late re-entry after a shadow lifts, and early withdrawal.

## Evidence to collect for a failure

Use the [diagnostic pause procedure](Troubleshooting.md#first-response-to-a-reported-malfunction)
first. Record the selected camera ID, calibration/context, stream epoch, frame IDs,
timestamps, hand/alignment flags, uncertain cells and logical/physical expected
positions. Preserve the frame before the event, the event and clearance/recovery.
The guide does not infer a cause from a generic “stale camera” error alone.

Targeted suites include `--hand-outline-test`, `--hand-stall-storage-test`,
`--latest-analysis-input-test`, `--broker-epoch-test`, `--recovery-lifecycle-test`
and incident-specific fixture suites in [test_suites.py](../../scripts/test_suites.py).
Use the recording that reproduced the defect rather than a visually similar
unrelated image. Offline clearance success still requires a live hand/stone test.

## Expected appearance at individual intersections

The detector already compares local patches with an empty reference. The separate
`StoneAppearanceModel` learns empty/black/white feature ranges from confirmed
calibration photos and is currently an inspector, not a live recognition input.
See the [offline appearance study](https://github.com/davemarvit/SGFPlayerClean/blob/8212400/PhysicalGo/Experiments/IntersectionAppearance/README.md)
for the capability map, historical findings, November 4 archive coverage audit
and proposed provenance/occlusion requirements. Historical gains do not establish
hand clearance: the earlier offline proposal also resolved an occluded example
to empty. Keep setup-specific references and unknown visibility explicit.

The [proposed confidence contract](https://github.com/davemarvit/SGFPlayerClean/blob/8212400/PhysicalGo/Experiments/IntersectionAppearance/README.md#confidence-contract-for-downstream-combination)
includes raw per-class support, graded confidence with explicit calibration
status, selected-class confidence and abstention reasons. Visibility/context
quality and shared-image/reference provenance remain separate for downstream
combination. The example is documentation only; no classifier is activated.

## Parallax, stone-set profiles and spatial assignment

The November16 [parallax study](../OfflineHandParallax-2026-11-16.md) is offline;
board-plane alignment does not itself compensate raised-stone height. A fitted
center can also be biased relative to the visible body, independently of physical
parallax. November23 native replay identified a White brightness mask favoring
its upper region. Correct color confidence is not intersection confidence.

The current checklist tracks the narrow assignment guard and staged app. It
blocks new/pending stone assignments when adjacent expected-empty crossings lack
fresh clear evidence, preventing old empty labels from resolving new ambiguity.
The preserved wrongly assigned White and legitimate White are regression inputs.

Hosted named profiles are documented in [StoneSetProfiles.md](../StoneSetProfiles.md).
The controls were installed in 0.258 and remain in 0.260. They store names and
optional per-color thickness without changing recognition. Optical correction
and independent-setup validation remain separate, unimplemented capabilities.

Separate, explicitly unvalidated optical work is in the application repository's
`codex/stone-set-profile-study` (Experiments/StoneSetCalibration and WhiteCentering)
and `codex/stone-set-profiles` (Experiments/StoneSetProfiles) branches. Named sets
separate optional measured thickness from estimator-specific optical candidates.
Camera/grid geometry belongs to the setup. Row-pitch units require their original
board-spacing identity; millimetres require a physical scale. Selection is not
runtime activation. Follow the independent review and retain failed geometry
hypotheses and negative controls rather than calling a low fit residual physical
thickness or portability evidence.

The exact White-vote diagnosis and independent full-search reproduction are on
[`codex/white-vote-mask-diagnostic` at e6a6e85](https://github.com/davemarvit/SGFPlayerClean/blob/e6a6e85/PhysicalGo/Experiments/WhiteVoteDiagnostic/IndependentReview.md).
Its bounded next step separates full-boundary geometry from color classification,
reports coverage/ownership/disagreement, and abstains when unresolved. The
approximately 0.11-row discrepancy in two recorded stones is not a portable
constant correction or a physical thickness measurement.

The fresh displaced-color study is independently reviewed at
[`201a258`](https://github.com/davemarvit/SGFPlayerClean/blob/201a258/PhysicalGo/Experiments/StoneSetCalibration/FreshMidpointIndependentReview.md).
These are two negative episodes at a previously fitted side-middle location;
explicit per-frame-grid → raw-pixel → frozen-grid mapping preserves the small
view change as uncertainty. It is not a live classifier/acceptance test.

The separate boundary experiment
[`b4184d5`](https://github.com/davemarvit/SGFPlayerClean/blob/b4184d5/PhysicalGo/Experiments/BoundaryGeometry/README.md)
exposes center, angular support, neighbor ownership, discrepancy and abstention.
Independent review `4c958ce` proves closed shadows/nonstone patches can still
receive geometric support. Its machine-readable `diagnosticOnly` and
`stoneVersusShadowUnverified` fields forbid interpreting that support as validated
stone identity or centering accuracy. No runtime consumer exists.

For the separate native-detector baseline, see
[`46b9cdd`](https://github.com/davemarvit/SGFPlayerClean/blob/46b9cdd/PhysicalGo/Experiments/FreshNegativeNativeReplay/README.md).
It reproduces archived frame697's footprint categories exactly before replaying
32 saved centered/displaced images. Fresh displaced White yields two uncertain
crossings and no local native fit; fresh displaced Black yields a fit with an
uncertain neighbor. The caller must not confuse stateless class/shape evidence
with full temporal/controller acceptance or an available laser hint target.

Introduced in 0.258 and retained in 0.260, the app hosts the named profile store and editor in Setup → Camera &
board → Stone set. [StoneSetProfileStore.swift](../../Sources/StoneSetProfileStore.swift)
uses a separate `Physical Go/Stone Sets/library.json`; per-color measured thickness
may remain unknown. Saving/selecting a profile still does not apply optical or
parallax correction. The studied geometry candidates remain separate offline work.

## Recording manifest cost

The [manifest cache repair](../../Experiments/DiagnosticManifestCache/README.md)
retains the complete initial checkpoint inline but serializes static context only
once. Writing gaps remain in the journal without triggering another full
manifest rewrite. The [small progress snapshot follow-up](../../Experiments/RecordingProgressSidecar/README.md)
keeps the full initial/final/abort session manifest, while periodic counters go to
an identity-bound, advisory `progress.json`. Replay still enumerates the event
journal, and active archive protection still uses the writer lock. Terminal
progress requires successful full-manifest persistence and journal sync.
These changes remove demonstrated redundant work; they do not establish the
cause of every live freshness fault. Per-frame diagnostic conversion, metadata
queue bounds and duplicate recording/broker PNG encoding remain separate concerns.

## First qualification-loss evidence

The optional [first-loss capture](../QualificationLossEvidence.md) retains a bounded
camera-only prior/rejected pair independently of bulk recording. Its entry points
are `PhysicalLaserFrameBroker.offerWorker` and exact current main alignment/board-
movement rejections in `ExperimentModel.analyze`. It is diagnostic only, defaults
off, and preserves original frame/calibration/verdict provenance. Current install
and validation status remains in the integration checklist.

## Read-only shadow mode in build 360

Launch with a fresh private directory on internal APFS using `-PhysicalGoRecognitionShadowDirectory <path>` or `PHYSICAL_GO_RECOGNITION_SHADOW_DIRECTORY`. Without either setting no observer is created. Verify the launch-specific start row and PID in `shadow.jsonl`. Never infer coverage from the launch marker alone. The comparison is optional and has no control authority.

[CameraRecognitionShadow](../../Sources/CameraRecognitionShadow.swift) observes the two existing AI submissions. The direct callback runs after safety publication. The comparison uses the camera stream, frame ID and original exposure time, then checks the dispatch and final game state separately. Only resolved human or AI thinking in reported dark hold can propose a deferral. An unchanged image needs independent hand, lighting, alignment and age checks. The 12-level tile threshold is experimental. The ten-second refresh needs a verified full reading. Interruptions retain the last verified image, and a different game, position or setup needs a new one. The advisory interval is 300 ms to leave room under the AI witness gap of 600 ms. This differs from the local recorder experiment. Every live recognition and safety action remains in place.

Only a proposed deferral strictly before dispatch could avoid starting that job. Compare clock changes, move and capture events, recognition and incident evidence on the same frames. Late predictions, unresolved pairs, missing callbacks, unobserved intervals and log drops cannot establish savings. The recorded AI state is supplied by normal play, so the journal cannot prove an independent game with actual omissions. Replay that path separately before changing scheduling.

The journal uses a bounded writer with a 256 MB ceiling and protects 42 GB for recording. Inspect cumulative drop and failure counts and any terminal size marker. Incomplete writes at shutdown can be absent. The first unresolved or contrary deferral gets a separate evidence slot for two grayscale planes and metadata. Keep the original game and incident evidence independently. Run `--camera-recognition-shadow-test` and `--recognition-shadow-log-test` offline. Set `PHYSICAL_GO_SHADOW_TEST_ROOT` to the verified test volume for synthetic output.
