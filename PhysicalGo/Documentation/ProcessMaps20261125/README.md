# Physical Go process maps — installed0.274 ownership repairs

Open [index.html](index.html) for the self-contained seven-map review. [Audit20261126.md](Audit20261126.md) records the findings, repairs and remaining limits. [release-snapshot.json](release-snapshot.json) pins the installed production source and examined checkout. **Installed0.274/build275 is source-pinned and offline checked. No0.274 physical test occurred. Blink remains dormant model work.**

| Map | Scope |
|---|---|
| [Overview](overview.svg) | Qualify setup, observe, decide, guide, recover and independently confirm physical change |
| [Calibration](calibration.svg) | Camera grid versus motor map; wooden perimeter; bound artifacts; attended READY |
| [Camera/IPC](data.svg) | Original timestamps, early safety, exact PNG, independent request/status loops and stopped-publication fences |
| [AI game](gameplay.svg) | Qualified EMPTY evidence, independent hand/dark/stable/legality gates and pending placement |
| [Aiming](laser.svg) | Historical startup hint, initial route, contained correction, independent hold and proof renewal |
| [Recovery](recovery.svg) | One work ledger, typed expiry/geometry recovery, flag-only signal and verified OFF receipt |
| [Other modes](modes.svg) | Local recording, online state, clocks, review, scoring and persistence |

Open each SVG at full size or horizontally scroll the HTML. All diagrams are embedded; no network is required. The directory name is retained for link continuity. Git preserves the earlier November25/26 snapshots. No camera images, desktop screenshots, browser logs, temporary DOM output or PNG previews are included.

## Installed0.274 queue and ownership repairs

Each host admission owns independent camera and configuration witness slots. Successful camera acquisition/publication runs without the command gate or setup-file hashing; configuration has a separate file-only worker. The actual command guard still selects the current admission under the lease gate and checks each original600ms bound. Camera refresh cannot renew configuration age; configuration uses read-start time. Late reads can populate only their captured admission, and failure invalidation retains current generation/request/admission fences. Evidence acquisition grants no motion/light permission.

Cold admission privately prepares the complete configuration fingerprint, reader and camera metadata in one bounded preparation slot before gate installation. The install callback does no file I/O or raw-lock work: it rechecks stop/current producer-sequence-session, commissioned fingerprint/setup identity and all original configuration/camera ages. Cancellation between preparation and installation cannot revive a retired session. The preparation slot owns no command/publication authority; cancellation releases the waiting command owner without claiming blocked OS work ended. An abandoned job occupies the sole slot until it finishes, preventing an accumulating replacement queue. Verified shutdown still requires true command-owner quiescence and an actual causal OFF acknowledgement.

Native `LatestCameraDelivery` retains one replaceable pending payload and one scheduled callback per generation. Taking a payload releases the slot, allowing one successor while a callback runs; reset invalidates old generations. Original capture/arrival/epoch identity survives. This is separate from the recognition latest-input slot. Main still consumes camera delivery and owns ticket admission, game/UI and request heartbeat. A main/global stall, blocked filesystem or stale source can still expire unchanged600ms checks; this is no general stall-proof guarantee.

Click-at-confirmed-target and practice/keep-stones text fixes are installed UI changes. Blink modeleaa14b6 remains dormant: firmwarev44 cannot express the requested budget-preserving phase. Retained-dark-hold analysis is proposal only. Neither changes runtime indication or safety behavior.

Source reviewd450c8d9 and final gates addendum87557228 cover installed nativeccc18c6/host127d013 (0.274/build275). All25 native suites passed in their appropriate modes; the initial forced-debug worker failure remains recorded, with the unchanged optimized37-worker acceptance and600ms policy retained. Host1359 passed/57 skipped,17 exported worker fixtures,8 renewal replays,fresh mandatory paired acceptance and signed build passed. These are offline checks, not physical reliability validation.

## Current stopped state

