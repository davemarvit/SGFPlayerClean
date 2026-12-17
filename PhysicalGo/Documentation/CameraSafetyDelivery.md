# Independent camera safety delivery and offline follow-up

## December 16 — D8, E6 and interrupted clocks tested offline

Candidate native `952df57` and host `f5352a8` are offline changes. Installed Physical Go 0.336 build 337 (`091bee9`) and host `c36c3c5` still exhibit the failures. No install, reset, calibration change, retrospective clock edit or physical retest.

For a verified hold with the same light, geometry, target and exact motor pose, a few suspect motion tracks can be rechecked against the original anchor. The same frame must support a stationary wider patch in both directions, with no convincing local movement. This follows successful board rim and interior checks. Startup, renewal, expiry and actual displacement retain their vetoes. The frame 424 false alarm cleared in three replays.

A stationary cue now requires five components within the existing radius of their own median, including the newest. A misleading five-frame winner uses the existing two-frame extension. The original footprint remains intact for clearance, potential motion and competing spots. D8 frame 697 now requests more evidence. All 13 simulated same-pose extensions selected D8. No actual post-failure extension exists.

The stationary hand wait still requires current camera authority and independent hardware health. A steady patch cannot authorize activation, movement or a move. No timeout was extended.

[D8 and E6 offline report](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d8-fix/Result.md>)

## December 16 — White 92 saved, Black 93 D8 paused after two interruptions

Physical Go 0.336 build 337 (`091bee9`) and host `c36c3c5` were installed and tested together. AimControl v44, settings and calibration are unchanged.

On the remote reach, frame 425 accepted a hand with a steady dot. The host then finished frame 424. Two similar apparent shifts over Q2 and R2 triggered the local deformation check despite a stable rim. Priority standby preceded the app’s request. Empty D8 regained a verified cue automatically.

Before the second approach, a merged component in the middle of the five-frame batch ending at 697 let a weak patch win toward White D7. The measured pose stayed fixed. The host lost center and surface proof. Two OFF writes preceded capture of the first changed frame, 702. The local withdrawal and placement triggers remain untested.

[D8 trial and offline evidence](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/w92-live/Trial.md>)

## December 16 — Stationary AI cue and hand exit tested offline

Native `67ad75f` and host `9fac109` were tested together offline. Neither is installed or physically validated. Physical Go 0.335 build 336 (`dd81621`), installed host `0882a0c`, AimControl v44 and calibration are unchanged.

During ordinary verified stationary AI placement, a fresh unchanged dot on the same frame can keep the existing cue on through a hand elsewhere. A local change requests standby. No permission to aim, engage or relight comes from an obstructed view. Missing evidence, expiry, geometry loss and controller faults can still interrupt. Use `-DisableStationaryDotHold YES` at launch to restore the earlier board-wide hand stop. Seven measured hand events kept their cue in coordinator replay. The recordings end too early to prove continuous illumination. [Dot and clock test report](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/dot-only/Result.md>)

AI practice follows online turn timing. The AI reply starts human elapsed time, including aiming and placing its stone. For a confirmed human move use the measured hand exit from the board, independently of when the stone becomes readable. Fall back to the observed hand-to-clear transition and then acceptance if no exit was observed. Empty withdrawals and mirroring alone never change turns. Passes and the practice pause for two or more captures are unchanged. Online, the server owns the clock.

## December 16 — D6 and B7 recovery tested offline

Native d315a0a and host 3475460 passed focused offline checks. No installation or physical validation. Physical Go 0.335 build 336 (dd81621), installed host 0882a0c, AimControl v44 and calibration are unchanged.

A weak change at the rim now needs independent support on the wood. Exact triggering images are missing. The held scheduler kept observing at all three recorded D6 and C7 refresh times. Longer holds still have a deadline. B7 coverage loss now goes through priority full OFF and fresh board verification, with the same pending move and terminal evidence retained. The B7 replay used the original measurements with synthetic pixels. [D6 and B7 offline results](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/b7-fix/Result.md>)

Dave wants a stationary verified cue to respond to change at the dot, with hand withdrawal serving as the clock press after board confirmation. This alternative is simulated only. All 2,199 live comparisons were unchanged before other stops intervened. Three empty C7 withdrawals produced no simulated press. Current hand inhibition and decision-time practice clocks remain in force.

## December 16 — Accepted through Black 91 B7

