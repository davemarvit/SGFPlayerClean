# O15 stop-policy diagnosis and repair — November 29, 2026

The latest0.277 physical test exposed two different problems. Both source repairs
are in host candidate `6b22094`, worktree
`/Users/Dave/DYNAMIXEL-Go-Pointer-worktrees/o15-stop-recovery-20261129`.
They are **not installed or physically validated**. Native recording-start repair `3666f73` is integrated in the tested native worktree and offline validated;
installed runtime and firmware are unchanged. App/camera/driver remain closed; O15 remains pending/unplaced.

## What needed to stop

Active output must lose authority when current control, hand-clearance or camera
proof is unavailable. An uncertain geometry fit cannot authorize laser pointing.
Neither condition proves a physical hazard was observed; it means the required
proof is absent. The software should distinguish withholding light and acquiring
fresh evidence from interrupting the whole game.

Root deliberately ended the attended run after the paused lease interruption and
initial geometry failure. This avoided repeating an unexplained attempt and kept
the first evidence. It was an operational decision, not proof that every automatic
pause was necessary or that the board needed recalibration.

## Unnecessary idle-OFF interruption

The request publication gap was real: last OFF sent1796019461.313105 expired at
9461.913105, with the next observed publication at9462.220660 (907.555ms gap).
However, full OFF had already been acknowledged at1796019441.4802394. There was
no active point, worker, powered holding receipt or unknown output to revoke.
The gate discarded its good OFF receipt, sent OFF again, and latched a new-revision
recovery requirement. That disruption provided no additional output protection.

`b497e17` clears the expired idle deadline and preserves the actual OFF receipt
only for a healthy, explicit, quiescent OFF request. The deadline does not become
live authority. Active output, powered standby, pending handoff/OFF, transport
faults, existing blocks and unknown output retain the previous strict expiry.
Later active requests still require fresh leases and normal admission.

The fault snapshot shows camera callbacks continuing while main delivery and
request publication ceased. It does not identify the blocking call. This repair
removes the unnecessary OFF-state latch; **it does not cure the scheduling stall**.
Two additional agents investigated the native/main heartbeat path and host/IO
path independently, using saved evidence and temporary offline fixtures only; findings follow below.

## Geometry: a fresh recheck instead of immediate whole-game interruption

The failure occurred in the initial **single-frame** binding check, before motor
admission and before the later three-frame geometry constructor. Recorded frame252
matches broker11 by exact original capture timestamp; publication/read timing
strongly identifies it as the likely consumed image, but the driver did not record
its read identity/PNG hash. Do not call this a proven exact consumed-frame replay.

Unchanged installed geometry code accepts21 of23 recorded frames249–271 and rejects
252 and265. Each rejection is followed by a frame accepted under the same limits.
Frame252's best proposal has grid p95 residual1.77955px against1.57909px; frame265
is1.60750px against approximately1.579px. Diagnostic use of a neighboring fit on the
same rejected pixels passes the original validator, pointing to unstable fit
proposals. Production does not reuse these neighboring fits or widen the threshold.

The candidate distinguishes grid-fit residual uncertainty from hard failures and
allows at most3 independently fresh initial checks within6seconds, entirely before
motor admission/light. Every attempt uses the unchanged complete geometry/binding
checks. Hand/identity/calibration/large-motion failures, cancellation and lease
expiry are not rescued. Frame ID and original capture time must advance in the
same epoch. Health/deadline checks run after expensive fitting and before return.
Admission and later aiming share the original finite work budget; it is never
restarted by retry. Persistent uncertainty still stops safely.

The initial check also now retains exact rejected PNGs, metadata and fit diagnostics
in a separate bounded buffer, including when a later attempt succeeds. Encoding
and file writes remain behind actual full OFF plus worker quiescence. This closes
the PG21 gap that left this physical run with `optical_failure_evidence.retained:false`.

## Offline evidence and remaining limits

Lease regression:8 focused tests (74 idle-gap schedules) and86 related tests pass;
the prior implementation fails the new counterexamples. Initial admission/evidence:
13 focused tests pass. Five recorded-image tests include actual252→253 bounded
admission with one budget, rejected252 retained and no controller command. Shifted
board/occlusion controls still reject. Independent source review has no outstanding
finding in scope. Full-suite and fresh eight-stage paired acceptance receipts are
recorded in the validation file below.

Recorded-pixel replay fakes delivery/controller/time boundaries. It proves recovery
logic and unchanged acceptance tests, not actual six-second performance, physical
holding, audible click timing or general reliability. The recording-start main-thread mechanism is repaired below. The earlier host
cached-frame refresh hiatus remains separate causal work.

[Validation and original evidence](</Users/Dave/Documents/SGF PLayer/work/o15-stop-recovery-20261129/validation.json>) ·
[Recorded geometry replay](</Users/Dave/DYNAMIXEL-Go-Pointer-worktrees/o15-stop-recovery-20261129/Firmware/Experiments/O15StopRecovery/README.md>) ·
[Lease diagnosis](</Users/Dave/Documents/SGF PLayer/work/o15-stop-recovery-20261129/lease/diagnosis.json>)

