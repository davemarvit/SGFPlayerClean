# O15 downstream synthetic observations

`position.json` records the14 logical moves, pending White point99 (display O15),
and saved clock values from the preserved0.276 game. The source path andSHA256
identify the read-only extraction. Tests create new temporary games from these
values; they never read or write the live source at runtime.

`O15SyntheticObservationTests.swift` generates `BoardObservation` inputs to the
actual `PhysicalAI` controller, with a virtual clock and temporary bridge files.
It does not simulate optical appearance, a camera, laser geometry, actuator
motion, or the confidence calibration of the vision classifier. Generated
confidence means an input boundary value, not a measured probability.

The direct cases cover target confidence around0.8, wrong color/empty target,
unknown or present hand, lighting inhibition, covered ambiguous neighbor,
duplicate/reversed/future/stale captures, frame gaps, pause/resume, repeated
camera-context changes, and same-context authority-epoch changes. Context cases
run with and without a saved verified board.

The64 seeded schedules combine those boundaries and compare each step with an
independent contract oracle: three distinct fresh observations in one authority
scope spanning at least0.45s. Invalid evidence clears the streak; duplicate valid
captures add no witness; capture gaps over0.6s start a fresh streak. Schedules use
a fixed64-bit generator and print seed, step and action on disagreement. Each
schedule is bounded to40 generated steps plus three clean recovery frames.

```sh
PHYSICAL_GO_SHARED_REGRESSIONS=1 python3 PhysicalGo/build.py --o15-synthetic-observation-test
```

An in-memory synthetic broker frame precedes each epoch revocation. Otherwise
an unused authority may legitimately coalesce revocation away, which would make
the fixture's intended epoch transition invalid. No image or hardware is used.

These tests can demonstrate controller acceptance/rejection and preservation of
pending placement, logical history and clock turn/anchor. They cannot establish
physical O15 placement, visible-dot stability, click acceptance or actual hand
recognition. Those remain attended physical checks.

## Recorded validation

Final candidate: **PASS2476 checks, zero failures**, including64 deterministic
schedules. Final optimized runtime identity prefix is `16d819cf7bc8`.
`--worker-safety-test` also passes61 checks against this final runtime.
Logs are `o15-synthetic-observations-candidate.log` and
`pending-safety-final-runtime.log` under
`/Users/Dave/Documents/SGF PLayer/work/off-lease-repair-20261129/`.

The exact same observation test against separate baseline worktree at `3f92de2`
fails both saved/unsaved context transitions and same-context epoch transitions.
Its2476 assertions report879 downstream failures after premature acceptance;
these are not879 distinct defects. Baseline log:
`o15-synthetic-observations-baseline.log`. The initial80-check exploratory
suite had one failure: two witnesses from contextA plus one from contextB
prematurely confirmed O15. The expanded suite demonstrates repeated A→B→C
changes and epoch-only changes before any board is newly verified.

The repair gives transient placement witnesses their own camera-context and
stream-epoch identity. It does not use the saved verified-board context as a
substitute: that context may be absent before confirmation. A scope change
interrupts the old witness streak without changing game history or clock turn.
Delayed worker-result provenance is still fenced by the existing model's
revision/ticket checks; `BoardObservation` itself has no epoch field.

Two preliminary expanded logs named `*-invalid-epoch-control.log` retain the
fixture correction history. Those snapshots attempted to revoke unused camera
authority, which can legitimately coalesce away. Final tests explicitly issue
an in-memory synthetic frame before revocation and assert that the epoch changes.
The production fix did not change for this test correction.