Installed host 0882a0c includes 839e973. Physical Go 0.335 build 336 (dd81621), AimControl v44, runtime settings and commissioned grid are unchanged. D6 reached verified light and was accepted. The live paths did not record a transit exception. Exact E5 coverage remains offline only. [Host installation](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d6-live/Install.md>)

Dave reported both first cues disappeared before he approached. Brief camera hand flags occurred near both losses. Both cues returned automatically. Scheduled refresh on D6 also interrupted light confirmation twice for about 4.03 and 3.49 seconds. During B7 placement the worker rejected frame 669 for reduced tracking coverage. The app paused with B7 down. A fresh resume accepted B7 without another point request. The full failure queue did not retain frame 669. [D6 and B7 trial](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d6-live/Trial.md>)

Black 89 D6, White 90 C6 and Black 91 B7 were accepted once each. White 92 is next. Three final views matched all 361 points. No pending placement or cleanup. Clocks paused, app and driver closed, full OFF verified twice. No controller mismatch or reset.

## December 16 — Build 336 at C7

Physical Go 0.335 build 336 (dd81621) and host b5ec75a are installed together. AimControl v44, calibration and effective runtime settings are unchanged. The camera can report fresh clearance before stone recognition finishes. The detector can wait up to 500 ms for the stationary vacancy check after acknowledged dark PREPARE. The original deadline and single fresh retry remain in force. [Installation and checks](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c7-fix/release336/Install.md>) · [C7 evidence](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c7-live/Trial.md>)

Black 87 C7 and White 88 D7 were accepted. Black 89 D6 is saved and unplaced. Leave D6 empty and hold White 90. The app and driver are closed, clocks paused and full OFF verified. No reset needed. All three withdrawals restored C7 automatically without accepting a move. Neither a camera age stop nor a detector timeout recurred. A separate scheduled dark grid refresh interrupted the second hold for 3.19 seconds. D6 frame 196 measured a dot on wood 0.374 cells from target. Replaying the installed planner against dark frame 180 reproduced 18 improving steps. Every predicted sweep overlapped the full E5 cell marked uncertain. E5 was empty in the verified game and all three paused checks.

## December 16 — Lightweight camera heartbeat and dark detector wait

Native 68544b2 and host a844746 passed offline tests. Installation and attended validation are pending. Physical Go 0.334 build 335 (2fdc691), host 2a3c1e2 and AimControl v44 remain installed.

The direct camera queue can now report fresh clearance before stone recognition. It still checks exposure, alignment, the wood perimeter, hand pose and outline, and the required printed grid. It checks reference lighting using the same wood samples as full recognition. Four current movement anchors, a possible solid rim crossing, an active hand track or a lighting change requiring grid confirmation retain full analysis. Unknown and obstructed results still inhibit guidance. The check works during approach and hold, independently of the local dot comparison. No heartbeat supplies occupancy or updates game history.

Trace camera_direct_safety_ready.lightweightHeartbeat and heartbeatWallSeconds, then the live handoff and first host read. Compare that receipt with the preceding capture plus 460 ms. The 600 ms image lifetime, 140 ms standby reserve and independent 400 ms communications heartbeat are unchanged. For a one-launch comparison, use `-DisableLightweightCameraHeartbeat YES`. The separate `-DisableVerifiedDotMonitor YES` switch only controls local change detection.

The ordinary AI detector may wait up to 500 ms after acknowledged dark PREPARE at a stationary pose, including the single fresh retry. The 350 ms default still applies before movement and on scheduled refresh. Cancellation, current camera clearance, frame identity, target vacancy, pose, image age and the original work deadline remain required. An exit first observed after the deadline cannot authorize light. Inspect process_wait and cleanup separately.

All 19 camera timing windows passed three times, including the four C7 stops. All 300 updates arrived in time during continuous replay. C7, D4 and B3 used nearby images at the original interruption timings. Eight exact dark images passed 24 delayed detector calls. C7 frame 1249 is missing. Both original C7 timeout records were exercised in simulation. [C7 offline results](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c7-fix/Result.md>)

Build 335 compares an exact verified reference with the current crop. A substantial change can request darkness. Only a fresh direct camera verdict can renew camera clearance. That queue bypasses move recognition and disk writes but still runs board-wide detection for stone footprints and hand assessment. At C7 the image reached the comparison at a median age of 54 ms. Median age at direct readiness was 211 ms. The 400 ms communications heartbeat and 600 ms image lifetime are independent. With the 140 ms standby reserve, compare each new handoff against the previous capture plus 460 ms. A later standby trace can follow the next handoff because it is logged after initiation. [Host guard timing](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/dot-live/host-analysis/Result.md>)

