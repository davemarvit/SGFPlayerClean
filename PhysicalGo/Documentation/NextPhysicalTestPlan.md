# Next Physical Go test

<!-- o15-offline-current:start -->
**Current offline work — November 29: candidate repairs implemented and offline validated; NOT installed.** Use native `/Users/Dave/SGFPlayerClean-worktrees/o15-native-latest-safety-20261129` and host `/Users/Dave/DYNAMIXEL-Go-Pointer-worktrees/o15-host-freshness-20261129`. Canonical runtime sources remain older. The installed pair remains **0.276/build277** and host `127d013ccaa31c26214dda8fbe094dc4a0c9be8e-app0276`.

Two offline agents plus root reproduced and repaired pending camera safety waiting for main completion, near-expired atomically superseded metadata, and status filesystem rename blocking the lease gate. Continued synthetic testing exposed a candidate shutdown-retirement race (fixed) and transient placement witnesses crossing camera context/stream changes (fixed and offline validated). These are bounded source repairs; the exact cause of the first physical read/cache stall remains unproved. See [investigation and architecture explanation](O15SyntheticReliabilityInvestigation.md) and [pending-safety baseline/candidate evidence](PendingSafetyOfflineValidation.md).

**Final offline evidence:** native runtime `0b24576`, reviewed test/export `71f686a`; host `d71d2a1`. Host **1,388 tests run,57skipped, no failures**; native **14/14 selected suites**, **61 worker checks**, **2,476 O15 checks/64 seeded schedules**, **320 host timing scenarios**, **24 real-host worker consumer checks**, and fresh **eight-stage paired acceptance** passed. Baseline-negative controls, intermediate test/fixture failures, corrected reruns and independent review are retained in [validation](</Users/Dave/Documents/SGF PLayer/work/host-freshness-repair-20261129/validation.json>). The pending model export retains its invalid-alignment verdict; its identity/pixel pairing is not positive optical admission. PG06a/PG16, PG44/PG45 installation and physical acceptance remain open.

**Preserved:** app, camera, driver and monitor CLOSED; no READY pending. 13 physical stones last observed, 14 logical moves, **White O15 pending/unplaced**, canonical row5/col4/point99. Paused clocks Black2133.188979874132s / White67.45629591704346s. All 211 protected files match the start-of-offline-work snapshot. Reference/calibration and installed launcher are unchanged. All recordings retained. Last actual full-OFF remains **1795993420.4040282**; synthetic receipts are not hardware receipts. No unattended physical test, placement or new Black move.

**Continuous composed campaign added:** one native game/coordinator/broker and one real host runtime completed **105 events**, seven actual read barriers, both lease/camera expiry and automatic same-O15 recovery, one cue, zero engine requests, synthetic placement and synthetic full OFF. The independent verifier and **27 corrupted-journal controls** passed; four verifier gaps discovered during review were repaired. This batch changed test tooling only and found no additional production defect. Test peer `9ad1d23`; host harness integrated at `ae52c27`. Prior broad-suite results remain evidence for unchanged production source, not a newly repeated full suite. [Campaign, boundaries and lessons](O15ComposedSyntheticCampaign.md) · [Independent result](</Users/Dave/Documents/SGF PLayer/work/o15-composed-campaign-20261129/independent-final.json>). No installation or physical validation; preserved state and the attended gate below are unchanged.

Next attended work requires candidate build/install and installed-pair verification, then actual webcam alignment and fresh chat READY in the pinned launcher's active PTY. Enable both native and host traces explicitly. No calibration tour without contrary alignment evidence; no desktop screenshots without advance notice. Earlier checkpoints below are historical.
<!-- o15-offline-current:end -->

**Current attended checkpoint — November29, installed0.276/build277:** native `14d3a7c46813917ae269a45e41d69cc8396b85f0` in `/Users/Dave/SGFPlayerClean-worktrees/o15-off-lease-20261129`; unchanged production host `127d013ccaa31c26214dda8fbe094dc4a0c9be8e-app0276`. Signed bundle, compiled-source/paired-test provenance, package pins and installation verified. The bounded two-guard follow-up received root source review; no new independent reviewer was invoked. [Installation](</Users/Dave/Documents/SGF PLayer/work/off-lease-repair-20261129/install-receipt.json>) · [Review](</Users/Dave/Documents/SGF PLayer/work/off-lease-repair-20261129/source-review.json>).