The prior0.273 run narrowly verified WhiteO16 and accepted BlackF3:13 logical/13 physical stones,pendingPlacement=false. Two distinct stale-camera cases remain under investigation; neither source stage is retrospectively proved by a later monitor snapshot. Last shutdown did not reach its OFF barrier because command quiescence was unconfirmed (`shutdown_not_quiescent`,controller_off=null); exit alone is not verified OFF and this was not a recorded new serial-write timeout. User confirmed physical power OFF; root subsequently closed app/camera and driver. Prior verifiedOFF1795937383.177939 remains historical. Preserve all13 stones; paused White to play before the AI reply to F3. App/camera and driver remain closed. No0.274 physical test occurred. The root morning plan owns authorization and begins by verifying the13-stone state; no extra Black placement is requested.

## Installed0.273: one interpretation of the accepted board

`PhysicalBoardTransitionEvidence` is a pure reconciliation helper, not a second board-state store. PhysicalAI owns its existing `verifiedCells` and context, separately from expected legal `cells`. The expected color comes from the pending AI placement or current human turn. One validated geometry interpretation is shared by acceptance and diagnostics, removing duplicate traversal and the former72-cell unknown-count cliff.

Weak unchanged readings may retain an unchallenged accepted label. Fresh pending placement, strong unexpected additions, displaced/ambiguous accepted stones, coverage of another crossing or an unassigned visible object cannot disappear into accepted history when their next color reading becomes weak. Challenge state blocks weak fallback until positive restoration or an accepted transition; it never silently changes game history. All current positive changes remain visible to the controller. Actual move inference requires exactly one expected-color addition and an otherwise exact legal placement/capture pattern; it does not rank multiple additions by confidence or reference delta. Existing dark/hand/visibility/context gates and distinct-frame temporal witnesses remain.

The narrow `BoardVision` mixed-white-window producer is separate: an independently located same-image white body can explain contamination of a neighboring sampled wood window while current crossing/wood/rail evidence still proves EMPTY. Original pixel thresholds remain; receipt dependencies invalidate when its reading/shape/context changes. This proof is not inferred from accepted labels or Go rules.

This is simpler board-state reconciliation, **not temporal frame-difference acceleration**. BoardVision still performs full analysis. The reference is an empty-board reference, so raw reference delta is not new-motion ranking. No new persisted board store, history rewrite or relaxation of safety/deadline rules is claimed. PG26b's proposed blink-while-aiming then steady+click design remains deferred/not implemented (tracked55d3652).

## Historical pre-attendance0.273 state

0.273 was installed offline with game/reference/anchor preserved. App/camera remain closed and driver OFF; no new physical test occurred.

Prior Installed0.272 accepted Q10 and indicated WhiteO16; the user then placed O16. Preserve all12 physical stones/12 logical moves: **WhiteO16 confirmation remains pending**, blocked by P17 uncertainty in that run; paused Black32:26/White0:50. Root closed app/camera and verified full OFF1795937383.177939. The steady-dot/click report and86.161s confirmed period included two scheduled dark refresh gaps; they are not uninterrupted illumination or broad reliability closure. No physical validation of0.273 is claimed.

## Installed0.272: two separate timing repairs

`LatestFileExchange` live guidance acquisition uses a100ms serial timer and one in-flight status reader, independent of UI/recognition consumer ticks. Timer firings coalesce; consumers cannot add catch-up reads. Read/write queues remain independent. Actual status bytes and their original timestamps are retained—background acquisition does not refresh stale evidence. Request heartbeat remains main-thread dependent.

Stopping clears cached bytes and advances a read epoch. An old blocked read may finish, but cannot publish after stop/resume; resume waits for it rather than opening a second reader. Close is terminal. Disabled guidance continues acquiring until actual full OFF, then stops; reenabling resumes. A real blocked filesystem/global process stall can still prevent fresh bytes, and unchanged native thermal/health gates must reject them. First-fault diagnostics retain the exact consumed bytes and read provenance for the next failure; the exact lost live snapshot is not reconstructed by this repair.

Recording now writes small atomic `progress.json` every25 saved frames instead of the full~40MB `session.json` in the retained recording. Full context/lifecycle manifests remain initial/final/abort. `finishing` progress may precede a slow final write; terminal progress requires both successful full manifest and journal sync. Sidecar identity must match the session; it is advisory, can lag and never replaces authoritative frame/gap journal enumeration or proves clean close alone. Old recordings need no migration. Initial/full terminal work, PNG costs and unbounded metadata queue remain; image admission stays bounded.

