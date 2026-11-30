# Continuous O15 native/host synthetic campaign

**Installation follow-up:** the validated candidate was installed as0.277/build278 after a verified rollback backup. App and driver remain closed; physical acceptance is pending. [Current install receipt](</Users/Dave/Documents/SGF PLayer/work/o15-install-0277-20261129/install-receipt.json>). Results and pre-install statements below describe the earlier offline stage.

November 29, 2026. **Offline validation passed; no additional production defect
found in this bounded campaign. Nothing installed or physically activated.**
This extends the [prior repairs and isolated tests](O15SyntheticReliabilityInvestigation.md)
with one continuous game/coordinator/broker instance and one host runtime.

The final journal contains 105 completed native/host events, 29 simulated light
commands, one confirmation cue, zero engine requests and exactly one synthetic
placement confirmation. Both `request_lease_expired` and `camera_frame_stale`
were observed, followed by automatic recovery of the same pending O15. No manual
Show Again or extra Resume was used to rescue recovery. All 14 logical moves
remained identical; the independent clock oracle accounted for active elapsed
time and pause without changing the inactive White clock or turn.

Seven actual blocked-read barriers entered, released and completed: a 250ms
camera read across a stream restart, an 800ms request read while native
heartbeats continued, and five camera reads delayed by 25, 100, 374.050,
545.701 and 608.017ms. A fixed seed shuffles the five delays in the same session.
These are virtual-clock controlled delays at actual file-read boundaries, not
measured operating-system delay distributions. The 545.701ms value is a stress
input; the physical record measured a **native status read**, not a host camera
read of that duration. This experiment does not establish the first physical
stall's cause.

The sequence also submits an old native frame after epoch retirement, invokes an
actual saved host feedback closure after its generation retires, introduces a
hand obstruction, withdraws it, and supplies synthetic stone observations at
confidence 0.79 and 0.8. Duplicate captured observations cannot supply three
independent witnesses. Placement is accepted only after matching darkness and
three fresh, scoped observations spanning at least 450ms. The simulated controller
ends fully OFF; that receipt is not a new physical controller receipt.

## What runs, and what is simulated

The persistent Swift peer uses actual `PhysicalAI`, guidance and frame-broker
code. A persistent Python `BridgeRuntime` runs its actual input, coordinator,
watchdog, publication and supervision threads, `LeaseGate`, `FrameReader`, and
gameplay camera cache/guards. Native requests and host status files cross their
temporary namespace unchanged. Neither producer IDs nor revisions are rewritten
to make a result current.

Sensor pixels are synthetic 2×2 images; board labels/confidence and clearance
verdicts are supplied downstream of recognition. Calibration binding, actuator,
thermal and optical measurements are fake. The production aiming loop and serial
firmware are not exercised by the fake point worker. This cannot validate vision
accuracy, motor behavior, real alignment, optical error or physical holding.

The broker's hardcoded publication clock is adapted in the **test writer only**:
only `publishedAtUnix` changes to the explicit virtual wall clock; original and
injected values are journaled. Capture/arrival times, identity and verdict remain
unchanged. Host status publication is frozen around each native command with the
file-publisher lock, so exact consumed bytes are auditable. The lease/actuator
gate stays independent. This controlled interleaving does not explore all
operating-system scheduling or filesystem behavior.

## Independent verification and retained failures

The verifier imports no production modules. It binds every simulated light to
an actual native request publication, immutable broker metadata, correct camera
scope and independently recomputed age bounds. It checks the exact cue callback
and consumed optical evidence, request history, clock accumulation, dark placement
witnesses, automatic recovery and structured final OFF fields. A pass flag alone
cannot establish success. All 27 corrupted-journal controls are rejected.

Independent review demonstrated four verifier gaps: injection-only light rows
were skipped, a repeated frame identity could carry changed metadata, and the
cue callback target itself was not checked, and relative clock accounting did not
pin the initial saved clocks. All four were repaired and added
as negative controls; the unchanged real campaign journal still passes. These
were verifier defects, not newly demonstrated production defects.