After a hand withdrawal, distinguish visible light during approach from a verified cue. If recovery stays dark, inspect both occupancy calls in request 56. Frame 1249 was killed without output. Frame 1281 had exited successfully by cleanup, with no proof of its precise exit time or a valid live reading. Keep the deadline, cancellation and vacancy checks distinct. [Detector replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/dot-live/detector-analysis/Result.md>)

## December 16 — Build 335 and repeated withdrawal

Installed Physical Go 0.334 build 335 (2fdc691), host 2a3c1e2 and AimControl v44. The release includes camera scheduling 0f2e5e6 and local comparison 9e9d02e. [Build 335 installation](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/dot-change/release335/Install.md>)

Use the ordinary pending AI move for repeat trials. A paused game has no eligible target and the K10 commissioning tool needs an empty board. A withdrawal keeps the same decision if no move is accepted. Separate hand-first interruptions from verified_dot_changed and check the next optical verification. [20 withdrawals in simulation](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/dot-change/release335/repeat.log>)

C7 returned after withdrawal, then went dark again before verification. Camera standby interrupted three verified cues and one acquisition. The only local change alert followed standby. Both dark occupancy calls timed out. The exact retry frame read empty in 12 offline runs. [Trial evidence](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/dot-live-1/Result.md>)

## December 16 — Comparing a verified cue with incoming camera frames

Native 9e9d02e includes the camera timing work in 0f2e5e6 and the reversible comparison. Both passed offline tests. Installation and attended validation are pending. Physical Go 0.333 build 334 (472d0ad), host 2a3c1e2 and AimControl v44 remain installed. [Dot comparison and replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/dot-change/Result.md>)

During a verified AI placement, compare each fresh view near the target with the exact image the driver verified. Subtract the surrounding lighting change. A substantial local difference requests darkness even if a spot remains visible. It cannot accept a stone or renew camera authority. The independent hand and camera stops can still act first. Three fresh, clear, consistent dark vacancy readings spanning at least 450 ms can restore the same cue after withdrawal.

Trace verified_dot_comparison, verified_dot_changed, the dark receipt and empty_after_dot_change by request and frame. A missing reference means the comparison is unavailable. Separate a prior hand stop from a camera delay and from L17, the earlier D4 possible-stone stop before verification. Launch once with `-DisableVerifiedDotMonitor YES` to restore the previous behavior for comparison. Host and firmware are unchanged.

[CameraSafetyLane](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/native/PhysicalGo/Sources/CameraSafetyLane.swift>) · [VerifiedDotMonitor](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/native/PhysicalGo/Sources/VerifiedDotMonitor.swift>) · [PhysicalLaserGuidance](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/native/PhysicalGo/Sources/PhysicalLaserGuidance.swift>) · [PhysicalGuidanceCoordinator](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/native/PhysicalGo/Sources/PhysicalGuidanceCoordinator.swift>)

## December 16 — D4 and B3 cue continuity tested offline

Native 0f2e5e6 passed offline tests. Installation and attended verification are pending. Physical Go 0.333 build 334 (472d0ad), host 2a3c1e2 and AimControl v44 remain installed. [Camera interruption replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d4-hold/Result.md>)

Direct camera checks can finish while full recognition is busy or a safety.json write is stalled. Live reports and disk copies share the same original timestamps. Hand pose and stone analysis overlap and both must finish. Crowded-board fits and independent appearance rows merge in the original order. An explicit hand stop remains immediate. A stalled camera can leave the host and controller communicating normally. Keep the 600 ms camera limit and 140 ms shutdown reserve alongside the independent 400 ms heartbeat and USB disconnect check. No host or firmware change.

Look for camera_direct_safety_ready, laser_safety_live_handoff, laser_safety_published and the first host camera_metadata_read by epoch and frame. The live handoff records callback return. The host read establishes receipt. The pose timing stage now measures any wait remaining after detection. Keep the original capture age when comparing traces.

## Earlier evidence

November 24, 2026. Implemented on app `codex/camera-safety-delivery` at `9c516f1`
and host branch of the same name at `04b76c7`. See the
[current checklist](IntegrationChecklist.md) for installation status. No physical
test or new calibration was performed by this work.

## Delivery change

