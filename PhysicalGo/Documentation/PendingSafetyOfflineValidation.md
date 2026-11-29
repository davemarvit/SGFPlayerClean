# Pending camera safety while main completion waits

Offline repair following the attended 0.276/build277 O15 run on November29,
2026. Physical acceptance remains pending. No camera, controller, installed app,
game, clocks, calibration or reference files were changed by this validation.

## Recorded evidence and bounds

Run: `/Users/Dave/Documents/SGF PLayer/work/off-lease-repair-20261129/attended/1795992871967516000`.
Host evidence extraction/replay is commit
`484eea037eca16412ae19257281616cd2a700f75`,
`Firmware/Experiments/O15TimingReplay/` in the host repository. Its JSON records
source paths/hashes and distinguishes measured values from derived guard times.

- Frame251/feedback9 expired at capture age608.017ms although native252–255
  published before the inferred guard. Native publication continued; this case
  is not evidence of a stalled native worker. The recorded545.701ms duration
  belongs to **native bridge status read**, not a direct host camera read.
- Frame906/feedback12 expired at capture age609.208ms. Its worker safety
  published at1795993390.018133; frame908 next published at3390.465465,
  a447.332ms gap. Frame906's main completion waited374.050ms.
  Frame907 had already reached the model's latest slot at3389.973801,
  while906 was busy. The baseline only drains that slot after main completion,
  by which time907 exceeded the existing200ms input admission bound.
  The exact cause of the main-thread pause is not established by this trace.

## Bounded change

An already-delivered pending frame can now run a coalesced safety-only job on the
same serial detection queue. It uses immutable geometry/reference/lighting input,
the original capture time, and a new authority ticket for that exact frame. It
publishes its own safety and PNG; it cannot apply game, clock, tracking, lighting
baseline or UI state. It stops before stone tracking, aspect and rendering work.

Hand history continues from completed pixel work in the same model revision and
broker epoch, in strictly increasing capture order. Invalidated tickets cannot
seed that history. New epochs start from their own snapshot. Broker admission
rechecks epoch and frame order atomically, so an older completion cannot replace
newer safety/pixels. Full recognition and main completion ownership are unchanged.

This does not manufacture camera input. If no pending frame has reached the
model, a main stall before capture delivery still needs investigation; the
unchanged600ms host capture limit must continue to expire. The model's existing
lighting recovery UI latch is not itself a broker-epoch transition: this change
preserves existing same-frame worker exposure/lighting checks and does not claim
to redesign that latch.

## Offline verification

Command in the tested native worktree:

```sh
PHYSICAL_GO_SHARED_REGRESSIONS=1 python3 PhysicalGo/build.py --worker-safety-test
```

Final candidate: **PASS61** checks. Optimized immutable runtime identity prefix
`abfa1c068dc7`; final log `pending-safety-candidate-v3.log` under the run's parent
offline work folder. Coverage includes actual-model pending publication while
main completion is held, original timestamps, same-frame optical pairing,
handoff of hand-history initialization, stale/future/reversed inputs, new-epoch
reset, revocation during pixel work, required-perimeter unknown, unusable dark
pixels, finishing revoked writes, and delayed revoked main completion. The
existing no-new-capture control still exceeds600ms without renewing a timestamp.

Negative control: separate worktree `o15-pending-safety-baseline-20261129` at
`3f92de2` (installed0.276 runtime) received the same test with only the block
between `BEGIN_PENDING_PIPELINE_API_TESTS` and `END_PENDING_PIPELINE_API_TESTS`
removed, because those new APIs do not exist there. It **fails check34**:
`Pending latest frame safety waited for old main completion`.
Log: `pending-safety-baseline.log`. This establishes the intended baseline
failure using the actual model and existing API, without a mocked scheduler.

Earlier candidate logs v1/v2 trapped at an incorrect test assertion that a flat
synthetic board must always remain unknown-hand. Prior legitimate frames had
initialized its clear baseline. The assertion was removed; dedicated invalid
perimeter/initialization/history cases retain the actual safety requirements.
The immutable v2 snapshot still contained the old assertion and reported
`FAIL57: Synthetic unknown-hand pixels invented clearance`. The final rerun
used the corrected test and the same production runtime as v2.

## Final integrated follow-up

The final production runtime also includes the independently scoped placement
witness fix (`0b24576`). Its optimized runtime prefix `16d819cf7bc8` passed the
same61 worker checks. Export commit `4c8cebd` adds the actual pending model safety
and matching PNG; consumer `71f686a` passes24 checks against host `d71d2a1`.
That pending model tuple has `alignmentValid:false` and remains rejected as clear
evidence. Existing fresh-clear export supplies the positive metadata control.
See [combined validation](O15SyntheticReliabilityInvestigation.md).
