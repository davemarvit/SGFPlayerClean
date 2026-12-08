<!-- current-roadmap-routing-20261207 -->
**Current physical work (December 7, 2026).** Guarded host-only installation selected `bbbb3507b77b575cf173d26945d19d36bf69c655`, which has the identical `Firmware` tree qualified at `c3acccb`. The signed native app and controller firmware identities were retained. [Installed verification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-internal-active-package-bbbb3507b77b575cf173d26945d19d36bf69c655/installed-verification.json>) · [Independent release review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/forced-separation-release-preparation-20261207/independent-release-review.json>) PH-04 remains open.

**Next stationary candidate.** Host source `989907c` passed 320 affected offline tests and independent review. The two R16 DARK intervals were traced to motor-proof expiry during surface qualification. The response-report fix passed its retained-data replay. The guarded host-only release checks remain pending. After those pass, use the guarded installation procedure, refresh saved-state, camera and session bindings, and verify current setup and supervision before a fresh stationary PH-04 trial. Review the pending optical archive completion contract before live testing. The hand trial follows stationary PH-04 acceptance and fresh participant readiness. [Focused qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/r16-surface-simplification-20261207/root-qualification.json>) · [R16 diagnosis](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/r16-dark-analysis-20261207/Diagnosis.md>) · [Response-report repair](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/r16-diagnostic-boundary-20261207/Diagnosis.md>)

R15 ended before opening the controller. The integration owner omitted the runbook’s manual Connect and Keep motors ready controls during the setup wait. The recorder drained 289 camera originals with zero omissions. The app closed with the controller port unowned and the saved game and clocks matched their pre-run values. [Original R15 result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-visible-test-20261207-r15/attended/1796695344139522000/q17-visible-result.json>)

R16 retained 1,391 originals with zero omissions and completed the 20.056-second observation. Independent review verified authenticated full OFF, motor release, serial closure, recorder drain and normal app Quit in the original run. Writer frame 1378 is the first same-epoch original after authenticated OFF, 19.793 ms later. Original camera pixels support Q17 dot appearance, darkness, relight and final darkness. The dot was already dark about 4.34 seconds before the terminal OFF request. The raw observer credited zero seconds of measured indication, an open 19.945-second gap and no qualified target hold. The original result remains `retained_q17_evidence_requires_visible_review` with `physical_acceptance: false`. [Original R16 result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-visible-test-20261207-r16/attended/1796695709464749000/q17-visible-result.json>) · [R16 review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-indication-live-review-20261207-r16/optical-review.json>) · [Independent R16 shutdown review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-indication-live-review-20261207-r16/shutdown-review.md>) · [R16 closed preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-indication-live-review-20261207-r16/post-run-closed-preservation.json>)

A future binding may use R14’s separately verified cleanup and saved game as reviewed closure and preservation provenance. Preserve its original incomplete result and require genuine PH-04 evidence from a fresh stationary trial. [Closed preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/forced-separation-20261207/qualification/preservation-final.json>) · [Final source scope](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/forced-separation-20261207/README.md>)

**Earlier cancellation change, included in the installed host.** Source `120187d` checks existing operation authority between DARK-image validations, so cancelled work skips the remaining images. Exact retained R11 replay reduced cancellation rejection from 1.828 to 0.592 seconds, within that replay’s existing one-second join. The 90 geometry and 40 shutdown/preparation tests passed; 26 independent checks overlap. Three optional historical diagnostic expectations reproduce baseline refusals. R14’s exact blocked call remains unknown, and one in-flight computation is still not preemptible. [Cancellation replay and scope](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/shutdown-handoff-20261207/cancellation/Result.md>)

The hand adapter is qualified offline. Its separate trial follows genuine stationary PH-04 and fresh participant readiness. Any later stationary attempt needs a fresh bundle, usable illumination, current state and closure preflight, and current supervision. Root owns actual test starts. [Hand trial usage](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/pgw03-hand-adapter-20261207/Usage.md>)

The current internal capture root and verified T9 history are in [CaptureStorage.md](CaptureStorage.md). Query the shared resolver and installed-app check before new capture work. The dated plans below remain technical/evidence history. Their older next steps, capture-path mismatch claims, state pins, and permission/UI observations do not describe the current installation.

---

<!-- architecture-implementation-plan-20261204 -->
## December 4 — detailed architecture plan (proposed)

[Implementation plan](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/ArchitectureImplementationPlan.md>) now defines ownership,
versioned intent/evidence and revocation, native scheduling isolation, calibrated
partial-edge tracking, evidence outcomes, controller phases, offline acceptance
scenarios, physical gates and rollback. First coding checkpoint: expose then remove
the MainActor dependency through the production path with current timeouts intact.
No refactor, build, installation or hardware startup occurred in this planning step.
The pre-architecture backup is unchanged; seven stones and pending White8Q17 remain.

---

<!-- pre-architecture-checkpoint-20261204 -->
## December 4 — pre-architecture checkpoint saved

A labeled source/game/evidence checkpoint is at
[20261204-163129-PT-pre-architecture](</Users/Dave/Documents/SGF PLayer/work/physical-go-checkpoints/20261204-163129-PT-pre-architecture/README.md>).
It distinguishes current source (host5ae32d8/native0fc4112), physically tested
host8d46fb4, and the unchanged installed app. Seven accepted stones and pending
White8Q17 are preserved; hardware remains OFF. This is a known-failure baseline,
not a successful long-hold release. Raw recordings/calibration remain in place.

[Architecture work order](</Users/Dave/Documents/SGF PLayer/work/physical-go-checkpoints/20261204-163129-PT-pre-architecture/ARCHITECTURE-PATH.md>):
first isolate control renewal and camera-safety input from UI scheduling; then
integrate calibrated partial-edge tracking; then consolidate evidence outcomes
and controller phases. No architecture implementation is included in this checkpoint.

---

<!-- architecture-audit-20261204 -->
## December 4 — architecture audit and corrected lease-failure diagnosis

Hardware/app/camera remain OFF/closed. Current game and closed-session receipt
are in the next entry. Final measured endpoint was2757/2178 after one correction.
The camera was still fresh at lease failure (186ms capture age); the later808ms
reading was after the fault. Request sequence14 last refreshed9401.209426,
expired9401.809426 and faulted9401.862857 (Unix seconds179642xxxx). Do not infer a
camera-capture stall or overheating. Missing native trace coverage prevents
identifying the blocked function or OS scheduling cause.

Root architectural review confirms remaining shared MainActor dependency for
capture-to-analysis submission and request renewal, overly independent per-side
geometry admission, inconsistent inconclusive-versus-invalid evidence handling,
and a hold runner that aborts before transient recovery can be assessed. Existing
native reducers, background IO and host retained standby are implemented and
must not be proposed again. Next structural checkpoint is control/safety input
isolation from UI, supported by complete delayed/recovery conversations. The
adjacent-edge prototype is still offline and needs appearance/uncertainty
integration. No new timing limit or production permission was widened.

[Root architecture review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/architecture-reliability-review-20261204.md>) ·
[Exact lease timing](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/hold-lease-expiry-1796429402.md>).

---

<!-- q17-closed-1796428964 -->
## December 4 — Q17 acquired; hold stopped after70.677seconds; hardware OFF

Attended session1796428964109847000 is CLOSED. App, camera, driver and observer
are closed; final controller fullOFF verified with controller_error=null.
Temporary8d46fb4 acquiredQ17 (.087cell initially) but the long hold failed on
request_lease_expired. Both motors peaked16°C. Seven accepted stones and pending
White8Q17/301 remain; current saved game SHA
7a0d935b8843fba9328ea9acbc196afb9d24d51c2d8bbb3ef8b353ff89186928,
clocksB3347.205275500659/W54.51870345789939, paused. No old clock restoration.
Actual latest endpoint is to be read from final worker receipt before reuse.
Installed app0.304/build305 and selected host6fc7389 remain unchanged.

Six weak left-edge frames were successfully replaced without darkness; both
new frame and original camera lifetime were checked. Three earlier DARK gaps
(1.991/1.917/3.030s) came from two optional laser-mask radius refusals and one
competing right-edge transition. No reset was caused by those recoveries.
The ending request-lease/camera scheduling gap is under offline diagnosis.
Do not mark this a successful long hold or an unattended-ready system.

The first startup in this session encountered the previous latched controller
fault. Dave physically reset both cables and confirmed dark before the successful
startup. OFF alone does not clear that latch. Source5ae32d8 now preserves the
startup fault and separately reports explicit OFF acknowledgement, serial close
and reset requirement;95 focused offline tests pass. This is not packaged or
installed. User requested an architectural review while agents diagnose timings.

[Attended receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/q17-attended-1796428964.json>) ·
[Dark-gap diagnosis](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/q17-live-8d46fb4-dark-gaps.md>) ·
[GEO-06 prototype](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/q17-adjacent-rigid-prototype.md>).
Earlier live/ready entries below are historical. Root remains sole hardware owner.

---

<!-- weak-confirmation-8d46fb4 -->
## December 4 — corrected temporary host is in the attended Q17 hold

Temporary host8d46fb414a58110d4d25b260c366cc16783dc4f9 is packaged at
`/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/temporary-perimeter-host/candidate-8d46fb4`.
Manifest5d80a980a570feb7358c17c0058836e82c651efc67e5b3a42d52594ff421c265.
Source ee62009 adds narrowly typed one-weak-frame confirmation during an already
verified experimental stationary hold; caac6e3 fixes PREPARE phase recovery.
All207 related tests pass, including actual-path original geometry/light expiry.
Package inventory and offline launcher preflight passed. Installed app0.304/
build305 and selected host6fc7389 remain unchanged; no reinstall was required.

Root is currently the hardware owner, in attended session1796428964109847000.
Consult active-attended.json and monitor-summary.json before any device action.
After Dave power-cycled both controller cables and confirmed the dot dark,
startup succeeded and both camera checks passed (2.595/2.629px). Q17 acquisition
reached0.087cell at Unix1796429332.5955 and the monitored1200second hold began.
This is an in-progress test, not a completed long-hold result. White8Q17/301
remains unplaced; preserve seven accepted stones and the running/preserved game.
Do not restore earlier clocks or assume hardware is OFF from historical entries.

Correction to the preceding entry: OFF did not clear the controller fault latch.
Attempt1796429035154762000 encountered the prior stop_or_invalid_command at
startup STATUS, before arming. Its shutdown record also exposed a constructor
cleanup bug (NoneType.condition); that attempt lacks a fresh verified full-OFF
receipt. The driver closed; Dave then physically reset both cables. Firmware
v44 retains its latch across OFF, and STATUS re-emits the original failure.
A clean OFF receipt means stopped outputs, not readiness to arm. The latched-
startup/cleanup regression is being fixed offline, separate from this package.

Frame142's bin cutoff and the adjacent-edge design remain separate work.
GEO-06 now has an offline joint rigid-board prototype: right/bottom infer left/
top with a conditional0.070cell bound on frame142. No new metric measurement is
required in the prototype; unknown rectangular-cell aspect is constrained as a
nuisance parameter. Synthetic non-square rotations, biased edges, missing two
sides, opposite-only/one-side/degenerate and incompatible-edge controls are
covered. It is NOT integrated: continuous uncertainty must reach the surface
comparison, original-anchor uncertainty must be included, and current material
chroma qualification still depends on evidence from at least two other sides.
Do not claim two-side production support or full-board reliability yet.

Reports: [confirmation tests](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/weak-perimeter-confirmation-tests.log>),
[GEO-06 prototype](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/q17-adjacent-rigid-prototype.md>),
[package receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/temporary-perimeter-host/candidate-8d46fb4-receipt.json>).

---

<!-- q17-prelight-failure-1796427574 -->
## December 4 — latest Q17 attempt stopped before light; recovery fix under integration

Hardware full OFF is verified; app, camera and observer are closed. No Q17 light,
correction or hold occurred in trial1796427751499108000. No USB reset is indicated.
Preserve seven accepted stones, White8Q17/point301 unplaced, endpoint2750/2178,
and current saved game SHA256
`c0d4d3b961ba04b1f73e560cb4e9da859dd81abe51a8d51200ea960f1b2a86a4`.
Clocks are B3181.5417425003834/W54.51870345789939. Earlier hashes below are historical;
do not restore them. Installed app0.304/build305 and selected host6fc7389 unchanged.

Temporary2dec198 passed both camera preflights (1.962/1.750px). After PREPARE/READY,
DARK median135–137 qualified but separate verification frame142 rejected left-edge
coverage. Host incorrectly sent DARK into firmware's pending cue, which accepts
no DARK there; controller returned stop_or_invalid_command with gpio_high_ms=0.
The subsequent OFF receipt is clean. This was a host/controller phase mismatch,
not overheating, a 100ms renewal timeout, or evidence of actual board movement.

Source caac6e3 fixes that phase mismatch: keep the acknowledged dark cue and
retry fresh dark evidence with same scoped stationary pose; no DARK, POSE or
second PREPARE. Recheck evidence age and causal pose at the actual SWEEP write.
Unknown/cancelled/stale states retain existing OFF handling. All133 focused tests
passed. Committed/pushed to local origin; not yet packaged or physically tested.

Postfault camera-only sampling passed9/10 frames; the frame after the one weak
left-edge rejection passed. Exact frame142 has75 qualified left rays, with bins
[10,14,15,15,9,4,4,4]. The coverage gate counts bins only at5 samples, producing
insufficient span despite substantial total evidence. No threshold was relaxed.
Dave proposed two consecutive weak frames before response. Narrow two-distinct-
frame confirmation during established stationary hold is being implemented;
hand/stale/actual-motion/ambiguous-contour responses remain immediate. First weak
pixels must grant no new map, movement, renewal or positive status authority.

Next-test state is blocked pending integration/package validation. The prior
ready package below must not be mistaken for the corrected candidate. Final
broker latest.json disappeared at app closure; current reference plist is read
in place and original pixels/reference calibration remain protected. Review
staging provenance before updating pins; no calibration/capture restore or copy.

Evidence: [attended report](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/q17-attended-1796427574.json>),
[edge support](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/q17-frame142-support.json>),
[camera-only followup](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/attended/1796427574109688000/postfault-camera-only.json>).

---

<!-- material-profile-2dec198 -->
## December 4 — material-profile fix and renewal scheduling correction ready offline

Temporary host **2dec1982b5a2eb42801775253cfcddd4b3b7262a** is committed and pushed to local
origin, packaged at `/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/temporary-perimeter-host/candidate-2dec198`. Manifest SHA256:
`573ad2954553db0ae1045761c0ccf0ea32ee8dac8aca08259f67907589b5b8e7`. The package and offline launcher preflight pass.
Installed app **0.304/build305** and selected host **6fc7389** remain unchanged.
Hardware, app, camera and observers are OFF/closed. Root owns attended startup;
Dave's existing authorization applies without another READY keyword.

Preserve all seven accepted stones and pending **White 8 Q17 / point301**.
Actual endpoint remains **2750/2178**. Saved game SHA256:
`540b94c9e5ad60645dd95f1125613dcc2f4c42ec1a8001e1e85329dfbc32d824`.
Clocks are Black3166.977823167108 / White54.51870345789939, paused. Do not restore
an earlier clock snapshot, replay an accepted point, or recalibrate unnecessarily.

The new anchored BGR material profile tolerates gradual lighting variation while
rejecting returning stripes and competing material boundaries. Exact failed
frame644 and all ten earlier DARK frames pass, with the original all361-point
movement-plus-uncertainty bound below one third of an intersection. Material
shoulders and optional between-stone shape samples avoid an empty-point quota.
Source integration passed158 tests; the later renewal/feedback/runtime suite
passed136 tests (these suites overlap). Independent review found no blockers.

Dave challenged the100ms renewal budget. History5455728/November25 shows it was
a software allowance (initially50ms, revised to100ms) chosen for the old600ms
optical window. The later2second processed-image window did not remove the
extra veto. **A proof is no longer rejected solely for exceeding100ms.** That
runtime value remains only a pre-work scheduling reserve. Actual frame age,
original geometry lifetime and gated pose/controller/lease/hand/illumination
checks still govern acceptance. Tests accept valid150ms work and reject real
expiry during proof/commit; timestamps and production authority deadlines are
unchanged. Existing runtime profile/effective hashes are unchanged.

The packaged DARK135/lit157 replay passes explicit fine-only activation and all
six refusal controls. Recomputed total aim error is **0.207366cell**, beyond the
unchanged0.20cell hold tolerance. A fresh fine correction/qualification must
precede holding; the old measurement is not a hold authorization. No coarse
movement, learning, or adequate cue is granted by the replay. Computation was
also optimized: real masked proof measurements around81–93ms are useful latency
evidence, not a new safety boundary or a live tail guarantee.

Known limitation: a fully occupied mixed black/white outer row with a0.75cell
wood margin still produces a conservative competing-line refusal. The narrower
0.52cell mixed fixture passes. Grayscale exterior connectivity was tested and rejected on all11 real
frames because floor/wood brightness classes overlap. Synthetic outer-row stones
on the actual image also cause left-edge refusal. Full-board reliability is not
yet demonstrated; do not repeat grayscale threshold tuning as a solution.

Next attended test: use `start-next-surface-test.py --attended` only after Dave
is present; keep the game paused/OFF during launcher camera preflights. Enable
Keep motors ready, verify current request/driver identity, then Retry laser and
Resume after recheck settles. `run-monitored-cell-hold.py` uses the prepared
package and stops after1200seconds of target hold or a fault. Leave White8
unplaced until the hold and camera acceptance instructions. No reset is needed
from the last closed session. If camera evidence fails, diagnose the exact
failure rather than restarting or recalibrating blindly.

Receipts and reports: [package](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/temporary-perimeter-host/candidate-2dec198-receipt.json>),
[material replay](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/perimeter-material-profile-replay.md>),
[packaged surface replay](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/white8-material-profile-packaged-replay.md>),
[renewal tests](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/lit-renewal-deadline-tests.log>),
[next-test state](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/next-physical-test.json>).

Capture registry and installed-app path checks pass. Only existing metadata and
reference files were read in place; no capture migration, calibration restore,
cloud transfer, or cleanup occurred. The storage preparation restriction remains.

---

<!-- q17-offline-findings-1796416698 -->
## December 4 — findings saved; next physical hold blocked

No Q17 illumination or long hold was achieved in the attended attempts below.
Hardware, app and camera remain off. Seven stones and White8Q17 pending preserved;
current game SHA540b94c9e5ad60645dd95f1125613dcc2f4c42ec1a8001e1e85329dfbc32d824.
ClocksB3166.977823167108/W54.51870345789939. No restore/recalibration/controller reset.

Source `bd32ca382e8abc91d8ddf486b233f654a100bfa2` adds exact DARK input and detector-stage diagnostics, with35
focused regression tests passing; committed/pushed to local origin only. It is
not packaged or installed. The detector's likely original input149 replayed3/3
in0.270–0.279s, so no deterministic image-specific slowdown was reproduced.
The original live timeout remains unattributed; do not widen the2s limit.

Geometry fix rejected: shorter3.5px material context recovers frame644 but also
admits shaded printed strokes. Both short-or-wide and noise-qualified reversal
failed all8 combined shading/stroke controls. Original6px also has an independently
reproduced4–5px stroke ambiguity. All proposed perimeter edits were restored.
A displacement bound under1/3cell cannot prove the chosen contour is the physical
edge. Do not rerun ff83220 for another hold or package the rejected alternatives.
Next offline work is paired-flank/material identity under illumination variation,
then saved-frame and adversarial validation before a fresh camera sequence/live
hold. No new geometry candidate is ready.

Evidence: `/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/q17-attended-1796416698.json`,
`native-occupancy-timeout-1796416816.md`, `perimeter-material-aperture-replay.md`,
`perimeter-material-independent-review.md`, `dark-classification-diagnostic-tests.log`.
Automatic review refused an optional saved-frame archive copy under the capture
preparation restriction. It was not retried; the final broker frame649 was read
in place only. No capture/calibration files were copied, moved or deleted by that
blocked action. Existing capture paths and provenance remain unchanged.

<!-- q17-attended-1796416698 -->
## December 4, 2026 — attended Q17 attempt stopped before illumination

Dave confirmed he was at the unchanged board and requested a long hold. The
verified temporary ff83220 package was exercised; installed app0.304/build305
and selected6fc7389 release remain unchanged. **No hold or placement occurred.**
Hardware fullOFF verified on both controller runs; app/camera and read-only
observer closed, no serial client remains. Actual endpoint2750/2178 unchanged.
Seven accepted stones remain; White8Q17point301 is unplaced. New saved-game SHA
540b94c9e5ad60645dd95f1125613dcc2f4c42ec1a8001e1e85329dfbc32d824;
paused laser_operation_fault, clocks B3166.977823167108/W54.51870345789939.
Do not restore older571df clocks or reuse stale package game pins blindly.

First attempt: both camera preflights passed1.436/1.746px, native schema2 and
playSession were present, motor temperatures14–15C. DARK geometry passed but
native occupancy detector timed out at2s, beforeSWEEP. Run1796416765150297000,
worker1796416816155258000-feedback-14. This did not exercise the new lit-surface
activation. Retry preflight failed left-edge distributed contrast without
opening controller; saved camera-only bundle preflight-failure-1796416885090609000.
The following camera-only check passed2.822px. Next controller attempt passed
both preflights2.341/2.201px but failed motor admission with 'left edge has no end
support' (run1796417004921160000). Both launcher receipts explicitly confirm
fullOFF and no shutdown error. Failure is intermittent edge observability and
an independent detector timeout, not evidence of motor overheating or board motion.
Dave says lighting is close to the same but not exact. Saved edge-rejection image
shows no hand over the board. No threshold was loosened, no reset/recalibration.

Startup correction: the temporary launcher's preflights require a fresh paused
OFF request. Verify Keep motors ready during play ON through AX first, launch
while paused, wait for current driver status, then Retry laser and Resume after
recheck settles. Only the active request must contain schema2/playSession. The
monitor wrapper now enforces this order and stops for missing active scope.
The previous instruction to resume before launching was contradictory and is
superseded. Existing attendance authorization still avoids another READY keyword.

Current next-physical-test.json is marked blocked pending offline diagnosis;
start-next-surface-test.py must not be treated as current readiness. Diagnostics
are delegated offline for the exact DARK frame and failed left-edge image.
Report: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/q17-attended-1796416698.json
The attempted20-minute hold remains unperformed. All previous READY blocks below
are historical. Root must obtain renewed attendance after offline work before
any further hardware run; no need for a specific keyword.

<!-- surface-integration-offline-20261204 -->
## December 4, 2026 — overnight offline integration ready for attendance

