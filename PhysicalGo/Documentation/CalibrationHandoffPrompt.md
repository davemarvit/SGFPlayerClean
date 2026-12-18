# Paste-ready Physical Go calibration handoff

Resume Physical Go calibration-to-play integration in PG-W07 and PG-W05. The next objective is a qualified current-setup response and fallback, a compatible ray/plane map available at the first guided aim, and a timed ordinary game cycle that demonstrates learning between moves. Use the existing PG-W07 queue to choose the next executable step.

Read these files first.

- [Design principles](DesignPrinciples.md).
- `/Users/Dave/SGFPlayerClean/PhysicalGo/Documentation/ImplementationRoadmap.md`, especially PG-W07.
- `/Users/Dave/SGFPlayerClean/PhysicalGo/Documentation/IntegrationChecklist.md` and `/Users/Dave/SGFPlayerClean/PhysicalGo/Documentation/NextPhysicalTestPlan.md` for current installation, closed hardware evidence and the attended gate.
- `/Users/Dave/SGFPlayerClean/PhysicalGo/Documentation/AdaptiveBoardMapSpecification.md`, `/Users/Dave/SGFPlayerClean/PhysicalGo/Documentation/DesignAndDecisionHistory.md` and `/Users/Dave/SGFPlayerClean/PhysicalGo/Documentation/AgentGuide/Architecture.md` for the contracts and prior decisions.
- Before accessing camera captures, follow `/Users/Dave/SGFPlayerClean/PhysicalGo/Documentation/CaptureStorage.md` and resolve the current root with `python3 -B /Users/Dave/SGFPlayerClean/PhysicalGo/scripts/capture_storage.py --root`. Use camera-only evidence for board work. Dave requires advance notice for a desktop screenshot. Active calibration files, recordings, setup/game files, and the installed release stay outside the separate T9 archive work.

## December 10 calibration evidence

- The pair at the December 10 calibration checkpoint was signed native Physical Go 0.322 build 323, native commit `5efe3b45386125b7f71cd71676db5c5102c0c878`, host `da06a14f1953108ca8d63e27b91f5e34f9197419`, and controller v44. That host's response binding was for historical setup `1abc969f25bc0666`. The measured ray/plane candidate is for setup `27da7e5c6f07662c`. Treat their startup admission and transfer as open. That release used the affine path. Use the integration checklist and roadmap for the current release and PG-W07 status.
- The earlier game was archived and the fresh empty-board setup was selected. The latest calibration run closed with healthy full OFF, both serial endpoints released and protected setup/game files preserved. The guided game had yet to begin at that checkpoint. Treat that receipt as historical closure evidence and verify current conditions before any physical action.
- The three separately timed clean sparse stages totaled 110.650 seconds across camera check, stationary admission and sparse collection. The 82.073-second sparse wrapper collected nine fitting points and three separately held-out, in-support landings. Median held-out error was 0.028 cells. Offline fit and scoring replay took 19 ms. That calibration run omitted in-app startup and gameplay timing.
- The frozen fit scored a median of 0.108 cells and a maximum of 0.378 across all nine planned regional endpoints. These are representative physical checks. Runtime inverse proposals remain bounded by their admitted measured-pose support. After reconnect, the laser-off hold observed pan 2565–2566 and tilt 2142. The fresh dot at the exact prior pose 2566/2142 differed by 0.00752 cells. Reuse the retained evidence while its setup and provenance remain applicable.

Use evidence from this base directory:

`/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/calibration-after-grid-recovery-20261210/sparse-ray-plane-20261210`

- `attended-20261210/skip-ambiguous/recenter/Result.json` has the clean sparse timing, held-out scores and closure.
- `attended-20261210/skip-ambiguous/recenter/boardwide/east-and-north/reconnected/pan-stability/after-reset/PanRecoveryAndCoverage.json` has the regional scores, exact-pose check and latest verified closure.
- `attended-20261210/skip-ambiguous/recenter/boardwide/startup-admission.json` records the installed binding mismatch and affine runtime entry points.
- `attended-20261210/skip-ambiguous/recenter/boardwide/remaining/checkpoint.json` pins the immutable private source with 95 focused tests. The editable isolated host worktree is `/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/host-sparse-ray-plane-20261210`. Preserve its existing changes and use a separate worktree or clearly assigned files for new edits.
- `trial-replay.json` and `benchmark/Findings.md` retain the prospective offline comparisons. Use a frozen dense reference in live comparison only if its evidence matches the current setup and predates the scored aims. Keep a separate held-out set.

## Delegate the offline work

Use inexpensive models, such as GPT-6.2 Sol with low reasoning effort where available. Start with distinct, read-only scopes and ask each agent for exact file entry points, an acceptance test and elapsed time. Assign bounded implementation or focused tests in separate files/worktrees once the interfaces agree. The primary agent reviews and integrates the work.

1. **Current-setup response and fallback.** Delegate the binding contract and focused tests. Start in `bridge_setup.py`, `bridge_gameplay.py`, `bridge_feedback.py` (`validate_binding`), `feedback_fresh_calibration.py` and `feedback_sparse_binding.py`. Identify the smallest existing supported route to admit the current measured response. Check exact setup/identity/provenance, refusal of historical or altered evidence and independently qualified fallback or refusal outside measured support. Keep the previous T1 planner boundary case as a regression.
2. **Ray/plane startup transfer.** Delegate the transfer-path review and focused tests in `adaptive_startup.py` (`StartupResult`), `bridge_feedback.py` (`point_feedback`), `adaptive_ray_plane.py` and `feedback_held_departure.py`. Require compatible game/setup identity, fresh dark geometry and a measured anchor at the actual encoders. Reject stale, ambiguous or mismatched anchors. Preserve all independent travel, settlement, prelight and final optical checks.
3. **Learning and timing.** Delegate replay, scoring and a deterministic mock-fitter test in `adaptive_map_service.py`, `adaptive_map_worker.py` and `bridge_runtime.py`. Freeze one map version per aim and score first/correction/final measurements at their actual encoder poses before learning from them. Test late/canceled fits, setup and generation changes, bounded queue/memory, and later use of a validated revision. Compare foreground and OFF timing with fitting enabled and disabled.

## Integration and physical qualification

Reuse existing normal startup, foreground authority and idle publication paths. Keep the app, game and controller in their existing state during offline work. Subagents can run offline tests and replays. The primary agent owns release integration, hardware, optical clearance and verified shutdown. Check current authorization, installed sources and camera/board conditions before the attended test. Use the established audible cue before illumination or travel and verify full OFF and serial closure at the end.

Once the current response/fallback, ray/plane transfer and publication are qualified offline and through the reviewed release path, use ABM-T12/T13 for the first assisted game. Record startup admission, optical acquisition, movement and settling, first-landing prediction, correction, camera-accepted placement, legal reply and later use of a new map revision. Report end-to-end elapsed time and step times separately. Keep proposed, implemented, offline-tested, installed and physically validated states distinct in the roadmap, checklist and decision history.

The deferred **manual recentering UI** and **guarded software fault reset** are PG-W15 / REC-01 entries in the [later-work list](ImplementationRoadmap.md#later-work-in-provisional-order). Preserve the distinction between the user moving a released pointer after verified OFF and a motion fault during operation.
