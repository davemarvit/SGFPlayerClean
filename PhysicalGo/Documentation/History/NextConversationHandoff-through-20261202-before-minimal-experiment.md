# Physical Go — current handoff, December 2

**Ready for a new conversation. Software is installed as an inactive preview.
Stationary observation, sparse binding activation and the first White physical
test remain pending. No READY or controller client is active.**

## Delegation and ownership

Dave explicitly requests **less expensive models** for bounded implementation,
independent review, offline tests and saved-data replay. Parallelize independent
work when the time/cost benefit exceeds coordination overhead. Use clear
interfaces and separate file ownership; reuse agents when useful. Root owns
architecture, integration and final review and is the **sole hardware/controller
owner**. Camera/serial/app actions and dependent operations stay coordinated and
sequential. This guidance and authorization carry into the new conversation.
Six lower-cost agents performed the current component work and reviews.

## Installed state

- Native app remains **0.301/build302**, PID7147 at last check. Binary SHA256
  `a8c5d7b599f24231857d66b5a16fa22266ec72d962cc22644a9a30c979bbd9fc`.
  No native app rebuild, firmware change or app relaunch occurred during this work.
- Host **b824954578667d1ca245b85f2c38fd9c29230ab4** is committed/pushed on
  `codex/new-location-prelight-20261201` in
  `/Users/Dave/DYNAMIXEL-Go-Pointer-worktrees/new-location-prelight-20261201`.
- Inactive installed code: `/Users/dave/Library/Application Support/Physical Go/LaserDriver/b824954578667d1ca245b85f2c38fd9c29230ab4-app0301-sparse-preview`.
  Manifest SHA256 `12e5ef9f05fb599d21d90c2e7c890f02dec95342b49a9bd6e56a19e3e76a45ab`; 742 pinned files.
  Its deliberately uncommissioned binding refuses before camera/controller access.
- Production host and Play.command still point to `840016b274fc3fb3a9ef110106a742be984f7171-app0301`.
  Do not run that stale setup for this new location. Repin only after step4 below.
- Controller last known `/dev/cu.usbmodem1101`, serial
  `4F32C94A5157375037202020FF121D36`, AimControlv44. Both USB cables and system/laser
  power were connected; Dave last reported laser dark. The second computer cable
  goes to the Arduino/controller. Reconfirm after the chat break.
- Last actual fully-OFF receipt is **1796192214.098555**, historical, not fresh now.
  Last settled pose `[2397,2381]`; earlier optical sample `[2409,2396]` cannot stand
  in for the current released pose. No hardware was opened during offline work.
- Actual webcam **FULL HD WEB CAM**, 1920×1080, USB `0x21420000bda0567` (previously
  `0x1000000bda0567`), last epoch `F5BC90A2-8C40-4B5B-92C4-F01E21132E3B`.
  Use this camera, not the other C920. No desktop screenshot was taken.
- New game `25D977E1-9A0D-4D10-AD48-0F45CC0CC876` remains paused, 0 moves/zero clocks;
  board last confirmed empty. Black has not been invited. Previous game
  `D710D336-2746-4004-9796-F63A8D2FB8F5` ended 286 moves, W+R. Its saved SGF SHA256
  remains `1ddab094804e05d4c2b04fb29e3b0844400b44223bf22d1109f904fe3f7f7d20`.

## Implementation and limits

The distinct `attended_sparse_feedback_v1` policy uses three saved measured
points for bounded positioning followed by fresh optical correction. It retains
the existing final confirmation, click, holding, placement and hand/lease/
thermal/OFF checks. **The active response is still the frozen seed.** Qualified
exposed-board observations and local/global update candidates are recorded for
review; automatic activation of learned responses is **not implemented**.

Dave's correction is adopted: classify stones on an actual **laser-OFF** frame,
then track only the dot while illuminated. Retained outlines require the same
geometry/light cycle and current lease/controller/request authority. Hand,
placement, context or geometry interruption invalidates continuity. Stone/unknown
landings never train either model. Ordinary on-target holding avoids repeated
classification. Empty-surface preference concerns the landing; dark travel may
pass over stones.

## Preserved evidence

- Original setup: `/Users/Dave/Documents/SGF PLayer/work/new-location-20261201/backup-180225`. Pre-port backup
  `/Users/Dave/Documents/SGF PLayer/work/new-location-20261201/before-webcam-port-swap-222302` verified 208 files, zero mismatches.
  Current pre-install backup `/Users/Dave/Documents/SGF PLayer/work/new-location-20261201/sparse-preview-b824954/before-install` verified 211 files.
- [Install receipt](/Users/Dave/Documents/SGF PLayer/work/new-location-20261201/sparse-preview-b824954/install-receipt.json) and
  [independent stage audit](/Users/Dave/Documents/SGF PLayer/work/new-location-20261201/sparse-preview-b824954/stage-review-receipt.json).
- Historical seed source: `/Users/Dave/Documents/SGF PLayer/work/new-location-20261201/calibration-clock-stable-continuation-221149-770ce40a2dd048c6aed93c7029638e75/attempt-001`.
  Result SHA256 `f630accd974b517a097e10949750d27485c718720c9153c910f91abe0ea8e9ba`.
  Preserve all39 samples. Actual K10/A19/T19 indexes5/20/37 give triangle80.593cells²,
  minimum separation12.653cells, condition1.460. Six source artifacts are also in
  the preview's `artifacts/sparse/seed-source`.