**Hardware fully OFF; app/camera/observers closed. No new physical run tonight.**
Seven accepted stones remain unchanged. White 8 Q17/point301 remains unplaced;
actual retained endpoint2750/2178. Game SHA`571df5b02e056c4d564564cb3218d34e0ed72882dd3224ea0442a7edb754bcbc`, UUID
`25D977E1-9A0D-4D10-AD48-0F45CC0CC876`, paused `laser_operation_fault`;
Black3144.654887834098s, White54.51870345789939s. Do not restore older clocks,
replay D4, or recalibrate an unchanged setup. No controller reset is indicated.

Source `ff83220fa45a391af95fd90ca7b2bb0203c2bf96` is committed and pushed to its **local** origin. Temporary
package `/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/temporary-perimeter-host/candidate-ff83220` has manifest SHA`cde79b380fd0dc50796ae37979b8a72627b614462bf8ea92d89cf0b9b0060d7a`; receipt
`/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/temporary-perimeter-host/candidate-ff83220-receipt.json`. Installed native0.304/build305 and selected host6fc7389
are unchanged. The new package is staged only, not installed or physically validated.

The latest 54da775 run acquired lit frame157 at total aim error0.198893cell,
then rejected initial surface qualification; no target hold happened. The offline
fix compares the optical footprint and DARK135 native occupancy in the same
coordinate system, using the detector's pixel-center convention and paired
perimeter stress bounds. It preserves original camera provenance and timestamps.
Initial activation of the already-reviewed White8 response now permits the existing
bounded final-fine path only with strict positive uncertainty-adjusted separation.
Unknown remains unknown, with no coarse steering or online learning authority.
Missing coordinate proof rejects. Exact exposed-board evidence is still required
to retain a board mapping; a new DARK cycle qualifies its first held observation.
Historical departure/settled vacancy now use exact DARK-native geometry and absolute
anchor/current stresses, including both board-fixed and historical-camera hypotheses.
Surface rejection diagnostics survive teardown; short-edge distance units are fixed.

Validation: see `/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/surface-integration-tests.log` and
`/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/white8-common-basis-packaged-replay.md`. The packaged actual-frame
replay passes fine-only activation and all six rejection controls; adjusted gaps
are0.205578cell from unknown regions and0.222932cell from stones. It did not issue
motion, publish native adequate status, or hold the beam. Paired surface qualification
and activation took27.9ms and
2.8ms in that offline run; this is
not a live latency guarantee. The maximum-stress released-origin search timing
check is documented separately in the validation directory. Aim0.20cell, exposed
margin0.25cell and source freshness limits remain unchanged.

Protected reference audit: current plist SHA48901b3e7a80f01391605995a079cf1d00281583c51d02b755d81bacaa3dc5bb
reflects stopped-camera current-grid persistence. Original PNG/referenceCalibration
are unchanged. Staging verifies those semantics plus exact game/clocks and original
package artifacts. Shared capture-root installed-app check passed; no migration.

Next physical test is the remaining gate. When Dave is at the unchanged board:
run `/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/start-next-surface-test.py --attended` using existing authorization,
then camera preflight, enable “Keep motors ready during play”, and resume the
preserved game. Confirm schema2/current playSession before opening the reviewed
host. The compiled AX helper is
`/Users/Dave/Documents/SGF PLayer/work/attended-recheck-20261124-105259/ax`;
use its text dump/controls, not desktop screenshots. The monitored wrapper rejects
closed/stale attendance and schema1/missing playSession before controller access.
Use `/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/run-monitored-cell-hold.py` and record Q17 acquisition plus hold.
The existing wrapper stops automatically after20minutes on target or an earlier
fault/acquisition deadline. Observe actual dark gaps, recovery durations, pose,
thermal/sample ages and source frame times. Request White8 placement only after
the attended hold, then verify acceptance exactly once. Root must verify fullOFF
at test end and preserve the game. No further READY keyword from Dave is required.

<!-- cell-mapping-live-20261204 -->
December 4 CURRENT — physical attempt recorded; fresh Q17 dot detected, surface qualification rejected; hardware OFF. Dave is done for the night and explicitly authorizes continued offline fixes/replay/integration/package preparation until another physical test is necessary, without repeated approvals. No further hardware while absent.

Source/package54da775 remains temporary and uninstalled. First attempt failed before light because Keep motors ready during play was OFF: schema1 lacked the playSession required by the reviewed White8 model. Root missed this startup prerequisite. Corrected mode enabled schema2 and matching playSession on the second attempt. Future startup must explicitly enable and verify this mode; generic camera preflight alone does not exercise this request predicate. Use native AX helper work/attended-recheck-20261124-105259/ax for exact associated labels; avoid repeated System Events name queries, which omit SwiftUI labels.

Second run passed live edge geometry and detected dot frame157 at actual pose2750/2178. Measured point[15.9702263,14.8553553] is0.147677cell from Q17; geometry uncertainty0.051216 gives combined0.198893cell, within0.20. Optical age0.305s, temperatures15C. Required initial exposed-board proof nevertheless rejected: "Reviewed local response requires fresh exposed-board proof". No long hold began and no mapping update was accepted. Optical evidence retained; no motor GOTO was commanded. This is not a successful hold/placement and is not a camera-freshness or overheating incident.

Latest run: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796376695242334000
Worker: events/1796376721305566000-feedback-16/result.json
Attended session: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/attended/1796376603761080000
Summary: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/cell-mapping-live-test.json
Launcher full OFF verified, no controller error, app/camera/observer closed; process and serial-port absence verified. No reset needed. Last actual pose remains2750/2178. Seven accepted stones unchanged; White8Q17point301 unplaced. Current game SHA571df5b02e056c4d564564cb3218d34e0ed72882dd3224ea0442a7edb754bcbc. Paused elapsed clocks B3144.654887834098/W54.51870345789939, blackToPlaytrue. Earlier cf2fc35a/dfcac738 hashes and clocks are historical; preserve new state rather than restoring old bytes.

Next offline: diagnose the exact initial surface receipt using these pixels, consult GEO-03/END-01 before changing policy, fix the supported defect and validate with positive/negative replays. Do not silently bypass surface checks or revive empty-intersection quotas. Review/package corrected source before another attended test. Keep hardware OFF. User requested a15–20minute hold; the automatically bounded attempt never reached hold, so it remains unperformed. Earlier CURRENT/NEXT blocks below are historical.
<!-- /cell-mapping-live-20261204 -->

<!-- cell-mapping-20261204 -->
December 4 CURRENT — one-third-cell mapping correction implemented, tested and staged offline; hardware OFF.

Host 54da775a8b26121d3f6c0a190129257ae1a336b5 is committed and pushed to the local origin. The opt-in perimeter path measures board motion in intersection spacings, including empirical uncertainty, and accepts only a combined value strictly below one third at every one of the 361 intersections. This implements Dave's requested separation from half-cell ambiguity. Appearance and calibrated board shape remain anchored to the original independent DARK evidence; each current transform is fitted directly against that anchor, not accumulated image-to-image.

An accepted correction is retained only after fresh on-target optical evidence passes required surface qualification and the final hand/scope/pose/age publication gates. Shared in-memory state carries the corrected mapping through successive moves in the same game/camera epoch. Commissioned files are unchanged. Per-move confirmation remains required; a dot alone cannot distinguish board motion from laser pointing error. Native app-grid identity remains an independent gate.

The current DARK subtraction mapping stays fixed during its optical batch. If current geometry plus uncertainty differs by more than0.10cell, the existing bounded DARK recovery obtains fresh dark frames, pose and dot evidence. Final dot placement still has a0.20cell total budget, now including measured geometry uncertainty. One-third is a movement admission bound, not final aim tolerance. Partial edge/corner occlusion is supported when sufficient distributed physical-edge evidence remains; completely missing or ambiguous evidence still waits/refuses.

Validation: 261 regression tests passed in29.855s; all ten saved camera-only frames pass (old provider2/10), the first three qualify DARK geometry, and all seven following frames verify. Exact-frame fixed-grid uncertainty0.0596–0.0876cell. Synthetic0.10cell dot error fits the total budget;0.144cell plus that uncertainty requires further correction. Synthetic controls reject motion beyond one third/half and competing edges; cover perspective, partial occlusion, exclusion masks and replacing interior pixels. Review fixed cross-move state loss and premature mapping publication. Evidence: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/cell-mapping-tests.log and perimeter-cell-replay.md/json.

Temporary package: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/temporary-perimeter-host/candidate-54da775
Manifest SHA-256: bd69fdb4bce66cd871fdd67d80a5d1c43e072358b4d05dfea22abf010e28ac52
Exact packaged launcher and archived-frame binding checks passed; both archived lit2724 and2727 are checked. They are not DARK anchors. Original independently qualified DARK median is2646–2648. This is a temporary workspace package; installed host6fc7389/native0.304/build305 unchanged. Capture contract installed-app check and strict/deep app signature verified. No install/build/firmware flash or new camera/controller session.

Preserve game SHA cf2fc35a51e8022f5d2a1c86cf5267c8d4ef708e112c213eef86797b5fb1b613 and accepted points300/60/287/72/289/320/319; White8Q17point301 remains pending. Actual endpoint2750/2178, no replay/D4/reset/recalibration. App/observer closed and no serial client verified.

Next: current attended Q17 acquisition and ten-minute hold using the temporary package, recording every interruption; then White8 placement when requested. Software/replay success is not physical validation. Keep hardware OFF until Dave is at the board; existing authorization applies without another READY keyword. Continuous fine adjustment after acceptable aim remains deferred. Master history GEO-01/02/04/05 records this change. Earlier CURRENT/NEXT blocks below are historical.
<!-- /cell-mapping-20261204 -->

<!-- perimeter-camera-only-20261204 -->
December 4 CURRENT — attended camera-only preflight exposed intermittent perimeter admission; controller never opened, hardware OFF.

Dave confirmed attendance and unchanged board/stand/seven stones. Root launched installed native 0.304/build305 with camera tracing, kept the game paused, and enabled camera bridge publication. Camera frames were fresh (about 0.18 s), aligned and hand-clear. The new temporary package is host c25dc3e05e38944ef602cd52453c84bd7b8f9047 at /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/temporary-perimeter-host/candidate-c25dc3e, manifest d6496136d8e26c0c3b4ad06e8b7b312cea93c1635d5cb2e837ac624d448ea6e8. Installed selector remains6fc7389; no rebuild/install/flash.

Source c25dc3e adds exact restart provenance for frame2724 at2750/2178, with pinned worker/launcher/release, optical evidence, precise POSE/DARK tail and no post-dark movement/light. Original fixed response is preserved. Twenty-five focused tests and actual-run replay passed; altered pose, extra SWEEP, invalid OFF and wrong worker digest rejected.

The camera check is NOT a successful laser hold. A first diagnostic refused median0.505px against0.500px. Five subsequent consecutive current frames all refused: one median0.611px/P951.009px; three uncertainty bounds1.301/1.338/1.218px against1.000px; one top-edge segment residual1.288px. Checks took46–101ms. A later actual packaged launcher --preflight-only PASSED one current frame (native grid difference1.811px). This proves variable admission, not that the fault is resolved. Archived lit frame2724 also fails1.322px uncertainty while archived lit2727 passes; neither is the DARK anchor. The qualified dark anchor is median2646–2648. Do not select only passing frames or raise limits without examining noise/uncertainty and motion controls.

Root saved ten current dark camera frames with metadata/hashes in /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/CameraLatency/1796371848837873000/perimeter-preflight. Session /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/attended/1796371848837873000 contains final state and game before/after. Validation reports under the workroot: perimeter-current-camera-five-frames.json, perimeter-endpoint-replay.log, perimeter-endpoint-focused-tests.log; package verification-report.md records both passing and failing archived checks. Completed inexpensive-agent replay through the exact package: 2/10 saved dark frames passed, 8/10 refused (five median-displacement, three confidence/edge residual). Frame checks took47–113ms. No production correction yet; see validation/perimeter-live-replay.json and .md.

App, camera and observer closed; process/port absence verified. No driver child or controller session was started; no laser light, motor motion, stone placement or clock resumption. Saved game remains byte-identical SHA cf2fc35a51e8022f5d2a1c86cf5267c8d4ef708e112c213eef86797b5fb1b613: seven accepted points300/60/287/72/289/320/319, White8Q17 point301 pending. Actual endpoint remains2750/2178 from last hardware run; do not reuse2705/2194. No USB reset or recalibration indicated by this camera-only test.

Next: use the preserved frames to resolve perimeter measurement/uncertainty variability and retain movement/occlusion controls; then review the successor package before another attended hold. Current attendance has ended; hardware remains off until Dave is available again. No additional READY keyword. See DesignAndDecisionHistory.md GEO-01/GEO-04 for this result. Older CURRENT/NEXT text below is historical.
<!-- /perimeter-camera-only-20261204 -->

<!-- perimeter-history-complete-20261204 -->
December 4 CURRENT — perimeter source and design/history reference complete offline; hardware OFF.

Read /Users/Dave/SGFPlayerClean/PhysicalGo/Documentation/DesignAndDecisionHistory.md before further design work. Its 26 stable topic entries record problems, current solutions, prior attempts, rejection reasons, evidence and remaining gaps. An inexpensive agent assembled the first pass; root reviewed and corrected it. The original discussion rejecting empty-point quotas is still unlocated and explicitly marked as a history gap. Agent instructions, the project guide and documentation index now require consulting/updating this reference.

Host source 009db63eedc8dc5758bc80b345292214492f8536 on codex/warm-camera-recovery-20261203 is committed and pushed to the local origin. Worktree: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/host. The opt-in perimeter provider retains a SHA-pinned independently qualified dark transform, verifies visible physical wood-top edges and checks uncertainty across all 361 grid points. Selected initial/dark/lit geometry no longer needs empty-intersection quotas. Partial edge/corner obstruction is supported; unavailable edge evidence waits in acknowledged DARK within existing bounds. True movement, invalid scope and elapsed deadlines still reject. Historical calibration is not current pose/hand/dot authority. Scheduled dark-refresh intervals remain unresolved.

Validation: 143 integration tests passed (19.559 s). Subsequent finite-provenance hardening passed all seven focused loader tests (1.774 s). Independent review and the archived failure frame through the actual SHA loader/provider passed. Evidence in work/warm-camera-recovery-20261203/validation: perimeter-integration-final.log, perimeter-binding-hardening-tests.log, perimeter-recorded-loader-check.log and perimeter-recovery-replay.md. A separate legacy alignment suite lacks its historical fixture and is not claimed passing. These are offline results, not physical acceptance.

No new package, installation, native rebuild, firmware flash or hardware use occurred. Installed selection remains host 6fc7389e95e42c7d05f137cc3a524e28626cb51d and native 0.304/build 305. Preserve seven accepted points 300/60/287/72/289/320/319 and pending White 8 Q17 point 301. Game SHA-256 reverified cf2fc35a51e8022f5d2a1c86cf5267c8d4ef708e112c213eef86797b5fb1b613. Last actual endpoint is 2750/2178, matching optical frame 2724 and subsequent POSE/DARK/VIEW DONE. Older 2705/2194 startup authority is obsolete. Last verified full OFF remains 1796368638.6354122; no hardware was opened during this work.

Next: prepare/review a temporary host package with the perimeter policy and current endpoint provenance; perform capture-contract installed-app checks if packaging/release requires them. Then, with current attendance, test Q17 acquisition, partial-visibility recovery and a measured ten-minute hold with every dark gap reported. Preserve all stones and the paused game; no replay, unnecessary recalibration or additional READY keyword. Continued fine refinement after acceptable aim remains deferred. Earlier dated CURRENT/NEXT sections below are historical and subordinate to this checkpoint.
<!-- /perimeter-history-complete-20261204 -->

<!-- white8-target-hold-result-20261203 -->
December 3 CURRENT — attended temporary-host test finished; hardware OFF.

Temporary host 17fe9e94de604ec9ea325ee03af4f335c0418d43 acquired White 8 Q17 within the unchanged 0.20-cell tolerance. The hold then failed after 226.435 seconds elapsed, with four scheduled dark intervals totaling 10.696 seconds (2.485–2.760 seconds each). This is NOT a successful ten-minute or uninterrupted hold. The periodic root status watcher initially missed the short gaps; the complete 5 Hz observer retained them and root corrected the user-facing report. New read-only watch_target_hold.py reports cumulative gaps and handles absent thermal data.

Terminal worker failure: Dark geometry reassessment declined: Recovery lost target-local support. The preceding trigger was App grid changed since prepared alignment. Last optical frame 2724 measured [15.983711,14.858551] at actual pose [2750,2178]; subsequent POSE and DARK/VIEW DONE still reported 2750/2178. No reset to former 2705/2194 or 2820/2164 is authorized. The temporary package's old stationary endpoint cannot simply be reused for another startup; qualify the new actual endpoint first.

Full OFF verified at 1796368638.6354122, driver exit 0, no controller error, close error or shutdown runtime failure. App/camera/driver/observer all closed (process absence verified). No USB reset indicated. Preserve seven accepted points 300/60/287/72/289/320/319 and pending White 8 Q17 point 301. Current game SHA-256 cf2fc35a51e8022f5d2a1c86cf5267c8d4ef708e112c213eef86797b5fb1b613. Saved clocks Black 3123.9704837920144 / White 54.51870345789939, blackToPlay=true, paused with laser_operation_fault. Do not restore older game snapshots or replay accepted stones.

Run: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796368184070822000
Worker: events/1796368276157967000-feedback-14/result.json
Worker SHA-256: 556a1b4b50589eac5e1587cd4cb65f2030f95dbf1b59a4b11e173457c62aa048
Root session: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/attended/1796368063554691000
Session contains game-before.json, game-after.json, target-hold-start.json, complete attended-monitor.jsonl, hold-result-summary.json and shutdown-summary.json. Launcher receipt SHA-256 5f4cce47d22be8fe71ba57c15b62e0fa6c964147095ae49c329b471f6a1d5946.

Focused offline diagnosis is COMPLETE. Acquisition took 36.002 seconds and six corrections. During hold, 521 accepted measurements stayed at 0.117–0.170 cells with zero correction moves; both axes peaked at 18 C. Four scheduled refreshes followed the configured 55-second light cap minus 2-second reserve. Exact pixel replay retained 284/289 global probes: all five failures were occupied stone centers, including three of nine local probes. All six vacant local probes tracked, including Q17. The terminal native-grid change remains an independent issue: a last-accepted-corner proxy gives 2.045 pixels of disagreement against the 2-pixel limit, but exact prepared dark native corners were not retained, so that second refusal is conditional. Next bounded work is fresh dark reacquisition with unchanged gates and exact old/new corner and probe diagnostics; any local support exemption must be independently justified by current stationary stone coverage, never a blanket six-of-nine allowance. Also address scheduled dark-refresh interruption duration/frequency. Reports: validation/white8-target-hold-timing.md and validation/white8-target-hold-failure-diagnosis.md in the warm-camera-recovery-20261203 workroot. No further agents are running. No further source policy change, installation, rebuild or firmware flash occurred. Installed host 6fc7389/native 0.304 remain selected. Root owns hardware; require current attendance before any later startup, no additional READY keyword from Dave. Shared capture root and all historical data preserved.
<!-- /white8-target-hold-result-20261203 -->

<!-- white8-temporary-host-ready-20261203 -->
December 3 CURRENT — temporary host ready for attended White 8 Q17 testing.

Source 17fe9e94de604ec9ea325ee03af4f335c0418d43 is committed and pushed to the local origin. All 218 integration tests passed; independent review covers all six production files. Workspace-only packaging, native signature verification, offline launcher verification, exact binding load and protected-state checks passed. No app rebuild, installation, hardware use or selected-release change occurred. The first signature check failed inside the sandbox; the same installed app verified successfully outside it.

Temporary package:
/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/temporary-white8-host/candidate-17fe9e9
Manifest SHA-256: ebb0d09b36293700a81e1c96f4cfb8a6d44c5aff5d8e82f0c4097741ed424628
Stage receipt: sibling candidate-17fe9e9-receipt.json (SHA-256 00faed128f8cb6b412f2741a88a27cea9d60216de98c7e5bbb78f0ea3bf808eb).
Exact attended command: sibling attended-launch-command.txt. It includes --run and MUST NOT be executed offline. The installed selector still names host 6fc7389, signed native app 0.304/build 305. Firmware and frozen runtime settings are unchanged.

The temporary policy permits recovery from the reviewed final stopped endpoint [2705,2194]. Last optical frame 888 at [2709,2197] remains historical and distinct. Fresh actual pose, dark geometry and exposed-board optical proof are required. A separate fixed response derived from current-run measurements is scoped only to this White 8/game/setup, with signed pan steps [-15,+9], tilt [-9,+3], bounded pose/board regions and checks immediately before actual commands. No automatic learning or fallback to the old response after activation. Fine-only margin exceptions retain unknown classification and require complete fresh coverage plus strict separation from all uncertainty-expanded regions. Thresholds are unchanged.

Capped independent-plant simulations reached 0.170 cells in eight plans and 0.090 cells in four. These are simulated convergence results, not physical timing or hold validation. Next: confirm current attendance, use the temporary command with the existing app, verify fresh Q17 arrival, then attempt ten minutes of target hold. Count the hold only after confirmed target arrival. Preserve all seven stones; leave White 8 unplaced during hold. Root remains sole hardware owner; no additional READY keyword is required from Dave. No USB reset, origin replay or recalibration is currently indicated.

Hardware remains OFF and app/driver closed from the previous clean shutdown. Preserved accepted points: 300/60/287/72/289/320/319. White 8 point 301 (Q17) is pending. Game SHA-256 69ff9d0153ced2eb66a18f761e6183baccf3c7c33bfe9303b70682e21c396467; clocks Black 2850.662106083706 / White 54.51870345789939; paused with laser_optical_fault. Do not restore older snapshots or replay D4, White 6 or Black 7. CaptureStorage contract acknowledged; shared root remains /Users/Dave/SGFPlayerClean/PhysicalGo/Captures. No capture migration, deletion or cloud transfer.
<!-- /white8-temporary-host-ready-20261203 -->

<!-- white8-loop-offline-complete-20261203 -->
December 3 CURRENT: user requested the most efficient test path without rebuild/install. Complete-loop offline experiment and one-command runner are DONE, independently reviewed and run by root. Sourcee3226d4b37946b9d5f08afeb440c7add0b516a72 committed/pushedlocalorigin; clean tree. No active delegated work. Installedhost6fc7389/native0.304 unchanged, hardwareOFF, sevenacceptedstones/White8Q17pending preserved, savedgameSHA69ff9d0153ced2eb66a18f761e6183baccf3c7c33bfe9303b70682e21c396467.

