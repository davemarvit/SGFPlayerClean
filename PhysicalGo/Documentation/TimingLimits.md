## December 11 — bounded final centering installed (TIME-01 / LAS-03)

Host5257701 adds `bridge_feedback.play_refinement_start_window_seconds = 10.0`. The window begins when ordinary pointing first measures an uncertainty-inclusive error at most0.30cells. It permits another correction action to start; it is not a replacement deadline for serial dispatch or completion. Already-started movement and fresh observation retain their original independent deadlines, and all work charges the existing target ledger. Recovery does not restart this optional window. The separate final acceptance setting changes from1.0 to0.30; coarse acquisition stays separate. Offline tests and installation passed; physical accuracy/timing await the next attended Resume. [Implementation and evidence](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/centering/Result.md>)

# Timing limits, checks and their reasons

## R61–R62 recovery clocks reviewed offline — December 9

Host a5fdd68 is the last installed host. The R62 recheck at 3d2fafd is
offline-tested and awaits installation. T23 now separates the 12-second
firmware engagement bound, 14-second host GA reply wait and native 12/16-second
coordination window. T29 records the 140 ms advance reservation within the
600 ms camera freshness limit. T27 records the fixed 1.5-second retained
camera recovery opportunity. T30 uses its own five-second completed
optical-result age. No runtime timing values changed.

R61 spent 8.086 seconds in a separate standby admission before it failed
with a permit expiry. After verified OFF, the next point request performed
fresh GA. R62 moved directly from verified OFF to a new point request and
still needed fresh GA. These traces establish the routes taken. The native
evidence around the first R61 transition is insufficient to show why the
coordinator selected preliminary standby. The existing offline recovery
test now explicitly checks one GA and no preliminary SB or warm RS for an
already-qualified point. A second focused check passed for full OFF when
the retained camera window expires. [R61 evidence](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/ordinary-play-live-20261209-r61/closed.json>) · [R62 evidence](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/ordinary-play-live-20261209-r62/closed.json>) · [Direct recovery test](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/Host tests/test_feedback_cold_runtime.py>)

### Earlier checkpoints

## R56 admission fault repair installed — December 9

R56 reported a motor admission timeout 7.142 seconds after GA. Frame 400's
600 ms freshness deadline fell about 50 ms before that error. The timing
points to a supervision interruption while waiting for ready. The original
exception was overwritten and cannot be identified conclusively from R56.

Motor admission and state queries now propagate the original transport
exception. The coordinator can recognize a typed permit expiry and recover
through verified OFF and fresh evidence. Missing replies retain their own
error. Permit deadlines and check times appear in the existing trace.
Four focused offline methods passed, including a real loopback supervisor
expiry during GA and a genuine missing reply. No timing or geometry change.

Host 4400a01 installed and read back with native 0.317 build 318 and firmware
v44. App remains open and fault paused with R56's modal present after normal
quit was requested. The host-only installation verified the current bundle
and left the controller port unowned. Full OFF remains verified, cables are
connected, and White 10 at O17 remains unplaced. Game, clocks, calibration
and recordings are preserved. Physical recovery remains to be tested.

[R56 admission diagnosis and focused checks](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/r56-admission-20261209/Result.md>) · [Installed readback](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/r56-admission-release-20261209/install-receipt.json>)

### Earlier checkpoints

## R56 closed after fresh motor admission failed — December 9

O17 was accepted with a 0.336-intersection error bound on host e26f91d. The
user saw the dot go out and stay dark. Frame 271 reached 683.513 ms and
the original permit expired before standby dispatch. The installed coordinator
preserved the classified expiry through OFF revision 19. Native issued fresh
O17 revision 20 and the worker accepted dark geometry and sent GA in full.

The new controller session reported bootstrap telemetry and the host recorded
no matching ready reply before the attempt failed. The generic admission
timeout was reported 7.142 seconds after dispatch, earlier than the configured
14-second reply wait. The command wraps TimeoutError subclasses, so the
underlying cause needs investigation before any deadline change.

Full OFF and serial closure verified. The game fault paused with the app open
and a modal present. Both cables remain connected. White 10 at O17 is unplaced.
Saved history preserved. Black clock 7893.621860621963, White 79.01586358295754.
No source or install changes. Sustained light and return to a visible dot remain
pending, along with hand extinction and a full move cycle.

[R56 result and evidence](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/r56-20261209/Result.md>)

### Earlier checkpoints

## R55 coordinator recovery follow-up — December 9

Frame 613 reached 644.181 ms, exceeding the 600 ms live camera limit. The
controller's permit expired and standby was refused before sending bytes.
The trace shows native OFF revision 29 followed by point revision 30, which
started and was replaced by OFF before it produced an accepted indication.
The retained trace lacks that replacement reason and the camera delay cause.

The coordinator now saves the classified expiry before adopting replacement
requests and carries it through same-scope targetless OFF. It collects an OFF
watermark for the native OFF handshake and leaves the fresh point worker to
perform its existing dark-scene check. This removes a redundant read before
point admission. The trace records request reasons and worker rejection detail.
Five focused offline checks passed. Existing live freshness, controller and
physical evidence limits apply.

Installed and verified as host e26f91d. App and driver closed with R55 full OFF verified. Both
cables connected. White 10 at O17 remains unplaced. Saved moves and paused clocks
are preserved (Black 7852.742593372241, White 79.01586358295754). The next attended
O17 run will check sustained indication and recovery. Physical validation pending.

[Recovery investigation and tests](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/r55-recovery-20261209/Result.md>)

[Installation receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/r55-recovery-release-20261209/install-receipt.json>)

### Earlier checkpoints

Updated December 9, 2026. This is the current entry point for timing policy. The
[November 25 audit](</Users/Dave/SGFPlayerClean/PhysicalGo/Documentation/TemporalRequirementsAudit20261125/README.md>) is preserved as
historical rationale; its old values are not the current configuration.

**Installed and verified December 9:** host 0900c5e, native a1b5ab6
(0.317/build318), firmware unchanged; companion initiation helper6c03b15.
[Installation receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/r54-coordinator-release-20261209/install-receipt.json>). A complete physical move cycle remains unvalidated;
the R52/R53 evidence below records narrower physical observations and closures. The [integration checklist](</Users/Dave/SGFPlayerClean/PhysicalGo/Documentation/IntegrationChecklist.md>)
owns subsequent installation and physical state. The [308-value host table](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/RuntimeTimingValues.md>)
compares the previous f0f6aca selection with the unchanged timing values installed with 0900c5e (table snapshot e244e3d).

A limit's **purpose is not proof that its particular number is necessary**.
Most exact numbers below have code/history provenance, but no measured numerical
derivation in the inspected records. We should remove needless stops, preserve
what each was intended to catch, and restore or tighten a rule only when a
specific observed failure justifies it. The smallest working move cycle remains
first; this register creates no new release checklist or physical experiment.