The broker now publishes a small `frames/safety.json` independently of PNG
compression, pixel writes and image pruning. It contains the checked frame's
original timestamps/identity, camera/context, geometry and hand/alignment verdict.
It contains no image locator. The separate `latest.json`/PNG pair remains the
only optical frame source; fresh clearance never makes older pixels acceptable.

The small writer has one active write and one replaceable pending observation.
Same-epoch IDs cannot go backward or mutate an already offered frame. Stream reset
discards pending work; readers reject any old-epoch in-flight completion. Failures
leave prior evidence with its original expiration, never renewed timestamps.

The new host accepts an old publisher when the safety channel is initially absent.
Once that channel is present, stale, malformed, unknown, missing or wrong-scope
metadata fails closed rather than falling back to an older clear image. An explicit
rollback requires stopped owners and archival of the stale safety file before a
fresh legacy session; deleting it during active play is not a recovery shortcut.

The 600 ms camera age, 750 ms status age, lease, hand, optical and thermal guards
are unchanged. The existing same-frame analysis callback still passes through the
main thread, and filesystem/scheduling delays can affect both queues. This removes
a specific dependency; it does **not** establish that all 600 ms faults are solved.

Sources: [native broker](/Users/Dave/SGFPlayerClean-worktrees/camera-safety-delivery/PhysicalGo/Sources/PhysicalLaserFrameBroker.swift),
[native fault-injection suite](/Users/Dave/SGFPlayerClean-worktrees/camera-safety-delivery/PhysicalGo/Tests/PhysicalCameraSafetyTests.swift),
[host protocol](</Users/Dave/DYNAMIXEL-Go-Pointer-worktrees/camera-safety-delivery/Firmware/Camera safety delivery.md>).

## Verification

- Five integrated suites passed: camera safety (initial 18 checks), broker 49,
  monitored standby 345, guidance continuity 184 and AI laser lifecycle 283.
- The final camera-safety suite passed **26 checks**, including encoding/pixel
  stalls longer than 600 ms, fresh obstruction delivery during the stall,
  latest-only coalescing of 100 pending offers, epoch reset, write failure,
  immutable duplicate rejection and four actual Swift message exports.
- **15 host tests passed with all Swift-export cases enabled**, covering
  legacy compatibility, malformed/oversized/missing/mutated/reversed/future/stale
  evidence and no reuse of old pixels. Host gameplay 134 and bridge 149 tests passed.
  The bridge suite's local optical fixtures were linked read-only for the test;
  the temporary link was removed.
- Mandatory fresh app → host → app acceptance passed, including 68 generated host
  statuses and native recovery consumers. This is a separate wire/recovery check,
  not a live controller or optical test.

Artifacts and exact receipts:
[camera-safety-delivery-20261124](</Users/Dave/Documents/SGF PLayer/work/camera-safety-delivery-20261124>).
`swift-fixture-provenance.json` records literal message hashes. The release/install
receipt and actual physical gaps belong in the checklist, not inferred from test counts.

## Regional change detection follow-up

The frozen [offline prototype](</Users/Dave/SGFPlayerClean-worktrees/frame-change-gate/PhysicalGo/Experiments/FrameChangeGate/README.md>)
was evaluated against the 20 retained full-resolution pre-movement empty-board
images. A fixed first-frame anchor gave 19 comparisons, requesting **4.26 of 361
regions on average**. Sampling/descriptor/comparison took median **7.39 ms**, p95
**8.44 ms**, excluding decoding. This ran alongside software building; it is not a
controlled native speed benchmark. The three later misaligned images were all
ineligible and requested full work; their old grid was not treated as validated.

This is evidence about empty-board noise and scope rejection, not held-out stone,
subtle movement, shadow or hand sensitivity. The prototype is still outside the
application and grants no occupancy/clearance/motion authority. Current hand
detection needs fresh White-stone geometry, so skipping recognition requires an
explicit dependency design and broader validation. No runtime optimization was
promoted from the favorable empty-board counts.

Reproduce the read-only audit with
[audit_recorded_frame_changes.py](/Users/Dave/SGFPlayerClean-worktrees/camera-safety-delivery/PhysicalGo/Tools/audit_recorded_frame_changes.py), passing
`--prototype` for the frozen `change_gate.py`, `--recording` for one saved PNG/JSON
directory and `--output` for a new report. Reports retain image/metadata/prototype
hashes. Inputs are never edited and an existing report is never overwritten.
