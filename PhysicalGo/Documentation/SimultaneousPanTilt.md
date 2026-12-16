# Simultaneous pan and tilt during visible corrections

December 12, 2026 · PG-W05 / LAS-02 / LAS-03 / TIME-01 / HOLD-01 · Proposed experiment

[Integration checklist](IntegrationChecklist.md) records the installed release. The [roadmap](ImplementationRoadmap.md) sets priority. This document preserves the experiment and the evidence needed to decide whether to ship it.

## Goal and current behavior

Dave wants less time between seeing an AI move and placing a stone. The camera stays fixed. Pan and tilt move the pointer. Firmware v44 already accepts both goals together during travel with the light off. Separate writes share a settling period, so either motor can lead. During visible correction the host picks one axis and measures the result before choosing the next. Sending two single-axis commands back to back would lose that measurement and would not produce coordinated control.

The proposed experiment changes visible correction only. Shortening time to first light is a separate task. In the N6 trial, startup chose a distant measurement location and both visible corrections used pan. Combining axes would not fix that starting error.

## Evidence to carry forward

- The [endpoint study](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/paired-travel/Result.md>) reviewed 13 starts. Nine had a companion movement of three counts or less. Across nine multi-correction runs the median interval between commands was 3.04 seconds. A saved cycle might recover part of this time.
- [Path and settlement checks](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/paired-travel/BeforeImplementation.md>) screened both possible lead orders and the intervening region. The actual first tilts in the two Q7 examples moved eight of ten requested counts. Preserve the uncertainty tests and single-axis controls.
- [Readiness simulation](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/paired-travel/Readiness.md>) saved one modeled cycle for Q7 frame 189 across three settlement cases. Frame 152 still lacked landing evidence. Ideal registration was a sensitivity check only. Neither example proves a live speedup. The O5 reconciliation described in that historical plan is complete. The current game is recorded in the checklist.

## Experiment design

1. Establish a v44 baseline with reliable centering on the current host. Measure a cold and a retained start separately. Record the AI decision, first camera light, each actual axis displacement, new measured miss, native readiness, drift and acceptance. Count failed indications too. Compare using identical app, host settings, camera, setup and acceptance criteria.
2. Prototype the planner offline. Compare the best current single-axis step against one combined step. Prefer a pair only where both axes materially contribute and the expected improvement survives observed settlement errors. Keep single-axis behavior for marginal or unsupported pairs. Check the full swept region including either lead order, the board boundary, other stones, uncertain areas and target vacancy.
3. A live prototype needs coordinated host and firmware support. Negotiate an explicit capability, retain v44 fallback and the existing per-axis and time limits. Require real feedback from both axes and a fresh optical measurement before another correction or placement readiness. Simulate stalls, early settling, camera changes, hand entry, cancellation and OFF. Prove fallback without claiming motion succeeded.
4. Only after offline tests, compare actual dark travel under attendance before testing visible moves. Verify stop behavior, full OFF, both serial ports released and the unchanged saved game at each boundary. Retain the previous host and v44 for rollback.
5. Judge the result by time from first light to native readiness, total user wait, correction count, final error, drift and interruptions. Keep the change only if repeated matched trials improve waiting time without degrading accuracy or reliability.

Implementation entry points are [host motion](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/host/Firmware/bridge_feedback.py>), [candidate selection](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/host/Firmware/feedback_sparse_motion.py>) and [controller](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/host/Firmware/AimControl/AimControl.ino>). No paired visible protocol or firmware change was made in the N6 repair.