At installation the app/driver were closed, both cables connected and R54 full OFF
verified; saved game/clocks were exact. R55 current state and elapsed clocks are below. The installer preserved the current reference;
its image/referenceCalibration are unchanged, while alignment/savedAt had changed
since the earlier R52 before-image. No new hardware run occurred for this fix.

Coordinator-release preservation: 61 of 63 protected paths remained byte-exact;
only the authorized selector and launcher changed. White 10 O17 remains unplaced.

## R55 current evidence — visible dot, then interruption

Installed host 0900c5e/native 0.317 build318 remained unchanged. Initial 600 ms
camera expiry recovered through new attempts, and revision 23 accepted O17 at
about 0.325 cell. Dave reported, “Dot was visible then it vanished.” No
retired-target or first-attempt startup veto was observed. This physically
exercises fresh-attempt recovery; it does not establish sustained indication or
a completed move cycle.

Root's acceptance observation was 1796854828.141307; a later typed
`SerialAuthorityExpired` was classified `request_lease_expired` at 1796854833.171140,
with zero-byte `SB182A0AEB00000002`. The 5.03-second difference is an observation
interval, **not measured light duration**. Native later showed OFF/driver_interrupted;
the game kept running until root paused it. Revision 17 separately recorded
`FrameUnavailable`: publication age −0.090854883 s despite capture age 0.093884468 s.
The clock-sampling cause remains unisolated; a future publication timestamp must
not be described as an over-age frame or proof that the 600 ms threshold is wrong.

R55 full OFF, serial closure and receiver exit are verified. The app is open and
paused (PID 55849), both cables remain connected, and White 10 O17 remains unplaced:
nine physical stones/ten saved moves. Clocks: Black 7852.742593372241,
White 79.01586358295754. No hand-entry extinction or full move-cycle validation.

[R55 evidence](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/r55-20261209/Result.md>) · [R55 closure](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/ordinary-play-live-20261209-r55/closed.json>)

## Coordinator lifecycle follow-up — installed/readback verified, physical pending

The runtime coordinator now owns the attempt decision in
`BridgeRuntime._activate_current`: verified full OFF starts a fresh attempt;
retained DARK continues the original work ledger. A retry of the same pending
move no longer encounters separate retired-target/fresh-intent vetoes or a
first-attempt-only cold-start rule in feedback/gameplay. Fault, worker-join,
token and lease guards remain at the coordinator and their existing consumers.

All numeric limits are unchanged, including the 600 ms live-camera bound,
five-second RPC/processed-result allowances and 150 s/25-plan work budget.
The work budget is attached to the attempt selected by the coordinator: it is
preserved through retained DARK and newly established after full OFF. This is
one lifecycle decision, not several competing timer-reset rules.

Historical origin remains a scoped prediction. A new attempt still requires
fresh encoders, current geometry/occupancy and fresh powered-dark admission.
Eight focused offline methods passed, including the full coordinator→point worker→
fresh geometry→GA/encoders→DARK departure→PREPARE/SWEEP→observation fixture and
independent refusal cases. The fixture does not constitute a physical move cycle.
Native/firmware are unchanged; no hardware was used for this fix. Host 0900c5e
is installed/readback verified; physical validation of the coordinator change
remains pending. [Installation receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/r54-coordinator-release-20261209/install-receipt.json>).

## R52/R53 — fresh physical evidence, December 9

Installed host e244e3d/native a1b5ab6 (0.317/build318) remained unchanged.
R52's camera original visibly contained a bright dot, with accepted O17 error
about 0.331 cell. Dave initially saw none and later said he may have missed it;
there was no hand entry or stone placement. The app auto-paused with
`laser_optical_fault`, but its exact detail was not retained. Camera visibility
and Dave's observation are separate facts, not a completed usable move cycle.

R53 repeated the ordinary attended indication with existing latency tracing
enabled. The host accepted O17 at about 0.322 cell; Dave reported no dot, and no
placement was requested. This trace identifies a still-active live-camera path:
clear, aligned frame 305 was rejected as `FrameExpired` at 635.885 ms original
capture age against the 600 ms gate (T28/T29). The read took 422.888 ms;
its decode span was 422.618 ms wall time but only 0.327 ms thread CPU. This
establishes elapsed delay, not whether scheduling, I/O or another cause explains it.
It is not the five-second processed-result rule (T30).

The recovery command `SBAE6D707800000005` then had a zero-byte
`SerialAuthorityExpired`: child permit monotonic deadline 3100875.656966959,
checked 3100875.67506525, wall deadline 1796842903.0423172. Original native
request sent 1796842902.556052 gives a later 600 ms lease deadline; the earlier
camera-derived bound governed this refusal. This distinguishes current camera
permission from native lease and RPC delivery (T18/T28/T29/T42). No causal link
to the separate 200 ms camera-submission gate (T64) is established.

Both R52 and R53 verified full OFF and serial closure, with optical archives
retained. The R51 supervisor-RPC timeout did not recur in these attempts; this
is physical evidence of these closures, not proof of a general timing fix.
At R53 closure the app was paused and both cables were connected; after the
recovery installation the app/driver are now closed, with cables still connected. White 10 O17 is unplaced;
there are nine physical stones/ten saved moves. Latest clocks: Black
7722.635520789307, White 79.01586358295754. No complete physical move cycle or
hand-entry extinction is established. Further work must resolve the delay and
visible-indication behavior without attributing every refusal to one timer.

[Root evidence review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/r52-r53-20261209/Result.md>) · [Structured evidence](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/r52-r53-20261209/evidence.json>) · [R52 closure](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/ordinary-play-live-20261209-r52/closed.json>) · [R53 closure](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/ordinary-play-live-20261209-r53/closed.json>)

## R53 recovery follow-up — installed, physical recovery pending

No time limit is changed: live-camera authority remains 600 ms; processed-result
and supervisor RPC delivery allowances remain 5 s. The change is what follows an
exact typed `SerialAuthorityExpired` matching the current producer/revision.
The runtime routes that event into its existing `request_lease_expired` recovery
classification and native full-OFF/fresh-clear-camera path. That classification
name does not establish that the native request lease expired first; R53's earlier
camera-derived deadline remains the recorded cause of its dispatch refusal.

The parent may clear only that typed expiry after a causal OFF/STATUS barrier
and no independent fault. The child may admit only the same producer with newer
generation and revision, whose native send time is at or after the first verified
OFF following expiry. Retired requests remain refused, and genuine independent
faults remain terminal. This preserves the distinction between an elapsed permit
and a broken controller/transport; no source timestamp is renewed to make old
evidence pass.