Run /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/host/Firmware/Experiments/White8ResponseLoop/run_offline.command to repeat without rebuild, install, livecamera orcontroller. Existing pinned native detector reads only a saved image. Actual correction_loop/proposer/move/path-corridor/optical-age/budget logic is exercised. Syntheticcamera, controller, readiness, timing, geometry andauthority; no livelease/thermal/startup/hold. Newmodel is injected ONLY inexperiment, used consistently forplanning andmovementenvelopes. Controllerfit from443–649; independentplant fromfiveearlierR17moves. No historicalobservations spliced into changed trajectories.

Results with current00ef shortenedroute in bothcontrollers: start888/frozen5plans .189cells, local3plans .131; start768/frozen3plans thenlandingrefusal .755, local3plans .077. One-count-per-moving-axis undersettlement local768 still3plans .120. Validproposal deliberatelyexpired duringcomputation rejected at sparse_proposal with0commands/0plancharges. Existing .20cell acceptance/fine45px gatesunchanged. Modeled independentplant board margins119–133px. Plant extrapolates up to37pan beyond earliertraining+9; maps/staticgeometry are sensitivityfixtures (923camefromgeometry-rejectedlivebatch), so this doesNOT qualify physicalsuccess/timing/modelactivation.

Startup audit corroborates exact DARK/QG/POSE/PTO2702/TTO2193/PREPARE replies, settled2705/2194, no laterSWEEP and fullOFF1796362686.2722328. Last actualopticalframe888 is2709/2197. Existing stationaryreplay only handles otherreviewedterminal/coarsecommandsequences and doesnotadmitthisfineendpoint. Audit grantsNOstartupauthority. Nextlive requires reviewedcurrent-responseintegration, explicitendpointproof plusfreshsame-device pose/darkgeometry/historicalenvelope checks andfreshdot beforecorrection. Do notreset to2820/2164, replaystones, or assume another USBreset/calibration isrequired.

Temporary checked hostfolder can be selected with existinglauncher --release; no nativeapp rebuild or installedrelease replacement necessary. Do not run installed PhysicalGo-Play.command offline (--run openshardware). Userauthorizes necessaryofflinefollow-through withoutrepeatedapproval; currentattendance isstillneeded at hardwareboundary, no newREADYkeyword.

Evidenceworkroot /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203: validation/white8-response-loop.md, white8-response-loop-independent-review.md, white8-startup-audit.json, white8-loop-completion.json and rootrun validation/offline-loop-checks/1796364944609433000/. Sourceexperiment README documents exact simulated/actual layers and excludedchecks. No modelactivation, nativebuild, installation, firmwareflash, capturemigration/deletion/cloudtransfer.
<!-- /white8-loop-offline-complete-20261203 -->

<!-- white8-offline-backoff-complete-20261203 -->
December 3 CURRENT offline checkpoint: root proceeded under Dave's explicit instruction to do clear next steps without repeated approval. Two delegated offline replays, one independent earlier-run holdout, a bounded routing source fix, independent review and143 integration tests are COMPLETE. No active delegated work remains. Hardware remained off throughout; installed host6fc7389/native0.304 unchanged.

SOURCE successor00ef73094b59739afc1cc501620082f8ef53c5b2 committed and pushed to local origin; clean tree. Sparse coarse correction now tries at most six shortened direct vectors before whole-intersection diversion, only when ordinary surface selection fails. Exact existing planner integer reproduction, existing response/path/motor bounds and full modeled landing footprint plus allowance required. Candidate must make strict predicted progress inside BOTH existing fine-entry limits. Ultimate-target surface receipt is kept unchanged and labeled; fresh measured spot still controls actual fine entry. No timeouts, clearances, runtime profile, model or hardware settings changed. Candidate is NOT installed; routing alone is not a complete fix for observed response error.

Offline response replay:13 accepted optical observations,10 exposed-board,8 adjacent clean pairs. Fit on frames443–649 predicted4 disjoint later moves with3.445px RMS versus28.370px frozen; logged registration differences explain <=0.981px. Five eligible earlier R17 moves, including opposite pan direction, independently gave2.257px RMS versus15.498px frozen. Same board/reference mapping verified; separate epochs/controller sessions. This establishes a repeatable local prediction mismatch, not its mechanical/optical cause or authority to activate an archive fit. Single-frame experiment generated zero runtime learning observations; active seed stayed frozen.

Route sensitivity: original13 proposals reproduced but no selected endpoint within45px. On two separately labeled saved spatial maps, shortened production-helper endpoints from frames768/796/859/888 predict25.35/19.94/19.35/21.54px with unchanged clearance. Complete historical live occupancy payloads were not retained; later923 map follows rejected registration, earlier293 is from prior attempt. These are offline spatial sensitivities, NOT replacement historical/current occupancy authority. Same-J diagnostic local-fit route also checked. Helper max2.65ms over26 calls;26/26 artificially stale maps refused, excluding camera/detector/serial costs.19focused and143root integrated tests passed; independent review no blocker.

Preserve seven accepted points300/60/287/72/289/320/319, White8Q17point301 pending/unplaced, paused gameSHA69ff9d0153ced2eb66a18f761e6183baccf3c7c33bfe9303b70682e21c396467. Final motor endpoint2705/2194 has no matching optical observation; frame888 is2709/2197. FullOFF1796362686.2722328 verified, app/driverclosed. Never replay older2820/2164 origin, D4, White6 or Black7; no reset/recalibration requested.

Remaining release prerequisites: bounded current-response selection consistently used in proposal AND movement envelopes with independent validation; legitimate fresh acquisition from changed finaldark endpoint; complete successor packaging before next attended test. Do not silently turn diagnostic fit into the existing qualified three-sample seed or widen bounds. No ten-minute targethold has been validated. User authorization covers necessary offline follow-through; ask only for genuinely missing input/currentattendance at the final hardware boundary, no repeated READY keyword.

Evidence under /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/: white8-response-replay.py/.json/.md, white8-response-cross-run.py/.json, white8-route-replay.py/.json/.md, white8-backoff-independent-review.md, white8-backoff-integration-tests.log and white8-offline-completion.json with final hashes. All capture provenance preserved; no migration/deletion/cloud actions.
<!-- /white8-offline-backoff-complete-20261203 -->

<!-- acquisition-search-live-result-20261203 -->
December 3 CURRENT: attended host6fc7389/native0.304 test completed unsuccessfully. Hardware fully OFF; app, driver and observer closed. Controller OFF receipt1796362686.2722328, driverexit0, no controller/close/runtime error. No USB reset indicated by this receipt. User may step away; do not restart hardware without current attendance.

Acquisition search physically obtained a fresh exposed-board dot at settled pose2834/2202, frame180. Subsequent aiming did not confirm Q17. All13 correction proposals remained initial_coarse; no target hold and no ten-minute hold completed. Worker independently failed after83.50active seconds with: Dark geometry could not be verified: Dark geometry grid tracks disagree with fitted transform. This was not a work-budget timeout (66.50seconds remained), and not evidence of overheating or heartbeat fault. Root requested stopping after prolonged aiming, but the app already showed laser_optical_fault; do not mislabel the worker failure as manual cancellation. Initial monitor illumination/elapsed counters include acquisition and are not target-hold duration.

Preserve SEVEN accepted points300/60/287/72/289/320/319 and pending/unplaced White8 Q17 point301. Game UUID25D977E1-9A0D-4D10-AD48-0F45CC0CC876, current SHA69ff9d0153ced2eb66a18f761e6183baccf3c7c33bfe9303b70682e21c396467. Saved clocks Black2850.662106083706 / White54.51870345789939, blackToPlay=true. guidanceInterruption/recheck laser_optical_fault. Preserve these actual saved values; never restore an older snapshot or replay Black7/White6/D4.

IMPORTANT changed endpoint: last SETTLED2705/2194 after final correction, then PREPARE/READY followed by geometry rejection before SWEEP. Latest actual optical observation is frame888 at preceding pose2709/2197. It is not a matching final-pose anchor. Historical R17 origin2820/2164 is no longer current. No blind origin reset, startup replay or unnecessary recalibration.

The initial actual dot differed materially from predicted landing. Subsequent proposals used intermediate16/14 nine times and17/15 four times. Closest measured target distance53.4px and closest selected modeled landing51.2px both exceeded45px final_fine entry threshold. Initial measured landing missed prediction by100.1px despite onlyone count settlement error. Later mixed-axis encoder delta[-7,+8] yielded optical delta[+16.6,-12.9]px versus modeled[-18.9,-21.6]px; this demonstrates mismatch but does not isolate a single motor axis. Final dark geometry candidates had grid p95 residual2.302/2.265px versus1.733px limit. Thermal pair688 showed17C, stationary2705/2194 and no device error. Bounded offline diagnosis separates prediction mismatch, diversion logic and geometry rejection; none is fixed by this test. No thresholds changed; installed6fc7389 remains selected but this test DOES NOT validate Q17 arrival or hold. Next work is offline diagnosis and a reviewed route from the changed endpoint before another attended run.

Evidence: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796362531206254000/events/1796362591480220000-feedback-16/result.json and run launcher-result.json. Workspace /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/attended/1796362468259821000 contains game-before.json, game-after.json and shutdown-summary.json. Native trace shared CaptureStorage root/CameraLatency/1796362468259821000. Bounded diagnosis report validation/acquisition-search-live-diagnosis.md records evidence and next engineering step. Prior installed/readiness entries below are historical, not authority to retry the old endpoint.
<!-- /acquisition-search-live-result-20261203 -->

<!-- acquisition-search-installed-20261203 -->
December 3 CURRENT: acquisition-search host6fc7389e95e42c7d05f137cc3a524e28626cb51d INSTALLED and root independently verified. Package /Users/dave/Library/Application Support/Physical Go/LaserDriver/6fc7389e95e42c7d05f137cc3a524e28626cb51d-app0304-acquisition-search-v1; manifest63ae9b2b89d6fa00624fb56f57245e048f2a51d7b35659b01995fafb7d15f9bf. All950files verified, native0.304/build305 binary unchanged, firmwarev44/runtime/calibration/binding/historicalorigin unchanged. Previousfe4b2ce package and controls backup retained.

ReleasedOrigin-only acquisition fallback keeps unknown fulltargetfootprint receipt, separately proves uniqueemptytarget and conservative0.20-cell aimregion in bothnative/opticalmaps. A fixed17x17motorgrid retainsstrictprogress and admits onlyexactexistingstep_planner results with originalbounds/caps/responseenvelopes. Nominal and prospective±3settledfullfootprint clearances required. Planninghealth/authority/budget/originalframeage guarded; actualfreshposttravel targetandlanding rechecked beforefirstSWEEP; firstactualdot mustbeexposedboard beforeordinaryfinecorrection. No thresholds loosened.

39focusedtests passed, including synthetic completeworker darkdeparture->real sparsequalification->ordinaryfinecommands->hold and changedtarget/stale/settlement/firstlight rejection. Independentreview no blocker. Exactretainedframe293 reconstruction replay selected2834/2203 delta14/36,92.95px travel under110px interiorcap, nominalclearance0.44024/settled±3clearance0.32290, aimregionseparation0.06768. Finalsearch56.8ms. Offlineassumedexactsettlement/reconstructedH293 (livecachedH266unavailable), notphysicalvalidation.

PreservegameSHA227d44f9c95f7c1ce359131ef697bc231915addf4d19d1472f59fdb98601847a; SEVENaccepted300/60/287/72/289/320/319. Black7R16complete; White8Q17point301pending/unplaced. PausedclocksB2756.719651083462/W54.51870345789939; interruption/rechecklaser_operation_fault retained. NoBlack7/White6/D4 replay. LastfullOFF1796358084.4302428; app/driverclosed afterinstall, noresetneeded.

Dave NOW confirmed currentattendance forabout15minutes, sevenstonesretained/White8unplaced. Rootstartingchecked physicalsession next, noextraREADYkeyword. Native trace/stage/progress andPHYSICAL_GO_SERIAL_RECEIVER_TRACE=1. Establish freshidentity/camera/OFF, normalRetryrequiredforpreviouslaser_operation_fault thenResume. GenuinependingWhite8 owns acquisition. Ifarrivalverified hold10minutes beforepromptingWhite8; stoponfault/fullOFF andpreserveadvancedgame. Root solehardwareowner; agentsfinished. Never treatold installedsixstone records ascurrentgame.

Evidence in /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203: validation/white8-measurement-departure.md, white8-measurement-focused.log, white8-measurement-independent-review.md, white8-measurement-planner-replay.json, acquisition-search-installation-verification.json. Installreceipt acquisition-search-release/host-install-snapshot-502902b89bc440f898e064e6203db46b/install-receipt.json. Sourcecommitted/pushedlocalorigin; no nativebuild, capturemigration/deletion/cloudaction or hardwareoperation duringinstallation.
<!-- /acquisition-search-installed-20261203 -->

<!-- white8-outline-audit-complete-20261203 -->
December 3 current offline work COMPLETE: user authorized proceeding with exact retained footprint/outline diagnosis. Root independently viewed camera-only dark frame293 and historical lit588, with no desktop screenshot. Cheaper agents independently checked pixels/nativefit and planner architecture. No production source, thresholds, installation, game, capture files or hardware changed. Installed fe4b2ce/native0.304 remains selected; host tree clean. Hardware remains confirmedOFF1796358084.4302428; app absence independently checked; no new attendance/startup.

White8 Q17 center is visibly empty. Independent White6 pixel ellipse center15.919–15.924/15.817–15.826 agrees reasonably with native15.92/15.80; no evidence of a coordinate/calibration-label bug. Full translated historical dot rectangle is0.51412x0.57457 cells and comes within0.007–0.042cells of independent visibleWhite6outline (native0.01355). No actual beam overlap demonstrated: retainedcurrentframe is dark. Red/core alternative hulls do not establish sufficient existing clearance, and originaldarkmedian was unavailable, so they are sensitivity diagnostics only. Do not shrink certified footprint basedon them.

Architectural finding: held departure demands final-target full-footprint exposed-board margin before alternate landing search, while existing bounded final_fine uses surface receipt diagnostically and reserves exposed-board proof for acquisition/learning. Separating final target vacancy from observation-landing clearance is a design issue, but alone DOES NOT solve this case. Exact archived request/pose2820,2167/nativeoccupancy replay with reconstructed frame293registration (2.14691px; originalcachedH266unavailable) skipped only targetmargin after verifyingemptytarget: directlanding overlapsstone; alternatives16,14 and17,15 have adjustedclearances0.18585/0.18408 below0.25. No candidate reached settlement/prelight. A further bounded hypothetical permitted temporary retreat fromfinaltarget within SAMEexistingneighborhood: extra17,16 candidate waypoint2843,2167 increasedtargetdistance57.54→81.11px but clearance0.09700 failed. No evidence-supported first measurement route under existing bounds. No broadsearch, larger motion/clearance limits or guardsdisabled in production.

Do not repeat the unchanged live attempt. Next engineering task is a separately reviewed occupied-origin optical acquisition/planning design demonstrated against this retained case, with current target vacancy and actual measured clear landing kept distinct; additional geometry/pose evidence may be needed. This check provides no release-ready route. No reset/recalibration/stonemovement requested.

Preserve SEVENacceptedpoints300/60/287/72/289/320/319; Black7R16 accepted; White8Q17point301 pending/unplaced. CurrentgameSHA227d44f9c95f7c1ce359131ef697bc231915addf4d19d1472f59fdb98601847a, pausedclocksB2756.719651083462/W54.51870345789939; laser_operation_fault interruption/recheck remain. Eighthistoryentries include pendingWhite8. Earlier sixstone hashes/clocks are historical.

Evidence /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/white8-outline-audit.md with exactpixels/script/numericJSON, white8-frame293-occupancy.json; white8-departure-review.md and white8-departure-counterfactual.py/.json. Root verified unchangedgameSHA. CaptureStorage contract read androotqueried beforeimageaccess; no migration/deletion/cloudtransfer. All delegated checks completed.
<!-- /white8-outline-audit-complete-20261203 -->

<!-- white8-clearance-refusal-20261203 -->
December 3 latest physical result: fe4b2ce/native0.304 startup accepted Black7 once, then refused White8 before movement or illumination. User had placed Black7 before app launch. Seven accepted physical stones are points300/60/287/72/289/320/319. Black7 point319 displays R16 with current orientation3. White8 point301 (raw col16,row15) displays Q17 and is PENDING, unplaced. Eight history entries include the pending AI move; do not confuse this with eight accepted stones. Root initially mislabeled Black7 Q17 in chat, then corrected it. Preserve all seven stones; do not repeat Black7 or White6.

Current game SHA227d44f9c95f7c1ce359131ef697bc231915addf4d19d1472f59fdb98601847a, UUID25D977E1-9A0D-4D10-AD48-0F45CC0CC876, pendingPlacement=true; paused clocks Black2756.719651083462 / White54.51870345789939, blackToPlay=true. guidanceInterruption and laserRecheckReason are laser_operation_fault. Do not restore the previous six-stone snapshot3934501. Installed fe4b2cef4c438606a779614d0f625a4137a0e9d1 manifest11c907b511712a2b404cb2c197637beb769e9502a2b27323652a73dbb7961b54 unchanged.

Worker accepted fresh dark geometry, selected historical R17 frame588 and read actual encoders2820/2167. Command ledger: monitored resume plus two POSE; zero GOTO, PREPARE or SWEEP. Error: Current target patch is occupied or unverified. The ten-minute hold did NOT begin. Exact retained-frame detector replay found all seven stones, no target overlap and no coordinate mismatch. Proposed target footprint0.51412x0.57457 cells failed neighbor clearance: Black point300 adjusted gap0.18217 and White6 point320 adjusted gap-0.02645 vs required>0.25. Black7point319 adjusted gap0.50103 passed. This is a target footprint/neighbor-clearance refusal, not a new thermal, heartbeat or camera timeout. The receipt labels first failing stone as nearest, although White6 is geometrically nearer.

Full OFF confirmed1796358084.4302428, AimControlv44OFF, controller_error/close_error/runtime_failure null, receiver stopped. Driver, observer and actual app process exited; camera off. Recording/warning feedback disabled. No USB reset indicated. No motion, recalibration or new code changes this run. User need not remain at board for offline analysis; do not restart on the earlier attendance reply.

Next bounded OFFLINE check: independently compare White6 fitted polygon (fit center15.92,15.80) and projected historical dot footprint against exact retained calibration/pixels, distinguishing true clearance from projection/classification bias. Target check occurs before alternate landing search, so detouring alone cannot fix it. Do not relax margin or alter stones to force a hold. Review any resulting change before a new attended attempt on pending White8. All delegated work for this diagnosis is finished.

Evidence under /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203: attended/1796357912823098000/shutdown-summary.json and game-after.json; validation/white8-target-clearance-refusal.md includes exact replay. Driver /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796357971741406000; worker events/1796358026763098000-feedback-13/result.json; frame293 retained in optical-failure-evidence/attempt-00, SHA497fefc772e98889ec4fbf1a4a88f23ae5a64aa1b524814ceae2d8803ee86fa3. Native trace /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/CameraLatency/1796357912823098000. Capture contract read/root queried; no desktop screenshots, capture migration/deletion or cloud action.
<!-- /white8-clearance-refusal-20261203 -->

<!-- occupied-restart-installed-20261203 -->
December 3 current: host fe4b2cef4c438606a779614d0f625a4137a0e9d1 is installed and independently verified. Package /Users/dave/Library/Application Support/Physical Go/LaserDriver/fe4b2cef4c438606a779614d0f625a4137a0e9d1-app0304-occupied-restart-v1; manifest SHA 11c907b511712a2b404cb2c197637beb769e9502a2b27323652a73dbb7961b54. Signed native 0.304/build305, firmware v44, runtime profile, calibration and original White6 endpoint are unchanged. Predecessor d2cf13e package and selector backups retained. No hardware or app activation during this work.

A separate ReleasedOrigin policy admits one genuine White8 startup in the same game using historical exposed-board R17 frame588 at pose2820/2164. It does not replay White6, D4 or move back to the origin. Fresh encoders must be within the existing inclusive three-count departure allowance; last tilt2167 is at that boundary. Current dark geometry/occupancy, bounded dark movement, measured vacant landing and first actual exposed-board dot remain required. First optical expiry terminates this startup before generic relight; later ordinary recovery is unchanged. Certificate is limited to the explicit attended minimal experiment; no new permanent calibration or learned anchor.

32 focused offline tests passed using synthetic camera/controller/surface outcomes and production worker paths. Independent review caught and closed a stale first-light retry bypass, with regression. A separate probe used the actual archived correspondence and prior with synthetic current occupancy: one sampled target passed, three refused. This proves conditional admission only, not that arbitrary White8 can be reached. Do not weaken the planner or force a target if live admission refuses. Root verified all944 package files, selected manifest/launcher, exact saved game and unchanged app binary. No claim of physical hold success or solved intermittent camera/serial delay.

Current game SHA3934501ba47be0ce9cd1b8f360239284602148d1121c1a074c42d2fd4dc52a00, UUID25D977E1-9A0D-4D10-AD48-0F45CC0CC876. SIX accepted points300/60/287/72/289/320; White6 R17 accepted, pendingPlacement=false, Black7 next. Paused clocks Black2751.902141125407 / White40.11891245795414. App/driver/camera remain closed; prior full OFF receipt1796355923.4062958 remains latest hardware action. Cables reconnected, no reset indicated. Preserve all stones and current game; no recalibration or empty-board assertion.

Next: current attendance question is pending for about15minutes. WAIT for reply before app/camera/driver startup; no extra READY keyword from user. Start selected launcher with PHYSICAL_GO_SERIAL_RECEIVER_TRACE=1 and native stage/progress traces, establish current identity/clear geometry/healthy OFF then normal gameplay. Prompt Black7 only after startup is healthy. Genuine White8 target owns the new admission. If reached, hold the dot ten minutes while user attends, measuring blank intervals, camera/thermal age, serial stalls and exact fault reasons; only then prompt White8 placement. Any refusal/fault stops for confirmed full OFF and evidence review; no automatic reset/retry. Save advanced game and clocks rather than restoring this snapshot. Confirm actual app exit after shutdown.

Evidence under /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203: validation/released-r17-restart.md, released-r17-independent-review.md, released-origin-focused.log, released-r17-geometry-probe.json, occupied-restart-installation-verification.json; occupied-restart-release/host-install-snapshot-56575dd926f64f3780d9d8b112b1a425/install-receipt.json. Source committed and pushed to local origin; delegated jobs completed. Capture contract acknowledged and installed-root check passed; only one6231-byte pinned historical metadata JSON copied into package, no image access/migration/deletion/cloud action.
<!-- /occupied-restart-installed-20261203 -->

