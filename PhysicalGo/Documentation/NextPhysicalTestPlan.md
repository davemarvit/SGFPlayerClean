# Next Physical Go test

<!-- o15-installed-0278:start -->
**Installed checkpoint — November29:0.278/build279; physical acceptance pending.** Native `6a2361fb2b187da2780964f448429124596c0614` from tested `o15-native-latest-safety-20261129` and host `e21537482ab7b12e98e78ea56602a743d5efb0cc` from `o15-stop-recovery-20261129` are installed and pinned in `work/PhysicalGo-Play.command`. Canonical runtime remains older. Firmware remainsv44; blink candidate uninstalled. No thresholds/tolerances changed.

Installed repairs: achieved healthy fullOFF survives idle lease expiry without a needless interruption; initial residual-fit uncertainty gets up to3 fresh complete checks within6seconds before motor admission, retaining rejected evidence; recording-start checkpoint conversion runs on the serial writer with complete data/order preserved. Existing reviewed production validation remains1,409host tests/57skips,285recording checks,718native contract checks and17independent actual-checkpoint checks. Fresh8-stage paired acceptance passed against the exact release host; original native build paths verified and every contract/runtime source hash matched the release tree. Version-only build change did not rerun unchanged native suites. Signed release source/binary/signing-identity and installed app/host pairing verified.

Before replacement, 20,879files/23,101,470,308logical bytes were copied and SHA256-verified in an APFS-clone local rollback, including installed0.277, full Application Support, launcher, preferences and current evidence. Do not restore snapshot runtime authority files as live requests/status. Installation left all211protected files unchanged;13stones/14moves, WhiteO15pending/unplaced, paused clocks2136.2986854158808/67.45629591704346. Game/reference/calibration preserved; no newBlack move. No device access during install; last actual fullOFF1796019515.0447516. App/camera/driver closed at install; no READY. A later attended checkpoint supersedes this operational state.

Next: camera-only live alignment and fresh PTY launcher READY, then acquisition/dot/click and sustained holding/recovery. Preserve White unplaced until invited, stop before anotherBlack move, finish with a fresh actual fullOFF. No calibration tour without contrary alignment evidence. PG06a/PG16/PG37 and broader physical reliability remainOPEN; offline passage is not physical acceptance. The600ms deadline/pause-policy suitability remains an explicit evaluation item.

[Install receipt](</Users/Dave/Documents/SGF PLayer/work/o15-install-0278-20261129/install-receipt.json>) · [Release checks](</Users/Dave/Documents/SGF PLayer/work/o15-install-0278-20261129/checks.json>) · [Stop-policy rationale](O15StopPolicyReview.md). Earlier checkpoints below are historical where they conflict.
<!-- o15-installed-0278:end -->


<!-- o15-stop-recovery-current:start -->
**Latest offline checkpoint — November29; NOT installed or physically validated.** Native `3666f73` in the tested `/Users/Dave/SGFPlayerClean-worktrees/o15-native-latest-safety-20261129` and host `b79cd0a` (runtime `6b22094`) in `/Users/Dave/DYNAMIXEL-Go-Pointer-worktrees/o15-stop-recovery-20261129` repair the latest unnecessary OFF-state interruption, add bounded fresh-image initial geometry rechecks, and move large recording-start checkpoint conversion off MainActor. Canonical runtime sources remain older. Installed0.277/build278/v44 and pinned launcher are unchanged; no build/install is claimed here.

**Evidence:** host full1,409tests/57skips PASS; five native recording suites285checks and three native contracts718checks PASS; independent actual-checkpoint replay17checks PASS; fresh paired acceptance8/8PASS. All183 compiled native runtime sources match the integrated tested tree. Old recording-start conversion blocked MainActor760–812ms; independent candidate replay782.2→3.64ms, max main timer gap23.4ms. This strongly explains the latest907.555ms gap but does not prove every historical stall. Host investigation found no comparable latest read delay; earlier cached-frame refresh hiatus remains unresolved. Geometry replay21/23single frames pass unchanged gates; adjacent-frame recovery passes, exact physical consumed image remains likely rather than proven. No deadline or tolerance relaxed.

**Stop policy:** achieved healthy fullOFF needs no expiring output authority. Transient rejected geometry can be rechecked before motor admission instead of immediately pausing the game. Active loss of current control/evidence still revokes output; fresh recovery is distinct from manual whole-game intervention. Dave's concern about excessive stops is explicitly retained:600ms is an engineering deadline, not a proven hazard boundary; enforcement tests do not validate threshold choice. Broader policy evaluation remains open. PG06a/PG16/PG37 physical reliability and PG21 broader evidence coverage remain OPEN; narrow repairs above have offline proof only.