All 13 focused offline methods passed, including a real subprocess/socket reproduction
with a successful fresh second operation after OFF, plus stale OFF/status/new-scope
refusals, independent faults and hand/alignment/frame refusal cases. No hardware
was used for this fix. Host aca3980 (runtime fix bcc7512) is installed/readback
verified; native a1b5ab6 (0.317/build318) and firmware44 are unchanged. No broad
rerun or native rebuild was required. Physical recovery and an ordinary move cycle
remain unvalidated; this does not establish the cause of the 422 ms delay or resolve
the user's visible-dot uncertainty. [Installed readback](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/r53-recovery-release-20261209/install-receipt.json>).

## R51 evidence — same installation, physical acceptance still open

R51 used installed host 46b98fb/native a1b5ab6 (0.317/build318). The host
measured 28 same-light frames and accepted O17 at about 0.341 intersection spacing;
Dave reports **no visible dot at any time and no hand near the board**. Thus neither
software acceptance nor controller `gpio_high_ms=33074` establishes a visible
indication. Missing visible light remains a separate investigation.

The first recorded OFF failure is now `supervisor_dispatch`: local validation
completed in 0.000000666 s, followed by `Supervisor response timed out; no retry`
after about 0.525 s. The earlier 161 ms bookkeeping/validator failure did not recur
in this attempt. R51's `ProcessController._rpc` used a separate hardcoded 400 ms
request/response deadline, absent from the runtime `limit()` catalog; T42 now
records it. A missing RPC reply does not prove that the forwarded OFF was unsent.
The later firmware report is `heartbeat_timeout`; this does not establish whether
supervisor delay caused heartbeat loss or vice versa.

Native first health is `transition_timeout` (T24), with explicit thermal
`unavailableReason=stale`. Its consumed status was only 93.129 ms old; thermal age
including delivery was about 4990.342 ms. This is not the old 878 ms
`expiredCausalAge` copy rejection. No evidence in that snapshot attributes the
failure to the newly cataloged 200 ms camera-submission gate (T64).

R51 is now closed. Dave confirmed **both controller cables disconnected**;
app closure, serial closure and receiver exit are verified. A raw
`AimControl v44 OFF` receipt was rejected by the shutdown gate because
`transport_error_latched`, so software full OFF remains unverified. No further
app, camera or hardware operation is part of this documentation update.

R51 source clarification for T42/T43: the RPC clock starts after
acquiring the RPC lock, while the recorded OFF diagnostic starts earlier at the
command lock. Its 525 ms elapsed duration is not itself a measure of child/serial
work. Timed-out replies may arrive after the awaited ID has been cleared. The
supervisor also retires heartbeat authority before its OFF attempt, so a later
firmware heartbeat timeout can be secondary to retirement. These are code-path
facts, not an established R51 event ordering or root cause.

[Current R51 closure](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/ordinary-play-live-20261209-r51/closed.json>) · [Earlier pending snapshot](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/ordinary-play-live-20261209-r51/closure-pending.json>) · [First health](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/ordinary-play-live-20261209-r51/first-health.json>) · [Timing evidence](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/timing-register-20261209/r51-timing-evidence.json>)

## R51 offline follow-up — installed, physical validation pending

Host e244e3d is installed and read back; native a1b5ab6 (0.317/build318) is
unchanged. The supervisor RPC request/reply delivery allowance is now 5 s,
replacing 400 ms. The child still receives the original serial dispatch and
authority deadlines; no timeout retries a command. This is a delivery allowance,
not permission to issue a physical command five seconds late. The new premise
is R51's roughly 525 ms diagnostic interval around a 400 ms RPC timeout; it does
not establish which component delayed the reply or prove a live fix.

Passive optical evidence can now be archived after successful controller closure
and producer quiescence when a matching raw OFF receipt exists but the shutdown
gate rejected it. Those records explicitly say `full_off_verified=false` and
`archived_after_controller_close=true`; archival never upgrades shutdown authority.
The existing receiver timing trace is enabled in the selected launcher. This
preserves evidence for the unseen-dot investigation; it does not resolve visibility.

Nine focused offline methods passed, including delayed reply without command
retry/deadline extension and failed-OFF archival retaining its failed status.
All 63 protected paths were checked before installation. After installation,
61 remained byte-exact; only the authorized selector and launcher changed. Game,
calibration, clocks and native app remained exact. App/driver were closed, the
serial device absent and both cables confirmed disconnected. No app/camera or
hardware run occurred during that offline installation step. R52/R53 subsequently exercised this installation as recorded above;
a complete physical move cycle remains open.

[Offline qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/r51-repair-20261209/qualification.json>) · [Installed readback](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/r51-repair-release-20261209/install-receipt.json>)

## How to use this register

Start with the symptom index below, then find the stable T ID. The current-value
column distinguishes age, wait, dwell, cadence, whole-operation budget and
source-to-source gap. These are different clocks: an upper bound usually adds no
mandatory delay; a minimum dwell does. Age is charged from the original source,
not analysis completion or status receipt. A new request does not renew old pixels,
pose evidence, geometry sources or the illumination episode.

Host values are selected at process start from a frozen profile. Defaults alone
do not establish the installed value. Native/controller values are compiled;
changing a host JSON cannot alter them. The [full893-setting catalog](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/RuntimeLimits.md>) also covers non-temporal constraints. The
[structured register](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/timing-register-20261209/TimingRegister.json>) stores sources and original assessments.

## Symptom and restoration index

| Symptom / problem originally addressed | Relevant rules | What would justify changing or restoring a tighter rule |
| --- | --- | --- |
| Dot absent or disappears; distinguish visible-output evidence from computation/status delivery | T21,T30,T33,T38,T55,T66,T71,T77 | Identify the first refusing clock. Tighten only if delayed measured results/status cause a demonstrated wrong decision; processing latency alone is insufficient. |
| Board or camera moved while a saved estimate was reused | T03,T27,T32,T33,T41 | Prefer observed scope/geometry change. Restore periodic expiry only if current change detection demonstrably misses meaningful drift, with a measured interval. |
| Hand enters, camera freezes, or producer/driver disappears | T04,T09,T18,T22,T25,T28,T29,T43,T48,T49,T63,T64 | Measure missed hazards and actual output-off latency separately from CPU time. Retain original capture/lease/controller identity; set a justified response budget. |
| Wrong stone/move accepted, clocks or history changed incorrectly | T05–T17,T26,T67–T69 | Use actual false acceptance, ambiguity and hand/laser contamination evidence. Restore a minimum witness/gap rule only where it prevents the observed error. |
| Startup stops despite measurable progress | T23,T24,T41,T55,T66,T76 | Compare stage origins and measured progress; outer app and inner firmware clocks do not start together. Distinguish wait-for-new-frame from allowed age of that frame. |
| OFF/motion write fails or command delivery is ambiguous | T42,T44–T49,T71–T73 | Determine before-write/partial-write/complete-write/late-return and supervisor-RPC stage first. Move non-validation work outside dispatch; do not infer an unsent command merely from a timeout. |
| Motors creep, heat, lose bus or fail to settle | T35,T37,T47–T54 | Use encoder, thermal, ACK/bus and observed physical behavior. These compiled bounds are independent of app-copy latency; exact constants still need evidence. |
| Operation loops forever or accumulates too much work | T02,T20,T34,T39,T58–T61,T69,T70,T73,T76 | Measure lack of progress/work. The coordinator preserves the ledger through retained DARK and starts a fresh attempt after verified full OFF; subordinate consumers do not add competing reset/veto rules. |
| UI warnings, audio, diagnostics or capture cadence feel slow | T01,T11,T14–T17,T62,T65,T70,T74,T75 | Tune presentation/throughput against usefulness and cost. These generally should not revoke physical authority. |