<!-- long-hold-startup-prerequisite-20261203 -->
December 3 latest: user proposes another longlaserhold. Ten-minute nextAI-target hold suggested conditionally, but offline review found NO existing supported cold-start admission for White8 with sixstones retained. Do notadvanceBlack7 yet. Currentusable opticalanchor was in-process only; savedanchor has differentcamera/setup/model. Initialanchor2397/2381 mismatches current2820/2164, andstationaryendpointfallback is immutableWhite6/R17-specific. Targetlesshelddark doesnotcreateopticalanchor. Existing --initial-spot-only qualification requires EMPTYBOARD in allmodes, so cannot run as-is; never falselyassertemptyboard orretargetoldevidence. No hardware,app,game orsource change occurred.

Next offlinework: review current-pose acquisition onoccupiedboard withfreshdarkscene, actualencoders, unambiguousspot/surface andboundedfirstdeparture, preservingstones/game. Fullread-onlyfindings: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/long-hold-startup-admission-review.md. Hardware remainsconfirmedOFF frompreviousshorttest; app/driverclosed; allagentsdone. Currentgame3934501ba47be0ce9cd1b8f360239284602148d1121c1a074c42d2fd4dc52a00, sixaccepted, pendingfalse, Black7next, pausedclocks2751.902141125407/40.11891245795414. Installedd2cf13e/native0.304 unchanged. Ten-minutehold question wasaskedbeforefindingblocker; technicalprerequisite supersedesstartup basedonthatreply. Noreset/recalibration/boardemptying requested.
<!-- /long-hold-startup-prerequisite-20261203 -->

<!-- short-dark-hold-pass-20261203 -->
December 3 CURRENT attended result: installedhostd2cf13e/native0.304 short diagnostic PASSED normal startup, targetless dark holding and clean shutdown. Initial paused OFF interval about105s followed by fresh OFF revision. Held-dark observed95.94s; both motors15–17C; maximum observer-derived causal thermal age350.03ms. No illumination confirmed; no new stone requested. No current-session host fault, receiver exception, firstHBoverdue or controllererror. Heartbeat suppression FALSE: the lateHBfault did NOT recur, so faulted receive-only shutdown was not exercised on hardware. Its33offlinechecks remain evidence for that branch. Do not claim intermittent latency eliminated or indefinite stability.

Full controller OFF verified1796355923.4062958, AimControlv44OFF, controller_error/close_error/runtime_failure null, receiver stopped. Recording/warnings disabled. App exit was checked after normal quit and any remaining verified app process terminated; driver/app/camera/observer CLOSED. No USB reset indicated; cables may remain connected. Existingphysicalpower-disconnect checkpoint below is historical; user reconnected for this test.

SIX stones remain300/60/287/72/289/320. White6accepted, pendingPlacementfalse, Black7next. NEW currentgame SHA3934501ba47be0ce9cd1b8f360239284602148d1121c1a074c42d2fd4dc52a00; pausedclockBlack2751.902141125407/White40.11891245795414. Previousfaultrequirements cleared normally; guidanceInterruption/laserRecheckReason absent. Clock advanced during diagnostichumanturn; do NOT restore old97f snapshot/clocks. No recalibration or endpoint replay.

Session /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/attended/1796355649220970000, shutdown-summary.json. Driver /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796355686300308000. Native timing /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/CameraLatency/1796355649220970000. Observer logged23startup rows of priorproducer3801EF3D faultstatus; excluded from current-session result by producer and timestamp. CurrentproducerD95E6B01-C4D4-492E-947B-DFE9D6BBA6C6. Installedmanifestd6bdeb476635d19520a75661a5fcfc79775398920caed925abf0c78d52881122 unchanged. No furtherhardwareaction withoutcurrentattendance. Nextwork: preserve this healthybaseline, investigate intermittenthostdelay; ordinaryplay beyondBlack7 requires valid newtargetadmission, inheritedendpoint2820/2164 remainsR17-specific.
<!-- /short-dark-hold-pass-20261203 -->

<!-- off-receiver-installed-20261203 -->
December 3 CURRENT: OFF receiver repair d2cf13ecca6ef8786fedf9ab96a9fcbecc3245a8 INSTALLED and root-verified. Package /Users/dave/Library/Application Support/Physical Go/LaserDriver/d2cf13ecca6ef8786fedf9ab96a9fcbecc3245a8-app0304-off-receiver-v1; manifest SHA d6bdeb476635d19520a75661a5fcfc79775398920caed925abf0c78d52881122. Signed native0.304/build305 remains byte-identical, firmwarev44/runtime/calibration unchanged. Launcher and selector updated; prior77c87a package preserved. Exact936-file inventory, app signature/capture-root checks and offline launcher passed; prior33focusedtests and rootreview pinned. No new suite/build or hardware action.

App closure correction: installer caught remaining PhysicalGo PID94240 despite earlier AppleScript quit. Game/UI verified paused and byte-unchanged; repeated normal quit did not close it. Root sent SIGTERM to that exact verified process and confirmed absence before successful installation. Earlier claims that the app/camera had closed immediately after the last test were inaccurate. Driver and observer had closed. No capture cleanup occurred. App and driver now VERIFIED CLOSED.

Both computerUSB and externalpower remain disconnected per last user confirmation; dotdark. Asked user to reconnect BOTH and confirm current attendance only if available for roughly five-minute check; WAIT for reply before launch. No extra READYkeyword. Six accepted stones preserved300/60/287/72/289/320; White6complete, pendingPlacementfalse, Black7next. Game SHA97f00ec9502b9a93597ea2887016f412cfe3a95065917a5586ff13e5519b36d0; clocksBlack2656.780796542298/White40.11891245795414. No move/recalibration.

Next attended plan: validation/off-receiver-next-live-plan.json under /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203. Trace env PHYSICAL_GO_SERIAL_RECEIVER_TRACE=1, native stage/progress traces as before. Initially paused OFF for up to90s, then normal Retry and require fresh exactOFF; any fault ends test for receipt inspection. If healthy and still attended, optionally90s targetless held-dark telemetry, no stone placement. Stop with confirmedOFF and verify app process exit, not merely successful quit-script return. Recorded endpoint2820/2164 remains R17-specific historical evidence, not new-target authority. Underlying140ms write-window delay remains unresolved. Repair preserves100msdeadline/fault latch and blocksnormalcommands while retaining reception forOFF/STATUS; no automatic recovery/relight. Physicalvalidation pending.

Receipt: off-receiver-host-release/host-install-snapshot-0e4da783dac6470d885055a75763986c/install-receipt.json. Rootverification: validation/off-receiver-installation-verification.json. Allagentsfinished. Earlier checkpoints below are historical.
<!-- /off-receiver-installed-20261203 -->

<!-- offline-off-receiver-repair-20261203 -->
December 3 current offline checkpoint: user confirms BOTH computerUSB and externalpower cables unplugged, dotdark. Hardware physicallyOFF; all app/camera/driver/observer processes closed. Keep both cables disconnected. Six accepted stones and paused clocks unchanged; gameSHA97f00ec9502b9a93597ea2887016f412cfe3a95065917a5586ff13e5519b36d0, pendingPlacementfalse, Black7next. Historical software shutdown remains unconfirmed; physical power removal is separate evidence.

Offline repair committed d2cf13ecca6ef8786fedf9ab96a9fcbecc3245a8 in work/warm-camera-recovery-20261203/host. Exact diff versus installed77c87a SHA9a4e74ade4c4a45bed90b905a13dcb1519d39408192d814c5fea3e4928f53019. Fully written first-attempt receiver HB that exceeds unchanged100ms deadline latches fault underwriterlock, blocks ordinary commands, suppressesfutureHB, and retains reception for existing freshOFF/DONE + exactSTATUS confirmation. Originalfault persists through cancellation/readerrors. Partial/uncertain/error writes retain stricttermination. No auto recovery/relight or timeout change.

Baseline socketpair regression reproduced unconfirmedOFF; candidate33focusedchecks passed in1.651s with actualreceiver + HardwareBackend.confirm_off. Rootsource review foundnoblocker. This is syntheticcontroller/hosttest, not hardwarevalidation or a fixfor initiating140mswritewindow. Evidence under /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation: late-heartbeat-off-before.log, late-heartbeat-off-focused.log, late-heartbeat-off-root-review.md. Allagentsdone. Installedhost77c87a/native0.304 remainunchanged; candidateUNINSTALLED. Next: stage/review/install thissmallhostrepair before anotherattendedrun. No newcamera/deviceaction thisturn.
<!-- /offline-off-receiver-repair-20261203 -->

<!-- physical-power-disconnected-20261203 -->
December 3 latest user confirmation: BOTH the computer USB cable and external power cable are unplugged, and the red dot is dark. Physical hardware OFF is confirmed by this disconnection. Keep both cables unplugged during offline repair; no reconnect/startup requested. App, camera, driver and observer are closed. The historical failed software shutdown receipt remains full_off_verified=false; do not relabel it as a successful controller acknowledgment. Six stones and paused clocks remain byte-unchanged (gameSHA97f00ec9502b9a93597ea2887016f412cfe3a95065917a5586ff13e5519b36d0), Black7 next.

A cheaper agent is implementing only the offline receive-only fault-latched repair and focused regression described in validation/latest-startup-off-failure.md. Preserve the HB write deadline and original fault, suppress subsequent heartbeats, retain reception only so existing OFF/DONE plus exact STATUS can be verified. No automatic relight/recovery, installation or hardware action authorized by this checkpoint. Root will review the candidate. Installedhost77c87a/native0.304 remain unchanged.
<!-- /physical-power-disconnected-20261203 -->

<!-- runtime-fault-startup-failed-20261203 -->
December 3 latest attended attempt FAILED BEFORE MOTOR HOLD. Installed host77c87a/native0.304 camera preflights passed, initial controller OFF confirmed at1796351421.348. The native app remained paused with OFF requests only; no stone or clock changed. Normal Retry produced revisions5/6, but OFF acknowledgements were unavailable. Driver closed1796351604.202802; full_off_verified FALSE, final raw OFF receipt null. App/camera/observer are now CLOSED. Do not claim confirmed hardware OFF. User was asked to disconnect the computer-to-OpenRB/Arduino USB and leave it disconnected; reply PENDING. No further hardware startup.

Captured cause of acknowledgement failure: host receiver's HB write at monotonic2609408.083265 returned3/3bytes after140.318ms (threadCPU0.060ms), exceeded100ms write-completion deadline and killed sole receiver at2609408.223665. Later OFF writes returned4/4bytes but no receiver remained to observe acknowledgements. This predates Retry/failure publication by about137s. Underlying OS-write/scheduling delay remains unresolved; no temperature or thermal payload implicated because held-standby never started. New first_runtime_failure diagnostic preserved evidence. Keep deadlines/fault handling intact while designing a receive path capable of verifying OFF after heartbeat-write failure.

Game SHA97f00ec9502b9a93597ea2887016f412cfe3a95065917a5586ff13e5519b36d0 unchanged: six accepted300/60/287/72/289/320, pendingPlacementfalse, Black7next, clocksBlack2656.780796542298/White40.11891245795414. Driver evidence /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796351418725754000. Session/shutdown summary /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/attended/1796351292313646000. Offline cheap agent completing validation/latest-startup-off-failure.md; no new code/install. No USB reconnection requested. This supersedes earlier hardware-OFF/ready-for-test checkpoints below.
<!-- /runtime-fault-startup-failed-20261203 -->

<!-- runtime-fault-host-installed-20261203 -->
December 3 current checkpoint: diagnostic host 77c87a5749a2ecb2597ca58f66956c01dd9f3d47 is INSTALLED. Manifest SHA 3270dd7e5ede59439397e609c469b94420da9c383581521faead3d74fe612030. Package: /Users/dave/Library/Application Support/Physical Go/LaserDriver/77c87a5749a2ecb2597ca58f66956c01dd9f3d47-app0304-runtime-fault-context-v1. Launcher and selector updated; predecessor preserved. Signed native 0.304/build305 is byte-unchanged. Firmware v44, runtime settings, calibration and capture registry unchanged. Root acknowledges CaptureStorage contract; no migration or cleanup.

Hardware, app and camera remain OFF/CLOSED. Six accepted stones preserved, including White6 R17; pendingPlacement false, Black7 next. Game SHA 97f00ec9502b9a93597ea2887016f412cfe3a95065917a5586ff13e5519b36d0; paused clocks Black2656.780796542298/White40.11891245795414. No USB reset indicated. Awaiting reply to current attendance question for roughly five-minute diagnostic, initially targetless held standby with the dot off and stones untouched. Root is sole hardware owner; no extra READY keyword.

At attended driver launch set PHYSICAL_GO_SERIAL_RECEIVER_TRACE=1. This diagnostic preserves raw thermal packets, write/ACK timestamps and receiver timing on first current runtime failure. Existing 42 focused tests and independent source review passed; offline stage and final 931-file installed inventory passed. No timeout or control-policy change; underlying latency cause remains unresolved. Optional native0fc4112 remains unbuilt/uninstalled. Observer now archives native first-health immediately as well as first host fault of each category, fenced by current session and producer. No observer is running.

Recorded endpoint2820/2164 is inherited R17-specific evidence, not authority for arbitrary new targets. Do not replay White6/D4 or recalibrate unnecessarily. Investigate normal new-target admission before subsequent AI guidance if needed. Verification: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/runtime-fault-host-installation-verification.json. Install receipt: runtime-fault-host-release/host-install-snapshot-44482aff9fca4f89bb3c4ebb057af7c7/install-receipt.json under the same workroot. Earlier checkpoints below are historical.
<!-- /runtime-fault-host-installed-20261203 -->

<!-- offline-delay-simulations-20261203 -->
December 3 CURRENT offline checkpoint: user prioritizes identifying delay over adaptive temperature timeouts and explicitly requested cheaper-agent in-silico timing. No freshness/temperature/watchdog policy changed. Hardware/app/camera remain CLOSED/OFF. SIX accepted stones and paused game SHA97f00ec9502b9a93597ea2887016f412cfe3a95065917a5586ff13e5519b36d0 reverified unchanged; White6 complete, nextBlack7. No USBreset indicated.

Measured live attribution: ACK3417 dispatch to pair3418 final host receipt423.673ms versus prior111.262ms, locating312ms extra upstream of supervisor validation/publication. Receipt-to-fault-status219.023ms. Raw3418 firmware/header/ACK details were not retained, so firmware sampling, USBdelivery/backpressure and hostreceiver delay remain unresolved. Host optical alignment was NOT running in targetless heldstandby; do not attribute this episode to OpenCVthreadpool without new evidence.

Cheap-agent real-host socketpair experiment (5.40s total, threecases) used actualreceiver/thermalparser/statuspublisher: baseline pair send-to-status48ms; induced430ms conditionwait ->475ms visibility and496ms HB gap; inducedPythonCPU ->211ms visibility whileHB max115ms. Syntheticpeer omittedfirmwarewatchdog, camera guardwaslease-only, Pythonreader10ms replacednative100ms poller. These distinguish mechanisms; not a fullsystem reliability pass.

Actualproduction-firmware simulator: nominal5msregister replies ->125ms pair; 10ms ->245ms; uniform29ms replies triggeredpose_stale OFF203ms (naive14x30ms healthyreport argument invalidforthiscase). DelayedACKdelivery orCDCoutput each yielded425ms pair withHN10/healthy18C fixture andnofault. Injectedmechanisms, notproof oflivecause. Artifacts/limits pinned in validation/offline-delay-experiments-index.json, receiver-timing-experiment/report.md, validation/firmware-thermal-cadence-report.md and placement-stop-thermal-timing-attribution.md under /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203.

Prepared diagnostic-only host77c87a5749a2ecb2597ca58f66956c01dd9f3d47, UNINSTALLED: existingPHYSICAL_GO_SERIAL_RECEIVER_TRACE=1 nowpins firstcurrentnonRejected runtimefailure beforecallerOFF: bounded96rawrowthermal tail,80writes, frozenreceivertrace via memorycopies/no newlocks orIO. Exports finite sanitized first_runtime_failure through existingchildshutdownreceipt, surviveslaterrotation.42focusedtests passed; independentread-onlyreview +root exactdiffmatch43c427c3e8a686e00758cc14afb8a991650446b96a306ee46ef8eff20e7bb025. Source committed/pushedonlytoexistingLOCALorigin. No newappbuild/release/install/deviceaction. Allagentsfinished.

Installedhost stillf1cfb8a manifestd0e7e0fd9df9c871f773cb6c710b875653e1b7381e43711b9ec88fcdcce533f1 with signednative0.304. Optionalnative0fc4112trace also remainsunbuilt. Next concrete step: stage/review newdiagnostic host beforeinstallation and anotherattendedrun; preserve current6stonegame and recordedendpoint, noD4/recalibration. Do not claimthe underlying latencyfaultfixed.
<!-- /offline-delay-simulations-20261203 -->

<!-- six-stones-accepted-20261203 -->
December 3 CURRENT attended result: White6 atR17 ACCEPTED ONCE. Six verified stones are now300/60/287/72/289/320, pendingPlacement FALSE, next logical turnBlack7. Do NOT resume oldWhite6 guidance or restore five-stone snapshots. Game25D977E1-9A0D-4D10-AD48-0F45CC0CC876 savedSHA97f00ec9502b9a93597ea2887016f412cfe3a95065917a5586ff13e5519b36d0; paused clocksBlack2656.780796542298/White40.11891245795414. Appfaultpaused afterplacement; game/historypreserved.

Hostf1cfb8a/native0.304 actual camera recovery observed after~321s: oldpoint14 -> standby17 -> point19, samecontroller sessionDDCF0FBE. Reported illumination gap7.0036s; warmrecovery improved but is STILL TOO SLOW. Scheduled geometry-refresh blanks2.5–3.9s also remain. No controller heartbeat fault reproduced; new receivertrace first_overdue=null, first_controller_error=null. Do not claim indefinite stablehold.

Postplacement native first-health snapshot at1796348899.890916 identifies exact expiredCausalAge: sample3417 upperage274.083ms + statusage490.172ms =764.255ms vs750ms limit. Bothmotors18C; run reported15–18C. This is stale MOTOR-STATUS DATA, NOT OVERHEATING. Native persisted thermal_telemetry_unavailable and paused. Host separately reported camera_frame_stale frame4500 age612.767ms vs600ms around1796348899.898. Detailed chronology underofflineanalysis; avoid conflating latepublication with faultonset.

Hardware fullOFFverified1796348951.4250405; controller_error=null, close_error=null, receiverclosed. Driver/app/camera/observerclosed. NO USB RESET INDICATED. Rootsolehardwareowner; noadditionalstartup withoutcurrentattendance. Firmware/runtime/calibrationunchanged; endpoint2820/2164 retained. No screenshots, capturedeletion/migration/cloudoperations.

Evidence: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/attended/1796348281798270000/shutdown-summary.json and first-health-17E15685-F0BD-497C-96AC-C6D8BE702F81.json. Driver /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796348363594675000. Nativearchives under /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/CameraLatency/1796348281798270000-fault-archives. Installedhostf1cfb8a manifestd0e7e0fd9df9c871f773cb6c710b875653e1b7381e43711b9ec88fcdcce533f1 remainsselected; optionalnative0fc4112traceunbuilt/uninstalled. Userasks whythermalfault: explained18C actualreadings and764ms freshnessrejection, notheat. Nextofflinefocus: whydataarrival delayed, avoid misleading faultlabel and unnecessary gamepause, reduce7sec opticalrevalidation path without weakening fresh-proof checks.
<!-- /six-stones-accepted-20261203 -->

<!-- heartbeat-driver-installed-20261203 -->
December 3 CURRENT: host-only successor f1cfb8a52fe2116bc274f5bbd1843110f5de2312 INSTALLED and independently verified; manifest d0e7e0fd9df9c871f773cb6c710b875653e1b7381e43711b9ec88fcdcce533f1. Installed path /Users/dave/Library/Application Support/Physical Go/LaserDriver/f1cfb8a52fe2116bc274f5bbd1843110f5de2312-app0304-heartbeat-receiver-v1. Launcher/selector updated; prior release preserved. Signed native0.304/build305 d121fab remains BYTE-UNCHANGED; testedda9 native pairing receipts explicitly inherited, not represented as new-host physical evidence. Firmwarev44/runtime/calibration unchanged. All hardware/app/camera CLOSED/OFF; no startup occurred during this update.

Includes reviewed TA predispatch recovery fix28fa5d3 and opt-in bounded receiver diagnostics. PHYSICAL_GO_SERIAL_RECEIVER_TRACE=1 MUST be set for next diagnostic driver launch. Trace records HB scheduling/select/read/condition/write-lock boundaries with monotonic+threadCPU, pins first>=400ms gap and first parsed controllererror, exports through child-shutdown.json diagnostics.serial_evidence.receiver_timing. No thresholds/scheduling policy changed.39 focused receiver/writer/receipt checks,19 independent checks and final host-only candidate36 touched-path checks passed; TAfix had55 focused/9 independent checks. New optional native admission trace0fc4112 passed79 checks but is UNBUILT/UNINSTALLED to avoid an unnecessary app rebuild for this heartbeat experiment.

The actual512ms live HB gap cause remains UNKNOWN. Concurrent native off-CPU delays measured; no matching sleep/thermal/pressure/stall event found in narrow retained systemlogs. Do not claim reliable indefinite hold or recovered physicalsuccess. Next test is diagnostic. Root solehardwareowner; allsubagentsfinished, avoid builds/stress tests duringlive measurement.

Game unchanged SHA87d0310e7a2f2083e0fde2ab592fcab21e9051dcb82a453dce09b135fdb5be3d: fiveaccepted300/60/287/72/289, White6 R17(point320) pending/unplaced; Black2205.8959491257556/White40.11891245795414. Endpoint2820/2164 retained; no D4/old2503 replay or unnecessary recalibration.

WAITING for user: asked whether available forshortdiagnostic and to reconnect controllerUSB because priorheartbeatfaultlatched. Userasked whichcable. Clarified computer-to-OpenRB150 USB DATA cable (Arduino-compatible board running motors/laserfirmware); awaitingreconnected+atboardreply. Hardware staysOFF untilthen, no extraREADYkeyword. Reverify identitiesafterreset; do notassumeoldportnumber. Evidence: validation/heartbeat-driver-installation-verification.json and validation/heartbeat-diagnostic-test-plan.json under /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203. Installreceipt: host-only-release-preparation/host-install-snapshot-154fbf7c2d9e4937bcf3b29ec77b7349/install-receipt.json. Prior failedtest/shutdownhistory follows.
<!-- /heartbeat-driver-installed-20261203 -->