**Physical result: useful partial success; holding reliability OPEN.** Fresh chat READY was accepted by the pinned launcher PTY. Actual board-webcam alignment passed all six checks (before1.821/1.372/1.558px; after1.276/1.542/3.164px). Explicit Retry advanced healthy OFF4→5 while game/target/session remained paused/absent. No lease expiry occurred in the paused Retry→Resume interval, so the specific new guard retains offline proof, not direct physical validation. Explicit Resume reached confirmed O15 in **13.154s**, initial error0.111cell; Dave heard the click and saw the dot, slightly off target but acceptable, then saw it vanish.

Two `camera_frame_stale` interruptions occurred at reported capture ages608.0ms and609.2ms. The first also produced `request_lease_expired` in OFF recovery. Both automatically reacquired the same pending O15, with confirmation14.139s and14.311s after the fault status timestamps. A separate scheduled dark-geometry refresh had a3.198s light gap. This was not continuous holding, and no placement was invited or attempted. PG06a/PG16 and broader lifecycle/holding acceptance remain OPEN; no calibration tour is indicated.

**Fresh evidence narrows the next offline investigation:** during the first fault, native frames/safety and request heartbeats kept publishing (maximum observed native publish gap104ms in the bounded fault interval; maximum camera main delivery1.319ms). A bridge status read took545.7ms. Host rejected cached frame251 while newer native frames were published through the interval. Exact host read/cache/admission blocking cause remains unproved; this incident does not establish recurrence of the earlier native main-thread stall. Preserve the first-fault windows and host result files before another O15 test. [Outcome](</Users/Dave/Documents/SGF PLayer/work/off-lease-repair-20261129/attended/1795992871967516000/outcome.json>) · [First-fault trace](</Users/Dave/Documents/SGF PLayer/work/off-lease-repair-20261129/attended/1795992871967516000/first-fault-window.json>).

**Current preserved state:**13 physical stones,14 logical moves, White **O15 pending/unplaced** (canonical row5/col4/point99). Game paused; saved elapsed clocks Black2133.188979874132s/White67.45629591704346s. Black accrued120.865s through the existing elapsed-practice policy while explicitly resumed; no clock reset/manual adjustment. Move history and pending placement unchanged. Original reference/calibration restored from verified backup after camera shutdown's automatic tracked-grid persistence;208/211 protected files unchanged. Expected runtime changes: current game timing/recheck metadata, recognition trace and accepted optical host anchor. All2,176 recording PNGs including assets retained with KEEP; no pruning.

**App/camera, driver and monitor CLOSED; no active READY.** Fresh actual fullOFF **1795993420.4040282**, raw `AimControl v44 OFF`, shutdown barrier attempted/gate accepted, child and launcher exit0, receiver stopped, no runtime/close error. [Actual shutdown](</Users/Dave/Documents/SGF PLayer/work/off-lease-repair-20261129/attended/1795992871967516000/launcher-result.json>) · [Preservation](</Users/Dave/Documents/SGF PLayer/work/off-lease-repair-20261129/attended/1795992871967516000/preservation-check.json>). Do not clear the board or start another Black move. Next work is offline host freshness/cache/IPC timing diagnosis from this run, followed by an appropriately justified attended test.

**Earlier checkpoints below are historical; this installed/physical checkpoint takes precedence.**

**Current software gate — November29:** paused-Retry `request_lease_expired` recovery is fixed and offline validated in `/Users/Dave/SGFPlayerClean-worktrees/o15-off-lease-20261129`, branch `codex/o15-off-lease-20261129`; **not installed**. Installed0.275/build276 still has the defect. Complete candidate review/build/install verification before the next physical attempt. App/camera and driver are CLOSED; no active READY. See [current validation](</Users/Dave/Documents/SGF PLayer/work/off-lease-repair-20261129/validation.json>) and [issue register](IntegrationChecklist.md).

Preserve13 stones/14 logical moves, pending unplaced WhiteO15, clocks Black2012.323537207907s/White67.45629591704346s and the restored original calibration/reference.211 protected files match the original verified rollback manifest. Last actual fullOFF1795986597.4226499; no physical test occurred during this repair.