## Changed, disabled and relocated rules

| Rule | Previous behavior | Current source / disposition | Evidence and reintroduction condition |
| --- | --- | --- | --- |
| T30/T38 optical result | 600 ms; later4 s in some consumers |5 s processed-result policy; original source clocks preserved | R47 legitimate1.0–1.3 s work was rejected. Tighten after measured stale-result errors and latency evidence. |
| T21 native status copy |750 ms including delivery delay | Shared5 s consumer allowance; actual host/controller 750 ms remains | R50 consumed age878.633 ms at18°C triggered expiry. Status-delay cause remains unknown; no physical fix claimed. |
| T33 geometry certificate |10/4 s historically, then 30/24 s, both renewing around6 s | Main expiry disabled (0→infinity); installed repair removes separate 30 s surface expiry too | Age alone does not prove movement. Current-frame consistency remains; restore only for demonstrated undetected drift. |
| T42 OFF bookkeeping | Held-position retirement consumed100 ms serial validator window | Retirement before writer; actual validation budget stays100 ms | Original 160.785 ms no-byte failure reproduced with mocks; corrected validation passed in R51. R51 later failed supervisor dispatch; physical full OFF remains unverified. |
| T42 RPC delivery | Hardcoded 400 ms parent request/reply deadline | Installed 5 s; original child dispatch/authority deadlines and no-retry unchanged; physical validation pending | R51 ~525 ms observed interval is a new allowance premise, not a proved latency cause. Restore/tighten only against measured reply delay and wrong/stale-command outcomes. |
| T27 typed authority expiry | Planned camera/permit expiry could leave a terminal serial state despite verified OFF | Installed/offline-tested scoped recovery through existing native path; no timing increase; physical recovery pending | R53 zero-byte camera-derived expiry is the new premise. Reject old scope, stale OFF/status and independent faults; physical recovery remains unvalidated. |
| T27/T39 attempt ownership | Retired-target/fresh-intent and first-attempt-only checks could veto a coordinator retry | Implemented/offline-tested single coordinator decision: fresh attempt after full OFF, original ledger through retained DARK; installed/readback verified, physical pending | User explicitly requested removal of competing lifecycle rules. Eight focused fixtures pass; numeric bounds and independent refusal conditions stay unchanged. |
| T55 preflight wait |600 ms to obtain next frame |5 s controller-closed wait; admitted image still≤600 ms old | Waiting for a new source is distinct from accepting an old source. Restore shorter wait only for a measured startup problem it solves. |
| T71 companion OFF copy | External helper repeated750 ms app predicate | Shared5 s read-only consumer constant | Found in active initiation code outside production-file census; one focused boundary check passed. |
| T77 saved measurements | Four independent600 ms gates |5 s capture-to-observation processing | Wider audit and boundary/provenance refusals pass; original measurements are not retimestamped. |
| T40 usable aim |0.20-cell precision used to block ordinary indication | Ordinary-play1-cell bound; precision refinement deferred | Spatial rule included because it caused repeated correction/timeouts; unchanged uncertainty must still fit the selected bound. |

The preceding implementation/test results are linked in the [December 9 timing
audit](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/timing-audit-20261209/Result.md>). This register itself changes no runtime code and proves no physical response.

## Current rule register — original IDs

Values below reconcile the current source and selected profile. The previous/current comparison records what changed in the
December 9 timing patch; other rows retain their stated policy. Current source links intentionally omit historical line
numbers. Original proposals remain in the historical audit; “retained” does not
mean the exact number was physically derived or should never change.