<!-- warm-recovery-live-failed-20261203 -->
December 3 CURRENT: attended 0.304/build305 R17 hold FAILED. Hardware full OFF verified, serial driver/receiver closed, app/camera closed; recording/warnings disabled. Controller heartbeat fault remains latched; do not reopen/reset for another test now. Five accepted stones unchanged; White 6 R17 point320 remains pending and UNPLACED. Saved game SHA87d0310e7a2f2083e0fde2ab592fcab21e9051dcb82a453dce09b135fdb5be3d. Clocks Black2205.8959491257556 / White40.11891245795414; preserve these current clocks, do not restore earlier snapshots.

First failure: at unix1796345704.991, predispatch TA validation rejected cached camera evidence at615.117ms against600ms. Zero bytes sent; LeaseGate.send_auxiliary revoked before warm recovery could run, forcing full OFF/cold restart. Qualified recovery bypass is fixed OFFLINE in host28fa5d38c6fa38af58251e6463d9356d47d62c08: proven zero-byte predispatchTA expiry enters existingSB, then the same pendingACK is serviced under the new generation. Missing/uncertain/partial/completed-write failures retain fullOFF.55 focused checks and9 independent checks passed; root matched reviewed diff SHA bfaa65d58cd48c19f33d73bd984a6fe9a049da756087529f0d0cd7dfe7ef517d. UNINSTALLED, not physically tested. Reports: validation/ta-predispatch-expiry-report.md and ta-predispatch-expiry-independent-review.md. Second failure was reported at1796345849.4: controller heartbeat_timeout gpio_high_ms=16196. A512.215ms host heartbeat-write gap exceeded the400ms watchdog. Coordinator OFF completed at5848.8065, BEFORE native camera-stale OFF publication at5848.9439. Camera processing slowed concurrently; underlying receiver delay/common cause is unproven. See validation/second-heartbeat-fault-report.md. Do not claim recovery/stability passed. White6 acceptance was not tested. Ordinary scheduled geometry refreshes also produced roughly3s status intervals, separate from these failures.

Shutdown fullOFF receipt1796345944.6323102, close_error null, receiver_alive false. Evidence: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/attended/1796345149861783000/shutdown-summary.json. Driver run: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796345399159151000. Native second-fault archive: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/CameraLatency/1796345149861783000-fault-archives/first-event-1796345849404511000. First-fault native ring was lost to rotation after observer archive permission failure; host serial evidence is retained. Replacement observer archived second fault and is now stopped.

Installed0.304/host7e21ad0 remains installed, firmware/runtime unchanged. Root sole hardware owner; cheaper agents work OFFLINE only. Completed: narrow TA write-boundary fix/review and bounded heartbeat/native diagnoses. Remaining: classify the half-second receiver delay; add bounded receiver timing and exact native warm-rejection evidence before another reviewed release/live test. The concurrent native detector stage took452ms wall/37ms thread CPU; capture detach311ms/4.7ms. Exact wait/scheduling cause remains unproven. See validation/second-camera-delay-analysis.md. All delegated jobs finished. No more user reset requested this turn. Future startup requires current attendance, no extra READY keyword. Retain endpoint2820/2164, no D4 replay/recalibration. Historical installation/offline success below does not supersede this failed physical result.
<!-- /warm-recovery-live-failed-20261203 -->

<!-- warm-recovery-installed-0304-20261203 -->
December 3: Physical Go0.304/build305 INSTALLED and root-verified, app/camera/controller remain CLOSED/OFF. Built native d121fab4b6a87619b0d1613d41029bdedbba45b0; tested native da9e15eb623d7decfb03e25254b795782d1dfaab differs only in a corrected cold-path test fixture; all191 application compile inputs byte-identical. Signed binary SHA5d8b634714a1c731ab33fd25d9aa87f4dc32c7ac5d0e65b80842b29127e9187e, sourcehash15573b22b45391afe48fea58224167b606bf6cc6ab49d9032f5e226e15228eb4. Selected host7e21ad0305f9b25d21b2726ab03f9a565fbc962a at LaserDriver/7e21ad0305f9b25d21b2726ab03f9a565fbc962a-app0304-warm-camera-recovery-v1; installed manifest84da424e020860ee2e01a131f63ead63bca756b6d917503a692a9ac0a46ade19. Launcher updated. Firmwarev44 and runtime settings unchanged.

The existing native recovery state machine now supports retained camera recovery. Fixed native-first skippedSB, premature host rejection of pending dark telemetry, exact target formatting, stale real safety-manifest latching, and old-revision cold restart after fallback. Actual native requests drove host point-worker geometry/detector and simulated firmware to relight in both orders; shifted dark geometry refused illumination. Actual host statuses returned to native exact-target resume. Synthetic camera/thermal timing and simulated motors/USB: physical latency and long-run camera stability remain UNPROVEN. Qualified camera recovery retains1.5s deadline;600ms live-camera/750ms thermal limits unchanged. Progress diagnostics from f778428 included to investigate remaining publication gaps, not claimed as underlying stall fix.

All focused release/native/paired/host checks green. Earlier supervision/cold-recovery fixture failures were corrected without weakening their assertions. Installation preserved212 protected files including exact game SHA970cb04e4edfed22124d23303184c346208d95fa140882e57c51551c23dfe590, game25D977E1-9A0D-4D10-AD48-0F45CC0CC876, five accepted stones, White6 R17(point320) pending, Black1831.8027114174329/White40.11891245795414 seconds. Capture-root installed check passed; no migration, deletion or cloud action. Root remains sole hardware owner.

Dave has been asked whether he is at the board. WAIT for attendance before startup; existing authorization applies, no extra READY keyword. Use current recorded endpoint2820/2164 tolerance[8,5], last observed2820/2167; do not replay D4 or old2503/2077 and do not recalibrate unnecessarily. Next live test: six-minute healthy R17 hold, measure any actual brief blank/resume, then White6 placement/one camera acceptance if Dave remains available. Set PHYSICAL_GO_CAMERA_STAGE_TRACE=1 and PHYSICAL_GO_CAMERA_PROGRESS_TRACE=1 with a new shared-root CameraLatency trace directory at attended startup.

Evidence: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/installation-verification.json; final-host-warm-recovery-receipt.json; native-host-status-final.json; next-live-test.md. Install receipt: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/release-preparation/install-native-pair-snapshots/6b7254a66b0c46fda96ead225b324da0/install-receipt.json. Rollback retained at /Users/dave/Applications/.PhysicalGo-0303-rollback-6b7254a66b0c46fda96ead225b324da0.app. All agents offline and finished; no competing device owner.
<!-- /warm-recovery-installed-0304-20261203 -->

<!-- host-warm-resume-20261203 -->
December 3: host prototype acd46e7785a00bb8ccab66ae3b51d7bbe321ea2d passes the bounded receipt-to-warm-resume test with real firmware simulator GS replies and synthetic camera/telemetry timing. Same-target fresh post-dark evidence permits RS to ready-dark RN10 without cold GA or motor/pose changes. Stale camera, hand, misalignment, wrong target, stale thermal data, changed pose and movement refuse resume. Fixed missing-receipt deadline regression passes. Found/fixed a host race: pending SB may still have fresh old I telemetry; permit only TA/QG supervision to consume dark updates, never treat I as dark proof. Strict dark receipt/resume guards remain. Existing native recovery state machine is extended in the uninstalled candidate; paired native/host relight remains UNPROVEN. No physical timing claim.

Evidence: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/warm-resume-report.md and warm-resume-result.json. Ten focused host unit tests pass. Host source committed; native source remains uncommitted. Nothing installed; hardware/app/camera OFF. Game SHA970cb04e4edfed22124d23303184c346208d95fa140882e57c51551c23dfe590 unchanged; five accepted stones, White6 R17 pending. Next narrow work: native-to-host recovery/optical relight integration, then release review and attended test. User asked about laser power: Orders.md specifies Quarton VLM-650-03 LPT; manufacturer rates it Class2, under1mW, not a measured output. No safety threshold changed.
<!-- /host-warm-resume-20261203 -->

<!-- approved-warm-entry-20261203 -->
December 3: user explicitly approved proposed-darkening-entry.patch; root applied it only to the offline warm-recovery host prototype after verifying source/patch hashes. No install or hardware startup. Bounded test now PASS for illuminated stale-camera -> host SB -> simulated firmware held-dark HN10 with unchanged positions/motor writes. Missing dark receipt plus repeated ordinary heartbeats cannot renew the fixed recovery deadline; expiry emits OFF and firmware replay confirms ON00/torque release. Fresh-frame relight and full native/host warm recovery remain UNPROVEN. This is synthetic command replay, not physical validation. Earlier OFF-expecting run/results retained; new result mode is --expect-darkening.

Evidence: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/approved-entry-report.md and approved-entry-result.json. Prototype remains uncommitted/uninstalled; no broad builds or new agents. Previous automatic rejection is not being bypassed: explicit user approval covered this exact prepared patch. Next narrow checkpoint: actual receipt consumption and same-target fresh-frame warm resume. App/camera/controller remain OFF, saved game SHA970cb04e4edfed22124d23303184c346208d95fa140882e57c51551c23dfe590 unchanged; five accepted stones, White6 R17 pending.
<!-- /approved-warm-entry-20261203 -->

<!-- bounded-warm-recovery-check-20261203 -->
December 3: bounded offline recovery check COMPLETE; result BLOCKED_AT_HOST_ENTRY. Production firmware simulated SB/QG/RS from illuminated IN11 to held-dark HN10 to ready-dark RN10 with unchanged motor positions/write count. Current host prototype's real stale-frame guard/point-worker path still emits fullOFF for the illuminated case; firmware replay confirmed ON00 and released torque. Fresh-frame relight NOT REACHED; missing-receipt fallback NOT EXERCISED. This is command replay with synthetic inputs, not native/host closed-loop or physical validation. No production changes, installation, hardware startup, new delegation or broad build. The previous rejected phaseI edit was not retried/bypassed.

Worker remains interrupted; prototype source remains uncommitted/uninstalled. Further implementation is stopped at this specific blocker. Report/results/source hashes: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/bounded-sequence-report.md and bounded-sequence-result.json. Root diagnostic candidate f778428 remains separately tested and uninstalled. Hardware/app/camera remain OFF. Game SHA970cb04e4edfed22124d23303184c346208d95fa140882e57c51551c23dfe590 reverified unchanged: five accepted stones, White6 R17 pending. Next work is a narrow review of the illuminated-to-confirmed-dark transition, not physical testing yet.
<!-- /bounded-warm-recovery-check-20261203 -->

<!-- offline-recovery-delegation-20261203 -->
December 3 offline follow-up: user authorized delegation of brief-camera-delay warm recovery to a cheaper model. Agent warm_camera_recovery owns isolated work/warm-camera-recovery-20261203/{native,host}; it acknowledged ownership. Paired implementation/tests are IN PROGRESS, not installed or approved for physical use. Root remains sole hardware owner. Root separately completed diagnostic candidate f778428 in work/camera-publication-gap-20261203/source: opt-in unfinished-stage progress and pending-safety queue/coalescing/rejection attribution.49 bounded trace checks,28 baseline/33 progress/9 disabled/33 no-capture pipeline checks,61 optimized worker-safety checks passed. Debug timing and sandbox failures are retained in the report, not hidden. Root and independent reviewer checked changes; no freshness/authority/game policy changed. Candidate NOT installed; no underlying stall fix claimed.

Report: /Users/Dave/Documents/SGF PLayer/work/camera-publication-gap-20261203/report.md. Latest fault analysis: /Users/Dave/Documents/SGF PLayer/work/camera-cache-attended-1796338474971796000/fault-analysis.md. Camera capture/main delivery continued; later analysis/safety completion was absent before the fault. Further progress tracing is needed to distinguish in-flight-stage stall from queue delay. App/camera/controller remain OFF, paused five-stone game and pending White6 preserved. No physical startup without renewed attendance; existing authorization applies, no extra READY keyword.
<!-- /offline-recovery-delegation-20261203 -->

<!-- camera-cache-attended-1796338474971796000-result -->
Latest attended result, December 3, 2026: native0.303/host97106f4 failed the long R17 hold after299.150s from first observed illumination, including scheduled dark refreshes. camera_frame_stale on frame3135, original capture age613.526ms against unchanged600ms gameplay limit. The2s setting applies only to processed optical results; it does not replace the gameplay camera/hand guard. Automatic first-fault trace archive succeeded. This release has NOT proved stable indefinite hold.

Test stopped: controller fullOFF verified1796338957.703370, driver exit0, receiver closed, no controller/close errors; app/camera quit. Game paused, five accepted stones preserved, White6 R17 still pending. Saved game SHA970cb04e4edfed22124d23303184c346208d95fa140882e57c51551c23dfe590; clocks Black1831.8027114174329/White40.11891245795414. Do not restore earlier game/clock snapshots.

Evidence and shutdown summary: /Users/Dave/Documents/SGF PLayer/work/camera-cache-attended-1796338474971796000/shutdown-summary.json. First-fault archive: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/CameraLatency/1796338474971796000-fault-archives/first-fault-1796338933694353. Offline investigation pending; no further startup without current attendance. Existing authorization remains; no extra user READY keyword.
<!-- /camera-cache-attended-1796338474971796000-result -->

<!-- camera-pixel-reuse-20261203-current -->
# December 3 — 0.303 installed; ready for attended R17 test, hardware CLOSED

Physical Go0.303/build304 is installed and independently verified, from native
`e645a5226f4999d1c6ba01d987a7eb223464ca31`. Binary SHA-256:
`cb045e4746a4e097bdf03a89cd24736e5b26c0df078ea73a24d9239399a1c562`;
Info.plist `7c181f361f73af2b532710affccb6fe4b5cf0784f847e3cf7747bc577baa9cde`.
Host successor `97106f4ae19ff4e5ef3324a43d29492ea1ab14e8`, manifest
`80aa9605425dc88acb156c4502a35e4d9d0cc85a16c55c300da5d2c551545204`, is selected at
`/Users/dave/Library/Application Support/Physical Go/LaserDriver/97106f4ae19ff4e5ef3324a43d29492ea1ab14e8-app0303-camera-pixel-reuse-v1`. Controller firmwarev44 and runtime profile are unchanged.

The app, camera, driver and observer are CLOSED. Controller fullOFF was last
verified at1796333287.9829185; no hardware was opened during this offline work.
Dave has been notified that the candidate is ready and asked whether he is at
the board. WAIT for his availability response before opening app/camera/driver.
No new READY keyword is required from him; root handles the launcher prompt
once attended. Root remains sole hardware owner. No USB reset is indicated.

Five accepted stones and the paused game are preserved byte-for-byte:
`f5447884186fed9ee0381bc9d03b83824cde3ea33ddc94981a9eb45d1c3fc3f1`.
Game25D977E1-9A0D-4D10-AD48-0F45CC0CC876; accepted points300/60/287/72/289;
six logical ledger entries include White6 R17(point320), still pending/unplaced.
Clocks Black1498.9884292925708 / White40.11891245795414. Calibration, perimeter,
empty reference, saved SGF, preferences and capture registry also passed preservation checks.

Native change reuses one exact captured CGImage's GrayFrame and raw detector
result between pending safety and full analysis. Every new capture is analyzed;
no approximate/noise frame hash is used. Current exposure, alignment, hand,
lighting and safety publication checks still execute with original capture
ages. All11 focused native suites passed, including64 cache checks; four Python
build/provenance/storage suites passed43 tests (initial skipped-smoke log retained,
then opt-in Swift smoke rerun passed). This is not the broad all-tests suite.

The endpoint loader initially rejected the new binary as designed. The reviewed
host successor admits only the exact old/new binary, source hash, source commit,
version and build tuple for the preserved b321/5882 endpoint. Historical evidence
bytes remain unchanged. Fresh encoder/geometry/dark-scene/dot checks still apply;
no new current optical authority or recovery travel is granted. All41 selected
host tests and the eight-stage exact native/host acceptance passed.

Latest actual qualified endpoint2820/2167, frame1972. The retained endpoint
binding2820/2164 with[8,5] tolerance admits recorded[0,3] drift, subject to new
startup proof. Do not replay D4/old2503/2077 or recalibrate unnecessarily.
Next attended test: launch with stage/latency tracing and the reviewed automatic
first-fault observer, verify fresh startup and R17, then hold pending White6 for
measurement before placement. Verify camera acceptance, then continue normal
play if healthy; do not routinely shut down after each accepted stone.

Installation receipt and independent final verification:
`/Users/Dave/Documents/SGF PLayer/work/camera-pixel-reuse-20261203/install-native-pair-snapshots/19764735351a4e75a7816048e2c5a1a7/install-receipt.json`
`/Users/Dave/Documents/SGF PLayer/work/camera-pixel-reuse-20261203/installation-verification.json`.
Rollback app: `/Users/dave/Applications/.PhysicalGo-0302-rollback-19764735351a4e75a7816048e2c5a1a7.app`;
prior d8d51/f416 host release remains immutable. Native and host branches are
committed/pushed only to their local origins. No cloud transfer or capture migration.

Known limitations: live latency/stability improvement remains unvalidated.
The ~13-second stale-camera recovery and ~2.7-second scheduled dark refresh costs
remain open. Warm recovery is design-only; healthy-maintenance budget commit2ac7dd2
is offline-tested but not installed. This candidate does not claim indefinitely
uninterrupted light. Package assembly had one native Apple BLAS/NumPy SIGSEGV
outside the configured launcher environment. Evidence is preserved in
`/Users/Dave/Documents/SGF PLayer/work/camera-pixel-reuse-20261203/package-numerical-crash-review.json` and the failed temporary stage.
Exact binding, complete package and installed checks passed with the existing
launcher settings OPENBLAS_NUM_THREADS=1 and OMP_NUM_THREADS=1; cause is not proven.
Use that environment consistently for host verification. Preserve the failed
receipts/logs; do not relabel this as a solved numerical-library cause.
<!-- /camera-pixel-reuse-20261203-current -->

---

# Automatic fault capture succeeded; responsiveness work required — December 3, 2026

CURRENT physical state: fullOFF verified1796333287.9829185, controller and close
errors null, driver/observer closed, game paused. App remains open with native
tracing. Five accepted points60,72,287,289,300 unchanged. White6 R17/320 remains
pending and physically empty. No placement acceptance occurred.

Second attended diagnostic run1796333051328396000 used unchanged installed
app0.302/build303 sourceb83261d, hostd8d51bd, firmwarev44 and runtime profile.
Current endpoint2820/2167, latest qualified frame1972; installed2820/2164 tolerance
[8,5] still covers it. Fresh startup checks remain required; no D4 replay, blind
return to2503/2077, unnecessary recalibration or endpoint repack for this drift.

Evidence: /Users/Dave/Documents/SGF PLayer/work/camera-autosnapshot-attended-1796332999218856000
See result.json, session.json, native-delay-audit.json and host-delay-audit.json.
First fault after145.119s from verified point (includes scheduled dark refreshes),
frame1602 captured age608.338ms with cached-check age12.922ms. Second camera
fault during automatic recovery at1796333262.634499, frame1750 age622.704ms.
The dot returned at~1796333276.6; root then paused and closed for analysis.
Worker13 had321 optical observations, worker16 none, worker19 had19. Final
worker19 spot[16.0768642,16.0913506] at2820/2167/frame1972.4363 serial writes,
0 recorded failures,0 slow completions. No USB reset indicated.

The first-fault trace archive succeeded automatically (3,121,930 bytes):
/Users/Dave/SGFPlayerClean/PhysicalGo/Captures/CameraLatency/1796332999218856000-fault-archives/first-fault-1796333247728075
Its native current file grew during copy; provenance explicitly says non-atomic.
Unlike the earlier manual snapshot, this one retains native events for the fault.
Do not mistake manifest publishedAtUnix (set before writing) for completion of
atomic publication, or a later observer read for proof of availability at a guard.
Host audits must distinguish the supervisory evidence cache from geometry input.

Native frame1602 pending-safety processing began~169ms after capture, took176.5ms
(gray95.4ms, detect44.7ms), and safety write took12.1ms, reaching~358ms capture
age. The same frame then repeated normal analysis (~89ms). New frames were
coalesced in the latest slot; frame1605 safety publication completed at
1796333247.633098. PNG prepare encoding (~166ms) ran concurrently on another
queue: do not add it to safety time or claim it blocked safety publication.
Exact OS/scheduling cause remains unproven. Pure duplicate pixel-analysis reuse
is under offline investigation; never reuse hand/lighting/authority verdicts or
renew source timestamps. Current hardware runtime has no such change.

Dave says13-second recovery is unplayable: priorities are fewer interruptions AND
shorter recovery. Previous run recovery measured12.924s OFF→confirmed light and
13.772s OFF→reverified R17. GA alone took5.704s: current firmware GA uses the
2-second normal quiet dwell, not300ms (fastSession becomes true afterward).
point_feedback performs initial dark geometry before GA, then further prelight
qualification; do not infer the generic bridge_hardware overlap path applied.
This run also measured scheduled dark intervals2.70–2.85s; optimize these too.

Fast recovery design (not implemented/installed):
/Users/Dave/Documents/SGF PLayer/work/camera-stability-20261203/short-camera-recovery-design.md
Existing v44 SB/RS may support a bounded, verified beam-off stationary hold during
brief camera staleness. Current native/host contracts REQUIRE fullOFF on staleness;
changing this needs coordinated policy, independent fresh thermal/pose supervision,
nonrenewable deadline, exact scope/lease, fresh camera/optics before relight, and
fullOFF fallback. A1–2s retention window is a design hypothesis, not validated.

Completed offline improvements: observer source9a6259d automatically archives
first-fault traces;14 tests passed, root review and this physical trigger succeeded.
Healthy-hold maintenance candidate2ac7dd2feeba0de94bc165ce0928d4d37aad4087 avoids
charging successful routine refreshes to the150s fault-recovery allowance;53+30
tests passed and source pushed to LOCAL origin. It is NOT installed, NOT physically
validated, and does not fix camera stalls. Receipt in
/Users/Dave/Documents/SGF PLayer/work/healthy-hold-maintenance-20261203/validation-receipt.json

