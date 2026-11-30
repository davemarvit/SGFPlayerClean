# Camera qualification loop: evidence limits and added diagnostics

November 30 offline follow-up to the attended 0.278 session. No physical
acceptance or alignment repair is claimed here. The separate camera-only Resume
and placement deadlocks are covered by CameraOnlyContinuationInvestigation.md.
The preserved board has 18 physical stones, 18 logical moves, White D6 placed but
acceptance pending. All devices stayed closed during this investigation.

## What the saved evidence establishes

The D6 onset includes a fresh, hand-clear, alignment-invalid broker frame 1154 at
1796023797.887786, age 132.983 ms, after a previously valid frame 1152. The host then
published camera-evidence-unavailable OFF. Native epoch churn followed: 88 new
epochs during 3799.486–3874.426, without a cameraContext change or actual camera
stream restart. Available main deliveries and apply callbacks remained fast.
The earlier preflight loop independently retained 114 epochs in 23.91 seconds.
These are not evidence that hardware reconnect or a main-thread stall caused the
loops. They also do not identify which native setter revoked each epoch.

The detailed native traces retain only the pre-onset interval and late loop tail;
intermediate frames are missing. Full recording stopped for storage budget before
D6. Driver event directories for sequences 31, 37 and 131 contain result.json only,
with broker identities, transforms and timings but no retained PNG/NPY pixels.
The last dark optical frame for 37 is 1138 at 1796023796.155864; its pixel data is not
present in those directories. The retained optical failure pictures belong to
sequence 12, an earlier move. Substituting them for D6 onset would be incorrect.

## Negative controls that constrain a repair

An actual ExperimentModel/broker replay of the saved final 17-stone image and
tracked reference with the pending 18-move snapshot ran 80 frames in one epoch,
with no alignment recovery state. This replay has isolated model settings and
fresh synthetic scheduling, not the complete historical tracker/hand state. It
shows that the final image and logical expected board alone do not reproduce the
loop; it does not rule out dynamic state or the missing onset images.

Physical versus logical expected-board comparisons also both pass the production
alignment pipeline on the available saved images. On the final frame there are
16 matching landmarks among 17 physical stones, or among 18 logical stones when the
unplaced pending move is included. Numeric sensor perturbations removed contrast
from one stone's four core measurement patches, leaving the source images
unchanged. Sixteen of 17 individual-stone masks reduced matching evidence to 15:
physical 15/17 exceeds the existing 0.85 landmark threshold while logical 15/18 does
not. Nevertheless the production tracker admitted both through its alternate
profile/support path. The unchanged baseline plus 17 masks yield 36 passing alignment
decisions. Eight global contrast values across unchanged/two masked cases yield
48 more passing decisions. No threshold or expected-board behavior was changed.

A global recoveryExpected substitution would also alter EstablishedStoneTracker
because its AI expectations use that value. Any future alignment-only repair must
separate those semantics and prove the downstream decision, rather than changing
placement tracking based only on a landmark fraction.

## Diagnostic follow-up

When optional latency tracing is enabled, a real coordinator epoch change now
records old/new epochs, sequence, triggering event category and the caller of
invalidateCamera (such as alignmentNeedsRecovery or revision). Calls with no
revocable authority emit no fictitious reset event. Existing camera completion
traces additionally retain aligned, hand, exposure, lighting, possible-board-shift,
alignment outcome and rejection fields immediately before main application.
Absent hand/lighting evidence is explicitly unknown.

These additions are text-only and use the existing bounded asynchronous trace
writer. No images, readings, checkpoints, synchronous file work or actuator/game
permission are added. Caller/report text is capped at 96 Unicode scalars (at most
384 UTF-8 bytes) rather than grapheme clusters; a combining-character regression
covers that difference. Existing trace loss/backpressure behavior remains visible
through its counters. Optional diagnostics do not promise lossless delivery.

Five added pure coordinator checks verify the exact cause and epoch boundary,
unchanged disabled authority, absent reset when no broker authority exists,
disabled tracing and bounded pathological Unicode. The final combined storage/manual-dark/diagnostics runtime passes eight suites:
coordinator publication 47, point conversation 2, worker safety 61, camera-only
continuation 33, independent camera safety 18, latency trace 43, continuity 293,
and standby 423. Independent review reran the exact coordinator runner, PASS 47,
without rebuilding; no source issue remains open.

A second actual-model run with private tracing enabled passes all 33 continuation
checks and emits 180 events, including five real epoch transitions and 22 camera
completion verdicts. Caller provenance identifies Resume cancellation and explicit
invalidation; hand verdicts include true, false and unknown. All seven completion
fields are present and bounded, with zero recorded drops or writer failures. An
exploratory verifier initially expected running/cameraState transitions, but those
setters run before broker authority exists and correctly emit no reset. The saved
verifier instead checks the actual later callsites and records that correction.
These checks establish diagnostic and regression behavior; the physical epoch-loop
trigger remains unresolved.

Evidence, replay sources, numeric outputs, logs and build receipts are retained at
`/Users/Dave/Documents/SGF PLayer/work/native-qualification-loop-20261129`.