- New-port geometry evidence: `/Users/Dave/Documents/SGF PLayer/work/new-location-20261201/webcam-new-port-initial/after-reload` and
  `/Users/Dave/Documents/SGF PLayer/work/new-location-20261201/repair-review/wood-boundary-webcam-new-port-initial`. Grid shift was
  <1px; wood polygon retained. The reference was refreshed because its old
  camera-ID binding was disabled, then read consistently empty. Archived replay
  of frame325 reproduces setup2; it is not current permission.

## Validation

Initial full host run: 1,620 tests,65 skips,26 errors. Twenty-four missing-fixture
errors were resolved with an existing read-only fixture link and a targeted
58-test rerun, all passing. Two mocked-operation optional-field errors were fixed
in b824954; targeted11/9-test suites pass. Sparse runtime7 and session6 tests pass.
The link was removed; no broad suite was repeated after these targeted fixes.
[Full log](/Users/Dave/Documents/SGF PLayer/work/new-location-20261201/repair-tests/sparse-feedback-full-host-suite-20261202.log);
[fixture rerun](/Users/Dave/Documents/SGF PLayer/work/new-location-20261201/repair-tests/fixture-dependent-rerun-20261202.json).

All **8 paired native/host stages** passed against unchanged native
`f78fd4fb5f75400ad9bce33abbf81c1bdaaa8b36` and hostb824954, using validated cached
native test binaries. [Receipt](/Users/Dave/Documents/SGF PLayer/work/new-location-20261201/repair-tests/paired-native-f78-hostb824954/invocation.json).
The actual packaged detector/runner replay returned361empty readings, zero stones/
unknowns; whole call0.377s, native detection21.18ms. [Smoke receipt](/Users/Dave/Documents/SGF PLayer/work/new-location-20261201/sparse-preview-b824954/native-occupancy-runner-smoke.json).
This is saved-image evidence only. Crowded synthetic clear proposals were about
71ms at150stones; a map containing unknown regions reached467ms. Measure live
acquisition honestly; the original optical freshness limits still apply.

## Next actions

1. Read the current handoff, this plan and IntegrationChecklist, then
   `work/new-location-20261201/session-status.json`. Check existing runs before
   opening any device. Reconfirm empty board/final position, physical power state,
   actual board webcam/controller identity, installed app and paused game.
2. Recheck grid, empty readings and wooden boundary with **actual board webcam
   frames**. Give Dave advance notice before any desktop screenshot; never use
   one as board evidence. Refit the grid or refresh the reference only if its
   corresponding check fails, with backup first. A USB-port change alone does
   not warrant geometric recalibration. Future grid reacquisition after moving
   equipment should also reestablish the wooden boundary.
3. Obtain **one fresh stationary initial-spot observation**, using the frozen
   `Firmware/Tools/commission_gameplay_calibration.py --initial-spot-only`
   workflow with reviewed arguments/paths and actual READY. It establishes the
   current released pose/dot; it does not recollect the three seed points or run
   a dense tour. Prepare the concrete wrapper and verify its source pins before
   asking READY. No `initial_spot_verified` report exists yet. Retain actual
   camera/pose evidence and the clean fully-OFF result; do not fabricate either.
4. Create a NEW versioned qualified package from the inactive preview, actual
   stationary report, explicit camera requalification and preserved seed source.
   Use `feedback_sparse_binding.py` and `feedback_sparse_detector_config.py`;
   pin every artifact and the native helper. Independently verify admission and
   package inventory before repinning the production launcher. Keep the preview
   immutable and the native app at 0.301/build302.
5. Use `/Users/Dave/Documents/SGF PLayer/work/PhysicalGo-Play.command` in a **PTY**
   for gameplay. At its actual READY prompt, ask Dave here and WAIT for a fresh
   reply. Historical READY replies do not authorize a new run. Tell him when to
   reconnect power if needed and when to play Black. The old production setup
   must not be used for play at this new location.
6. On the first White reply, measure acquisition time (separate internal feedback
   time from request-to-indication), verify the intended crossing, click and
   holding through a normal refresh, then invite White placement and verify
   acceptance. Stop cleanly and obtain a **fresh controller fully-OFF receipt**:
   laser OFF and motor power released. Save stalls/exact frames for replay.

## System settings

Time Machine was verified running; automatic network time was previously restored
ON. Neither was changed during this offline work. Dave already authorized pausing
backup during calibration/restarting afterward and pausing time sync during
calibration/restoring its prior setting. Prior real NTP jumps caused failures;
do not relax timestamp guards. The bounded one-authentication helper at
`repair-tests/clock_privileged_session.py` is offline-tested but has never been
elevated; review before use. Do not run the abandoned full-continuation or
retained-plane wrappers. Do not repeat unrelated service restarts without need.

[Complete prior handoff history](/Users/Dave/SGFPlayerClean/PhysicalGo/Documentation/History/NextConversationHandoff-through-20261202-before-sparse-handoff.md).
Older installation statuses and READY prompts are historical.