Paused game25D977E1-9A0D-4D10-AD48-0F45CC0CC876 clocks
Black1498.9884292925708 / White40.11891245795414; gameSHA256
f5447884186fed9ee0381bc9d03b83824cde3ea33ddc94981a9eb45d1c3fc3f1.
Existing attended authorization applies; root alone controls hardware, no new
user READY keyword. Keep off when unattended. No app installation, firmware
change, desktop screenshot, capture migration/deletion or cloud transfer.
Earlier checkpoints below are historical where conflicting.

---

# Attended long hold exposed camera-cache delay — December 3, 2026

This checkpoint supersedes older physical-state entries below. Hardware is FULL
OFF, driver closed, game paused. Dave attended and requested a longer R17 hold
before placing White6. The hold lasted 273.026 seconds (including scheduled dark
refreshes) before camera_frame_stale. Five accepted points60,72,287,289,300 remain;
White6 R17/320 is still pending and physically empty. No stone was accepted.

Installed signed app0.302/build303 (source b83261d) and host d8d51bd remain selected;
manifest f416e59a7efa51f48e4a02ac0251886aa7c246f9522525ac6fd56dd45bf9073e.
Runtime profile and firmwarev44 unchanged. Current actual measured endpoint
2820/2167 remains within installed2820/2164 tolerance[8,5]. Latest fully qualified
worker18 optical sample is frame3295, spot[16.0593624,16.0873528]. No D4 replay,
blind return to2503/2077, endpoint repack solely for this drift, or recalibration.
Fresh camera/encoder checks still apply to the next attended startup.

Evidence: /Users/Dave/Documents/SGF PLayer/work/camera-traced-attended-1796331152946475000
See result.json, session.json and host-delay-audit.json. Independent second audit:
/Users/Dave/Documents/SGF PLayer/work/serial-timeout-stability-20261203/camera-fault-1796331631-audit.json
Run: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796331297262584000
The improved observer retained BOTH safety.json and latest.json through the fault
and automatic fresh_after_camera_delay recovery. Worker15 accepted614 optical
observations; worker18 accepted66 before root paused/closed for investigation.
Automatic recovery took about12.924s from confirmed OFF to illumination-confirmed
status, and13.772s to optically reverified R17 (recovery-timing.json). These are
receipt/status times, not a photodiode measurement. The later prolonged pause
was root's investigative shutdown. This is not a White6 placement/acceptance test. Final fullOFF1796331675.5519657,
controller_error and close_error null.7294 serial writes,0 failures,0 slow
completions. No USB reset is indicated by this result.

The proximate failure was delayed host safety-cache refresh: frame2880 remained
cached while a read taking288ms returned newer frame2883. Recorded capture age
at the guard was683–687ms, beyond the unchanged600ms limit. The read consumed
only1.23ms measured thread CPU; symlink/open/read wall times were61/86/135ms.
Nearby request/status I/O also stalled. This supports refresh/scheduling delay,
not a proven camera producer failure, USB cause or kernel/filesystem root cause.
The monitor reads are non-atomic; approximate guard time was derived, not directly
logged. Do not overstate exact native-publication versus guard ordering.

Native traces rotated before manual preservation: earliest retained native event
1796331635.149867 is AFTER the fault. No native stage timing for frame2880/2883
survives. Host rows survive with exact eventSequence/domain/hash provenance.
Trace snapshots are non-atomic, incomplete rolling records, not a complete run.
Next test needs automatic first-fault trace preservation before claiming camera
callback/analysis/main-queue diagnosis. Keep native/host clock domains separate.

The hold did NOT exhaust its active-work budget: worker15 spent24.153s of150s,
with0 correction plans. Separately, current scheduled dark refreshes do debit that
budget, so sufficiently long healthy waiting can eventually exhaust it. Dave
expects healthy pending guidance to keep waiting. An offline maintenance-policy
candidate is being prepared; it is not installed or physically validated. Preserve
freshness, leases, thermal limits and bounded fault/drift recovery. Never interpret
indefinite healthy waiting as permission to ignore stale or obstructed evidence.

Saved game25D977E1-9A0D-4D10-AD48-0F45CC0CC876, paused clocks
Black1300.85675595887 / White40.11891245795414; gameSHA256
8d2a121c4c43f20374c4b37ddde83af56aac3c7ea7b7eb71a4a220f206ba8149.
App remains open with opt-in native trace environment; driver and observer are
closed. Do not mistake camera-only publication for active controller authority.
Existing attended authorization applies; no new user READY keyword. Root owns
hardware. Continue normal multi-stone play after eventual White6 acceptance;
shutdown here was for this fault investigation, not a per-stone requirement.
No app install, firmware change, desktop screenshot, capture migration/deletion
or cloud transfer. Older overnight tool receipt filename is host-validation.json,
not host-tools-validation.json. Earlier checkpoints below are historical.

---

# Offline camera investigation: next attended diagnostic test prepared — December 3, 2026

Dave went to bed and explicitly authorized offline work only; keep hardware OFF.
Installed app0.302/build303 (source b83261d) and host d8d51bd/manifest
f416e59a7efa51f48e4a02ac0251886aa7c246f9522525ac6fd56dd45bf9073e remain selected.
Offline verification of that exact pair and runtime profile passed. No app,
controller, camera or serial session was started during the overnight work.
The 600ms camera freshness policy and automatic guarded recovery are unchanged.

Next-session instructions and evidence:
/Users/Dave/Documents/SGF PLayer/work/camera-stability-20261203/next-physical-test.txt
See readiness.json, installed-verification.json, installed-native-trace-source.json,
worker174-endpoint-review.json, observer-review.json and host-tools-validation.json.

Correction to the previous handoff: no new endpoint repack is needed merely for
pose2820/2167. Direct replay of the INSTALLED endpoint2820/2164 admits that pose
within its existing[8,5]count tolerance and worker174's exact White6/R17 scope.
Fresh camera and encoder checks still apply at startup; no D4 replay or unnecessary
recalibration. Frame1291 is last fully qualified; later1295 is not a new anchor.

Correction to the initial camera audit: supervision prefers frames/safety.json;
the old observer recorded only optical frames/latest.json. The exception itself
proves cached safety evidence exceeded600ms, but optical-frame cadence does not
prove the safety publisher stalled. Exact camera/callback/analysis/publication/
host scheduling cause remains unresolved. See previous work's
camera-stale-source-correction.json; do not repeat the stronger earlier inference.

Fixed the offline observer: records BOTH safety and optical metadata, continues
through faults/OFF/recovery, reads no images, creates private exclusive output,
and bounds rows/file size. Five tests passed and independent review passed.
New camera timing summarizer includes camera, image and safety-publication events,
keeps native/host clock domains separate and reports missing/dropped trace data.
Six tests passed. Host tools committed/pushed to LOCAL origin, source373d2d8.
No installed controller/host runtime behavior was changed by these tools.

The existing exact installed native source already has the opt-in timing hooks:
PHYSICAL_GO_LATENCY_TRACE_DIRECTORY=<new unique shared-root trace directory>
PHYSICAL_GO_CAMERA_STAGE_TRACE=1
Enable these in the actual app's launch environment at the NEXT attended session,
and the same trace directory in the driver environment. Do not launch now or
assume changing shell variables affects the already-running app. Additional
callback/drop/queue diagnostics are a separate SOURCE candidate, not installed.
Independent source review passed;31 delivery and16 diagnostics checks passed.
Candidate and exact installed-source baseline each passed26 synthetic pipeline
checks in the same escalated environment. The initial sandbox presentation-test
assertion failure is retained; its cause is unproven. Candidate sourcecb4bc4e1f161fd92f8181cd1f0926d3fdb928de4
is committed/pushed to LOCAL origin, not installed or packaged as a signed app.
See native-review.json and native-validation/test-receipt.json. No physical
timing improvement or camera-delay root-cause fix is claimed.

Next attended sequence: preserve paused game; restart SAME app with trace env;
verify native events/fresh camera, then normal reviewed launcher/preflight under
existing authorization (no new user READY keyword). Root supplies launcher READY.
Hold R17 about2minutes, then White6 placement/camera acceptance and more moves if
stable/time allows. Use the improved observer through final OFF. Retain both
current and previous native/host trace files promptly after an interruption.

Final physical state remains fullOFF at1796296979.3153782, controller/close errors
null. Five accepted points60,72,287,289,300; White6 R17/320 pending and empty.
Game25D977E1-9A0D-4D10-AD48-0F45CC0CC876 remains paused; clocks
Black971.0124786673114/White40.11891245795414; gameSHA256
81e1c24caea5618c89340a65f5b234ee9ee6f7bcccdc4ae8a9a233d5d131102b.
No screenshots, capture migration/deletion/cloud transfer, calibration or firmware
changes. Automatic approval review rejected the repository-prescribed script
that persistently disables recording/warning settings; it did not execute, and
app settings were left unchanged. Offline source/testing work was unaffected.
Earlier checkpoints below are historical where conflicting.

---

# Attended hold reached 82 seconds; camera-delay flicker captured — December 3, 2026

This checkpoint supersedes older source-only/host/endpoint statements below.
Installed selected host: d8d51bd537aafd33db21e4e3f8458e0669f6c151.
Manifest: f416e59a7efa51f48e4a02ac0251886aa7c246f9522525ac6fd56dd45bf9073e.
Signed app0.302/build303, firmwarev44 and external runtime profile unchanged.
Evidence folder: /Users/Dave/Documents/SGF PLayer/work/serial-timeout-stability-20261203
See host-install-receipt.json, review.json, release-validation.json, attended-result.json.
The independent831-file package review passed.118 recovery/binding/holding tests
and8 paired stages passed on d8d5. The prior235 transport tests cover unchanged
production hashes. No new full-suite run is claimed. Source pushed to LOCAL origin.

Dave extended his ten-minute window by a few minutes and requested a hold before
placement. Run1796296792948791000 started from admitted2820/2164 and reached
R17 promptly, with camera-only frame387 confirming the dot and five stones.
The first worker accepted184 optical observations and held near R17 for82.30s
before camera_frame_stale at1796296941.117095. Frame972 capture age610.75ms
exceeded600ms; publication age307.38ms, cached-check age69.34ms. This was a
camera freshness stop, NOT the earlier serial completion timeout. The app
submitted reason fresh_after_camera_delay, sequence174, and the dot recovered
without another root Retry/Resume. Dave observed it disappear and return.
The second worker accepted46 observations before root paused and closed.

Final controller fullOFF verified1796296979.3153782; controller_error and
close_error null, receiver closed.3217 serial writes,0 runtime serial failures,
0 slow completions. The new200ms ACK allowance was not exercised in this short
physical run; do not claim physical proof that it fixes long-run stability.
Launcher receipt: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796296792948791000/launcher-result.json
Launcher SHA256 ce1b1025019894e7b099e79c6b6afed96d2f9638c2c7d4306fa8a6bc248a562d.
The read-only attended monitor stopped at the first fault; later recovery is
proved by worker174 and direct status reads, not by continuous monitor coverage.

White6 R17/320 remains pending; only five points60,72,287,289,300 are accepted.
Game25D977E1-9A0D-4D10-AD48-0F45CC0CC876 is paused, clocks
Black971.0124786673114/White40.11891245795414. Saved-game SHA256
81e1c24caea5618c89340a65f5b234ee9ee6f7bcccdc4ae8a9a233d5d131102b.
Latest accepted optical pose2820/2167/frame1291 differs from installed endpoint
2820/2164. Last POSE replied2820/2167. Review/repackage this stationary endpoint
and clean shutdown before next launch; do not blindly launch an old binding.
Do not replay D4 or recalibrate solely for this camera/host timing issue.

Offline audits completed: camera-stale-audit.json and camera-stale-recovery-audit.json
(in the evidence folder above). A recent metadata check still saw frame972;
the latest-frame stream stopped advancing long enough to exceed600ms. The
record cannot distinguish camera callback loss, native publishing delay or host
scheduling. Automatic same-target recovery is intentional in the exact pinned
native source/tests: confirmed OFF plus three fresh clear frames and target
verification. Do not disable that policy merely because the dot recovered.
Next: trace camera callbacks/analysis/publication and host metadata refresh
through another attended hold; retain600ms protection. No speculative timeout
relaxation or unvalidated camera-path code change was made.
Next physical test only when Dave is present again: fresh camera/pose admission,
R17 hold, White6 placement and verified acceptance, then normal several-move play.
Existing authorization applies; no new user READY keyword or USB reset is
required by present evidence. Root remains sole hardware owner. No routine
shutdown per successful stone; tonight stopped for fault investigation/bedtime.
Native click/adequate publication remains deferred. No calibration change,
firmware flash, app replacement, desktop screenshot, capture move/delete/upload.
Earlier entries below are historical where conflicting.

---

# Serial ACK timing mitigation validated offline — December 3, 2026

New source b2d8cf3c20970d76bea6a977b33b3ae61585d61b on branch
codex/serial-timeout-stability-20261203 is committed and pushed to the existing
LOCAL origin. It is NOT installed. Selected physical host remains b32131a,
manifest5882a5e1935e027e2bf276dcdf525d524fc0d90a68b9c1c039c03bf7e1950b82.
No runtime-profile, signed-app, firmware, calibration, board or hardware change.

Dave requested delegated timeout investigation and a reliability fix. Cheaper
agents audited history, built a hardware-free pipe reproduction and reviewed
source; root implemented and validated the change. Exactly100ms was a fixed
conservative dispatch/completion limit; no empirical derivation was found. The
physical155ms failure's exact OS/USB/GIL cause remains unresolved. TA is a causal
thermal ACK, NOT a state query (QG is the state query); it cannot command light
or movement. Some earlier notes used the word query imprecisely.

In a deliberately stressed nonblocking-pipe comparison with actual Controller
and LeaseGate code, old b321 reported51/100 completion failures after the peer
had received the ACK; initial candidate had0/100. A final100-trial run against
the exact final source and selected runtime profile also had0errors. Both old
and new versions rejected late validation and full-pipe backpressure without
sending ACK bytes. This proves a host scheduling failure mechanism is possible;
it does not identify this physical run's exact cause or estimate production
failure rates. The initial exploratory empty-pipe probe used blocking TX; rely
on comparison.json and final-profile-stress.json for the nonblocking evidence.

Selected/default policy:100ms still bounds validation, dispatch, retries and
partial writes. Only a fully completed, syntactically valid TA with an actual-
write validator can return before200ms. No extra write/retry occurs after100ms.
Other commands, unguarded ACKs, late partials and >=200ms completion still fault.
The service checks current authority and original telemetry age again before
recording the ACK with its original dispatch timestamp; session end is fenced
by the session lock. Controller400ms heartbeat,750ms telemetry freshness and
1500ms ACK limits remain unchanged. Values are configurable, not universal caps;
no setting above200ms is validated by this work. Neither Python completion
check imposes a hard scheduling/syscall bound.

Slow-success counters/max and bounded last8slow completions now supplement
first8failures and last64writes; the final deduplicated snapshot allows80rows
and preserves the recent OFF tail. A future attended soak can measure use of
the allowance instead of silently hiding delayed writes.

235 transport/gameplay/runtime/shutdown tests PASS; the recorded155ms regression
fails on the old writer and passes on the successor. Independent source review
passed against exact production hashes. Validation, raw experiments and source:
/Users/Dave/Documents/SGF PLayer/work/serial-timeout-stability-20261203
See validation.json, source-review.json, final-profile-stress.json, comparison.json.
No claim of current-source full-suite, app-pair packaging or physical validation.

Next integration: admit and package the latest measured hold2820/2164/frame981
with the clean launcher OFF receipt from run1796293039154477000, verify the
exact host/app package, install, then perform attended hand-entry/placement and
several-move monitored holding tests. Do not launch the currently selected
2802/2185 binding at the newer pose. Keep the physical recovery separate from
host timing tolerance; no blind pose return, D4 replay or unnecessary calibration.

Hardware remains fullOFF at1796293210.5868804, no driver running. Five accepted
stones300,60,287,72,289 remain; White6 point320/R17 is pending and empty. Paused
game25D977E1-9A0D-4D10-AD48-0F45CC0CC876, clocks
Black841.0093165840954/White40.11891245795414, gameSHA256
8ced4722e274c7e101d09a4b5c81a516d0f0270df4a8eee40b45d35f5292d994.
Existing attended authorization applies; no new user READY or USB reset is
required by current evidence. Root owns hardware. Dave wants continued normal
play after White6 acceptance, not routine shutdown after every successful stone.
Capture storage unchanged; no screenshots, migration, deletion or cloud transfer.
Earlier checkpoints below are historical where conflicting.

---

# R17 reached; separate serial timing stop before placement — December 3, 2026

Installed and selected host b32131a0198ebc4f951ecf593a5ad50d8afc17c8, manifest
5882a5e1935e027e2bf276dcdf525d524fc0d90a68b9c1c039c03bf7e1950b82.
Signed app0.302/build303 and firmwarev44 unchanged.114 focused recovery,
binding, holding and transport tests passed; all8 paired stages passed. The
independent819-file package review passed.1848 full-suite tests belong to the
inherited eb81 baseline, not a new full run for b321. Runtime profile unchanged.

Physical run1796293039154477000 successfully recovered from2802/2185,
reached White6 R17 within48.44 active seconds/9 correction plans, and held
within0.2cells for about40seconds.107 accepted observations,96 within0.2cells;
best0.1571, final0.1825cells. There were2 feedback_dark_move events; do not
confuse9 correction plans with9 completed dark moves. Last accepted optical
sample frame981, actual pose2820/2164, spot board[15.976512,16.181005].
Camera-only frames745/756/767 visibly show the R17 dot. Native click/adequate
publication remains deliberately deferred; this is experimental optical arrival.

Before Dave placed White6, the supervisor's thermal-query write
TAA7DF1A79733 returned14/14bytes after155.4ms against100ms deadline, raising
laser_transport_fault / Serial write completion exceeded deadline. Write window
154.8ms, thread CPU0.076ms; the record cannot distinguish kernel/USB delay from
host descheduling/GIL reacquisition. No zero/partial write or would-block retry.
No controller hardware error was recorded; last thermal sample18/19C.
At the initiating fault, camera metadata still reported alignmentValid=true and
handObstructed=false (frame988). Dave had leaned to fetch a stone and had not
placed it; do not blame hand obstruction. Later camera_unverified/OFF requests
and worker status cancelled/Operation cancelled are aftermath, not root cause.

App automatically paused. Root closed the driver and verified fullOFF at
1796293210.5868804, controller_error=null, close_error=null. No driver or monitor
is running. USB reset is not required by the current evidence. Preserve FIVE
accepted stones300,60,287,72,289. White6 point320/R17 remains pending and empty.
Game25D977E1-9A0D-4D10-AD48-0F45CC0CC876 paused clocks
Black841.0093165840954/White40.11891245795414; gameSHA256
8ced4722e274c7e101d09a4b5c81a516d0f0270df4a8eee40b45d35f5292d994.

IMPORTANT: installed startup evidence still binds2802/2185, while the latest
verified held pose is2820/2164. Do not blindly relaunch or return to an old pose.
Investigate the100ms write deadline and held-endpoint recovery before retry;
do not simply label late delivery successful, widen timing, or claim a physical
USB cause from this trace. Preserve independent camera, telemetry and controller
guards. Need a reviewed recovery using this latest measured hold and clean OFF;
existing source does not admit this cancelled-worker/transport-fault sequence.
No D4 replay or routine recalibration. Existing attended authorization applies;
no extra user READY keyword. Keep hardware OFF until the next attended start.

Dave wants several stones in one monitored session. Do NOT routinely shut down
after each successful stone; continue normal Black7/White8 after camera accepts
White6. This session ended because of the communications fault. No new stone
was accepted. Persistent learning remains disabled; retained data are evidence.

Evidence and source/release receipts:
/Users/Dave/Documents/SGF PLayer/work/white6-budget-recovery-20261203
Physical result: physical-trial-result.json; install: host-install-receipt.json.
Worker: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796293039154477000/events/1796293080642540000-feedback-157/result.json
WorkerSHA256 fc5ce3e39c9df86e1d1cd901596a4abe51f5ea0c0e35ea848766be7797fb2ede
Launcher: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796293039154477000/launcher-result.json
LauncherSHA256 ccb4abb3c0ff34a0a0dd65459b0b0cce443d7a1a0716222333e387fb4c182e8c
No desktop screenshot, capture migration/deletion/upload, clock reset, game
reset, firmware/app rewrite or recalibration. Earlier checkpoints below are
historical where conflicting.

---

# Startup fixed and optical approach tested — December 3, 2026

Corrected runtime-tuning hosteb81bbdabefc80695db5985beb22ed3937f89dc5 is installed and selected;
manifest599c2a29cb9dff07ca7a97cf4487a8591f78d54758e3e85e4125c72789c32237. It fixes the command condition-wait indentation
regression. Fresh motor admission and monitored holding PASSED physically on
this release. New paired encoder readings and optical startup matched2503/2077.
All24 optical measurements were accepted with original image ages0.247–0.360s.
There were24 bounded dark moves. No heartbeat/controller error recurred.

The attempt stopped at the150s finite feedback work allowance before a verified
R17 indication. Error decreased from4.495cells to a best0.964cells; last optical
measurement was0.999cells away, at pose2825/2190/frame1593. A final dark move
then completed to2802/2185; its landing was NOT optically measured before the
budget stop. Do not describe this as White6 target/placement success or infer
that the final endpoint is on target. Actual moves and exact frames are retained.

IMPORTANT: the last completed endpoint is now2802/2185. The installed package
still binds2503/2077. Do NOT blindly relaunch that startup, return motors to the
old pose, replay D4, or place another Black stone. Prepare reviewed recovery
from the new endpoint with fresh pose, geometry and optics. Existing endpoint
replay is pinned to earlier optical-failure sequences and does not yet admit
this budget-expiry-after-PREPARE sequence. Merely editing runtime settings
cannot update the provenance or authorize a new recovery path.

Root verified automatic pause and closed the driver with fullOFF at
1796291405.674636; no controller/close error. All209 logged thermal pairs
have hardwareError0; maximum temperature19C. USB may stay connected.
Preserve FIVE accepted points300,60,287,72,289 and pending White6 point320/R17
empty. Same game25D977E1-9A0D-4D10-AD48-0F45CC0CC876, clocks paused at
Black741.832095167134/White40.11891245795414. Saved gameSHA256
7c845ca51e71f03a18ba3678eab700f7975a640ff568b1a482debb1b2f4bf42c.

The one-line host fix and asynchronous receiver regression are committed in
/Users/Dave/Documents/SGF PLayer/work/runtime-tuning-20261203-attended/source.
A clean full run passed1848tests/65skips; all8paired stages passed, with an
independent exact813-file package review. Initial restricted full run had two
macOS access errors (Swift builder/local test socket); unchanged-source normal
access rerun passed. Earlier bridge-only attempts lacked historical fixtures;
a new test-only alias preserves their original paths. These failed attempts
remain recorded; do not call them clean runs. No installed app/firmware change.