The retained source policy implied61 periodic full writes (~2.44GB logical metadata payload) in161s. Removing that redundant work is concrete, but frame678's851.7ms encode/save interval was not itself a25-frame boundary, and neither the missing native snapshot nor filesystem causation is established. The two repairs introduce no new recovery path, grace period, timestamp renewal or deadline/thermal change. Final review45df447f,19 combined native suites,fresh mandatory paired acceptance and signed build passed; offline installation is complete. No physical validation of the timing repairs occurred.

## Historical0.271 failure before0.272

0.272 was installed with game, empty reference and startup anchor byte-preserved; app/camera remain closed and verified hardware OFF unchanged. No retry or physical validation of this release occurred.

Prior Installed0.271 run1795933293563633000 stopped on native `thermal_telemetry_unavailable` while in dark standby; no AI reply/laser point request was reached. Retained host samples were healthy at monitor observation, but the exact native consumed snapshot was lost. Full OFF1795933433.4156876 was verified with exit0; app/camera are closed and no retry is authorized by this map work.

Preserve **11 physical stones and10 logical moves**: WhiteO17 remains VERIFIED; BlackQ10 was placed after the fault and is camera-seen but **UNCOMMITTED**, paused Black30:00/White0:38. Camera visibility alone cannot bypass the fresh driver recheck or commit Q10. The earlier ten-stone dark baseline below is historical.

## Installed worker-safety publication

The main owner creates an immutable worker ticket with exact frame, camera/reference/context and recovery state only when publication is permitted. After the same complete exposure/alignment/detection/pose/outline/lighting checks, the analysis worker offers that frame directly to the broker. Paired admission authorizes both safety metadata and optical pixels; duplicate counters and epoch checks remain shared. Safety and optical files still use independent writers—paired admission is not atomic multi-file delivery. Main does not relay the completed safety verdict.

Main still owns capture callback delivery, ticket creation, latest-input admission/draining, request heartbeat, final game/UI application and `processingBusy` release. This is not sustained independence from main: without new capture admission or heartbeat, the existing600ms checks must still expire. Main completion rechecks the frame epoch before applying evidence, after synchronous guidance callbacks and after reference/recovery adoption, preventing obsolete completion from restoring camera clearance or accepting game evidence.

Authority changes revoke the broker epoch: mode/camera live/frozen identity, explicit revision/reference replacement, recovery-flag change, play-session/enabled changes or loss of the permission union. Ordinary tracked calibration, hand results and target/move/phase changes do not rotate it. Filesystem I/O stays outside the broker lock; an old write can finish after revocation. Once the host receives the new request epoch, its actual reader rejects that old file even when other fields/ages match. Before that request arrives, the old lease remains the cross-process bound. No schema or600ms change.

PG23 change58e79ae only clarifies that a located stone can still wait for nearby intersections. It does not change recognition, ambiguity, witness, clearance, legality or receipt acceptance. Final review0ff29cc approved the pair; owner37 optimized-worker/17 real-host consumer checks and root15 combined native suites/fresh paired acceptance/signed build passed. This map update ran no runtime validation.

## Historical pre-attendance baseline

Root installed0.271, then started appPID66864 with the FULL HD camera and paused game29:44/0:38. Fresh alignment was underway at this snapshot; no controller was opened and no physical validation of this release occurred. Game, empty reference and startup anchor were unchanged across installation. Keep-motors preference is enabled; a preference is not controller engagement.

On unchanged installed0.270, the November28 dark-only camera baseline **VERIFIED WhiteO17** with no controller opening. Four witness frames spanned0.614s; zero ambiguous-new-stone events were reported for this baseline. That baseline had ten stones; **Black's turn, paused Black29:44/White0:38**. O17 is occupied and must be preserved, not treated as pending. Recording/warnings were stopped. [Dark-placement outcome](/Users/Dave/Documents/SGF%20PLayer/work/morning-readiness-20261127/attended/1795931136932478000/dark-placement/outcome.json).

That pre-installation baseline does not validate the new worker path or close the earlier38s neighbor-ambiguity incident, late safety expiry, holding or broader reliability work. The last actual verified hardware OFF remains1795801002.8529265 from November27; no new OFF receipt is needed or claimed for this camera-only baseline. Root owns all attended authorization and hardware actions; this map work has none.

