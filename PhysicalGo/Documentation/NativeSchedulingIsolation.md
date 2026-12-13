# Native scheduling isolation — milestone 1

December 4, 2026. Implemented and offline-tested: 18 focused suites pass.
Installation and physical acceptance are separate gates. The canonical integration checklist is authoritative.

## Baseline and scope

Source baseline: `0fc4112dc2834b61f9a7d106763ff4276714cdb9`. A production-adapter
test blocked Main for 2.205 seconds while a fake host continued reading at 20 ms
intervals. It saw no fresh point renewals and 81 expired reads; first expiry was
about 582 ms after the block began. The lease remained 600 ms. This reproduces
the scheduling vulnerability; it does not establish the cause of the historical
70.677-second Q17 hold failure.

The change retains the coordinator, recovery reducer, host protocol and timing
limits. Hardware, installed software, saved game, calibration and the verified
pre-architecture backup are outside the implementation's write set.

## Ownership inventory

| Owner | Inputs and state | Effects |
| --- | --- | --- |
| `PhysicalLaserGuidance` facade | Main-owned bindings, explicit game intent and operator commands | Synchronous short control commands; asynchronously renders immutable status and delivers scoped callbacks |
| `PhysicalGuidanceControl` | Serial coordinator/recovery, event/effect mailbox, status bytes/provenance, timer, publication completions | Frame revocation, request decisions, independent 200 ms timer, IO submission, fault detection |
| `CameraCapture` | Capture queue session/request generations, PTS, detached pixels, cadence, health/watchdog | Sends detached frames directly to safety before coalesced Main delivery; stream termination revokes the template |
| `ExperimentModel` | Camera/grid/reference/threshold/perimeter/occupancy configuration, accepted lighting/tracking snapshots | Installs immutable standing safety configuration; owns full recognition, grid recovery, recording and UI |
| `CameraAnalysisPipeline` | Immutable input and original capture identity, worker hand history, bounded pending input, raw detector cache | Same-frame exposure/alignment/hand/lighting/movement verdict; separate full-recognition completion |
| `PhysicalLaserFrameBroker` | Locked epoch/frame counter and publication authority | Independent bounded safety and PNG writers, epoch/capture-floor fencing |
| `LatestFileExchange` | Independent status and request IO; original decision times | One in-flight and newest pending write; explicit pending-write discard on revocation |
| `PhysicalAI` | Authoritative moves, pending target, history and clocks | Consumes exact scoped full observations; never accepts from the safety worker |

## Contracts and ordering

The existing request sequence binds target/session intent. Actual session and active-output target changes revoke old camera authority
before replacement intent. An ordinary AI turn can retain the camera epoch only
with a current matching dark standby receipt, healthy monitoring and paired clear
evidence. Each turn still resets target proof and the capture-time floor. Queued
pre-turn results cannot authorize a point or latch a placement on the new turn.
From full OFF, check the board before requesting motors and check again after
dark standby. A hand or placement interrupting startup requests full OFF.
Disabled camera-only logical cue changes reset target
proof while preserving the independent manual physical-OFF camera barrier. Explicit
configuration changes and capture termination also revoke. Camera configuration
carries model revision, camera/context, expected occupancy, reference/anchor,
perimeter, lighting and tracking snapshots, epoch and capture-time admission floor.
It remains standing configuration until replaced or revoked; no UI heartbeat is
required. Every captured image keeps its original timestamp and gets its frame
identity on the capture side, including frames awaiting initial configuration.

The detection queue retains at most its running work and the newest pending
safety input. A completed safety verdict goes directly to control before broker
IO. Current-frame identity and verdict enter as one reducer event. A late hand or
invalid verdict still inhibits within its original scope; it cannot be erased by
a newer clear result or restore an older freshness timestamp. Old positive
results never replace current control evidence.

Full recognition may finish after a newer safety frame. A bounded ledger holds
up to 16 exact clear frames with original times. Historical game evidence requires
uninterrupted current clearance, the original scope and existing freshness/dark
watermarks. Hazards and authority changes invalidate it. Target verification and
manual placement use that exact original frame. Recovery also retains only
already-qualified exact witness timestamps; no timestamp or deadline is renewed.

Darkness for alignment diagnosis is a distinct explicit query. It does not grant
game/target acceptance. Diagnostic-only results cannot update accepted lighting,
stone tracking, aspect, reference or move evidence. A movement interruption waits
for a subsequent qualified dark frame before requesting grid recovery.

The existing established-stone movement check runs before safety publication.
Its worker continuation retains only motion timing against Main's dark-approved
anchors, preserving their original age limits. Worker pixels cannot train the
game tracker or replace those anchors. Full game tracking retains its own input.

The control queue never synchronously waits for Main, image processing or disk IO.
Main may synchronously submit/query short control operations. UI snapshots and
notification slots are bounded; delayed UI delivery is rechecked for current
scope. Fault detection time remains distinct from delayed UI presentation.

Request completions return to control, not Main. Revocation discards pending
writes before replacement publication. The serial writer orders an already
in-flight old point before the newer OFF. Already-visible requests still expire
under the unchanged independent host contract. No queue isolation can prevent
global process suspension or guarantee physical host/device latency.

## Validation entry points

- `guidance-ui-isolation-test`: actual automatic adapter, detached capture,
  real synthetic-pixel analysis, broker files and fake host under Main blocking.
- `guidance-safety-join-test`: delayed exact-frame joins, hazards, scope changes,
  hardware dark watermarks, manual review and qualified recovery witnesses.
- Existing coordinator, recovery, camera/broker, IO, AI/manual-placement and
  camera-only continuation suites retain their separate responsibilities.

Use `PhysicalGo/build.py --<suite>` with a writable compiler module-cache path.
Test executables use isolated fixtures, not the installed application. Measured
synthetic test timings are offline scheduling evidence, not a physical hold claim.
The attended 15–20-minute Q17 hold remains a later gate; White 8 stays unplaced.

[Final validation and limitations](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/milestone1-scheduling-isolation.md>).