The original external runtime profile is unchanged: extent1000px, area1000000px²,
other baseline values including2s processing window. Frozen effective hash
327deb7a4b3db2b70dc2848443a124ee20a365cb9021d0bb9eba3b04a84c4f94.
Native click/final-indication remains deferred; persistent learning is disabled.
Signed app0.302/build303, firmwarev44, calibration, D4 evidence and shared capture
root are preserved. Installation changed only host selectors plus the new host
directory; all212protected files were checked. No clock reset, stone removal,
recalibration, desktop screenshot, capture move/delete/upload or storage migration.

Existing attended authorization requires no new READY keyword. Hardware stays
OFF while recovery/convergence is reviewed. Root remains sole hardware owner.
Outcome: /Users/Dave/Documents/SGF PLayer/work/runtime-tuning-20261203-attended/physical-trial-result.json
Install: /Users/Dave/Documents/SGF PLayer/work/runtime-tuning-20261203-attended/host-install-receipt.json
Validation: /Users/Dave/Documents/SGF PLayer/work/runtime-tuning-20261203-attended/validation.json
Review: /Users/Dave/Documents/SGF PLayer/work/runtime-tuning-20261203-attended/review.json
Worker: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796291191749984000/events/1796291225685174000-feedback-143/result.json
Shutdown: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796291191749984000/launcher-result.json
Earlier checkpoints below are historical where conflicting.

---

# Runtime-tuning startup fault reproduced — December 3, 2026

Hardware is closed/full OFF at 1796289713.476877; app is paused. Two
attended attempts on installed host3d5642ca6b3026628cae9046f37e0dabd54316f1
stopped during motor admission with RESULT ERROR reason=heartbeat_timeout
gpio_high_ms=0. Dave reset both USB devices between attempts; the second still
failed. No R17 indication or placement was verified. Do not relaunch this
faulty release or treat reset alone as a remedy. Controller fault is latched.

Preserve all five accepted stones300,60,287,72,289. White6 point320/R17 remains
pending and empty in game25D977E1-9A0D-4D10-AD48-0F45CC0CC876. Clocks paused
at Black579.2655351255089/White40.11891245795414; saved gameSHA256
331bfdab3a61c04440de1373dfdf9e48ec8533efec15461e941e586f6ff16dae. Native pause reason is arming_timeout; controller reports
heartbeat_timeout. No fresh pose/endpoint was retained.2503/2077 remains the
last recorded endpoint, requiring fresh encoder/geometry/optical checks before
movement. Never remove/replay D4 or recalibrate solely to restart.

Offline root diagnosis and independent review found a regression in the runtime
settings conversion: GatedController.command condition.wait was dedented outside
its unbroken while loop. The loop holds the serial condition lock and starves the
receiver; the receiver cannot process replies or continue to its next heartbeat.
A threaded test of the actual adapter fails on the installed code and passes
with the wait restored inside the loop. Existing synchronous fake replies missed
this path. This strongly explains the startup failure mechanism; the exact
on-device missed heartbeat was lost from the rolling64-write shutdown tail.
No optical size-setting conclusion follows from these admission failures.

Source-only correction eb81bbd in /Users/Dave/Documents/SGF PLayer/work/runtime-tuning-20261203-attended/source is under validation; it is NOT
installed at this checkpoint. All limits, profile values, app0.302/build303,
firmwarev44 and calibration are unchanged. Keep hardwareOFF until the corrected
host has completed release review, installation and a controller reset. Existing
attended authorization still needs no new READY keyword. Root owns hardware.

Evidence: /Users/Dave/Documents/SGF PLayer/work/runtime-tuning-20261203-attended
Attempt1: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796289166868159000
Attempt2: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796289584869752000
The second run includes attended-startup-monitor.jsonl. FullOFF receipts, frozen
profiles and all historical endpoint/D4 evidence remain intact. No screenshot,
recording migration/deletion/upload, app relaunch or clock reset occurred.
Earlier checkpoints below are historical where conflicting.

---

# Runtime tuning installed — December 3, 2026

Selected host 3d5642ca6b3026628cae9046f37e0dabd54316f1; manifest 9cf99dbf0f485491d774bea2f2c80370163f3849437a64413f0c23ccfa1a4cc0.
The signed app0.302/build303 and firmwarev44 are unchanged. Hardware remains
closed/full OFF at the last confirmed receipt1796283406.034893; no new hardware
operation was performed for this installation. USB remains connected.

Edit /Users/Dave/Documents/SGF PLayer/work/runtime-tuning-20261202/runtime-settings.json to change any of the890 cataloged host settings.
Changes take effect at the next driver start without an app build, firmware build,
or host repackaging. The selected file is outside the immutable release; each
run saves its frozen effective profile and hash. The initial experiment sets
point_vision.maximum_single_frame_spot_extent=1000px and
point_vision.maximum_single_frame_spot_area=1000000px². Other values retain their
baseline defaults, including the2s processed-image window. Retained frame224
passes offline with center1138.575,746.934. No physical indication or placement
is claimed. Native final-indication/click remains deferred.

This is host runtime tuning. Native-app and firmware compiled limits remain
unchanged and are separately inventoried; host values do not override them.
The table and instructions are at:
/Users/Dave/Documents/SGF PLayer/work/runtime-tuning-20261202/source/Firmware/RuntimeLimits.md
/Users/Dave/Documents/SGF PLayer/work/runtime-tuning-20261202/source/Firmware/RuntimeTuning.md
/Users/Dave/Documents/SGF PLayer/work/runtime-tuning-20261202/source/Firmware/NativeFirmwareLimits.txt

Preserve accepted points300,60,287,72,289; White6 point320/R17 is logically pending
and physically empty. Game25D977E1-9A0D-4D10-AD48-0F45CC0CC876 remains paused at
Black553.0903748339042/White40.11891245795414. Saved game hash1a36906adaa309468356fc55288896f5e759d8c526ad037ae03e7fc3de33f41c.
All212 protected paths were checked; only host selectors changed. Original D4
and calibration evidence are preserved. Never remove/replay D4 or restart a game
for this update. Startup binds the latest measured dark endpoint2503/2077,
with accepted historical frame167 at2450/2079 and the exact9e93915 failure receipt.
Fresh encoder/geometry/optical checks remain required before new movement.

The final full suite passed 1846 tests with65 skips,
zero failures/errors, in one clean run; all8 paired stages passed. The earlier
failed migration run is retained as host-validation.log; fixes and the clean
rerun are recorded in host-validation-final.log. Calibration/driver defaults
were restored where the first pass accidentally changed them. No captures were
moved, deleted or uploaded, and no desktop screenshot was taken.

No new user READY keyword is required. Existing attended authorization remains;
root owns preflight and the launcher's READY gate when the next attended test
starts. Follow /Users/Dave/Documents/SGF PLayer/work/runtime-tuning-20261202/test-plan.txt and keep hardware off until that step.

Install: /Users/Dave/Documents/SGF PLayer/work/runtime-tuning-20261202/host-install-receipt.json
Validation: /Users/Dave/Documents/SGF PLayer/work/runtime-tuning-20261202/validation.json
Review: /Users/Dave/Documents/SGF PLayer/work/runtime-tuning-20261202/review.json
Earlier conflicting checkpoints below are historical.

---

# Whole-board recovery worked; footprint-width stop — December 2, 2026

Installed host 9e939151905b94cf27d1b40a4f40ade6d19d3bcc physically recovered at fresh pose2450/2079.
Whole-board sample167 passed at0.310s image age. One bounded dark correction then
settled at2503/2077. Whole-board frame224 failed at0.346s image age with:
Single-frame spot too weak, broad, or invalid: complete optical footprint is too broad.
Neither the removed100px search circle nor the2s age policy caused this stop.
White6 has not reached a verified R17 indication or physical placement.

Root confirmed automatic pause and closed the driver with fullOFF verified at
1796283406.034893. Preserve five accepted stones300,60,287,72,289,
same game 25D977E1-9A0D-4D10-AD48-0F45CC0CC876, pending White6 point320/R17 empty.
Clocks paused at Black553.0903748339042/White40.11891245795414.
All23 thermal pairs have hardwareError0; maximum temperature16C.
No app/firmware/calibration change, clock reset, stone removal or capture migration.

IMPORTANT: current completed endpoint is now2503/2077. Installed recovery binding
still describes2450/2079 from the previous run. Do not blindly relaunch it, return
to D4, or repeat a stone placement. Review exact retained footprint pixels and
prepare fresh-pose recovery from the new endpoint before another physical attempt.
Existing attended continuation remains; no additional READY keyword is required.

Initial exact-pixel replay finds a dominant412px component,34x21px bounds, with
338 red pixels and only7/4/3px rivals. Width34 exceeds the fixed33px limit by1px.
This supports reviewing the size cutoff and center/relative-strength policy;
it is not proof that webcam gain caused the halo. No further detector changes
or physical retry have been made after this stop. See the offline diagnosis.

Outcome: /Users/Dave/Documents/SGF PLayer/work/white6-boardwide-20261202/physical-trial-result.json
Saved game: /Users/Dave/Documents/SGF PLayer/work/white6-boardwide-20261202/game-after-boardwide-trial.json
Worker: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796283311611948000/events/1796283348380718000-feedback-103/result.json
Shutdown: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796283311611948000/launcher-result.json
Diagnosis: /Users/Dave/Documents/SGF PLayer/work/white6-boardwide-20261202/broad-spot-diagnosis.txt

This supersedes the pre-attempt startup instructions below. Earlier evidence remains historical.

---

# Whole-board White6 recovery installed — December 2, 2026

Selected host 9e939151905b94cf27d1b40a4f40ade6d19d3bcc; manifest 352af94d3a130e463a6ede35a0b6703ff750fc845c7db9a33ec23846a9345159.
The signed app0.302/build303, firmwarev44, calibration and saved game are unchanged.
Preserve five accepted points300,60,287,72,289 and pending White6 point320/R17.
Game25D977E1-9A0D-4D10-AD48-0F45CC0CC876 remains paused; clocks at installation
Black530.3131795008667/White40.11891245795414. R17 remains physically empty.

The attended single-frame mode now searches the whole printed board instead of
clipping candidates to a100px circle around a prediction. Complete-footprint
board/image bounds, excessive-size and competing-spot checks remain. Dominant
spot selection already ignores tiny speckles; the recorded frame had467px versus
3px. Exact archived replay succeeds with whole-board search. This is not a claim
that White6 was physically indicated. The2s processed-image trial remains, native
adequate/click remains deferred, and persistent single-frame learning is disabled.

Startup replaces the old D4 cold-start policy with the pinned completed endpoint
from the preceding run. Last settled pose2450/2079; true historical optical anchor
2397/2085, frame616, original age0.26024s. Fresh endpoint encoders/current geometry
and a new optical observation are required before further movement. Never replay
D4 placement or return blindly. All original D4 evidence bytes remain preserved.

Host coverage passed 1832 tests (65 skips)
plus the point-failure script assertions; all8 paired stages passed. The raw full
run had1829 cases and2 environment errors. The four native occupancy tests and
point-failure script passed with normal macOS access on unchanged source. Do not
describe the raw full run as clean. Initial attempts remain recorded separately:
the first host run lacked historical test fixtures; its replacement uses a test
alias to their original location. The first paired attempt detected a transient
test-file edit; the final run uses frozen source. No capture migration occurred.

Driver remains closed/fullOFF1796280302.8957565 at this installation checkpoint.
USB is connected. Follow the procedure below under existing attended authorization;
no extra READY keyword. Root checks preflight and freshOFF, uses normal Retry laser
while paused, then resumes pending White6. Verify the actual R17 dot before asking
for placement. No new Black move is needed to start this recovery.

Install receipt: /Users/Dave/Documents/SGF PLayer/work/white6-boardwide-20261202/host-install-receipt.json
Validation: /Users/Dave/Documents/SGF PLayer/work/white6-boardwide-20261202/validation.json
Review: /Users/Dave/Documents/SGF PLayer/work/white6-boardwide-20261202/review.json
Procedure: /Users/Dave/Documents/SGF PLayer/work/white6-boardwide-20261202/test-plan.txt
Endpoint replay: /Users/Dave/Documents/SGF PLayer/work/white6-boardwide-20261202/endpoint-replay.json
Pixel replay: /Users/Dave/Documents/SGF PLayer/work/white6-boardwide-20261202/frame672-replay.json

Earlier checkpoints below remain historical where conflicting.

---

# Offline diagnosis of the latest trial — December 2, 2026

Exact retained-frame replay reproduces the failure at the 100px near-search
circle, not the printed-board boundary. The single component center is about
90.8px from the transformed search center; its complete bright footprint reaches
104.5px, with63 pixels outside the circle. The whole component is inside the board
polygon. This establishes why containment rejected the image, not permission to
accept it or widen the radius automatically. No parameter/source change or retry
was made. Driver remains closed/fullOFF; preserve the five stones and pending R17.
Last settled endpoint2450/2079 requires reviewed fresh-pose recovery.

Diagnosis: /Users/Dave/Documents/SGF PLayer/work/white6-fresh-scene-20261202/search-mask-diagnosis.txt

---

# Two-second physical trial stopped on optical search region — December 2, 2026

The installed host4254251609a1121ff1cf2aba59853c49b1e5d96c was physically tested.
It passed the previous stale departure gate with current occupancy evidence aged
0.679s. Fresh POSE twice confirmed the historical D4 origin1899/2334
before actual departure. Nine optical measurements succeeded during approach.
Frame672 then failed: complete optical footprint crosses the search mask.
That frame was only 0.247s old; this is not the earlier processing-age failure.
White6 did not reach a verified indication or physical placement.

Root verified the app auto-paused, then closed the driver. FullOFF is verified at
1796280302.8957565. All five accepted stones [300,60,287,72,289] remain;
White6 point320/display R17 is still pending and empty. Game ID 25D977E1-9A0D-4D10-AD48-0F45CC0CC876.
Clocks are Black530.3131795008667/White40.11891245795414; they advanced normally
during the attempt, then paused. No clock reset, replay, stone removal, app or
firmware change, recalibration or capture migration occurred. USB stays connected.

IMPORTANT: actual motor movement occurred. Last settled endpoint is2450/2079,
not1899/2334. Do not blindly relaunch the installed historical D4-origin startup,
return motors blindly, or repeat D4 placement. Diagnose retained pixels offline
and prepare a reviewed endpoint recovery using fresh pose and scene evidence.
No additional physical retry has been performed.
Dave's existing attended continuation instruction remains; no extra READY keyword.
All90 thermal pairs have hardwareError0; maximum temperature18C.

Runtime settings: the editable-profile design is recorded, but no loader exists
yet. The installed2s value is still code-owned. Proposed future profiles load at
driver startup, validate fields/units/ranges, freeze for the run, and record all
effective values with the package identity. Driver restart, not rebuild, applies
future edits. Background board checking at1–2s remains a design proposal.

Outcome: /Users/Dave/Documents/SGF PLayer/work/white6-fresh-scene-20261202/physical-trial-result.json
Saved game: /Users/Dave/Documents/SGF PLayer/work/white6-fresh-scene-20261202/game-after-two-second-trial.json
Evidence: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796280183489361000/events/1796280220205772000-feedback-89/result.json
Shutdown: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796280183489361000/launcher-result.json
Settings proposal: /Users/Dave/Documents/SGF PLayer/work/white6-fresh-scene-20261202/runtime-settings-proposal.txt

This supersedes the pre-attempt startup instructions below; retained history is unchanged.

---

# Fresh-scene / 2-second trial installed — December 2, 2026

Selected host 4254251609a1121ff1cf2aba59853c49b1e5d96c is installed side-by-side with the unchanged
signed app0.302/build303 and firmwarev44. Manifest 9bb34f9e4b54c3c2e8110922d11d275436eff30a84d8e540d70b61a591bf3212.
The five accepted stones [300,60,287,72,289] remain. White6 point320/display R17
is pending, not physically placed. Game is paused with laser_operation_fault;
pendingPlacement=true. Clocks remain Black462.74003070918843/White40.11891245795414
at installation. No game, app, calibration or firmware was rewritten or reset.

The host reuses its operation's accepted initial geometry and checks new pixels
with the existing motion/edge/native-grid proof before occupancy. Dave explicitly
requested widening processed-image freshness from0.6 to2seconds for this attended
trial. The central processed-image, current occupancy/surface and dispatch paths
now use2seconds. Hand/live-camera, heartbeat/lease, telemetry, motion and fullOFF
deadlines are separate and unchanged. Native adequate/click evidence stays600ms;
the minimal experimental profile continues to defer that cue. Actual original
frame ages are logged, never retimestamped. Training evidence is not relaxed.

Offline source/package review passed. Host coverage is complete: the full run
collected 1826 tests with 65 skips;
eight old600ms expectations failed, then all five affected modules (65 tests)
passed after test/replay-only repairs. Production code stayed unchanged. Do not
describe that raw full run as clean. All8 final paired stages passed.
Archived-frame timing is performance evidence only: full fit~1.53s, reused-frame
motion proof~15ms; estimated fresh-frame preparation+reuse+occupancy+prior broker
delay~0.47s. No live success is implied by these measurements.

The user's background-board-check proposal was evaluated: prefer sharing the
existing camera pipeline's timestamped stable/moved/unknown result over adding a
duplicate scanning process. A1–2second movement-check cadence is accepted as a
design direction; a new periodic shared-authority service is not implemented.

Driver remains closed at this installation checkpoint; last verified fullOFF
1796276382.346477. USB is connected. Next use the normal freshOFF/Retry laser
action while paused, then resume the existing pending White6. Do not replay
Black5 or another accepted move. Root verifies the actual dot before inviting
White6 placement. Dave's existing attended instruction needs no extra READY
reply; the agent acknowledges the prompt only after preflight.

Install: /Users/Dave/Documents/SGF PLayer/work/white6-fresh-scene-20261202/host-install-receipt.json
Validation: /Users/Dave/Documents/SGF PLayer/work/white6-fresh-scene-20261202/validation.json
Independent review: /Users/Dave/Documents/SGF PLayer/work/white6-fresh-scene-20261202/review.json
Procedure: /Users/Dave/Documents/SGF PLayer/work/white6-fresh-scene-20261202/test-plan.txt
Architecture assessment: /Users/Dave/Documents/SGF PLayer/work/white6-fresh-scene-20261202/board-movement-evaluation.txt

This supersedes earlier statements that the fresh-scene/2second change is not
installed. Prior failures, receipts and timestamps below remain historical.

---

# Current checkpoint: Black5 accepted, White6 pending — December 2, 2026

Preserve FIVE physical accepted stones: points300,60,287,72,289. Same saved
game25D977E1-9A0D-4D10-AD48-0F45CC0CC876, logical moves[300,60,287,72,289,320].
White6 point320/display R17 is pending, NOT physically accepted: leave it empty.
App automatically paused after laser_operation_fault; pendingPlacement=true.
Elapsed clocks Black462.74003070918843, White40.11891245795414. Do not remove
accepted Black5, reset/replay the game or D4/D16, or manually accept White6.

Dave reconnected USB and requested continuation. The reviewed03b20d1 launcher
passed both camera/identity preflights; root acknowledged READY under existing
attendance authorization. FreshOFF and darkholding passed. All62 thermal pairs
retained1899/2334, max17C/17C, hardware errors0. Black5 then accepted normally.
White6 worker selected historical D4, resumed holding and independently queried
POSE1899/2334 twice. It failed before GOTO or any illumination command:
"Current dark occupancy frame is stale or future". Retained departure frame621
was2.045seconds old at failure capture; geometry and occupancy execute before
the unchanged600ms scene/dispatch checks. No optical White6 success is claimed.

The app had already auto-paused when root's Pause action found no matching
control. Accessibility confirmed Game paused, pending White R17 and Retry laser.
Root closed the driver: fullOFF verified at1796276382.346477, no close error.
USB may stay connected; software laserOFF/motor release verified. No separate
physical switch is established—earlier power-off meant unplugging USB.

Offline timing diagnosis is underway. Do not retry the consumed point attempt
or relax freshness/one-use/occupancy/pose guards; review a concrete continuation
before another physical launch. No extra READY keyword is required. The latest
installed app, host03b20d1, firmwarev44, calibration and shared capture root remain.

Outcome: /Users/Dave/Documents/SGF PLayer/work/white6-startup-20261202/startup-attempt3.json
Game: /Users/Dave/Documents/SGF PLayer/work/white6-startup-20261202/game-after-black5-pending-white6.json
Run: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796276284328664000
Worker: events/1796276360698486000-feedback-74/result.json

This supersedes prior four-stone, USB-absent and Black5-next checkpoints.

---

# Current checkpoint: controller USB absent — December 2, 2026

Dave confirms physical laser power is OFF. He briefly placed Black5 but removed
it before recognition; saved game still has exactly [300,60,287,72], paused,
pendingPlacement=false, clocks Black410.9719692086801/White38.77191049978137.
Preserve these four stones. No accepted move was removed or rolled back.

Fresh restart was reviewed as eligible because the preceding targetless run
never claimed a cold-start seed. The immutable installed White6 package and
all fresh encoder/POSE guards remain required. The restart passed both camera
preflights, but after the agent acknowledged READY under existing authorization,
the controller identity check refused: expected USB controller/port unavailable.
No driver or controller was opened, and no new hardware action occurred.
Read-only IORegistry inspection confirms the expected controller is absent,
not merely on another serial port. The app remains paused. Last verified full
OFF remains1796275841.3848658 from the preceding completed shutdown.

Clarification pending: whether laser-power-off disconnected USB or used a
separate switch. Resolve actual physical connection before another launcher
attempt; no automatic retry and no additional READY keyword required.
Reviewed host03b20d1 remains installed; app/firmware/calibration unchanged.

---

# White6 startup interrupted before Black5 — December 2, 2026

Current state: same game paused at four accepted moves; preserve all four stones.
Host03b20d106dcdca73c4f8ddc4fd773ff3a77361af remains installed and reviewed.
No Black5 or point worker occurred. The first startup passed preflight and
entered dark holding with encoders1899/2334. A camera-frame delay then caused
OFF and automatic reengagement. Root paused and closed the driver rather than
continue with interrupted first-admission evidence. Full OFF verified at
1796275841.3848658; no controller error. All43 paired samples stayed1899/2334,
max temperatures16C/17C, hardware errors0. No optical White6 success is claimed.