| ID | Current values / clock role | Problem addressed | Disposition / source |
| --- | --- | --- | --- |
| T01 | 100 ms laser/urgent-clock cadence; otherwise 200 ms; urgent clock threshold 5 s | Controls compute demand. Missed cadence slots are skipped, not queued. | Retained; exact numerical derivation not established. [CameraProcessingCadence.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/CameraProcessingCadence.swift>) |
| T02 | One in-flight safety task plus newest pending replacement; latest-only publication (queue bound, not a duration) | Bounds backlog; UI/main-thread stall can still delay delivery. | Retained; exact numerical derivation not established. [CameraCapture.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/CameraCapture.swift>) · [CameraAnalysisPipeline.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/CameraAnalysisPipeline.swift>) · [PhysicalLaserFrameBroker.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/PhysicalLaserFrameBroker.swift>) |
| T03 | Original capture presentation time; explicit callback fallback; no completion-time renewal | Prevents making an old image appear fresh. | Retained; exact numerical derivation not established. [CameraFrameTimestamp.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/CameraFrameTimestamp.swift>) |
| T04 | Startup 8 s; stale stream 5 s; restart envelope 9 s; scheduled restart 750 ms; health poll 1 s; healthy reset 30 s; 2 retries | Camera reconnect UX, not laser safety. Laser expires much sooner through separate freshness guards. | Retained; exact numerical derivation not established. [CameraHealth.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/CameraHealth.swift>) · [CameraCapture.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/CameraCapture.swift>) |
| T05 | Recognition frame <1.5 s; AI observation gap >600 ms resets its streak | Rejects stale/unknown board observation; gap disallows treating disjoint observations as continuous. | Retained; exact numerical derivation not established. [PhysicalAI.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/PhysicalAI.swift>) |
| T06 | At least 3 frames spanning 450 ms; independent appearance/centering paths use this too | Debounces one-frame errors; changed/ambiguous board resets witnesses. | Retained; exact numerical derivation not established. [PhysicalAI.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/PhysicalAI.swift>) |
| T07 | Generally 5 frames /800 ms; observation age 1.5 s. Several review/capture/resume streaks also reset after 500 ms (T68) | Stronger history/clock evidence and multi-stone cleanup. | Retained; exact numerical derivation not established. [GameRecorder.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/GameRecorder.swift>) |
| T08 | Capture candidate 3 frames /400 ms; completed-view gap 500 ms (T68) | Verifies captures before history/clock changes. | Retained; exact numerical derivation not established. [GameRecorder.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/GameRecorder.swift>) |
| T09 | Hand tracker reset after 650 ms gap; motion history 600 ms; clear outline uses 2 frames | Avoids extrapolating a lost hand indefinitely. Reset yields unknown/reinitialization, not clearance. | Retained; exact numerical derivation not established. [HandOutlineTracker.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/HandOutlineTracker.swift>) · [HandMotionTiming.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/HandMotionTiming.swift>) |
| T10 | Background reference at least 500 ms old, retained at most 800 ms | Avoids learning the entering hand as background. | Retained; exact numerical derivation not established. [HandOutlineTracker.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/HandOutlineTracker.swift>) |
| T11 | Hand-disagreement notice after 5 s and 10 samples | Diagnostics only; never clears obstruction by waiting. | Retained; exact numerical derivation not established. [HandOutlineTracker.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/HandOutlineTracker.swift>) |
| T12 | Outline fit 15–500 ms; extrapolation at most 250 ms; error <200 ms. Other pose crossing horizon 400 ms | Estimates clock hand-exit time, not permission to illuminate. | Retained; exact numerical derivation not established. [HandOutlineTiming.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/HandOutlineTiming.swift>) · [HandMotionTiming.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/HandMotionTiming.swift>) |
| T13 | 900 ms failure accumulation OR 3 failures over600 ms; reset after1.5 s gap | Debounces persistent alignment failure. | Retained; exact numerical derivation not established. [BoardAlignmentGate.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/BoardAlignmentGate.swift>) |
| T14 | 5 clear frames /1 s; gap reset1.5 s | UI recovery acknowledgement. | Retained; exact numerical derivation not established. [BoardViewRecoveryFeedback.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/BoardViewRecoveryFeedback.swift>) |
| T15 | Established-stone rescan500 ms; possible-shift duration500 ms; appearance proposal3 frames /1 s | Reduces recognition work on unchanged stones. | Retained; exact numerical derivation not established. [EstablishedStoneTracker.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/EstablishedStoneTracker.swift>) |
| T16 | Checking help after3 fresh frames /3 s; update no faster than1 Hz | Explains indefinite checking; does not fix/reset recognition. | Retained; exact numerical derivation not established. [PhysicalAICheckingProgress.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/PhysicalAICheckingProgress.swift>) |
| T17 | Conflict attention3 s; settling10 s; unresolved deferral12 s; blocked-view alert5 samples /10 s. These are presentation/retention thresholds | Escalates uncertainty without inventing moves. | Retained; exact numerical derivation not established. [GameRecorder.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/GameRecorder.swift>) |
| T18 | Native tick200 ms; original request lease600 ms; host accepts lease length at most700 ms | Revokes authority if producer stops; stale request latches cancelled revision/full OFF. | Retained; exact numerical derivation not established. [PhysicalGuidanceCoordinator.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/PhysicalGuidanceCoordinator.swift>) · [bridge_lease.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_lease.py>) |
| T19 | Coordinator active poll 20 ms, idle100 ms; file retry40 ms; lease watchdog20 ms (old table conflated these loops) | Timely receipt/expiry; watchdog independent of optical worker. | Corrected documentation: loop roles were conflated. [bridge_runtime.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_runtime.py>) · [bridge_lease.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_lease.py>) |
| T20 | One pending request; separate I/O queues; no timestamp renewal when dequeued | Prevents file IO blocking main thread and old requests accumulating. | Retained; exact numerical derivation not established. [LatestFileExchange.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/LatestFileExchange.swift>) |
| T21 | Current installed: shared 5 s app-consumed status (formerly750 ms); actual host/firmware750 ms remains T48 | Rejects lost driver/thermal reports; can latch motor fault/pause. | Implemented/offline-tested/installed; physical acceptance pending. [PhysicalGuidanceCoordinator.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/PhysicalGuidanceCoordinator.swift>) |
| T22 | Native clear/empty frame <1.5 s; motor-admission/current recovery camera <700 ms | Allows native intent; host independently insists on newer600 ms evidence. | Retained; exact numerical derivation not established. [PhysicalGuidanceCoordinator.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/PhysicalGuidanceCoordinator.swift>) |
| T23 | Native coordination 12 s, up to 16 s with qualifying dark monitor progress. Firmware GA engagement 12 s. Host GA reply wait 14 s for delivery margin. Native monitor copy freshness 5 s. Each fresh attempt after full OFF still needs admission | Bounds incomplete motor admission at each layer. An earlier camera or serial permit revocation can end the attempt before the reply wait | Existing16 s progress grace; installed 5 s monitor-copy allowance. [PhysicalMotorAdmission.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/PhysicalMotorAdmission.swift>) · [bridge_gameplay.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_gameplay.py>) |
| T24 | Native transition/link-loss3 s; host hand-standby handoff/dark-state confirmation2 s | Bounds quiescence and actual stationary dark state; failure can latch/pause. | Retained; exact numerical derivation not established. [PhysicalMotorAdmission.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/PhysicalMotorAdmission.swift>) · [bridge_gameplay.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_gameplay.py>) |
| T25 | Recovery3 clear frames /450 ms; witness lifetime500 ms; inter-witness gap600 ms; source must follow authenticated OFF | Prevents immediate relight on same stale/obstructed evidence. | Retained; exact numerical derivation not established. [PhysicalGuidanceRecovery.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/PhysicalGuidanceRecovery.swift>) · [PhysicalGuidanceCoordinator.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/PhysicalGuidanceCoordinator.swift>) |
| T26 | Post-OFF camera capture at least300 ms after receipt; callback source needs a measured flush bound at least300 ms | Avoids interpreting laser-lit buffered exposure as stone. | Retained; exact numerical derivation not established. [PhysicalGuidanceCoordinator.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/PhysicalGuidanceCoordinator.swift>) |
| T27 | Exact typed camera or serial permit expiry selects scoped recovery. Retained DARK has a fixed 1.5 s camera recovery window; later request revisions cannot renew it. Confirmed full OFF retires the former attempt and fresh evidence may admit a fresh point | Preserves a verified warm hold briefly while requiring causal full OFF and fresh scope when that hold cannot be retained | Recovery successor implemented/offline-tested/installed; physical recovery pending. Preserve exact typed expiry and explicit independent faults. [bridge_errors.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_errors.py>) · [bridge_runtime.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_runtime.py>) |
| T28 | Host original capture/arrival/capture-wall/publication ages at most600 ms | Ensures a fresh source and rejects future/inconsistent timestamps. | Retained; exact numerical derivation not established. [bridge_frames.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_frames.py>) |
| T29 | Cached gameplay safety at most 600 ms. Early camera standby reserves 140 ms within that maximum at the R62 settings: 100 ms serial dispatch + 20 ms child poll + 20 ms coordinator poll | Allows a dark standby write while the existing permit remains valid. The advance reservation grants neither output authority nor extra camera age | Retained; exact numerical derivation not established. [bridge_gameplay.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_gameplay.py>) |
| T30 | 5 s processed optical/adequate age and repaired anchor/learning/endpoint copies installed, using original evidence clocks | Bounds use of a completed optical result. Live hand and camera evidence retain the independent 600 ms host freshness rules in T28 and T29 | All listed5 s consumers installed. [bridge_feedback.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_feedback.py>) · [bridge_optical_geometry.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_optical_geometry.py>) |
| T31 | Source modes:1 single-frame,2→5→7 early,5→7 baseline; selected binding chooses mode. Each batch wait5 s; frame count is not frame-age allowance | Suppresses noise/glare, requires newest frame support; registration failure is fatal. | Retained; exact numerical derivation not established. [bridge_hardware.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_hardware.py>) |
| T32 | 3 original dark source frames; preserve oldest-source provenance even with time-only expiry disabled | Robust baseline and causal age, but fitting time consumes certificate life. | Retained; exact numerical derivation not established. [bridge_optical_geometry.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_optical_geometry.py>) |
| T33 | Current installed geometry age0 (disabled/infinity); refresh reserve24 s inactive; independent learning-surface expiry also0 (formerly30 s) | Bounds continued trust; original behavior regularly darkened beam. | Main and secondary expiry disabled installed. [bridge_optical_geometry.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_optical_geometry.py>) |
| T34 | Lit supplemental proof100 ms; correspondence repair100 ms and32 attempts | Bounds extra work inside tight result window; optional proof failure falls back dark, ordinary geometry failure remains fatal. | Retained; exact numerical derivation not established. [bridge_lit_geometry.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_lit_geometry.py>) · [bridge_correspondence.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_correspondence.py>) |
| T35 | Host illumination55 s; reserve2 s means renewal near53 s; firmware SWEEP60 s. Separate from geometry expiry | Host margin before firmware’s actual continuous-sweep cap; geometry renewal does not reset light origin. | Retained; exact numerical derivation not established. [bridge_feedback.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_feedback.py>) |
| T36 | DARK reply3 s; post-dark source delay300 ms | Confirms dark transition and camera drain. | Retained; exact numerical derivation not established. [bridge_feedback.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_feedback.py>) |
| T37 | Prelight causal pose wait 2 s; original motor evidence age750 ms | Confirms actual pose after PREPARE. | Retained; exact numerical derivation not established. [bridge_feedback.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_feedback.py>) |
| T38 | Post-image proof uses original image/pose causality; optical result5 s; actual motor evidence750 ms; recovery poll5 ms | Proves stationary measured pose; old SETTLED is insufficient. | Five-second optical contract installed. [bridge_feedback.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_feedback.py>) |
| T39 | Target work150 s /25 plans; GOTO10 s, fine command11 s. Other light/evidence deadlines still compose. Installed lifecycle successor: original ledger survives retained DARK; verified full OFF starts a fresh attempt at the coordinator | Finite supervision, not desired play speed. | Retained; exact numerical derivation not established. [bridge_feedback.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_feedback.py>) |
| T40 | Ordinary-play usable indication1 intersection spacing; precision mode0.20 cell. Spatial criterion with timing consequences; not a time limit | A spatial threshold causes a temporal consequence: stop rather than correct. | Usable ordinary indication installed; precision deferred. [bridge_feedback.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_feedback.py>) |
| T41 | Prepared-slot wait4 s; alignment-cache eligibility10 s; idle/background poll100 ms | Overlaps dark registration with AI thinking. | Retained; exact numerical derivation not established. [bridge_hardware.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_hardware.py>) · [bridge_alignment.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_alignment.py>) · [bridge_runtime.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_runtime.py>) |
| T42 | Serial validation/dispatch100 ms; writable slices10 ms. Current installed supervisor RPC 5 s (R51 used 400 ms), child deadlines unchanged; startup 4 s/close 2 s/receiver join 1 s/process wait 2 s; child terminal close-receipt 200 ms and loop poll 20 ms. Guarded complete thermal ACK return200 ms (T72). Held-position retirement is outside validation | A hard transport fault may occur after bytes were already sent. | Bookkeeping fix installed;100 ms real writer retained. R51 validation passed but supervisor RPC timed out. e244e3d installs 5 s delivery allowance; physical validation pending. [point_session.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/point_session.py>) · [process_controller.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/process_controller.py>) · [serial_supervisor.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/serial_supervisor.py>) |
| T43 | Host heartbeat80 ms; receiver select20 ms; firmware heartbeat expiry400 ms | Hardware stops after host loss; receiver/GIL/writer contention can affect cadence. | Retained; exact numerical derivation not established. [point_session.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/point_session.py>) |
| T44 | DTR startup150 ms; STATUS2 s; generic command10 s; fine move11 s | Startup and bounded reply handling. | Retained; exact numerical derivation not established. [point_session.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/point_session.py>) |
| T45 | Full OFF confirmation2 s; polls20 ms; freshness/identity still independently checked | Timeout means OFF unconfirmed, not proof the beam remains on. | Retained; exact numerical derivation not established. [bridge_off.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_off.py>) |
| T46 | Dynamixel register transaction maximum30 ms | Bounds bus transactions; missing/invalid reply faults. | Retained; exact numerical derivation not established.  |
| T47 | Motor watchdog register98=10 units (200 ms in source); actual poseFresh200 ms | Bus-loss protection and current pose authority. | Retained; exact numerical derivation not established.  |
| T48 | Thermal service100 ms when eligible; actual controller/host sample freshness750 ms (not the app delivery allowance) | Fresh position, torque, current, voltage and temperature, not temperature alone. | Retained; exact numerical derivation not established. [bridge_thermal.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_thermal.py>) |
| T49 | Firmware ACK freshness1500 ms; host bootstrap12 s, thereafter original complete-pair750 ms | Checks that the host consumes actual telemetry. | Retained; exact numerical derivation not established. [bridge_thermal.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_thermal.py>) |
| T50 | Sustained speed fault120 ms; idle monitor30 ms | Distinguishes transient encoder noise from ongoing movement. | Retained; exact numerical derivation not established.  |
| T51 | Initial hold quiet fast300 ms /legacy2 s; overall hold-settle8 s | Gameplay cold admission begins with legacy stationary/hold, then enables fast mode. | Retained; exact numerical derivation not established.  |
| T52 | Axis stable fast/bench150 ms /corner300 ms /legacy2 s; operation8 s; fine deadband minimum300 ms; paired move settle150 ms | Control-profile settling rather than host prediction accuracy. | Retained; exact numerical derivation not established.  |
| T53 | Cooling below40°C for30 s; reheating resets dwell; temperature thresholds are separate checks | Hysteresis while motors are released; warm and trip thresholds are separate. | Retained; exact numerical derivation not established.  |
| T54 | Legacy arm20 s /dual session120 s; SPOT250 ms /PEEK4 s /AIM10 s /SWEEP60 s; gameplay protocol time range99,999,999 ms; MARK/TRACK sentinel modes are not finite durations | Mode-specific contracts; current gameplay uses supervised v44/SWEEP. | Retained; exact numerical derivation not established.  |
| T55 | Baseline preflight3 frames; explicitly selected minimal preflight1. Current installed wait5 s (formerly600 ms). Actual admitted frame age stays600 ms | Revalidates without opening the controller. | Five-second new-frame wait installed. [launch_reviewed_feedback.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/Tools/launch_reviewed_feedback.py>) |
| T56 | Calibration permit cache250 ms; specific saved experiments250–500 ms. Camera default600 ms; explicit experiment up to10 s. Lease600 ms | Commissioning supervisor, not the current gameplay cache. | Retained; exact numerical derivation not established. [commission_gameplay_dark.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/Tools/commission_gameplay_dark.py>) · [commission_gameplay_calibration.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/Tools/commission_gameplay_calibration.py>) |
| T57 | Calibration analysis3 s; analysis lifetime5 s; fresh proof2 s; final ticket150 ms | Stage-specific finite authority; overrun pauses. | Retained; exact numerical derivation not established. [commission_gameplay_calibration.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/Tools/commission_gameplay_calibration.py>) |
| T58 | Calibration default run600 s; normal60–900 s; explicit experiment up to7200 s; target120 s default, explicit experimental disable supported | Attended experiment bounds, not precision requirements. | Retained; exact numerical derivation not established. [commission_gameplay_calibration.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/Tools/commission_gameplay_calibration.py>) |
| T59 | Calibration recovery OFF/fresh-frame waits10 s in coordinator; poll250 ms, terminate10 s, kill5 s. Tool-local fresh-dark wait3 s is a different callsite | Bounded continuation and shutdown. | Retained; exact numerical derivation not established. [commission_gameplay_calibration.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/Tools/commission_gameplay_calibration.py>) · [calibration_recovery_coordinator.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/calibration_recovery_coordinator.py>) |
| T60 | Dark commissioning protocol hold10 s/resume2 s/total40 s, bounded options15/5/45 s; test protocol only | Specific smoke-test protocol. | Retained; exact numerical derivation not established. [commission_gameplay_dark.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/Tools/commission_gameplay_dark.py>) |
| T61 | AI search90 s; poll 20 ms warm /200 ms owned temporary worker. Startup180 s is separate (T76) | Engine completion/recovery, not optical permission. | Retained; exact numerical derivation not established. [PhysicalAI.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/PhysicalAI.swift>) |
| T62 | Clock UI500 ms; tones45/70/300 ms; speech fallback1.5 s; diagnostic default4 s before/5 s after; trace flush1 s. UI values do not grant output authority | Presentation and retention, not movement authority. | Retained; exact numerical derivation not established. [PhysicalAIClockView.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/PhysicalAIClockView.swift>) · [LocalClockAudio.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/LocalClockAudio.swift>) · [DiagnosticSettings.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/DiagnosticSettings.swift>) · [AIRecognitionTrace.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/AIRecognitionTrace.swift>) |
| T63 | Repeated-content health4 repeats /1.5 s; severe blur3 frames /800 ms; assessment gap2 s | Detects frozen/placeholder content despite advancing timestamps; triggers reconnect. | Retained; exact numerical derivation not established. [CameraFeedHealth.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/CameraFeedHealth.swift>) |