At the next attended test, include the **paused interval after Retry, before Resume**: verify fresh OFF recovery after any transient rejection, no target/standby/point or clock advance until explicit Resume, and fresh camera evidence before O15 aiming. Time acquisition, verify settled dot/click, monitor holding/recovery, invite White only after confirmed indication, and finish with a new actual full-OFF receipt. Do not start another Black move in this O15 test. Use `/Users/Dave/Documents/SGF PLayer/work/PhysicalGo-Play.command` in a fresh PTY; ask READY here and wait within the active turn. No desktop screenshot without notice. All six preceding webcam alignment checks passed; repeat current camera-only alignment checks, not a calibration tour without contrary evidence.

**Historical plans below do not override this gate or preserved state.**

**November29 latest follow-up:**0.275 attempt reached only OFF requests, then request_lease_expired; O15 remains unplaced and game/clocks unchanged. Resolve retained OFF/retry/Resume behavior and heartbeat gap using the saved first-fault evidence before the next attended attempt. App/camera open paused, driver stopped, fresh actual fullOFF1795986597.4226499. Codex PTY input worked after opening a fresh PTY under current permissions; keep the READY wait within the active turn. No calibration tour is indicated by the six passed checks.

## November 29 coordinator acceptance — supersedes historical setup below

**Software gate:** 0.275/build276 is installed, signed, independently reviewed and
offline-accepted. The app remains closed and no physical acceptance is implied.
Use the pinned `work/PhysicalGo-Play.command` after checking the current install
receipt and camera alignment. Root owns hardware. All recordings are retained;
last actual full OFF 1795977521.0886612. No active READY.

**Preserve the board:**13 physical stones, 14 logical moves, White **O15** pending
and unplaced (rotated display; canonical row5/col4/point99). Do not clear the board,
start another Black move, or use the historical empty-board instructions below.
Saved clocks: Black 2012.323537207907s, White67.45629591704346s. Confirm current
physical placement with the user if anything changed during the software work.

1. Verify installed source/signature and pinned launcher manifest; confirm only
   one app/controller owner. Open the app, choose the physically identified board
   webcam, and verify actual camera alignment with camera-only evidence. Never
   substitute desktop/display capture; advance notice is required for any desktop
   screenshot. No calibration tour solely because controller software changed.
2. Obtain fresh READY with O15 empty and the board/stand untouched and hands clear.
   Resume the preserved pending move through the reviewed launcher. Time from
   request to first confirmed O15 indication. Verify the click occurs on confirmed
   indication and the dot holds through several geometry renewals. Record genuine
   interruptions and recovery rather than promising uninterrupted illumination.
3. Only after optical confirmation and user-visible steady indication, invite
   White at O15. Verify hand entry/withdrawal, accepted placement and next turn.
   Continue enough play to check a second target and warm motor reuse. Include an
   edge placement if current-pair coverage still lacks it.
4. Pause/resume once, then stop and verify the actual final full-OFF receipt,
   including motor power release. Missing receipt is not a successful shutdown.
   Stop recording/warnings after a fault and preserve the first-fault evidence.

This is one integrated attended acceptance session following offline regressions.
Longer representative use remains necessary for intermittent USB/camera/scheduling
behavior. No successful replay or simulated receipt is a physical acceptance claim.

## Historical November 24 plan (do not use its setup state)

Use [the issue register](IntegrationChecklist.md) for status and evidence. App0.262 is installed, firmware unchanged, controller fully OFF and no launcher waiting. All27 issue owners delivered their initial batches; optional work remains separate.

1. Once the Mac is unlocked, finish0.262 UI smoke and reconnect the app bridge while the game remains paused. Existing broker files are stale after restart. Preserve games, clocks and reference.
2. Resolve PG06b/PG33's demonstrated response-envelope mismatch through the documented retained-data comparison. The three-point model plus feedback remains the minimal-startup concept; seven observed targets neither require a seven-target-only game nor establish361 physically verified landings. Do not repeat the full calibration tour by default.
3. Review the final supported attempt-domain criteria, paired source and firmware patch. Preserve rollback and exact hashes; firmware is not yet uploaded. Corrected reference/model copies have provenance but no production binding.
4. Only after those blockers are resolved, prepare the launcher, run fresh camera checks, ask READY and wait. Root alone opens the controller. Conduct a short attended game covering placement/clock/AI/dot, hand recovery, holding and the first-move click; retain first faults and verify fullOFF on completion.

No current document or old READY authorizes new actuation. Broader capture, illegal-move, ambiguous-placement and thermal acceptance remain open in the register. No physical test is active.