## Earlier0.270 diagnostics and recorder-cache repair

Installed source **native7188dc4 / host936bf10**, final review6c91eb03, includes the concrete recorder cache and the earlier diagnostics pair approved164af9f. Combined checks and offline installation are complete. Gameplay, deadline, safety, admission and retry behavior below is unchanged; no physical-acceptance claim follows.

Native stage tracing is opt-in (`PHYSICAL_GO_CAMERA_STAGE_TRACE=1` plus the existing trace directory). It separates capture preparation/delivery, admitted latest-slot residence, vision/safety stages and completion, with original capture identity when present. Missing photo/redraw provenance remains absent. The existing bounded writer may drop records; missing events do not prove work absent. Thread CPU excludes other worker threads/GPU, so wall minus CPU is not a scheduler-delay measurement; overlapping queues cannot be summed.

Host diagnostics preserve up to eight observed serial failures across request lifetimes and the bounded controller tail after raw close, including receiver/close uncertainty. Shutdown records raw OFF-barrier observation separately from the gate's acceptance and rejection reason. These optional fields do not participate in `full_off_verified`: a raw acknowledgement, process exit or USB disconnect is not a complete OFF receipt. Failed storage, abrupt kill and a live receiver can still leave incomplete evidence. No extra diagnostic serial command is added.

The recorder fix addresses demonstrated write amplification: one retained recording's56,372,567-byte manifest was source-implied to publish57 times (open + seven25-frame checkpoints +48 gaps + close), about3.21GB logical JSON payload, not measured physical-disk writes. Installed7188dc4 caches immutable compact inline context once (28,087,701 bytes in that recording), releases the boxed dictionary and serializes only changing counts/status before joining each output. Gaps still append exact ranges/counts to JSONL but no longer rewrite the manifest; that0.270 policy retained25-frame/final/abort full publications; current0.272 uses small periodic progress as described above. Under that0.270 policy, source-implied full publications became nine for that same recording. All original fields remain inline; no schema migration or replay change.

This is not a complete writer-bound solution: image admission is bounded, but metadata events still queue without an admission bound. Each remaining atomic manifest write needs an output buffer/file; initial checkpoint conversion and capture-start serialization still occur. Live gap counts remain in UI/journal while periodic manifest counts can lag until the next existing checkpoint. The recorded amplification overlaps the stall but does not prove its sole cause or a live timing improvement.



## Release evidence and physical boundary

The [root installation receipt](/Users/Dave/Documents/SGF%20PLayer/work/recognition-transition-20261129/install-receipt.json) pins native **4cbe814f237d52d136e7fa6e052e37ba9b70310b**, host **936bf10e3942a0a32a47e57eb1b58cfba5af07d8-app0273**, final approval **661b4e3e65cd7fbbd26fd7bdfee4a91eab182943**, and manifest **a60c595ce6c0d431bd7d5e74a41ffe871020fffab833152b1bca216348057ef5**. Root reports18 combined native suites,fresh mandatory paired acceptance and signed build PASS. Source tree checks match these installed pins. Unchanged host retains its earlier offline test history; no new full-host run is inferred. No new physical confirmation, temporal frame-diff acceleration or broad reliability closure follows from these results.

| Change | Installed behavior |
|---|---|
| Hold recovery / shared work ledger | One operation owns acquisition, confirmation, correction and recovery; stable verified waiting pauses only active-work accounting |
| A1 transport lock | Validator rejects/revokes without recursively writing OFF under the raw transport lock |
| PG23 recognition receipt | Current original-capture positive EMPTY proof can exempt a low-confidence EMPTY neighbor; UNCERTAIN and independent clearance/legality/stability remain blocking |
| Native admission | Default12s; qualified16s outer episode only with causally advancing authenticated dark evidence; firmware engagement remains12s |
| A2 cue age | Immutable original optical proof survives status writes/heartbeats; native checks original age and scope before consuming the once-per-move cue |
| A3 host I/O and frame reread | Request/status loops independent; one nonblocking publisher owner/no queue; at most one strictly newer, same-scope, fully fresh replacement read |
| A4 shutdown/startup | Signal handler only assigns a flag; normal flow checks cancellation during startup/admission/cleanup; stopped background work cannot poll or publish late |