## Newly included or previously incomplete entries

These are actual values found in current source, not proposals to remove them.
“Missing” names the earlier inventory that omitted the rule; some values were in
one old inventory but missing from the reasoned63-rule list. New IDs continue the
same stable sequence rather than renumbering history.

| ID / rule | Current values | Purpose / failure to watch | Earlier omission / current source |
| --- | --- | --- | --- |
| T64 Capture-side safety submission | 200 ms original-capture age maximum in CameraSafetyLane and analysis pipeline | Drops old submissions before live hand/scene analysis. Distinct from600 ms host freshness and5 s completed optical results. Tight value could discard useful input under scheduler delay; measure skipped submissions before changing. | Capture-side callsite absent from old native temporal census; pipeline limit existed in December 2 inventory. [CameraSafetyLane.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/CameraSafetyLane.swift>) · [CameraAnalysisPipeline.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/CameraAnalysisPipeline.swift>) |
| T65 Host camera frame rates | capture_aim.camera_fps30; camera_output_fps2; light_latency_probe.camera_fps15 (exact profile values in appendix) | Controls capture/encoding/probe cadence; throughput cost and timing resolution, not stale-evidence permission. | Three fps settings omitted from305-entry duration-only timing subset; present in full host catalog. [capture_aim.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/capture_aim.py>) · [light_latency_probe.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/light_latency_probe.py>) |
| T66 Initial geometry acquisition | 6 s work deadline | Bounds initial dark computation while waiting for a usable geometry result. This is still active despite disabled certificate AGE; elapsed-work evidence distinguishes it from a moved board. | Missing as a separate rule in63-row reasoned audit. [bridge_feedback.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_feedback.py>) |
| T67 Occupied-reference witness and refresh | 3 frames/400 ms corroboration;8 frames/1.4 s challenged evidence;8 frames/2 s stable;10 s refresh;600 ms continuity gap | Prevents single-frame appearance changes from replacing learned stone references; stable references need not expire simply because a refresh is due. | December 2 grouped inventory omitted400 ms corroboration and some distinct witness roles. [OccupiedReference.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/OccupiedReference.swift>) |
| T68 Recorder sub-streak gaps | 500 ms review-camera, capture-clear, completed-capture and retained-turn-resume gaps | Resets only the relevant observation streak. The original table emphasized1.5 s overall frame age and did not list these tighter sub-streak gaps. | Absent from63-row table; do not equate overall frame freshness with every streak gap. [GameRecorder.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/GameRecorder.swift>) |
| T69 Move-history evidence spacing | 12 s/64 frames retained;2 witnesses spanning150 ms in several historical move/capture checks; revision5 frames/800 ms with600 ms gap | Bounds retained evidence and asks for independent witnesses before revising game history. These are recognition/history policies, not live laser limits. | Retention existed in December 2 inventory;150 ms witness and600 ms revision rules were not separately cataloged. [MoveObservationHistory.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/MoveObservationHistory.swift>) |
| T70 Incident recording and exit | Configured duration1–600 s;100 ms polling;5 s exit fallback | Bounds a requested incident recording and exit coordination. No camera record is collected merely by listing these values. | Entire file absent from old native temporal census. [IncidentCameraRecording.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/IncidentCameraRecording.swift>) |
| T71 Companion full-OFF consumer | 750 ms → shared 5 s in source 6c03b15; source identity/lease checks retained | External initiation helper had copied the native full-OFF predicate and would otherwise disagree with the new app. One focused boundary check passed. | Active review helper used byR50; excluded from prior390-file production census. [initiation.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/game-initiation-20261208/initiation.py>) |
| T72 Guarded ACK completion | 100 ms dispatch/partial-write budget;200 ms return allowance only after a complete guarded thermal ACK | Avoids treating a completed ACK as undelivered when the OS returns late; never retries uncertain partial/completed commands. This allowance does not apply to OFF. | Added since November 25; described separately inRuntimeTuning but absent from63-row register. [point_session.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/point_session.py>) |
| T73 Shutdown joins and signal polling | Watchdog/worker join 1 s; coordinator join3 s; signal poll100 ms | Bounds software shutdown coordination without letting an unfinished optical worker hold up the output-off request. Join timeout is not proof of hardware OFF. | Host catalog entries not identified as a distinct problem family in old63-row register. [bridge_runtime.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_runtime.py>) · [bridge_lease.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_lease.py>) · [point_session.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/point_session.py>) |
| T74 Timing and calibration UI refresh | MoveTimingPanel3 s refresh; PhysicalCalibrationProgressView500 ms; scoring tick1 s | UI refresh/deferred work only; elapsed values do not grant a motor or light action. | Two UI files absent from old native temporal census; adds classification rather than removing timers. [MoveTimingPanel.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/MoveTimingPanel.swift>) · [PhysicalCalibrationProgressView.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/PhysicalCalibrationProgressView.swift>) · [PhysicalScoring.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/PhysicalScoring.swift>) |
| T75 Diagnostic retention options | Before2/4/6 s (default4); after3/5/8 s (default5);2/5/10 fps (default5) | Controls evidence clip size and sampling. These are configurable recording policies, not the duration of permissible illumination. | Original table gave defaults but omitted selectable ranges/cadence. [DiagnosticSettings.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/DiagnosticSettings.swift>) |
| T76 Engine startup and non-play analysis | KataGo startup180 s/100 ms poll; game-review analysis125 s; scoring120 s per operation | Bounds engine startup/hung jobs. These windows do not extend camera or controller authority. | December 2 inventory contained values; original63-row audit listed only90 s move search. [PhysicalAI.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/PhysicalAI.swift>) · [PhysicalGameReview.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/PhysicalGameReview.swift>) · [PhysicalScoring.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/PhysicalGo/Sources/PhysicalScoring.swift>) |
| T77 Historical measurement consumers | Anchor persistence, sparse anchor binding, sparse learning and stationary endpoint600 ms →5 s now installed; source/pose/causal-OFF provenance retained | Rejects overly old processed measurements without treating analysis completion as a new capture. Future tightening requires evidence of stale-measurement error, not just a delayed computation. | Separate copies omitted from original63-row optical-result rule; found inDecember 9 wider audit. [feedback_anchor_store.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/feedback_anchor_store.py>) · [feedback_sparse_binding.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/feedback_sparse_binding.py>) · [feedback_sparse_learning.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/feedback_sparse_learning.py>) · [feedback_stationary_endpoint.py](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/feedback_stationary_endpoint.py>) |
| T78 Online networking and challenge retention | Connection15 s; heartbeat every10 s with10 s response deadline; retry backoff min(30 s,2^(attempt−1)); paginated retry1 s; OGS auth/scoring15 s, observed-games/metadata12 s; ping25 s, engine pulse10 s, keepalive/handshake2 s, clock display100 ms; deleted-challenge retention45 s/prune5 s | Bounds remote connection/requests and prevents stale challenge resurrection; these are shared online-service/UI rules, not controller deadlines. | Shared services absent from old native-only semantic inventory. [OGSConnectionController.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/SGFPlayerClean/Services/Networking/OGSConnectionController.swift>) · [OGSPaginatedReader.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/SGFPlayerClean/Services/Networking/OGSPaginatedReader.swift>) · [OGSClient.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/SGFPlayerClean/Services/OGSClient.swift>) |
| T79 Shared analysis request limits | KataGo request120 s; hover analysis30 s | Cancels stalled engine analysis requests; distinct from native outer startup/search/review windows. | Shared engine layer absent from old native-only semantic inventory. [KataGoEngine.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/SGFPlayerClean/Services/KataGoEngine.swift>) |
| T80 Shared playback and 3D/UI durations | Playback100 ms–10 s, default500 ms; stone drop200 ms or2 s; display cycle180 s; arrival maximum hold1.5 s, hold1 s, survey7 s, duration12 s, recenter1.1 s; scene tick1/60 s; online banner150/650/1200 ms | Presentation and playback pacing only. Do not mistake virtual camera arrival or UI animation duration for physical camera/laser permission. | Shared presentation models outside old native timing inventory. [SGFPlayerEngine.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/SGFPlayerClean/Models/SGFPlayerEngine.swift>) · [PlayingEnvironment.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/SGFPlayerClean/Models/PlayingEnvironment.swift>) · [SceneManager3D.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/SGFPlayerClean/Models/SceneManager3D.swift>) · [OGSModels.swift](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/optical-age-release-20261209/native-source/SGFPlayerClean/Models/OGSModels.swift>) |