**Preserved:** app/camera/driver CLOSED, no READY;211 protected files unchanged during repair.13physical stones/14logical moves, WhiteO15pending/unplaced; paused clocks Black2136.2986854158808/White67.45629591704346. Game, reference/calibration and recording evidence retained; no new Black move. Last actual fullOFF remains1796019515.0447516; no device access during offline work. Blink candidate remains separate/uninstalled/unqualified.

**Next:** package and verify the reviewed native/host pair before testing these repairs. Then actual webcam alignment, pinned launcher in fresh PTY, fresh attended READY, acquisition/dot/click and holding/recovery evidence; no calibration tour without contrary alignment evidence. Leave White unplaced until invited, stop before another Black move, and verify a fresh actual controller fullOFF. Earlier preparation text below is historical where it conflicts.

[Stop-policy diagnosis and rationale](O15StopPolicyReview.md) · [Recording-start architecture lesson](DiagnosticStartupStall.md) · [Combined offline validation](</Users/Dave/Documents/SGF PLayer/work/o15-stop-recovery-20261129/validation.json>)
<!-- o15-stop-recovery-current:end -->


<!-- o15-attended-0277:start -->
**Latest physical result — November29, installed0.277/build278: attempt failed before illumination; app/camera/driver CLOSED, no active READY.** Fresh chat READY was accepted by the pinned launcher in a PTY. Actual board-webcam alignment passed all six checks (before2.958/2.493/2.011px; after2.119/1.938/2.040px). The camera showed13stones and O15empty.

A `request_lease_expired` interruption occurred while still paused/OFF (seq4). Explicit Resume produced the preserved O15 point request(seq8), then failed its initial dark-geometry check: **“Dark geometry grid tracks disagree with fitted transform.”** The app automatically paused; no illumination command, adequate indication, click/holding check or placement was reached. No further retry or calibration was performed. PG06a/PG16/PG37 and geometry/holding acceptance remain OPEN. Six passing startup checks do not explain the later rejection or establish board motion. Settings/recording timing overlap does not establish lease-fault causation.

Fresh actual fullOFF **1796019515.0447516**, raw `AimControl v44 OFF`, gate accepted, receiver stopped, child/launcher exit0, no runtime/close error.13physical stones/14logical moves and White **O15pending/unplaced** preserved, no new Black move. Paused clocks Black2136.2986854158808s/White67.45629591704346s:3.109705542s existing elapsed-practice accrual during explicit Resume; no reset/manual adjustment. Original reference/calibration restored from the verified pre-camera snapshot after preserving the automatic tracked-grid update;209/211protected files now identical, only current-game timing/recheck metadata and recognition trace changed. All534recording PNGs retained with KEEP; image collection stopped.

Native+host first-fault traces, camera recording, read-only monitor and driver results are saved in [attended outcome](</Users/Dave/Documents/SGF PLayer/work/o15-prearrival-0277-20261129/attended/1796019350106250000/outcome.json>). Initial geometry failure reported `optical_failure_evidence.retained:false`; the continuous recording is retained but an exact rejected batch must be matched before claiming replay (PG21). Next work is offline diagnosis of both failures from this evidence. Blink firmware remains uninstalled/unqualified; no firmware or exposure setting changed. Earlier preparation and implementation checkpoints below are historical where they conflict with this result.
<!-- o15-attended-0277:end -->


<!-- o15-offline-current:start -->
**Next attended run staged — November29:** read-only preparation verified installed0.277/build278, pinned launcher, expected OpenRB identity/free port, connected board webcam, and all211 preserved files with unchanged clocks/O15 pending. App/camera/driver remain CLOSED; no READY received or live alignment yet. Highest-value next run is acquisition plus up to90seconds of holding/recovery on the installed reliability fixes, covering a scheduled dark refresh. Blink remains disabled. Startup with both native trace flags, host trace environment, and read-only first-fault monitor is staged in [prearrival plan](</Users/Dave/Documents/SGF PLayer/work/o15-prearrival-0277-20261129/attended-plan.json>). After fresh chat READY, run `python3 '/Users/Dave/Documents/SGF PLayer/work/o15-prearrival-0277-20261129/prepare_attended.py' --start-after-ready`, inspect actual camera-only evidence/preserved paused state, then use the pinned launcher in a fresh PTY with the trace directory from `active-attended.json`. No builds or installation remain for this test. Fresh live preflight is mandatory; the current chat READY can authorize launcher input while Dave remains watching. Leave White unplaced until explicitly invited; stop before another Black move and verify a fresh actual full-OFF receipt. Preparation is not physical validation.

**Installed checkpoint — November29: 0.277/build278, app and driver CLOSED; physical acceptance pending.** Installed native `98cf86af28ccbc6190b04dde26ce442b0924b579` from `/Users/Dave/SGFPlayerClean-worktrees/o15-native-latest-safety-20261129`; host `ae52c278dc89c037476a0a6e70aa06045b8446bc` from `/Users/Dave/DYNAMIXEL-Go-Pointer-worktrees/o15-host-freshness-20261129`. Canonical runtime sources remain older. The pinned `work/PhysicalGo-Play.command` now verifies this exact pair before camera preflight and attended READY. No app/camera/driver launch occurred during installation. Controller firmware remains v44, unchanged; no upload or new actual OFF receipt.