**Historical0.269 failure (superseded physical state):** 0.269 run1795767435349051000 point12 passed pre/post-READY alignment but failed before adequate. Cached gameplay safety frame1864 reached604.260ms capture age (checked age414.192ms) against600ms, followed by a lease fault and serial write-completion deadline fault. Ctrl-C exited promptly; the prior signal hang did not recur in this attempt. However `controller_off:null` and `full_off_verified:false` mean **no verified final OFF receipt**. User disconnected controller USB; that establishes USB disconnection only, not full power OFF. Prompt process exit is not controller OFF, and fault-status `laserOn:true` with `illuminationConfirmed:false` does not establish actual illumination. No physical acceptance or retry is claimed. See [the current release record](/Users/Dave/SGFPlayerClean/PhysicalGo/Documentation/RequirementsRelease20261127.md).

The installed0.274 receipt is separate from historical physical results. This map work performed no runtime action. The installed strict-newer raw-frame reread and the separate cached-gameplay-safety failure above are different evidence boundaries; this update does not infer a cause or propose relaxing600ms.

The prior **nativefb4697c/host8ce91a1 returned-O17 run1795765307207891000** retained14 observations and one lit renewal, then failed. Raw frame2071 was initially published fresh but later rejected at728.298ms capture age versus600ms. Thermal-unavailable OFF intent preceded the later lease fault. The7.556s adequate-to-fault monitor interval is not continuous optical proof or exact light duration. No correction plans were consumed;4.429s active work did not exhaust the150s budget. Failed pixels were not retained.

That prior shutdown stalled under SIGINT. User confirmed physical power OFF before root killed the child; **there is no verified final controller OFF receipt for that run**. Installation cannot retroactively supply it. Earlier verified OFF1795712291.8697388 is historical. That old installation receipt recorded nine physical stones/O17 unplaced; the November28 baseline above supersedes it. See [the frozen failure review](/Users/Dave/SGFPlayerClean/PhysicalGo/Documentation/ReturnedO17Failure20261127.md).

## Evidence boundaries and remaining limits

The operation shares150s active work/25 local correction plans, with a provisional30s recovery wall cap; initial predicted waypoints have their separate existing cap and run once. Retry does not restart optical, lease, motor, thermal, geometry or illumination origins. Raw-frame reread is exactly one replacement attempt for eligible finite expired clear data; frame ID and capture uptime must both advance within the original scope and deadline. Unknown/hand/future/reversed evidence is not rescued.

Status `updatedAtUnix` describes liveness, `adequate` the last measured state, and `opticalEvidence` the immutable source receipt. An aged historical adequate state alone causes no blink, DARK or fault and does not consume the move's later fresh cue. A historical measured anchor can be valid even when off target; it grants neither present accuracy nor stone acceptance.

I/O isolation removes request/status coupling, not all filesystem stalls. Atomic status replacement still holds the generation lock to prevent obsolete publication. A blocked rename can delay cancellation. Close skips a busy publisher without waiting; if it owns publication, the final status write can still block. Actual controller OFF and a complete shared-status shutdown receipt are separate results. Late background work is fenced before snapshot, lease polling and rename; only close's explicit `shutdown=True` path may publish confirmed OFF after stop. Missing receipts remain failures.

Root owns app, camera, launcher and hardware. Existing user authorization governs the attended workflow; no repeated READY question is needed when that authorization and prerequisites remain valid. Maps and old preflight do not independently authorize motion.

## Rebuild and verification

```sh
python3 -B build_map.py
python3 -B verify_map.py
```

The builder uses Python's standard library. The validator optionally uses Pillow/local Arial metrics and records whether that check ran. `release-snapshot.json` supplies source paths/status; `findings.html` supplies prose/tables. HTML, SVGs, `diagram-data.json` and `sources.md` are generated. `source-hashes.json` and `validation.json` record the examined files and actual validation scope.

The original November25 maps had artifact-only headless render inspection. This update uses static SVG/XML, font metrics, connector geometry, local links, AST and source-hash checks; no screenshot, browser render, app, camera, hardware or runtime tests. It is a review aid, not an exhaustive executable state machine.