## Additional stall investigators: current causal findings

The native investigator identified `startDiagnostics()` converting a complete
hand-tracker checkpoint through JSONEncoder and JSONSerialization synchronously
on MainActor. The actual saved checkpoint is about28MB. Replaying the production
conversion against the decoded real checkpoint blocked MainActor for760–812ms
and prevented a queued heartbeat from executing. The recorded capture-start event
at1796019462.1279402 occurs immediately after this conversion in source and inside
the907.555ms publication gap. This is strong evidence for the latest recording-start
stall mechanism; there was no stack sample or explicit historical conversion span
to measure its exact contribution. It does not explain every earlier stall.

The native candidate moves conversion of an immutable value snapshot to the
existing serial recording writer, with the initial capture event queued before
frames. Complete checkpoint content and event order must remain equivalent; it
does not omit diagnostic evidence or relax control deadlines. Five recording suites pass285 checks, three native contracts pass718 checks, and
fresh paired acceptance passes all8stages against host `b79cd0a`. Independent review
using the actual retained checkpoint passes17 checks: old782.2ms main conversion,
new3.64ms startup, maximum main heartbeat gap23.4ms. Full183 compiled runtime source
hashes match integrated native `3666f73`. Nothing was installed or activated.
See [native detail and architecture lesson](DiagnosticStartupStall.md).

The independent host investigator found latest host request reads up to72.049ms
and status replacement25.368ms, insufficient evidence to attribute the907.555ms
native gap to host IO. In the earlier0.276 run, cached frame251 had383.489ms since
check and608.017ms since capture, indicating a cache-refresh hiatus. Frame906 was
already roughly579.820ms old when checked; bounded newest-frame reread addresses
that latter mechanism. Saved evidence does not establish the first hiatus's cause.
Twenty-three additional production-helper tests pass for atomic metadata replacement,
bounded reread and status-publication isolation; these are controlled offline
mechanism tests, not retrospective proof of a physical blocking call.

[Native investigation](</Users/Dave/Documents/SGF PLayer/work/o15-stop-recovery-20261129/native-stall/>) ·
[Host findings](</Users/Dave/Documents/SGF PLayer/work/o15-stop-recovery-20261129/host-stall/Findings.md>)

## Why retain a heartbeat, and which interruptions deserve reconsideration?

Dave explicitly questioned whether these limits and stops are too fussy. A renewal
is permission to continue the current instruction; absence of an explicit stop is
not evidence that a crashed/frozen producer still wants that instruction. Current
native publication runs every200ms and issues600ms leases. The driver has its own
controller supervision; its ongoing heartbeat cannot establish that the app still
owns the same move. A future autonomous owner could reduce dependence on the UI
thread, but it would need explicit ownership, cancellation and current-evidence
rules. A timer that blindly renews stale app intent would conceal the stall.

The600ms setting is an engineering deadline, not an experimentally established
hazard boundary. No evidence here establishes that601ms is physically dangerous,
or that widening it is the best repair. Evaluate nuisance interruptions, recovery
latency and allowed unsupervised operation together. Simply widening request lease
expiry would not widen the independent600ms camera gate or750ms thermal evidence
gate. No deadline changes are included in this candidate.

| Gate family | What ignoring it loses | Desired interruption policy |
| --- | --- | --- |
| App lease or driver link | Cancellation/liveness of the current intent | Revoke active output; automatically recover a classified transient from fresh state; no game interruption for achieved healthy full OFF |
| Fresh camera, hand/clear-view evidence | Ability to observe current hand entry, occlusion or board movement | Withhold light and recover from fresh evidence; do not equate a delivery delay with proven physical movement |
| Geometry/calibration/camera identity | Correct correspondence between target intersection and mechanism | Fresh full recheck for uncertain fit; changed identity or persistent failure must not inherit old approval |
| Dot detection, placement accuracy and current motor pose | Proof that the intended location was actually reached | Bounded correction/reacquisition; do not issue settled confirmation on missing proof |
| Thermal, electrical and controller telemetry | Knowledge of temperature/current/voltage/position and actual power state | Normal cooling can be automatic; hard trips, contradictory receipts and unknown OFF require stopping and re-establishing state |
| Work/time/correction budget | Termination of a nonconverging attempt | End the failed attempt without losing the pending move; do not restart its allowance indefinitely |
| Stone recognition confidence/stability | Evidence that the physical placement matches the logical move | Wait for adequate placement evidence; low confidence is not itself permission to advance the game |

This is a policy distinction, not a claim that every row already recovers without
user intervention. The current native coordinator treats classified camera/lease
failures as transient, but explicit controller/transport/setup/optical/operation
faults can pause the game. The initial geometry failure was classified optical,
which explains why one rejected fit escalated. The candidate retries the narrow
observed fit failure before that escalation. Broader stop-policy tuning remains
open; tests of guard enforcement alone do not establish that a chosen threshold
or escalation policy is appropriate.