Elapsed clocks now Black410.9719692086801, White38.77191049978137; Black to play.
The prior installation snapshot's clocks/hash are historical, not current.
Post-stop20-second camera metadata check saw153 frames, maximum capture gap
0.298seconds, no hand obstruction or invalid alignment. This does not diagnose
the earlier transient. Restart eligibility is being reviewed offline; no
automatic restart or guard relaxation is authorized by this note.

Physical laser power OFF was requested; the user said "done" and clarification
is pending. USB remains connected. No new READY keyword is required for attended
work. Source optical D4 evidence and all installed guards remain unchanged.

Evidence: /Users/Dave/Documents/SGF PLayer/work/white6-startup-20261202/startup-attempt1.json
Shutdown: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796275773423972000/launcher-result.json
Saved game: /Users/Dave/Documents/SGF PLayer/work/white6-startup-20261202/game-after-attempt1.json

This checkpoint supersedes the earlier installed-but-not-started state below.

---

# White6 continuation installed — December 2, 2026

Host 03b20d106dcdca73c4f8ddc4fd773ff3a77361af is installed side-by-side and selected by the reviewed
launcher. Manifest SHA256 626c189fddd7df67b623cf3f94d88bb2fb994ca549750e01343a4a9d1fc49625.
The signed app0.302/build303, firmwarev44, calibration, capture root and saved
four-move game are unchanged. Preserve all four accepted stones and elapsed
clocks. No new game, replay of D4/D16, or recalibration is needed.

The successor retains the historical D4 evidence and requires fresh encoder
and independent POSE agreement, current scene/vacancy and bounded departure
before first light. Admission is restricted to ordinary White6 in the same
game; the four occupied targets are excluded. Physical White6 validation is
still pending. Installation performed no controller or hardware action.

Offline validation: focused15 checks and all8 paired contract stages passed.
The full host run collected1823 cases with65 skips and one missing-fixture
module import error. After restoring exact historical fixture bytes with
provenance, the complete affected module's top-level assertions passed.
This is aggregate completed coverage, not a claim that the raw full run was
clean. Independent package review and exact installed inventories passed.

App remains open and paused at Move4, pendingPlacement=false, Black to play.
Driver remains closed at this installation checkpoint. Last verified fullOFF
was1796273897.7733467. Physical laser switch state is not freshly confirmed;
leave USB connected. Current attendance authorization requires no extra READY
reply. Root acknowledges the launcher prompt only after passing preflight.

Next procedure: /Users/Dave/Documents/SGF PLayer/work/white6-startup-20261202/test-plan.txt
Install evidence: /Users/Dave/Documents/SGF PLayer/work/white6-startup-20261202/host-install-receipt.json
Independent review: /Users/Dave/Documents/SGF PLayer/work/white6-startup-20261202/review.json
Validation detail: /Users/Dave/Documents/SGF PLayer/work/white6-startup-20261202/validation.json

This supersedes earlier statements that White6 requires an uninstalled change.
Earlier test outcomes remain historical evidence; White4 was placed before
the laser and must not be claimed as a successful optical startup.

---

# Physical test checkpoint — four accepted moves, December 2, 2026

Game25D977E1-9A0D-4D10-AD48-0F45CC0CC876 is paused at four camera-accepted
moves: Black300/B[pp], White60/W[dd], Black287/B[cp] (display Q3),
White72/W[pd] (display D16). pendingPlacement=false; no manual placement override.
Preserve ALL FOUR stones and the saved game. Clocks: Black371.4933022088371,
White38.77191049978137, Black to play. These are elapsed practice clocks; the
resumed intervals are retained, not reset. No calibration or historical move replay.

The USB controller was initially absent; Dave reconnected it and its expected
identity/port matched. Reviewed app/host pairing and camera preflights passed.
The saved historical laserRecheckReason=laser_operation_fault initially blocked
motor admission. The normal Retry laser action, with fresh OFF and a clear
camera while paused, cleared it. This recheck must be included when a restored
game carries that flag; waiting_for_clear_camera was a misleading request reason.

Targetless dark holding then worked. Fresh paired encoder telemetry matched the
historical D4 pose [1899,2334]. All144 recorded pairs retained those positions;
maximum temperatures were18C/18C, hardware errors0. Black3 was accepted while
holding; White4 was generated. Dave reports placing White4 at D16 BEFORE waiting
for the laser. The camera accepted it normally. The one logged point worker was
cancelled before recording any acquisition/confirmed dot. Do not describe this
as laser-guided White4 placement or completed independent POSE/optical startup.

Root paused after White4 and closed the driver. Latest actual full OFF receipt:
1796273897.7733467, AimControl v44 OFF, full_off_verified=true, no controller or
close error. App/camera remain open; automatic and continuous image recording,
next-game recording arming and click remain off. No desktop screenshot was taken.
Physical laser switch OFF was requested but not newly confirmed. USB should remain
connected; root clarified that the instruction referred to the physical laser
switch, not USB disconnection. Do not infer a physical switch state from software.

Installed app0.302/build303, host2f3abdc17d406aa0d568600e047ce54751eb5c30,
firmwarev44 and reviewed launcher are unchanged. Its historical D4 startup scope
is White4, now already accepted. Do not launch another ordinary point under that
scope, repeat White4, remove a stone, reset the game, or return to R18. Next ordinary
moves would be Black5/White6 and require a reviewed continuation/startup plan.
No new startup scope or release has been installed by this test.

Dave's no-redundant-READY instruction remains in effect: authorized attended work
does not require another exact-keyword reply. All hardware/preflight checks remain.

Outcome and saved state:
/Users/Dave/Documents/SGF PLayer/work/physical-test-20261202/outcome.json
/Users/Dave/Documents/SGF PLayer/work/physical-test-20261202/game-after-white4.json
Run, thermal evidence and verified shutdown:
/Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796273717996529000
Cancelled point worker:
events/1796273836974604000-feedback-28/result.json

This checkpoint supersedes earlier two-move/White4-next/current-READY statements.
Earlier records below are preserved for provenance.

---

# Attended-start procedure update — December 2, 2026

Dave requests no separate READY reply. His instruction to begin or continue the
current attended physical test is sufficient authorization through preparation
and startup; do not require an exact keyword or a repeated confirmation at the
launcher prompt. After successful preflight, the agent may acknowledge the
installed launcher's READY prompt as an execution step, with a brief notice
before controller startup. Record it as an agent acknowledgement under Dave's
existing authorization, not as a new statement from Dave.

The installed launcher/release is unchanged. Preserve all preflight, OFF
handshake, camera/hand, pose/encoder and illumination checks. Never pipe an
unconditional READY into an unreviewed launch or bypass those checks. Keep
hardware off during preparation. This does not authorize unattended operation
or automatic restart after a failed/interrupted test; ask only for genuinely
missing attendance or physical setup information, not repeated authorization.
This supersedes earlier requirements below for a fresh READY at the prompt.

Preparation has reached the installed launcher's prompt: app0.302/build303 and
camera are open, game25D977E1-9A0D-4D10-AD48-0F45CC0CC876 remains paused at two
moves, Black300/B[pp] and White60/W[dd] preserved. Camera reports two stones and
zero uncertain intersections; launcher preflight passed (grid difference3.181px).
Keep motors ready during play is selected; click, automatic diagnostic saving,
continuous recording and next-game arming are off. Controller has not opened;
no motor/laser action, recalibration, desktop screenshot or new placement.
The current-game file still matches installation SHA256
f67727d0f6693848a83fb4a52a2faa9a8eef4d63efce6c2f2a9247053b45306e.

Use the installed D4 encoder-checked startup for ordinary Black3/White4; keep
both accepted stones and do not repeat D4. The plan change itself starts no
hardware and resumes no game. Physical validation is still pending.

Updated operational plan:
/Users/Dave/Documents/SGF PLayer/work/game-position-install-20261202/test-plan.txt
Preparation receipt (historical state before this procedure update):
/Users/Dave/Documents/SGF PLayer/work/physical-test-20261202/pre-ready.json

---

# Installed holding and encoder-checked startup — December 2, 2026

Physical Go0.302/build303 and host2f3abdc17d406aa0d568600e047ce54751eb5c30
are installed and verified. Native releaseb83261d7d796331a1ea56a91a2cfeba36a76ce0b
contains the reviewed277cc05 runtime plus version/shared-capture build integration.
App binarySHA256367ab7623d7e3a9c2df1dfbdd3c91637ced43b6ab1aa7bd6efdc8031e8f44459.
Host manifestSHA256f38dd9115e5e357ac0832b277278e4a04f3e45817b1ea10a25d227f7bab43888.
Firmwarev44 unchanged. The signed app/driver pairing, all792host files, strict
signature/designated requirement and installed capture-root check passed.

APP AND DRIVER ARE CLOSED; HARDWARE REMAINS OFF. No active READY. No app relaunch,
serial access, motor/laser action, new camera session, screenshot or physical
calibration occurred. Latest actual physical fullOFF remains1796265595.0903556
plus Dave's physical-switch-OFF confirmation. Installation is not a physical test.

Preserve both accepted stones and game25D977E1-9A0D-4D10-AD48-0F45CC0CC876:
Black300/B[pp], White60/W[dd], two moves, paused, pendingPlacement=false.
Clocks Black225.6019863751717/White8.316196708008647, Black to play, no running anchor.
Saved game, calibration/reference, preferences, registry and209protectedfiles
are byte-identical. Only three protected control files changed deliberately:
appInfo.plist, reviewed launcher, current-release pointer. Quitting the already-open
old app changed only reference.savedAt; that was compared field-by-field, retained
for audit, and restored to the exact original bytes before installation.

Dave explicitly asked to try the assumption that motors have not moved. The
installed cold_start trial therefore uses original measured D4 [1899,2334] as
historical evidence, then requires NEW stationary paired encoder readings and an
independent POSE within3counts before any GOTO/PREPARE/light. A mismatch refuses
the attempt. The old D4-target-specific restart selector is disabled; no stone
removal or automatic move to the original startup anchor is requested.

The one-use startup is scoped to this game's next ordinary White4 after human
Black3. Initial targetless standby may precede the point under its fresh GA and
first H-to-RS. Cooling/re-engagement, unexpected movement or changed identity
cannot supply this startup. Current camera epoch and scene are independently
qualified; original sample timestamps/epoch are never rewritten as current.
One bounded laser-off departure, measured settlement, fresh landing vacancy
across allowed encoder drift, and a new full-board dot precede further correction.
Normal subsequent moves use continuously held in-process measurements. Expected
single-frame missing/weak/ambiguous dots get one dark stationary retry; a stale
processed prelight image gets one replacement proof. No historical move replay.

Validation:1822host tests,65skips, no failures/errors on final unchanged full run;
all8paired stages passed for2f3abdc/b83261d. The first full run hit a temporary-file
teardown race in an existing test; two targeted reruns and the final full rerun
passed without code changes.43native build/storage tests passed; signed app Swift
inputs match the reviewed runtime. Independent runtime and package reviews done.

Evidence and rollback:
/Users/Dave/Documents/SGF PLayer/work/game-position-install-20261202
install-receipt.json, validation.json, protected-after.json, package-receipt-2f3abdc1.json,
postinstall-audit.json, rollback/, replaced-installed-0301.app, test-plan.txt.
The first install preflight found a codesign stdout/stderr parser issue before
any replacement; parsing was corrected with strict checks preserved and the
second transaction completed successfully. Both logs are retained.

CaptureStorage contract acknowledged by app/release and laser/analysis owners.
Installed0.302now resolves the shared local root; no capture was moved, deleted,
uploaded or migrated. No Google Drive or registry change. App is closed and no
new capture writer is active. Automatic recording/cleanup is not part of install.

Next: keep both stones and hardwareOFF until Dave is ready. Follow test-plan.txt
and the reviewed launcher's fresh attended READY prompt. The first test checks
D4 encoder agreement before intentional aiming, then normal Black3/White4 and
holding through placement. Do not repeat White2, clear/reset the game or remove D4.
Keep motors ready during play must be selected when preparing that attended test;
installation did not change live preferences. Whole-game heat/holding, actual
encoder agreement and physical response/latency still need physical validation.

---

Earlier checkpoints are preserved for provenance; the installation above supersedes
their statements that the reviewed changes are not installed.

# Offline holding and visual recovery checkpoint — December 2, 2026

Preserve both accepted stones: Black300/B[pp] and White60/W[dd]. Game
25D977E1-9A0D-4D10-AD48-0F45CC0CC876 remains paused at two accepted moves,
pendingPlacement=false. Hardware remains OFF. No app launch, camera or serial
access, screenshot, installation, recalibration, or physical test occurred.

Committed/pushed source candidates on codex/game-position-continuity-20261202:
- Host7ad5a00c836b96ffc4170c315715a7b94f4a8d3b, including complete-spotc9bdd50.
- Native277cc0547ad9ea17cac00b43e27f6f4bdffa5983, based on current0.301 source.
Neither candidate is installed. Installed host5294298/native0.301-build302/v44
and the launcher remain unchanged. Latest actual OFF1796265595.0903556 and
Dave's physical-switch-OFF confirmation remain the only physical end receipts.

Implemented offline: retain the original measured board/motor correspondence
through monitored holding, then command one bounded laser-off departure before
finding a fresh full-board dot at the next target. Check actual settled pose,
current dark occupancy and permitted encoder drift before illumination. Never
retimestamp the old measurement, relight a known occupied old target as fallback,
or repeat that historical departure on a visual retry. Native target staging
no longer emits redundant standby revisions. Qualified hand entry and the real
native standby join one finite transition with unchanged request leases.

Dave clarified that routine visual trouble should pause and recover instead of
shutting everything down. Expected single-frame absent/weak/ambiguous dots now
get one dark stationary fresh-image retry per shared work episode. Expired
processed landing evidence gets one new proof in the same acknowledged dark cue;
at the actual SWEEP write this requires proof of zero attempted writes/bytes.
There is no additional move or motor re-engagement in those retries. Actual
loss of holding, pose/scope/transport/controller faults, independent safety loss,
and repeated failure after the allowance retain existing failure handling.
The first dark departure is single-attempt. Cold/released startup still needs
independent verification; current hardwareOFF is not a preserved powered hold.

Validation:1807host tests,65skips, no failures/errors; five native suites pass;
eight paired contract stages pass. Independent offline review included. The
first full run exposed two incomplete test fixtures; those were corrected and
the final full run passed. All212protectedfiles remain byte-identical, including
game, clocks, calibration/reference, storage registry and launcher selections.
No model learning, capture relocation/deletion/upload/migration, or path change.
Laser/analysis acknowledges CaptureStorage.md and its shared root for readers;
release resolver integration/installed-app path mismatch remain separate.

Evidence/report:
/Users/Dave/Documents/SGF PLayer/work/game-position-continuity-20261202/report.txt
Host source: /Users/Dave/Documents/SGF PLayer/work/complete-spot-20261202/source
Native source: /Users/Dave/Documents/SGF PLayer/work/game-position-continuity-20261202/native

Next: keep hardwareOFF and both stones in place. Keep motors ready during play
remains opt-in; no live preference changed. Source implementation is complete
for the scoped warm transition and specific visual retries; physical timing,
whole-game heat/holding and cold startup have not been validated by this work.
Any future installation or attended physical test needs a separate current
release plan and fresh READY at the actual launcher. No physical test is active.

---

Earlier checkpoints below are historical where they conflict with this one.

# Offline complete-spot checkpoint — December 2, 2026

Preserve the two accepted stones: Black point300 / SGFpp and White point60 / SGFdd.
Game25D977E1-9A0D-4D10-AD48-0F45CC0CC876 remains paused at two logical moves,
pendingPlacement=false, with camera-verified position. Do not re-aim occupiedD4
or request another Black move. Hardware remains OFF; no app, camera, serial,
installation, firmware, calibration, or physical test actions occurred.

Offline candidate c9bdd50c1f8695a349640e07f34b51618ebfa345, branch
codex/complete-optical-spot-20261202, forms the complete red-change + newly bright
clipped-core footprint BEFORE the unchanged20px minimum. Every rival is formed
by the same rule. Full component extent is measured before containment checks;
broad glare is rejected rather than cropped. Separate clipped islands joined by
dim shoulders remain ambiguous, and rivalry considers red anchors as well as
complete centroids. Existing 33px extent/500px maximum, ordinary multi-frame
path and live safety checks remain. Click stays deferred; learning remains off.

All four recent original detector failures reproduce under their deployed source;
the candidate accepts frames861/124/365/243 with areas148/88/111/68. Frame243 has
28newly saturated white support pixels and a strongest red lobe of16px. The old
5px glint still fails minimum area using the recorded component log; its exact
original pixels are unavailable. This is offline evidence, not physical validation
or a claim that every compact reflection can be distinguished in one frame.

Validation:1721host tests,65skips, no failures/errors; independent test/review work
included. All212protected files byte-identical to the pre-work snapshot, including
game/clocks/calibration/reference/launcher choices. Historical local test fixtures
were copied with original paths and SHA-256 provenance; no capture relocation,
deletion, migration, cloud transfer, or active path changes. Laser/analysis has
acknowledged CaptureStorage.md for these offline readers, with no capture writer.
Release-owner integration and installed capture-path mismatch remain separate.

Source: /Users/Dave/Documents/SGF PLayer/work/complete-spot-20261202/source
Report: /Users/Dave/Documents/SGF PLayer/work/complete-spot-20261202/report.txt
Replay and validation: same directory, optical-failure-replay.json and validation.json.
Installed host5294298/native0.301-build302/firmwarev44 remain unchanged. No new
physical OFF receipt; latest real OFF is still1796265595.0903556 plus Dave's
physical-switch-OFF confirmation. Test-log mock READY/OFF messages are not receipts.

Next: keep hardwareOFF. Candidate is NOT installed. The old D4-specific restart
hint is still unsuitable for ordinary next-move acquisition; that policy needs
separate deliberate work. A future physical test requires its own reviewed plan
and fresh READY at the actual launcher prompt. No such test is active.

---

The installed/physical checkpoint below is preserved for provenance. Its proposed
complete-spot implementation work is superseded by the offline checkpoint above.

# Next Physical Go test

Current result — December 2, 2026

FIRST WHITE D4 IS PHYSICALLY PLACED AND CAMERA-ACCEPTED. Preserve two stones: Blackpoint300/SGFpp and Whitepoint60/SGFdd. Game 25D977E1-9A0D-4D10-AD48-0F45CC0CC876 is paused at two logical moves. pendingPlacement=false, camera_verified_position, no manual placement override. Do not re-aim occupiedD4 or request another Black move as a repeat of this test.

The driver is CLOSED; no active controller or READY. Latest full laserOFF/motor-release receipt: 1796265595.0903556, AimControlv44OFF, no controller error. Dave then explicitly switched physical laser powerOFF. Native guidance is disabled through Continue without laser. Nativeapp0.301/build302 and firmwarev44 remain unchanged. Clocks: {'blackSeconds': 225.6019863751717, 'whiteSeconds': 8.316196708008647, 'blackToPlay': True}.

Selected host529429819196e5e932ed4858517ab17d298fe527 is committed/pushed and independently verified (766files/706sourcefiles, eight paired stages). Package manifestSHA256631e1cfebf1a5c99fe5da37934182b58774a9fe896e942af67de4e32af911eb8. It remains an attended experiment, not fault-free ordinary play. Root owns all app/hardware actions; delegates remain offline.

Latest run reacquired D4 without correction motion in10.78s;30accepted observations across11.91s and two lit geometry renewals. Optical ages0.226–0.526s. The earlier run had reachedD4 in25.3s and held9.6s with24on-target observations. Camera target frames are preserved.

The latest hold stopped before hand entry on frame243: the largest qualifying red fringe was16px and another10px, below the20px primary minimum. Its nearly white clipped core was omitted by the red-chroma mask; the entire visible dot was a compact68px footprint. Frame age187ms, hand=false, alignment=true. This was not the600ms issue. Dave placed White after the invitation. Native fault pause prevented automatic placement acceptance, so physicalOFF/camera-only continuation was used. The camera then accepted White normally; root paused immediately afterward. Do not describe this as uninterrupted laser-guided placement.

Installed fixes: one-frame dot measurement, first-on-target reuse, fewer launcher fits, camera-epoch binding, experimental2s occupancy timeout, bounded bright-core support, and the existing20px minimum applied consistently to rival spots. Click is deferred by Dave. The check ledger records original purposes and changes. The historic222px erroneous glint was5px; minimum strength still rejects it. Intermediate600ms gates and live hand/camera/lease/geometry/motion/OFF guards remain. Automatic learning/persistent anchor updates remain disabled.

Next work is OFFLINE: form the complete optical spot from red fringes and newly bright clipped core before minimum-area qualification. Preserve separate-spot rejection and replay all recorded failures rather than adding another single-frame exception. The selected restart hint is scoped to the now-completed D4 test, so ordinary next-move continuation also needs deliberate acquisition policy work. Restore click only after positioning/placement flow is reliable. No further physical run or new Black move is active.

Outcome and accepted-game/camera evidence: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796265534945180000/first-white-accepted
Worker report: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796265534945180000/events/1796265552013963000-feedback-53/result.json
Installed package: /Users/dave/Library/Application Support/Physical Go/LaserDriver/529429819196e5e932ed4858517ab17d298fe527-app0301-minimal-v1
Independent package review: /Users/Dave/Documents/SGF PLayer/work/new-location-20261201/minimal-experiment-independent-review/package-inventory-52942981-receipt.json
Source: /Users/Dave/DYNAMIXEL-Go-Pointer-worktrees/new-location-prelight-20261201
Operational state: /Users/Dave/Documents/SGF PLayer/work/new-location-20261201/session-status.json

The original39calibration samples, original genuine empty reference and original286-move SGF are preserved; original SGFSHA2561ddab094804e05d4c2b04fb29e3b0844400b44223bf22d1109f904fe3f7f7d20 reverified. Against the last212-file protected backup, only current gameJSON and the two intended launcher-selection files differ. No native rebuild/relaunch, firmware, system-time or backup-service change occurred.

No desktop screenshots without advance notice. Use accessibility text and camera-only frames. Read CaptureStorage.md and query capture_storage.py --root before capture work. Shared host root remains /Users/Dave/SGFPlayerClean/PhysicalGo/Captures. Installed native capture-path mismatch remains a separate migration blocker; no migration is authorized. For any future physical run, prepare/review first and obtain fresh READY at the actual launcher prompt.

Dave reported continued approval pop-ups despite choosing unlimited permissions. Effective tools still advertise restricted/workspace-write access; local config had no top-level sandbox/approval override. Current-chat permission selection and app restart may need checking. Do not confuse these tool approvals with physical READY.