Earlier smoke/chain/generated logs remain retained. Harness corrections included
explicit fake methods in multiple inheritance, exact OFF wire syntax, waiting
for actual heartbeat admission before advancing time, allowing valid full OFF
for retain-only standby, removing manual recovery assistance, and fixing
placement-fixture assumptions. Intermediate expected-message mismatches in the
mutation controls were corrected. Passing summaries refer to the final journal,
not every earlier attempt. No production change was needed in this batch.

## Source, evidence and reproduction

Native production remains `0b24576`; final test peer is `9ad1d23`, built with
`PHYSICAL_GO_SHARED_REGRESSIONS=1 python3 PhysicalGo/build.py --composed-native-peer`.
Host production remains `d71d2a1`; composed test source `ad84056` was integrated
into the tested host worktree as `ae52c27`. The test-only runtime additions are
`Tests/ComposedNativePeer.swift`, its suite registry entry, and
`Firmware/Experiments/ComposedO15/`. Root verification lives in
`Tools/verify_composed_o15.py` and `Tools/test_composed_o15_verifier.py`.

- [Final journal and source hashes, exact reproduction command](</Users/Dave/Documents/SGF PLayer/work/o15-composed-20261129/generated-final-v2-summary.json>)
- [Independent final result](</Users/Dave/Documents/SGF PLayer/work/o15-composed-campaign-20261129/independent-final.json>)
- [27 mutation controls](</Users/Dave/Documents/SGF PLayer/work/o15-composed-campaign-20261129/verifier-controls.json>)
- [Independent review](</Users/Dave/Documents/SGF PLayer/work/o15-composed-campaign-20261129/independent-review.json>)
- [Final validation and artifact hashes](</Users/Dave/Documents/SGF PLayer/work/o15-composed-campaign-20261129/validation.json>)
- [Preservation audit](</Users/Dave/Documents/SGF PLayer/work/o15-composed-campaign-20261129/preservation-final.json>)

Use native `/Users/Dave/SGFPlayerClean-worktrees/o15-native-latest-safety-20261129`
and host `/Users/Dave/DYNAMIXEL-Go-Pointer-worktrees/o15-host-freshness-20261129`.
The canonical native repository has current documentation but older runtime
sources. Earlier broad suite results remain evidence for unchanged production
source; this batch ran the new composed peer/campaign and verifier controls,
not another full host/native suite. Installing a candidate still requires fresh
release provenance and installed-pair verification.

## Lessons and next physical boundary

Testing components individually was insufficient to demonstrate recovery across
their boundaries. Continuous identity, evidence age and state must survive the
whole sequence, and tests must reject stale evidence as well as demonstrate
eventual progress. A safe shutdown under starvation is expected; recovery must
then obtain new authority and fresh observations rather than renew old evidence.

Synthetic placement remains useful even when the current incident is a timing
fault: it tests whether recovery leaves the rest of the game able to finish the
pending move exactly once. Independent negative controls are equally important:
a convincing journal can expose holes in the checker rather than in production.
This campaign adds composition coverage, not proof of all race orderings or a
statistical reliability estimate.

All 211 protected files are unchanged. Installed **0.276/build277** and its host
package were reverified; app, driver and peer are closed and the controller port
has no owner. The physical board was neither imaged nor manipulated. Preserve
13 stones, 14 logical moves, White O15 pending/unplaced, paused clocks
Black2133.188979874132s/White67.45629591704346s and reference/calibration. Last
actual full OFF remains **1795993420.4040282**; no READY is pending.

PG-06a/PG-16 and PG-44/PG-45 retain their installation/physical gates. The next
useful physical test follows candidate build/install verification and fresh
attended READY, with both native and host tracing enabled. Check real webcam
alignment without a calibration tour unless evidence requires one. Verify
acquisition, click, holding/recovery and eventual White placement, then obtain a
fresh actual fully-OFF receipt. Do not start another Black move.