**Backup completed before installation:** 20,126 files /22,962,868,749 logical bytes were copied and SHA256 verified, including the previous signed0.276 app, complete Physical Go Application Support with recordings/driver packages/game/calibration, launcher/current-release pointer, and recent synthetic evidence. Native/host source archives and preferences are included. This is an APFS-clone local rollback on the same Mac, not an off-machine backup. [Backup manifest](</Users/Dave/Documents/SGF PLayer/work/o15-install-0277-20261129/rollback/manifest.json>). Runtime request/status/lock files in the snapshot must not be restored as live authority.

**Installed repairs:** pending native camera safety can progress before older main completion; host retries one atomically superseded near-expired metadata read; status filesystem publication stays outside the lease gate and shutdown/old-writer retirement retains ownership correctly; transient placement witnesses are scoped to camera context and epoch. No safety deadline relaxed. Exact original physical read/cache stall causation remains unproved. See [investigation](O15SyntheticReliabilityInvestigation.md).

**Release verification:** fresh3/3 native contract suites and eight-stage paired acceptance passed, source/binary provenance and stable signing identity verified, installed app/host manifest pairing verified. Earlier1,388host tests/57skips,14native suites,61worker checks,2,476O15 checks,320host schedules and24actual-host consumer checks remain evidence for unchanged production source; they were not rerun for the version bump. The105-event continuous campaign and27 mutation controls passed before packaging. A missing local HumanSL asset initially stopped the app build; the installed model was copied only after matching the pinned SHA256, and the resumed build passed. All initial logs retained. [Install receipt](</Users/Dave/Documents/SGF PLayer/work/o15-install-0277-20261129/install-receipt.json>) · [Release checks](</Users/Dave/Documents/SGF PLayer/work/o15-install-0277-20261129/checks.json>) · [Continuous campaign](O15ComposedSyntheticCampaign.md).

**Preserved:** all211 protected files unchanged,13 physical stones last observed,14 logical moves, White **O15 pending/unplaced**, row5/col4/point99. Paused clocks Black2133.188979874132s/White67.45629591704346s; reference/calibration and recordings unchanged. No READY pending, no physical test or stone placement, no new Black move. Last actual fully-OFF receipt remains **1795993420.4040282**. PG-06a/PG-16 and PG-44/PG-45 physical acceptance remain OPEN.

**Search-blink candidate implemented and offline tested; NOT installed or enabled.** Source `11cb6ed` in `/Users/Dave/DYNAMIXEL-Go-Pointer-worktrees/o15-search-blink-20261129` implements actual v45 local 1600ms ON/400ms LOW, same-phase promotion to steady after fresh optical acceptance, and demotion on recovery without renewing the original light deadline. All existing safety/OFF rules remain. Independent review found and repaired buffered-stop priority, stale-session promotion, mixed-phase optical interpretation, expiry at actual command dispatch, and post-ACK expiry recovery. Full host suite1,419tests/57skips,30 focused host tests,157 firmware timing scenarios,31 original firmware scenarios, normal/cooling host telemetry replays, actual OpenRB Arduino compilation and fresh eight-stage native→host→native paired acceptance passed. This replaces the model-only status; physical acceptance is still OPEN.

**Activation gate:** the actual webcam producer supplies presentation/arrival timestamps, not qualified whole-frame exposure intervals. No native producer or live binding has been changed; unknown exposure timing rejects BLINK before illumination. Establish camera timing/uncertainty for the permitted mode and implement its native exposure metadata before packaging/activation. Synthetic bounds do not prove real camera bounds. No firmware upload, camera/app/driver launch, READY or new device receipt occurred. Installed0.277/v44,211 protected files, launcher, game/clocks and calibration remain unchanged. [Protocol and qualification requirements](</Users/Dave/DYNAMIXEL-Go-Pointer-worktrees/o15-search-blink-20261129/Firmware/SearchBlinkProtocol.md>) · [Validation](</Users/Dave/Documents/SGF PLayer/work/o15-search-blink-20261129/validation.json>).

Next attended work: verify a single installed instance and connections, check actual board-webcam alignment using camera-only images, enable both native and host latency traces, then run the pinned launcher in a fresh PTY. Ask for fresh READY here and wait. Time acquisition, verify settled dot/click, monitor holding/recovery, invite White only after confirmation, and finish with a fresh actual fully-OFF receipt. No calibration tour without contrary alignment evidence; advance notice before any desktop screenshot. Earlier checkpoints below are historical.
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
