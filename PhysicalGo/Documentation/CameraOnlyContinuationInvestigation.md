# Camera-only continuation after the 0.278 physical session

## Scope and status

November 30 offline repair candidate, not installed or physically accepted. The
preserved game has 18 physical stones and 18 logical moves. White D6 is physically
placed but acceptance is pending. App, camera and driver are closed; the user
turned the physical laser switch off. No game, clocks, calibration, live defaults,
or hardware were changed by these tests. User-confirmed darkness remains distinct
from an actual controller OFF receipt, including the final disconnected-serial
shutdown result.

## Three reproduced progress failures

1. **Resume rotated the broker epoch without rebasing manual proof.** A pending
   game sets its play session again on Resume. With actual broker frames present,
   this revokes publication and resets the stream. The manual confirmation stayed
   scoped to the old epoch, rejecting every subsequent frame. Existing synthetic
   tests supplied frame metadata directly and never populated the broker, so they
   missed the real revocation path. Stream reset now drops the old current frame
   and restarts the manual camera barrier in the new epoch. It preserves the
   user's physical-switch confirmation, not the prior frame proof. A high old
   frame counter cannot become the new stream's minimum.
2. **The model asked for darkness before applying the current safety verdict.**
   Manual proof requires the current frame's capture time to equal the clear
   verdict's capture time. `receiveCameraFrame` previously updated `currentFrame`,
   queried proof while `clearAt` still described the previous frame, then applied
   the current verdict. Readiness between callbacks could succeed while every
   callback rejected observation. The model now applies current safety, queries
   proof, checks epoch revocation, and only then adopts lighting/game evidence.
3. **Disable stopped the publication needed to complete fault Resume.** After
   Retry and a healthy OFF response, disabling guidance rotated the epoch and
   suppressed camera metadata. The host had no current-epoch watermark to attach
   to its OFF response. Publication now remains available while awaiting fault
   Resume. This grants observation publication only; the request remains OFF.
   Missing watermarks still reject Resume, and actual host-provided proof plus
   a newer flushed frame is still required.

The status now explicitly identifies user-confirmed physical power-off in
camera-only mode. It does not assert controller acknowledgement. Thresholds,
calibration, post-OFF flush, freshness, timestamp provenance and hand/alignment
requirements are unchanged.

## Evidence and offline validation

Saved source evidence is in the attended run
`physical-camera-only-0278-20261129/attended/1796024424849052000` beneath the work
artifact directory. Its disabled snapshot contains request sequence 8 in a new
epoch, a real OFF status without `evidenceAfter`, and old-epoch safety metadata.
The manual placement trace contains 362 fresh observations (108.5–233.7ms old)
and repeated `waiting_for_dark_laser_evidence`; full D6 placement pixels were not
recorded. These observations establish the symptom, while production broker/model
regressions establish the source causes.

`--camera-only-continuation-test` runs actual production broker, coordinator,
PhysicalAI and ExperimentModel code with private IPC, defaults, archives and
fixture pixels. The pre-repair runtime fails 10 of the original 31 checks; all
safety-negative controls pass. The candidate passes 33 checks, including two
additional synthetic uncertain/confident placement checks. Coverage includes
Resume epoch change, new barrier flush, old epoch/counter rejection, invalid or
unknown safety, timestamp provenance, stale frames, re-enable revocation,
Retry→Disable publication, missing versus valid OFF watermark, and the real
model's clear→hand→clear callback path. Uncertain synthetic stones remain pending;
repeated confident clear observations complete normal pending placement without
starting another engine move. This does not prove physical D6 recognition.

Existing suites also pass: worker safety 61, independent camera safety 18,
guidance continuity 293, monitored standby 423 and native point conversation 2.
The new runner initially failed to compile due to a test-only nested type typo;
the corrected runner passed against the same built runtime. The existing worker
model test now injects a private calibration archive root at construction, as does
the shared isolated model helper. Production constructor defaults are unchanged.

Logs, immutable build receipts, the baseline and source evidence are retained at
`/Users/Dave/Documents/SGF PLayer/work/native-qualification-loop-20261129`.

## Architectural lesson and remaining work

Central transition ownership helped localize the repairs but did not cover the
facade/model/broker ordering boundary. A lifecycle state machine also needs
progress tests using real resource presence and the actual callback order;
fabricated metadata alone does not model broker-triggered revocation. Observation
publication and actuator permission must remain independent: disabled output can
still require camera metadata to prove recovery.

The earlier D6 alignment-invalid/epoch-reset loop is **not claimed fixed**. Saved
traces establish fresh alignment failure followed by repeated new epochs, without
a hardware reconnect or a main-thread stall. Available saved-frame comparisons
using logical versus physical expected boards both qualify, so they do not yet
prove the exact alignment trigger. Full recording stopped before that episode.
Further causal replay and narrowly scoped diagnostic work remain separate from
this camera-only repair. An attended test is still needed after reviewed integration.
