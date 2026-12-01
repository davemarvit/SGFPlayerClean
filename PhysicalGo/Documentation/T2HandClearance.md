# T2 stone mistaken for a crossing hand

December 1, 2026. Offline candidate based on installed 0.296/build297 source
`b087650`. Not installed or physically accepted by this investigation.

After White M1 move 186, the saved Black T2 observations repeatedly reported
“Tracking the visible hand outline.” Both complete pre-observation checkpoints
reproduce that exact result on the installed source. The sampled camera images
show the newly placed black edge stone against a reference lacking that stone.
The corresponding solid changed components have 54 and 53 samples. In each,
only one core sample is outside the calibrated board, by 0.010594 cell. Closing
the difference mask connects a larger noisy region, extending the apparent
hand depth to 1.89 and 1.49 cells. Pose recognition reports no hand over the board.

The crossing rule already required substantial solid interior evidence, but
accepted any exterior core sample. A sub-sample exterior sliver could therefore
make a stone qualify as a crossing hand. The candidate applies the same evidence
rule to the exterior: one core sample at least one sample-spacing outside, or
nine shallow exterior core samples. This operates on the eroded solid core,
not the gap-closed mask, in initial entry, active tracking and broad reacquisition.
It applies only when a calibrated physical boundary exists. Legacy behavior,
pose-positive/unknown inhibition, foreground thresholds, texture tests and
two-observation clearance confirmation remain unchanged. It does not mask black
stones, trust a clock timeout, change game state, or retrain the camera.

The candidate changes each exact saved T2 decision to “Confirming visual
clearance,” still obstructed. A later qualifying observation is required to
clear. The two original snapshots are 12.604 seconds apart and are **not** treated
as two consecutive confirming frames. Tests using the same pixels at +0.2 seconds
are explicitly synthetic continuation tests, not measured physical recovery.

## Offline validation

Run from the repository root, optionally with `nice -n 15` during attended play:

```sh
python3 PhysicalGo/build.py --hand-outline-test
python3 PhysicalGo/build.py --wood-boundary-test
python3 PhysicalGo/build.py --t2-hand-clearance-test
```

- Existing outline suite: 623 checks, including photographed actual hands,
  missed poses, partial withdrawal and independently labeled clock intervals.
- Existing calibrated-boundary suite: 384 checks across sides/corners, shallow
  hands, texture, lighting, isolated stones and outside objects.
- New T2 suite: 166 checks. Both losslessly retained actual checkpoints;
  duplicate/source/gap/missing-pose controls; synthetic narrow fingers over the
  actual stone and measured perimeter; both new exterior-rule arms at their
  sample/count boundaries on four sides in active and inactive states; and 42
  checks on older actual HandOutline/A18 pixels with today's perimeter assigned
  counterfactually. That perimeter assignment does not establish physical
  calibration equivalence between the old and current setups.

An additional A19 experiment with today's perimeter remains blocked at the
original clear-by frame 1041 on **both baseline and candidate**. It is a retained
counterfactual setup-transfer limitation, not a passing clearance claim. The
original A19 fixture, with its originally retained boundary representation,
passes all 19 existing checks including actual partial withdrawal.

The two gzip fixtures preserve the entire original JSON bytes. Their provenance
manifest records original paths and raw/compressed SHA-256 hashes. Detailed exact
baseline/candidate replay, sampled-pixel plots, the A19 transfer comparison and
independent review are retained in
`/Users/Dave/Documents/SGF PLayer/work/t2-hand-outline-20261201/`.

These results establish the recorded T2 mechanism and scoped offline correction.
They do not establish universal shallow-finger recall, physical edge calibration
accuracy, or actual clock/placement acceptance after installation. PG-03 remains
open for attended hand entry, partial withdrawal, full withdrawal and edge-stone
placement verification. No live app, camera, controller or protected state was
accessed or modified by this repair.