## Coverage and maintenance

The host appendix includes every current literal duration/cadence setting:305
seconds/milliseconds entries plus3 previously omitted fps entries. Its893-setting
parent catalog retains spatial, count, size and protocol checks separately. The
reasoned register preserves all 63 historical IDs and adds 17 newly distinguished
rules. Native/shared-source lexical candidates are a search backstop, not automatically
valid timers: names such as “image” and dimensionless0.75 can produce false hits.
The source/audit receipt states this limitation rather than claiming every numeric
literal is a meaningful time limit. Active companion initiation is now included;
archived review programs remain historical, and future live helpers must be added
when selected for use.

For every changed or removed rule, retain its ID, former value and source,
problem/purpose, actual numerical justification (or “unknown”), first-failure
symptom, change reason, evidence and installed/physical state. Removed rules stay
in the disposition table. Restoration is a new evidence-based choice, not an
automatic return to the old number. A test asserting a constant is not evidence
that the constant is necessary.

When code or the selected profile changes: regenerate `RuntimeLimits.md` and
`runtime-settings-catalog.json` with the existing runtime-settings CLI; refresh
the previous/current values in `RuntimeTimingValues.json/.md`; update the
matching T rows and source census for changed compiled/native/helper code; link
the change receipt. Check references/counts and the changed behavior only. No
full suite, app rebuild or hardware run is needed for documentation-only changes.
The integration checklist remains authoritative for installation/physical state;
the roadmap remains the only ordered implementation queue.
