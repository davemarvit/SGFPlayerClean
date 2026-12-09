# Dark placement evidence after a stone inhibits the laser

R41 reached physical White 8 Q17 placement, but all 1,200 retained native
recognition trace entries said `waiting_for_dark_laser_evidence`. The controller
reported matching full OFF. `PhysicalAI.observeForInhibition` suppresses the
visible target before `consume` asks whether the same original can be used as a
dark observation. `PhysicalGuidanceCoordinator.suppress` cleared the joined
camera evidence on every such notification, so the admission query always lost
its own frame.

The fix preserves joined clear-frame evidence for `stone_seen_at_target` and
`capture_evidence_changed`. These stop illumination without claiming a hand or
camera fault. Other suppression reasons retain the existing invalidation. No
new state, retry, threshold, clock adjustment or manual game acceptance is added.

One focused suite, `PhysicalGuidanceSafetyJoinTests`, reproduced the installed
failure (exit 1, not a crash) and passed with the fix. It covers repeated target
and capture notifications, a rejecting OFF watermark, hand invalidation and the
existing late-frame/hazard/scope cases. The passing test used the existing
`guidance-warm-camera-test` source group with this test file, compiled unoptimized,
to avoid rebuilding the full app for a coordinator-only test. No broad regression
suite was run. App building/signing is a separate installation prerequisite.

Dave proposed an illuminated intersection state. Current occupancy is empty,
black, white or uncertain; illumination already has frame/controller evidence.
A fifth exclusive occupancy state would erase the distinction between an
illuminated stone and illuminated empty wood, or require another saved state.
An orthogonal per-intersection illumination annotation could be useful if later
work needs localized exclusion or clearer UI, but it does not fix this cache
invalidation bug. It remains considered, not implemented, and requires no
migration of the existing four occupancy values.

The shared integration checklist owns installed and physical status. Offline
success is not evidence of physical placement acceptance, hand-triggered
extinction, an ordinary complete cycle, or resolution of the earlier R40 crash.
