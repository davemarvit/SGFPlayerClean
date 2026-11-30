# First qualification-loss image evidence

PG46's D6 onset image was unavailable: bulk recording had stopped, and the
broker's small rolling PNG cache had replaced it. Metadata established fresh
alignment rejection but could not explain its pixels. This change retains
additional evidence; it changes no qualification, hand, lighting, game or laser
rule. It is an offline-tested candidate, not installed or physically validated.

Set `PHYSICAL_GO_QUALIFICATION_LOSS_DIRECTORY` to an absolute diagnostic output
directory **before process launch** to opt in. It is unset by default. This work
has not changed launchers, preferences, live files or recording settings.

`QualificationLossCapture` retains the first qualifying loss per process in a
unique `qualification-loss-UUID` directory. The worker producer in
`PhysicalLaserFrameBroker.offerWorker` supplies its exact admitted frame, camera
identity/context, original capture and arrival timestamps, input/reference/current
calibrations, safety verdict and caller. Both full analysis and pending safety
callers are distinguished. The analysis pipeline supplies its actual alignment
outcome and rejection reason (bounded text). No timestamp is refreshed.

Eligibility requires a prior fully qualified, explicitly hand-clear frame in the
same epoch/camera/context. A loss requires an explicitly clear hand, readable
exposure, no known lighting block, and failed alignment. Unknown lighting remains
explicit JSON null: alignment failure normally has no recognized observation from
which to obtain a lighting verdict. Initial unknown frames, normal hand entry,
unknown hands, known lighting blocks, exposure failure and revoked/reversed broker
frames cannot consume the receipt.

Exact current main completions also report alignment rejection or possible board
movement before setting recovery/revoking the epoch. A board-movement rejection
can follow that frame's valid early worker verdict; the saved predecessor is then
the preceding frame, never that rejected frame relabeled as an earlier pass.
Superseded main completions are skipped: the bounded cache cannot claim a newer
frame preceded the old result. The recorded caller identifies the evidence hook;
it is **not** an inferred arbitrary property setter or reset caller. Epoch-reset
trace events remain separate evidence.

The output is two unrotated camera PNGs plus a manifest with their SHA-256 hashes,
byte counts and provenance. `manifest.json` is written last; a missing/invalid
manifest indicates incomplete evidence. No game/reference/calibration is saved
back to application state. No bulk recording is started and no archive allocator
is consulted. Two valid CGImage references are retained before the loss (to handle
same-frame main rejection), then one prior/rejected pair is retained by the writer.
Each source is capped at 32 MiB and 8192 pixels per dimension. Accepted output,
including metadata, is capped at 32 MiB; metadata alone is capped at 64 KiB.
Exclusive new files are written directly, without an atomic temporary duplicate.
There is no tail, rotation, pruning or retry. Encoding/disk failure consumes this
process's one shot and emits a bounded latency event when tracing is enabled.
A partial directory is preserved, and cannot exceed the output budget.

Encoding, hashing, JSON and filesystem work occur only on a separate utility
queue. Producer admission uses a nonblocking diagnostic lock, so contention may
lose evidence rather than delay recognition/broker safety. A blocked writer holds
only the bounded pair and queues no further image work. Successful retention does
not guarantee the next physical failure will meet the eligibility gate or that
a full disk can store any evidence.

## Offline checks

The focused standalone runner compiles the production broker, capture, camera
timestamps, trace and file writer. It stubs unrelated vision type definitions;
it does not simulate physical recognition or optical accuracy. Full-runtime suite
`--qualification-loss-capture-test` uses actual vision types and compiles the
producer integration. Root owns the combined build.

```sh
swiftc -swift-version 5 -DQUALIFICATION_LOSS_STANDALONE \
  PhysicalGo/Sources/QualificationLossCapture.swift \
  PhysicalGo/Sources/PhysicalLaserFrameBroker.swift \
  PhysicalGo/Sources/CameraFrameTimestamp.swift \
  PhysicalGo/Sources/EphemeralAtomicFile.swift \
  PhysicalGo/Sources/PhysicalLatencyTrace.swift \
  PhysicalGo/Tests/QualificationLossCaptureTests.swift \
  -o /tmp/QualificationLossCaptureTests
/tmp/QualificationLossCaptureTests
```

The baseline broker test demonstrates loss of the rejected PNG after subsequent
frames. Candidate tests check exact original identities/calibrations/pixels,
null-lighting loss, initial/hand/lighting/exposure negatives, old epoch/context/
frame negatives, main board-shift provenance, one-shot retention, output bounds,
encoder failure, ENOSPC before writing and after the first image, and 101 advancing
actual safety publications while the diagnostic encoder is held at a deterministic
barrier. No camera, application, controller or live-state writes are involved.
