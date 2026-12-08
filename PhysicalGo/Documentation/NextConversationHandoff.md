# Physical Go conversation handoff

**Read the current checkpoint below first.** It supersedes the historical checkpoints that follow. [ImplementationRoadmap.md](ImplementationRoadmap.md) owns the ordered work queue; [IntegrationChecklist.md](IntegrationChecklist.md) owns installed versions and physical results; [DesignAndDecisionHistory.md](DesignAndDecisionHistory.md) owns decisions and rejection reasons.

Last reconciled December 7, 2026.

## Resume from the current checkpoint

**Latest live result — R16:** host `bbbb350` is installed. R16 saved 1,391 originals with zero omissions and verified authenticated full OFF, serial closure, same-epoch terminal evidence and normal app Quit. PH-04 remains open: the dot visibly cycled, and the observer credited zero qualified indication time. App and controller are closed. The offline follow-up below identifies the DARK trigger and tests the simplified candidate. Complete the pending release checks next; preserve the saved game and elapsed clocks. Current game is `a1c4c66f`, Black 6604.012245290447 / White 54.51870345789939. [R16 reviewed result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/r16-live-20261207/Result.md>).

**Current software and next gate** Candidate `989907c` passed 320 offline tests and independent review. Installed host `bbbb350` remains selected. Saved game `a1c4c66f` retains seven stones and pending White 8 Q17, with paused Black 6604.012245290447 and White 54.51870345789939. The required guarded host-only release checks are pending. Complete them with the existing release tooling before installation and a fresh supervised stationary trial. Review completion metadata for interrupted passive archives before the next live test while retaining the existing bounded shutdown contract. Keep the existing observation credit rules, 750 ms motor-proof limit and PH-04 acceptance criteria.

R16’s two DARK commands followed `post_image_motor_evidence_expired` during surface qualification. The bound post-image motor proofs reached 919.796 ms and 897.465 ms against the existing 750 ms limit. Controller telemetry continued. The replay reproduced both recoveries and kept both 749 ms controls out of recovery. The observer replay reproduced 32 verifying and 57 recovering rows with zero measured seconds. The retained trace does not distinguish the exact qualification guard or the time spent in individual computations. [R16 diagnosis and motor-proof replay](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/r16-dark-analysis-20261207/Diagnosis.md>) · [Observer replay](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/r16-dark-analysis-20261207/observer-replay.json>)

Offline candidate `989907c` reuses branch-invariant transforms and the original PNG hash inside qualification. A private transaction workspace retains one footprint and one center projection and clears both before publication or on exit. The retained R16 endpoint 246 replay preserves the result bytes and all eight provenance checks. For its three consumers, numerical projections decrease from six to two and the local median decreases from 118.077 ms to 55.481 ms. First qualification decreases from 43.707 ms to 36.505 ms. The reconstructed R11 mixed-pair component replay preserves projection bytes and decreases from 595.022 ms to 195.032 ms for three repeated pairs, with incomplete full-frame provenance. Both replay comparisons used matching A/B thread settings. All 320 focused methods passed and 508 source pins matched. Independent review found no blocker and matched 216 output arrays across 72 numerical controls. The failed R16 samples lack complete typed replay inputs. All 37 protected paths matched, host `bbbb350` remains installed and PH-04 remains open. [Surface reuse and recorded-data comparison](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/r16-surface-simplification-20261207/Result.md>) · [Focused qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/r16-surface-simplification-20261207/root-qualification.json>) · [Independent review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/r16-surface-simplification-20261207/IndependentReview.md>) · [Installed-state preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/r16-surface-simplification-20261207/preservation-final.json>)

Offline source `91a51fb` passes the original response recorder to the passive writer after its producer stops mutating it. The retained R16 DARK-context replay reproduces `Unsupported retained payload type: ResponseEvidenceRecorder` on the baseline and renders the expected diagnostic snapshot with the candidate. The production-path regression and 122 existing methods passed in the isolated overlay. The missing final `feedback-observations.json` index is a separate pending export consistent with the existing 0.5-second passive drain. The exact interrupted operation remains unknown. R16’s verified shutdown and original pending archive are preserved. [Response reporting and archive diagnosis](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/r16-diagnostic-boundary-20261207/Diagnosis.md>) · [Retained payload candidate replay](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/r16-diagnostic-boundary-20261207/r16-retained-payload-candidate.json>)

Resume in `/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207` on `codex/indication-simplified-20261207`. The [integration checklist](IntegrationChecklist.md) has the verified installed pair, protected game and physical gates. The [implementation roadmap](ImplementationRoadmap.md) has the work order and scoped dispositions.

```sh
git -C '/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207' status --short --branch
git -C '/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207' rev-parse HEAD
python3 -B /Users/Dave/SGFPlayerClean/PhysicalGo/scripts/capture_storage.py --check-installed
```

R13 completed the 20.137-second observation with 13.629 measured provisional seconds and three held-geometry verification gaps totaling 5.426 seconds. It retained 1,565 originals with zero omissions. Full OFF and serial closure passed with no controller error. The ON and OFF-request brackets use epoch `59E34D05`. Post-OFF writer frame 1563 uses epoch `161166B9`, so the same-epoch terminal evidence check failed. The result is `q17_run_incomplete`, with PH-04 still open. R13 is consumed. [R13 result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/r13-live-20261207/Result.md>) · [R13 shutdown](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-visible-test-20261207-r13/attended/1796685453339677000/automatic-stop.json>)

The previous host `e3954e6` was installed to address the R13 publication delay. The existing OFF publisher now precedes diagnostic archival, the stationary reader uses authentic controller OFF for its same-epoch terminal bracket, and normal owned-app Quit runs pause/save. R13 writer frame 1544 is retained replay evidence. The original R13 outcome remains incomplete. [Exact R13 replay](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/shutdown-handoff-artifacts-20261207/r13-replay/final-replay.json>) · [Exact offline qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/shutdown-handoff-artifacts-20261207/qualification-final.json>) · [Installed verification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-internal-active-package-e3954e6b435e9240bc3111c3b28c907ccea7f198/installed-verification.json>) · [Post-install preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-internal-active-package-e3954e6b435e9240bc3111c3b28c907ccea7f198/post-install-preservation.json>) · [R14 closed preflight](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/shutdown-handoff-artifacts-20261207/r14-preparation/preflight.log>)

R14 is closed and consumed. The original incomplete result records unverified full OFF, verified serial closure and app Quit withheld. The shutdown gate refused `shutdown_not_quiescent` during scheduled DARK recovery. Root separately confirmed full OFF, drained 2,704 originals with zero omissions and completed normal Quit. [Original R14 result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-visible-test-20261207-r14/attended/1796687631021436000/q17-visible-result.json>) · [R14 launcher shutdown](</Users/dave/Library/Application Support/Physical Go/LaserDriverLogs/1796687631021436000/1796687682585433000/launcher-result.json>) · [Separate recorder and app closure](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-indication-live-review-20261207-r14/manual-closure.json>)

After R15, game `82a10000ecdf38a2318fa1392d41a4e5a2d8d974af87f2ffea20049e48d845e1` retains seven stones and pending White 8 Q17. Paused Black is 6545.982378873974 and White is 54.51870345789939. Keep the elapsed time and saved `thermal_telemetry_unavailable` interruption. App and driver are closed, the port is unowned, as recorded in the closed result. [R14 closed preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-indication-live-review-20261207-r14/post-run-closed-preservation.json>) · [Historical capture access](HistoricalCaptureAccess.md)

Guarded installation recorded 37 protected paths. R15 kept the exact game and clock values. R15’s raw receipt records different empty-board reference and app preference file hashes than the closed install receipt. The R16 preflight reconciled the empty-board reference save timestamp and preference key order while retaining their substantive values. [Post-install preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-internal-active-package-bbbb3507b77b575cf173d26945d19d36bf69c655/post-install-preservation.json>) · [Original R15 result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-visible-test-20261207-r15/attended/1796695344139522000/q17-visible-result.json>)

R16 retained seven stones and pending White 8 Q17. The saved game SHA-256 is `a1c4c66f2784448b5c24367568dc8da0d417c0dbacea11097e7bbe25abe86253`. Paused Black is 6604.012245290447 after 58.029866 seconds of natural clock accounting. White remains 54.51870345789939. Closed verification covered 37 paths and confirmed the reference identity, canonical preferences, app and driver exit, and unowned controller port. Available recording space at that readback was 76,766,580,736 bytes.

The PG-W09 PH-02 retrospective and retained-evidence test audit are complete offline. PG-W09 continues under the existing prospective protocol. The legacy observed-recenter differential is complete offline. Saved response algebra and registration matched, and local boundary decisions differed. Current admission remains refused under the existing guard and allowlist. [PG-W09 retrospective](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/pgw09-retrospective-hand-20261207/Result.md>) · [Supplemental retained-evidence audit](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/optional-evidence-audit-20261207/README.md>) · [Completed compatibility differential](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/optional-evidence-audit-20261207/compatibility/DifferentialResult.md>) · [Independent differential review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/optional-evidence-audit-20261207/compatibility/IndependentDifferentialReview.md>)

**Earlier offline follow-up, incorporated into the installed successor.** Source `120187d` checks existing operation authority between DARK-image validations, so cancelled work skips the remaining images. Exact retained R11 replay reduced cancellation rejection from 1.828 to 0.592 seconds, within that replay’s existing one-second join. The 90 geometry and 40 shutdown/preparation tests passed; 26 independent checks overlap. Three optional historical diagnostic expectations reproduce baseline refusals. R14’s exact blocked call remains unknown, and one in-flight computation is still not preemptible. [Cancellation replay and scope](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/shutdown-handoff-20261207/cancellation/Result.md>)

**Installed forced separation.** Guarded host-only installation selected `bbbb3507b77b575cf173d26945d19d36bf69c655`, which has the identical `Firmware` tree qualified at `c3acccb`. The signed native app and controller firmware identities were retained. [Installed verification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-internal-active-package-bbbb3507b77b575cf173d26945d19d36bf69c655/installed-verification.json>) · [Independent release review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/forced-separation-release-preparation-20261207/independent-release-review.json>) [Exact offline qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/forced-separation-20261207/qualification/qualification-final.json>)

R15 ended before opening the controller. The integration owner omitted the runbook’s manual Connect and Keep motors ready controls during the setup wait. The recorder drained 289 camera originals with zero omissions. The app closed with the controller port unowned and the saved game and clocks matched their pre-run values. [Original R15 result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-visible-test-20261207-r15/attended/1796695344139522000/q17-visible-result.json>)

R16 retained 1,391 originals with zero omissions and completed the 20.056-second observation. Independent review verified authenticated full OFF, motor release, serial closure, recorder drain and normal app Quit in the original run. Writer frame 1378 is the first same-epoch original after authenticated OFF, 19.793 ms later. Original camera pixels support Q17 dot appearance, darkness, relight and final darkness. The dot was already dark about 4.34 seconds before the terminal OFF request. The raw observer credited zero seconds of measured indication, an open 19.945-second gap and no qualified target hold. The original result remains `retained_q17_evidence_requires_visible_review` with `physical_acceptance: false`. [Original R16 result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-visible-test-20261207-r16/attended/1796695709464749000/q17-visible-result.json>) · [R16 review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-indication-live-review-20261207-r16/optical-review.json>) · [Independent R16 shutdown review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-indication-live-review-20261207-r16/shutdown-review.md>) · [R16 closed preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-indication-live-review-20261207-r16/post-run-closed-preservation.json>)

Dave approved removal of the December 7 00:10 local Time Machine snapshot. The post-removal measurement found 81,949,208,576 available bytes, above the existing 42 GB recording floor. OS update snapshots and external backups were preserved. [Snapshot removal receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/forced-separation-release-preparation-20261207/snapshot-removal-result.json>) Two generated `RegressionModules` caches were removed during space recovery. Older reports link to original source and compiler receipts inside those caches. Recovery of the exact historical files remains open. Primary source worktrees, signed app, game, recordings and qualification results were retained. [Cache history recovery](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/forced-separation-release-preparation-20261207/cache-history-recovery.md>)

Recovered 1,200 files totaling 92,229,705 bytes to their inventoried paths. One compiler receipt matched its historical whole-file hash. Eight paired receipts were reconstructed from embedded manifests and checked against their manifest hashes and inventoried lengths. The independent copies include 1,181 receipt and source archive members and 12 verified compiler outputs. All three exact dylibs loaded. The six paired runner executables matched their hashes and loader paths. Full historical reruns remain unexecuted. The internal replay launcher still refuses the missing Swift source-info pin. The remaining gaps are three Swift source-info files and the two original R3 receipts, six linked Swift sources and runtime evidence. [Historical cache recovery](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/cache-evidence-recovery-20261207/README.md>) · [Recovery receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/cache-evidence-recovery-20261207/recovery-receipt.json>)

## Historical installed checkpoint — lifecycle simplification

Dave’s requested lifecycle simplification is implemented, offline-qualified and selected in host `0e44223da75afedf1e8748f33532d3bb69ce6d04`. The signed native app remains 0.311 build 312 / `423b678d`; firmware `91d1f4c` and the internal active recording root are unchanged. PG-W12 implementation and historical regression are complete. PG-W03 recorded physical validation is next; R8 remains the latest physical result. [Offline qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/lifecycle-simplification-artifacts-20261207/qualification-final.json>) · [Installed closed verification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-internal-active-package-0e44223da75afedf1e8748f33532d3bb69ce6d04/installed-verification.json>)

The visible runner now owns one cancellation scope; recorder composition uses explicit handoffs instead of temporary module interception; the supervised launcher performs one full preflight after token-bound READY; and one authorized recorder drain retains controller closure even when recorder I/O fails. Both setup probes are bounded, including the required current-control refresh. Manual preflights and independent safety/control loops remain intact. All existing deadlines and recording limits are unchanged. [Simplified process flowchart](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/lifecycle-simplification-20261207/review/lifecycle-simplification-20261207/review/candidate-flowchart.md>)

Qualification passed 191 focused test methods plus seven sealed-binding replay methods, including 21 combined materialized cancellation cases and seven closure-failure cases. Affected suites were rerun after the final closure-result change. Historical R8 remains 201 originals plus one omission, and R5 still refuses stop without causal shutdown evidence. The stopped 4,199-frame journal and sampled originals pass current readers; the previous complete byte-verification is reused for the unchanged native writer. PH-02 still preserves frame 64’s disagreement and frame 65’s first clear result. Three unchanged failing tests against a frozen pre-recorder helper remain documented separately; no all-repository green claim.

The host-only installation retained the exact native app and storage-registry identities. Game, seven stones, pending White 8 Q17, paused clocks, reference, preferences and calibration remain unchanged. App and driver are closed and the controller port is unowned. No camera/app launch, hardware operation, firmware flash or desktop screenshot occurred. Historical recordings and archive provenance are preserved. [Final preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/lifecycle-simplification-artifacts-20261207/final-preservation.json>)

Next prepare fresh installed-pair/PH-02 continuity and camera bindings from the committed lifecycle source, then perform the bounded recorded physical baseline under the existing supervision contract. This offline result does not establish that the original live recorder bottleneck is fixed. Participant-dependent hand work follows the recorded visibility result.

## Historical installed checkpoint — December 7 — internal active recording

The guarded cutover installed signed native `423b678d8d8d10ef8b2ad5b848746a4ede635427` / **0.311 build 312**, host `e4bd83917bd7c5d1e4ea07368341539ef295ca02`, and final manifest `f5dec51459c53934d17963cbfd468a9daf06762e281e14f7f1571e20affb6b77`. Independent closed verification passed. The signed app, host and active registry now match `/Users/Dave/Library/Application Support/Physical Go/ActiveCaptures`, APFS Data UUID `989FC1DD-7626-4264-AA8B-9EC6A3AEFBC9`. The shared resolver matches the tested native bytes (`d404068b`). The previous signed app, host and registry backup are retained for guarded rollback; reactivating that predecessor requires its verified T9 volume. [Installed pair verification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/internal-active-storage-20261206/q17-internal-active-package-e4bd83917bd7c5d1e4ea07368341539ef295ca02/installed-verification.json>)

The seven-minute production-path offline replay retained **4,199/4,199 in-window originals, zero omissions**, all byte-identical. It passed 1,624 production readbacks, maximum post-decode age 0.65164 seconds, and complete internal native/host trace retention. All timed inputs and outputs were internal. The 40 GB grant, 2 GB reserve, 420-second window, 4,201 ceiling, 12 reservations and two encoders remain unchanged. Targeted resolver/build checks and 100 final host checks passed. All 194 compiler inputs and 170 resources match the incumbent. The qualification is synthetic/offline and does not establish live-camera timing. [Internal recorder qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/internal-active-storage-20261206/qualification/internal-recorder-r8kv09qf/qualification-passed.json>)

Game `eb39dc95`, seven stones, pending White 8 Q17, paused Black 6363.4477282078005 / White 54.51870345789939, reference, calibration and firmware `91d1f4c` are unchanged. Of the 25 protected paths, 20 stayed byte-identical and five match the exact planned app/launcher/selector/registry replacements. App and driver are closed, controller port is unowned, and no hardware was opened or firmware flashed. R8 remains the latest physical result (201 originals / one gap before controller opening). No fresh physical authorization or optical/OFF proof is claimed. [Preservation and space](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/internal-active-storage-20261206/root-final-preservation.json>)

Internal free space was 97.23 GB at Dave's requested remeasurement and is **85.93 GB** after retaining the 9.55 GB qualification recording and new installation, about 43.93 GB above the 42 GB admission requirement. T9 retains the verified 49.653 GB historical snapshot. Historical retirement and exact-path restore/replay qualification are complete; use [HistoricalCaptureAccess.md](HistoricalCaptureAccess.md) for missing older local media. The one specifically approved December 6 local Time Machine snapshot was removed; subsequent snapshots were left alone. No automatic archival/deletion worker is selected.

The closed internal qualification recording and run/traces were also copied to T9: 4,227 files / 9.566 GB, with independent source/destination SHA-256, complete inventory and original provenance. The verified archive is `/Volumes/T9/PhysicalGo/Captures/History/InternalQualification-20261207/2e3a4438-d80f-4663-8388-4067363bef6b`; its `recording` subdirectory supports review/replay. Local originals remain retained. [Archive verification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/internal-active-storage-20261206/qualification/published-archive-2e3a4438-d80f-4663-8388-4067363bef6b.json>)

PG-W03's internal storage implementation, offline qualification and installation are complete. Next prepare fresh installed-pair/PH-02 continuity and camera bindings before a separate physical baseline. PG-W12 runtime simplification remains after one recorded ON/OFF baseline; the cheaper-agent flowchart work is complete and retains the original R8 source pins. [R8 process flowcharts](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/process-flowchart-20261206/process-flowchart.md>)

## Historical checkpoint — December 7 — history preserved; internal release qualification

Dave authorized preserving historical access and recovering local space. The verified T9 snapshot retains 19,323 files / 49.653 GB, including original path and link provenance. After fresh source/archive SHA-256 verification and real native replay/restore qualification, 9,469 older single-link media files (28.564 GB logical) were retired locally. Metadata, original directories, existing aliases, recent incidents and files with other hardlinks were retained. The resolver supports direct T9 review/simulation and verified restoration to exact original paths. Access tools and evidence also have a verified T9 backup. [Verified retirement](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/history-retirement-20261206/retirement-result.json>) · [Historical capture access](HistoricalCaptureAccess.md)

Dave separately approved removal of the December 6 23:10:41 local Time Machine restore point. Removal succeeded and its absence was verified; the new December 7 snapshot and macOS update snapshots were left alone. Following that removal and Dave's own cleanup, the December 7 measurement was **97.18 GB immediately free**, about 55.18 GB above the unchanged 40 GB grant plus 2 GB reserve. Logical cleanup totals are not a measurement of reclaimed blocks. [Space measurement](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/history-retirement-20261206/space-recheck-20261207.json>)

The internal-root candidate is implemented and signed, **not installed or physically validated**. Native `423b678d8d8d10ef8b2ad5b848746a4ede635427` / 0.311 build 312 retains all 194 application compiler inputs byte for byte; its build resolver corrects APFS Data-volume identification. The prepared root is `/Users/Dave/Library/Application Support/Physical Go/ActiveCaptures`, UUID `989FC1DD-7626-4264-AA8B-9EC6A3AEFBC9`. Host release preparation `1b9c5f5` passed 99 focused checks; exact signed tuple registration and bounded internal recorder qualification remain in progress. The installed native 0.310 build 311 / host `788f7f1` and active T9 registry remain selected.

All 25 protected files matched again on December 7. Game `eb39dc95`, seven stones, pending White 8 Q17, paused Black 6363.4477282078005 / White 54.51870345789939, calibration/reference and firmware `91d1f4c` remain preserved. No app, camera, controller or desktop screenshot was opened. R8 (201 saved originals / one gap, before controller opening) remains the latest physical result; its exact slow operation remains unresolved. [Fresh preservation check](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/history-retirement-20261206/protected-recheck-20261207.json>)

The cheaper-agent process map is complete: four source-linked diagrams cover wrappers, startup, recorder queues, independent safety loops and shutdown. It identifies duplicate preflights, the second unbounded accessibility probe, nested signal handlers and duplicate flush waits as review targets, not proven causes of R8. PG-W12 runtime simplification remains after one recorded ON/OFF baseline. [Process flowcharts](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/process-flowchart-20261206/process-flowchart.md>)

Next finish the bounded internal recorder workload and exact paired release verification before the guarded cutover and fresh physical preflight. Full-rate recording limits, game/clock authority and independent safety loops remain unchanged.

## Historical checkpoint — December 6 — internal active recording selected

Dave prefers moving real-time data to the internal drive and retaining closed sessions on T9 instead of spending more time proving T9's exact contribution to R8. This new premise selects complete active original recordings, their metadata and live fault archives on internal storage; existing host logs/bridge remain internal. T9 is the review/simulation archive. The coordinated signed app/host/registry change is **specified, not implemented, installed or physically validated**. [Selected local-storage contract](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/r8-offline-recorder-20261206/local-storage-contract.md>)

Current internal free space is approximately 16.9 GB; the unchanged full-rate profile needs 40 GB plus a 2 GB reserve. Dave asked how much historical retirement would recover. The previously verified T9 snapshot covers 49.653 GB / 19,323 files. Current metadata matches every retained original. About 34.724 GB of allocated blocks has all hardlinks within the historical source scope; another 14.969 GB remains linked outside it. Potential free space is about 51.6 GB, subject to APFS snapshots/shared extents and a fresh capacity check. This is a metadata-based estimate, not fresh content verification or deletion authority. Historical readers pin old paths and need verified archive access before retirement. No data was moved or deleted. [Historical space check](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/r8-offline-recorder-20261206/historical-space-check.md>)

All 25 protected paths matched the closed R8 receipt at this work's baseline. Game eb39dc95, seven stones/pending White 8 Q17, paused Black 6363.4477282078005 / White 54.51870345789939, calibration/reference, native 69c7d908 / 0.310 build 311, host 788f7f1, firmware 91d1f4c and the T9 registry remain unchanged. No app, camera or controller launch, screenshot, installation, or new OFF/optical evidence. The first sandboxed storage query lacked DiskManagement access; the authorized read-only retry confirmed the mounted T9 UUID and resolved shared root, so it was not evidence of an absent drive.

R8's exact slow operation remains unresolved. Source review localized its measured span to budget/intent JSON, three volume checks, one capacity probe and two atomic writes; journal/postcommit checks follow. An isolated stage-timing draft is unfinished, untested, uninstalled and excluded from the selected storage change. Further bottleneck isolation is deferred by Dave's preference. Next resolve local capacity and historical reader compatibility, then implement/qualify the coordinated internal-root successor and a bounded offline recorder workload before fresh physical preflight. PG-W12 remains after one verified recorded ON/OFF baseline.

## Historical checkpoint — December 6 — Q17 after R8

Dave returned and confirmed the board, camera and pointer setup were unchanged. He believed the original T9 cable was in use and had no spare port. After closing Elmedia’s T9 video, he safely ejected the drive and reseated both ends of the same cable in the same port. Reconnect verification matched all 25 protected paths. The ordinary camera-only PH-01 session `1796627607871113000` / run `2cc18bfc-533a-4d10-a9bb-4f470b9f8e02` then stopped cleanly with nine saved originals and zero omissions. Root reviewed a clear, aligned seven-stone board. [T9 reconnect verification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/t9-return-inspection-20261206/reconnected-verified.json>) · [Camera-only PH-01 preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/t9-return-inspection-20261206/post-ph01-preservation.json>)

Full-rate R8 session `1796627767651314000` / run `40aa8f51-dad3-4063-9b6f-de371e970dd3` failed after 201 saved originals and one gap. The launcher (PID 72990) exited `-2`; matched phase evidence confirmed the controller never opened. Root verified app and driver absence and an unowned controller port. There was no accepted light or new full-OFF proof. Game `eb39dc95` and paused clocks stayed unchanged. Installed host `788f7f1`, native `69c7d908` / 0.310 build 311, existing firmware `91d1f4c` and the T9 registry remain selected. The closed audit found 23 of 25 protected paths byte-identical. Current reference `c9b08727` changed only in `savedAt` and preferences `5086f44b` only in known JSON key order. Exact paused clocks remain Black 6363.4477282078005 and White 54.51870345789939. [R8 preservation audit](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r8-live-review/closed-preservation.json>) · [R8 closure and result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r8-live-review/result.md>) [Original R8 result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-visible-test-20261206-r8/attended/1796627767651314000/q17-visible-result.json>) · [Bound launcher phase](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-visible-test-20261206-r8/attended/1796627767651314000/launcher-phase.json>) · [R8 trusted closure](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-reconnected-visible-review-20261206-r8/system-closure-checks.json>)

Host evidence checkpoint `15d1dce` preserves the known R8 failure. The four-minute R8 kernel extract contains no T9 reset entries. The recorder diagnosis found about 10 Hz offers, 59–79 ms PNG encodes and 160–232 ms ordered writes across the final 15 saved frames. The queue delay grew from about 714 ms to 2.329 seconds. This is a different observed pattern from R6's single 23-second write stall during USB re-enumeration. The 12-slot queue saturated during the ordered precommit path. The individual slow operation remains unresolved. [Native recorder diagnosis](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r8-live-review/native-recorder-diagnosis.md>)

Use retained source inputs to diagnose actual serial write stages and instrument their timing before another live attempt. No repair or replay has been performed for R8. Avoid rerunning the same live baseline until evidence supports a bounded change. PG-W12 remains after one verified recorded ON/OFF baseline. Its implementation contract is an uncommitted proposal pending implementation. [Draft PG-W12 implementation contract](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/simplification/implementation-contract.md>) Participant-dependent hand recovery and normal play remain open.

## Historical checkpoint — December 6 — Q17 r6 stopped during PH-01

Camera-supervised r6 session `1796611738950127000` / run `18670a65-8153-4f34-acf3-929318a45844` failed PH-01 after saving 68 originals and omitting one. The launcher never started. The controller stayed closed and the session produced no accepted light or new OFF evidence. Root independently verified app and driver absence and an unowned controller port. Game `eb39dc95` and paused clocks were preserved. Independent preservation matched 23 of 25 installation pins byte for byte. Current reference `9b18848f` differs only in `savedAt`, and preferences `77816e0e` differ only in diagnostic JSON key order. [R6 preservation audit](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r6-live-review/closed-preservation.json>) [Original r6 result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-visible-test-20261206-r6/attended/1796611738950127000/q17-visible-result.json>) · [R6 closure checks](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-internal-log-visible-review-20261206-r6/system-closure-checks.json>)

Original 68 encoded in 64.164 ms and then spent 23.372 seconds in ordered T9 commit. System logs recorded USB request aborts, device reset and re-enumeration during the write. The reset initiator remains unidentified. The owner recorded one omission while the writer sidecars reported zero writer omissions and the oldest-original deadline failure. Preserve both counters and reasons. [Native recorder diagnosis](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r6-live-review/native-recorder-diagnosis.md>) · [R6 evidence audit](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r6-live-review/result.md>) Host checkpoint `4a88984` preserves the failed r6 evidence. Read-only topology puts T9 directly on USB root `01000000`, separate from the board camera on `02000000` and controller on `00000000`. The post-reset ownership denial names ChatGPT. The current T9 client list includes ChatGPT, Opera and Dia. The evidence attributes the reset to neither a cable nor an application. [Read-only transport inspection](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r6-live-review/transport-inspection.json>) Further live attempts are on hold while Dave is away. When he returns, inspect the T9 cable and port and follow up on USB client ownership to isolate the transport interruption before another ON/OFF baseline. Leave recorder queue and timeout policies at their existing settings. Earlier qualified mixed-I/O replay establishes zero omissions only under its offline workload. R6 did not exercise the installed shutdown receipt destination with an actual controller. The recorded ON/OFF baseline remains open, followed by PG-W12 and participant-dependent hand work.

### R7 prepared for resumption after the transport hold

The unused r7 bundle has prepared SHA-256 `d62b1b0a6b22d5991ac402c09ec6919a56bc499891a1fe25905bdc847b7e875c`. Read-only preflight passed against the installed pair and approved PH-02 continuity based on the current R6 preservation receipt. The preflight log SHA-256 is `05f9094e7780cdf724e17130c955544cbc1f0b158de94bcbedf0d47106dbb806`. There is no authorization receipt or attended session. Isolate the T9 transport interruption before live use, then recheck current preservation, capture volume, USB identities and live camera. Keep the board, camera and pointer setup in place. [R7 prepared bundle](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-visible-test-20261206-r7/prepared.json>) · [Materialization](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-transport-followup-preparation-20261206-r7/materialization.json>) · [Approved PH-02 compatibility](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-transport-followup-preparation-20261206-r7/approved-ph02-compatibility.json>) · [Current camera binding](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-transport-followup-preparation-20261206-r7/camera-binding.json>) · [Read-only preflight](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-transport-followup-preparation-20261206-r7/preflight.log>) · [Live-run hold](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-transport-followup-preparation-20261206-r7/NOT-READY-FOR-LIVE-RUN.txt>)

## Historical checkpoint — December 6 — Q17 host-only internal-log successor installed

The host-only repair installed `788f7f195753c14d4ce0a358a9bf5364d82a6737`, final manifest `b76f53c22390ff18403888c05853d8df33b612adef82b8eea8438c233b5046f5`. Independent verification confirmed final binding with the existing signed native `69c7d908` / 0.310 build 311 and T9 root. The native app and registry inodes were preserved. Game `eb39dc95`, reference `abea0c`, seven accepted stones, pending White 8 Q17 and paused Black 6363.4477282078005 / White 54.51870345789939 remain preserved. App and driver were closed and port unowned at verification. Fresh r6 preflight and physical ON/OFF remain pending. [Install receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-t9-package-788f7f195753c14d4ce0a358a9bf5364d82a6737/transaction/install-receipt.json>) · [Independent installed verification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-t9-package-788f7f195753c14d4ce0a358a9bf5364d82a6737/installed-verification.json>) · [Post-install preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-t9-package-788f7f195753c14d4ce0a358a9bf5364d82a6737/post-install-preservation.json>)

## Historical checkpoint — December 6 — Q17 r5 recorder loss and missing shutdown receipt

Camera-supervised r5 session `1796609778441067000` / run `6f95cd21-d824-4370-8f46-777df8909565` passed current PH-01 recording and both full launcher preflights. Root observed a clear seven-stone board, fresh matching OFF and Recheck revision 7 before Resume. The controller opened. The recorder then omitted an original and triggered automatic stop. The child could not publish its shutdown receipt because `os.link` returned Errno 45 on ExFAT T9. The raw result retains `full_off_verified=false` and `serial_close_verified=false`. Root independently verified the app and driver closed and the controller port unowned. Physical optical acceptance remains open. [Original r5 result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-visible-test-20261206-r5/attended/1796609778441067000/q17-visible-result.json>) · [Launcher output](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-visible-test-20261206-r5/attended/1796609778441067000/driver-output.log>)

Known failing checkpoint `d87a67a` retains the original r5 evidence. Twenty of 23 protected path hashes match installation. Current game `eb39dc95` preserves the seven stones, move history and pending White 8 Q17. Recheck cleared two historical controller-fault fields and Black advanced naturally by 6.666873 microseconds to 6363.4477282078005 seconds. White remains 54.51870345789939. Reference `abea0c` changed only in `savedAt` and preferences `0ed230` retained their typed values. For a fresh PH-02 binding, use the existing GameGuard with the original and current game hashes and observed clocks. Preserve the current saved bytes. [R5 evidence audit](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r5-live-review/result.md>) · [R5 closed-state preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r5-live-review/closed-preservation.json>) · [PH-02 game continuity contract](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r5-live-review/ph02-game-continuity-contract.md>)

Selected response. Bind authoritative host logs, child OFF receipts and native/host latency traces to the existing internal `bridge.parent/LaserDriverLogs` root. Original camera PNGs and fault archives stay on T9. The actual volume refused the hard-link and exclusive-rename publication operations. Retain the existing atomic no-replace receipt writer and OFF predicate, and verify actual destination write/readback before controller admission. The new observer and root binding are implemented in the candidate. Historical bundles and installed native 0.310 remain unchanged. [Shutdown storage contract](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r5-live-review/shutdown-storage-contract.md>)

In the matched short workload, writing traces on T9 filled the recorder queue after 261 saves and caused one omission. With traces on internal storage, the same workload saved all 600 originals and passed 285 production proofs, with capture age up to 0.315 seconds. The 420-second separated run saved all 4,198 eligible originals, with zero omissions, 1,740 successful production LiveRecording proofs and maximum capture age 0.509 seconds. It retained 196,695 native and 54,536 host trace rows. One proof 6.79 ms after expiry correctly refused, and there were no in-window proof errors. All 4,198 PNGs were byte-identical to their assigned historical inputs. [Mixed-I/O qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r5-live-review/mixed-io-qualification.md>) · [All-image verification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r5-live-review/mixed-full-retained-verification.json>) [Matched short replay](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r5-live-review/mixed-short-replay.json>)

The host implementation binds internal logs and native/host traces independently from T9 recordings, probes the existing atomic no-replace publisher at the actual destination before controller admission, and checks PH-02 game continuity with GameGuard. The host-only installer preserves the installed native app and capture registry inodes. Host `aa3ad72` passed 128 focused checks. Mixed-I/O evidence is committed as `ec7fbdc`. [Focused host qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r5-live-review/shutdown-storage-qualification.json>) Native 0.310 build 311 remains unchanged. Final host `788f7f1` is installed and independently verified with native 0.310 build 311. [Combined qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r5-live-review/qualified-result.json>) [Independent storage review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r5-live-review/independent-storage-review.md>) PG-W12 follows the recorded ON/OFF baseline, before participant-dependent hand recovery and normal play.

## Historical checkpoint — December 6 — qualified Q17 recorder successor installed on T9

Native `69c7d908a4bbcfc3c949fae280287bdda7de4b25` implements the profile-only two-encoder repair with 12 shared reservations and an ordered commit lane. The 420-second replay on actual T9 with concurrent native analysis retained all 4,198 eligible 1920×1080 originals with zero omissions and byte-identical PNGs. All 420 production Python proofs passed, with maximum capture age 0.44484 seconds after decode. Startup offset explains the difference from the nominal 4,200 offers. The 4,201 ceiling was tested separately. Native suites passed 193 checks. Build metadata ran 49 checks with one existing skip. [Production throughput result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r4-writer-review/native-throughput-result.md>) · [Replay evidence index](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r4-writer-review/t9-native-throughput-evidence.json>)

The signed 0.310 build 311 candidate passed strict signature, source, resource and capture-root verification. [Verified signed build](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r4-writer-review/native-build-result.json>) Host `6228396bb36140258863e883ea73c3a414d2f975` and signed native `69c7d908` / 0.310 build 311 are installed and independently verified with manifest `a5b1caf1cbca2dd9af4635cf8a7d5fd5a920db1e36524b3f6c233a584e420ff5` and existing firmware `91d1f4c`. The same T9 registry inode was retained, all 21 protected files verified, and the app and driver are closed with controller port unowned. Fresh r5 preflight and physical ON/OFF remain pending. [Install receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-t9-package-6228396bb36140258863e883ea73c3a414d2f975/transaction/install-receipt.json>) · [Independent installed verification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-t9-package-6228396bb36140258863e883ea73c3a414d2f975/installed-verification.json>) · [Post-install preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-t9-package-6228396bb36140258863e883ea73c3a414d2f975/post-install-preservation.json>)

## Historical checkpoint — December 6 — Q17 r4 stopped during recorder admission

The camera-supervised Q17 r4 session `1796606651459743000` stopped during recorded baseline admission after retaining 97 originals and omitting one. The recorder’s full-rate loss guard failed the run with capacity remaining under its 40 GB grant. Root’s paused camera view showed a clear, aligned board with seven stones. The recorder failed before the launcher started. Root verified app closure and an unowned controller port. This run supplies no light evidence or new commanded OFF receipt. Recorder throughput diagnosis is in progress. [Original r4 result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-visible-test-20261206-r4/attended/1796606651459743000/q17-visible-result.json>)

The recorder was at its 12 in-flight write limit when the next original was offered. It retained 220,226,182 payload bytes. The journal review found a mean occupied-writer interval of 161.6 ms after the camera shifted to 10 Hz. An idle real-1080p replay on T9 saved 180 of 180 originals. The reproduced live queue saturation requires production-load qualification. The PNG filter sweep preserved exact decoded pixels across all 168 variants and yielded no useful speedup. Contract `8807be9` selects two utility-priority lossless encoders for the Q17 full-rate profile, sharing the existing 12 outstanding originals and one ordered commit lane. Production implementation and its fail-first regression are in progress. [Throughput contract](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r4-writer-review/native-throughput-contract.md>) · [Independent encoder review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r4-writer-review/native-throughput-independent-review.md>) Before installation, qualify the actual T9 writer over 420 seconds with independent 10 Hz, 1920×1080 offers and concurrent native analysis. Retain every in-window original with zero omissions and fresh original readback. Expect 4,200 offers at nominal fixed cadence and test the 4,201 ceiling separately.

Game `a566197c`, White 8 Q17 pending and paused clocks (Black 6363.447721540928 / White 54.51870345789939) were preserved. Current reference `4fb2b66b` and preferences `f9322710` reflect only the known `savedAt` and JSON key-order changes. [R4 closed-state audit](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r4-writer-review/closed-preservation.json>)

## Historical checkpoint — December 6 — verified Q17 and T9 recording cutover

Guarded cutover installed host `24de4ff0d1d1adc07cca02f7a2f075065435e926`, signed native `09db80d` / 0.309 build 310 and final manifest `4f4447d834d6b298b39bd9b4bb427c1442ca3ec3a60d445ea3cc3fa96193e4cc` with existing firmware `91d1f4c`. Independent verification passed final binding. The signed capture root and active registry both match `/Volumes/T9/PhysicalGo/Captures` and mounted volume UUID `77F3A7FC-474F-355F-AEBB-B6517A0681D2`. The post-install check confirmed preserved game, reference and paused clocks, with app and driver closed and controller port unowned. [Install receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-t9-package-24de4ff0d1d1adc07cca02f7a2f075065435e926/transaction/install-receipt.json>) · [Independent installed verification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-t9-package-24de4ff0d1d1adc07cca02f7a2f075065435e926/installed-verification.json>) · [Post-install preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-t9-package-24de4ff0d1d1adc07cca02f7a2f075065435e926/post-install-preservation.json>)

Dave authorized root to establish one stationary hands-clear Q17 ON/OFF baseline while he is away. After qualification and fresh installed-pair and storage checks, root can supervise continuously using camera-only frames and the run-specific camera-supervision authorization. Acceptance requires original pixels showing the Q17 dot and its extinction, separate shutdown dispatch, and verified full OFF and serial closure. Hand-extinction, hand recovery and normal play remain participant-dependent after PG-W12. [Camera-supervision contract](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r3-capacity-review/autonomous-visibility-contract.md>)

### R3 recorder exhaustion and closed state

R3 session `1796601367755513000` reached its 1 GB recording limit at 54.252 seconds after retaining 425 original frames. The launcher was interrupted during its first camera preflight, before controller creation. The app and driver closed and the controller port was unowned. The session supplies no new commanded OFF or visible-light evidence. [R3 capacity review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r3-capacity-review/result.md>) · [Original r3 result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r3-capacity-review/r3-q17-visible-result.json>) · [Closed-state preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r3-capacity-review/r3-closed-preservation.json>)

Game `a566197c`, all seven stones, pending White 8 Q17 and paused clocks (Black 6363.447721540928 / White 54.51870345789939) are preserved. Current reference `e9a8ecd1` and preferences `39f869d2` reflect only the known timestamp and JSON key-order differences. [Closed-state preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r3-capacity-review/r3-closed-preservation.json>)

The installed Q17-only full-rate recorder profile allows 420 seconds and 40 GB, capped at 4,201 original images and 9 MB per encoded image, with bounded metadata. Other incident profiles retain the 4 GB maximum. Host recorder-grant and launcher-closure checks landed in `4f58778`, following launcher phase proof `2cd46e7` (42 launcher tests including seven phase tests). Native `09db80d801b584f06c7acaea4f2e7906c9880ecf` is committed and qualified offline. The final 182 checks cover 111 incident, 33 storage, 18 manifest and 20 cleanup cases. Writer stress runs retained 145 and 42 originals with zero omissions, and all 194 compiler inputs passed typecheck. The independent mailbox and all-writer volume-guard findings are closed. [Independent native review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r3-capacity-review/independent-native-review.md>) Host `a4cc85d` qualified camera-supervised operation, the full-rate grant and launcher-phase closure offline. The exact signed native 0.309 tuple is registered in the installed successor. [Independent Python review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r3-capacity-review/independent-python-review.md>) · [Capacity and closure implementation contract](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r3-capacity-review/implementation-contract.md>) · [Launcher phase interface and test scope](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r3-capacity-review/phase-interface.md>)

Dave approved new recordings on T9 and requested consolidating the library there. The verified T9 snapshot is published at `/Volumes/T9/PhysicalGo/Captures/History/20261206-from-internal` with 19,323 files and 49,653,246,103 payload bytes. Independent source and destination SHA-256 comparisons passed. Original paths and external link targets remain in place while legacy reader relocation is unqualified. Source retirement is deferred. [Archive verification receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/t9-migration-artifacts-20261206/archive-verification-receipt.json>) A synthetic native run on the actual T9 volume passed 21 checks, and the production Python reader decoded the stopped run’s PNG bracket. The shared `capture_storage.py` now matches the tested native source, with SHA-256 `513da8dfd658ea243d17595cf0cc0b5531e756fcd9922fae85eb6e1cae639c4d`. The prior resolver compatibility check matched the old 0.308 installation. The app, camera and controller stayed closed during these checks. [Actual T9 synthetic writer result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r3-capacity-review/t9-native-writer-result.json>) · [Shared resolver update](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r3-capacity-review/shared-resolver-update.json>) Cloud work remains deferred. See [ImplementationRoadmap.md](ImplementationRoadmap.md) for the remaining work.

## Historical checkpoint — December 6 — Q17 startup qualified and fresh r3 ready for attendance

Fresh `q17-visible-test-20261206-r3` prepared SHA-256 `3199bcd0b67a6124c5cb1c1caac717e2439e908f78d97ce0b343bd8ef1a17423` passed actual read-only preflight. Obtain Dave’s fresh confirmation that he is watching the board, the setup is unchanged and hands are clear. Root supervises one recorded stationary Q17 indication and commanded full OFF with the existing pose, dark geometry, clearance and measured-dot gates. Review the original ON/OFF frames, Dave’s observation, motor release and serial closure. [Fresh r3 bundle pins](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/startup-retry/fresh-bundle.json>) · [Actual r3 read-only preflight](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/startup-retry/visible-preflight-r3.log>) · [Independent r3 review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/startup-retry/final-independent-review.md>) · [Attended runbook](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/visible/Runbook.md>)

Attended r2 session `1796600133626121000` ended at the accessibility startup probe with SIGTRAP, before the controller opened or the recorder committed a frame. The app closed and the controller port was unowned. Visible ON/OFF remains pending. [Original r2 result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/startup-retry/raw-q17-visible-result.json>) [Camera-only startup and AX review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/startup-retry/result.md>)

The camera-only follow-ups verified app startup, recording of the seven-stone board and both paused setup controls. The fresh app exposes **Keep motors ready during play** after **Connect laser bridge** is checked. The runner repair `c94f3e9` and preservation repair `e1e9cde` are qualified in the fresh bundle. [Camera-only setup run and closure](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/startup-retry/camera-setup-run.log>) · [Setup-control readback](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/startup-retry/paused-setup-controls/setup-result.json>) · [R3 PH-02 predecessor](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/startup-retry/final-ph02-predecessor.json>)

Installed host `85b830d`, signed native `3081b3a` / 0.308 build 309, firmware `91d1f4c` / image `0872c90a` and manifest `42830668974255645f2dd8769f21c9c6b2fa0a6717136e4212cbc98cb1f6a0ee` are verified. Current game `a566197c`, reference `645c211a`, preferences `52fc67ec`, both calibrations and all seven stones remain pinned. White 8 Q17 is pending. Paused clocks are Black 6363.447721540928 and White 54.51870345789939. The latest check verified all 19 current pins, the app and driver closed and the controller port unowned. [Final closed-state verification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/startup-retry/final-closed-preservation.json>)

## Historical checkpoint — December 6 — installed Q17 pair prepared with r2

Host `2bd38fd` admits the archived White 8 Q17 endpoint at frame 2724 and pose (2750, 2178) as a stationary hint for the joint transition from source `17fe9e9`, native 0.304 build 305 and its original firmware to firmware `91d1f4c` / image `0872c90a` and exact signed native `3081b3a` / 0.308 build 309. The archive, original target, controller, calibration port and causal OFF evidence remain pinned. Four full-binding tests, 38 endpoint regressions and 22 simulated production-sketch transition scenarios passed. Independent predicate checks refused 33 identity controls. These counts describe separate test scopes. [Q17 compatibility contract](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/q17-compatibility-contract.md>) · [Independent binding review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/endpoint-independent-review.md>)

PH-02 observation review `9c8c778` accepted obstruction throughout frames 36–63 and stable clear at 65–86. The frozen visual withdrawal at 64 and original `classifier_label_disagreement` remain in the record. The 0.205-second interval between retained frames is consistent with the signed two-view clearance policy. The recorded Boolean does not identify the runtime branch or time the release precisely. Five focused reconciliation tests passed. The additive source receipt supports camera-only observation and closure. The final predecessor receipt binds this observation to the verified installation and the same signed native, camera, reference and game. [Final PH-02 predecessor](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/ph02-final-predecessor.json>) [Additive PH-02 review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/ph02/result.md>) · [Source observation receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/ph02/source-observation-review.json>)

Installed host `85b830d`, signed native `3081b3a` / 0.308 build 309 and existing firmware `91d1f4c` / image `0872c90a`. Workspace production binding passed before promotion and the installer committed final manifest `42830668974255645f2dd8769f21c9c6b2fa0a6717136e4212cbc98cb1f6a0ee`. The earlier failed transaction remains in its original journal. Installation required no reflash or app launch. Independent verification passed final production binding and capture resolution. The app and driver are closed and the controller port is unowned. [Reviewed install plan](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/reviewed-install-plan.json>) · [Install receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-visible-package-20261206/transaction/install-receipt.json>)

Runner source `0891bfb` passed nine wrapper tests and 17 retained incident runner regressions. The first read-only preflight preserved its manifest-size refusal. Runner repair `923ff75` adds a digest-pinned reader for the installed manifest and passed 12 camera-pairing tests. The `q17-visible-test-20261206-r2` bundle passed actual no-run preflight before its attended startup failure. [Manifest reader review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/manifest-reader-review.md>) · [Actual r2 preflight](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/visible-preflight-r2.log>) · [Readiness receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/ready.json>)

Preserve the seven stones, pending White 8 Q17, game `a566197c`, reference `c41c154d`, preferences `b99ad6b7`, calibration and paused clocks (Black 6363.447721540928 / White 54.51870345789939). Ask Dave to confirm the unchanged setup, keep hands clear and observe one stationary hands-clear ON and commanded full OFF. Use current encoder pose, fresh dark geometry, clearance and measured dot. Capture visual evidence and verify beam OFF, motor release and serial closure. All 19 protected files matched. Fresh participant readiness and an attended session remain pending, along with physical visibility and recovery results. [Installed pair verification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/actual-installed-verification.json>) · [Closed-state preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/actual-post-install-preservation.json>) · [Attended runbook](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/visible/Runbook.md>) · [Independent runner review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/visible-independent-review.md>)

## Historical checkpoint — December 6 — bounded visible-light diagnostic audit

Dave prioritizes finding a usable visible ON/OFF test; the conservative one-retained-frame clearance difference should not dominate work unless it affects other behavior. An offline audit found no existing qualified independent light diagnostic for the current seven-stone board: initial-spot-only requires an empty board, dark commissioning forbids light, and recorded occupied-board visibility uses the quarantined paired launcher. No app, camera, serial port or laser was opened for this audit. [Diagnostic route audit](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/recorded-release-20261206/laser-diagnostic-audit.md>)

Next perform the narrow exact old/new firmware and signed-native compatibility review for the existing stationary Q17 route, retaining fresh current pose, dark geometry, board clearance, measured-dot and full-OFF checks. Do not falsify empty-board confirmation, remove stones, use raw ON, rewrite archived evidence or relax identity checks. If compatibility cannot be supported, document the specific missing evidence before selecting a new diagnostic. The raw PH-02 mismatch remains; its acceptance-policy reconciliation is a separate prerequisite for the existing recorded light runner, not a demand to change the detector or repeat the hand test now. No new physical pass, installation or production change occurred.

## Historical checkpoint — December 6 — PH-02 classifier review disagreed at first clear-board frame

The first attempt `1796597495018578000` recorded 189 frames and closed. The manual cue was refused after its 20-second admission window. The synchronized Samantha wrapper **ffa0d3d** then started 0.097 seconds after fresh readiness for session `1796597979197748000`. Its cue receipt owns the action and the child’s `speechExecuted:false` remains part of the original record. Dave replied “done.” The recorder saved 187 frames with zero omissions and closed cleanly with the controller closed throughout. [First attempt receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/recorded-release-20261206/ph02-audible/no-cue-attempt.json>) · [Spoken cue receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/recorded-diagnostic-ph02-audible-20261206/attended/1796597979197748000/ph02-audible-cue.json>) · [Recording and closure receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/recorded-diagnostic-ph02-audible-20261206/attended/1796597979197748000/ph02-recording-result.json>)

Frozen independent labels cover writer frames 26, 36, 48, 63, 64 and 86. The hand carried a dark Go-stone-like object and withdrew it. The later clear board shows the same seven stones. Production review reports obstruction for all 28 over-board frames 36–63. Its sole mismatch is **64**, where the board is clear and the hand remains alongside it. Native releases at retained frame **65**, 0.205 seconds later on the camera capture clock. Keep both labels and `classifier_label_disagreement` intact. PH-02 physical predecessor acceptance remains open. [Independent original-frame review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/recorded-diagnostic-ph02-audible-20261206/attended/1796597979197748000/independent-pixel-review.json>) · [Frozen labels](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/recorded-diagnostic-ph02-audible-20261206/attended/1796597979197748000/independent-labels.json>) · [Classifier review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/recorded-diagnostic-ph02-audible-20261206/attended/1796597979197748000/ph02-classification-review.json>)

The signed source requires two distinct eligible clear views. The extra retained frame is consistent with the policy, with the exact runtime branch unresolved. Reconcile the strict first-clear-frame expectation with the existing two-view policy using retained evidence. No further participant action is needed for this completed trial. Game `a566197c`, paused clocks and reference and calibration content were preserved. Retain current reference `c41c154d` and preferences `b99ad6b7`. The reference timestamp and diagnostic-settings JSON key order are the only changes. Native 0.307 build 308 remains installed and firmware 91d1f4c remains verified OFF and closed. Gameplay stays quarantined until exact Q17 firmware/native compatibility is qualified. No light stage has passed. [Independent post-session preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/recorded-release-20261206/ph02-audible/physical-preservation.json>) · [PH-02 physical result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/recorded-release-20261206/ph02-audible/physical-result.md>) · [Gameplay binding audit](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/recorded-release-20261206/binding-failure-audit.md>)

## Historical checkpoint — December 6 — PH-01 accepted, PH-02 readiness pending

Camera-only PH-01 ran exact signed workspace native **3081b3a / 0.308 build 309** with controller closed and activation quarantined. Session `1796596727640590000` and recorder `3be485aa-f245-44b8-a974-2596b3af5388` saved eight frames, omitted zero and stopped cleanly. The original frames 6 and 7 show the full aligned 19×19 board, four black stones, three white stones and no hand. [Raw PH-01 result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/recorded-diagnostic-ph01-20261206/attended/1796596727640590000/camera-only-result.json>) · [Original frame review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/recorded-release-20261206/diagnostic-camera-prep/ph01-pixel-review.json>)

Retain the raw `camera_only_incomplete` result. The only reported error is a preservation comparison. The independent closed-state audit established `savedAt` and embedded diagnostic-settings JSON key order as the only changes. The original reference image, calibration and decoded settings are preserved. Use current reference `843eea4f` and preferences `fdb26d69` as provenance. Game `a566197c`, paused clocks, installed native 0.307 build 308, verified-OFF firmware 91d1f4c and quarantined gameplay controls are preserved. App and driver are absent and the USB identity still matches the flash receipt, with port unowned. [Closure and preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/recorded-release-20261206/diagnostic-camera-prep/ph01-closed-preservation.json>)

The additive receipt accepts PH-01 recording, readback and closure. It re-decoded the two original frames and matched their pixel review and current closed state. The original `camera_only_incomplete` result remains intact. [Additive PH-01 reconciliation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/recorded-release-20261206/diagnostic-camera-prep/ph01-reconciliation.json>) · [Release and diagnostic result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/recorded-release-20261206/result.md>)

The fresh diagnostic PH-02 bundle passed actual read-only preflight (binding `cb57fafc`, preparation `7175de12`). No participant readiness or active session exists. Ask Dave for current presence at the board and readiness for one laser-OFF hand entry and withdrawal. Keep the controller closed and record a fresh clear baseline before the root text cue. Review entry, held hand and withdrawal in the original saved frames. Keep gameplay quarantined while archived Q17 firmware and native compatibility remain refused. [Actual PH-02 preflight](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/recorded-release-20261206/diagnostic-camera-prep/ph02-preflight.json>) · [PH-02 procedure](https://github.com/davemarvit/DYNAMIXEL-Go-Pointer/blob/4fae009/review/recorded-release-20261206/ph02-prep/PH02.md) · [Gameplay binding audit](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/recorded-release-20261206/binding-failure-audit.md>)

## Historical checkpoint — December 6 — gameplay activation quarantined, camera-only preparation

The actual controller now runs firmware **91d1f4c / 0872c90a** and returned clean full OFF with serial closure after verified programming. Native **157311792 / 0.307 build 308** remains installed. Host **4f336c7** remains on disk, and the launcher and selector are quarantined. Candidate host **9c6aa93 / 466886a3** was staged without publication. The refusal occurred before app promotion. Preserve the verified firmware state, the quarantine and the failed transaction. [Verified flash and full OFF](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/recorded-release-20261206/flash-receipt.json>) · [Refusal and preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/recorded-release-20261206/installation-refusal-preservation.json>)

SetupBinding refuses the archived Q17 endpoint because its exact firmware is `f3e4cd52…`. The exact signed native successor table also lacks 0.308 build 309. A no-run launcher success covers its manifest, pairing and runtime checks. Full replay must pass against the proposed workspace package before a future flash and at the actual final path before publication. Any gameplay requalification needs exact native and firmware compatibility evidence or a newly qualified endpoint under the actual pair. Existing pose, dark-geometry, board and optical evidence requirements still apply. [Exact binding refusal](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/recorded-release-20261206/full-binding-refusal.json>) · [Binding failure audit](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/recorded-release-20261206/binding-failure-audit.md>)

Game a566197c, seven accepted stones and pending White 8 Q17, reference feeab135, calibration, and paused Black 6363.447721540928 / White 54.51870345789939 were verified after refusal. Root is preparing PH-01 on the exact signed workspace native 3081b3a / 0.308 build 309 with the controller closed. Verify the signed bundle, owned recorder, readable frames and clean closure under the unchanged quarantine. PH-01 has no result yet and requires no participant action. Ask Dave when the fresh camera-only PH-02 hand test needs him. Later light stages retain independently reviewed predecessor gates and require verified gameplay pairing. [Refusal and preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/recorded-release-20261206/installation-refusal-preservation.json>) · [Signed workspace native build](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/recorded-release-20261206/native-build-result.md>) · [Binding failure audit](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/recorded-release-20261206/binding-failure-audit.md>)

## Historical checkpoint — December 6 — recorded release authorized and prepared

Dave authorized root to continue through the reviewed signed pair, verified firmware programming and full OFF/serial close, app/host installation, and autonomous camera-only PH-01. Continue the in-progress release against its current receipts. Ask Dave only when a physical reset or reconnection is required, or when the later PH-02 laser-OFF hand classification is ready for his participation. Root owns live USB, serial, installation, app and camera actions. [Authorization](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/recorded-release-20261206/authorization.md>)

Current installed selection remains host 4f336c7 / manifest cd7af002 and native 157311792 / app 0.307 build 308. The release preflight verified closure and preserved all 17 items, including game a566197c, reference feeab135, calibration, seven accepted stones and pending White 8 Q17, paused Black 6363.447721540928 and White 54.51870345789939. The capture resolver matches the installed app. [Preservation preflight](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/recorded-release-20261206/before-state.json>) · [Capture storage contract](CaptureStorage.md)

The candidate combines qualified host 9c6aa93 / runner f63c58d, native recorder 47ff04d with version-only 3081b3a for 0.308 build 309, and firmware 91d1f4c. The native candidate exists in the workspace and release sealing and review are in progress. The retained OpenRB-150 firmware binary reproduced SHA-256 `0872c90a1e181d321f5e85b7e0cb3f0ef86b0bd318a58e85979beae6fb8d0d2c`. The candidate is uninstalled and the binary is unflashed. [Offline qualification](https://github.com/davemarvit/DYNAMIXEL-Go-Pointer/blob/9c6aa93/review/architecture-implementation-20261206/result.md) · [Native build plan](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/recorded-release-20261206/native-build-plan.json>) · [Firmware build receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/recorded-release-20261206/firmware-build-receipt.json>) · [Release review in progress](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/recorded-release-20261206/independent-release-review.md>)

Seal and review the exact pair before deployment. Keep activation quarantined during transition, bind verified programming and full OFF/serial closure to the same USB device, then publish and verify the paired app and host. Preserve the actual firmware state if publication fails after a successful flash. Materialize fresh PH-01 bindings after installation and verify camera recording/readback/flush and app closure with the controller closed. Use the later stage gates for PH-02 and beyond. PH-01 and physical hand, visibility and recovery acceptance remain pending. [Implementation roadmap](ImplementationRoadmap.md)

## Historical checkpoint — December 6 — bounded architecture changes implemented and qualified offline

Dave approved implementation after historical reconciliation. Firmware command ownership is committed separately as **91d1f4c**, native incident recording as **47ff04d**, and runner admission/stage/cue gates as **f63c58d**. Root qualification **9c6aa93** joins their actual production boundaries and independent review. [Qualified result](https://github.com/davemarvit/DYNAMIXEL-Go-Pointer/blob/9c6aa93/review/architecture-implementation-20261206/result.md); [source identities and scope](https://github.com/davemarvit/DYNAMIXEL-Go-Pointer/blob/9c6aa93/review/architecture-implementation-20261206/qualification.json); [independent review](https://github.com/davemarvit/DYNAMIXEL-Go-Pointer/blob/9c6aa93/review/architecture-implementation-20261206/independent-review.md). This completes the approved source implementation/offline testing tranche. **Not installed, flashed or physically validated.**

Firmware now retires obsolete deferred commands, fragments, pending transitions and replies at the existing dispatcher while preserving fresh OFF, thermal acknowledgements, queries and resume. All five reproduced ordering cases are covered: 11 standby plus 22 transition/composed cases, nine affected prior scenarios and four retained C++ fixtures pass; the actual OpenRB target compiles. The sketch's emitted sequence passes real host consumers through standby, fresh resume and verified OFF; 33 focused host checks pass. Transport, time and camera substitutes remain explicit.

The actual app source now connects the existing nonrotating incident recorder to original analyzed camera frames with separate source and recorder identities. Its optimized suite passes 33 checks; actual app entry typechecks, 49 broker-epoch and eight build-registry checks pass. Actual generated native PNG/journal/status bytes pass the Python runner reader, including failure and clean terminal boundaries. Seventeen runner tests cover refused launch without recording, healthy launch/READY, recording loss through existing OFF/close, epoch changes, predecessor ownership and delayed recording. Cue recording progress may use an already eligible saved precursor within its original two-second bound, while the latest independent safety/clear/light/lease gates retain their original 600 ms limit. The receipt preserves both identities and their temporal gap; this does not extend controller authority. Debug synthetic-analyzer timeouts remain in the evidence; production thresholds were not changed. Counts overlap and are not an aggregate reliability score.

Qualified clean-data export and its downstream consumers remain unchanged. A separate host incident exporter is deferred. The historical opt-in terminal-retention probe's three unadopted incident expectations are outside the documented default host test discovery and this release gate; broad recursive discovery is not claimed green. Readable pixel brackets and speech-process completion are evidence, not physical visibility or audibility passes. No present-board classification, visible ON/OFF, extinction latency or complete lit-entry recovery is newly claimed.

**Next boundary:** prepare the reviewed signed native app, controller binary/flash verification and exact host/app/firmware pairing, then a fresh recorded runner with current preservation/setup pins. Existing launch verification requires the actual installed firmware and signed app identities. No consumed wrapper/session/readiness or old state may be reused. Controller-closed recording and laser-OFF hand classification must precede visible ON/OFF; pinned independently reviewed PH-02 and PH-04 results gate later hardware modes. No real physical-pass predecessor receipt was created. [Fresh pairing requirements](https://github.com/davemarvit/DYNAMIXEL-Go-Pointer/blob/9c6aa93/review/architecture-implementation-20261206/fresh-pairing-notes.md). The canonical roadmap remains the execution queue; PG-W03 stays ahead of PG-W05 and broader PG-W12 remains deferred.

Installed host **4f336c7** / manifest **cd7af002**, native **157311792** / app **0.307 build 308** remain selected. All 17 protected files match the last closed receipt; app/drivers are absent and controller port unowned. Seven accepted stones/pending White 8 Q17, game a566197c, reference feeab135, paused Black 6363.447721540928 / White 54.51870345789939 and calibration are preserved. No app/camera/controller launch, speech, screenshot, capture deletion/rotation/migration, installation or flash occurred in this tranche. [Preservation](https://github.com/davemarvit/DYNAMIXEL-Go-Pointer/blob/9c6aa93/review/architecture-implementation-20261206/after-state.json).

## December 6 — revised architecture implementation authorized, offline work in progress

Dave approved the historically reconciled proposal: “Okay please go ahead and implement and then test.” This supersedes the earlier testing-only source-edit denial. [Bounded contract](https://github.com/davemarvit/DYNAMIXEL-Go-Pointer/blob/b956d33/review/architecture-implementation-20261206/contract.md) and before-state preservation are committed/pushed. Current source work completes firmware deferred-command ownership and connects existing nonrotating native incident recording to real runner admission/readback. Qualified clean-export rules remain unchanged; a separate host incident exporter is deferred. Native, firmware and runner slices will receive offline qualification and independent/composed review before any installation or physical request.

No installation, flashing, app/camera/controller startup or physical trial is part of this offline tranche. The installed host4f336c7/native157311792 pair remains unchanged. All17 protected files match the last closed receipt; game, paused clocks, seven accepted stones/pendingWhite8Q17 and calibration remain preserved. The initial sandbox process-list check was unavailable; a scoped read-only retry verified app/drivers absent and port unowned. No previous wrapper/session/readiness or old state pins will be reused. Architecture history review is complete; implementation is now authorized and in progress, not yet qualified.

## December 6 — architectural history reconciled before implementation

Dave requested incremental component tests, autonomous offline work, then review of previous architecture proposals/implementations before adopting new changes. Test-only checkpoints3b4bff6/bc9d1b7/c450cae and historical reconciliation35a6cd3 are committed/pushed on `codex/pgw03-incremental-validation-20261206`. [Reviewed reconciliation](https://github.com/davemarvit/DYNAMIXEL-Go-Pointer/blob/35a6cd3/review/architecture-history-20261206/reconciled-proposal.md); [offline component results](https://github.com/davemarvit/DYNAMIXEL-Go-Pointer/blob/c450cae/review/incremental-validation-20261206/test-results.md). Three inexpensive history audits cover firmware, host/native owners and recording/export purpose. No production change, installation or new physical run is adopted.

**Retain implemented architecture:** native recovery reducers and background I/O/safety publication, Dec4 independent control/capture scheduling, host token/write cancellation and isolated serial ownership, and the recent exact-endpoint/evidence-lifecycle repairs. The raw firmware queue predates them: all five ordering probes reproduced on initialv44; TRACK/DARK movement also reproduced onv39. Existing tests covered executing-command cancellation and scripted controller replies, not every actual deferred-parser transition. New production-sketch tests expose that missing ownership boundary; they do not establish the historical physical controller's consumption order.

**Recording proposal corrected by history:** clean OFF/no controller error was deliberate for qualified-response collection1ea3aab, and downstream bundle readers enforce it. A clean physical collection succeeded. Do not bypass that contract to make the exploratory same-path fault-save tests green. Those positives are an unadopted incident requirement, not a regression in qualified export. Existing native nonrotating recording and optical-rejection diagnostics are reusable; the attended runner must actually start/verify current readable pixels before launch/cue and retain original capture identity. Additional host incident exports, if needed, require a distinct purpose/namespace, unchanged qualified eligibility and explicit shutdown/producer safeguards. The universal qualified-writer bypass draft is withdrawn.

The autonomous tests include58 host handoff/shutdown methods,11 cue methods, native recorder/readback/annotated historical hand/standby suites, and fail-first firmware/recording-admission probes. Counts overlap and no aggregate reliability score is claimed. Terminal writer/ordinary-dequeue observations remain retained with their corrected purpose interpretation. The live wrapper reached intercepted launch without recording proof; this is an absent test prerequisite. Root also failed to verify recording before the last physical attempt. No current-board hand classification, visible ON/OFF, physical extinction latency or full lit-entry recovery pass is claimed.

**Next decision:** review/authorize the revised bounded implementation after this history reconciliation: firmware receipt-time ownership across standby/DARK/cooling/OFF/fault; native incident recording plus executable stage admission in the existing runner; separately scoped host incident export only if required. Keep old qualified export unchanged. Physical order remains recording/controller closed → hand classification/laser OFF → visible Q17 ON/hands clear → commanded visible OFF → hand extinction with target unobscured → sustained DARK/fresh clear/automatic recovery. No hardware or attendance is needed now. This is not authorization to install, flash, launch or reuse a consumed wrapper.

All17 current protected files remain unchanged. Installed host4f336c7/manifestcd7af002, native157311792/app0.307 build308; gamea566197c/referencefeeab135, pausedBlack6363.447721540928 / White54.51870345789939, seven accepted stones/pendingWhite8Q17 and calibration preserved. App/hardware remain closed with the prior verified fullOFF/serial-close receipt retained. Automatic approval review rejected an earlier production writer edit as outside tests-only authorization; all four partial production drafts were saved as unaccepted review material and restored to baseline. Dave then explicitly requested historical review before implementation; that review is now complete and implementation awaits his decision.

## December 6 — attended hand attempt failed; audio confirmed, visible light unresolved

Session `1796588970490833000` ran after Dave explicitly requested the test. Installed host4f336c7 / manifestcd7af002 and native157311792/app0.307 build308 are unchanged. Dave heard the Samantha “Hand now” cue and moved his hand. He reported no light shortly before hand entry, while allowing he might have missed an earlier light. Software reported provisional illumination and seven near-Q17 spot detections, the last captured0.391seconds before first hand frame208. These records do not establish physical visibility or override Dave's observation.

The test failed: `native_recovery_scope_changed`, controller `resume_required gpio_high_ms=4013`; no verified warm DARK→clear→automatic reindication chain. An outstanding POSE followed by standby is the leading command-ordering hypothesis, not established controller consumption order. Only3.851842333/150seconds active work and zero plans were used. No recovery/budget/authority limit changed. [failed test and evidence](https://github.com/davemarvit/DYNAMIXEL-Go-Pointer/blob/10b0e04/review/startup-hand-result-20261206/result.md).

**Recording gap:** no camera recording covers cue/hand entry. Only the setup frame survives in this session; first-event archives contain logs. The post-OFF evidence flush ran, but its save guard refused a receipt carrying the retained controller fault despite verified terminal OFF/quiescence. Temporary retained detector observations were not successfully saved pixels. The requested visual comparison cannot be performed; telemetry must not be described as footage or a visibility pass.

Full `AimControl v44 OFF`, accepted shutdown barrier, serial closure, app/driver/cue absence and unowned USB port are verified. Seven accepted stones and pendingWhite8 Q17/301 remain; gameSHAa566197ce088c1a4f3beb4c977872bcf671351daee0ba1e4c2d97d8a0fd850e4. Paused Black6363.447721540928 / White54.51870345789939; Black advanced naturally21.029843583seconds. ReferenceSHAfeeab135e67c87f5f40210bd44dfb7933b9e0e5796301c94d8d6399717e56ff6; only savedAt changed, original image identity and both calibrations preserved. No restoration, reset, second attempt, screenshot or capture deletion/migration occurred.

**Next, offline:** reproduce terminal diagnostic-save refusal and POSE/standby ordering; qualify bounded camera-only retention across cue/hand and fault shutdown before another test. PG-W03 remains before PG-W05; both completed600s milestones retain scope. This wrapper/session and prior state pins are consumed; never rerun or rematerialize them. A later physical attempt needs reviewed successor bindings, fresh state/setup and participant readiness. Installation remains complete; do not rerun it.

## December 6 — spoken cue correction; physical test remains pending

Dave reports being at the board but never hearing the promised cue. Default macOS speech returned success while generating only0.005351s of a diagnostic sentence; explicit Samantha/rate175 generated2.522902s. Dave heard one check clearly, correcting his initial both-heard reply; which playback was audible is not independently established. Earlier spoken_hand_now records establish process success, not audibility; the latest prior session never reached cue eligibility.

Successor cuee480e7d changes only speech voice/rate; all eligibility/scope/freshness/one-shot gates remain unchanged. Use `/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/startup-speech-cue-20261206/hand-lit-cue.py`, SHAc1a0412015693bb4c86016b11802632c3a3896bbe970a295ae739cc445d65a7f, as selected by the updated physical runbook. Original cue and prepared wrapper pins remain preserved; the separate cue-selection record supersedes the historical watcher selection. Do not run both. No system audio setting or host/native/runtime/game/calibration change; no physical session/cue timer started. Board presence is reported; current setup readiness and physical acceptance remain pending. [speech cue correction](https://github.com/davemarvit/DYNAMIXEL-Go-Pointer/blob/e480e7dec4d90af1c223dd928d4ec5fd89f678be/review/startup-speech-cue-20261206/result.md).

## December 6 — PG-W03 startup repair installed; fresh physical test prepared, readiness pending

Dave's requested sequence is complete: reviewed changes and authorization were committed/pushed before installation, host4f336c7 was installed and independently verified, then fresh physical-test bindings were prepared and qualified. Installation checkpointc0f8738; wrapper source1e5b822; prepared resulte314af0, branch `codex/pgw03-startup-install-20261206`. [physical preparation result](https://github.com/davemarvit/DYNAMIXEL-Go-Pointer/blob/e314af01a2f2be244a33fbdf1489494784db4b6a/review/startup-physical-preparation-20261206/result.md); [runbook](https://github.com/davemarvit/DYNAMIXEL-Go-Pointer/blob/e314af01a2f2be244a33fbdf1489494784db4b6a/review/startup-physical-preparation-20261206/runbook.md). **No physical test or app/hardware startup occurred.**

Installed host4f336c7/final manifestcd7af002784d32172b04c14575beb3183b22b0a39e5a2925710b152d683ed11b, actual installation receipt1fb7d7654bfd7a597e6e1db755173ebd0c2e8b9414f0695d75471eec4ff3b393; native157311792/app0.307 build308 unchanged. All2,756 installed members and exact planned controls verified. Root installation/current-state evidence lives in `startup-lifecycle-20261206/review/startup-installed-20261206/`; retained transaction is `review/startup-installation-20261206/transaction-fe274de8dbd040edbeab1905cb4217ac/`. Installation is complete; do not rerun it or clear its lock.

Fresh wrapper: `/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-hand-test-20261206/laser-test.py`. Prepared manifest SHA4b23dde86df661d566a91378497ac0122aeae18a7a33564e57d96c35eeb512f5; wrapper SHA89f3233a26daee984d390938b815561c523bc40d367eb452282baf9d27bf9f29; adapter SHA8c0be7f904688ca1519bf1ddacd78efbe6e10eb24498f6374ae8bc917af4523f. Real installed verification-only preflight and five scoped binding tests pass, zero skips. Root source/output review passes; cheaper-model work was bounded binding implementation/tests/audit. Five live-control functions remain AST-identical; observer/cue/gameguard/diagnostics/policy/accessibility helpers unchanged. Exact endpoint uses `/Users/dave/.../LaserBridge`; the adapter verifies the installed fixed logs-root pair then removes only that pair from the session base so the unchanged helper appends one new session-specific logs-root and--run. This command has not run physically.

Final12:13:40PT check passes all17 current protected pins; app/driver/cue absent, controller port unowned. No active session, attended folder, lock, cue timer or participant-readiness record exists for the fresh wrapper. Seven stones/pendingWhite8 Q17/301, game5ac2d988/reference01e101fa, paused Black6342.4178779576905 / White54.51870345789939, current calibration/settings preserved. No shared capture contents accessed, screenshot, migration/deletion or old-state restoration. FullOFF and full327-backup content proof remain historical; successor physical OFF is not yet claimed.

**Next boundary:** fresh current participant Yes under the runbook (plain chat accepted), then root-supervised app/setup verification and one75s hand-only observation. Confirm board/camera/pointer unmoved, keep all seven stones and Q17 empty, make one approximately3s hand entry/removal only after Mac says **Hand now**; if no cue, keep hands clear. No session/timer begins while readiness is pending. Installation approval does not establish attendance; old readiness/sessions/wrappers are consumed. Do not rematerialize the new wrapper. Actual lit→DARK→fresh clear→same-target automatic reindication, original ledger/limits, terminal fullOFF/serial closure and game/calibration preservation are required. No cue/no hand is not an exercised test; safe terminal stop alone is not recovery acceptance. PG-W03 remains ahead of PG-W05; both600s milestones retain their scope.

## Historical installation checkpoint — December 6 — startup host installed

Dave explicitly authorized installation after commit/push, followed by physical-test preparation. Authorizationb100a5f, reviewed installer795dcfc and documentationd237c5f were verified upstream first. One guarded host-only installation completed successfully; resultc0f8738. [installation result](https://github.com/davemarvit/DYNAMIXEL-Go-Pointer/blob/c0f87382256ed7d5acf944e86ae71df2dfb58253/review/startup-installed-20261206/result.md).

**Installed host4f336c7**, final manifestcd7af002784d32172b04c14575beb3183b22b0a39e5a2925710b152d683ed11b; launcher84bf3f766490eab71ee69b452fa22adbd1ad42bb9f1d6af274aeea3e9b3a823e; actual receipt1fb7d7654bfd7a597e6e1db755173ebd0c2e8b9414f0695d75471eec4ff3b393. Receipt/journal at `startup-lifecycle-20261206/review/startup-installation-20261206/transaction-fe274de8dbd040edbeab1905cb4217ac/`. Native157311792/app0.307 build308 unchanged. All2,756 installed members verified,870 Firmware members retained; exact planned manifest/launcher reproduced. Final-path binding and actual exact launcher argv minus only--run passed before selection; endpoint stays `/Users/dave/Library/Application Support/Physical Go/LaserBridge`.

Root verification12:06:51PT: all13 prior noncontrol protected pins unchanged; selector/launcher changes exactly match transaction. Fresh current-state receipt covers17pins. App/driver/cue absent, controller port unowned. Game5ac2d988/reference01e101fa, seven accepted stones/pendingWhite8 Q17/301, paused Black6342.4178779576905 / White54.51870345789939, calibration/settings preserved. Capture resolver matches installed app; sealed package assets only, shared capture contents untouched. No app/camera/serial opening, physical test, migration/deletion or screenshot. FullOFF and full327-backup content audit remain historical.

**Next:** complete authorized fresh physical-test preparation against the installed receipt/current state. Preserve unchanged75s supervision, original authority/work/expiry and one-use readiness/session gates. Do not run the consumed old wrapper or carry forward old participant readiness. Physical execution awaits fresh participant Yes and actual setup checks. Installation is complete; retain its lock/journal and do not rerun it. PG-W03 lit-entry recovery remains physically unpassed, ahead of PG-W05 normal-play continuity; both600s milestones remain complete.

## Historical preparation checkpoint — December 6 — guarded installation reviewed

Host checkpoint `795dcfc`, branch `codex/pgw03-startup-install-prep-20261206`, completes guarded installation preparation for source4f336c7/package459093fe. [installation preparation result](https://github.com/davemarvit/DYNAMIXEL-Go-Pointer/blob/795dcfc56b4452ad7323c121e3ea191b0fe8d04b/review/startup-installation-20261206/result.md); [reviewed procedure](https://github.com/davemarvit/DYNAMIXEL-Go-Pointer/blob/795dcfc56b4452ad7323c121e3ea191b0fe8d04b/review/startup-installation-20261206/runbook.md). Successor adapter: `startup-lifecycle-20261206/review/startup-installation-20261206/install_host.py` in the warm-camera-recovery workspace. SHA465d7c0a08e400134ed44ce2e9a4c5cd81715e3fd72097627b96b557cbedf257. **No installation occurred.** Native157311792/app0.307 build308 and installed b1bcf303 remain unchanged.

The final real dry-run and independent review pass. Eight isolated transaction tests pass, zero skips, including actual verification-only launcher, exact endpoint argv, publication failures and rollback preservation on inert files. Review found an inherited rollback edge case; a failing regression reproduced an untouched external control being overwritten when its bytes equaled the plan. The fix restores only attempted controls still matching planned bytes and truthfully reports incomplete rollback. This changes the installation adapter only. Runtime/native/package qualification is reused; no broad suite or physical endurance repeated.

The workspace preview produced exact planned final manifest SHAcd7af002784d32172b04c14575beb3183b22b0a39e5a2925710b152d683ed11b and planned launcher SHA84bf3f766490eab71ee69b452fa22adbd1ad42bb9f1d6af274aeea3e9b3a823e. Proposed destination: `/Users/Dave/Library/Application Support/Physical Go/LaserDriver/4f336c79f44db623750ed3c38bdef61e44be4625-app0307-startup-lifecycle-v1`. It does not exist yet. All870 Firmware files stay unchanged; only setup/binding path-dependent data changes. During installation, final-path inventory/binding verification and the exact planned launcher argv minus only `--run` must pass before publishing selector/launcher. No app replacement or hardware activation is included; final-path execution remains pending, distinct from the workspace preview.

Final read-only preservation/closure at 11:59:52 PT passes all15 protected pins; app/driver/cue absent and controller port unowned. Seven accepted stones/pendingWhite8 Q17/301, game5ac2d988/reference01e101fa, paused Black6342.4178779576905 / White54.51870345789939, current calibration/settings preserved. Shared capture resolver check passes; only six sealed package image assets were copied/hashed in the workspace preview, no shared capture contents accessed. No app/camera/serial opening, physical test, screenshot, migration or deletion. Full OFF and327-backup content evidence remain historical.

**Next decision:** user approval of the concrete host-only installation in the reviewed procedure. The original “Do not install anything” instruction remains active until explicitly superseded. Preparation is complete; do not repeat it or use historical installer/game pins. The adapter defaults to dry-run and requires `--execute` plus matching root-review/plan pins for a separately approved transaction. Keep app/hardware closed through installation; inspect retained journal/lock after failure rather than blindly retry. Physical acceptance needs its own fresh setup/readiness and authorization. PG-W03 remains before PG-W05.

## Historical package checkpoint — December 6 — final package qualified offline

Source `4f336c7` is now packaged and independently reviewed: adapter `816fbd0`, result `07a4479`, branch `codex/pgw03-startup-package-20261206`. [package result](https://github.com/davemarvit/DYNAMIXEL-Go-Pointer/blob/07a44798d1bd19b13b6be8e8b5af82f393cbdf1f/validation/startup-package/result.md). Workspace artifact: `/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-package-20261206/host`. Manifest SHA `459093fec38d9dc693cb94e9678e6bc226a09ac79928c4ab5a0cd7f2103df77f`; full receipt SHA `5dd6f030a26335b9ba5cac10c7e562904fa1bf5b33985371ddbf815324d71e17`. All 2,756 package files verified, including all 870 Firmware files exactly matching qualified source. Only permitted setup/reference path and binding root/dependent hashes changed; numerical calibration and policy are preserved.

Actual packaged verification-only launcher accepts the native/account-derived `/Users/dave/Library/Application Support/Physical Go/LaserBridge` and specifically refuses the case alias. Five packaged production-path tests pass, zero skips: optional-source absence, malformed late-live veto, newer-hand precedence and cold startup/recovery/shutdown. Reuse unchanged source/native IPC qualification; no broad aggregate or physical claim. Native157311792/app0.307 build308 pins and signature pass. The first sandboxed signature check stopped before package creation; the same adapter passed with normal macOS trust-store access.

Final read-only check at 11:45:46 PT: all 15 protected pins unchanged, app/driver/cue absent, controller port unowned. Installed b1bcf303 remains unrepaired. Seven accepted stones, White8 Q17/301 pending; paused Black6342.4178779576905 / White54.51870345789939. Game SHA5ac2d9882fd37b4bef6519f4bd6395b67bb9db3327bcf70ac80e52e91d9c552e; reference SHA01e101fa77fa097cf139c691ebc026949ed21843cc5c79ccfb87f24a6656bee5. Current calibration/settings/snapshots preserved. Shared capture contract and installed resolver check passed; six already-sealed package PNG assets copied/hashed, shared capture tree untouched. No installation, app/camera/serial opening, physical test, screenshot, migration or deletion. Full OFF evidence remains historical.

**Next boundary:** guarded installation preparation/review against this package and fresh preserved-state pins, then any separately authorized installation and attended physical acceptance. Keep app and hardware closed. Use `stage_startup.py` and its saved receipt for provenance; the package already exists and must not be blindly restaged. Historical `stage.py`, old installer/game pins and consumed hand-test wrapper remain obsolete. The general launcher already has the correct bridge spelling; historical installer verification and the consumed test adapter were wrong. PG-W03 remains before PG-W05; no participant readiness is open.

## Historical source checkpoint — December 6 — startup repair offline-qualified

The approved sequence is complete: reviewed known-failing baselines were committed/pushed, the bounded contract was written, regressions were demonstrated before production edits, and endpoint plus evidence-lifecycle fixes were separately committed and composed offline. **Endpoint 758ebe5; lifecycle f5d39ec; qualified-result checkpoint 4f336c7. Uninstalled and physically unvalidated.** [qualified result](https://github.com/davemarvit/DYNAMIXEL-Go-Pointer/blob/4f336c7/validation/startup-qualified-result.md); [contract](https://github.com/davemarvit/DYNAMIXEL-Go-Pointer/blob/4f336c7/validation/pgw03-startup-contract.md).

Known-failing host a1bc203 and documentation e879e37 are published on codex/pgw03-startup-baseline-20261206 in their respective GitHub repositories. Exact native157311792 is published on codex/pgw03-known-failing-native-20261206. Worktree source is `startup-lifecycle-20261206` under the warm-camera-recovery workspace, branch `codex/pgw03-startup-lifecycle-20261206`; canonical documentation remains here. No local-clone origin was mistaken for upstream publication.

The launcher now rejects wrong endpoint bytes even during verification-only checks; staging and successor installers use the account-derived descriptor, verified against Foundation. Exact peer authentication is unchanged. Cold preparation and refresh use the same live/mirror candidates, source/version fences and original observation clocks. Late native delivery, absent optional sources, immutable upgrades, current-generation optional mirror commit, newer hand precedence and nondecreasing evaluation time are covered. No authority, numerical limit, recovery work allowance, firmware, installed source or runtime-setting change.

Final affected lifecycle run: 92 passed and one historical camera-export fixture skipped (93 methods). Actual pinned native/host disposable IPC plus the same composed workflow: 17 passed, including seven startup/recovery/shutdown scenarios and ten socket controls. Actual mirror-worker lifecycle: one passed. Endpoint checks and independent review have separate receipts and overlapping scope. Synthetic controller/optical facts, frozen host clocks and deterministic event scheduling remain explicit boundaries. These checks grant no physical optics/serial/scheduling, full native app, lit-entry hand recovery or normal-play qualification. Historical 600-second trials were not repeated.

Final read-only preservation/closure check at 02:57:20 PT passed: app/driver/cue absent, controller port unowned and all protected file pins unchanged. Installed host b1bcf303/native157311792/app0.307 build308 remains unrepaired. Seven accepted stones and White8 Q17/301 pending; paused Black6342.4178779576905 / White54.51870345789939. Game SHA5ac2d9882fd37b4bef6519f4bd6395b67bb9db3327bcf70ac80e52e91d9c552e; reference SHA01e101fa77fa097cf139c691ebc026949ed21843cc5c79ccfb87f24a6656bee5. Calibration/settings and current snapshots preserved; no app/camera/serial open, installation, physical test, screenshot or recording migration/deletion. Full OFF evidence remains historical; no new hardware command.

**Next boundary:** final-package source/inventory/endpoint compatibility qualification, then any separately scoped installation and attended physical acceptance. Keep app and hardware closed until separately authorized. Old installer/stage/game pins and consumed hand-test wrapper are historical, not executable continuation instructions. Successor packaging must include the endpoint helper and verified exact bridge argument, use the current native pairing and preserve current game/clocks/calibration. PG-W03 remains before PG-W05; no physical session/readiness is open.

## Source qualification references (retained)

See the focused [startup source guide](AgentGuide/StartupEvidence.md) for architecture and test entry points.

- Host checkout: `/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206`; branch `codex/pgw03-startup-lifecycle-20261206`.
- Exact native source remains `../native-live-exchange-20261205`, HEAD157311792; no native app rebuild/install.
- Read `validation/startup-qualified-result.md`, `validation/pgw03-startup-contract.md`, `validation/startup-qualification-receipt.json` and the two review reports in the host checkout.
- `validation/startup-baseline/` retains original synthetic reproductions and historical installer provenance. Local `validation/closed-state-check.json` holds detailed protected-file checks.
- The repository map and preserved-state details below remain useful history; the implementation/push steps listed there are now complete.

## Historical checkpoints — superseded for current status and next actions

Everything below this heading is retained for provenance. Statements such as “current,” “next,” “pending” and participant readiness describe the state at that checkpoint, not present instructions or authorization. Use the current handoff above and the maintained roadmap when resuming. Historical evidence retains its original scope.

---

<!-- agreed-next-conversation-sequence-20261206 -->
## Historical handoff — December 6, 2026 — checkpoint first; approved offline implementation sequence

Dave accepted the checkpoint-first plan and requested a new-conversation handoff before execution. **Next: review repository/diff scope, commit and push the known-failing baseline; then write the bounded implementation contract; then failing regression tests, endpoint/evidence-lifecycle fixes and composed offline workflow tests.** Commit the qualified result with its offline-only status. No checkpoint commit/push or production repair has been performed by this continuation. The earlier investigation and proposed architecture are complete: [causal investigation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-architecture-investigation-20261206/causal-investigation.md>), [architecture proposal](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-architecture-investigation-20261206/architecture-review.md>), [lower-cost historical comparison](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-architecture-investigation-20261206/history-review.md>).

Keep the app and hardware closed and **do not install anything**. Existing authorization covers the agreed scoped commit/push, written plan, isolated implementation and offline qualification in the next conversation; do not ask Dave to approve that same plan again. Broader redesign, limits/policy changes and physical trials are outside this scope. Use cheaper-model delegation for bounded documentation/test preparation/review; root owns lifecycle design, integration and evidence assessment.

Handoff check at 02:34:04 PT December 6 passed: app/driver/cue absent, controller port unowned, all post-trial protected files unchanged. Installed b1bcf303/native157311792/app0.307 build308 remains unrepaired. Seven stones and pending White 8 Q17 preserved; no physical session/readiness remains active. [Handoff preservation check](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/conversation-handoff-20261206/closed-state-check.json>)

### Agreed order and scope

1. **Checkpoint before implementation.** Review repository ownership, diffs and upstreams. Commit/push relevant source, documentation and reproducible diagnostics as a known-failing baseline. Source commits may already exist locally; verify whether each is published. Do not stage the workspace wholesale. Exclude private recordings, installed app/support data, duplicate generated release trees, secrets and unrelated changes. Preserve diagnostic provenance and references; inspect any evidence selected for Git. Use normal scoped branches/pushes, not force-push or destructive cleanup.
2. **Write the implementation contract before production changes.** Extend the existing architecture proposal (and place its durable version in the appropriate repository during checkpoint work). Keep ImplementationRoadmap.md as the single ordered queue. Specify the two defects, invariants, supported baseline, acceptance cases, completion criteria and exclusions. No competing plan in an obsolete document.
3. **Failing regression tests first.** Turn the saved diagnostic reproductions into maintainable production-path tests. Demonstrate the current failures before applying a fix; do not seed fixtures after the broken startup transition.
4. **Fix the endpoint contract and evidence lifecycle separately, then test composition.** Keep commits/reviews separable; require both to pass together. Exercise actual cold constructors → first evidence refresh/consumer → indication admission → same-intent interruption/recovery → shutdown using offline substitutes at explicit boundaries. Include event-order changes, absent/late/malformed channels, cancellation/retirement, scope/identity and original expiry/work limits. Prove both valid progress and invalid-input refusal. Correct the exact endpoint descriptor without weakening peer authentication; unify bootstrap and candidate representation without permitting old evidence to regain authority.
5. **Commit the qualified result and update evidence.** Clearly label implemented/offline-qualified/uninstalled/physically unvalidated states. No install, app launch, camera/serial access or retry is included. Reuse unchanged historical evidence; do not rerun completed 600-second trials or unrelated suites. Record any blocker as a scoped finding rather than expanding into a broad rewrite.

### Two reproduced regressions and important limits

- **Endpoint identity:** the installer changed `--bridge` from `/Users/dave/Library/Application Support/Physical Go/LaserBridge` to `/Users/Dave/Library/Application Support/Physical Go/LaserBridge`. Foundation resolves the native endpoint to lowercase. Filesystem identity is equal but Unix socket sender strings differ; actual host exchange rejects the alias in a disposable-socket reproduction. Root installation review missed this. Do not generalize that differently cased paths are interchangeable.
- **Bootstrap lifecycle:** `_new_gameplay()` seeds `GameplayEvidence` through default `source='legacy'`, populating `camera` outside the live/mirror candidates. `note_live_absent()` or optional mirror invalidation can recompute an empty selection and erase that still-valid startup evidence. The next real guard raises `No current gameplay evidence`. The immediate predecessor 6b3acaf retains valid evidence in the matching absent-live/fresh-mirror case. Fixing only path spelling leaves another reproduced bootstrap failure path.
- Actual current/predecessor production constructors, preparation, readers, session allocation, refresh and guards were exercised with frozen clocks, synthetic metadata/config, fake gate/controller and no command writes. Five diagnostic sequences describe failure/survival outcomes; these are diagnosis, not a qualified repair. Temporary IPC used the real host receiver and a Python sender; it is not a full native/host workflow test.
- The physical trace shows fresh native publications just before failure, but lacks packet-rejection and mailbox-mutation events. Exact physical interleaving is inferred from source/configuration plus reproductions. Do not conflate this with the older frame508/510 permit-expiry incident, or claim that native camera publication stopped.
- Earlier two 600-second Q17 indication successes and hand-in-DARK reindication are real but scoped. Normal multi-move laser play and lit-entry hand recovery are still unqualified. Preserve these baselines and stronger existing safeguards; no blind rollback or blanket rewrite was selected.

### Repository map — inspected read-only at handoff

| Purpose | Checkout / branch / HEAD | Upstream information and caution |
| --- | --- | --- |
| Canonical documentation | `/Users/Dave/SGFPlayerClean`, `codex/monitored-gameplay-holding`, `b63e3a76c912e2e96b0718bc430d4dfd94e32f71` | Origin `https://github.com/davemarvit/SGFPlayerClean.git`. Dirty tree includes documentation and other pre-existing changes; review individually. This is not the installed native source version. |
| Current host/package source | `/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/permit-arbitration-release`, `codex/permit-arbitration-release`, `b1bcf303d393157215c8b1b04921550e211a1041` | Origin is a local clone chain ending at `https://github.com/davemarvit/DYNAMIXEL-Go-Pointer.git`. Untracked generated `host/`, release receipt/logs and package evidence exist. Do not assume pushing local origin publishes to GitHub. |
| Runtime repair source | `/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/offline-permit-interleaving-20261205`, `codex/offline-permit-interleaving-20261205`, `0c8b2ef303778e3428ea07dbaaa79a34888b6b81` | Clean at inspection; same host upstream through local clones. Current b1bcf303 production inputs match this repair, with package/tests/evidence on top. |
| Exact installed native source | `/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/native-live-exchange-20261205`, `codex/live-control-exchange-20261205`, `157311792a0c763b00c6016c6d0d0c33ce2c2ecc` | Clean at inspection. Local origin chain ends at SGFPlayerClean GitHub repository. Preserve this pairing; do not rebuild/install older canonical app source. |
| Conversation workspace | `/Users/Dave/Documents/SGF PLayer` | Unborn `main`, no valid HEAD and no origin. It contains many unrelated/untracked projects and nested repositories. It is not the intended wholesale checkpoint target. |

Remote tips/authentication and publish status have **not** been checked over the network. The map identifies existing provenance, not a verified remote branch state. The first task includes establishing the correct push targets without overwriting unrelated work. Isolated implementation branches should use the `codex/` prefix.

### Installed and preserved state

- Host directory: `/Users/Dave/Library/Application Support/Physical Go/LaserDriver/b1bcf303d393157215c8b1b04921550e211a1041-app0307-permit-arbitration-v1`; manifest SHA `0d237ad15ecd1e8a5be0584c1f0c747d38369c0694e362f133d98243143ad695`.
- Native `157311792a0c763b00c6016c6d0d0c33ce2c2ecc`; signed app 0.307/build308. Active controller callout was `/dev/cu.usbmodem101`, unowned at handoff. Metadata inspections do not authorize opening it.
- Latest game SHA `5ac2d9882fd37b4bef6519f4bd6395b67bb9db3327bcf70ac80e52e91d9c552e`; seven accepted points 300/60/287/72/289/320/319, pending White 8 Q17/301. Paused Black 6342.4178779576905, White 54.51870345789939, blackToPlay true. Natural elapsed time was retained.
- Reference SHA `01e101fa77fa097cf139c691ebc026949ed21843cc5c79ccfb87f24a6656bee5`; reference image, camera identity, original and current calibration were preserved. Only savedAt changed during the last session. Do not restore older game/reference/clock snapshots to satisfy obsolete pins.
- Frozen raw profile SHA `c1e96a683824e98dda27cffcebc9162258f89e899c95b4a2a48819ce2bbc5a9f`; effective SHA `794368cc2b44cd2b5cee6745e01b6e671466d969cce7d395443c3b15be2c190e`. Configure before importing production modules in offline tests.
- Last physical session `1796550788284318000` stopped before indication/cue with `camera_evidence_unavailable`. Raw full OFF and serial closure passed; app subsequently closed. Its wrapper under `permit-arbitration-hand-test` is consumed and pins older pretrial game/reference state. It is not an instruction to retry.
- Read CaptureStorage.md and query `python3 -B /Users/Dave/SGFPlayerClean/PhysicalGo/scripts/capture_storage.py --root` before recording access. Shared root remains `/Users/Dave/SGFPlayerClean/PhysicalGo/Captures`. No migration, deletion, upload, symlink replacement or Drive restart. Desktop screenshots require advance notice; none is needed for this offline work.

### Evidence and source entry points

All following paths are under `/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203` unless explicitly absolute:

- `startup-architecture-investigation-20261206/`: `causal-investigation.md`, `architecture-review.md`, `history-review.md`, `evidence-audit.json`, `current-reproduction.json`, `predecessor-reproduction.json`, `socket-case-reproduction.json`, `reproduce-startup.py`, `reproduce-socket-case.py`, `investigation-receipt.json`. These workspace artifacts are not yet durably checkpointed upstream.
- `hand-test-live-20261206/preservation-and-shutdown.json` and `result.md`: authoritative last physical outcome/current state. `host-installation-20261206/verification.json`: installed pairing/inventory evidence, whose old game/reference pins are historical after the physical trial.
- `installation-preparation-20261205/install_host.py`: endpoint reconstruction at SUPPORT/`offline_verify`; raw install receipt in `transaction-85b82a18962443fb9fade7c29c446542/install-receipt.json`. Its SHA is `01da38b833e3129fc2fc720d3ddbe02725ccdec2d332b9270f4a9696b2757afe`.
- Host `Firmware/bridge_gameplay.py` (`_new_gameplay`, refresh methods, guard), `gameplay_evidence.py` (legacy publication versus candidates), `live_bridge_exchange.py` (exact sender matching), `bridge_preparation.py` and `bridge_frames.py`.
- Exact native source `PhysicalGo/Sources/PhysicalLaserGuidance.swift` (Foundation directory) and `LaserLiveExchange.swift` (endpoint binding/peer comparison).
- Prior arbitration tests generally initialized `source='live'`; runtime mirror-worker integration used a counter-only live-refresh callback. Their documented limits explain why startup composition was missed; do not claim new assurance by recounting unchanged test totals.

### Delegation and stopping point

The lower-cost `installation_review` agent completed the historical comparison; its report was reviewed by root. No delegated work is outstanding. Use a lower-cost model for bounded documentation, test preparation or independent review when useful, with exact source/evidence scope. Root retains final responsibility for design, integration and acceptance.

This conversation ends after handoff documentation. **Checkpoint commits/pushes, durable implementation contract, regression-test integration, production fixes and new offline workflow qualification are all still pending.** Dave has accepted that sequence for the next conversation. Keep changes within it and report concrete blockers; no repeat approval question is needed for already authorized work.


---

<!-- pgw03-startup-architecture-investigated-20261206 -->
<a id="current-handoff--december-6-2026--startup-regressions-reproduced-architecture-proposal"></a>

## Historical handoff — December 6, 2026 — startup regressions reproduced; architecture proposal

Dave requested an offline causal investigation, architectural implications and a from-scratch design comparison; he explicitly delegated older-architecture comparison to a cheaper model. **Two startup regressions are reproduced offline; no production repair or new physical test has been performed.** [Causal investigation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-architecture-investigation-20261206/causal-investigation.md>); [from-scratch architecture review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-architecture-investigation-20261206/architecture-review.md>); [lower-cost historical comparison](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-architecture-investigation-20261206/history-review.md>).

First, installation changed the live bridge argument from `/Users/dave/...` to `/Users/Dave/...`. The native Foundation-resolved endpoint retains lowercase. Both spellings reach the same directory, but exact Unix peer-address checks differ. A temporary-socket reproduction using the actual installed host exchange accepts matching spelling and rejects the same-inode alias. Our installer introduced the change; root review missed the protocol consequence. Second, actual cold admission publishes a legacy camera snapshot outside the new live/mirror candidate slots. Absent live refresh or invalidation of an absent optional mirror can erase that fresh seed before a replacement exists. The current production-path harness reproduces the exact “No current gameplay evidence”; predecessor6b3acaf retains valid mirror evidence in the matching case. Malformed-live refusal remains intact.

Saved first-fault native traces show ten safety publications in the final second before failure; the latest was 70.949ms before the error with 130.015ms capture age at publication. This is not an observed native publication gap. Physical packet rejection/mailbox mutation were not traced; the precise thread interleaving is inferred from pinned source/configuration and reproductions. Keep this incident distinct from the earlier 508/510 permit-expiry failure. [Evidence and source pins](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-architecture-investigation-20261206/evidence-audit.json>); [current/predecessor diagnostic harness](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-architecture-investigation-20261206/reproduce-startup.py>); [socket reproduction](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-architecture-investigation-20261206/socket-case-reproduction.json>).

The architectural recommendation is one evidence lifecycle from bootstrap through refresh/recovery/retirement, an explicit shared endpoint descriptor, one owner of application-level hardware transitions, and composed safety-plus-progress acceptance starting from production constructors. Retain independent hardware enforcement, one writer, original limits/timestamps/work, private computation/current-owner commit, malformed-live refusal and asynchronous mirror isolation. A path-only patch, sleep, timeout increase or blind rollback does not close both defects. These are proposed consolidation requirements, not an implemented redesign.

Earlier evidence includes two 600-second Q17 indication milestones and predecessor hand-in-DARK reindication; general normal play and lit-entry recovery remain unqualified. History supports real prior capability and this actual regression, without claiming an older release solved everything. PG-W03 stays first: implement/qualify the startup compatibility and admission lifecycle checkpoint in isolation, then final-package boundary checks before any separately scoped installation/physical continuation; PG-W05 normal-play continuity follows. Broader PG-W12 consolidation remains later work, informed by this proposal.

Fresh read-only closure/preservation checks passed. Installed b1bcf303/native157311792/app0.307 build308 unchanged; app/driver/cue absent and controller port unowned. Latest game 5ac2d988 / reference 01e101fa; seven accepted stones and White 8 Q17 pending; paused Black 6342.4178779576905/White 54.51870345789939. No restore, capture migration or deletion. The previous physical OFF proof is reused, not a new command. The old physical session/readiness remains closed. [Closed-state check](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-architecture-investigation-20261206/closed-state-check.json>)

<!-- pgw03-hand-startup-stopped-20261206 -->
<a id="current-handoff--december-6-2026--startup-stopped-session-closed"></a>

## Historical handoff — December 6, 2026 — startup stopped; session closed

Dave explicitly confirmed current board attendance and authorized the test. One session `1796550788284318000` ran on installed host b1bcf303/runtime0c8b2ef, unchanged native157311792/app0.307 build308. **Startup failed before illuminated indication or the hand cue; the hand test was not exercised.** Full lit-entry automatic recovery remains unpassed. [Physical result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/hand-test-live-20261206/result.md>); [shutdown and preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/hand-test-live-20261206/preservation-and-shutdown.json>).

Both launcher camera checks passed (grid differences 2.448px and 2.395px). Fresh OFF sequence6 and post-Retry OFF sequence7 were verified before Resume. The host then accepted the changed camera stream and standby sequence13, started its worker and stopped with `FrameUnavailable: No current gameplay evidence` / `camera_evidence_unavailable`. Launcher exit1. There was no observed indication, hand frame or recovery chain; the cue exited without speaking. The raw serial-write record contains CAPS/OFF/STATUS and one GA arming command, no SWEEP/GOTO/PREPARE. Do not call this a hand-recovery failure or pass: it did not reach that boundary. The stream transition is observed context, not an established cause.

Fresh full OFF was acknowledged at 1796550878.9410045; raw shutdown gate accepted, serial close returned, receiver/supervisor absent and controller port unowned. Root paused the elapsed clocks, disabled laser bridge guidance and closed the owned app; app/driver/cue absence verified. No retry was performed.

Seven accepted stones and pending White 8 Q17/301 remain unchanged. Paused Black `6342.4178779576905` / White `54.51870345789939`, blackToPlay true; natural Black elapsed increase `22.735581666696817` seconds retained. Game SHA `5ac2d9882fd37b4bef6519f4bd6395b67bb9db3327bcf70ac80e52e91d9c552e`; reference SHA `01e101fa77fa097cf139c691ebc026949ed21843cc5c79ccfb87f24a6656bee5`. Reference PNG, camera identity, referenceCalibration and current calibration are unchanged; only reference savedAt changed. Native-session preferences changed; all other protected installation/support pins and backup manifest remained unchanged. Full 327-backup content audit is reused. No old-state restoration, migration or deletion.

**Next:** offline diagnosis of current gameplay-evidence availability across Resume, the camera stream transition and standby-worker startup. Inspect actual live/mirror acquisition and selected-evidence lifecycle before proposing a repair; do not infer causality merely from the error text. No new repair, rollback or physical retry is approved by this result. PG-W03 stays ahead of PG-W05; both 600-second milestones retain their original scope. This session and its readiness are closed. The prepared wrapper has consumed its session and old game/reference pins; never restore current state to reuse it. Any later physical test requires reviewed fresh bindings and current participant readiness.

<!-- pgw03-hand-test-prepared-20261206 -->
<a id="current-handoff--december-6-2026--hand-test-prepared-readiness-pending"></a>

## Historical handoff — December 6, 2026 — hand test prepared; readiness pending

The installed b1bcf303 host hand-test wrapper is rebound and offline-qualified against manifest0d237ad1 and unchanged native157311792/app0.307 build308. Lower-cost preparation received root source review, unchanged-control comparison and an installed verification-only preflight. [Preparation and root review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/hand-test-preparation-20261206/preparation-result.md>); [participant/run procedure](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/hand-test-preparation-20261206/runbook.md>).

The binding uses the real host-only install receipt and current preservation check. Historical full OFF evidence remains explicitly historical; it is not a new-host physical result. The 75-second supervision, fresh OFF barriers, game guard, original work/deadlines and audible cue are unchanged. Prior observer/cue/runtime checks and both completed 600-second trials are reused within their original scope. No runtime policy, reserve or deadline was changed.

App and driver remain closed; no physical session, camera/serial open or cue timer was started. Fresh protected-state checks passed: seven accepted stones, pending White 8 Q17/301, game 2d1ad8a4, reference 3342fcca and paused Black 6319.682296290994/White 54.51870345789939 preserved. No restoration, migration or capture-content access occurred.

**Next:** ask for current board attendance/setup readiness after presenting the hand-only instructions. A fresh participant Yes is required by the existing physical-test procedure; no elapsed-time inference or reused Yes. Keep seven stones and Q17 empty, hands clear until the audible “Hand now” cue, then one approximately 3-second hand entry/removal. Root supervises startup, current OFF/Retry/Resume, shutdown and raw evidence audit. Full lit-entry → DARK → clear → qualified automatic reindication with original work/deadlines remains physically unpassed. PG-W03 stays ahead of PG-W05.

<!-- pgw03-host-installed-20261206 -->
<a id="current-handoff--december-6-2026--host-installed-app-closed"></a>

## Historical handoff — December 6, 2026 — host installed; app closed

The authorized host-only installation completed on December 6 at 01:30 PT. **Host `b1bcf303d393157215c8b1b04921550e211a1041` is installed and selected; runtime repair `0c8b2ef303778e3428ea07dbaaa79a34888b6b81` remains physically unvalidated.** Native `157311792a0c763b00c6016c6d0d0c33ce2c2ecc`, signed app 0.307/build 308, is unchanged. Dave explicitly requested that the app remain closed and physical testing wait until afterward. [Installation verification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/host-installation-20261206/verification.json>); [install receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/installation-preparation-20261205/transaction-85b82a18962443fb9fade7c29c446542/install-receipt.json>).

Installed release: `/Users/Dave/Library/Application Support/Physical Go/LaserDriver/b1bcf303d393157215c8b1b04921550e211a1041-app0307-permit-arbitration-v1`. Installed manifest SHA-256: `0d237ad15ecd1e8a5be0584c1f0c747d38369c0694e362f133d98243143ad695`. Install receipt SHA-256: `01da38b833e3129fc2fc720d3ddbe02725ccdec2d332b9270f4a9696b2757afe`. The frozen workspace package retains manifest `e8e3848b4150b2911895d3817246ba94d8bd5418854968357a9e531826cd6a57`. All 2,739 installed files verified; only setup/binding path-dependent fields differ from the workspace package. Exact frozen raw/effective runtime settings, endpoint binding, app pairing and controller identity passed. The reviewed installer completed in 38.022 seconds with exit 0; its journal is committed. No rollback was needed. The prior host and this transaction’s selector/launcher snapshots remain available.

Root post-install verification at 01:30:57 PT passed: app/driver absent, active controller callout `/dev/cu.usbmodem101` unowned, game/reference/clocks/preferences/SGF/perimeter/settings and backup-manifest pins preserved. Seven accepted stones and pending White 8 Q17/301 remain intact; paused Black `6319.682296290994` and White `54.51870345789939`. Game SHA `2d1ad8a454c633daeeb163ddb568b74fe2ee779ecf9cc1b3d0c7fbc4c20e1921`; reference SHA `3342fcca9f80158bf585042523f823560d0e0e6109c7a248a201973ef1feea89`. Current calibration was preserved; no older state was restored. The native app was neither replaced nor launched. No serial/camera open, hardware command, recording access or migration occurred. Shared capture-root/installed-app configuration checks passed. The prior full OFF and 327-backup content audits are reused within their original scope, not newly performed.

**Next:** prepare/review the hand-test wrapper against the new installed manifest before any physical work; then obtain fresh setup/readiness and a NEW participant Yes with audible Hand now cue and plain-chat fallback. Keep app and driver closed until that separately scoped continuation. No Yes or physical session is pending. Full lit-entry automatic recovery remains unpassed; no physical success follows from installation. Both 600-second milestones retain their original scope; do not repeat completed endurance or unchanged tests merely to resume. PG-W03 remains first, then PG-W05. Original limits, source times and work/deadlines remain unchanged; the exact physical frame508/510 transport/renewal/standby sequence remains unproved. a744ede remains withdrawn.

<!-- pgw03-host-installation-prepared-20261205 -->
<a id="current-handoff--december-5-2026--host-installation-prepared-and-reviewed"></a>

## Historical handoff — December 5, 2026 — host installation prepared and reviewed

PG-W03 host-only installation preparation and review are complete for runtime `0c8b2ef303778e3428ea07dbaaa79a34888b6b81`, packaged from `b1bcf303d393157215c8b1b04921550e211a1041`. **The package remains uninstalled and physically unvalidated.** A lower-cost agent prepared the adapter and isolated checks; root reviewed and corrected the adapter, then ran the verification-only dry-run. [Installation plan](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/installation-preparation-20261205/installation-plan.md>); [root review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/installation-preparation-20261205/root-review.json>); [dry-run result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/installation-preparation-20261205/dry-run.stdout.json>).

Fresh checks at 23:39 PT verified the closed app/driver, unowned active controller callout, signed native/app pairing, all 2,739 package files, unchanged raw/effective profile, endpoint binding, capture-path configuration and protected game/reference/clocks/preferences/support files. Initial sandbox inspection failures and the first dry-run launcher-path-count refusal are retained; the corrected dry-run passed. Isolated transaction checks are detailed in the root review. No installer execution, app launch, camera/serial open, native build or capture migration occurred. The prior full OFF and 327-backup content audits are reused within their original scope.

The reviewed adapter creates a new versioned host directory and switches only the release selector and launcher after final-path verification. Rollback restores only those controls; it never restores old game, clock, reference/calibration or preference snapshots. Failed transaction evidence is retained. The final installed manifest will have its own hash after the limited setup/binding path rebase.

Installed state remains host `6b3acaf6aa28ad37553f5a155cf26891dc21988e`, native `157311792a0c763b00c6016c6d0d0c33ce2c2ecc`, app 0.307/build 308. Seven accepted stones, pending White 8 Q17/301, paused Black `6319.682296290994` and White `54.51870345789939` are preserved. Next is separately authorized execution of the reviewed host-only installer, which rechecks exact pins and closure. After installation, physical recovery still requires fresh setup/readiness and a NEW participant Yes with audible Hand now cue and plain-chat fallback. No physical session or Yes is pending. PG-W03 remains first, then PG-W05; both 600-second milestones retain scope and must not be repeated merely to resume.

The selected-evidence repair remains offline-qualified only; it does not prove the exact physical frame508/510 transport, renewal sequence or standby trigger, or guarantee OS scheduling. Full lit-entry automatic recovery remains unpassed. All limits and original work/deadlines remain unchanged; a744ede remains withdrawn.

<!-- pgw03-host-package-qualified-20261205 -->
<a id="current-handoff--december-5-2026--host-package-qualified-offline"></a>

## Historical handoff — December 5, 2026 — host package qualified offline

Host-only integration and package qualification for runtime candidate `0c8b2ef303778e3428ea07dbaaa79a34888b6b81` are complete. Package source `b1bcf303d393157215c8b1b04921550e211a1041` is a test/evidence/adapter-only descendant; its five production files and prior arbitration test match0c8b2ef exactly. The workspace package is `/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/permit-arbitration-release/host`. It is **not installed or physically validated**. [Host package result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-host-package-result.md>) [Root package qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-host-package-root-qualification.json>)

The first stage invocation passed in30.075s. All2739 package files match manifest SHA `e8e3848b4150b2911895d3817246ba94d8bd5418854968357a9e531826cd6a57`; package receipt SHA `1109d9e99bcb44b6c8b45868d474d9b31ea716d0e6ad6fc756d7294ad896c8f3`. Signed native/app pairing, unchanged raw/effective runtime profile, endpoint binding, exact source overlay and limited setup/binding path rebase passed. The launcher ran verification-only, without `--run` or `--preflight-only`. No installer, app launch, native build or hardware command occurred. [Package receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/permit-arbitration-release/release-receipt.json>) [Independent package review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/permit-arbitration-release/validation/pgw03-package-stage-independent-review.md>)

One new frozen-profile lifecycle test passed (corrected attempt10), exercising actual BridgeRuntime startup/input adoption/supervision/mirror loop/close, exactly one mirror worker, continued loop progress during a blocked read and completed late-result refusal after retirement. Its live-refresh callback is counter-only and metadata read is controlled; retained13-case evidence separately covers production live refresh/proof/parent renewal/child authority while mirror I/O blocks. The prior13 harness scenarios and11 focused reader/mailbox tests were reused, not rerun or counted as a fresh aggregate. Attempts01–09 remain historical; attempt09's late-read assertion was corrected before acceptance. [Lifecycle qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/permit-arbitration-release/validation/pgw03-runtime-integration-receipt.json>)

This package does not prove the physical508/510 incident's exact transport, renewal sequence or standby trigger, nor an OS scheduling guarantee. Generic child ACK behavior is unchanged; effective-bound receipt enrichment remains proposed. All original camera/motor/optical/geometry/light/work limits, malformed-live invalidation, scope/identity/hand guards and terminal expired authority remain intact. Both600s endurance milestones retain their original scope; full lit-entry automatic hand recovery is still unpassed.

Fresh root check at22:42PT passed: app/driver absent, controller port unowned, and game/reference/clocks/selector/launcher/app/backup-manifest pins unchanged. Full327-backup content audit is reused; capture resolver/installed-path checks passed from configuration only, without opening capture contents or migrating data. [Final read-only preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-package-final-state-check.json>)

Installed host remains `6b3acaf6aa28ad37553f5a155cf26891dc21988e`, native `157311792a0c763b00c6016c6d0d0c33ce2c2ecc`, app0.307/build308. Seven accepted stones/pending White8 Q17/301; paused Black6319.682296290994 and White54.51870345789939. Game SHA `2d1ad8a454c633daeeb163ddb568b74fe2ee779ecf9cc1b3d0c7fbc4c20e1921`; reference SHA `3342fcca9f80158bf585042523f823560d0e0e6109c7a248a201973ef1feea89`. Current calibration and327 immutable backups remain preserved. No old-state restore; a744ede remains withdrawn.

PG-W03 remains first, then PG-W05. Offline integration/package qualification is complete; next is separate guarded host-installation preparation/review against fresh preservation and exact package pins. This task did not authorize or perform installation. After installation, physical follow-up still needs fresh setup/readiness and a NEW participant Yes with audible Hand now cue and plain-chat Yes fallback. All prior sessions are closed; no Yes or physical session is pending. Do not repeat completed endurance trials or unchanged tests merely to resume. Before capture access read CaptureStorage.md and query its root resolver; no desktop screenshots without advance notice.

<!-- pgw03-arbitration-qualified-offline-20261205 -->
<a id="current-handoff--december-5-2026--pg-w03-offline-candidate-qualified"></a>

## Historical handoff — December 5, 2026 — PG-W03 offline candidate qualified

PG-W03 selected-evidence repair is implemented and bounded-offline-qualified in isolated candidate `0c8b2ef303778e3428ea07dbaaa79a34888b6b81` on installed base6b3acaf. It is **not packaged, installed or physically validated**. The actual FrameReader → gameplay proof → parent renewal → serial-supervisor boundary reproduces valid live508 hiding valid newer mirror510; selection alone never renews authority. Timely acknowledged renewal of510 advances the child's original bound. This establishes a synthetic mechanism, not the physical incident's exact transport, renewal history or SB trigger. [Candidate result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/offline-permit-interleaving-20261205/validation/pgw03-offline-implementation-result.md>) [Frozen-profile receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/offline-permit-interleaving-20261205/validation/pgw03-permit-interleaving-candidate.receipt.json>)

The repair uses one independent mirror acquisition worker, in-memory arbitration, atomic source/evidence snapshots, original-time/identity high-water checks and original-owner-fenced bounded live-only consumer revalidation. Malformed live evidence, hand/alignment contradictions, scope guards and terminal expired authority remain fail-closed. Blocked mirror I/O permits live renewal progress; retired reads and owner swaps cannot publish successor authority. No PNG prerequisite, reserve increase, new DARK permission, numerical-limit change or work/deadline reset. [Evidence and permit contracts](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/offline-permit-interleaving-20261205/validation/pgw03-evidence-and-permit-contract.md>) [Independent review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/offline-permit-interleaving-20261205/validation/pgw03-permit-interleaving-independent-review.md>)

Qualification is13 deterministic harness scenarios plus11 unchanged focused reader/mailbox tests retained after the final guard-only correction; the affected harness was rerun under the installed frozen profile. Root verified source/output pins and byte-identical serial/lease/work/settings boundaries against installed source and retained hand-work evidence. No broad suite, native rebuild or duplicate endurance test. Fake clocks/controller and in-process RPC are explicit substitutes; OS request ingress, actual motion, standby-trigger scheduling and physical timing are not qualified. [Root qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-permit-arbitration-root-qualification.json>)

Installed host remains `6b3acaf6aa28ad37553f5a155cf26891dc21988e`, native `157311792a0c763b00c6016c6d0d0c33ce2c2ecc`, app0.307/build308. Read-only check at21:29PT passed: app/driver absent, port unowned, game/reference/clocks/release/app/backup-manifest pins unchanged. Full OFF and327-backup content audits are reused from the closed trial. No hardware commands or runtime-state writes. [Read-only preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-offline-repair-state-check.json>)

Seven accepted stones and pending White8 Q17/301 remain preserved; paused Black6319.682296290994 / White54.51870345789939. Game SHA `2d1ad8a454c633daeeb163ddb568b74fe2ee779ecf9cc1b3d0c7fbc4c20e1921`; reference SHA `3342fcca9f80158bf585042523f823560d0e0e6109c7a248a201973ef1feea89`. Current calibration and327 immutable backups remain preserved. Never restore older state to helper pins; a744ede remains withdrawn.

PG-W03 remains first, then PG-W05. The next bounded step is host-only release integration/package qualification of this candidate, including actual worker startup/closure and existing affected integration boundaries, before any installation. Reuse unchanged native/negative controls under TEST-01. Both600s endurance milestones remain complete. Full lit-entry automatic hand recovery remains physically unpassed. A new physical hand trial requires fresh pins/readiness and a NEW participant Yes, audible Hand now cue and plain-chat Yes fallback; all prior sessions are closed and no Yes is pending. Continue offline until those separate prerequisites are met. Before any future capture access, read CaptureStorage.md and run its root resolver; no desktop screenshots without advance notice.

Earlier checkpoints below are historical and retain their original scope.

---

<!-- current-architecture-handoff-20261205 -->
<a id="current-handoff--december-5-2026-2015-pt"></a>

## Historical handoff — December 5, 2026, 20:15 PT

**No further external-LLM round is needed before obtaining new offline evidence.** Review preparation and both external-response assessments are complete. PG-W03 remains the first active implementation/validation item; PG-W05 follows. Both ten-minute endurance trials are complete and must not be repeated merely to resume this task. The immediate task is an efficient bounded offline reproduction of source selection versus acknowledged controller-permit renewal, followed by an evidence-backed repair decision. No repair for the latest frame508/510 failure has yet been implemented, tested or installed.

### Closed state and authoritative pins

Fresh read-only check at `2026-12-05T20:15:41.914253-08:00` passed: app absent, trial/driver/cue processes absent, controller port unowned; game/reference/clocks, release selection/manifest, launcher, native binary/Info and backup manifest unchanged. All delegated work finished; no trial/build/test was left running by this chat. This check sent no hardware commands. Full OFF/accepted raw barrier and full327-backup/install-inventory audits are reused from the closed physical trial, not newly re-executed. [ architecture-handoff-state-check.json ](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/architecture-handoff-state-check.json>)

- App0.307/build308; native `157311792a0c763b00c6016c6d0d0c33ce2c2ecc`.
- Installed host `6b3acaf6aa28ad37553f5a155cf26891dc21988e`; production expiry repair `cffe75bec4fe5580efe7ca03b05692f6bcd23884`. Host source `work/warm-camera-recovery-20261203/motor-expiry-recovery-installed-base` is clean at6b3acaf.
- Installed manifest `aaba9591f5451798353aefb2c2f396a8fb8a06a33fe5b4b2cea73c1402fc3c36`; installation receipt `motor-expiry-recovery-release/install-receipt.json`, SHA `09c16d1acf373ffa7d0fa8eec3178976a36e7138a1be6b9f93fc5ef96ab1574a`.
- Current game SHA `2d1ad8a454c633daeeb163ddb568b74fe2ee779ecf9cc1b3d0c7fbc4c20e1921`; reference plist SHA `3342fcca9f80158bf585042523f823560d0e0e6109c7a248a201973ef1feea89`.
- Paused Black6319.682296290994; White54.51870345789939. Seven accepted stones and pending White8 Q17/301; original reference identity/image/calibration, current tracked calibration and327 immutable backups preserved. Never restore older state to match a helper.

### What is established, and what is not

Latest session1796523421765550000 stopped after32.743994s. Actual command/source review accepts lit-before-hand419 → successful SB05 → acknowledged DARK → first fresh clear450. Reacquisition21 did not reach qualified reindication. Its later SB07 wrote zero bytes because the child's frame508 capture+600ms permit had expired about6.949ms before checking. Native safety510 publication preceded a later hostread still returning508; the native play-session/epoch reset followed the serial fault. Fresh safety does not require its PNG, and selecting it is not an acknowledged renewal. Selected transport, exact failed-renewal history and precise standby trigger remain unproved. No transport/shared-sparse-session race is established. [ pgw03-hand-lit-entry-authority-timeline.json ](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-hand-lit-entry-authority-timeline.json>) [ pgw03-hand-lit-entry-causal-root-review.json ](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-hand-lit-entry-causal-root-review.json>)

The prior hand-in-DARK trial completed75s with automatic reindication and original work/episode continuity; its initial DARK preceded hand entry, so do not merge its causal claims with the latest failed lit-entry run. Earlier600s milestones remain valid within fixed-target scope. [ pgw03-hand-evidence-causal-audit.md ](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-hand-evidence-causal-audit.md>)

External feedback is retained in `validation/external-permit-interleaving-response.txt`. Root assessment is the useful starting point: [ external-permit-interleaving-assessment.md ](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/external-permit-interleaving-assessment.md>). It rejects treating the exact standby trigger as source-required, returning a newer frame as permit advancement, same-epoch/frameID alone as safe arbitration, or a larger scheduling reserve as a guaranteed fix. Malformed/contradictory live evidence cannot silently be hidden by a mirror. Camera-independent DARK authority remains a separate unaccepted policy proposal.

### First bounded work and acceptance boundary

Define the selected-evidence/invalidation contract and the effective child-permit acknowledgement contract before changing selection policy. Reproduce the relevant composition with the actual FrameReader and serial-supervisor boundaries under deterministic clocks/offline transport. Show selection separately from proof admission and child renewal. Reuse existing malformed-live, identity/scope, late-expiry and work-ledger controls wherever unchanged; add only cases needed to discriminate the current hypotheses. Existing live-safety tests intentionally prohibit file opens after live selection: preserve control progress under blocked file I/O rather than moving mirror reads into the renewal/command path. A coherent validated in-memory observation state and explicit accepted-permit state are candidate design directions, not installed behavior or a predetermined fix.

Useful bounded diagnostics: selected source/original frame timestamps; proposed versus acknowledged effective permit bounds; standby trigger/entry/queue/dispatch outcome. Diagnostic work must not block supervision. A reproduced mechanism is not proof that the physical incident took that exact path. Do not expand into a global rewrite, broad test sweep or another physical trial before this boundary is understood.

### Explicit cost/efficiency instructions from Dave

Delegate as much reasonable offline work as possible to less expensive agents. Default to one economy implementation agent (for example gpt-6-luna if available), given only these current facts, exact file scope, one bounded question and required deliverables; avoid full-history forks. Let that agent inventory/reuse relevant tests, implement the focused reproduction, and stage its result/document changes. Reuse it for follow-up work rather than launching overlapping investigations. Use a second economy agent for a concrete independent review when the artifact is ready, or a genuinely independent task; do not duplicate the same diagnosis in parallel.

Root owns integration decisions, targeted verification of changed safety-critical boundaries, final canonical reconciliation and all hardware. Review concise findings, diffs, source pins and test receipts instead of repeating the entire agent investigation. Escalate difficult unresolved design issues selectively, not all work to the most expensive model. Reuse unchanged tests/builds and prior source audits; never use stale subagent status summaries instead of current canonical documents. Every report must separate proposed, implemented, offline-tested, installed and physically validated states. No additional external-review loop until an actual experiment yields a new decision or missing fact.

Keep camera600ms, motor750ms, optical4s, geometry30s/renewal starting6s, light55s/DARK reserve2s, camera gate1.5s, feedback episode30s and150s/25-plan cumulative work limits. Preserve terminal expired-authority/hardware behavior, one command owner, original timestamps and budgets. a744ede stays withdrawn. Before capture access, read CaptureStorage.md and query its resolver. No desktop screenshots without advance notice. Another physical hand trial requires fresh state/session/setup/OFF checks and a new participant Yes (plain chat accepted), then the scoped audible Hand now cue; no hidden response deadline or five-second screen-watching window. There is no pending Yes now.

This checkpoint and the earlier entries below are historical; the current handoff at the top and the maintained roadmap govern current work.

---

**December5 second architectural response evaluated:** Useful safety-versus-recovery diagnosis and test proposal; exact stale-source/SB-trigger cause remains unproved. Separate source selection from acknowledged child renewal; define conflict/invalidation semantics and preserve I/O isolation before changing arbitration. No finite scheduling guarantee follows from the current reserve, and camera-independent DARK authority remains an unaccepted policy proposal. Next is bounded offline consumer/child reproduction with unchanged limits. [Interleaving review assessment](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/external-permit-interleaving-assessment.md>)

---

**December5 external lifecycle feedback reviewed:** Useful map of camera versus hand standby and the distinct1.5s gate/30s work-episode limits; it is not an incident diagnosis or a guarantee of timely permit renewal. Hand-work parking is conditional and camera resume requires the matching standby-marker transition. The frame508/510 selection and accepted-renewal path remain unresolved; no runtime, numerical-policy or physical-state change. [Feedback assessment](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/external-camera-recovery-lifecycle-assessment.md>) Follow-up prepared for the external reviewer; no runtime or policy change. [Architectural follow-up prompt with frame508/510 evidence](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/architecture-review-followup-20261205/FOLLOWUP_PROMPT.md>)

---

## December 5 — hand extinction boundary accepted; architecture review requested

Root actual-command audit accepts the lit-entry hand-associated extinction and fresh-clear components: SWEEP acknowledgement precedes hand419 capture, then successful SB05 dispatch and acknowledged DARK; clear450 follows. Full recovery remains unpassed because reacquisition21 expired before qualified reindication. Exact physical beam-extinction instant was not separately measured. Work increased3.444529→9.495108s with140.504892s remaining/0plans; this failed trial's individual T→D/R→stop segments were not independently reconstructed. Prior successful hand-in-DARK accounting remains valid. [Root causal boundary review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-hand-lit-entry-causal-root-review.json>)

The child retained frame508's original600ms bound and refused SB07 about6.949ms after expiry. Native safety510 publication precedes the final hostread returning508. Source inspection confirms native live-safety send precedes safety-file write, while host prefers any cached live safety over the mirror. The trace does not record chosen transport or successful renewal provenance, so a live-delivery/selection fault is a hypothesis, not an established race. Independent safety metadata does not require the newer PNG; valid safety availability still does not by itself renew controller authority. Malformed live evidence intentionally invalidates the selected channel, so blindly choosing a usable mirror is not an accepted remedy. [Exact authority timeline](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-hand-lit-entry-authority-timeline.json>)

Dave requested an economy-agent standalone architectural review for a fresh LLM. The packet separates requirements, installed/source/physical states, contracts, measured failures and hypotheses; it asks for falsifiable architectural critiques and bounded experiments. PG-W03 stays first, followed by PG-W05; no new runtime repair or limit change has been selected from this incident. Hardware/app remain closed at the current preservation pins below; no pending participant Yes. [Fresh-LLM review packet](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/architecture-review-20261205/REVIEW_PACKET.md>)

---

<!-- pgw03-lit-entry-closed-20261205 -->
## December 5 — hand detected and DARK confirmed; resumed authority expired

Session1796523421765550000 consumed Dave's chat Yes, executed the scoped audible Hand now cue and recorded his done response. The32.743994s trial recorded hand-positive standby17, acknowledged warm DARK, first fresh clear450, then automatic same-target reacquisition21. No qualified reindication completed. The initiating fault is serial_authority_expired at1796523692.524956 (standby command rejected with zero bytes); native play-session/epoch change followed and produced the observer's native_recovery_scope_changed stop. Exact authority-renewal cause and actual-controller/work audit are being resolved offline. Fresh published frames alone do not renew a serial permit. [Closed result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-hand-lit-entry-result.md>)

Full OFF/raw accepted barrier, serial closure, supervisor exit, unowned port and app/camera closure pass. Installed host6b3acaf6aa28ad37553f5a155cf26891dc21988e, native157311792a0c763b00c6016c6d0d0c33ce2c2ecc and app0.307/build308 remain unchanged. Current game SHA `2d1ad8a454c633daeeb163ddb568b74fe2ee779ecf9cc1b3d0c7fbc4c20e1921`; reference plist SHA `3342fcca9f80158bf585042523f823560d0e0e6109c7a248a201973ef1feea89`. Paused Black6319.682296290994, White54.51870345789939. Seven accepted stones/pending White8 Q17/301, original reference identity/image/calibration, naturally persisted tracked calibration and327 immutable backups are preserved; no restore. [Preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-hand-lit-entry-live-preservation.json>)

PG-W03 remains first for diagnosed authority-renewal repair/qualification, then fresh-pinned lit-entry recovery validation; PG-W05 follows. Prior hand-in-DARK recovery/accounting and both600s endurance milestones remain complete within their scope. Reuse unchanged offline tests/builds; no runtime/limit change or native rebuild occurred in this trial. No Yes is currently pending and no session timer is running. A new physical hand attempt needs a new Yes after its concrete repair/readiness checks; use the audible cue and plain-chat fallback. a744ede remains withdrawn. Earlier checkpoints below are historical.

---

<!-- pgw03-lit-entry-ready-20261205 -->
## December 5 — hand-in-DARK recovery qualified; audible lit-entry check ready

The actual-controller audit accepts hand-in-DARK/clear/reindication and cumulative work/episode continuity from session1796521711028889000. It does **not** accept hand-caused initial extinction: scheduled DARK preceded the first hand candidate by1.546s (send)/1.443s (ack). Original episode2 start/deadline persisted into revision20, cumulative spent increased6.056→14.135s, and final work was20.217s/0plans with129.783s remaining. First qualifying clear was frame273; summary frame934 was a later refresh. [Causal audit](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-hand-evidence-causal-audit.md>) [Root review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-hand-evidence-causal-root-review.json>)

Fresh `hand-lit-entry-followup` passes root offline preflight against the current preserved game6f872313…/reference7d1bec2b…/paused Black6268.331252832431 / White54.51870345789939. Installed6b3acaf/native157311792/app0.307build308, current calibration and327 backups are unchanged; app/camera/driver remain closed. Reuse byte-identical wrapper/observer/gameguard and prior two binding/six observer methods. [Fresh preflight](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-hand-lit-entry-offline-preflight.json>)

**New Yes is pending.** Because the question UI disappeared, plain chat Yes is explicitly valid and full instructions are also given in normal conversation. For this attempt the Mac says **Hand now** on fresh confirmed indication; the participant then promptly passes a hand over the board for about3s and removes it without touching stones. No cue means keep the board clear. This supersedes the five-second visual wait that outlasted the first light interval. Pinned one-shot `hand-lit-cue.py` only reads current evidence and speaks; it sends no hardware commands and extends no observer/work/recovery authority. Its finite cue-gate check passed; speech and lit-entry physical success remain unexercised. [Cue check](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/hand-lit-cue-check.json>) [Updated procedure](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/hand-yes-gate-plan.md>)

PG-W03 still precedes PG-W05; only causal lit-entry extinction remains to be checked within this hand-recovery validation. Preserve both completed600s milestones and all safeguards; a744ede remains withdrawn. No session/app/driver timers start until the new Yes. Earlier checkpoints below are historical.

---

<!-- pgw03-hand-subchain-closed-20261205 -->
## December 5 — 75-second hand subchain completed; physical causal audit pending

Session1796521711028889000 on installed6b3acaf completed75.022870s (77.968% sampled provisional light), with hand evidence, acknowledged warm DARK, clear frames and automatic reindication in8.309048s. Corrected observer no longer stopped on the generic camera_unverified label. **Full PG-W03 physical acceptance remains pending:** Dave reports the dot disappeared after about four seconds BEFORE hand entry, and the first sampled dark gap precedes the hand episode. Audit actual controller light/RS/GS and original work/episode records before attributing extinction to hand entry. [Result and timing caveat](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-hand-evidence-result.md>)

**Current hardware/app closed state:** host6b3acaf/native157311792/app0.307build308 unchanged. Game `6f872313d440eb0cbd08bb9c4709ee33df7d4c492ccb9734499486aee681865a`; reference plist `7d1bec2b90bc9a5fd37d116506b5d8ab5cde57ead1fc9168895f6edbf6bd9f92`. Paused Black6268.331252832431 / White54.51870345789939; seven accepted stones/pendingWhite8Q17/301 and327 backups preserved. Natural Black +94.25220495834947s retained. Full OFF/serial closure/supervisor exit/unowned port and app/camera closure verified. [Preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-hand-evidence-live-preservation.json>)

The question UI disappeared, so Dave explicitly answered Yes in chat; that is the recorded one-use start gate. Future requests must support chat Yes and include the full instructions in normal conversation too. The completed session's Yes is spent. Keep all app/session/driver timers off while waiting for any successor response. PG-W03 causal audit is next, then roadmap order; no new runtime change or numeric widening selected. Earlier checkpoints are historical.

---

<!-- pgw03-hand-evidence-qualified-20261205 -->
## December 5 — hand-evidence observer qualified offline; fresh Yes pending

The observer-only repair is implemented and offline-qualified, SHA `5413f1b25ddad453da9dc97c8060a14446aa27812e771de669092c31ca5a1c65`. Six selected methods passed: the full524-row saved trace reproduces the old refusal and the candidate opens only a pending hand episode using actual fresh safety-frame evidence; stale/scope/nonhand controls, delayed host revision, synthetic DARK/clear/reindication and original terminal/deadline guards pass. The only observer AST change is its hand-entry classification expression. A generic camera_unverified label alone remains insufficient; matching host status is still mandatory for DARK proof, but not for beginning an observation-only pending episode. No runtime, native, installed package or numerical limit changed. [Root review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-hand-evidence-observer-root-review.json>) [Selected result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/hand-evidence-observer/selected-result.json>)

Fresh `hand-evidence-followup` separately passed two binding/control methods and root offline preflight against current game863abc17…/reference9e3a2293…/paused Black6174.079047874082 and White54.51870345789939. Installed6b3acaf/native157311792/app0.307build308 and327 backups remain preserved. A **new persistent full-instruction Yes question is pending**; app/camera/driver remain closed and no session deadline runs. After Yes, revalidate scope, start the app and perform actual camera/setup checks before driver/OFF/Resume. The previous Yes belongs only to the closed attempt. Physical hand DARK/clear/reindication acceptance remains incomplete. [Fresh preflight](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-hand-evidence-followup-offline-preflight.json>)

The native label mismatch is verified against installed157311792 source: observeCamera records hand_entered_board, while serialization chooses camera_unverified when camera evidence is not clear. This stop was not caused by delayed safety publication; fresh hand frame233 was already present. Both600s milestones stay complete, PG-W03 precedes PG-W05, a744ede stays withdrawn. Earlier checkpoints below are historical.

---

<!-- pgw03-hand-classification-stop-20261205 -->
## December 5 — genuine hand observed; monitor classification stopped the attempt

Latest session1796516718933142000 on installed6b3acaf ended after6.148706s indication with `unexpected_native_standby`. Dave clicked Yes before start and reported done. At the stop, fresh same-scope aligned frame233 already said hand=true (capture age0.238361s), but native standby reason was `camera_unverified`. The monitor required a hand-specific request/status label, never opened its hand episode, and stopped. Its not_exercised summary does not mean no hand occurred. Full hand DARK/clear/reindication acceptance remains incomplete. [Result and causal boundary](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-motor-expiry-hand-result.md>)

**Current closed state:** installed host6b3acaf/native157311792/app0.307build308 unchanged. Game `863abc179feda5a0ef73f2171c50a7ccbb526b84b3fca570f0fef5a02ceab9f9`; reference plist `9e3a2293ea41bfba4bca6f069fb7925623f624283863d1cb16a9b1b25b7549a0`. Paused Black6174.079047874082 / White54.51870345789939; seven stones/pendingWhite8Q17/301 and327 backups preserved. Natural elapsed Black +66.72715679137036s retained. Full OFF/raw barrier/serial closure, supervisor exit, unowned port and app/camera closure verified. [Preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-motor-expiry-hand-live-preservation.json>)

PG-W03 next: bounded offline observer classifier repair and exact saved-trace qualification; independently fresh hand evidence may establish the cause under existing guards, while a generic label alone cannot. No installed runtime change or safeguard widening is selected. Retain both completed600s milestones, then PG-W05 ordering. The attempted wrapper and its Yes are historical; derive fresh preservation/session pins and present a new persistent Yes question only after qualification. Start remains after Yes to avoid a hidden session timer. Earlier checkpoints below retain their historical status.

---

<!-- pgw03-motor-expiry-installed-20261205 -->
## December 5 — shared expiry recovery installed; Yes-gated hand test pending

**Current hand-test readiness:** Fresh `motor-expiry-hand-test` binding passed two targeted adapter methods and root's installed offline preflight. Activation/OFF/session controls and the observer/game guard are unchanged. The persistent full-instruction Yes question is now pending; app, camera and driver are still closed. No deadline or session is running while awaiting the answer. After Yes, root rechecks scope, starts the app, verifies actual camera/setup and paused-game state, then uses the existing driver preflights/current OFF/Resume sequence. The unused-session600s freshness gate begins only after Yes; the75s indication limit remains unchanged. [Root readiness](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-motor-expiry-hand-root-review.json>) [Offline preflight](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-motor-expiry-hand-offline-preflight.json>) No physical hand recovery has yet been established.

Installed host **6b3acaf6aa28ad37553f5a155cf26891dc21988e**, containing qualified production commit `cffe75bec4fe5580efe7ca03b05692f6bcd23884`. Final manifest `aaba9591f5451798353aefb2c2f396a8fb8a06a33fe5b4b2cea73c1402fc3c36`; installation receipt SHA `09c16d1acf373ffa7d0fa8eec3178976a36e7138a1be6b9f93fc5ef96ab1574a`. Native157311792 / app0.307 build308 is unchanged. All 2,692 installed files, exact final-path binding, signed app and unchanged raw/effective runtime were verified. The sole production change since5de is `Firmware/bridge_feedback.py` SHA `cd74d412b51b7045a30357b0007e3378bec899a3d6ba8bac95e93bf6aa9a41a7`. The package also carries two targeted test changes, source handoff, path rebinding and review evidence. [Installation receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/motor-expiry-recovery-release/install-receipt.json>) [Package review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-motor-expiry-package-root-review.json>)

**App/camera/driver remain closed; no new physical trial occurred.** Current game SHA `080c10401137884c62d944b2308d566e988530d6dde6f814e55a6c829201a4cc`, reference plist SHA `69ea17f1d3e0c7fb8766b6e8220899289a4aa455eaeec3b159f2e1509ab6ea82`, paused Black6107.3518910827115 / White54.51870345789939, seven accepted stones and pending White8 Q17/301 remain unchanged. Current calibration and all327 backups are preserved. The new post-install preservation receipt SHA `c11d52cf3e608807976e167c6a2f0f7fa4caf0d6cfe60503a778232301d6c8f8` binds these contents to6b3 and independently rechecks current app/process/port closure. It explicitly reuses full OFF/serial-close evidence from the preceding pinned physical trial because installation opened no hardware; it is not new physical acceptance. [Post-install preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-motor-expiry-installed-preservation.json>)

PG-W03 remains first: fresh `motor-expiry-hand-test` pins are qualified and the **persistent full-instruction Yes question is pending**. After Yes, refresh actual camera/setup readiness before driver activation and relight. Dave reiterated that he must be able to click Yes without watching for a brief screen message. Revalidate scope at Yes and monitor continuously; a completed/faulted attempt needs a fresh question. The five-second visible-dot instruction is a user cue, not a new acceptance criterion. Keep the existing observer baseline/hand/clear/reindication checks. [Procedure](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/hand-yes-gate-plan.md>) Both600-second endurance trials remain complete; PG-W05 normal play follows hand recovery. No duplicate endurance trial, native build or broad regression is required by this installation. All numeric safeguards remain unchanged; a744ede stays withdrawn. Earlier installation/state checkpoints below are historical.

---

<!-- pgw03-release-preparation-resumed-20261205 -->
## December 5 — continuation resumed; qualified repair awaiting host-only packaging

Dave chose to continue in this conversation after considering a handoff. Work is resumed; no new physical session has started. Both ten-minute endurance trials remain complete. PG-W03 hand recovery stays first, then PG-W05 normal-play continuity, following the roadmap. The current installed host remains `5de2f0f133a5147db60a1721553df37b95f091b7`, native `157311792a0c763b00c6016c6d0d0c33ce2c2ecc`, app 0.307/build 308.

The offline-qualified shared motor/optical expiry recovery is production commit `cffe75bec4fe5580efe7ca03b05692f6bcd23884`; its final source/review HEAD is `6b3acaf6aa28ad37553f5a155cf26891dc21988e` in `/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/motor-expiry-recovery-installed-base`. Production `Firmware/bridge_feedback.py` SHA is `cd74d412b51b7045a30357b0007e3378bec899a3d6ba8bac95e93bf6aa9a41a7`. **Not installed or physically qualified.** Host-only package preparation is in `motor-expiry-recovery-release`; do not treat its presence as a successful stage or installation. The prior stage helper has stale predecessor/state pins and cannot be run unchanged. The installer adaptation changes only its description and unique destination suffix; transaction logic is reused. [Installer adaptation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-motor-expiry-installer-adaptation.json>)

Current game SHA `080c10401137884c62d944b2308d566e988530d6dde6f814e55a6c829201a4cc` and reference plist SHA `69ea17f1d3e0c7fb8766b6e8220899289a4aa455eaeec3b159f2e1509ab6ea82` were rehashed unchanged. Paused Black 6107.3518910827115 / White 54.51870345789939, seven accepted stones, pending White8 Q17/301 and current calibration remain preserved. The latest closed-trial receipt verifies all 327 immutable backups, full OFF, serial closure and an unowned port; app closure was rechecked with host process visibility. No physical trial, native build, screenshot or state restoration occurred during this continuation. [Closed preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-exact-reuse-prehand-live-preservation.json>)

Next: review and qualify the concrete package, guarded host-only installation, fresh session/game/reference/setup checks, then a persistent Yes question containing the complete hand instructions **before activating the driver or observation deadlines**. Revalidate scope at Yes; root monitors continuously. Do not require Dave to catch a transient screen instruction or reuse Yes after a fault/closed attempt. [Yes-gated procedure](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/hand-yes-gate-plan.md>) Keep original motor750ms, optical4s, geometry30s/renewal6s, work150s/25plans, recovery30s and other safeguards; a744ede stays withdrawn. Root alone owns hardware. Use bounded lower-cost agents for offline tasks. Older checkpoints below remain historical.

---

<!-- pgw03-exact-reuse-prehand-closed -->
## December 5 — hand attempt stopped before movement; hardware closed

Current installed host5de2f0f/native157311792/app0.307 build308 is unchanged. Session1796512684924694000 stopped after16.521s indication with native_recovery_scope_changed; user confirms no hand movement and no hand frame was observed. First causal fault is now traced to motor-proof expiry during surface qualification; the recovery-classification repair is selected but not yet implemented. No hand recovery is qualified, and no new transport/lock/controller diagnosis follows from this stop label. Both ten-minute trials and prior stationary checks remain historical completed evidence. [Pre-hand result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-exact-reuse-prehand-result.md>)

Full OFF/accepted raw barrier, serial closure, supervisor exit, unowned port and app/camera closure passed. Current game SHA `080c10401137884c62d944b2308d566e988530d6dde6f814e55a6c829201a4cc`; reference plist SHA `69ea17f1d3e0c7fb8766b6e8220899289a4aa455eaeec3b159f2e1509ab6ea82`. Paused Black 6107.3518910827115; White 54.51870345789939. Seven accepted stones/pending White8 Q17/301, original reference identity, current calibration and all327 immutable backups are preserved. Naturally elapsed time retained; no older state restored. [Preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-exact-reuse-prehand-live-preservation.json>)

Next PG-W03: implement and qualify the typed motor-expiry recovery repair, then derive fresh session pins/readiness and use the pre-activation question/Yes procedure. Dave's current availability was confirmed; it is distinct from the next event-start Yes. No brief commentary window should be required. Existing hardware/freshness limits and a744ede withdrawal remain unchanged. PG-W05 follows; the isolated native issue/timing test diff is held unexecuted while this physical issue takes priority.

The first fault is traced: valid post-image motor proof aged beyond750ms during surface qualification and raised a hard LaserOpticalFault before the recoverable optical-age check. At the retained failure snapshot the proof age was0.769s and frame age4.175s; no later stationary encoder pair is established. Select a narrow typed motor-expiry outcome routed through existing bounded DARK/fresh-evidence recovery. Discard the expired prepared result, retain all original owner/budget/deadline checks and750ms/4s limits; invalid/future/nonfinite evidence and hardware/transport contradictions remain terminal. Shared-invariant consolidation and affected-method qualification are complete; the candidate is independently reviewed but uninstalled. [Causal diagnosis](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-exact-reuse-prehand-diagnosis.md>)

Hand-test orchestration is defined without changing observer/runtime code: one pre-activation readiness question contains the full instruction; a fresh Yes starts the existing bounded flow, the participant watches the board for Q17 then performs the hand pass, and root continuously observes. There is no hidden response deadline with hardware off. Revalidate scope at Yes; a closed/faulted attempt cannot reuse the answer. Fresh preservation/session binding is required before another run. [Yes-gated procedure](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/hand-yes-gate-plan.md>)

Dave requests architectural resolution of timing/ownership failures. Review confirms installed private computation/current-owner commit, per-operation sparse sessions, exact-token write gating and successor quiescence; no new owner or speculative lock is justified. The diagnosed gap is inconsistent expiry-outcome routing. The first typed motor-expiry candidate passed eight targeted installed-profile methods; it is uninstalled. Consolidate duplicated eligibility/scope/budget/fresh-retry invariants in the existing sole recovery owner now, preserving distinct motor/optical causes and their existing DARK policies. Reuse unchanged direct-consumer tests; rerun only affected recovery methods after extraction. Broader PG-W12 phase/outcome consolidation remains open. [Architecture review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/recovery-architecture-gap-review.md>) [Candidate review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-motor-expiry-candidate-review.md>) [Ownership review and correction](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-recovery-owner-during-command-review.md>) [Eight-method result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-motor-expiry-targeted-run.json>)

PG-W03 shared expiry recovery is implemented, offline-qualified and independently reviewed in production commit `cffe75bec4fe5580efe7ca03b05692f6bcd23884`; it is not installed. Eight distinct targeted methods are covered: three unchanged direct-consumer results reused with AST equivalence, plus five affected recovery methods rerun after consolidation. This is not a new eight-method aggregate or physical qualification. One existing recovery owner now shares eligibility/scope/budget/deadline checks while motor expiry mandates DARK/fresh reacquisition and optical expiry retains its existing reserve rule. Both750ms/4s limits, original timestamps and terminal hardware/invalid-evidence behavior remain unchanged. Next prepare/review the host-only package and guarded installation against current closed preservation, then derive fresh hand-test pins and use the Yes-gated procedure. No native rebuild or duplicate endurance trial is required by this checkpoint. [Root qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-motor-expiry-root-qualification.json>) [Independent candidate review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw03-motor-expiry-candidate-review.md>)

---

<!-- pgw08-exact-reuse-physical -->
## December 5 — exact numerical reuse physically checked; hardware closed

Installed host `5de2f0f133a5147db60a1721553df37b95f091b7` completed the bounded stationary Q17 check: 75.088 seconds, 91.277% observed provisional indication, 112 center observations, 8 lit geometry renewals and 2 DARK refreshes. Active work was 9.785796 seconds with zero correction plans. Full OFF, accepted raw barrier, serial closure, supervisor exit, unowned port and app/camera closure pass. The worker ended `cancelled` / `Obsolete result` at the bounded shutdown; no monitor fault rows or runtime serial-failure receipts occurred. [Physical result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw08-exact-reuse-stationary-result.md>)

Current game SHA `27237abf97db37931a6bf7b3600a9a35947d77e33d7fd85284fa02d1d7d97443`; reference plist SHA `2bff5d8c16c442b1f2438a4929d7f3d0a663db7c13156bc8a11617e74e74177b`. Paused Black 6071.064998957794; White 54.51870345789939. Seven accepted stones and pending White8 Q17/301, original reference identity/image/calibration, current tracked calibration and all 327 immutable backups are preserved. Naturally elapsed clocks and persisted state were retained; nothing was restored to older helper pins. [Preservation receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw08-exact-reuse-stationary-live-preservation.json>)

This completes the selected PG-W08 exact numerical reuse implementation, offline qualification, installation and bounded stationary verification. It does not establish a whole-camera speedup, a scheduling guarantee, hand recovery, normal-play continuity or informative calibration learning. Both earlier ten-minute endurance milestones remain complete. Native 157311792 / app 0.307 build 308, all numerical safeguards and the withdrawal of a744ede remain unchanged.

PG-W03 hand recovery remains first, followed by PG-W05 occupied-board/normal-play continuity. Fresh exact-reuse-hand-followup is bound to this installation and closed preservation state. Two targeted binding/control checks and root read-only offline preflight pass; the participant gate, 75-second observer, game guard and OFF behavior remain unchanged. [Hand preflight](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw08-exact-reuse-hand-offline-preflight.json>) [Binding review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw08-exact-reuse-hand-root-review.json>) Current participant availability and actual setup/readiness remain prerequisites for an explicit hand instruction; no new physical session is open. The previous availability question is unanswered; no deliberate hand movement was requested or observed in this trial. Broader caches and approximate frame skipping remain proposals; they have no runtime or physical acceptance from this result.

Independent review accepts the bounded result, shutdown and preservation. All 112 center-surface receipts were calibration-observation eligible; serialized learning remained disabled and no completed-motion response fit occurred. [Independent physical review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw08-exact-reuse-stationary-independent-review.md>)

PG-W09 offline checkpoint while participant availability is pending: its frozen saved-image mechanism run completed once under root authorization. It covered 3 originals, 38 generated derivatives, 39 primary comparisons and 16 adjacent diagnostics. Outputs passed pin, count, tile-hash and CSV-cap audits. Process RSS exceeded the modeled-array estimate; no process memory guarantee is claimed. The result is diagnostic only: natural labeled event data is still missing, and there is no runtime, physical or approximate-skip acceptance. PG-W03 hand recovery and PG-W05 normal-play remain ahead. [Result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw09-shadow-result.md>)

<a id="current-offline-checkpoint--december-5"></a>

## Historical offline checkpoint — December 5

PG-W10 source-path audit and one bounded synthetic observability experiment are complete (initial serialization failure plus one authorized output-only retry; no additional regression suites) against installed host5de2f0f/native157311792. Existing geometry-loss recovery clears learned patches/current selection/pending travel before DARK, then requires fresh fit and optical anchor; ordinary compatible target reuse remains covered by the a167041a staged tests reused in the audit. Two separately learned hypothetical responses shared one exact dot/pose anchor but predicted different off-anchor motion; this establishes a finite one-point observability limit, not a live failure or changed-setup transfer. The proposed component-preservation contract is staged for review and is not current runtime policy. The next evidence dependency is independent component-change and transported-response qualification before choosing consumer changes. Authority loss revokes active use; it does not, by itself, mean retained patch data was deleted. PG-W10/GEO-07 compensation remains unimplemented and independent/combined movement physically unqualified. CAL-01 setup/identity remains implemented. No additional regression suites or physical actions occurred; limits were unchanged. See [source audit](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw10-current-path-audit.md>), [observability result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/pgw10-observability/observability-result.md>), [proposed contract](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/pgw10-observability/component-contract-addendum.md>), and current ordered [roadmap](</Users/Dave/SGFPlayerClean/PhysicalGo/Documentation/ImplementationRoadmap.md>).

PG-W14 checkpoint: all 105 historical inventory entries now distinguish dated instructions from underlying status. Reconciliation remains partial; unknown historical incidents are not newly established failures. Current native issue/recording behavior applies to live play. A lower-cost agent is adding a narrowly selected offline test for the Dec 1 ordered-stage-after-hand branch in isolated installed-native source. No test result, production change or installation follows yet. [Partial reconciliation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/documentation/pgw14-reconciliation/pgw14-requirements-reconciliation-v2.md>) [Coverage ledger](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/documentation/pgw14-reconciliation/pgw14-coverage-ledger-v2.json>)

PG-W14 execution checkpoint: selected issue/timing tests have not executed. A compiler-cache permission error was followed by one unchanged-input cache-only retry, stopped at 180 seconds with no test output; root verified no surviving matching processes. Test additions are being completed before another bounded compile is selected. Historical triage maps 47 chronology headings and two grouped entries without opening new features; preserving recovery/timing provenance and unknown-clock/SGF state remains current scope. [Compile-attempt receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/pgw14-native-qualification/validation/pgw14-live-position-issues/qualification-receipt.md>) [Historical-entry triage](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/documentation/pgw14-reconciliation/pgw14-insufficient-evidence-review.md>)

### Historical installed-state snapshot (prior handoff context)

The detailed installation/game-state block below is retained from an earlier checkpoint and was not revalidated by this PG-W10 offline work. Consult the IntegrationChecklist for current physical state.

Physical Go0.303/build304 is installed and independently verified, from native
`e645a5226f4999d1c6ba01d987a7eb223464ca31`. Binary SHA-256:
`cb045e4746a4e097bdf03a89cd24736e5b26c0df078ea73a24d9239399a1c562`;
Info.plist `7c181f361f73af2b532710affccb6fe4b5cf0784f847e3cf7747bc577baa9cde`.
Host successor `97106f4ae19ff4e5ef3324a43d29492ea1ab14e8`, manifest
`80aa9605425dc88acb156c4502a35e4d9d0cc85a16c55c300da5d2c551545204`, is selected at
`/Users/dave/Library/Application Support/Physical Go/LaserDriver/97106f4ae19ff4e5ef3324a43d29492ea1ab14e8-app0303-camera-pixel-reuse-v1`. Controller firmwarev44 and runtime profile are unchanged.

The app, camera, driver and observer are CLOSED. Controller fullOFF was last
verified at1796333287.9829185; no hardware was opened during this offline work.
Dave has been notified that the candidate is ready and asked whether he is at
the board. WAIT for his availability response before opening app/camera/driver.
No new READY keyword is required from him; root handles the launcher prompt
once attended. Root remains sole hardware owner. No USB reset is indicated.

Five accepted stones and the paused game are preserved byte-for-byte:
`f5447884186fed9ee0381bc9d03b83824cde3ea33ddc94981a9eb45d1c3fc3f1`.
Game25D977E1-9A0D-4D10-AD48-0F45CC0CC876; accepted points300/60/287/72/289;
six logical ledger entries include White6 R17(point320), still pending/unplaced.
Clocks Black1498.9884292925708 / White40.11891245795414. Calibration, perimeter,
empty reference, saved SGF, preferences and capture registry also passed preservation checks.

Native change reuses one exact captured CGImage's GrayFrame and raw detector
result between pending safety and full analysis. Every new capture is analyzed;
no approximate/noise frame hash is used. Current exposure, alignment, hand,
lighting and safety publication checks still execute with original capture
ages. All11 focused native suites passed, including64 cache checks; four Python
build/provenance/storage suites passed43 tests (initial skipped-smoke log retained,
then opt-in Swift smoke rerun passed). This is not the broad all-tests suite.

The endpoint loader initially rejected the new binary as designed. The reviewed
host successor admits only the exact old/new binary, source hash, source commit,
version and build tuple for the preserved b321/5882 endpoint. Historical evidence
bytes remain unchanged. Fresh encoder/geometry/dark-scene/dot checks still apply;
no new current optical authority or recovery travel is granted. All41 selected
host tests and the eight-stage exact native/host acceptance passed.

Latest actual qualified endpoint2820/2167, frame1972. The retained endpoint
binding2820/2164 with[8,5] tolerance admits recorded[0,3] drift, subject to new
startup proof. Do not replay D4/old2503/2077 or recalibrate unnecessarily.
Next attended test: launch with stage/latency tracing and the reviewed automatic
first-fault observer, verify fresh startup and R17, then hold pending White6 for
measurement before placement. Verify camera acceptance, then continue normal
play if healthy; do not routinely shut down after each accepted stone.

Installation receipt and independent final verification:
`/Users/Dave/Documents/SGF PLayer/work/camera-pixel-reuse-20261203/install-native-pair-snapshots/19764735351a4e75a7816048e2c5a1a7/install-receipt.json`
`/Users/Dave/Documents/SGF PLayer/work/camera-pixel-reuse-20261203/installation-verification.json`.
Rollback app: `/Users/dave/Applications/.PhysicalGo-0302-rollback-19764735351a4e75a7816048e2c5a1a7.app`;
prior d8d51/f416 host release remains immutable. Native and host branches are
committed/pushed only to their local origins. No cloud transfer or capture migration.

Known limitations: live latency/stability improvement remains unvalidated.
The ~13-second stale-camera recovery and ~2.7-second scheduled dark refresh costs
remain open. Warm recovery is design-only; healthy-maintenance budget commit2ac7dd2
is offline-tested but not installed. This candidate does not claim indefinitely
uninterrupted light. Package assembly had one native Apple BLAS/NumPy SIGSEGV
outside the configured launcher environment. Evidence is preserved in
`/Users/Dave/Documents/SGF PLayer/work/camera-pixel-reuse-20261203/package-numerical-crash-review.json` and the failed temporary stage.
Exact binding, complete package and installed checks passed with the existing
launcher settings OPENBLAS_NUM_THREADS=1 and OMP_NUM_THREADS=1; cause is not proven.
Use that environment consistently for host verification. Preserve the failed
receipts/logs; do not relabel this as a solved numerical-library cause.
<!-- /camera-pixel-reuse-20261203-current -->

---

# Automatic fault capture succeeded; responsiveness work required — December 3, 2026

CURRENT physical state: fullOFF verified1796333287.9829185, controller and close
errors null, driver/observer closed, game paused. App remains open with native
tracing. Five accepted points60,72,287,289,300 unchanged. White6 R17/320 remains
pending and physically empty. No placement acceptance occurred.

Second attended diagnostic run1796333051328396000 used unchanged installed
app0.302/build303 sourceb83261d, hostd8d51bd, firmwarev44 and runtime profile.
Current endpoint2820/2167, latest qualified frame1972; installed2820/2164 tolerance
[8,5] still covers it. Fresh startup checks remain required; no D4 replay, blind
return to2503/2077, unnecessary recalibration or endpoint repack for this drift.

Evidence: /Users/Dave/Documents/SGF PLayer/work/camera-autosnapshot-attended-1796332999218856000
See result.json, session.json, native-delay-audit.json and host-delay-audit.json.
First fault after145.119s from verified point (includes scheduled dark refreshes),
frame1602 captured age608.338ms with cached-check age12.922ms. Second camera
fault during automatic recovery at1796333262.634499, frame1750 age622.704ms.
The dot returned at~1796333276.6; root then paused and closed for analysis.
Worker13 had321 optical observations, worker16 none, worker19 had19. Final
worker19 spot[16.0768642,16.0913506] at2820/2167/frame1972.4363 serial writes,
0 recorded failures,0 slow completions. No USB reset indicated.

The first-fault trace archive succeeded automatically (3,121,930 bytes):
/Users/Dave/SGFPlayerClean/PhysicalGo/Captures/CameraLatency/1796332999218856000-fault-archives/first-fault-1796333247728075
Its native current file grew during copy; provenance explicitly says non-atomic.
Unlike the earlier manual snapshot, this one retains native events for the fault.
Do not mistake manifest publishedAtUnix (set before writing) for completion of
atomic publication, or a later observer read for proof of availability at a guard.
Host audits must distinguish the supervisory evidence cache from geometry input.

Native frame1602 pending-safety processing began~169ms after capture, took176.5ms
(gray95.4ms, detect44.7ms), and safety write took12.1ms, reaching~358ms capture
age. The same frame then repeated normal analysis (~89ms). New frames were
coalesced in the latest slot; frame1605 safety publication completed at
1796333247.633098. PNG prepare encoding (~166ms) ran concurrently on another
queue: do not add it to safety time or claim it blocked safety publication.
Exact OS/scheduling cause remains unproven. Pure duplicate pixel-analysis reuse
is under offline investigation; never reuse hand/lighting/authority verdicts or
renew source timestamps. Current hardware runtime has no such change.

Dave says13-second recovery is unplayable: priorities are fewer interruptions AND
shorter recovery. Previous run recovery measured12.924s OFF→confirmed light and
13.772s OFF→reverified R17. GA alone took5.704s: current firmware GA uses the
2-second normal quiet dwell, not300ms (fastSession becomes true afterward).
point_feedback performs initial dark geometry before GA, then further prelight
qualification; do not infer the generic bridge_hardware overlap path applied.
This run also measured scheduled dark intervals2.70–2.85s; optimize these too.

Fast recovery design (not implemented/installed):
/Users/Dave/Documents/SGF PLayer/work/camera-stability-20261203/short-camera-recovery-design.md
Existing v44 SB/RS may support a bounded, verified beam-off stationary hold during
brief camera staleness. Current native/host contracts REQUIRE fullOFF on staleness;
changing this needs coordinated policy, independent fresh thermal/pose supervision,
nonrenewable deadline, exact scope/lease, fresh camera/optics before relight, and
fullOFF fallback. A1–2s retention window is a design hypothesis, not validated.

Completed offline improvements: observer source9a6259d automatically archives
first-fault traces;14 tests passed, root review and this physical trigger succeeded.
Healthy-hold maintenance candidate2ac7dd2feeba0de94bc165ce0928d4d37aad4087 avoids
charging successful routine refreshes to the150s fault-recovery allowance;53+30
tests passed and source pushed to LOCAL origin. It is NOT installed, NOT physically
validated, and does not fix camera stalls. Receipt in
/Users/Dave/Documents/SGF PLayer/work/healthy-hold-maintenance-20261203/validation-receipt.json

Paused game25D977E1-9A0D-4D10-AD48-0F45CC0CC876 clocks
Black1498.9884292925708 / White40.11891245795414; gameSHA256
f5447884186fed9ee0381bc9d03b83824cde3ea33ddc94981a9eb45d1c3fc3f1.
Existing attended authorization applies; root alone controls hardware, no new
user READY keyword. Keep off when unattended. No app installation, firmware
change, desktop screenshot, capture migration/deletion or cloud transfer.
Earlier checkpoints below are historical where conflicting.

---

# Attended long hold exposed camera-cache delay — December 3, 2026

This checkpoint supersedes older physical-state entries below. Hardware is FULL
OFF, driver closed, game paused. Dave attended and requested a longer R17 hold
before placing White6. The hold lasted 273.026 seconds (including scheduled dark
refreshes) before camera_frame_stale. Five accepted points60,72,287,289,300 remain;
White6 R17/320 is still pending and physically empty. No stone was accepted.

Installed signed app0.302/build303 (source b83261d) and host d8d51bd remain selected;
manifest f416e59a7efa51f48e4a02ac0251886aa7c246f9522525ac6fd56dd45bf9073e.
Runtime profile and firmwarev44 unchanged. Current actual measured endpoint
2820/2167 remains within installed2820/2164 tolerance[8,5]. Latest fully qualified
worker18 optical sample is frame3295, spot[16.0593624,16.0873528]. No D4 replay,
blind return to2503/2077, endpoint repack solely for this drift, or recalibration.
Fresh camera/encoder checks still apply to the next attended startup.

Evidence: /Users/Dave/Documents/SGF PLayer/work/camera-traced-attended-1796331152946475000
See result.json, session.json and host-delay-audit.json. Independent second audit:
/Users/Dave/Documents/SGF PLayer/work/serial-timeout-stability-20261203/camera-fault-1796331631-audit.json
Run: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796331297262584000
The improved observer retained BOTH safety.json and latest.json through the fault
and automatic fresh_after_camera_delay recovery. Worker15 accepted614 optical
observations; worker18 accepted66 before root paused/closed for investigation.
Automatic recovery took about12.924s from confirmed OFF to illumination-confirmed
status, and13.772s to optically reverified R17 (recovery-timing.json). These are
receipt/status times, not a photodiode measurement. The later prolonged pause
was root's investigative shutdown. This is not a White6 placement/acceptance test. Final fullOFF1796331675.5519657,
controller_error and close_error null.7294 serial writes,0 failures,0 slow
completions. No USB reset is indicated by this result.

The proximate failure was delayed host safety-cache refresh: frame2880 remained
cached while a read taking288ms returned newer frame2883. Recorded capture age
at the guard was683–687ms, beyond the unchanged600ms limit. The read consumed
only1.23ms measured thread CPU; symlink/open/read wall times were61/86/135ms.
Nearby request/status I/O also stalled. This supports refresh/scheduling delay,
not a proven camera producer failure, USB cause or kernel/filesystem root cause.
The monitor reads are non-atomic; approximate guard time was derived, not directly
logged. Do not overstate exact native-publication versus guard ordering.

Native traces rotated before manual preservation: earliest retained native event
1796331635.149867 is AFTER the fault. No native stage timing for frame2880/2883
survives. Host rows survive with exact eventSequence/domain/hash provenance.
Trace snapshots are non-atomic, incomplete rolling records, not a complete run.
Next test needs automatic first-fault trace preservation before claiming camera
callback/analysis/main-queue diagnosis. Keep native/host clock domains separate.

The hold did NOT exhaust its active-work budget: worker15 spent24.153s of150s,
with0 correction plans. Separately, current scheduled dark refreshes do debit that
budget, so sufficiently long healthy waiting can eventually exhaust it. Dave
expects healthy pending guidance to keep waiting. An offline maintenance-policy
candidate is being prepared; it is not installed or physically validated. Preserve
freshness, leases, thermal limits and bounded fault/drift recovery. Never interpret
indefinite healthy waiting as permission to ignore stale or obstructed evidence.

Saved game25D977E1-9A0D-4D10-AD48-0F45CC0CC876, paused clocks
Black1300.85675595887 / White40.11891245795414; gameSHA256
8d2a121c4c43f20374c4b37ddde83af56aac3c7ea7b7eb71a4a220f206ba8149.
App remains open with opt-in native trace environment; driver and observer are
closed. Do not mistake camera-only publication for active controller authority.
Existing attended authorization applies; no new user READY keyword. Root owns
hardware. Continue normal multi-stone play after eventual White6 acceptance;
shutdown here was for this fault investigation, not a per-stone requirement.
No app install, firmware change, desktop screenshot, capture migration/deletion
or cloud transfer. Older overnight tool receipt filename is host-validation.json,
not host-tools-validation.json. Earlier checkpoints below are historical.

---

# Offline camera investigation: next attended diagnostic test prepared — December 3, 2026

Dave went to bed and explicitly authorized offline work only; keep hardware OFF.
Installed app0.302/build303 (source b83261d) and host d8d51bd/manifest
f416e59a7efa51f48e4a02ac0251886aa7c246f9522525ac6fd56dd45bf9073e remain selected.
Offline verification of that exact pair and runtime profile passed. No app,
controller, camera or serial session was started during the overnight work.
The 600ms camera freshness policy and automatic guarded recovery are unchanged.

Next-session instructions and evidence:
/Users/Dave/Documents/SGF PLayer/work/camera-stability-20261203/next-physical-test.txt
See readiness.json, installed-verification.json, installed-native-trace-source.json,
worker174-endpoint-review.json, observer-review.json and host-tools-validation.json.

Correction to the previous handoff: no new endpoint repack is needed merely for
pose2820/2167. Direct replay of the INSTALLED endpoint2820/2164 admits that pose
within its existing[8,5]count tolerance and worker174's exact White6/R17 scope.
Fresh camera and encoder checks still apply at startup; no D4 replay or unnecessary
recalibration. Frame1291 is last fully qualified; later1295 is not a new anchor.

Correction to the initial camera audit: supervision prefers frames/safety.json;
the old observer recorded only optical frames/latest.json. The exception itself
proves cached safety evidence exceeded600ms, but optical-frame cadence does not
prove the safety publisher stalled. Exact camera/callback/analysis/publication/
host scheduling cause remains unresolved. See previous work's
camera-stale-source-correction.json; do not repeat the stronger earlier inference.

Fixed the offline observer: records BOTH safety and optical metadata, continues
through faults/OFF/recovery, reads no images, creates private exclusive output,
and bounds rows/file size. Five tests passed and independent review passed.
New camera timing summarizer includes camera, image and safety-publication events,
keeps native/host clock domains separate and reports missing/dropped trace data.
Six tests passed. Host tools committed/pushed to LOCAL origin, source373d2d8.
No installed controller/host runtime behavior was changed by these tools.

The existing exact installed native source already has the opt-in timing hooks:
PHYSICAL_GO_LATENCY_TRACE_DIRECTORY=<new unique shared-root trace directory>
PHYSICAL_GO_CAMERA_STAGE_TRACE=1
Enable these in the actual app's launch environment at the NEXT attended session,
and the same trace directory in the driver environment. Do not launch now or
assume changing shell variables affects the already-running app. Additional
callback/drop/queue diagnostics are a separate SOURCE candidate, not installed.
Independent source review passed;31 delivery and16 diagnostics checks passed.
Candidate and exact installed-source baseline each passed26 synthetic pipeline
checks in the same escalated environment. The initial sandbox presentation-test
assertion failure is retained; its cause is unproven. Candidate sourcecb4bc4e1f161fd92f8181cd1f0926d3fdb928de4
is committed/pushed to LOCAL origin, not installed or packaged as a signed app.
See native-review.json and native-validation/test-receipt.json. No physical
timing improvement or camera-delay root-cause fix is claimed.

Next attended sequence: preserve paused game; restart SAME app with trace env;
verify native events/fresh camera, then normal reviewed launcher/preflight under
existing authorization (no new user READY keyword). Root supplies launcher READY.
Hold R17 about2minutes, then White6 placement/camera acceptance and more moves if
stable/time allows. Use the improved observer through final OFF. Retain both
current and previous native/host trace files promptly after an interruption.

Final physical state remains fullOFF at1796296979.3153782, controller/close errors
null. Five accepted points60,72,287,289,300; White6 R17/320 pending and empty.
Game25D977E1-9A0D-4D10-AD48-0F45CC0CC876 remains paused; clocks
Black971.0124786673114/White40.11891245795414; gameSHA256
81e1c24caea5618c89340a65f5b234ee9ee6f7bcccdc4ae8a9a233d5d131102b.
No screenshots, capture migration/deletion/cloud transfer, calibration or firmware
changes. Automatic approval review rejected the repository-prescribed script
that persistently disables recording/warning settings; it did not execute, and
app settings were left unchanged. Offline source/testing work was unaffected.
Earlier checkpoints below are historical where conflicting.

---

# Attended hold reached 82 seconds; camera-delay flicker captured — December 3, 2026

This checkpoint supersedes older source-only/host/endpoint statements below.
Installed selected host: d8d51bd537aafd33db21e4e3f8458e0669f6c151.
Manifest: f416e59a7efa51f48e4a02ac0251886aa7c246f9522525ac6fd56dd45bf9073e.
Signed app0.302/build303, firmwarev44 and external runtime profile unchanged.
Evidence folder: /Users/Dave/Documents/SGF PLayer/work/serial-timeout-stability-20261203
See host-install-receipt.json, review.json, release-validation.json, attended-result.json.
The independent831-file package review passed.118 recovery/binding/holding tests
and8 paired stages passed on d8d5. The prior235 transport tests cover unchanged
production hashes. No new full-suite run is claimed. Source pushed to LOCAL origin.

Dave extended his ten-minute window by a few minutes and requested a hold before
placement. Run1796296792948791000 started from admitted2820/2164 and reached
R17 promptly, with camera-only frame387 confirming the dot and five stones.
The first worker accepted184 optical observations and held near R17 for82.30s
before camera_frame_stale at1796296941.117095. Frame972 capture age610.75ms
exceeded600ms; publication age307.38ms, cached-check age69.34ms. This was a
camera freshness stop, NOT the earlier serial completion timeout. The app
submitted reason fresh_after_camera_delay, sequence174, and the dot recovered
without another root Retry/Resume. Dave observed it disappear and return.
The second worker accepted46 observations before root paused and closed.

Final controller fullOFF verified1796296979.3153782; controller_error and
close_error null, receiver closed.3217 serial writes,0 runtime serial failures,
0 slow completions. The new200ms ACK allowance was not exercised in this short
physical run; do not claim physical proof that it fixes long-run stability.
Launcher receipt: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796296792948791000/launcher-result.json
Launcher SHA256 ce1b1025019894e7b099e79c6b6afed96d2f9638c2c7d4306fa8a6bc248a562d.
The read-only attended monitor stopped at the first fault; later recovery is
proved by worker174 and direct status reads, not by continuous monitor coverage.

White6 R17/320 remains pending; only five points60,72,287,289,300 are accepted.
Game25D977E1-9A0D-4D10-AD48-0F45CC0CC876 is paused, clocks
Black971.0124786673114/White40.11891245795414. Saved-game SHA256
81e1c24caea5618c89340a65f5b234ee9ee6f7bcccdc4ae8a9a233d5d131102b.
Latest accepted optical pose2820/2167/frame1291 differs from installed endpoint
2820/2164. Last POSE replied2820/2167. Review/repackage this stationary endpoint
and clean shutdown before next launch; do not blindly launch an old binding.
Do not replay D4 or recalibrate solely for this camera/host timing issue.

Offline audits completed: camera-stale-audit.json and camera-stale-recovery-audit.json
(in the evidence folder above). A recent metadata check still saw frame972;
the latest-frame stream stopped advancing long enough to exceed600ms. The
record cannot distinguish camera callback loss, native publishing delay or host
scheduling. Automatic same-target recovery is intentional in the exact pinned
native source/tests: confirmed OFF plus three fresh clear frames and target
verification. Do not disable that policy merely because the dot recovered.
Next: trace camera callbacks/analysis/publication and host metadata refresh
through another attended hold; retain600ms protection. No speculative timeout
relaxation or unvalidated camera-path code change was made.
Next physical test only when Dave is present again: fresh camera/pose admission,
R17 hold, White6 placement and verified acceptance, then normal several-move play.
Existing authorization applies; no new user READY keyword or USB reset is
required by present evidence. Root remains sole hardware owner. No routine
shutdown per successful stone; tonight stopped for fault investigation/bedtime.
Native click/adequate publication remains deferred. No calibration change,
firmware flash, app replacement, desktop screenshot, capture move/delete/upload.
Earlier entries below are historical where conflicting.

---

# Serial ACK timing mitigation validated offline — December 3, 2026

New source b2d8cf3c20970d76bea6a977b33b3ae61585d61b on branch
codex/serial-timeout-stability-20261203 is committed and pushed to the existing
LOCAL origin. It is NOT installed. Selected physical host remains b32131a,
manifest5882a5e1935e027e2bf276dcdf525d524fc0d90a68b9c1c039c03bf7e1950b82.
No runtime-profile, signed-app, firmware, calibration, board or hardware change.

Dave requested delegated timeout investigation and a reliability fix. Cheaper
agents audited history, built a hardware-free pipe reproduction and reviewed
source; root implemented and validated the change. Exactly100ms was a fixed
conservative dispatch/completion limit; no empirical derivation was found. The
physical155ms failure's exact OS/USB/GIL cause remains unresolved. TA is a causal
thermal ACK, NOT a state query (QG is the state query); it cannot command light
or movement. Some earlier notes used the word query imprecisely.

In a deliberately stressed nonblocking-pipe comparison with actual Controller
and LeaseGate code, old b321 reported51/100 completion failures after the peer
had received the ACK; initial candidate had0/100. A final100-trial run against
the exact final source and selected runtime profile also had0errors. Both old
and new versions rejected late validation and full-pipe backpressure without
sending ACK bytes. This proves a host scheduling failure mechanism is possible;
it does not identify this physical run's exact cause or estimate production
failure rates. The initial exploratory empty-pipe probe used blocking TX; rely
on comparison.json and final-profile-stress.json for the nonblocking evidence.

Selected/default policy:100ms still bounds validation, dispatch, retries and
partial writes. Only a fully completed, syntactically valid TA with an actual-
write validator can return before200ms. No extra write/retry occurs after100ms.
Other commands, unguarded ACKs, late partials and >=200ms completion still fault.
The service checks current authority and original telemetry age again before
recording the ACK with its original dispatch timestamp; session end is fenced
by the session lock. Controller400ms heartbeat,750ms telemetry freshness and
1500ms ACK limits remain unchanged. Values are configurable, not universal caps;
no setting above200ms is validated by this work. Neither Python completion
check imposes a hard scheduling/syscall bound.

Slow-success counters/max and bounded last8slow completions now supplement
first8failures and last64writes; the final deduplicated snapshot allows80rows
and preserves the recent OFF tail. A future attended soak can measure use of
the allowance instead of silently hiding delayed writes.

235 transport/gameplay/runtime/shutdown tests PASS; the recorded155ms regression
fails on the old writer and passes on the successor. Independent source review
passed against exact production hashes. Validation, raw experiments and source:
/Users/Dave/Documents/SGF PLayer/work/serial-timeout-stability-20261203
See validation.json, source-review.json, final-profile-stress.json, comparison.json.
No claim of current-source full-suite, app-pair packaging or physical validation.

Next integration: admit and package the latest measured hold2820/2164/frame981
with the clean launcher OFF receipt from run1796293039154477000, verify the
exact host/app package, install, then perform attended hand-entry/placement and
several-move monitored holding tests. Do not launch the currently selected
2802/2185 binding at the newer pose. Keep the physical recovery separate from
host timing tolerance; no blind pose return, D4 replay or unnecessary calibration.

Hardware remains fullOFF at1796293210.5868804, no driver running. Five accepted
stones300,60,287,72,289 remain; White6 point320/R17 is pending and empty. Paused
game25D977E1-9A0D-4D10-AD48-0F45CC0CC876, clocks
Black841.0093165840954/White40.11891245795414, gameSHA256
8ced4722e274c7e101d09a4b5c81a516d0f0270df4a8eee40b45d35f5292d994.
Existing attended authorization applies; no new user READY or USB reset is
required by current evidence. Root owns hardware. Dave wants continued normal
play after White6 acceptance, not routine shutdown after every successful stone.
Capture storage unchanged; no screenshots, migration, deletion or cloud transfer.
Earlier checkpoints below are historical where conflicting.

---

# R17 reached; separate serial timing stop before placement — December 3, 2026

Installed and selected host b32131a0198ebc4f951ecf593a5ad50d8afc17c8, manifest
5882a5e1935e027e2bf276dcdf525d524fc0d90a68b9c1c039c03bf7e1950b82.
Signed app0.302/build303 and firmwarev44 unchanged.114 focused recovery,
binding, holding and transport tests passed; all8 paired stages passed. The
independent819-file package review passed.1848 full-suite tests belong to the
inherited eb81 baseline, not a new full run for b321. Runtime profile unchanged.

Physical run1796293039154477000 successfully recovered from2802/2185,
reached White6 R17 within48.44 active seconds/9 correction plans, and held
within0.2cells for about40seconds.107 accepted observations,96 within0.2cells;
best0.1571, final0.1825cells. There were2 feedback_dark_move events; do not
confuse9 correction plans with9 completed dark moves. Last accepted optical
sample frame981, actual pose2820/2164, spot board[15.976512,16.181005].
Camera-only frames745/756/767 visibly show the R17 dot. Native click/adequate
publication remains deliberately deferred; this is experimental optical arrival.

Before Dave placed White6, the supervisor's thermal-query write
TAA7DF1A79733 returned14/14bytes after155.4ms against100ms deadline, raising
laser_transport_fault / Serial write completion exceeded deadline. Write window
154.8ms, thread CPU0.076ms; the record cannot distinguish kernel/USB delay from
host descheduling/GIL reacquisition. No zero/partial write or would-block retry.
No controller hardware error was recorded; last thermal sample18/19C.
At the initiating fault, camera metadata still reported alignmentValid=true and
handObstructed=false (frame988). Dave had leaned to fetch a stone and had not
placed it; do not blame hand obstruction. Later camera_unverified/OFF requests
and worker status cancelled/Operation cancelled are aftermath, not root cause.

App automatically paused. Root closed the driver and verified fullOFF at
1796293210.5868804, controller_error=null, close_error=null. No driver or monitor
is running. USB reset is not required by the current evidence. Preserve FIVE
accepted stones300,60,287,72,289. White6 point320/R17 remains pending and empty.
Game25D977E1-9A0D-4D10-AD48-0F45CC0CC876 paused clocks
Black841.0093165840954/White40.11891245795414; gameSHA256
8ced4722e274c7e101d09a4b5c81a516d0f0270df4a8eee40b45d35f5292d994.

IMPORTANT: installed startup evidence still binds2802/2185, while the latest
verified held pose is2820/2164. Do not blindly relaunch or return to an old pose.
Investigate the100ms write deadline and held-endpoint recovery before retry;
do not simply label late delivery successful, widen timing, or claim a physical
USB cause from this trace. Preserve independent camera, telemetry and controller
guards. Need a reviewed recovery using this latest measured hold and clean OFF;
existing source does not admit this cancelled-worker/transport-fault sequence.
No D4 replay or routine recalibration. Existing attended authorization applies;
no extra user READY keyword. Keep hardware OFF until the next attended start.

Dave wants several stones in one monitored session. Do NOT routinely shut down
after each successful stone; continue normal Black7/White8 after camera accepts
White6. This session ended because of the communications fault. No new stone
was accepted. Persistent learning remains disabled; retained data are evidence.

Evidence and source/release receipts:
/Users/Dave/Documents/SGF PLayer/work/white6-budget-recovery-20261203
Physical result: physical-trial-result.json; install: host-install-receipt.json.
Worker: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796293039154477000/events/1796293080642540000-feedback-157/result.json
WorkerSHA256 fc5ce3e39c9df86e1d1cd901596a4abe51f5ea0c0e35ea848766be7797fb2ede
Launcher: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796293039154477000/launcher-result.json
LauncherSHA256 ccb4abb3c0ff34a0a0dd65459b0b0cce443d7a1a0716222333e387fb4c182e8c
No desktop screenshot, capture migration/deletion/upload, clock reset, game
reset, firmware/app rewrite or recalibration. Earlier checkpoints below are
historical where conflicting.

---

# Startup fixed and optical approach tested — December 3, 2026

Corrected runtime-tuning hosteb81bbdabefc80695db5985beb22ed3937f89dc5 is installed and selected;
manifest599c2a29cb9dff07ca7a97cf4487a8591f78d54758e3e85e4125c72789c32237. It fixes the command condition-wait indentation
regression. Fresh motor admission and monitored holding PASSED physically on
this release. New paired encoder readings and optical startup matched2503/2077.
All24 optical measurements were accepted with original image ages0.247–0.360s.
There were24 bounded dark moves. No heartbeat/controller error recurred.

The attempt stopped at the150s finite feedback work allowance before a verified
R17 indication. Error decreased from4.495cells to a best0.964cells; last optical
measurement was0.999cells away, at pose2825/2190/frame1593. A final dark move
then completed to2802/2185; its landing was NOT optically measured before the
budget stop. Do not describe this as White6 target/placement success or infer
that the final endpoint is on target. Actual moves and exact frames are retained.

IMPORTANT: the last completed endpoint is now2802/2185. The installed package
still binds2503/2077. Do NOT blindly relaunch that startup, return motors to the
old pose, replay D4, or place another Black stone. Prepare reviewed recovery
from the new endpoint with fresh pose, geometry and optics. Existing endpoint
replay is pinned to earlier optical-failure sequences and does not yet admit
this budget-expiry-after-PREPARE sequence. Merely editing runtime settings
cannot update the provenance or authorize a new recovery path.

Root verified automatic pause and closed the driver with fullOFF at
1796291405.674636; no controller/close error. All209 logged thermal pairs
have hardwareError0; maximum temperature19C. USB may stay connected.
Preserve FIVE accepted points300,60,287,72,289 and pending White6 point320/R17
empty. Same game25D977E1-9A0D-4D10-AD48-0F45CC0CC876, clocks paused at
Black741.832095167134/White40.11891245795414. Saved gameSHA256
7c845ca51e71f03a18ba3678eab700f7975a640ff568b1a482debb1b2f4bf42c.

The one-line host fix and asynchronous receiver regression are committed in
/Users/Dave/Documents/SGF PLayer/work/runtime-tuning-20261203-attended/source.
A clean full run passed1848tests/65skips; all8paired stages passed, with an
independent exact813-file package review. Initial restricted full run had two
macOS access errors (Swift builder/local test socket); unchanged-source normal
access rerun passed. Earlier bridge-only attempts lacked historical fixtures;
a new test-only alias preserves their original paths. These failed attempts
remain recorded; do not call them clean runs. No installed app/firmware change.

The original external runtime profile is unchanged: extent1000px, area1000000px²,
other baseline values including2s processing window. Frozen effective hash
327deb7a4b3db2b70dc2848443a124ee20a365cb9021d0bb9eba3b04a84c4f94.
Native click/final-indication remains deferred; persistent learning is disabled.
Signed app0.302/build303, firmwarev44, calibration, D4 evidence and shared capture
root are preserved. Installation changed only host selectors plus the new host
directory; all212protected files were checked. No clock reset, stone removal,
recalibration, desktop screenshot, capture move/delete/upload or storage migration.

Existing attended authorization requires no new READY keyword. Hardware stays
OFF while recovery/convergence is reviewed. Root remains sole hardware owner.
Outcome: /Users/Dave/Documents/SGF PLayer/work/runtime-tuning-20261203-attended/physical-trial-result.json
Install: /Users/Dave/Documents/SGF PLayer/work/runtime-tuning-20261203-attended/host-install-receipt.json
Validation: /Users/Dave/Documents/SGF PLayer/work/runtime-tuning-20261203-attended/validation.json
Review: /Users/Dave/Documents/SGF PLayer/work/runtime-tuning-20261203-attended/review.json
Worker: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796291191749984000/events/1796291225685174000-feedback-143/result.json
Shutdown: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796291191749984000/launcher-result.json
Earlier checkpoints below are historical where conflicting.

---

# Runtime-tuning startup fault reproduced — December 3, 2026

Hardware is closed/full OFF at 1796289713.476877; app is paused. Two
attended attempts on installed host3d5642ca6b3026628cae9046f37e0dabd54316f1
stopped during motor admission with RESULT ERROR reason=heartbeat_timeout
gpio_high_ms=0. Dave reset both USB devices between attempts; the second still
failed. No R17 indication or placement was verified. Do not relaunch this
faulty release or treat reset alone as a remedy. Controller fault is latched.

Preserve all five accepted stones300,60,287,72,289. White6 point320/R17 remains
pending and empty in game25D977E1-9A0D-4D10-AD48-0F45CC0CC876. Clocks paused
at Black579.2655351255089/White40.11891245795414; saved gameSHA256
331bfdab3a61c04440de1373dfdf9e48ec8533efec15461e941e586f6ff16dae. Native pause reason is arming_timeout; controller reports
heartbeat_timeout. No fresh pose/endpoint was retained.2503/2077 remains the
last recorded endpoint, requiring fresh encoder/geometry/optical checks before
movement. Never remove/replay D4 or recalibrate solely to restart.

Offline root diagnosis and independent review found a regression in the runtime
settings conversion: GatedController.command condition.wait was dedented outside
its unbroken while loop. The loop holds the serial condition lock and starves the
receiver; the receiver cannot process replies or continue to its next heartbeat.
A threaded test of the actual adapter fails on the installed code and passes
with the wait restored inside the loop. Existing synchronous fake replies missed
this path. This strongly explains the startup failure mechanism; the exact
on-device missed heartbeat was lost from the rolling64-write shutdown tail.
No optical size-setting conclusion follows from these admission failures.

Source-only correction eb81bbd in /Users/Dave/Documents/SGF PLayer/work/runtime-tuning-20261203-attended/source is under validation; it is NOT
installed at this checkpoint. All limits, profile values, app0.302/build303,
firmwarev44 and calibration are unchanged. Keep hardwareOFF until the corrected
host has completed release review, installation and a controller reset. Existing
attended authorization still needs no new READY keyword. Root owns hardware.

Evidence: /Users/Dave/Documents/SGF PLayer/work/runtime-tuning-20261203-attended
Attempt1: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796289166868159000
Attempt2: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796289584869752000
The second run includes attended-startup-monitor.jsonl. FullOFF receipts, frozen
profiles and all historical endpoint/D4 evidence remain intact. No screenshot,
recording migration/deletion/upload, app relaunch or clock reset occurred.
Earlier checkpoints below are historical where conflicting.

---

# Runtime tuning installed — December 3, 2026

Selected host 3d5642ca6b3026628cae9046f37e0dabd54316f1; manifest 9cf99dbf0f485491d774bea2f2c80370163f3849437a64413f0c23ccfa1a4cc0.
The signed app0.302/build303 and firmwarev44 are unchanged. Hardware remains
closed/full OFF at the last confirmed receipt1796283406.034893; no new hardware
operation was performed for this installation. USB remains connected.

Edit /Users/Dave/Documents/SGF PLayer/work/runtime-tuning-20261202/runtime-settings.json to change any of the890 cataloged host settings.
Changes take effect at the next driver start without an app build, firmware build,
or host repackaging. The selected file is outside the immutable release; each
run saves its frozen effective profile and hash. The initial experiment sets
point_vision.maximum_single_frame_spot_extent=1000px and
point_vision.maximum_single_frame_spot_area=1000000px². Other values retain their
baseline defaults, including the2s processed-image window. Retained frame224
passes offline with center1138.575,746.934. No physical indication or placement
is claimed. Native final-indication/click remains deferred.

This is host runtime tuning. Native-app and firmware compiled limits remain
unchanged and are separately inventoried; host values do not override them.
The table and instructions are at:
/Users/Dave/Documents/SGF PLayer/work/runtime-tuning-20261202/source/Firmware/RuntimeLimits.md
/Users/Dave/Documents/SGF PLayer/work/runtime-tuning-20261202/source/Firmware/RuntimeTuning.md
/Users/Dave/Documents/SGF PLayer/work/runtime-tuning-20261202/source/Firmware/NativeFirmwareLimits.txt

Preserve accepted points300,60,287,72,289; White6 point320/R17 is logically pending
and physically empty. Game25D977E1-9A0D-4D10-AD48-0F45CC0CC876 remains paused at
Black553.0903748339042/White40.11891245795414. Saved game hash1a36906adaa309468356fc55288896f5e759d8c526ad037ae03e7fc3de33f41c.
All212 protected paths were checked; only host selectors changed. Original D4
and calibration evidence are preserved. Never remove/replay D4 or restart a game
for this update. Startup binds the latest measured dark endpoint2503/2077,
with accepted historical frame167 at2450/2079 and the exact9e93915 failure receipt.
Fresh encoder/geometry/optical checks remain required before new movement.

The final full suite passed 1846 tests with65 skips,
zero failures/errors, in one clean run; all8 paired stages passed. The earlier
failed migration run is retained as host-validation.log; fixes and the clean
rerun are recorded in host-validation-final.log. Calibration/driver defaults
were restored where the first pass accidentally changed them. No captures were
moved, deleted or uploaded, and no desktop screenshot was taken.

No new user READY keyword is required. Existing attended authorization remains;
root owns preflight and the launcher's READY gate when the next attended test
starts. Follow /Users/Dave/Documents/SGF PLayer/work/runtime-tuning-20261202/test-plan.txt and keep hardware off until that step.

Install: /Users/Dave/Documents/SGF PLayer/work/runtime-tuning-20261202/host-install-receipt.json
Validation: /Users/Dave/Documents/SGF PLayer/work/runtime-tuning-20261202/validation.json
Review: /Users/Dave/Documents/SGF PLayer/work/runtime-tuning-20261202/review.json
Earlier conflicting checkpoints below are historical.

---

# Whole-board recovery worked; footprint-width stop — December 2, 2026

Installed host 9e939151905b94cf27d1b40a4f40ade6d19d3bcc physically recovered at fresh pose2450/2079.
Whole-board sample167 passed at0.310s image age. One bounded dark correction then
settled at2503/2077. Whole-board frame224 failed at0.346s image age with:
Single-frame spot too weak, broad, or invalid: complete optical footprint is too broad.
Neither the removed100px search circle nor the2s age policy caused this stop.
White6 has not reached a verified R17 indication or physical placement.

Root confirmed automatic pause and closed the driver with fullOFF verified at
1796283406.034893. Preserve five accepted stones300,60,287,72,289,
same game 25D977E1-9A0D-4D10-AD48-0F45CC0CC876, pending White6 point320/R17 empty.
Clocks paused at Black553.0903748339042/White40.11891245795414.
All23 thermal pairs have hardwareError0; maximum temperature16C.
No app/firmware/calibration change, clock reset, stone removal or capture migration.

IMPORTANT: current completed endpoint is now2503/2077. Installed recovery binding
still describes2450/2079 from the previous run. Do not blindly relaunch it, return
to D4, or repeat a stone placement. Review exact retained footprint pixels and
prepare fresh-pose recovery from the new endpoint before another physical attempt.
Existing attended continuation remains; no additional READY keyword is required.

Initial exact-pixel replay finds a dominant412px component,34x21px bounds, with
338 red pixels and only7/4/3px rivals. Width34 exceeds the fixed33px limit by1px.
This supports reviewing the size cutoff and center/relative-strength policy;
it is not proof that webcam gain caused the halo. No further detector changes
or physical retry have been made after this stop. See the offline diagnosis.

Outcome: /Users/Dave/Documents/SGF PLayer/work/white6-boardwide-20261202/physical-trial-result.json
Saved game: /Users/Dave/Documents/SGF PLayer/work/white6-boardwide-20261202/game-after-boardwide-trial.json
Worker: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796283311611948000/events/1796283348380718000-feedback-103/result.json
Shutdown: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796283311611948000/launcher-result.json
Diagnosis: /Users/Dave/Documents/SGF PLayer/work/white6-boardwide-20261202/broad-spot-diagnosis.txt

This supersedes the pre-attempt startup instructions below. Earlier evidence remains historical.

---

# Whole-board White6 recovery installed — December 2, 2026

Selected host 9e939151905b94cf27d1b40a4f40ade6d19d3bcc; manifest 352af94d3a130e463a6ede35a0b6703ff750fc845c7db9a33ec23846a9345159.
The signed app0.302/build303, firmwarev44, calibration and saved game are unchanged.
Preserve five accepted points300,60,287,72,289 and pending White6 point320/R17.
Game25D977E1-9A0D-4D10-AD48-0F45CC0CC876 remains paused; clocks at installation
Black530.3131795008667/White40.11891245795414. R17 remains physically empty.

The attended single-frame mode now searches the whole printed board instead of
clipping candidates to a100px circle around a prediction. Complete-footprint
board/image bounds, excessive-size and competing-spot checks remain. Dominant
spot selection already ignores tiny speckles; the recorded frame had467px versus
3px. Exact archived replay succeeds with whole-board search. This is not a claim
that White6 was physically indicated. The2s processed-image trial remains, native
adequate/click remains deferred, and persistent single-frame learning is disabled.

Startup replaces the old D4 cold-start policy with the pinned completed endpoint
from the preceding run. Last settled pose2450/2079; true historical optical anchor
2397/2085, frame616, original age0.26024s. Fresh endpoint encoders/current geometry
and a new optical observation are required before further movement. Never replay
D4 placement or return blindly. All original D4 evidence bytes remain preserved.

Host coverage passed 1832 tests (65 skips)
plus the point-failure script assertions; all8 paired stages passed. The raw full
run had1829 cases and2 environment errors. The four native occupancy tests and
point-failure script passed with normal macOS access on unchanged source. Do not
describe the raw full run as clean. Initial attempts remain recorded separately:
the first host run lacked historical test fixtures; its replacement uses a test
alias to their original location. The first paired attempt detected a transient
test-file edit; the final run uses frozen source. No capture migration occurred.

Driver remains closed/fullOFF1796280302.8957565 at this installation checkpoint.
USB is connected. Follow the procedure below under existing attended authorization;
no extra READY keyword. Root checks preflight and freshOFF, uses normal Retry laser
while paused, then resumes pending White6. Verify the actual R17 dot before asking
for placement. No new Black move is needed to start this recovery.

Install receipt: /Users/Dave/Documents/SGF PLayer/work/white6-boardwide-20261202/host-install-receipt.json
Validation: /Users/Dave/Documents/SGF PLayer/work/white6-boardwide-20261202/validation.json
Review: /Users/Dave/Documents/SGF PLayer/work/white6-boardwide-20261202/review.json
Procedure: /Users/Dave/Documents/SGF PLayer/work/white6-boardwide-20261202/test-plan.txt
Endpoint replay: /Users/Dave/Documents/SGF PLayer/work/white6-boardwide-20261202/endpoint-replay.json
Pixel replay: /Users/Dave/Documents/SGF PLayer/work/white6-boardwide-20261202/frame672-replay.json

Earlier checkpoints below remain historical where conflicting.

---

# Offline diagnosis of the latest trial — December 2, 2026

Exact retained-frame replay reproduces the failure at the 100px near-search
circle, not the printed-board boundary. The single component center is about
90.8px from the transformed search center; its complete bright footprint reaches
104.5px, with63 pixels outside the circle. The whole component is inside the board
polygon. This establishes why containment rejected the image, not permission to
accept it or widen the radius automatically. No parameter/source change or retry
was made. Driver remains closed/fullOFF; preserve the five stones and pending R17.
Last settled endpoint2450/2079 requires reviewed fresh-pose recovery.

Diagnosis: /Users/Dave/Documents/SGF PLayer/work/white6-fresh-scene-20261202/search-mask-diagnosis.txt

---

# Two-second physical trial stopped on optical search region — December 2, 2026

The installed host4254251609a1121ff1cf2aba59853c49b1e5d96c was physically tested.
It passed the previous stale departure gate with current occupancy evidence aged
0.679s. Fresh POSE twice confirmed the historical D4 origin1899/2334
before actual departure. Nine optical measurements succeeded during approach.
Frame672 then failed: complete optical footprint crosses the search mask.
That frame was only 0.247s old; this is not the earlier processing-age failure.
White6 did not reach a verified indication or physical placement.

Root verified the app auto-paused, then closed the driver. FullOFF is verified at
1796280302.8957565. All five accepted stones [300,60,287,72,289] remain;
White6 point320/display R17 is still pending and empty. Game ID 25D977E1-9A0D-4D10-AD48-0F45CC0CC876.
Clocks are Black530.3131795008667/White40.11891245795414; they advanced normally
during the attempt, then paused. No clock reset, replay, stone removal, app or
firmware change, recalibration or capture migration occurred. USB stays connected.

IMPORTANT: actual motor movement occurred. Last settled endpoint is2450/2079,
not1899/2334. Do not blindly relaunch the installed historical D4-origin startup,
return motors blindly, or repeat D4 placement. Diagnose retained pixels offline
and prepare a reviewed endpoint recovery using fresh pose and scene evidence.
No additional physical retry has been performed.
Dave's existing attended continuation instruction remains; no extra READY keyword.
All90 thermal pairs have hardwareError0; maximum temperature18C.

Runtime settings: the editable-profile design is recorded, but no loader exists
yet. The installed2s value is still code-owned. Proposed future profiles load at
driver startup, validate fields/units/ranges, freeze for the run, and record all
effective values with the package identity. Driver restart, not rebuild, applies
future edits. Background board checking at1–2s remains a design proposal.

Outcome: /Users/Dave/Documents/SGF PLayer/work/white6-fresh-scene-20261202/physical-trial-result.json
Saved game: /Users/Dave/Documents/SGF PLayer/work/white6-fresh-scene-20261202/game-after-two-second-trial.json
Evidence: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796280183489361000/events/1796280220205772000-feedback-89/result.json
Shutdown: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796280183489361000/launcher-result.json
Settings proposal: /Users/Dave/Documents/SGF PLayer/work/white6-fresh-scene-20261202/runtime-settings-proposal.txt

This supersedes the pre-attempt startup instructions below; retained history is unchanged.

---

# Fresh-scene / 2-second trial installed — December 2, 2026

Selected host 4254251609a1121ff1cf2aba59853c49b1e5d96c is installed side-by-side with the unchanged
signed app0.302/build303 and firmwarev44. Manifest 9bb34f9e4b54c3c2e8110922d11d275436eff30a84d8e540d70b61a591bf3212.
The five accepted stones [300,60,287,72,289] remain. White6 point320/display R17
is pending, not physically placed. Game is paused with laser_operation_fault;
pendingPlacement=true. Clocks remain Black462.74003070918843/White40.11891245795414
at installation. No game, app, calibration or firmware was rewritten or reset.

The host reuses its operation's accepted initial geometry and checks new pixels
with the existing motion/edge/native-grid proof before occupancy. Dave explicitly
requested widening processed-image freshness from0.6 to2seconds for this attended
trial. The central processed-image, current occupancy/surface and dispatch paths
now use2seconds. Hand/live-camera, heartbeat/lease, telemetry, motion and fullOFF
deadlines are separate and unchanged. Native adequate/click evidence stays600ms;
the minimal experimental profile continues to defer that cue. Actual original
frame ages are logged, never retimestamped. Training evidence is not relaxed.

Offline source/package review passed. Host coverage is complete: the full run
collected 1826 tests with 65 skips;
eight old600ms expectations failed, then all five affected modules (65 tests)
passed after test/replay-only repairs. Production code stayed unchanged. Do not
describe that raw full run as clean. All8 final paired stages passed.
Archived-frame timing is performance evidence only: full fit~1.53s, reused-frame
motion proof~15ms; estimated fresh-frame preparation+reuse+occupancy+prior broker
delay~0.47s. No live success is implied by these measurements.

The user's background-board-check proposal was evaluated: prefer sharing the
existing camera pipeline's timestamped stable/moved/unknown result over adding a
duplicate scanning process. A1–2second movement-check cadence is accepted as a
design direction; a new periodic shared-authority service is not implemented.

Driver remains closed at this installation checkpoint; last verified fullOFF
1796276382.346477. USB is connected. Next use the normal freshOFF/Retry laser
action while paused, then resume the existing pending White6. Do not replay
Black5 or another accepted move. Root verifies the actual dot before inviting
White6 placement. Dave's existing attended instruction needs no extra READY
reply; the agent acknowledges the prompt only after preflight.

Install: /Users/Dave/Documents/SGF PLayer/work/white6-fresh-scene-20261202/host-install-receipt.json
Validation: /Users/Dave/Documents/SGF PLayer/work/white6-fresh-scene-20261202/validation.json
Independent review: /Users/Dave/Documents/SGF PLayer/work/white6-fresh-scene-20261202/review.json
Procedure: /Users/Dave/Documents/SGF PLayer/work/white6-fresh-scene-20261202/test-plan.txt
Architecture assessment: /Users/Dave/Documents/SGF PLayer/work/white6-fresh-scene-20261202/board-movement-evaluation.txt

This supersedes earlier statements that the fresh-scene/2second change is not
installed. Prior failures, receipts and timestamps below remain historical.

---

<a id="current-checkpoint-black5-accepted-white6-pending--december-2-2026"></a>

# Historical checkpoint: Black5 accepted, White6 pending — December 2, 2026

Preserve FIVE physical accepted stones: points300,60,287,72,289. Same saved
game25D977E1-9A0D-4D10-AD48-0F45CC0CC876, logical moves[300,60,287,72,289,320].
White6 point320/display R17 is pending, NOT physically accepted: leave it empty.
App automatically paused after laser_operation_fault; pendingPlacement=true.
Elapsed clocks Black462.74003070918843, White40.11891245795414. Do not remove
accepted Black5, reset/replay the game or D4/D16, or manually accept White6.

Dave reconnected USB and requested continuation. The reviewed03b20d1 launcher
passed both camera/identity preflights; root acknowledged READY under existing
attendance authorization. FreshOFF and darkholding passed. All62 thermal pairs
retained1899/2334, max17C/17C, hardware errors0. Black5 then accepted normally.
White6 worker selected historical D4, resumed holding and independently queried
POSE1899/2334 twice. It failed before GOTO or any illumination command:
"Current dark occupancy frame is stale or future". Retained departure frame621
was2.045seconds old at failure capture; geometry and occupancy execute before
the unchanged600ms scene/dispatch checks. No optical White6 success is claimed.

The app had already auto-paused when root's Pause action found no matching
control. Accessibility confirmed Game paused, pending White R17 and Retry laser.
Root closed the driver: fullOFF verified at1796276382.346477, no close error.
USB may stay connected; software laserOFF/motor release verified. No separate
physical switch is established—earlier power-off meant unplugging USB.

Offline timing diagnosis is underway. Do not retry the consumed point attempt
or relax freshness/one-use/occupancy/pose guards; review a concrete continuation
before another physical launch. No extra READY keyword is required. The latest
installed app, host03b20d1, firmwarev44, calibration and shared capture root remain.

Outcome: /Users/Dave/Documents/SGF PLayer/work/white6-startup-20261202/startup-attempt3.json
Game: /Users/Dave/Documents/SGF PLayer/work/white6-startup-20261202/game-after-black5-pending-white6.json
Run: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796276284328664000
Worker: events/1796276360698486000-feedback-74/result.json

This supersedes prior four-stone, USB-absent and Black5-next checkpoints.

---

<a id="current-checkpoint-controller-usb-absent--december-2-2026"></a>

# Historical checkpoint: controller USB absent — December 2, 2026

Dave confirms physical laser power is OFF. He briefly placed Black5 but removed
it before recognition; saved game still has exactly [300,60,287,72], paused,
pendingPlacement=false, clocks Black410.9719692086801/White38.77191049978137.
Preserve these four stones. No accepted move was removed or rolled back.

Fresh restart was reviewed as eligible because the preceding targetless run
never claimed a cold-start seed. The immutable installed White6 package and
all fresh encoder/POSE guards remain required. The restart passed both camera
preflights, but after the agent acknowledged READY under existing authorization,
the controller identity check refused: expected USB controller/port unavailable.
No driver or controller was opened, and no new hardware action occurred.
Read-only IORegistry inspection confirms the expected controller is absent,
not merely on another serial port. The app remains paused. Last verified full
OFF remains1796275841.3848658 from the preceding completed shutdown.

Clarification pending: whether laser-power-off disconnected USB or used a
separate switch. Resolve actual physical connection before another launcher
attempt; no automatic retry and no additional READY keyword required.
Reviewed host03b20d1 remains installed; app/firmware/calibration unchanged.

---

# White6 startup interrupted before Black5 — December 2, 2026

Current state: same game paused at four accepted moves; preserve all four stones.
Host03b20d106dcdca73c4f8ddc4fd773ff3a77361af remains installed and reviewed.
No Black5 or point worker occurred. The first startup passed preflight and
entered dark holding with encoders1899/2334. A camera-frame delay then caused
OFF and automatic reengagement. Root paused and closed the driver rather than
continue with interrupted first-admission evidence. Full OFF verified at
1796275841.3848658; no controller error. All43 paired samples stayed1899/2334,
max temperatures16C/17C, hardware errors0. No optical White6 success is claimed.

Elapsed clocks now Black410.9719692086801, White38.77191049978137; Black to play.
The prior installation snapshot's clocks/hash are historical, not current.
Post-stop20-second camera metadata check saw153 frames, maximum capture gap
0.298seconds, no hand obstruction or invalid alignment. This does not diagnose
the earlier transient. Restart eligibility is being reviewed offline; no
automatic restart or guard relaxation is authorized by this note.

Physical laser power OFF was requested; the user said "done" and clarification
is pending. USB remains connected. No new READY keyword is required for attended
work. Source optical D4 evidence and all installed guards remain unchanged.

Evidence: /Users/Dave/Documents/SGF PLayer/work/white6-startup-20261202/startup-attempt1.json
Shutdown: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796275773423972000/launcher-result.json
Saved game: /Users/Dave/Documents/SGF PLayer/work/white6-startup-20261202/game-after-attempt1.json

This checkpoint supersedes the earlier installed-but-not-started state below.

---

# White6 continuation installed — December 2, 2026

Host 03b20d106dcdca73c4f8ddc4fd773ff3a77361af is installed side-by-side and selected by the reviewed
launcher. Manifest SHA256 626c189fddd7df67b623cf3f94d88bb2fb994ca549750e01343a4a9d1fc49625.
The signed app0.302/build303, firmwarev44, calibration, capture root and saved
four-move game are unchanged. Preserve all four accepted stones and elapsed
clocks. No new game, replay of D4/D16, or recalibration is needed.

The successor retains the historical D4 evidence and requires fresh encoder
and independent POSE agreement, current scene/vacancy and bounded departure
before first light. Admission is restricted to ordinary White6 in the same
game; the four occupied targets are excluded. Physical White6 validation is
still pending. Installation performed no controller or hardware action.

Offline validation: focused15 checks and all8 paired contract stages passed.
The full host run collected1823 cases with65 skips and one missing-fixture
module import error. After restoring exact historical fixture bytes with
provenance, the complete affected module's top-level assertions passed.
This is aggregate completed coverage, not a claim that the raw full run was
clean. Independent package review and exact installed inventories passed.

App remains open and paused at Move4, pendingPlacement=false, Black to play.
Driver remains closed at this installation checkpoint. Last verified fullOFF
was1796273897.7733467. Physical laser switch state is not freshly confirmed;
leave USB connected. Current attendance authorization requires no extra READY
reply. Root acknowledges the launcher prompt only after passing preflight.

Next procedure: /Users/Dave/Documents/SGF PLayer/work/white6-startup-20261202/test-plan.txt
Install evidence: /Users/Dave/Documents/SGF PLayer/work/white6-startup-20261202/host-install-receipt.json
Independent review: /Users/Dave/Documents/SGF PLayer/work/white6-startup-20261202/review.json
Validation detail: /Users/Dave/Documents/SGF PLayer/work/white6-startup-20261202/validation.json

This supersedes earlier statements that White6 requires an uninstalled change.
Earlier test outcomes remain historical evidence; White4 was placed before
the laser and must not be claimed as a successful optical startup.

---

# Physical test checkpoint — four accepted moves, December 2, 2026

Game25D977E1-9A0D-4D10-AD48-0F45CC0CC876 is paused at four camera-accepted
moves: Black300/B[pp], White60/W[dd], Black287/B[cp] (display Q3),
White72/W[pd] (display D16). pendingPlacement=false; no manual placement override.
Preserve ALL FOUR stones and the saved game. Clocks: Black371.4933022088371,
White38.77191049978137, Black to play. These are elapsed practice clocks; the
resumed intervals are retained, not reset. No calibration or historical move replay.

The USB controller was initially absent; Dave reconnected it and its expected
identity/port matched. Reviewed app/host pairing and camera preflights passed.
The saved historical laserRecheckReason=laser_operation_fault initially blocked
motor admission. The normal Retry laser action, with fresh OFF and a clear
camera while paused, cleared it. This recheck must be included when a restored
game carries that flag; waiting_for_clear_camera was a misleading request reason.

Targetless dark holding then worked. Fresh paired encoder telemetry matched the
historical D4 pose [1899,2334]. All144 recorded pairs retained those positions;
maximum temperatures were18C/18C, hardware errors0. Black3 was accepted while
holding; White4 was generated. Dave reports placing White4 at D16 BEFORE waiting
for the laser. The camera accepted it normally. The one logged point worker was
cancelled before recording any acquisition/confirmed dot. Do not describe this
as laser-guided White4 placement or completed independent POSE/optical startup.

Root paused after White4 and closed the driver. Latest actual full OFF receipt:
1796273897.7733467, AimControl v44 OFF, full_off_verified=true, no controller or
close error. App/camera remain open; automatic and continuous image recording,
next-game recording arming and click remain off. No desktop screenshot was taken.
Physical laser switch OFF was requested but not newly confirmed. USB should remain
connected; root clarified that the instruction referred to the physical laser
switch, not USB disconnection. Do not infer a physical switch state from software.

Installed app0.302/build303, host2f3abdc17d406aa0d568600e047ce54751eb5c30,
firmwarev44 and reviewed launcher are unchanged. Its historical D4 startup scope
is White4, now already accepted. Do not launch another ordinary point under that
scope, repeat White4, remove a stone, reset the game, or return to R18. Next ordinary
moves would be Black5/White6 and require a reviewed continuation/startup plan.
No new startup scope or release has been installed by this test.

Dave's no-redundant-READY instruction remains in effect: authorized attended work
does not require another exact-keyword reply. All hardware/preflight checks remain.

Outcome and saved state:
/Users/Dave/Documents/SGF PLayer/work/physical-test-20261202/outcome.json
/Users/Dave/Documents/SGF PLayer/work/physical-test-20261202/game-after-white4.json
Run, thermal evidence and verified shutdown:
/Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796273717996529000
Cancelled point worker:
events/1796273836974604000-feedback-28/result.json

This checkpoint supersedes earlier two-move/White4-next/current-READY statements.
Earlier records below are preserved for provenance.

---

# Attended-start procedure update — December 2, 2026

Dave requests no separate READY reply. His instruction to begin or continue the
current attended physical test is sufficient authorization through preparation
and startup; do not require an exact keyword or a repeated confirmation at the
launcher prompt. After successful preflight, the agent may acknowledge the
installed launcher's READY prompt as an execution step, with a brief notice
before controller startup. Record it as an agent acknowledgement under Dave's
existing authorization, not as a new statement from Dave.

The installed launcher/release is unchanged. Preserve all preflight, OFF
handshake, camera/hand, pose/encoder and illumination checks. Never pipe an
unconditional READY into an unreviewed launch or bypass those checks. Keep
hardware off during preparation. This does not authorize unattended operation
or automatic restart after a failed/interrupted test; ask only for genuinely
missing attendance or physical setup information, not repeated authorization.
This supersedes earlier requirements below for a fresh READY at the prompt.

Preparation has reached the installed launcher's prompt: app0.302/build303 and
camera are open, game25D977E1-9A0D-4D10-AD48-0F45CC0CC876 remains paused at two
moves, Black300/B[pp] and White60/W[dd] preserved. Camera reports two stones and
zero uncertain intersections; launcher preflight passed (grid difference3.181px).
Keep motors ready during play is selected; click, automatic diagnostic saving,
continuous recording and next-game arming are off. Controller has not opened;
no motor/laser action, recalibration, desktop screenshot or new placement.
The current-game file still matches installation SHA256
f67727d0f6693848a83fb4a52a2faa9a8eef4d63efce6c2f2a9247053b45306e.

Use the installed D4 encoder-checked startup for ordinary Black3/White4; keep
both accepted stones and do not repeat D4. The plan change itself starts no
hardware and resumes no game. Physical validation is still pending.

Updated operational plan:
/Users/Dave/Documents/SGF PLayer/work/game-position-install-20261202/test-plan.txt
Preparation receipt (historical state before this procedure update):
/Users/Dave/Documents/SGF PLayer/work/physical-test-20261202/pre-ready.json

---

# Installed holding and encoder-checked startup — December 2, 2026

Physical Go0.302/build303 and host2f3abdc17d406aa0d568600e047ce54751eb5c30
are installed and verified. Native releaseb83261d7d796331a1ea56a91a2cfeba36a76ce0b
contains the reviewed277cc05 runtime plus version/shared-capture build integration.
App binarySHA256367ab7623d7e3a9c2df1dfbdd3c91637ced43b6ab1aa7bd6efdc8031e8f44459.
Host manifestSHA256f38dd9115e5e357ac0832b277278e4a04f3e45817b1ea10a25d227f7bab43888.
Firmwarev44 unchanged. The signed app/driver pairing, all792host files, strict
signature/designated requirement and installed capture-root check passed.

APP AND DRIVER ARE CLOSED; HARDWARE REMAINS OFF. No active READY. No app relaunch,
serial access, motor/laser action, new camera session, screenshot or physical
calibration occurred. Latest actual physical fullOFF remains1796265595.0903556
plus Dave's physical-switch-OFF confirmation. Installation is not a physical test.

Preserve both accepted stones and game25D977E1-9A0D-4D10-AD48-0F45CC0CC876:
Black300/B[pp], White60/W[dd], two moves, paused, pendingPlacement=false.
Clocks Black225.6019863751717/White8.316196708008647, Black to play, no running anchor.
Saved game, calibration/reference, preferences, registry and209protectedfiles
are byte-identical. Only three protected control files changed deliberately:
appInfo.plist, reviewed launcher, current-release pointer. Quitting the already-open
old app changed only reference.savedAt; that was compared field-by-field, retained
for audit, and restored to the exact original bytes before installation.

Dave explicitly asked to try the assumption that motors have not moved. The
installed cold_start trial therefore uses original measured D4 [1899,2334] as
historical evidence, then requires NEW stationary paired encoder readings and an
independent POSE within3counts before any GOTO/PREPARE/light. A mismatch refuses
the attempt. The old D4-target-specific restart selector is disabled; no stone
removal or automatic move to the original startup anchor is requested.

The one-use startup is scoped to this game's next ordinary White4 after human
Black3. Initial targetless standby may precede the point under its fresh GA and
first H-to-RS. Cooling/re-engagement, unexpected movement or changed identity
cannot supply this startup. Current camera epoch and scene are independently
qualified; original sample timestamps/epoch are never rewritten as current.
One bounded laser-off departure, measured settlement, fresh landing vacancy
across allowed encoder drift, and a new full-board dot precede further correction.
Normal subsequent moves use continuously held in-process measurements. Expected
single-frame missing/weak/ambiguous dots get one dark stationary retry; a stale
processed prelight image gets one replacement proof. No historical move replay.

Validation:1822host tests,65skips, no failures/errors on final unchanged full run;
all8paired stages passed for2f3abdc/b83261d. The first full run hit a temporary-file
teardown race in an existing test; two targeted reruns and the final full rerun
passed without code changes.43native build/storage tests passed; signed app Swift
inputs match the reviewed runtime. Independent runtime and package reviews done.

Evidence and rollback:
/Users/Dave/Documents/SGF PLayer/work/game-position-install-20261202
install-receipt.json, validation.json, protected-after.json, package-receipt-2f3abdc1.json,
postinstall-audit.json, rollback/, replaced-installed-0301.app, test-plan.txt.
The first install preflight found a codesign stdout/stderr parser issue before
any replacement; parsing was corrected with strict checks preserved and the
second transaction completed successfully. Both logs are retained.

CaptureStorage contract acknowledged by app/release and laser/analysis owners.
Installed0.302now resolves the shared local root; no capture was moved, deleted,
uploaded or migrated. No Google Drive or registry change. App is closed and no
new capture writer is active. Automatic recording/cleanup is not part of install.

Next: keep both stones and hardwareOFF until Dave is ready. Follow test-plan.txt
and the reviewed launcher's fresh attended READY prompt. The first test checks
D4 encoder agreement before intentional aiming, then normal Black3/White4 and
holding through placement. Do not repeat White2, clear/reset the game or remove D4.
Keep motors ready during play must be selected when preparing that attended test;
installation did not change live preferences. Whole-game heat/holding, actual
encoder agreement and physical response/latency still need physical validation.

---

Earlier checkpoints are preserved for provenance; the installation above supersedes
their statements that the reviewed changes are not installed.

# Offline holding and visual recovery checkpoint — December 2, 2026

Preserve both accepted stones: Black300/B[pp] and White60/W[dd]. Game
25D977E1-9A0D-4D10-AD48-0F45CC0CC876 remains paused at two accepted moves,
pendingPlacement=false. Hardware remains OFF. No app launch, camera or serial
access, screenshot, installation, recalibration, or physical test occurred.

Committed/pushed source candidates on codex/game-position-continuity-20261202:
- Host7ad5a00c836b96ffc4170c315715a7b94f4a8d3b, including complete-spotc9bdd50.
- Native277cc0547ad9ea17cac00b43e27f6f4bdffa5983, based on current0.301 source.
Neither candidate is installed. Installed host5294298/native0.301-build302/v44
and the launcher remain unchanged. Latest actual OFF1796265595.0903556 and
Dave's physical-switch-OFF confirmation remain the only physical end receipts.

Implemented offline: retain the original measured board/motor correspondence
through monitored holding, then command one bounded laser-off departure before
finding a fresh full-board dot at the next target. Check actual settled pose,
current dark occupancy and permitted encoder drift before illumination. Never
retimestamp the old measurement, relight a known occupied old target as fallback,
or repeat that historical departure on a visual retry. Native target staging
no longer emits redundant standby revisions. Qualified hand entry and the real
native standby join one finite transition with unchanged request leases.

Dave clarified that routine visual trouble should pause and recover instead of
shutting everything down. Expected single-frame absent/weak/ambiguous dots now
get one dark stationary fresh-image retry per shared work episode. Expired
processed landing evidence gets one new proof in the same acknowledged dark cue;
at the actual SWEEP write this requires proof of zero attempted writes/bytes.
There is no additional move or motor re-engagement in those retries. Actual
loss of holding, pose/scope/transport/controller faults, independent safety loss,
and repeated failure after the allowance retain existing failure handling.
The first dark departure is single-attempt. Cold/released startup still needs
independent verification; current hardwareOFF is not a preserved powered hold.

Validation:1807host tests,65skips, no failures/errors; five native suites pass;
eight paired contract stages pass. Independent offline review included. The
first full run exposed two incomplete test fixtures; those were corrected and
the final full run passed. All212protectedfiles remain byte-identical, including
game, clocks, calibration/reference, storage registry and launcher selections.
No model learning, capture relocation/deletion/upload/migration, or path change.
Laser/analysis acknowledges CaptureStorage.md and its shared root for readers;
release resolver integration/installed-app path mismatch remain separate.

Evidence/report:
/Users/Dave/Documents/SGF PLayer/work/game-position-continuity-20261202/report.txt
Host source: /Users/Dave/Documents/SGF PLayer/work/complete-spot-20261202/source
Native source: /Users/Dave/Documents/SGF PLayer/work/game-position-continuity-20261202/native

Next: keep hardwareOFF and both stones in place. Keep motors ready during play
remains opt-in; no live preference changed. Source implementation is complete
for the scoped warm transition and specific visual retries; physical timing,
whole-game heat/holding and cold startup have not been validated by this work.
Any future installation or attended physical test needs a separate current
release plan and fresh READY at the actual launcher. No physical test is active.

---

Earlier checkpoints below are historical where they conflict with this one.

# Offline complete-spot checkpoint — December 2, 2026

Preserve the two accepted stones: Black point300 / SGFpp and White point60 / SGFdd.
Game25D977E1-9A0D-4D10-AD48-0F45CC0CC876 remains paused at two logical moves,
pendingPlacement=false, with camera-verified position. Do not re-aim occupiedD4
or request another Black move. Hardware remains OFF; no app, camera, serial,
installation, firmware, calibration, or physical test actions occurred.

Offline candidate c9bdd50c1f8695a349640e07f34b51618ebfa345, branch
codex/complete-optical-spot-20261202, forms the complete red-change + newly bright
clipped-core footprint BEFORE the unchanged20px minimum. Every rival is formed
by the same rule. Full component extent is measured before containment checks;
broad glare is rejected rather than cropped. Separate clipped islands joined by
dim shoulders remain ambiguous, and rivalry considers red anchors as well as
complete centroids. Existing 33px extent/500px maximum, ordinary multi-frame
path and live safety checks remain. Click stays deferred; learning remains off.

All four recent original detector failures reproduce under their deployed source;
the candidate accepts frames861/124/365/243 with areas148/88/111/68. Frame243 has
28newly saturated white support pixels and a strongest red lobe of16px. The old
5px glint still fails minimum area using the recorded component log; its exact
original pixels are unavailable. This is offline evidence, not physical validation
or a claim that every compact reflection can be distinguished in one frame.

Validation:1721host tests,65skips, no failures/errors; independent test/review work
included. All212protected files byte-identical to the pre-work snapshot, including
game/clocks/calibration/reference/launcher choices. Historical local test fixtures
were copied with original paths and SHA-256 provenance; no capture relocation,
deletion, migration, cloud transfer, or active path changes. Laser/analysis has
acknowledged CaptureStorage.md for these offline readers, with no capture writer.
Release-owner integration and installed capture-path mismatch remain separate.

Source: /Users/Dave/Documents/SGF PLayer/work/complete-spot-20261202/source
Report: /Users/Dave/Documents/SGF PLayer/work/complete-spot-20261202/report.txt
Replay and validation: same directory, optical-failure-replay.json and validation.json.
Installed host5294298/native0.301-build302/firmwarev44 remain unchanged. No new
physical OFF receipt; latest real OFF is still1796265595.0903556 plus Dave's
physical-switch-OFF confirmation. Test-log mock READY/OFF messages are not receipts.

Next: keep hardwareOFF. Candidate is NOT installed. The old D4-specific restart
hint is still unsuitable for ordinary next-move acquisition; that policy needs
separate deliberate work. A future physical test requires its own reviewed plan
and fresh READY at the actual launcher prompt. No such test is active.

---

The installed/physical checkpoint below is preserved for provenance. Its proposed
complete-spot implementation work is superseded by the offline checkpoint above.

# Physical Go continuation

Current result — December 2, 2026

FIRST WHITE D4 IS PHYSICALLY PLACED AND CAMERA-ACCEPTED. Preserve two stones: Blackpoint300/SGFpp and Whitepoint60/SGFdd. Game 25D977E1-9A0D-4D10-AD48-0F45CC0CC876 is paused at two logical moves. pendingPlacement=false, camera_verified_position, no manual placement override. Do not re-aim occupiedD4 or request another Black move as a repeat of this test.

The driver is CLOSED; no active controller or READY. Latest full laserOFF/motor-release receipt: 1796265595.0903556, AimControlv44OFF, no controller error. Dave then explicitly switched physical laser powerOFF. Native guidance is disabled through Continue without laser. Nativeapp0.301/build302 and firmwarev44 remain unchanged. Clocks: {'blackSeconds': 225.6019863751717, 'whiteSeconds': 8.316196708008647, 'blackToPlay': True}.

Selected host529429819196e5e932ed4858517ab17d298fe527 is committed/pushed and independently verified (766files/706sourcefiles, eight paired stages). Package manifestSHA256631e1cfebf1a5c99fe5da37934182b58774a9fe896e942af67de4e32af911eb8. It remains an attended experiment, not fault-free ordinary play. Root owns all app/hardware actions; delegates remain offline.

Latest run reacquired D4 without correction motion in10.78s;30accepted observations across11.91s and two lit geometry renewals. Optical ages0.226–0.526s. The earlier run had reachedD4 in25.3s and held9.6s with24on-target observations. Camera target frames are preserved.

The latest hold stopped before hand entry on frame243: the largest qualifying red fringe was16px and another10px, below the20px primary minimum. Its nearly white clipped core was omitted by the red-chroma mask; the entire visible dot was a compact68px footprint. Frame age187ms, hand=false, alignment=true. This was not the600ms issue. Dave placed White after the invitation. Native fault pause prevented automatic placement acceptance, so physicalOFF/camera-only continuation was used. The camera then accepted White normally; root paused immediately afterward. Do not describe this as uninterrupted laser-guided placement.

Installed fixes: one-frame dot measurement, first-on-target reuse, fewer launcher fits, camera-epoch binding, experimental2s occupancy timeout, bounded bright-core support, and the existing20px minimum applied consistently to rival spots. Click is deferred by Dave. The check ledger records original purposes and changes. The historic222px erroneous glint was5px; minimum strength still rejects it. Intermediate600ms gates and live hand/camera/lease/geometry/motion/OFF guards remain. Automatic learning/persistent anchor updates remain disabled.

Next work is OFFLINE: form the complete optical spot from red fringes and newly bright clipped core before minimum-area qualification. Preserve separate-spot rejection and replay all recorded failures rather than adding another single-frame exception. The selected restart hint is scoped to the now-completed D4 test, so ordinary next-move continuation also needs deliberate acquisition policy work. Restore click only after positioning/placement flow is reliable. No further physical run or new Black move is active.

Outcome and accepted-game/camera evidence: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796265534945180000/first-white-accepted
Worker report: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796265534945180000/events/1796265552013963000-feedback-53/result.json
Installed package: /Users/dave/Library/Application Support/Physical Go/LaserDriver/529429819196e5e932ed4858517ab17d298fe527-app0301-minimal-v1
Independent package review: /Users/Dave/Documents/SGF PLayer/work/new-location-20261201/minimal-experiment-independent-review/package-inventory-52942981-receipt.json
Source: /Users/Dave/DYNAMIXEL-Go-Pointer-worktrees/new-location-prelight-20261201
Operational state: /Users/Dave/Documents/SGF PLayer/work/new-location-20261201/session-status.json

The original39calibration samples, original genuine empty reference and original286-move SGF are preserved; original SGFSHA2561ddab094804e05d4c2b04fb29e3b0844400b44223bf22d1109f904fe3f7f7d20 reverified. Against the last212-file protected backup, only current gameJSON and the two intended launcher-selection files differ. No native rebuild/relaunch, firmware, system-time or backup-service change occurred.

No desktop screenshots without advance notice. Use accessibility text and camera-only frames. Read CaptureStorage.md and query capture_storage.py --root before capture work. Shared host root remains /Users/Dave/SGFPlayerClean/PhysicalGo/Captures. Installed native capture-path mismatch remains a separate migration blocker; no migration is authorized. For any future physical run, prepare/review first and obtain fresh READY at the actual launcher prompt.

Dave reported continued approval pop-ups despite choosing unlimited permissions. Effective tools still advertise restricted/workspace-write access; local config had no top-level sandbox/approval override. Current-chat permission selection and app restart may need checking. Do not confuse these tool approvals with physical READY.

---

<!-- pgw08-exact-reuse-installed -->
## December 5 — exact numerical reuse installed; stationary physical check next

Host5de2f0f133a5147db60a1721553df37b95f091b7 is installed, with qualified production commit d9f3ee3, final manifest1a6787ba55b9d53789042f0401c98968a91735a4ceab0577982e2bab5f2d35cd and install receipt7ea0534b73668aa03d538bcde7a35401d77ebc09ec91aef7683c5aca98d70e5a. The exact six-file numerical-reuse change passed package review and guarded installation; all2660 installed files were verified by the installer, and root separately checked the six production hashes and current selection. Native157311792/app0.307 build308 and all numerical policies remain unchanged. [Installation verification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw08-exact-reuse-install-verification.json>)

Current seven accepted stones/pendingWhite8 Q17/301, gameSHAc6ea0c6f4ebd24fa39a8cdaf0a54eebf5395db1ccd57195215bcbf202bc3d3c5, referenceplistSHA7bbceb4c808305e2bb8aefc619e2caa159a943253127e13be39c628b5cacb53c, paused Black5959.494851249736/White54.51870345789939, current calibration and all327 immutable backups are preserved. Installation left app/camera/driver closed and port unowned. No new physical validation has run at this checkpoint.

The fresh exact-reuse-stationary-test wrapper is bound to this installation and current state. Two adaptation tests, independent source review and root offline preflight pass; original observer/diagnostics/game guard/root ownership/OFF behavior remain unchanged. Next root may run its bounded75s stationary Q17 check after fresh actual camera/setup/readiness checks. It requires no deliberate hand action or stone placement and cannot establish hand recovery or normal-play acceptance. Older surface-isolation wrappers are historical installation bindings. [Stationary wrapper preflight](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw08-exact-reuse-stationary-offline-preflight.json>)

---

<!-- pgw08-exact-reuse-qualified -->
## December 5 — next exact-reuse release ready for packaging

Candidate production commit d9f3ee31cf9f251f9ba6cfbf3db2b8de6ed5b3b3 implements exact rigid-family reuse within one optical verification. It is independently reviewed and offline-qualified, but not installed or physically validated. The six-file change retains at most two immutable successful decodes, uses exact typed private input snapshots, preserves all consumer checks and closes its scope on success or failure. No frame result, timestamp, geometry certificate or authority is reused. [Qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw08-exact-reuse-qualification.md>)

Qualification comprises 30 distinct methods across retained runs: 12 new methods, 17 initial existing passes and one corrected existing method. The original expiry fixture failed identically on unchanged a167041a because its 2.6s age was inside the existing 4s policy; the corrected fixture accepts exactly at the original deadline and refuses 1ms later. Production limits did not change. A separate historical pair check preserves full family/surface values, all 33 branch tuples, and exact original hull/diagnostic, with two decodes for four memo requests. This is no fresh 30-test aggregate, full recorded-image replay, measured whole-camera speedup or deadline guarantee. [Final review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw08-exact-reuse-final-review.md>)

Worktree geometry-reuse-installed-base, branch codex/exact-geometry-reuse-20261205, contains the committed candidate and immutable baseline evidence. Use the production hashes in the qualification receipt, not the broader development branch. Source review fixed arbitrary decoder injection and bounded malformed snapshot work before qualification; unsupported representations still use the original decoder. Next package and bind the exact qualified candidate against installed a167041a, refresh current preservation/setup checks, and perform a bounded stationary physical check. Hand recovery and normal-play checks retain priority when a participant is available. The fresh surface-isolation-hand-followup wrapper is bound to a167041a and must be rederived if installation changes; never restore earlier game/reference/clock pins.

---

<!-- pgw08-mechanism-complete -->
## December 5 — exact reuse candidate selected after mechanism reproduction

Three focused synthetic consumer cases passed on their first run under the unchanged installed profile: equal F/C payloads caused four reconstructions of one payload; distinct side evidence with exactly equal nominal matrices caused four reconstructions of two payloads; malformed dual surface evidence refused before the fourth decode. Actual outer verification/surface consumers ran, with explicitly synthetic image/native producers. This is not full image replay, live frequency, speedup or authority evidence. [Mechanism result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw08-runtime-family-mechanism-report.md>) [Independent review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw08-runtime-family-mechanism-independent-review.md>)

Select the reviewed at-most-two-entry, one-verification numerical memo for bounded implementation and qualification on the isolated installed-a167 worktree geometry-reuse-installed-base (branch codex/exact-geometry-reuse-20261205). It is not implemented, qualified or installed. Preserve complete exact typed payload snapshots, successful immutable decoder values, all per-consumer checks and original clocks; no cross-frame, masked/unmasked, retained-mapping or authority reuse. [Selected implementation plan](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw08-exact-reuse-implementation-plan.md>) Preserve original baseline test/results before adapting tests for the candidate. No new physical session; current hand confirmation and fresh readiness remain prerequisites for the higher-priority hand check.

---

<!-- pgw08-profile-complete -->
## December 5 — reviewed numerical profiling complete

The frozen PG-W08 numerical profile completed all three planned iterations with exact original outputs, all 33 branches, stable source/input pins and independent review. Two distinct family fits account for roughly 102–119 ms per iteration in this selected historical reconstruction; this does not establish duplicate runtime decoding. The 32 extra identical corner-box calls account for only about 1.2–1.4 ms of recorded work. Instrumentation overhead is substantial and no cache speedup, whole-observation latency or deadline guarantee is claimed. [Reviewed numerical profile](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw08-numerical-profile-report.md>) [Independent review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw08-numerical-profile-independent-review.md>)

[Source-scope audit](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/pgw08-post-isolation-source-scope.md>) confirms unchanged selected numerics in installed a167041a; the profile is not a measurement of the repaired whole-observation path. Next independent offline step: audit actual same-payload family decode lifetimes and validation boundaries before choosing exact reuse. Do not rerun the green profile, substitute occupancy194 for the original retained median, or treat numerical reuse as current authority. No cache or approximate skipping is selected. PG-W03 hand recovery remains the higher-priority participant-dependent check; the fresh surface-isolation-hand-followup wrapper and current state below remain applicable, subject to fresh readiness.

---

<!-- surface-isolation-stationary-complete -->
<a id="december-5--stationary-repair-check-completed-and-current-state-preserved"></a>

## Historical checkpoint — December 5 — stationary repair check completed and state preserved

Installed a167041a completed the independent stationary Q17 trial:75.112s observation,90.925% observed provisional indication,113 center observations,8 lit geometry renewals and2 bounded DARK refreshes. Cumulative work9.963694s,0 correction plans; original numeric limits unchanged. Full OFF/accepted raw barrier, serial closure, supervisor exit, unowned port and app/camera closure are verified. The worker report's Gameplay lease revoked is the bounded stop cancellation, not a newly established pre-stop expiry; runtime serial-failure receipts and fault monitor rows are empty. Terminal preservation verified4 complete trace copies; missing optional native-health keeps archive_complete=false. [surface-isolation-stationary-result.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/surface-isolation-stationary-result.md>) [surface-isolation-stationary-live-preservation.json](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/surface-isolation-stationary-live-preservation.json>)

Current preserved gameSHAc6ea0c6f4ebd24fa39a8cdaf0a54eebf5395db1ccd57195215bcbf202bc3d3c5; referenceplistSHA7bbceb4c808305e2bb8aefc619e2caa159a943253127e13be39c628b5cacb53c. Seven accepted stones/pendingWhite8 Q17/301 and all327 immutable backups are unchanged. Naturally elapsed Black5959.494851249736 / White54.51870345789939 are preserved; current tracked calibration naturally advanced and was not restored. Both earlier600s milestones remain complete. This75s result is no hand-recovery, informative learning, new600s or hard-real-time claim.

The preceding surface-isolation-hand-test and stationary-test bindings are now historical because game/reference/clocks naturally changed. Fresh surface-isolation-hand-followup separates immutable installed identity from current closed-preservation pins, passes2 targeted binding/control tests, and root read-only preflight passes. Current hand availability remains unanswered; do not infer readiness or reuse the old pins. Hand recovery and normal-play acceptance remain open. While these require participant action, the next independent offline work is to revalidate the already prepared PG-W08 numerical-profile scope against the installed repair, then execute its bounded saved-input plan only with hardware quiescent. The authority-lane repair is now installed and has stationary physical evidence, resolving the reason for that profiling deferral; no cache/optimization or approximate skipping is selected. [surface-isolation-hand-followup-offline-preflight.json](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/surface-isolation-hand-followup-offline-preflight.json>)

---

<!-- surface-isolation-stationary-plan -->
## December 5 — independent stationary physical check before hand interruption

Before the participant-dependent hand check, root will run a separate75-second stationary Q17 validation on installed a167041a after fresh setup/readiness. New premise: the previous active-permit expiry occurred32.709s into indication before any hand movement, so stationary physical verification directly tests the repaired path and can proceed under Dave's existing autonomous-test authorization. The separate wrapper retains the qualified observer, original75s bound, logical-game guard and OFF/finally behavior; it omits only deliberate-hand observation/person requirements because no hand action is requested. It grants no hand-recovery acceptance and changes no runtime limits or motion policy. Current hand availability remains unanswered. Any resulting naturally elapsed clocks/current calibration must be preserved and the later hand wrapper refreshed; never restore earlier pins.

No new physical session is open at this checkpoint. CaptureStorage is acknowledged and the resolver remains the existing shared root; no migration or desktop screenshot.

---

<!-- surface-isolation-hand-ready -->
## December 5 — fresh hand wrapper qualified and preflighted; availability pending

The fresh wrapper at /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/surface-isolation-hand-test is bound to installed a167041a, final manifest c4467aac and receipt62182cef. Six distinct adaptation methods pass across the retained initial run and one affected binding retry; the original actual binding safely refused a transcribed native pin before producing runnable outputs, then succeeded after correction. The qualified terminal diagnostic helper is selected with its original absolute path after wrapper output rebinding. The75s window, participant-ready gate, game guard and OFF/finally behavior are unchanged. Source review clears the wrapper; root read-only preflight passed. [Preflight](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/surface-isolation-hand-offline-preflight.json>) [Wrapper review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/surface-isolation-hand-wrapper-review.md>)

No new physical session has started. App/camera/driver remain closed, current seven stones/pendingWhite8, calibration/reference/clocks and327backups remain preserved. The pending async question asks whether Dave is still available; no reply has yet arrived, so do not supply --participant-ready or treat elapsed time as confirmation. After availability is confirmed, root refreshes process/port and actual camera/setup readiness, then gives a fresh explicit hand instruction only after stable current Q17 indication. Original hand-only-test pins remain historical and must never be restored. Both600s trials remain complete; physical hand recovery and PG-W05 remain open, PG-W08 deferred.

---

<!-- surface-isolation-installed -->
## December 5 — authority/vision repair installed; physical verification pending

Host a167041a5bd9612ba19f3e1d45cc342a84b7f543 is installed and verified, with manifest c4467aacf71fe9916f0778ee5b47e5ac983b1d80a1838a9211c4a5bc4b2e0624 and installation receipt62182cef19e54cb1a9aee43dfbc6563299b12255daf76bcb3d360312eb7158c9. This replaces installed1520 only for the nine-file authority/vision isolation repair. Native157311792/app0.307 build308, raw/effective runtime and all numeric limits remain unchanged. All2597 installed files and the exact committed overlay match; final binding, native signature, launcher and capture-storage checks passed. [Installation verification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/surface-isolation-install-verification.json>)

App/camera/driver remain closed and the controller port was verified unowned. No physical trial ran during installation. Seven accepted stones and pendingWhite8 Q17/301, current reference/calibration, naturally elapsed paused clocks Black5864.548060291447 / White54.51870345789939 and all327 immutable backups are preserved. GameSHA9e20977d298cd36962cf0777f9e1a41c585e29998368883cc4e3fdbf89d1e123; referenceplistSHA069b41fe61d9259805dc5c47f77c8c47000811ac3ed51831f2941ee6aaa3a2cb. Both600s milestones remain complete. Physical recovery/hand verification is pending; derive fresh wrapper/session pins and readiness before proceeding. The old hand-only wrapper remains historical; no state restore. a744ede remains withdrawn.

---

<!-- surface-isolation-qualified -->
## December 5 — authority/vision repair qualified offline

The installed1520-based authority/vision isolation repair is implemented, offline-qualified and independently reviewed. Expensive surface/model/diagnostic preparation occurs outside control locks; a short commit rechecks original owners, model revision and original evidence/work clocks. Combined scoped runs cover401 passing integration methods and10 passing actual concurrency/motion methods, with7 historical recording-dependent skips explicitly unclaimed. Original failures and targeted fixture corrections remain preserved; this is not a newly run all-green aggregate. No numerical limit, native build or motion policy changed. [surface-isolation-qualification.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/surface-isolation-qualification.md>) [surface-isolation-final-independent-review.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/surface-isolation-final-independent-review.md>)

The candidate is not yet installed or physically validated. Installed1520/native157311792/app0.307 build308 and the closed pre-hand preservation state remain current. Both600-second endurance milestones remain complete. Next package/install the exact qualified candidate, bind the separately qualified7-check terminal diagnostic helper, refresh current pins/readiness, then repeat the hand check with an explicit instruction. Dave has not yet performed the hand movement; PG-W08 remains deferred.

---

<!-- surface-isolation-in-progress -->
## December 5 — isolation implementation underway; terminal diagnostics qualified

The authority/vision isolation repair is being implemented and reviewed in the isolated surface-publication-installed-base worktree on exact installed1520. Private sparse/model preparation, bounded owner/version publication, held/trace/recorder separation and actual concurrent consumer tests are in progress. This candidate is unqualified and uninstalled; initial mechanism reproduction3/3 does not qualify the new implementation. No runtime policy or numerical limit is changed. [surface-publication-minimal-repair-plan.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/surface-publication-minimal-repair-plan.md>)

The independent terminal-stop diagnostic helper is implemented and offline-qualified7/7, with source review and ten stable inventoried inputs. It schedules its daemon after requesting launcher shutdown, without depending on the final scope or transient reason. Fixed named trace copies have byte caps and original inode/range/hash/rotation/partial-copy receipts; blocked or unstartable diagnostics cannot delay the tested shutdown path. Tests use temporary files and a fake launcher/OFF receipt; there is no new physical claim. Original helpers stay immutable. The derived hand adapter changes only its exact helper pin; original observer policy is unchanged. A new live wrapper must bind these files to the qualified current release and fresh preservation pins. [observer-terminal-archive-qualification.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/observer-terminal-archive-qualification.md>) [observer-terminal-archive-independent-review.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/observer-terminal-archive-independent-review.md>)

Both600-second milestones remain complete. Installed1520/native157311792/app0.307 build308 and the closed pre-hand preservation state remain unchanged. No app/camera/controller session occurred. Hand recovery remains unexercised; PG-W08 profiling remains deferred.

---

<!-- prehand-mechanism-reproduced -->
## December 5 — authority/vision coupling reproduced offline

**Offline mechanism reproduction complete:3/3 under the exact installed profile.** Actual read_spot/LeaseGate, native-request adoption, supervision, parent renewal and child permit code reproduce blocked renewal while fresh evidence reaches the mailbox. Timely release permits renewal; a successful same-generation TA alone preserves the old bound. Controlled clocks and fake in-process RPC/wire establish this mechanism, not OS scheduling guarantees or the precise historical race. No production change, installation or new hardware use. [hand-permit-renewal-reproduction-result.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/hand-permit-renewal-reproduction-result.md>)

The selected repair boundary is private surface/model preparation followed by a short original-owner/revision/current-clock commit. Preserve exact typed proofs, original optical/motor/geometry/light clocks, completed-motion learning, same-intent heartbeat progress and terminal expiry. Shared model/holder mutations and optional retention/recorder serialization cannot simply be moved unlocked. [surface-publication-isolation-design.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/surface-publication-isolation-design.md>) [surface-publication-atomicity-independent-review.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/surface-publication-atomicity-independent-review.md>) Implementation and candidate qualification remain pending; no physical retry is ready.

The closed session and current preservation pins immediately below remain authoritative. Both600-second milestones remain complete; hand recovery is unexercised. PG-W03 repair precedes PG-W08 profiling.

---

<!-- prehand-architecture -->
## December 5 — pre-hand permit expiry; architectural isolation is the next dependency

Both ten-minute endurance milestones remain complete. The subsequent hand-check attempt, session1796498091336347000 on installed host1520c29/native157311792/app0.307 build308, stopped after32.709s of indication. Dave explicitly confirms he had not moved his hand. No hand interruption/recovery was exercised or passed. The serial child expired its active permit; the observer later stopped on changed native scope. These are distinct initiating fault and stop conditions.

New clear camera frames502/504 reached the host before expiry, while the active permit's wall bound still equalled frame500's original capture+600ms. Fresh publication/cache contents do not by themselves renew the authenticated serial permit. Installed source confirms expensive surface/center qualification, mapping and retention run inside LeaseGate.accept_result's lock; fresh-request adoption, supervision and renewal need the same lock. This is an architectural availability defect in the intended bounded-publication separation. Exact lock ownership/duration and the missed renewal in this historical run were not traced, so this structural finding is not a proven reconstruction of the particular race. TA356 completed but is not a renewal receipt. Earlier native post-detection and host file-read stalls remain distinct incidents.

PG-W03 now first reproduces this control/vision coupling offline on the actual installed path, then qualifies a bounded snapshot/compute/validate-and-commit repair. Preserve original source clocks, owner/revision checks, terminal expiry and every existing limit. Simply removing the lock, extending deadlines, or accepting a newer filename is not the design. Preserve first-fault traces independently of the final scope/stop reason, without blocking OFF. No architectural repair is implemented or installed at this checkpoint. PG-W08 saved-input audit is complete; its prepared numerical profile remains unexecuted and is deferred behind this recovery prerequisite.

Full OFF, serial closure, supervisor exit, unowned port and app/camera closure are verified. Seven accepted stones and pending White8 Q17/301 remain intact; all327 immutable backups are unchanged. Natural elapsed Black time increased50.583035291638225s: paused Black5864.548060291447, White54.51870345789939. Current game SHA9e20977d298cd36962cf0777f9e1a41c585e29998368883cc4e3fdbf89d1e123; reference plist SHA069b41fe61d9259805dc5c47f77c8c47000811ac3ed51831f2941ee6aaa3a2cb. Original reference/identity remain unchanged; current tracked calibration naturally advanced and is preserved. No state was restored. Earlier hand-wrapper/game/reference pins are stale and must be freshly derived before another physical attempt. Dave awaits a fresh explicit hand instruction; do not treat his earlier availability or the instruction-file timestamp as an observed hand event.

[hand-only-live-preservation.json](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/hand-only-live-preservation.json>) · [hand-prehand-authority-fault-diagnosis.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/hand-prehand-authority-fault-diagnosis.md>) · [hand-prehand-source-trace-join.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/hand-prehand-source-trace-join.md>) · [hand-prehand-authority-fault-independent-review.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/hand-prehand-authority-fault-independent-review.md>)

---

<!-- hand-crossing-results -->
## December 5 — hand test prepared; first crossing experiment abstains

Both ten-minute endurance milestones remain complete. Installed host1520c29/native157311792/app0.307 build308 is unchanged. No app/camera/controller session occurred during this offline work. The current game/reference pins passed read-only preflight; no historical state was restored.

PG-W03 hand preparation now has9 observer checks,4 selected-wrapper/game-guard checks,1 separate participant-gate check and13 report-audit checks, with independent reviews. These are reused separate runs, not one new27-test aggregate. The installed-release/capture/current-state offline preflight passed. The pure report audit checks original RS/GS identity, causal ordering and observable budget continuity; missing association stays incomplete and no polling result proves coordinator T/D/R or ledger identity. All physical-acceptance flags remain false until root binds actual run artifacts and verifies OFF/closure/preservation. A ready person and fresh physical setup/session pins are still required for the75-second hand-only check; availability is not yet established.

PG-W06's first frozen offline prototype completed:3real frames and3essential controls all abstain. Under the declared full-halo/stone/profile masks and1.5-cell window, each retained identity-consistent line-pair hypothesis has zero left-horizontal and lower-vertical support. This finite pipeline result is not an exhaustive absence-of-ink proof or universal unobservability. No accepted crossing, correction direction,0.02-cell accuracy or calibration improvement is established. Originals and metadata are unchanged. The coarse two-pass annotations remain separate; rejected extrapolations are not accepted measurements. No runtime integration or broader parameter sweep is selected.

The next independent offline work is PG-W08's bounded saved-latency/input audit, in roadmap order after recording this PG-W06 outcome. PG-W07 still needs informative actual motion plus independent validation; stationary repeats cannot supply it. PG-W03/05 remain ahead for physical execution once their person/evidence prerequisites exist. No cache, approximate skipping, policy-limit change or new physical motion purpose is implemented by the audit.

[hand-only-offline-preflight.json](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/hand-only-offline-preflight.json>) · [hand-report-audit-qualification.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/hand-report-audit-qualification.md>) · [hand-report-audit-independent-review.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/hand-report-audit-independent-review.md>) · [direct-crossing-offline-v1-report.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/direct-crossing-offline-v1-report.md>)

---

<!-- hand-crossing-preparation -->
## December 5 — hand observer qualified; independent crossing study begins

Both ten-minute trials remain complete. Installed host1520c29/native157311792/app0.307 build308 is unchanged. No app, camera or controller session was opened for this preparation; the latest physical OFF/preservation receipt remains response-collection-live-preservation.json. Seven accepted stones, pendingWhite8Q17/301, current clocks/reference/calibration and327 backups remain preserved.

PG-W03's new observation-only hand adapter passes9 focused tests and independent review. Root's selected live-wrapper/game guard passes4 focused tests, including the original hold finally on an injected game-read failure with a fake child. The guard allows natural elapsed clocks and changing guidance reasons while rejecting logical history/position/pending-decision changes or clock regression. These tests are not physical OFF evidence. The actual RS/work-budget report audit is being prepared separately; no observer flag grants physical acceptance. A ready person, refreshed pins and applicable setup/readiness remain prerequisites to the75-second hand-only check. Person availability has been requested and is not yet established.

PG-W06 proceeds offline while that physical prerequisite is pending, without changing roadmap priority. Three unique saved lit images are frozen:199/387 are one characterization family;212 is a separate recording family in the same stationary view. Both independent visual passes infer only coarse crossing intervals around a crossing hidden by bloom. Their union is raw X[1405,1416],Y[741,754]pixels; do not turn it into an exact label or claim0.02-cell accuracy. Prior212 numeric exposure is disclosed; this is not fully blinded ground truth. A bounded estimator plan must freeze masks, controls and split before fitting; no runtime integration or authority is created.

[hand-only-observer-qualification.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/hand-only-observer-qualification.md>) · [hand-only-observer-independent-review.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/hand-only-observer-independent-review.md>) · [hand-only-wrapper-qualification.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/hand-only-wrapper-qualification.md>) · [direct-crossing-input-label-feasibility-20261205.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/direct-crossing-input-label-feasibility-20261205.md>) · [direct-crossing-independent-coarse-annotation-20261205.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/direct-crossing-independent-coarse-annotation-20261205.md>) · [direct-crossing-root-prefit-annotations.json](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/direct-crossing-root-prefit-annotations.json>)

---

<!-- center-motion-installed -->
## December 5 — qualified-center motion bookkeeping repair installed

**Installed host1520c29d4b782d56d4d827c26c3f990d37f5c9f7**, native157311792a0c763b00c6016c6d0d0c33ce2c2ecc, app0.307/build308. This is the two-file repair on the exact prior installed1ea3 base, separately qualified **29 combined default/7 frozen** and independently reviewed. [measured-center-motion-installed-base-qualification.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/measured-center-motion-installed-base-qualification.md>) · [measured-center-motion-installed-base-independent-review.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/measured-center-motion-installed-base-independent-review.md>) · [measured-center-motion-install-verification.json](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/measured-center-motion-install-verification.json>). Manifest33758beaa4bbfac40a364b8349466de861ee1f6d37566bbb4d809158fb5e37ab; installation receipt626a3be413db551706f72aeb23e7b44af9d5db9af90302b128c74db4eadefff9. Broader development host3e96d4a and native diagnostic7d919867 remain separate; their unconsumed successor components are not installed by this repair.

The exact session-owned independently accepted center correspondence can now record successfully completed actual motion, surviving intended DARK renewal and retaining the existing exact-origin/scope/generation/nonzero-travel checks. The next independently qualified landing can reach the existing learner as a completed pair. Legacy margin-only provisional sources remain excluded. Frozen provisional steering, mandatory DARK fine moves, original write freshness/one-use guards, independent model validation, serialized training embargo and every runtime limit remain unchanged. Optional historical retention/brackets are not a calibration prerequisite. No diagnostic purpose, new response model or physical learning claim is added.

Installation verified current game4afc4dab73ec536ab7a314878be9288e8e8b8cb7d447e052d9ff90271fff76f9, reference plist83f0f18e0e3763c67ae695db603b5abc0d503777445d09aa5946be125b7ab4ab, paused Black5813.9650249998085/White54.51870345789939, seven accepted stones and pendingWhite8Q17/301. All327 backups, current calibration, signed native app and effective runtime794368cc… are unchanged. App/driver closure and unowned port were checked; no camera/serial session or new physical OFF handshake occurred. The prior fullOFF evidence remains the last physical shutdown receipt. Initial sandbox process/signature inspection failed before staging; the same guarded checks passed with host OS access. No rollback or state restoration occurred.

**Both600-second milestones remain complete.** The narrow PG-W01 motion-record repair leaves the active implementation queue. Next PG-W03 is the person-dependent hand-in/out check without moving stones; root is preparing a bounded hand-aware observer and must refresh physical readiness/pins before running. PG-W05 saved-scene departure remains refused; no new probe or parking policy is selected. The exact212 ordinary indication error is0.175248cell, within0.20, so normal correction would not move; this is not permission to invent a target error. [frame212-same-operation-fine-policy-audit.json](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/frame212-same-operation-fine-policy-audit.json>) Physical informative learning remains PG-W07.

---

<!-- center-controlled-motion-gap -->
## December 5 — repair remaining measured-center motion correspondence gap

PG-W01 has a narrow reopened implementation dependency: the December4 blanket `provisional is None` condition still suppresses actual completed-motion records even when the later center implementation independently qualifies the observation as a calibration correspondence. The next fresh center therefore resets the learner for lack of a completed motion. Source/history audit and independent review confirm this omitted boundary. [measured-center-controlled-motion-gap-audit.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/measured-center-controlled-motion-gap-audit.md>). The completed center indication and600-second endurance evidence remain valid; physical informative learning was never claimed.

Root has selected a narrow repair: snapshot the exact session-owned independently accepted center correspondence before DARK clears current optical state, then use the existing actual completed-motion/origin/scope/generation checks after a successful nonzero move. A public measurement ID alone is insufficient; optional historical-center retention and its0.6s bracket are not prerequisites. Legacy margin-only provisional observations remain excluded. Frozen provisional steering, mandatory DARK fine moves, one-use/current write guards, full uncertainty, later independent validation, serialized training embargo and every numeric limit remain unchanged. Implementation/targeted qualification is in progress, uninstalled. No diagnostic motion policy is adopted.

PG-W05 departure implementation remains on hold. Correlation-preserving sensitivity finds33 fixed-launch reference candidates instead of18, but both sets fail nominal vacancy against existing Q16 in the historical194 scene. Across49 hypothetical launches,1834 candidates have exact source-return witnesses; the other125 reduce to19 goals whose historical projected nominal hulls explicitly contain Q17. These are distinct scoped conclusions, not1959 direct Q17 evaluations or a universal future-geometry impossibility. [frame212-nominal-v2-sensitivity.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/frame212-nominal-v2-sensitivity.md>) · [frame212-nominal-v2-sensitivity-independent-review.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/frame212-nominal-v2-sensitivity-independent-review.md>). No future DARK or White8 stone was fabricated. Correlated bounds remain analysis only.

Installed1ea3aab/native157311792/app0.307 build308 and last verified closed game/reference/calibration/327 backups remain unchanged. Both600-second trials are complete. Physical hand/placement still needs a person; current work is offline.

---

<!-- frame212-numerical-feasibility -->
## December 5 — recorded-source feasibility gates the successor consumer

At recorded frame212 launch2757/2178, the implemented v2 outer enclosure admits18 of325 integer commands through its original-reference gates; the other307 fail its full-path local-domain predicate. All18 survivors have an exact model-error/pose witness retaining every original source location in the nominal set (maximum cancelling error3.060412px within5px). They cannot prove clearance from a future stone covering that location. This is conditional analysis, not an observed future collision; it covers this exact launch, not every permitted future launch±3. [frame212-nominal-v2-feasibility.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/frame212-nominal-v2-feasibility.md>) · [frame212-nominal-v2-independent-review.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/frame212-nominal-v2-independent-review.md>).

The307 outer-box refusals are not universal physical impossibility. Next resolve a correlation-preserving full-uncertainty enclosure and the allowed launch window before choosing any new response/probing policy or wiring the actual route. Retaining the fixed-J vector correlation may tighten an enclosure without reducing any allowance, gain or domain. Historical DARK194 full-family projection is explicitly hypothetical for future use; no current/future evidence was fabricated. Original detector replay is reused and the14-file bundle was hash-verified.

Expected-command continuation design is reviewed, including deferred resolution of the exact failed-SWEEP no-bytes receipt and a separate recenter corridor; implementation remains on hold for feasibility. Existing cold/released seeds have older exact target/pose premises and cannot substitute for this source. A pre-placement diagnostic or measured parking source would require a separately reviewed policy and clear off-target indication semantics; neither is adopted. Both600-second trials remain complete. Installed1ea3aab/native157311792 and last verified closed game/calibration/reference/327 backups are unchanged.

---

<!-- center-numerical-qualified -->
## December 5 — center departure numerical component qualified offline

PG-W05 center_nominal_departure_v2 numerical component passes **15 default and15 original-profile checks**, with94 unchanged actual imported sources and independent review. [numerical qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/center-nominal-departure-qualification.md>) · [independent review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/center-nominal-departure-independent-review.md>). The exact archive matrix, complete source uncertainty, measured-command caps and separate allowances remain explicit. The planned full-gain corridor includes existing command residual6 plus landing uncertainty3; nominal vacancy uses landing3. The additional5px board margin stays in original reference pixels against the commissioned polygon. No numeric limit increases.

Synthetic interior feasibility is qualified; the original boundary fixture correctly refuses. Actual saved frame212 feasibility is being audited before control integration. A successful synthetic case is not a real occupied-source route. Actual settlement reconstructs an endpoint; every recenter still needs its own current-start corridor, authenticated command and preserved earlier proof. First-launch source±3 must not be relaxed to cover later movement.

The numerical helper grants no source, response-activation, movement, light or learning authority. Actual constructor/response activation, expected-command continuation, settlement, prelight and recovery integration remain unimplemented. Both600-second milestones remain complete. Installed1ea3aab/native157311792/app0.307 build308 and last verified closed game/reference/calibration/327 backups remain unchanged; no build, installation or hardware action occurred.

---

<!-- issued-center-source-qualified -->
## December 5 — private center-source ownership qualified offline

PG-W05 source-ownership component is implemented/offline-qualified: **11 focused default/11 original-profile checks plus6 affected default retention regressions** (17 combined default/11 frozen), independent review. [center-successor-origin-qualification.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/center-successor-origin-qualification.md>) · [center-successor-origin-independent-review.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/center-successor-origin-independent-review.md>). The actual final guarded warm-source publisher alone installs the private capability. Preconstructor H selection and same-interval RS/R refresh bind genuine source/current native publications; heavy verification is outside priority locks, final owners/current clocks are checked afterward, and R-only claim consumes once. A fresh genuine heartbeat may outlive the original activation receipt; stale current receipts cannot. No old source clock is renewed.

Consumed source data grants no motion, light, learning, dispatch, settlement or continuation authority. Generic same-game White8→10 linkage does not establish the archived reviewed GAME/Q17/response scope. Actual command observation must distinguish expected from unrelated movement after consumption; an already-invalid warm ledger is insufficient. Constructor, response activation, actual movement/prelight/recovery integration remain unimplemented. Original fixture errors are preserved; the repair captured the real activation receipt in the synthetic operation without changing production checks. Source inputs were stable across all final runs; unchanged95/19 warm evidence is reused outside this small changed publisher seam.

Next PG-W05: finish the v2 numerical planner/exact response descriptor and qualify the actual consumer with separate response scope, expected-command continuation, fresh current DARK/actual landing and first-lit attribution checks. The v1 infeasibility and explicit v2 command-cap revision below remain current. Both600-second milestones are complete. Installed1ea3aab/native157311792/app0.307 build308 and last verified closed game/reference/calibration/327 backups remain unchanged; no release build, install, camera or hardware action occurred. Physical hand/placement still requires a person.

---

<!-- center-nominal-v2-adopted -->
## December 5 — v1 infeasibility established; explicit command-cap v2 design adopted

The proposed center_nominal_departure_v1 is **superseded before implementation**. With its exact reviewed matrix, independent source/landing±3, eroded signed domain and5px allowance, every nominal endpoint includes the old source. The required cancellation is at most3.060412px. This makes occupied-source clearance impossible under that combined contract. The earlier conceptual policy review missed this arithmetic; its report is retained and explicitly corrected by the new review. [center-nominal-feasibility-audit.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/center-nominal-feasibility-audit.md>) · [center-nominal-command-cap-independent-review.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/center-nominal-command-cap-independent-review.md>).

Root adopts **center_nominal_departure_v2 as a design for bounded implementation**: use the original measured actual-launch→commanded-goal signed caps, while propagating the complete independent source/landing uncertainty. This is an explicit semantic revision, allowing conditional response extrapolation over latent displacements outside the command-cap numbers; it is not certified empirical support for every displacement. No numerical command cap increases. Keep full absolute pose/board domains, exact archive matrix/setup/reference/native linkage, and all current authority/work/freshness safeguards. The old data-only conditional_endpoint retains its stronger contract unchanged. Keep nominal occupancy_patch_allowance_px and full-path unmodelled_error_px separate (both currently5px), with the additional board margin.

The alternative has a synthetic mathematical example; it does **not** establish frame212 eligibility, actual stone clearance, a future White10 decision or a physical route. [center-nominal-command-cap-feasibility.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/center-nominal-command-cap-feasibility.md>). Real source/geometry/occupancy and actual settlement may still refuse every candidate. Next implement and qualify the v2 nominal planner/exact response descriptor and independently issued warm/native source with one-use claim, then the real constructor/activation/motion/settlement/prelight/recovery consumers. Consumed source data alone grants no continuation authority: expected versus unrelated motion needs an actual command-observer fence. No new2D fit is inherently required for this declared conditional reuse; no calibration improvement is claimed.

Both600-second milestones remain complete. Qualified warm-hook baseline42402b6 remains95default/19original-profile; new source/planner work is in progress and unqualified. Installed1ea3aab/native157311792/app0.307 build308 and last verified closed game/reference/calibration/327 backups remain unchanged. No hardware, install or build occurred. PG-W03 hand and PG-W05 placement still require a person; continue offline dependencies first.

---

<!-- center-nominal-policy-adopted -->
## December 5 — bounded center successor policy adopted for implementation

Root adopts the design **center_nominal_departure_v1** following independent review. [successor-center-consumer-integration-plan.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/successor-center-consumer-integration-plan.md>) · [successor-center-consumer-policy-independent-review.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/successor-center-consumer-policy-independent-review.md>). This explicitly transfers the existing nominal-location/fresh-reacquisition semantics to a typed measured-center origin. Use the exact archive-reviewed numerical matrix and evidence within unchanged physical pose/board/signed-delta domains, with actual native White8→accepted8→Black9 stone/pass→pendingWhite10 linkage. Keep the old White8 response/request guard unchanged; do not substitute the sparse derivative or grant generic next-target authority. A new two-axis fit is not inherently required for this conditional reuse.

Full gains[0,2] source/path uncertainty must remain on the board with the existing margin. A separately named nominal-response landing set retains complete center/geometry uncertainty, independent source±3/landing±3 and5px allowance, and must pass exact fresh DARK occupancy/coverage/neighbor checks plus target vacancy. This is a planning filter, not guaranteed empty landing for every gain. Recompute at actual settlement before light. The first lit measurement must independently establish current board-surface center attribution before indication, further correction or learning; stone/provenance contradictions and hardware faults retain terminal behavior, while only existing typed recoverable evidence loss uses the bounded same-pose DARK retry and original budget. No numerical limit changes.

**Policy review is complete; implementation and actual-consumer qualification are next.** Build the issued warm/native origin and one-use dispatch claim, the nominal planner/exact response descriptor, then connect the real constructor/activation/motion/settlement/prelight/recovery consumers. Public data/snapshots remain non-authoritative. Host warm hooks42402b6 are offline-qualified95/19 and uninstalled; native7d919867 is also uninstalled. Both600-second milestones remain complete. Installed1ea3aab/native157311792/app0.307 build308 and last verified closed game/reference/calibration/327 backups remain unchanged. No new physical route, White10 decision, fit, build, install or hardware action is claimed. PG-W03 hand/PG-W05 placement remain person-dependent.

---

<!-- supervised-runtime-qualified -->
## December 5 — actual warm-center diagnostic producers qualified offline

PG-W05 now has the real retention, common sender, Gated/Barrier reply, passive priority-SB receipt and original validated-telemetry hooks: **95 selected default checks /19 original-profile checks**, independent review. [supervised-center-runtime-qualification.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/supervised-center-runtime-qualification.md>) · [supervised-center-runtime-independent-review.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/supervised-center-runtime-independent-review.md>). This includes17 new runtime methods,2 changed pure capture methods per configuration and76 existing default control regressions; the12 unaffected pure transition methods retain their earlier scoped evidence. Initial fixture failures and the corrected predecessor-retention chain are preserved in the reports.

Exact original child/direct dispatch, line identity/cursor, causal ACK and owner/context checks feed one bounded diagnostic interval. Delayed callbacks cannot borrow its replacement; terminal faults and stale gaps invalidate it. Optional diagnostic failures cannot suppress existing OFF, holder clearing or command errors. Original source clocks remain historical. All authority/motion/light/learning flags remain false; no successor-motion consumer or installed physical warm-continuity claim follows.

Next PG-W05 is the **center successor policy/consumer decision**, then its issued-origin and actual control integration. [successor-center-consumer-integration-plan.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/successor-center-consumer-integration-plan.md>) distinguishes full-gain board containment from endpoint vacancy: a gains[0,2] endpoint set contains the old source, so it cannot prove a vacant landing when the new White8 stone overlaps that source. The existing legacy route instead uses a nominal-response vacancy filter followed by fresh reacquisition. Transferring that bounded policy to measured centers is under separate review; no nominal-response policy, narrower uncertainty, wider domain or generic next-target allowance is adopted here. The current reviewed response remains White8-specific. One stationary endpoint does not identify a response; requiring a new fit is separate from assessing reuse of independently reviewed evidence under an explicit new scope.

Both600-second milestones remain complete. Installed host1ea3aab/native157311792/app0.307 build308 and the last verified closed physical state are unchanged. [response-collection-live-preservation.json](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/response-collection-live-preservation.json>) remains authoritative for seven accepted stones/pendingWhite8, natural clocks, original reference/current calibration and327 backups. No app, camera, controller, install or release build occurred. PG-W03 hand validation and PG-W05 physical placement still require a person; continue useful offline dependencies in roadmap order.

---

<!-- successor-binding-qualified -->
## December 5 — exact native request binding qualified; pure warm ledger qualified separately

PG-W05 host native-transition diagnostics are implemented and offline-qualified: **23 combined focused default / 23 combined original-profile cases**, plus **35 existing runtime/retention checks**. The loader also ran13 incidental unchanged witness cases (48 actual); the report distinguishes those and the final targeted admission refinements. [native-transition-host-verifier-qualification.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/native-transition-host-verifier-qualification.md>) · [native-binding-and-warm-ledger-checkpoint-review.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/native-binding-and-warm-ledger-checkpoint-review.md>). Exact raw publication receipts are issued only after actual gate admission, frozen with original generation/deadline, carried at activation and retained with the genuine center/session owner. The bounded White8→accepted8→Black9→pendingWhite10 checker preserves original prefix/decision/provenance distinctions and supports skipped intermediate publications. Missing source stays unavailable; no history cache or source resurrection.

Optional receipt/diagnostic errors cannot cancel a valid control request; existing control errors retain their original path. Diagnostic checks do not poll, dispatch or invent a worker token. Final original-request/deadline, active session/token/telemetry, holder and revision checks precede result publication. Results remain explicitly historical, with every authority flag false. Control fingerprints, numerical limits, ordinary center eligibility and calibration behavior are unchanged. This host source and native7d919867 remain uninstalled.

The separate pure supervised-center ledger passed **14 combined default /14 original-profile tests** with unchanged reviewed source. [supervised-center-pure-qualification.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/supervised-center-pure-qualification.md>). Exact DARK/SB/RS paths, direct GS completion distinct from QG state, query-tag ambiguity, original causal pairs, stale-gap refusal and scoped send-attempt association are qualified at the pure-component layer. Source JSON work is excluded from timed callbacks. Fixture token/clock-associativity failures are preserved and corrected without loosening predicates. **No actual sender/receipt/pair/holder hooks exist yet**, so this does not establish runtime warm continuity or issued origin. Its snapshot clock is an as-of diagnostic time; a future consumer needs fresh completion checks.

Next PG-W05: connect the pure ledger to the real common sender, GatedController/BarrierController reply matches, passive session GS consumption, validated pair observer and guarded retention producer; qualify concurrency, ownership and final-time checks. Then qualify actual warm-origin consumption, supported response evidence and successor admission. One stationary endpoint is still insufficient response evidence. PG-W03 hand and PG-W05 placement checks remain person-dependent.

Both600-second milestones and the45.031-second passive collection remain complete. Installed host1ea3aab/native157311792/app0.307 build308 and all hardware remain closed and unchanged; [response-collection-live-preservation.json](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/response-collection-live-preservation.json>) remains authoritative for seven accepted stones/pendingWhite8, naturally elapsed clocks, reference/calibration and327 backups. No hardware, app release or native rerun occurred in this checkpoint.

---

<!-- successor-producer-contracts -->
## December 5 — actual successor evidence producers specified; implementation in progress

The next PG-W05 diagnostic integrations have independently reviewed producer contracts. [native-transition-host-verifier-plan.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/native-transition-host-verifier-plan.md>) · [native-transition-host-verifier-independent-review.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/native-transition-host-verifier-independent-review.md>) specify exact raw request receipts sealed only after real gate admission, captured at worker activation and retained with the original center. Optional diagnostic contents stay outside the control fingerprint. The bounded White8→accepted8→Black9→pendingWhite10 checker compares original native prefix/decision claims; it does not recompute unavailable full history or grant authority. If the genuine source was cleared, it reports unavailable rather than recovering it from history.

[center-warm-transition-table.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/center-warm-transition-table.md>) · [center-warm-transition-table-independent-review.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/center-warm-transition-table-independent-review.md>) derive exact DARK/SB/RS generation/epoch paths and actual dispatch/receipt/pair hooks. A state-query QG is insufficient to prove a repeat-SB handler completed: direct command-tagged GS plus fresh matching telemetry is required. Known query-tag ambiguity refuses diagnostics. One scoped send-attempt identity binds parent preparation, actual child dispatch and matched replies without changing existing command return values. Original holding/freshness limits and all control consumers remain unchanged.

These are implementation contracts, not passing runtime tests or installed behavior. Prior native63-check and conditional-envelope11/11 qualifications remain valid at their stated scope; native7d919867 remains uninstalled. Installed1ea3aab/native157311792/app0.307 build308 and the closed physical state are unchanged. Both600-second milestones are complete. [source-transition-live-files-recheck.json](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/source-transition-live-files-recheck.json>) confirms current game/reference hashes still match the latest closed-trial preservation. Physical hand/placement, checked warm-origin consumption, separately qualified response and actual successor admission remain open. No new physical trial is ready or needed to implement these offline producers.

---

<!-- source-transition-qualified -->
## December 5 — native transition diagnostics and conditional center envelopes qualified offline

Two PG-W05 prerequisites are complete at the offline layer. Native candidate **7d919867** publishes a bounded accepted-history suffix and original decision linkage: **63 focused checks**, actual model/save/manual/practice/request-writer paths, independent review. [native-transition-diagnostic-qualification.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/native-transition-diagnostic-qualification.md>) · [native-transition-diagnostic-independent-review.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/native-transition-diagnostic-independent-review.md>). Optional diagnostics cannot increase control-message size beyond the unchanged transport cap; callbacks, file and datagram describe the same selected request. Legacy saves are not rewritten on load; restoring existing diagnostic metadata rotates its lineage durably without changing moves, clocks or immutable backups. This is not an installed native release or a host acceptance verifier.

The host conditional center-envelope module passed **11 combined default / 11 exact original-profile checks** and independent review. [center-source-envelope-qualification.json](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/center-source-envelope-qualification.json>) · [center-source-envelope-independent-review.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/center-source-envelope-independent-review.md>). It binds the original typed single-source measurement, checks original history as data, projects the detector envelope outward through the full geometry families, and carries separate source ±3 and landing ±3 count uncertainty through a named conditional response. No new fit, source-clock renewal, numerical tolerance or safety-limit change. Unsupported batches refuse this calculation without changing current center eligibility. Public retained data is not authenticated historical-origin issuance; all authority/response/motion/light/learning flags remain false.

The existing Y response domain [-9,+3] spans 12 counts; independent ±3 source and landing uncertainty permits only nominal Y displacement -3 for full endpoint support. This is a conservative-domain consequence, not evidence for widening the model. Board-edge clearance, vacancy, current authority, issued origin, warm continuity and independently qualified response remain separate requirements. One stationary recorded endpoint still cannot identify a response.

Both 600-second milestones and the later 45.031-second passive collection remain complete. Installed host **1ea3aab**, native **157311792**, app **0.307 / build 308** remain unchanged and closed. Latest state remains [response-collection-live-preservation.json](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/response-collection-live-preservation.json>): seven accepted stones, pending White8 Q17/301, paused Black5813.9650249998085 / White54.51870345789939, current reference/calibration and all327 backups preserved. No app, camera or controller use occurred in this checkpoint.

Next PG-W05: integrate checked warm continuity and exact native-request linkage, then qualify the actual successor consumer with supported response evidence. [center-warm-continuity-producer-plan.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/center-warm-continuity-producer-plan.md>) identifies the actual priority-SB/receipt/telemetry seams and is a proposal only. Retention currently invalidates across those transitions; no blanket epoch allowance is implemented. Physical hand/stone placement remains person-dependent. Keep PG-W03 physical hand validation ahead of placement and unrelated optimization deferred.

---

<!-- response-bundle-replay-complete -->
## December 5 — exact saved endpoint replay completed offline

PG-W05 offline replay consumer is implemented and qualified: **15 default and15 exact original-profile tests**, independent review, and actual frame212 replay pass. [response-bundle-replay-qualification.json](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/response-bundle-replay-qualification.json>) · [response-bundle-replay-independent-review.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/response-bundle-replay-independent-review.md>) · [response-bundle-actual-replay-normalized.json](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/response-bundle-actual-replay-normalized.json>). Original detector selection/center, complete reconstructed pose families, source-bound center qualification and correspondence uncertainty reproduce. Center radius0.06918500782991893cell; conservative reference-pixel uncertainty9.702995633793444px. The separate native classifier replay reproduced361readings/all measurement fields except execution latency.

Exact replay retains the original pinned chart coefficients after all unchanged SurfaceFrame constructor checks; those coefficients are not independently refit from pixels. The first actual attempt exposed non-idempotent floating normalization (maximum coefficient difference1.1368683772161603e-13); no tolerance changed. Full families and metadata-derived native grid are rebuilt. Original geometry admission scalars and motor history remain retained evidence; original evaluation/qualification/promotion times and every selected source's numeric lifetime checks are replayed. This grants no current authority, response qualification or learned model. All initial failures and diagnosis are preserved.

The two600s endurance milestones and45.031s collection remain complete. Installed host1ea3aab/native157311792/app0.307 build308 remains closed; exact current game/reference/clocks/calibration and327backups remain as [response-collection-live-preservation.json](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/response-collection-live-preservation.json>). No new app/camera/controller use or native build for replay. Next PG-W05: bind full source-pose/endpoint uncertainty and checked warm continuity, then separately qualified local response and successor admission. One stationary endpoint provides no informative response pair; any guaranteed diagnostic movement needs a separately reviewed policy. Native accepted-transition diagnostic publication is independently in progress in an isolated worktree, without installation or host authority: [native-accepted-transition-publication-plan.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/native-accepted-transition-publication-plan.md>). Physical hand/placement remains person-dependent.

---

<!-- response-native-replay-complete -->
## December 5 — saved native occupancy reproduced offline

The exact installed native classifier replayed the saved frame194/reference/setup under the original frozen profile. All361readings and every measurement/provenance output field match exactly; only `latency_ms` differs and is explicitly excluded as execution timing. [native replay receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/response-native-replay-receipt.json>). No new native build, app/camera/controller use, source-clock rewrite or current authority. This completes the native-output reproduction substep after the45s input collection; original physical reports remain historical. Dot-detector/full center numerical replay is still in progress, and one stationary endpoint still cannot qualify a response.

Installed1ea3aab and latest closed state remain unchanged: [preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/response-collection-live-preservation.json>). Both600s endurance milestones are complete. Continue PG-W05 offline endpoint/uncertainty/continuity dependencies.

---

<!-- response-collection-physical-complete -->
## December 5 — passive input collection completed; all hardware closed

Installed1ea3aab / unchanged native157311792 / app0.307 build308 completed45.031145584s Q17 observation,85.744% observed provisional indication,19centers and19original encoder brackets (0.199237625–0.499184625s),0correctionplans. One complete endpoint/frame212 was exported after fullOFF and actual producer shutdown with exact original frames/reference/nativeoccupancy/fullgeometry and encodertrace. All14 files verified and linked to executing release/install/native/profile identities. [completed collection](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/response-collection-live-result.md>). Input retention is physically established; exact endpoint replay, native classifier rerun and response qualification remain unclaimed. Eighteen later recorder attempts were excluded; bounded reasons include stationary/subminimum selection and one candidate/source mismatch. No controller fault/manualRetry. No successor-motion or learning permit.

FullOFF, serialclose, supervisor exit, unowned port and app/camera closure verified. [latest preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/response-collection-live-preservation.json>): seven accepted stones/pendingWhite8Q17/301; pausedBlack5813.9650249998085, White54.51870345789939; natural elapsed67.994287542s retained. GameSHA `4afc4dab73ec536ab7a314878be9288e8e8b8cb7d447e052d9ff90271fff76f9`; referenceSHA `83f0f18e0e3763c67ae695db603b5abc0d503777445d09aa5946be125b7ab4ab`. Current calibration/originalreference and327backups unchanged. Never restore older helper pins.

Both600s endurance milestones remain complete. PG-W05 next offline: strict externally pinned bundle reconstruction and exact endpoint replay, then complete source/endpoint uncertainty, response and checked warm continuity/native accepted-transition proof. One stationary endpoint cannot identify a response; no repeated stable hold or offset target is prescribed. Guaranteed diagnostic motion needs a separately reviewed policy. Physical hand/placement remains person-dependent.

---

<!-- response-collection-installed -->
## December 5 — passive collection host installed; physical check pending

Host **1ea3aab7bf2df07047401e72c22a073ef405d458** is installed with unchanged native157311792/app0.307 build308. Manifest `2ffed6b7bdc921414f4b90a233c63f90f2e6fc6022a0f10ab8f5b62260ae1ded`; [installation receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/response-collection-release/install-receipt.json>). The enabled passive recorder, earlier recorded-trace selection and sealed center retention are now installed; isolated temporal projection has no runtime consumer. No successor-origin/motion/light/learning permission or numerical safety limit changed. Qualification remains83combineddefault/48enabledfrozen plus unchanged prerequisite evidence; actual selected45s observer wrapper check passed.

Installation verified app/driver closed, current paused game/reference/calibration/clocks and all327 immutable backups unchanged. [Fresh session pins](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/response-collection-release/session-pins.json>) retain seven accepted stones/pendingWhite8Q17/301 and latest origin-trace preservation. Next root-supervised45s passive collection checks real complete-input retention only, after current camera/setup/readiness. No stone placement or forced diagnostic motion. Both600s endurance milestones remain complete. A stationary collection may contain no informative motion pair; full response uncertainty, warm continuity and native accepted-transition proof remain open.

---

<!-- response-collection-qualified -->
## December 5 — passive complete-input recorder qualified offline

PG-W05 passive response-input retention is implemented and offline-qualified: **83 combined default checks (63 affected plus20 unchanged core) and48 enabled frozen-profile checks**, with independent review. [response-collection-qualification.json](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/response-collection-qualification.json>) · [response-collection-integration-independent-review.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/response-collection-integration-independent-review.md>). It is **uninstalled and physically unvalidated**. The default-disabled switch adds diagnostic retention only; no target, motion policy, numerical safety limit or native build changed.

The actual DARK/acquisition/qualified-correspondence producers supply complete original frames, reference/native occupancy, geometry families, measured center/source bindings and original clocks. Final cancellation/current-evidence guards run after bounded snapshot work and immediately before endpoint acceptance. Export requires full OFF, no controller error, actual producer-thread exit/join and the existing rearm barrier. One group occupies one unchanged two-slot queue entry; children retain separate namespaces and limits. Exact input reconstruction and mutation checks precede output. Six endpoints maximum; stationary repeats are excluded. No recorder data grants motion/light/learning authority. The exact executing release/install/native receipt must accompany a saved bundle; runtime catalog hashes do not identify code.

The fixed-Q17 ten-minute milestone and follow-up remain complete. Installedfd4ea16/native157311792/app0.307 build308 and app/camera/hardware remain closed; preservation remains [origin-trace-live-preservation.json](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/origin-trace-live-preservation.json>). Next package the qualified host with unchanged signed native, refresh all current preservation/session/setup/readiness pins, and perform one bounded45s passive collection check to establish whether complete inputs survive the real pipeline. It may be inconclusive for response identification; do not invent offsets or repeat stable holds to force excitation. [successor-response-fresh-collection-plan.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/successor-response-fresh-collection-plan.md>). Full source/endpoint uncertainty and warm continuity remain separate; [successor-native-transition-proof-audit.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/successor-native-transition-proof-audit.md>) establishes that accepted-move linkage is not yet published by native. Physical hand/stone placement remains person-dependent.

---

<!-- temporal-center-qualified -->
## December 5 — temporal geometry qualified offline; response input gap established

PG-W05 data-only temporal center projection is implemented and offline-qualified, **uninstalled and without a runtime consumer**. Eight combined default checks and eight combined frozen checks pass, with independent source review: [temporal-center-qualification.json](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/temporal-center-qualification.json>) · [temporal-center-independent-review.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/temporal-center-independent-review.md>). This maps the original fixed-view center envelope through the inverse source pose, matching original anchor branches and future DARK pose into the actual future native chart. It preserves every common branch of the three complete families and permits different future owner/median identities. No fabricated or reversed SurfaceComparison, nominal-only uncertainty, motion/light/learning permission or changed limit.

The seven original tests per profile plus one nonidentity-branch test cover full and mixed finite/continuous witnesses, asymmetric source uncertainty, changed native charts, incompatible scope/anchor/inventory, no common branch and projective-horizon refusal. The initial chart-normalization error and corrected horizon fixture remain retained as development evidence. Fully finite geometry is explicitly unsupported. Actual retained-candidate provenance, batch/source-pose and response endpoint uncertainty, warm continuity and successor admission remain separate work.

The bounded archive inventory found **0 of 12 complete current uncertainty-replay input sets**: only exact endpoint PNGs159 and588 were recovered;196 and465 need original five-frame batches, and matching original DARK/occupancy/full geometry inputs remain unavailable. [successor-response-replay-input-inventory.md](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/successor-response-replay-input-inventory.md>). Later failure DARK arrays cannot substitute. This preserves the historical response evidence but does not qualify current complete uncertainty. Next prepare bounded complete-input collection for future independently qualified observations; ordinary correction can supply informative motion only when needed by the real White8 target. A stable Q17 hold does not identify a response, and no offset target or diagnostic move is authorized by a passive recorder.

Installed host fd4ea16/native157311792/app0.307 build308 remains closed. Both requested 600-second milestones remain complete. Latest game/reference/clocks/calibration and all327 backups remain as [origin-trace-live-preservation.json](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/origin-trace-live-preservation.json>); no hardware or new recording occurred in this checkpoint. Physical hand/stone placement remains person-dependent. Continue PG-W05 offline dependencies before unrelated optimization.

---

<!-- center-retention-qualified -->
## December5 — sealed center data retention qualified offline

PG-W05 sealed process-local center retention is implemented and offline-qualified: **87 combined default checks /16 final frozen checks**, independent source review and exact hashes. [ center-retention-qualification.json ](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/center-retention-qualification.json>) · [ center-retention-independent-review.md ](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/center-retention-independent-review.md>). This source is **uninstalled**. Installedfd4ea16 and the closed physical state remain unchanged; both600s endurance milestones remain complete.

The actual independently qualified correspondence path preserves typed detector/source identities, original selected frames/times, both original center charts, full immutable paired geometry/families and original monitored encoder rows. Final publication checks captured original owners/revisions and unchanged current evidence limits. This data grants no origin/motion/light/learning authority and cannot replace legacy snapshot/known/departure. Existing invalidation clears it. Retention-only missing/expired source evidence leaves the independently valid current correspondence path unchanged; legacy timing refusal still precedes learner mutation.

Final29 affected default plus58 unchanged earlier passes form87 combined;16 frozen checks run on final source. The initial covered-pair invalidation failure and intermediate review corrections remain documented, not relabeled as final passes. No new native build or physical test. Latest preservation remains [ origin-trace-live-preservation.json ](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/origin-trace-live-preservation.json>): seven accepted stones, pendingWhite8Q17/301, pausedBlack5745.970737458207/White54.51870345789939; game151e83c0…,referencec8a59b4a…,327backups/current calibration intact. App/camera/serial remain closed.

Next PG-W05: qualify data-only projection of the retained center and full source families into a future DARK chart, then source-pose/endpoint uncertainty, separately supported local successor response and checked warm continuity. No retained candidate is a movement permit. Physical hand/stone placement remains person-dependent; continue independent offline prerequisites first.

---

<!-- successor-contracts-reviewed -->
## December5 — successor consumer contracts reviewed

Next PG-W05 implementation is **sealed data-only center retention**, as specified in the [bounded retention plan](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/successor-center-retention-plan-20261205.md>) and [origin contract review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/successor-center-origin-contract-review-20261205.md>). Preserve exact selected sources, original clocks, full fixed/native chart and paired-family uncertainty; commit under captured gate/session/telemetry/holder/trace fences. Keep all origin/motion/light/learning permissionsfalse and legacy holder/departure unchanged. Temporal source-to-new-DARK projection, warm continuity and actual successor admission remain separate prerequisites.

The [response contract review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/successor-response-contract-review-20261205.md>) retains the existing conditional response premise and local domains; it does not impose a universal physical-motion guarantee or authorize general-board guidance. The [endpoint input audit](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/successor-response-uncertainty-input-audit.json>) found all12 archived reviewed training/heldout samples lack explicit current center/geometry uncertainty fields. Their historical exposed-board acceptance remains valid evidence of its original contract; missing fields are not zero uncertainty, and this is not proof that raw reconstruction is impossible. No new fit, numeric limit or motion policy is implemented. Current installedfd4ea16/app/camera/hardware remain closed; latest preservation below is authoritative.

---

<!-- origin-trace-preselection-qualified -->
## December5 — recorded-trace selection qualified offline

PG-W05 diagnostic trace selection refinement is implemented/offline-qualified, **uninstalled**. A read now binds already-recorded uninterrupted telemetry, accepts only complete original<=0.6s brackets, and checks every retained pair from the earliest bracket through diagnosis. It preserves positive original capture/arrival clocks,750ms current telemetry, exact selected sources, revision/context invalidation and three-count observed drift. New diagnostics expose selection time, trace revision and earliest covered sequence/ACK bound. No acquisition scheduling, numerical limit or held-origin/motion/light/learning admission change.

[qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/origin-trace-preselection-qualification.json>):94 combined default passes (60 unchanged prior +33 retained from a34-case run +1 corrected boundary fixture) and21 final frozen checks. The failed exact-boundary fixture and original logs remain retained; production comparison was correct and unchanged. Independent source review passes. No new physical success count is inferred: installedfd4ea16's actual result remains2/18 original brackets. Hardware/app/camera remain closed and latest preservation below remains authoritative.

Next offline: define and qualify the actual historical-center retention and supported successor-response consumers, with complete uncertainty and authority fencing. Do not install or repeat the45s observation solely to increase a diagnostic success count. Physical hand/placement remains person-dependent; normal-play continuation is unpassed.

---

<!-- origin-trace-physical-complete -->
## December5 —45s original bracket check complete; all hardware closed

Installed hostfd4ea16 / unchanged native157311792 / app0.307 build308 completed45.157390875s bounded Q17 observation. Two actual original camera/encoder brackets measured0.345988750s and0.346167875s; each monitored9 stationary pairs at(2757,2178). Sixteen other diagnostic events hit the per-read window/source-clock predicate. All18 grant no origin/motion/light/learning authority. [closed diagnostic result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/origin-trace-live-result.md>). Observed provisional indication38.351150750s/84.928%; one observer non-indication gap6.384699208s; no calibration-qualified indication, hand/placement or successor movement. Work13.959790334s used/136.040209666s remaining,0plans. The requested600s milestones remain complete under their earlier hosts.

FullOFF, serialclose, supervisor exit, unowned port and app/camera closure verified. [latest preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/origin-trace-live-preservation.json>) passed: seven accepted stones, pendingWhite8Q17/301, paused Black5745.970737458207, White54.51870345789939; natural elapsed82.704811042s retained. GameSHA `151e83c0bfc44e2a3e3521a75b7f817a145d702b6ba5e2d17a499c68aed6cfbe`; referenceSHA `c8a59b4a25c757d494a6be619727fabfad88684df116acd153ce8ec23f1f905c`. Current tracked calibration, original reference and327 backups unchanged. Never restore prior helper pins.

Next offline PG-W05: refine diagnostic window selection to use the already-recorded uninterrupted trace with its original bracket and revision fence; no clock rewrite or numeric limit change. Then qualify a distinct typed historical-center origin and full pose/geometry/response uncertainty before any successor-motion admission. Hand/placement validation remains person-dependent. Current state has no live held-origin authority after fullOFF. Root remains hardware owner; refresh session and readiness pins for any further physical check.

---

<!-- origin-trace-installed -->
## December5 — diagnostic host installed,45s collection check prepared

Host **fd4ea16c3ddc975f7846bef2949bfca7b7a700e7** installed with unchanged native157311792/app0.307 build308. Manifest `dcc1cc78ebb5c7eacdc6755d7c1e5f8c2009359f48c3d71daabc96b0123b28a1`; [installation receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/origin-trace-release/install-receipt.json>) SHA `1241d90a7d3872a93b54d9354bdbba39c96ce0803ba0c645e539fde9ed61b4e1`.88 affected default/15 frozen tests and independent review pass; actual selected observer test passes with45s duration and unchanged corrected read-before-clock helper. No held-origin/motion/light/learning admission or numeric-limit change.

Installation kept app/camera/serial closed and verified current game/reference/calibration/clocks plus327 backups unchanged. Fresh [session pins](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/origin-trace-release/session-pins.json>) preserve seven accepted stones and pendingWhite8Q17/301. Next: root-supervised45s Q17 observation solely to measure original encoder-bracket availability; refresh camera/setup/readiness before indication. No physical hand/placement or successor movement is included. Physical diagnostic result pending; earlier600s milestones remain completed under their original hosts.

---

<!-- origin-trace-qualified -->
## December 5 — original bracket diagnostics qualified offline

PG-W05 original camera/encoder bracket collection is implemented and offline-qualified: **88 affected default tests /15 frozen-profile checks**, exact source hashes and independent review. [qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/origin-trace-final-tests.json>). It stores at most64 small telemetry summaries and reports every selected source frame's actual<=0.6s bracket, observed pose range and last monitored sequence. Missing/evicted/pre-window brackets and changed/moving owners remain unavailable. All historical-origin/motion/light/learning permit flags arefalse; existing holder/departure admission and numerical limits are unchanged.

Installed host0fc9fd8 remains closed with current preserved state. This diagnostic successor is not installed or physically observed yet. Next bounded action: package/install unchanged-native host successor, refresh current session/readiness pins, then a **45-second Q17 diagnostic observation** to determine whether the actual acquisition path supplies original brackets. This is a distinct PG-W05 collection check, not another ten-minute milestone or a hand/placement test. No human stone movement is requested. FullOFF/serialclose/preservation remain mandatory. General successor guidance, response selection and full center/pose uncertainty propagation remain unimplemented.

---

<!-- successor-readiness-audit -->
## December 5 — next-move origin and response prerequisites

PG-W05 remains next executable offline work. [origin review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/successor-origin-continuity-review-20261205.md>) selects a distinct original pre/post-image encoder bracket within the existing0.6s span plus supervised holding through center qualification; original observation clocks and current authority stay unchanged. Existing logs do not supply that process-local proof. First implement bounded **diagnostic-only collection** at actual telemetry/measurement boundaries, with no held-origin, motion, illumination or learning admission. Qualify missing brackets, selected-frame batches, excursions, changed owners and cancellation before considering the separate typed historical-origin consumer. Sampled stationarity is not a certified continuous-motion bound.

[response audit](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/successor-response-envelope-audit-20261205.md>) compares eight archived measured displacements with the unchanged sparse departure gain envelope: two central measurements fall outside envelope plus5px configured error (5.356px and11.277px outside the gain envelope). Endpoint uncertainty was not independently recomputed; this is diagnostic evidence, not a standalone contradiction verdict. The reviewed local matrix is more accurate on these samples but remains White8/local-domain restricted. All three syntheticWhite10 request variants refuse at the actual scope guard. No new target, model fit, authority or physical test is claimed. Response selection/uncertainty and actual occupied-origin departure remain independent prerequisites.

Installed0fc9fd8 and current preserved state below remain unchanged; hardware/app/camera closed.

---

<!-- hand-work-installed -->
## December 5 — hand standby accounting installed; hardware remains closed

Host **0fc9fd8b927e1ea651ec5fc495e30bae51ff09d0** is installed with unchanged native157311792 / app0.307 build308. Manifest `c34239ae28097bf61e76986d39a0d39b5746952a78e16e58288d0a6ba20987d3`; [installation receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/hand-work-release/install-receipt.json>) SHA `a41f696e794641ba6cdfe0f568e917b4507c538cdfdbd5d76f04fc2f72f57107`. Exact package, signed native pairing, controller identity, current capture path and final binding checks passed. App/camera/driver stayed closed, port unowned; no hardware opening or new physical observation. Current game/reference/clocks/calibration and all327 immutable backups verified unchanged.

Qualification:204 combined default/53 frozen-profile tests and independent review. Intentional hand/generic standby preserves cumulative work; no numerical limits changed. **Physical hand entry/placement and camera handoff remain unexercised.** The completed600-second trials belong to their recorded earlier hosts; installation does not transfer those claims to this change. PG-W03 implementation/installation is complete; its physical hand check is person-dependent. Continue PG-W05 measured-origin/response readiness offline while awaiting that prerequisite.

Current preservation remains [camera-handoff-live-preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/camera-handoff-live-preservation.json>): seven accepted stones, pendingWhite8 Q17/301; paused Black5663.265926416498, White54.51870345789939; gameSHA `c8de2531baf57117e8db304cd3836ca05bf33c58c3e71f2519bdd16db15918a5`, referenceSHA `681b198730c7d0624359d622ec7bd983f8f0b6f161b2125750ef01bd939113d3`. Refresh session and applicable readiness pins before another physical test; never restore older state. The copied600s wrapper is historical preparation only, not a qualified placement observer.

---

<!-- hand-work-qualified -->
## December 5 — hand standby accounting qualified offline

PG-W03 hand/generic standby continuity is implemented and offline-qualified: **204 combined default tests and53 frozen-profile checks**, exact source/test/log hashes and independent review. This is not yet installed or physically exercised. Installed12eef4d remains fully closed. The requested ten-minute milestone remains complete; current seven-stone/pendingWhite8 state, naturally elapsed clocks, reference/calibration and327 backups remain as recorded below.

The exact150-second/25-plan ledger survives same-intent hand/generic standby. Only already optically paused work may charge actual transition T→joined, verified-DARK D once and then exclude intentional parked waiting D→R. Revisions sharing a barrier cannot double-charge; each additional actual SB charges its own transition. Fresh recovery begins atR before loading/binding/geometry. Active episodes retain their original object, start, mode and deadline; any late-start pre-episode gap is charged separately, never by backdating or extending an episode. A process-local negative marker blocks unsupported same-logical-intent resets after retirement. Numeric limits, original camera accounting and all physical authority checks remain unchanged.

[ hand-work-final-tests.json ](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/hand-work-final-tests.json>) · [ hand-work-continuity-independent-review.md ](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/hand-work-continuity-independent-review.md>)

Next: package/install this qualified host successor with unchanged signed native, then continue PG-W05 origin/placement readiness. Physical hand entry and White8 placement still require a person. No repeated nominal600s test is needed to claim those unexercised behaviors.

---

<!-- intentional-hand-work-policy -->
## December 5 — intentional DARK waiting: accounting clarification accepted

The following accepted policy is now implemented and offline-qualified as recorded above; its original clarification is retained here. Keep the exact process-local 150-second/25-plan ledger. Record cancellation time T; only after actual worker join and freshly verified DARK at coordinator time D may accounting settle. If work was already optically paused at T and remains paused after quiescence, charge each actual new SB transition T→D once (revisions joining the same barrier retain its original T), permit intentional supervised DARK waiting D→R without charging correction work, and begin one bounded recovery at fresh same-target activation R before binding/loading/geometry. This dedicated transition charge does not fabricate an optical publication or freeze a recovery episode.

If any initial or recovery episode is active—including one begun while the old worker unwinds—preserve its exact object, origin, mode and existing deadline through waiting/resumption. Never grant a new30-second wall window to an existing episode. The camera-loss path continues charging from T with its existing deadline. All numeric limits and physical authority checks remain unchanged. DARK waiting grants no measured-dot, calibration, placement or illumination authority.

A process-local negative work marker prevents unsupported automatic same-intent reentry from creating a fresh allowance after OFF/terminal/authority loss. Its logical identity (producer, play session and full target identity) is distinct from camera/setup/controller continuity. Reconcile the final ledger after actual join before treating an operation as never started. The marker grants no resume authority; genuinely authorized new targets use normal admission. No cross-process persistence or implicit explicit-Retry reset policy is introduced.

[Concrete plan](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/hand-standby-work-continuity-plan.md>) · [Prior advisory](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/hand-standby-work-accounting-advisory.md>). This is an explicit accounting-policy clarification and implementation direction, not installed behavior or physical hand validation. Installed12eef4d remains closed; latest seven-stone/pendingWhite8 state and preserved clocks below are current. Root continues offline; hand/placement testing still requires a person.

---

<!-- camera-handoff-followup-complete -->
## December 5 — second ten-minute bounded trial complete; hardware closed

Installed host12eef4d / native157311792 / app0.307 build308 completed session1796478084066281000 at **600.128805750 seconds**, with automatic `bounded_indication_test_completed` stop and launcher exit0. Observed provisional indication 478.668726961s (79.7610%); calibration-qualified indication0. Sixteen completed observer non-indication gaps total113.583171166s plus final4.239489750s. These are not exact physical OFF duty. No manual Retry during the timed interval. Peak motor temperatures16C/16C.

FullOFF, serial closure, supervisor exit, unowned port and app/camera closure are verified. [Preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/camera-handoff-live-preservation.json>) passed: seven accepted stones, pendingWhite8 Q17/301, paused Black5663.265926416498, White54.51870345789939; naturally elapsed623.3097147084773s retained. GameSHA `c8de2531baf57117e8db304cd3836ca05bf33c58c3e71f2519bdd16db15918a5`; referenceSHA `681b198730c7d0624359d622ec7bd983f8f0b6f161b2125750ef01bd939113d3`. Current calibration, original reference and327 immutable backups remain unchanged. Never restore older helper pins.

Work/recovery and independent audits are complete:125.991s work used,24.009s remaining,0plans;8 accepted common-witness fallback pairs and7 perimeter-recovery stage successes. No camera handoff occurred in the timed interval, so its cross-worker transfer remains physically unexercised. [completed follow-up](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/camera-handoff-live-result.md>). Both this follow-up and the earlier600.140s PG-W04 milestone remain complete. Next PG-W03 dependency is same-intent hand/generic standby work continuity, followed by PG-W05 normal-play validation. Physical hand/placement checks require a person; no placement has been requested or performed. Root continues offline. a744ede remains withdrawn.

---

<!-- camera-handoff-installed -->
## December 5 — camera-only recovery host installed; physical follow-up next

Host 12eef4ddbc32460fe9e3de3df2629d20e75d7106 is installed with unchanged native157311792 / app0.307 build308. Manifest `ce8b8748790ab17ffa9ab33d7fcc986a23f074a31f1126ae98a4c8fd86919be6`; install receipt `b898cb33453c4b500af9af9fc527a43851a4377fe84c2d09497d9d65ab15133d`. The camera-only candidate has 176 combined default and25 frozen checks plus independent review. Exact ledger/episode continuity, original deadlines and all safeguards remain; the140ms scheduling reserve grants no extra authority. [Qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/camera-handoff-qualification.json>) · [Installation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/camera-handoff-release/install-receipt.json>).

Hardware, app and camera are closed at installation. Seven accepted stones and pendingWhite8 Q17/301 remain; paused Black5039.95621170802, White54.51870345789939. GameSHA `46dcd2322a9b236be4b8e5cb12b296f0fe86443f8a8d99bda99dddb596795530`; referenceSHA `f74b3e99b48b334a32adab051045ec6db5aef83cc55ac8fbc629e8ff0abc5232`. Current calibration, original reference and327 immutable backups are verified. No state restoration, native rebuild or capture migration. Fresh session pins and preflight precede a root-supervised600s headroom follow-up; this is not yet physical qualification of the new candidate.

The prior600.140s PG-W04 milestone remains complete. After camera follow-up, same-target hand/generic standby ledger continuity remains PG-W03 before PG-W05 physical hand testing. No stone placement is requested now. Keep a744ede withdrawn.

---

<!-- camera-handoff-qualified -->
## December 5 — camera-only handoff repair qualified offline

The host candidate schedules existing priority standby near the original camera deadline, using a derived 140 ms reserve. It preserves the exact work ledger and active recovery episode across actual worker join, verified DARK, fresh same-target camera evidence and one-use successor admission. Recovery work is charged from the handoff transition. A provisional-only hold can undergo fresh reobservation without inventing a held origin or startup seed. Expired original authority remains terminal; late scheduling is not guaranteed to recover.

176 combined default checks and 25 frozen-profile checks pass, with independent source review. Default coverage is 101 affected runtime, 50 existing feedback (47 retained plus 3 corrected fixture cases), 17 new lifecycle/worker and 8 scheduling tests. Frozen coverage is 17 plus 8. This is not a fresh 176/25 aggregate run. Original failed and superseded logs remain intact. The earlier three socket/child boundary controls are separately reused. No numerical authority/work limit or native source/build change.

[Qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/camera-handoff-final-tests.json>) · [Independent review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/camera-handoff-independent-review.md>). Installation and physical qualification are next; installed host remains 64c6488/native157311792, app0.307/build308. Hardware/app/camera remain closed and latest closed-follow-up pins below remain current. The 600.140-second PG-W04 milestone remains complete.

This repair is camera-only. Same-target hand/generic standby still needs its own cumulative-budget repair before PG-W05 physical hand tests. [Accounting advisory](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/hand-standby-work-accounting-advisory.md>). Preserve seven accepted stones, pending White8 Q17, naturally elapsed clocks, reference/calibration and 327 backups. Fresh pins and readiness precede a physical follow-up; a744ede remains withdrawn.

---

<!-- common-witness-followup-closed -->
## December5 — follow-up stopped at48.246s on original camera authority expiry

Host64c6488 session1796476062765616000 stopped `serial_authority_expired`; originalcamera699 capture+600ms deadline expired before attemptedSB.19center observations/4lit renewals/1scheduledDARK refresh; work13.792/150s,0plans, so no work exhaustion. Camera700detectcompleted butpublication stalled; exactafter-detect cause underdiagnosis. FullOFF/serialclosure/portunowned/appclosed/preservationpass. [closed follow-up](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/common-witness-live-result.md>). Earlier600.140s PG-W04 milestone remains complete; newcommon-witness headroom acceptance remainspending. Next is boundedPG-W03 deadline/recoveryordering diagnosis, not expired-authorityrelight or limitincrease.

Preserve7stones/pendingWhite8Q17; pausedB5039.95621170802/W54.51870345789939; gameSHA46dcd2322a9b236be4b8e5cb12b296f0fe86443f8a8d99bda99dddb596795530; referenceSHAf74b3e99b48b334a32adab051045ec6db5aef83cc55ac8fbc629e8ff0abc5232; currentcalibration/originalreference/327backups unchanged. Installedpair64c6488/native157311792/app0.307build308, manifest81b63356…. Refreshpins/readiness before anyphysicalretry; rootowns hardware. a744ede withdrawn.

---

<!-- common-witness-installed -->
## December 5 — common-witness repair installed; bounded headroom qualification next

Host64c64887dfe837179867d51427ef7b749202d97b installed with unchanged native157311792/app0.307/build308, manifest81b63356b89e8ceabbe4f23bc6e76aa11921b2fd7f43550003004b0bc0d8dde7; installation receiptcdcbc5f8f701aad4072a3f3752a5d09520039d66b0ef33934928be8cae885d73. On differing independently selected nominal branches, try at most those two original-outline identities and accept a comparison only with independently verified same-branch poses. All common uncertainty branches, source-frame/global nominal transforms, finite/mixed fast paths and provenance predicates remain. No verified pair still invokes bounded DARK recovery; no-joint-pose evidence loss is not waived. Exact3617/3819/3832 replay retains full per-frame proofs and33branch outer envelope;3819unchanged,3832 paired geometry accepted with verified alternative witness.

Completion checks enforce current health/lease/camera/geometry, original session/telemetry identity and authority, original55s light limit,750ms motor proof and4s image age before sparse retention and again before external publication. New actual-consumer tests exposed and resolved late publication and a callback scope bug; original failures preserved. An isolated image-age case expires4s while motor evidence remains fresh. Bounded opt-in rejection retention preserves the existing latest2/128MiB feedback queue across successful retries, with no extra live image/file work and encoding only after fullOFF/quiescence. These are historical rejection diagnostics, not necessarily terminal outcomes; later failures may evict earlier ones.

130combineddefault/30combinedfrozen checks, exact replay and independent review pass; no fresh130/30single-suite claim. Unchanged inputs/builds reused underTEST-01; [qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/common-witness-qualification.json>). New physical acceptance is pending. The prior600.140s/76.04% indication milestone remains complete; this follow-up evaluates headroom, not a reopening of PG-W04. All safety limits unchanged. Root remains sole hardware owner. App/camera/controller closed atinstallation;7stones/pendingWhite8Q17 preserved, paused clocks{'whiteSeconds': 54.51870345789939, 'blackToPlay': True, 'blackSeconds': 4969.364298}, gameSHA329df3aaecd956216143d2fb5b22b0884b9bc0b7df78b30345dc46a7ad8507cc, referenceSHA5789851556a2392d9cdfabc042829d5501cc81f86780ab5957060999d8649b27; original reference/current calibration and327backups verified. No restore; a744ede withdrawn.

---

<!-- post-endurance-offline-work -->
<a id="december-5--current-offline-work-after-completed-endurance"></a>

## Historical checkpoint — December 5 — offline work after completed endurance

PG-W04 is complete with the limitations below. PG-W03 recovery-cost audit finds59.20s scheduled-only,65.98s perimeter-only,14.60s mixed and7.53s initial work. Bounded common-branch witness experiment is in progress; no production/runtime change. Common candidate enclosures are not verified feasible poses. [recovery diagnosis](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/endurance-recovery-churn-diagnosis-20261205.md>); [cost audit](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/endurance-recovery-cost-audit.json>). PG-W05 offline successor-authority audit is next/in parallel: current response pinned toWhite8 and provisional indication is not a qualified departure seed. [normal-play plan](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/normal-play-next-plan-20261205.md>). Human availability was requested for later hand/placement checks; no stone change requested yet. Hardware/app remain closed; latest pins below remain current.

---

<!-- surface-recovery-endurance-complete -->
## December 5 — ten-minute indication trial completed; offline robustness and normal-play work next

Session1796473581408271000 completed600.140341709s after confirmed Q17 indication with host98497153401249d4ccaf6c570a97dcff8941e141, unchanged native157311792/app0.307/build308. Observed provisional indication456.368426460s (76.0436%); calibrated indication0. Seventeen completed non-indication gaps total132.753325707s, plus final7.157056417s. These gaps include DARK and pre-indication optical work, not exact physical laser-off duty.200 provisional center observations,46 lit renewals,10 scheduled DARK refreshes;12 recovery-stage successes include4 nominal-reference mismatches and8 no-joint-pose cases. No manual Retry during timed interval. PG-W04's bounded milestone is complete, not uninterrupted or calibration-qualified holding. See [completed trial](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/surface-recovery-live-result.md>) and [independent review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/surface-recovery-endurance-review.md>).

Observer stop was `bounded_indication_test_completed`; worker `Gameplay lease revoked` followed observer-requested shutdown during optical work. Full OFF, serial closure, supervisor absence and unowned port verified; app/camera closed. Work147.308955167/150s,0plans, only2.691044833s remaining. New evidence justifies a bounded PG-W03 recovery-cost diagnosis before further extended exposure; no budget or authority limit change. PG-W05 preparation follows: present reviewed response is pinned to White8 Q17, so normal next-move guidance needs explicit successor qualification. Actual hand/stone-placement checks require a person; pendingWhite8 remains unplaced. Continue autonomous offline work while awaiting availability, not routine approval.

Preserve7accepted stones/pendingWhite8Q17/301; pausedB4969.364298/W54.51870345789939; gameSHA329df3aaecd956216143d2fb5b22b0884b9bc0b7df78b30345dc46a7ad8507cc; referenceSHA5789851556a2392d9cdfabc042829d5501cc81f86780ab5957060999d8649b27. Original reference/current calibration and327immutable backups unchanged; naturally elapsed622.262818208s retained. Installation manifest931539ee4bdec19bbf3c183ff56a0ed72b30719549cfb8c651acb072b4f46775. Optical4s/geometry30s/renewalage6s and all other safeguards remain. Refresh current pins/readiness before any new physical test. No restoration or desktop screenshot; a744ede withdrawn.

---

<!-- surface-recovery-installed -->
## December 5 — paired-surface evidence recovery installed; ten-minute retry next

Host 98497153401249d4ccaf6c570a97dcff8941e141 is installed with unchanged native157311792/app0.307/build308. Manifest 931539ee4bdec19bbf3c183ff56a0ed72b30719549cfb8c651acb072b4f46775; installation receipt 6e812f50d47dc65787707950e6c532780e12c80001733f77b6c24be475f4b41b. Exact DARK3617/accepted3819/failed3832 replay establishes a different independently selected nominal witness, despite all33 candidate branch enclosures remaining common (not33 independently verified feasible poses). The strict paired comparison still refuses3832. Only this verified nominal-witness mismatch is now typed as unavailable evidence and routed through existing bounded DARK recovery. All earlier identity, provenance, authority and geometry checks remain required; other contradictions and hardware faults remain terminal. Recovery requires acknowledged DARK and fresh geometry, causal pose and measured dot before useful indication. Original scope and cumulative work/recovery limits remain.

26 targeted default tests and11 exact frozen-profile checks pass; exact geometry payloads before/after are unchanged, and independent review passed. The root's first final test invocation omitted PYTHONPATH and imported no tests; its failed log and corrected5-test pass are both preserved. Unchanged native/center/pose/admission/light scheduling qualification is reused under TEST-01. See [qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/surface-recovery-qualification.json>) and [installation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/surface-recovery-release/install-receipt.json>).

App/camera/controller closed at installation. Seven accepted stones and pending White8 Q17/301 preserved; paused clocks {'blackSeconds': 4347.101479792036, 'blackToPlay': True, 'whiteSeconds': 54.51870345789939}; game SHA 251950c64fd2c65b3292264fad9a6e355d3b473c47f991a2729bf6c7febb585c; reference SHA ed3faa8eaff5f7e87580d9a9324e9ccafe14a8e6da1995cc518b3c8262d438eb. Current calibration, original reference and327 immutable backups verified. All limits unchanged, including optical4s, geometry30s, renewal age6s, light55s and work150s. a744ede remains withdrawn. PG-W03 narrow repair leaves the active queue; PG-W04 fresh readiness and600s retry is next. Latest physical result is still360.755s, not a ten-minute success. Root owns hardware and continues Dave's authorized repair/retry and subsequent roadmap work.

---

<!-- light-renewal-live-closed -->
## December 5 — six-minute run closed; paired-surface comparison under diagnosis

Host bbcf24a session 1796472130879533000 reached 360.755 seconds of indication, with 304.288 seconds observed light, 130 center observations, 30 lit renewals and eight successful scheduled DARK refreshes. It stopped at `Dark/lit surface comparison is invalid` for frame 3832 versus DARK 3617. Work used was 62.698 seconds with zero plans; no light-cap or work-budget exhaustion. The specific comparison invariant is not established yet. PG-W03 is reopened narrowly before PG-W04; the ten-minute trial remains unpassed. See [closed result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/light-renewal-live-result.md>).

Full OFF, serial closure, absent supervisor and unowned port passed; app/camera closed. Preserve seven stones and pending White8 Q17/301; paused Black 4347.101479792036, White 54.51870345789939; game SHA 251950c64fd2c65b3292264fad9a6e355d3b473c47f991a2729bf6c7febb585c; reference SHA ed3faa8eaff5f7e87580d9a9324e9ccafe14a8e6da1995cc518b3c8262d438eb. Original reference, current calibration and all 327 backups are preserved. Installed pair remains bbcf24a/native157311792/app0.307/build308, manifest6132e6e4…. Never restore older helper pins. Root continues the authorized diagnosis, repair and retry. a744ede remains withdrawn.

---

<!-- held-light-scheduling-installed -->
## December5 — bounded-light scheduling repair installed;600s retry next

Hostbbcf24adef3c4db7a8d6caece124c9bcaefc5e1a installed with unchanged native157311792/app0.307build308; manifest6132e6e40d8d7f544fe97dd6dad61c24b6bc7b807d96b0e3e771777e1e8225a8; installationreceipt9cffbb953647f8e6c75cb2a6d098ed4a6e326026e89daef523efefc43b06a635. Allheldreads prospectively reserve existing work before original55s lightcap: multi-frame allowance21s including unchanged2s DARKreserve; ordinary experimental allowance14s. These are derived scheduling allowances, not increased authority limits. One renewal_due snapshot selects both allowance/path; postoptionalwork rechecks due flags and discards oldsample when refreshdue. ExistingDARK→freshgeometry/pose→SWEEP→newdot path remains.4s optical/30s geometry/age6 renewal/750msmotor/150swork/30srecovery andallother limits unchanged. Geometry's separate2s expirycheck remains; CPUstalls still failclosed.

148combined default tests (147retained+1new finalboundarytest),7final frozenchecks andindependentreview pass; notafresh148fullrun. Previous unchanged center/renewal/admission/proof/native evidence reused underTEST-01. App/camera/controller closed atinstallation;327backups andlatest7stones/pendingWhite8Q17 preserved. Game3488c844…, reference66706099…, pausedB3962.4007983752526/W54.51870345789939. PG-W03 narrowrepair leaves activequeue; freshreadiness and600s PG-W04 retrynext. No physicalsuccess claimed;root solehardwareowner,a744ede withdrawn.

[Installation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/light-renewal-release/install-receipt.json>) · [Qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/light-renewal-qualification.json>)

---

<!-- center-proof-live-closed -->
## December5 —53.449s Q17 indication; bounded-light renewal scheduling repair next

Host4162161 trial1796471253123520000 achieved53.449s indication,53.233s observed provisional light,21 center observations and5 lit geometry renewals, then `Post-image pose exhausted bounded illumination`.600s remains unpassed. Correctionwork7.582s/0plans confirms stationary pause behavior during this run. PG-W03 reopened for scheduling/recovery at existing55s hostlight cap; no limit increase or blanket transient fault. See [closed result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/center-proof-live-result.md>).

FullOFF/serialclose/supervisorabsence/unownedport passed; app/camera closed. Preserve7stones/pendingWhite8Q17, pausedB3962.4007983752526/W54.51870345789939, gameSHA3488c844911f6f58146d4762354aaa7e06d7b8c7983e22b7c92a614f573d83b2, referenceSHA6670609941ed1d033568e1b8fa124e45ad290accf22ba9f0cce30fe58bca350b; originalreference/currentcalibration and327backups verified. Installedpair4162161/native157311792/app0.307build308, manifesta5561867…. Refresh successor pins, never restore old state. Root continues authorized repair/retry. a744ede withdrawn.

---

<!-- center-proof-installed -->
## December 5 — exact center sample proof repair installed

Host4162161eaa8261ec9b47166b6ea1410da819a3fa is installed with unchanged native157311792/app0.307build308; manifesta556186705c2df804f2865e91fff6853f3a246540e26e460923f34ba89f94a07; installation receipt1d77c71811479b96fe534452b0f32851041efa106038cdac35deeb553e7dab3d. Frame208 diagnosis established a4.558853294867049e-15 difference between original and independently recomputed center uncertainty. Qualification accepted existing numerical equivalence, but proof substituted recomputed value then rejected exact original identity. The constructor now retains the original qualified sample value; no tolerance, source/scope, clearance, age or authority checks changed.5 focused default tests,3 frozen checks and independent review pass. Previous unchanged center/renewal/admission/native results reused underTEST-01.

App/camera/controller closed at installation; current gamea19641ce…, reference9055ec76…, pausedB3886.1120058335364/W54.51870345789939,7stones/pendingWhite8Q17 and327backups preserved. PG-W01 narrow repair leaves active queue; fresh readiness and600s PG-W04 retry next. No physical success claimed. Root owns hardware and continues repair/retry autonomously; a744ede withdrawn.

[Installation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/center-proof-release/install-receipt.json>) · [Qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/center-proof-qualification.json>) · [Exact diagnosis](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/center-provisional-bound-identity-diagnosis.json>)

---

<!-- admission-phase-live-closed -->
## December 5 — frame208 center qualified; response activation failed

Hostf1e3d20 trial1796470756754660000 stopped before accepted indication: `Reviewed local response requires final-fine separated margin proof`. Center surface qualified, but no typed provisional proof reached activation. PG-W01 reopened narrowly for producer/consumer diagnosis before PG-W04 retry; all limits remain. See [closed result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/admission-phase-live-result.md>). No600s success, transport race or controller latch established.

FullOFF/serialclose/supervisorabsence/unownedport passed; app/camera closed. Preserve7stones/pendingWhite8Q17/301, pausedB3886.1120058335364/W54.51870345789939, gameSHAa19641ce12e3d597a0394103eb4a47cad8aaefc605dcdca2d423b078d976ca7b, referenceSHA9055ec76757f59d0c6202fc9bce1d724445112e17831e754a0bcd5b0b9547cea. Current calibration/original reference and327backups verified. Never restore old helperpins. Installedpair remainsf1e3d20/native157311792/app0.307build308, manifest3f5b2112…. Root continues offline repair then refreshes exact release/readiness before retry. a744ede withdrawn.

---

<!-- admission-phase-installed -->
## December 5 — cold-admission phase repair installed; fresh600s trial next

Installed hostf1e3d202dbafa3bd193665ab09adff1519981cbf with unchanged native157311792/app0.307build308. Manifest3f5b211259c67c7d56ade81a79e5af01c8aa5c87df4a35b4e072dac851082621; installation receipt408103dfd780b73a759034446536029b51a667013d22a2633b6b73651afa6d9d. Successful cold admission now publishes authenticated dark approaching before prelight work; failed admission/authority loss remain refusals.120 targeted default tests,4 frozen checks and independent review pass; selected600s observer regression passes. Original stale-cause detail gains bounded diagnostic tracing; no cause is invented. All numeric limits/native build unchanged; earlier center and renewal qualification reused for unchanged inputs.

Package/final-path/signature/capture contract and327-backup checks passed. App/camera/controller closed at installation. Latest game170a17a5…, referencec09384c0…, pausedB3864.078945875168/W54.51870345789939 retained. Fresh readiness and600-second root-supervised retry next; no physical success claimed. PG-W03 narrow repair leaves active queue; PG-W04 remains first. Continue canonical roadmap after endurance per Dave. a744ede remains withdrawn.

[Installation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/admission-phase-release/install-receipt.json>) · [Qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/admission-phase-qualification.json>)

---

<!-- center-renewal-second-closed -->
## December 5 — resumed trial closed; cold-admission phase repair underway

Session1796469887159000000 stopped before accepted indication: host camera_frame_stale, automatic full-OFF retry, then native arming_timeout despite successful GA admission5.423s earlier. Host failed to leave arming during prelight work. PG-W03 is reopened for this narrow host phase repair before PG-W04; unchanged deadlines and native build are retained. Initial stale exception mechanism remains unresolved; no camera/transport race is claimed. No ten-minute success yet. See [closed result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/center-renewal-second-result.md>).

Installed pair remains d24e8a7/native157311792/app0.307build308, manifest33cc12c2…. Full OFF/serial closure, supervisor absence and unownedport verified; app/camera closed. Preserve7stones/pendingWhite8Q17/301, pausedB3864.078945875168/W54.51870345789939, gameSHA170a17a5311353fa98e2d4f6b69246b4d18bc3694d061a833ad39162a4c65c68, referenceSHAc09384c0208e7d7c19576cfdf4022b831be27ba19526f7571ec5c9a44aa2b5c1. Original reference/currentcalibration and327backups preserved. Refresh next wrapper pins from this state; never restore older snapshots. Dave authorizes continued repair/retry and roadmap work after success; root alone owns hardware. a744ede withdrawn.

---

<!-- endurance-resumed-unlocked-20261205 -->
## December5 — Mac unlocked; repaired-host endurance session resumed

Dave explicitly requests autonomous completion of the ten-minute trial, repair/retry of failures, then continued work down the canonical roadmap. macOS unlock, unchanged game/reference/installation pins and unownedport were verified. Session1796469887159000000 uses installedd24e8a7/native157311792/app0.307build308, with the corrected600-second observer. Camera preflights passed1.862px/1.968px; freshOFF→Retry→newOFF→Resume completed. Root owns the live controller; pendingWhite8Q17 remains unplaced. This session subsequently closed before indication; see the newer closed-result checkpoint above. No source/limit/native change or screenshot.

[Active session](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/center-renewal-endurance-02/active-attended.json>)

---

<!-- center-renewal-screen-lock-20261205 -->
## December5 — installed repair ready; macOS unlock required for physical continuation

Current pair remains hostd24e8a7/native157311792/app0.307build308, manifest33cc12c2…. The second app-only attempt1796469148304096000 encountered a locked macOS session (`CGSSessionScreenIsLocked=true`); accessibility controls were unavailable. **No launcher/controller session began.** Root closed app/camera and verified unownedport and unchanged game/clocks/calibration. No fake new hardware receipt: the prior6.383s trial's verified fullOFF/serialclose remains latest actual hardware evidence.

Dave's autonomous supervision authorization remains sufficient. The external readiness requirement is to unlock the Mac so native paused/bridge/motor-ready/Retry/Resume controls can be checked normally. An asynchronous unlock request is pending. No broader optimization or physical bypass is authorized/needed. Goal is not complete;600-second endurance remains unpassed.

Prepared next wrapper: `/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/center-renewal-endurance-02/laser-test.py`, installation receiptSHAf4e76c55f5e520d157338d10db1e725c7ffe709d59496f0b1425e494a3048fee. It preserves the corrected observer600s and exact installed pair; latest camera-only reference persistence is independently pinned. After unlock, run start→AX paused/bridge/motor-ready readiness→hold→freshOFF→Retry if shown→newOFF→Resume. Root alone owns hardware. If any state changes meanwhile refresh pins; never restore older state.

Current gameSHA2a95693a0feff98bc325931270b26d7c477c9faa89b24a801813045bac4650a1; pausedB3831.727414625231/W54.51870345789939;7accepted stones/pendingWhite8Q17/301. Current referenceSHA9c80cfa0fc31e4748c9d94331d6bd68b0d5e51f2c9e3e52dabe20ba7a1db9734 reflects natural savedAt persistence; original reference and tracked calibration unchanged.327 backups remain preserved from installation/closed-trial audit. No restoration, desktop screenshot, capture migration or firmware upload. a744ede withdrawn.

[Camera-only closure](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/center-renewal-screen-lock-preservation.json>) · [Prepared continuation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/center-renewal-endurance-02/README.md>)

---

<!-- center-renewal-installed-20261205 -->
## December5 — renewal-order fix installed; refreshed endurance attempt next

Installed hostd24e8a7bb9b9fe526815344cc86a2472d2f46015, manifest33cc12c282e86e50481e1e9902a07f4a534d49dab31672acd9c3bf47f405a93d, unchanged native157311792/app0.307build308. Installation receiptf4e76c55f5e520d157338d10db1e725c7ffe709d59496f0b1425e494a3048fee. Fresh causal encoder proof after optional lit renewal is installed;66 combined affected tests,2 frozen checks and independent review pass. Initial center249+41 and native/classifier results reused. All runtime values unchanged. Final path/package/signature/capture/327-backup checks pass; previous host6d6b92e retained. App/camera/controller closed at installation.

Preserved latest game2a95693a…,reference8bf6577d…,pausedB3831.727414625231/W54.51870345789939. Next: fresh readiness and another600-second agent-supervised trial withWhite8 unplaced. PG-W03 narrow ordering repair is implemented/installed; physical acceptance remains in PG-W04. Previous failed trial remains failed; no endurance success claimed.

[Installation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/center-renewal-release/install-receipt.json>) · [Qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/center-renewal-qualification.json>)

---

<!-- center-first-live-closed-20261205 -->
## December 5 — center trial closed at6.383s; renewal motor-proof ordering under repair

Installed6d6b92e/native157311792/app0.307build308 reached accepted center-based Q17 indication but stopped after6.382909125s of the requested600s. First center/correspondence qualified (total error0.162cell). First five-frame lit renewal then failed `Post-image motor evidence expired before optical publication`: optional geometry pixel work occurred after the causal encoder pair. Native scope changed to camera_unverified and paused the game. No transport race or controller latch established. FullOFF, serialclose, supervisorabsence and unownedport verified; app/camera closed.

Fresh post-computation causal encoder evidence is now implemented offline; original image clocks,750ms motor age, drift/generation/light checks and every limit remain. A failing-before-fix reproduction and66 combined affected tests (65 original successes plus1 corrected fixture rerun), with2 exact-profile checks, support the narrow fix; source review/release pending. PG-W03 is reopened for this observed publication-order blocker before PG-W04 resumes. Earlier center-measurement implementation is not rolled back or reset.

Preserve7stones/pendingWhite8Q17/301; game2a95693a0feff98bc325931270b26d7c477c9faa89b24a801813045bac4650a1; reference8bf6577da775cff6635373977030ec68559cd140a1b316ed9ea438ac93dc9b83. PausedB3831.727414625231/W54.51870345789939;28.910219250s natural elapsed retained. Original reference and tracked calibration unchanged;327 immutable backups verified. Never restore the previous release helper pins. No screenshot/capture migration. a744ede withdrawn.

[Closed-trial report](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/center-first-live-result.md>) · [Preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/center-first-live-preservation.json>)

---

<!-- center-installed-20261205 -->
## December 5 — center measurement host installed; ten-minute trial next

Installed host **6d6b92e0e58551f0e2ebecc1385bcc285407ccb1**, manifest`aa941429a0cd86ac03c911377adb964e527150d44d96c6f1d82196145611426d`, against unchanged signed native157311792/app0.307/build308. Installation receipt`b90e31c834882d3651c13dd25dc4bba7474f3bae9d8ad92d8b3738cebe3c3fb5`. Exact final-path binding, complete package/native inventories, strict signature, unchanged effective runtime, capture contract and327 backup checks pass. Installation preserved gamef2d6a945…, reference8b56990a…, both clocks and calibration; app/camera/driver remain closed. Previous hoste73743da retained; a744ede withdrawn.

PG-W01–03 implementation/offline qualification and installation are complete; **physical acceptance remains pending in PG-W04**. Next is fresh camera/setup/OFF readiness and the600-second agent-supervised trial, with White8Q17 unplaced. Corrected observer selection pins the current installation/game and600-second duration; no human attendance is claimed. No new native build, hardware use, screenshot or state restoration occurred during installation.

[Installation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/center-measurement-release/install-receipt.json>) · [Release/trial plan](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/center-measurement-release/README.md>)

---

<!-- center-runtime-qualified-20261205 -->
## December 5 — center measurement, stationary accounting and recovery qualified offline

Host`6d6b92e0e58551f0e2ebecc1385bcc285407ccb1` implements PG-W01–03; **not installed or physically validated yet**.249 affected default-profile tests and41 checks under the exact unchanged frozen runtime pass. Independent source review found no remaining release blocker. Exact archived frame245 passes actual detector→center qualification→indication/live correspondence with total aim error0.1793375186cell within0.20. Its original rectangular receipt remains `stone`; no early-return receipt is whitelisted.

The center envelope includes quantization/pixel support, alternate-estimator spread and selected-frame weighted-center variation; exact PNGs, median precision, subtraction baseline and DARK identity bind its process-local proof. Independent reference-backed complete native occupancy, coverage, provenance and paired geometry/scene continuity establish board attribution under the existing detector premise. This supersedes the earlier checkpoint's implication that an additional universal reflection discriminator was required. Existing ambiguity/reflection controls remain; this engineering envelope does not claim universal physical-axis/noise bounds.

Calibration eligibility comes from independently qualified measured correspondences, informative motion and later independent validation. A new regression rejects a model contradicted by precise center evidence; no model gate was loosened. Requested coordinates remain excluded as labels. Single-frame serialized training stays embargoed. Center-only provisional motion retains the reviewed frozen final-fine response even if a learned patch is available.

**Explicit HOLD-01/TIME-01 policy:** checked stationary center publication pauses correction-work accounting. Actual correction, drift, scheduled renewal and recovery resume the same cumulative150-second work/25-plan ledger, without reset. The recovery cap remains30seconds. Original optical4s, geometry30s, renewal age6s,0.20cell aim and every controller/thermal/lease limit remain. A600-second observer bounds this trial; it does not extend correction authority. Twelve production-path tests include600 simulated seconds with fresh typed center proofs and no grid/adequate grant.

**REC-02:** known missing center/coverage evidence uses the existing sole recovery owner and one acknowledged DARK stationary retry per episode. Fresh pose/frame/geometry/occupancy/authority are required before relighting. Persistent refusal remains terminal `laser_optical_fault`; detailed evidence reasons do not replace its wire classification. Controller/transport/provenance/scope contradictions and failed DARK retain terminal behavior.

Installed remains app0.307/build308, native157311792, hoste73743da. Gamef2d6a945…, reference8b56990a…, pausedB3802.8171953749843/W54.51870345789939, seven stones/pendingWhite8Q17/301 and327 immutable backup files preserved. App/camera/hardware stayed closed. Host-only staging and installation are next, followed by refreshed readiness checks and the600-second trial. Dave explicitly requests autonomous continuation; documented agent-supervised laser-only testing requires no human attendance. Physical adjustments/stone placement would still need assistance. No restoration, screenshot or capture migration occurred. a744ede remains withdrawn.

[qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/center-runtime-qualification.json>) · [source/review and retained logs](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/host/review/center-measurement-20261205/README.md>)

---

<!-- center-geometry-offline-20261205 -->
## December 5 — PG-W01 geometry candidate qualified offline; measurement qualification remains

Source host22dd0fc on `codex/center-measurement-20261205` adds a **disconnected center-geometry candidate** with independent completeness/coverage/provenance/continuity checks. Exact245 passes geometric separation despite its legacy box-based stone receipt; candidate grants no runtime, calibration, light or motion permission.54 distinct tests pass on a combined52+2 basis; two obsolete expiry fixtures reproduced on baseline and were corrected against the unchanged4s policy. No native rebuild, installation or physical test. See [offline checkpoint](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/center-geometry-checkpoint-20261205.md>) for source/test pins, reconstructed replay context and limitations.

PG-W01 remains first: intrinsic center localization uncertainty and independent board-surface attribution are not yet qualified. Current dot uncertainty is0; whole-component/red-lobe centroids differ0.442243px on245, an estimator difference rather than an accuracy bound. Qualify bias/halo/reflection/occlusion controls before runtime integration. Calibration uses the same reliable-center principle, not a blanket clear-box rule. The existing single-frame embargo prevents serialized training; a separate intentional live model collects correspondences but requires informative motion and later validation. Two stationary synthetic samples produced no validated patch or active response. New center eligibility remains disconnected from both paths.

Installed remains app0.307/build308/native157311792a0c763b00c6016c6d0d0c33ce2c2ecc/hoste73743da41172807259822d41d816fc60756ce30. Hardware/app/camera not opened; latest fullOFF remains the prior closed trial. Current gamef2d6a9457c4966aa898c2b09b8efa2948abc7bab60bb16e24fade3e33629338a and reference8b56990a1d8d98b5497063640878a51b984da94fc1bbaea14ea6e2b470e0c8b1 rechecked unchanged. Seven stones,pendingWhite8Q17/301,clocksB3802.8171953749843/W54.51870345789939 and current calibration preserved;327-file backup verification reused with no backup writes. No capture move/copy/deletion/upload, restoration or screenshot. All runtime limits unchanged; a744ede withdrawn. RoadmapPG-W01→02→03→04 remains authoritative; fresh pins/setup/readiness before physical work.

---

<!-- roadmap-and-center-calibration-20261205 -->
## December 5 — maintained roadmap and center-based calibration decision

Dave requests a continually maintained, ordered list of technologies, capabilities and features. [ImplementationRoadmap.md](ImplementationRoadmap.md) now owns that queue and its completion/retirement ledger; reconcile it at task start, meaningful changes and handoff. The integration checklist remains authoritative for installation, preserved state and physical results.

Latest design clarification: a trustworthy measured dot center on the board surface and its uncertainty govern aiming, holding **and calibration eligibility**. A clear full bounding footprint is not inherently required for calibration; the earlier provisional-only recommendation is superseded. Independent measurement quality, observable coverage/provenance, current authority, informative correspondences and model validation still apply. Current runtime gates and single-frame no-learning policy are unchanged; no code, build, installation or hardware test in this documentation update.

Priority: center qualification, stationary-hold/work accounting and bounded automatic recovery enable the requested ten-minute endurance milestone; optimizations and conditional direct-crossing research follow. The latest trial remains closed/failed at5.923s, hardware off, with preservation pins in the unchanged closed-trial entry below. Fresh pins are required for any later physical operation. The existing150s work budget and other limits remain unchanged.

---

<!-- endurance-20261205 -->
## December 5 — ten-minute Q17 endurance trial closed after optical surface refusal

**Session1796464527922593000 CLOSED; endurance failed.** Requested600s, observed5.923428708s after first provisional indication, with5.709317083s adjacent-sample confirmed light and0s calibration-qualified light. Seven accepted surface/provisional observations, eight dot measurements including rejected245, one lit geometry renewal. Frame245 surface receipt reported `stone` / `dot_overlaps_detected_stone`, nearest `native-stone-6-16-16`; generic `LaserOpticalFault` then reported missing new localized-center/exposed-board proof. Native hard-fault handling paused the game and invalidated scope; observer `native_recovery_scope_changed` is consequential. No transport race is established. The visible bright dot appears separate from the white stone to Dave; subsequent exact replay below identifies rectangular-footprint overlap. Receipt classification alone does not establish physical dot contact.

Installed unchanged: app0.307/build308/native157311792a0c763b00c6016c6d0d0c33ce2c2ecc, hoste73743da41172807259822d41d816fc60756ce30, manifest2c1fa628aabd809243f45ac51c36af9959cefa4c084d01ab4b3373d3ede4bb4e. FullOFF, serialclose, supervisorabsence, unownedport and app/driverclosure verified; root reports camera closed. Root alone owns hardware. No live operation remains active.

**Preserve final state:** seven accepted stones300,60,287,72,289,320,319; pendingWhite8Q17/301. Game`f2d6a9457c4966aa898c2b09b8efa2948abc7bab60bb16e24fade3e33629338a`; paused clocksB3802.8171953749843/W54.51870345789939,blackToPlay=true. Keep naturally elapsed24.921348708s. Reference`8b56990a1d8d98b5497063640878a51b984da94fc1bbaea14ea6e2b470e0c8b1` changed only savedAt; original reference/camera identity and current tracked calibration unchanged. All327immutable backup files verified. No restoration or capture move/deletion/upload. Refresh session/game/reference pins before later physical work; current trial startup pins are historical.

**Preparation remains recorded:** Dave confirmed present, setup unchanged and ready for600s. Eight targeted successor-observer tests and offline signed-pair preflight passed; corrected post-read-clock observer reused, no production change/rebuild. Camera preflights1.710/1.750px passed and freshOFFrevision6 confirmed. Retry was absent because the restored paused app lacked suppressed/interrupted/gameFaultNeedsRecheck state; attempted Retry did nothing and new-OFF wait timed out. These are preserved preparation failures, not a passed Retry sequence. Enabled normal Resume followed source/UI inspection and confirmedOFF.

**Exact replay and accepted design direction:** Offline replay reproduced occupancy evidence`c9dd8087c0daf7d54ec7331cd981c78060515e106f62d51656bdb23cf30c39fe` and geometry uncertainty0.05982622792524676cell. The measured rectangle[1398,736]–[1424,763] overlaps the projected white-stone polygon by1.572141528sqpx, with about0.3383px maximum vertical penetration, before the0.25cell margin or stress envelope. The two-center projected envelope has positive clearance to all stone/unknown regions; minimum0.2393137533cell already subtracts0.04cell stone uncertainty. Dave explicitly requests using the dot center rather than its box. Accepted direction: center-based provisional indication/hold with original identity, age, pose, hand, geometry and strictly positive uncertainty-adjusted center clearance; full-footprint classification/calibration/learning stay separate. Not implemented, installed or behaviorally tested. Before implementation, independently enforce complete occupancy, coverage and provenance: a `stone` receipt exits the current verifier early and cannot simply be whitelisted. Unchanged150s provisional active-work limit remains a separate pending policy decision; separating stationary hold time from correction work is recommended but unchanged. [Replay](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/endurance-frame245-overlap.json>) · [Measured-region figure](</Users/Dave/SGFPlayerClean/PhysicalGo/Captures/Analysis/Endurance-20261205-frame245/frame245-measured-regions.png>).

**Next:** Dave requests automatic recovery instead of routine user Retry. Exact rejected245 replay is complete; implement no shortcut around independent center qualification. No recovery implementation or limit change yet. Preserve terminal controller/transport/serial-authority faults, acknowledgedDARK/fresh requalification, original scope and finite work ledger. Unchanged150s active-work budget keeps running during provisional indication;600s observer does not override it, and an early-refusal fix alone cannot establish ten-minute provisional endurance. Optical4s,geometry30s,renewal age6s and all other safeguards retained; a744ede remains withdrawn. Direct intersection detection and frame reuse remain deferred proposals. [Closed endurance result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/endurance-20261205-result.md>) · [Preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/endurance-20261205-preservation.json>) · [Exact rejected245](</Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796464527922593000/1796464575096844000/events/1796464654671180000-feedback-14/optical-failure-evidence/attempt-00/frame-01-broker.png>).

---

<!-- live-control-exchange-live-closed-20261205 -->
## December 5 — live-control fix installed; bounded provisional Q17 observation completed

**Installed:** signed app0.307/build308, native`157311792a0c763b00c6016c6d0d0c33ce2c2ecc`, host`e73743da41172807259822d41d816fc60756ce30`.
Manifest`2c1fa628aabd809243f45ac51c36af9959cefa4c084d01ab4b3373d3ede4bb4e`; installation receiptSHA`c43fc8efd37f5262f07ae427911e6ba4f086b7210977c5132c9529ba39bd571b`.
Runtime profile`370b7ab076c0dcf6f6fe1265af302534a1bfc29de41dc3cd48f10c18130b180d`, effective`bd3abddaa00a29269397309ec443a2c2905eb8aa95ac775c330eed5165e3bc63` unchanged.
Native0.306 rollback is`/Users/Dave/Applications/.PhysicalGo-0306-live-control-rollback.app`; hostb9c0d27 and prior packages retained. a744ede remains withdrawn.

**Previous failure established:** host camera frame191 reached its600ms bound during a743.378ms metadata read stall; standby was3.605ms late while native frame195 was only194.605ms old. Native status and host request reads stalled concurrently. Exact OS wait cause and original child's winning absolute deadline were not retained. This was not the4s optical/30s geometry limit. The original failed full-OFF gate remains preserved, separately from its rawOFF acknowledgement.

**Fix:** bounded original-JSON local datagrams for request/safety/status, with existing file mirrors and initial fallback. Original evidence timestamps and all guards retained. Structured serial authority retirement remains terminal, records original bounds and permits truthful fresh causal OFF; unrelated controller/transport/OFF/close faults still latch. Both socket peers use the byte-exact directory`/Users/dave/Library/Application Support/Physical Go/LaserBridge`; capitalized filesystem aliases must not change socket path spelling. No capture migration.253distinct host tests are a combined retained-plus-targeted basis, including14exact signed endpoint-transition tests and7retirement cases rechecked with an actual full-OFF receipt. Four affected native suites plus new socket checks and actual Swift/Python datagrams pass. One necessary native rebuild; unchanged classifier inputs/binary and geometry qualification reused underTEST-01. Initial failed packaging/native identity logs retained; corrected exact signed tuple is narrowly scoped to historical17fe9e9 Q17.

**Trial1796463134203520000 CLOSED, bounded observation passed.** Capture run1796463199129098000. Camera preflights1.840/1.824px passed; freshOFF6→Retry→newOFF7→Resume.20.064211s observation,28accepted provisional measurements at2757/2178, two geometry renewals, zero correction moves. Raw dot-center error0.036404–0.062234cell, total error0.093787–0.138785cell. Calibration qualification remains0s: all28full-footprint surface clearances remained unknown/below0.25cell. This is not a calibrated hold or a longer endurance result.

Original observer receipt reports19.010857s indication and two0.207775/0.214167s gaps. Audit proves both are pre-read clock races: returned status was newer than the observer's earlier wall sample by4.768µs/720.739µs. Both reported confirmed illumination; no corresponding dark/recovery commands. Serial SWEEP-ack→first planned OFF interval21.055937s is command evidence, not directly measured beam duration. No recurrence of authority/transport failure; worker lease revocation occurred during planned teardown. **FullOFF, serialclose, supervisor exit and unowned port all verified; app/camera closed.**

734retained camera metadata reads: median0.135937ms,p95 0.190541ms,max1.337583ms. Cache capture ages max264.107ms; zero stale outcomes/slow camera/slow request events in retained trace. Four31.285–41.142ms status mirror writes. Trace prefix covers neither the first2.13s of indication nor per-read transport provenance; do not claim universal latency or direct per-packet attribution.

**Observer correction after the run:** a new reviewed helper reads records before sampling its comparison clocks. Eight targeted offline tests, including actual selected-wrapper loading, reproduce both races and preserve rejection of truly future/stale status, lost scope and missing illumination. No error-bar expansion, timestamp substitution, app rebuild or extra hardware run. Original helper, trial wrapper and raw results retained. Future selected wrapper uses the corrected helper but still requires newly reviewed session pins.

**Important design clarification from Dave:** current feedback measures the real dot in fresh video, but Q17's pixel target is inferred from calibrated grid/current alignment; it does not independently fit the local printed-line crossing each correction image. Independently observing a visible crossing can resolve mapping error and inform model updates. Root corrected its earlier overly broad explanation. Conditional local target measurement is a proposal for review, not implemented; preserve occupied-board operation and never turn visibility into an empty-intersection quota. Approximate frame skipping remains deferred; exact numerical geometry reuse is the separate optimization proposal.

**Preserve final state:** seven accepted stones300,60,287,72,289,320,319; pendingWhite8Q17/301. Game`f6f386fe5f63b8ddd285b21a14eb35dec37988c2c1507727ce9aad9c1908b014`; paused clocksB3777.895846666768/W54.51870345789939,blackToPlay=true. Keep naturally elapsed75.766027s. Reference`a20809664c0864e195674abaee7e64114edff8fa69bf5263348445582c9c3c40`; original PNG/reference calibration/camera identity and current tracked calibration coordinates unchanged; natural savedAt/preferences persistence retained. All327immutable backup files verified. No restoration, capture deletion/upload/migration or desktop screenshots. Existing pretrial game/reference pins are historical: refresh them before another physical attempt, never restore old state to satisfy helpers.

Optical4s, geometry30s, renewal age6s/reserve24s and same-certificate surface consumer30s remain. Fixed geometry0.20cell, final dot-plus-full-uncertainty0.20cell, movement1/3cell, surface margin0.25cell, camera/native freshness600ms, all leases/thermal/watchdog/serial limits retained.

[Live result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/live-control-exchange-live-result.json>) · [Live audit](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/live-control-exchange-live-audit.md>) · [Preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/live-control-exchange-preservation.json>) · [Original failure trace](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/authority-failure-camera-trace.md>) · [Offline qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/live-control-exchange-qualification.json>) · [Observer correction](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/live-observer-sample-clock-receipt.json>) · [Direct intersection clarification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/direct-intersection-clarification-20261205.md>)

This closed checkpoint supersedes earlier installation and physical-next-step entries below. No live operation or implementation job remains active. Root alone owns hardware.

---

<!-- live-control-exchange-offline-20261205 -->
## December 5 — file-read stall identified; live-control exchange candidate under qualification

Installed remains app0.306/build307/native6555a2d/hostb9c0d27 until a later installation receipt. The latest closed trial1796460131974556000 reached the host's600ms cached-camera deadline while its metadata read stalled743.378ms. Standby started3.605ms after the deadline. Native continued publishing clear/aligned frames; latest published frame195 was only194.605ms old. Concurrent host request/native status reads stalled742.656/760.335ms. This establishes stale host-camera evidence as the parent trigger; exact kernel wait cause and original child winning deadline were not recorded. Optical4s/geometry30s were not the initiating failure.

Host75da84fc45f61b93afa0c766aa8837bc2221dd79 and native157311792a0c763b00c6016c6d0d0c33ce2c2ecc (candidate0.307/build308) add bounded local original-JSON delivery for requests/safety/status with file mirrors and initial fallback. Original clocks, epochs, identity, hand checks and all numerical limits remain enforced. Structured serial-authority retirement stays terminal, preserves scope/deadline evidence and permits a truthful causal OFF barrier; independent controller/transport/OFF/close failures still win. No auto-relight or approximate frame reuse. a744ede remains withdrawn.

Targeted host retirement, socket, native coordinator/broker/continuity and actual Swift/Python datagram checks pass. Exact qualification receipt, one necessary new native build, paired installation and bounded live retest are pending. Unchanged geometry/classifier builds are reused underTEST-01; first failed logs remain retained. This candidate does not yet prove physical latency improvement. App/camera/driver remain closed during offline work. Seven stones,pendingWhite8Q17/301,clocksB3702.129819666967/W54.51870345789939,current calibration/reference and327-file immutable backup preserved. Previous rawOFF and FAILED full-OFF gate remain distinct, unmodified historical facts.

[Forensic trace](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/authority-failure-camera-trace.md>) · [Root review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/live-control-exchange-root-review.md>) · [Release preparation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/live-control-exchange-release/README.md>)

---

<!-- timing-budget-live-closed-20261205 -->
## December 5 — timing expansion installed; bounded trial closed with serial-authority failure

**Installed:** app0.306/build307, unchanged signed native`6555a2df90f0b019a2fc26a4831b6e539313ae1d`, host`b9c0d27a5ee37c31f9cc1dd2c737c7bf0bcd52aa`.
Manifest`1202aecbfc3f87053bc3b5100cd73bcb4d3bc1a094bbff6b7b9f7b686d1bc44c`; frozen runtime profile`370b7ab076c0dcf6f6fe1265af302534a1bfc29de41dc3cd48f10c18130b180d`,
effective`bd3abddaa00a29269397309ec443a2c2905eb8aa95ac775c330eed5165e3bc63`. Host84693d5 and older04f29dd remain available for rollback; a744ede stays withdrawn.
Dave explicitly authorized processed optical age **4seconds**, geometry certificate **30seconds**, with renewal still requested at **age6seconds** (24second reserve).
The surface/retained-correspondence consumer of the same certificate also uses30seconds. Exactly these four runtime values changed.
Other configured limits, including0.20cell final aim plus full uncertainty,0.20fixed geometry allowance,1/3cell movement,
0.25cell surface margin,0.6s live camera/native adequate, motor/lease/controller/watchdog limits remain unchanged.
No approximate frame reuse or timestamp relabeling was implemented. All original source clocks remain intact.

Offline **131distinct default-profile tests passed** (129retained successes plus2targeted rechecks), plus4checks under the exact frozen profile.
Initial failed old2second fixture and profile-runner lookup are retained in raw logs; the final combined receipt identifies their corrections.
Root AST review confirms executable structure unchanged except the four values; diagnostic/ledger wording updated.
Unchanged146-test geometry qualification, exactDARK406–408 replay and signed native build reused underTEST-01. No broad rerun/native rebuild.

**Trial1796460131974556000 CLOSED; not a successful20second indication.** Both camera preflights passed1.802/1.653px.
FreshOFF→Retry→newOFF→Resume was followed. DARK geometry and occupancy prepared; actual pose2757/2178.
Controller acknowledgedSWEEP laserON, but no accepted optical dot observation, provisional indication, calibration-qualified hold or correction plan completed.
Observer stopped on `native_recovery_scope_changed`; worker was cancelled. Status reported `Obsolete serial supervisor authority` before native recovery changed scope.
Shutdown raw receipt returned **AimControlv44OFF**, but its full-OFF gate remained **FAILED** because `transport_error_latched` carried `Serial supervisor authority expired`.
Serial close, supervisor exit and unowned port verified; app and camera closed. Preserve failed gate and rawOFF as separate facts.
This run does not validate the expanded optical/geometry deadlines. Do not infer a firmware reset requirement or healthy restart from absent observer error fields;
follow the retained shutdown/authority audit before any later live operation. No blind retry or further limit enlargement.

**Preserve:** seven accepted stones300,60,287,72,289,320,319; pendingWhite8Q17/301.
Game`6aa8c3fa35064af2758e9c519dcd436161613919b3d6733b9034903000f75de5`; paused clocksB3702.129819666967/W54.51870345789939,blackToPlay=true.
Retain19.616173958s naturally elapsed practice time. Reference`2704d218c738d1e8908c85aecb8d8cf45cb28df63faae6d1f25be7b422b87417`;
original PNG/reference calibration/camera identity and tracked calibration coordinates unchanged; native savedAt and preference persistence retained.
All327immutable backup files verified. No restoration, capture migration/deletion/cloud work or desktop screenshot.
Current helper pins now precede the closed trial; refresh from this final state before another attempt, never restore old clocks or calibration.

**Parallel architecture review:** Dave requests research/report before deciding implementation. Root reviewed the report below.
Recommended order: exact numerical geometry reuse/optimization first, lighting-compensated fixed-base comparisons in shadow mode second,
then consider cross-frame reuse only with fresh coverage/uncertainty evidence. Adapt lighting separately from geometric drift;
retain current-frame hand/dot/occupancy checks and original timestamps. No speedup measured and no implementation authorized by that research request.

[Live result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/timing-budget-live-result.json>) · [Preservation and failed OFF gate](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/timing-budget-live-preservation.json>) ·
[Authority failure audit](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/timing-budget-live-failure-audit.md>) · [Offline gate](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/timing-budget-offline-gate.json>) ·
[Installation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/timing-budget-experiment/install-receipt.json>) · [Architecture report](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/frame-reuse-architecture-report.md>) · [Root review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/frame-reuse-root-review.md>)

This checkpoint supersedes earlier installation and physical-next-step entries below. Root alone owns hardware; no live operation remains active.

---

<!-- geometry-budget-live-closed-20261205 -->
## December 5 — doubled geometry allowance installed; trial closed on timing expiry

**Installed:** app0.306/build307, unchanged signed native`6555a2df90f0b019a2fc26a4831b6e539313ae1d`, host`84693d5cd31251ebcc5820b6046ade63802deaf1`.
Manifest`7503b9c1cc7fd50c70dbf73a4e68f7d587f619a0cfc4e0367f4bed60018d154f`. Host04f29dd is retained for rollback; a744ede remains withdrawn.
Dave explicitly authorized a substantial geometry allowance increase. The fixed-view ceiling is now **0.20cell** (previously0.10).
The final dot-plus-full-uncertainty tolerance remains0.20; surface-clearance, one-third-cell movement,2sprocessed-result,
10sgeometry-certificate, camera/hand, controller and firmware limits remain unchanged.
Multi-frame observations now carry the maximum uncertainty across all verified contributing frames, including renewal batches.
146affected host tests passed; the exactDARK406–408 replay passes with unchanged computed bounds. Native build and unchanged qualification reused; no broad rerun.

**Trial1796458557975537000 is CLOSED.** The20second observation stopped early after12.960842s on `Qualified optical geometry expired`.
Provisional indication8.383679s; calibration-qualified indication0s; no correction plans. FullOFF,serialclose,supervisor exit,unowned port and app/camera closure verified.
No controller error/reset requirement. This is not a successful20second continuous or longer qualified hold.

The expanded geometry allowance worked: all12logged source checks passed, including frame206at0.101021725cell and222at0.108429351cell.
No fixed-grid geometry refusal occurred. Six accepted dot observations had raw miss0.046569–0.057936cell,total error0.107147–0.149038cell,
and pose2757/2178. Surface clearance still withheld calibration.
The4.151015s indication gap followed an optical result aged2.199235s against the2s limit. Fresh DARK recovery succeeded.
The final5frame renewal finished at geometry age9.935986s,leaving64ms of its10s certificate. Its newest frame was only0.441626s old;
the distinct certificate expired before renewal completed. Per-frame geometry verification ranged0.0854–1.8799s.
Exact post-sample scheduling cost remains unassigned. Next work: retained-evidence timing/renewal analysis; no blind retry or unrelated limit enlargement.

**Preserve:** seven accepted stones300,60,287,72,289,320,319; pendingWhite8Q17/301.
Game`020e48b42f490f5fd5e89f75ce2bb353f360586d0c3b86c2ddb6a936b90b4ca7`; paused clocksB3682.513645708561/W54.51870345789939,blackToPlay=true.
Keep35.322726833s naturally elapsed practice time. Reference`daa00aadccd38eab198ae2062349060283bf89b2549cc5c500339814e5d9408b`;
original PNG/reference calibration/camera and current tracked calibration coordinates unchanged; native savedAt persistence retained.
All327immutable backup files verified. No capture migration,deletion,cloud work or screenshot.
Existing experiment helper pins are now historical: refresh from this final state before any later physical test; never restore older clocks/calibration.
Root alone owns hardware. No live operation remains active.

[Live result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/geometry-budget-live-result.json>) · [Preservation/shutdown](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/geometry-budget-live-preservation.json>) ·
[Installation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/geometry-budget-experiment/install-receipt.json>) · [Offline qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/geometry-budget-offline-gate.json>)

This closed checkpoint supersedes the preparation and earlier installed/next-test entries below. The original0.11339708 replay failure belongs toDARK407,not406;
the original attribution error and its correction remain preserved in the linked offline records.

---

<!-- geometry-budget-experiment-20261205 -->
## December 5 — larger geometry allowance authorized; offline candidate ready

Dave explicitly requests substantially expanding the restrictive geometry allowance and trying it, then readjusting from observed results. This supersedes the earlier instruction to retain the0.10cell fixed-view ceiling for this experiment only. Host candidate `0d30eb45cbc2b4e419ca14d87b093e6b58b3c1de` doubles that ceiling to **0.20cell**. Final dot error plus full geometry uncertainty still must satisfy the independent0.20cell indication tolerance. Surface-clearance, one-third-cell movement, timing, controller and firmware limits remain unchanged. a744ede remains withdrawn.

Installed remains app0.306/build307/native6555a2d/host04f29dd until a new installation receipt supersedes this entry. No native rebuild. Exact retained DARK406–408 constructor replay reproduced0.11339708396996237 under the installed code; the expanded ceiling accepts all3sources. **Attribution correction:** refusal is frame407,not406. The first trace omitted406's finite/finite check. Its complete constructor checks are406=0.0682218175,407=0.1133970840,408=0.0553992860. Original report retained with a correction receipt.

The controlling point is[0,0],original-outline branch8,current rigid piece3,fixed projective variant39. Nominal displacement peaks0.0332663cell; fixed-nominal complete bound0.0703248; paired enclosure0.1133971. AtQ17 the corresponding values are0.00800973/0.0484356/0.0643709. This is an uncertainty enclosure,not measured dot error or a certified physical displacement. Right+bottom sets initial parameter bounds; top/right/bottom then jointly constrain translation. The missing left side contributes no current-frame constraint.

Offline28affected geometry tests passed; exact3frame replay preserves median,H,and the full bound. Independent source review confirms full uncertainty reaches the unchanged final indication gate. No broad suite or native rebuild. A host-only20second Q17 experiment is being prepared with fresh final-state session pins; root alone owns hardware. Preserve7stones,pendingWhite8Q17/301,game3dc59a5324537943dc931202305cfbf2e3b63ab73deb3aea6c6f6e8af5f4075c,clocksB3647.1909188753925/W54.51870345789939,referencec01db0a01ec33e7a27e124eb46c1cf7d3f4da05eedba3ae798abdbc3707dbe9f,and327immutable backup files. Do not restore older clocks/calibration. App/driver closed and portunowned at last read-only check.

[Exact replay](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/dark406-408-geometry-replay.json>) · [Attribution correction](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/dark406-408-attribution-correction.json>) · [Constraints](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/dark406-constraints.json>) · [Expanded-ceiling replay](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/geometry-budget-replay.json>) · [Preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/dark406-offline-preservation.json>)

---

<!-- admission-live-closed-20261204 -->
<a id="december-4--current-check-complete-new-conversation-handoff"></a>

## Historical checkpoint — December 4 — check complete; new conversation handoff

**Installed:** signed app0.306/build307, native `6555a2df90f0b019a2fc26a4831b6e539313ae1d`, host `04f29dda6273ec86c2ca34dc493a2e54abe1a2d3`.
Manifest `c5f062c05019efd65a83d3c34a31327ef64ea87e3f1a02cf6c18dca7ed3e963a`. Native0.305 and host6cdb7d9 remain available for rollback. **Trial1796456282964453000 is closed:** fullOFF, serialclose, supervisor exit and unownedport verified; no controller fault or reset requirement. App/camera/driver closed. No process or implementation work remains active; Dave requested assessment and a new-conversation handoff.

**Assessment:** serial supervision and cold startup worked in this run (348writes, zero slow completion/overdue/controller faults). Standby reached holding in11.245s; the >12s conditional successor proof was not captured by the200ms observer, so keep that physical claim distinct from its offline coverage. Q17 provisional indication worked, but stable qualified hold remains unpassed. Original receipt:13.329s provisional indication/20.208s observation; zero calibration-qualified indication and zero correction plans. Actual dot-center miss0.0395–0.0693cell; error plus geometry uncertainty0.0964–0.1475cell, within0.20 tolerance. Calibration was withheld because full-footprint surface clearance remained unknown, not because the observation was off-center.

**Remaining interruption:** lit268/379 complete paired-family geometry bounds0.10042449/0.10143736 exceeded unchanged0.100000cell fixed-view limit and caused actual DARK recovery. First lost-indication interval3.751s includes optical requalification; serial bounds for commanded darkness are2.884–3.077s. Final lost-indication interval2.285s remained open at the planned stop. DARK406–408 failed0.11339708 during teardown,0.623s after the observation endpoint. A separate0.207638s apparent gap was an observer timestamp/read race; it was reproduced offline, and the original trial receipt is retained.

**Next task, offline:** read the gap audit, replay the exact retained DARK406–408 bundle against installed geometry code, reproduce0.11339708 and identify controlling board points/paired pose-family branches. Distinguish displacement from uncertainty before proposing a change. Earlier lit268/379 and DARK196/305 have metadata/hashes; require independently retained hash-matching images for any exact replay. No blind live retry or reopening serial/admission without new evidence. Treat the observer timestamp fix separately. Follow **TEST-01**: affected tests/replays first, reuse unchanged qualification/native build, broader suite only for justified architectural/release scope. No full sweep after each edit. Bounded inexpensive agent delegation remains authorized.

**Preserve:** seven accepted stones300,60,287,72,289,320,319; pendingWhite8Q17/301. Game `3dc59a5324537943dc931202305cfbf2e3b63ab73deb3aea6c6f6e8af5f4075c`; paused clocksB3647.1909188753925/W54.51870345789939, blackToPlay=true. Keep42.134252625s naturally elapsed practice time. Reference `c01db0a01ec33e7a27e124eb46c1cf7d3f4da05eedba3ae798abdbc3707dbe9f`; original PNG/reference/camera identity and saved tracked calibration coordinates unchanged, savedAt persistence retained. All327immutable backup files verified. a744ede remainswithdrawn; original limits unchanged. Sharedcapture root unchanged; no capture migration/deletion/cloud work or desktop screenshots.

Before any later physical test, create fresh reviewed session pins from this final preserved state. Existing installer/helper pins predate this trial: **never restore older clocks or calibration to make them pass**. Root alone owns hardware; agent-supervised laser-only tests remain authorized after relevant checks, Dave is needed for physical board assistance. Keep hardware off during offline work. Do not start the longer hold until its acquisition/continuity prerequisites pass.

[Assessment](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/admission-live-result-20261204.md>) · [Gap audit](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/admission-live-gap-audit-20261204.md>) · [Preservation/shutdown](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/admission-live-preservation-20261204.json>) · [Ready-to-paste prompt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/NextConversationPrompt.md>) · [Testing policy](</Users/Dave/SGFPlayerClean/PhysicalGo/Documentation/RegressionTestingPolicy.md>)

This closed-trial state supersedes the earlier installation/physical-pending entries below. Offline1299aggregate/509focused figures are combined retained-plus-targeted coverage, not newly rerun full suites; eight skips/41historical-fixture omissions remain explicit.

---

<!-- admission-installed-20261204 -->
## December 4 — verified admission successor installed; laser-only verification next

Installed **host04f29dda6273ec86c2ca34dc493a2e54abe1a2d3 / native6555a2df90f0b019a2fc26a4831b6e539313ae1d**, signed app0.306/build307.
Final manifest **c5f062c05019efd65a83d3c34a31327ef64ea87e3f1a02cf6c18dca7ed3e963a**. Installation receipt SHA256 **34c3ec53f3bb63235e33448f733926a78c1d31b44c633dfa004f6bc473044dfe**.
Previous native0.305 and host6cdb7d9 are retained for rollback. App/camera/driver closed at installation; hardware was not opened.

Typed GA→SB successor preserves the original12/16s admission limits and750ms causal freshness, with independently tested publication ordering and exactsigned native endpoint registration. Offline qualification passed:1299 aggregate/509focused **combined coverage**, retaining original results and targeted4fixture/50endpoint test reruns;8paired stages,7actualhostfixtures,312389native admission assertions,7native integration suites,14packaged rejections and retained12optical replay controls. Eight optional skips and41missing historical-fixture omissions remain explicit. Native build reused; see TEST-01 for efficient test selection. Do not describe combined coverage as a new full-suite run.

Seven accepted stones, pendingWhite8Q17/301, paused clocksB3605.0566662503406/W54.51870345789939, game795388c1…,
current tracked calibration, original reference, SGF/preferences and327immutable backup files preserved. Final closed reference32f067a8… retains a savedAt-only flush; no calibration or clocks were restored. a744ede remainswithdrawn. Capture root unchanged; installed-app contract check passes. No migration/deletion/cloud transfer.

Root may now run the authorized bounded20second laser-only Q17 test, using **freshOFF → Retry laser → freshOFF → Resume**.
No board attendance or controller reset is currently required. Confirm fullOFF/serialclose/child exit/unownedport aftertest, closeapp/camera,
then retain naturally elapsed clocks and current calibration persistence before refreshing pins. A successful cold admission or20secondtest doesnot by itself establish the longer stationary-hold milestone.

[Offline result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/admission-offline-result-20261204.md>) ·
[Installation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/admission-install/install-receipt.json>) ·
[Testing policy](</Users/Dave/SGFPlayerClean/PhysicalGo/Documentation/RegressionTestingPolicy.md>)

---

<!-- segmented-regression-policy-20261204 -->
## Regression efficiency — persistent instruction, December 4

Dave requests segmented testing rather than a complete regression run after every edit.
Follow [RegressionTestingPolicy.md](</Users/Dave/SGFPlayerClean/PhysicalGo/Documentation/RegressionTestingPolicy.md>) (**TEST-01**): focused reproduction and affected components during repair; affected integration tests after review; one broader run at a coherent release/architecture checkpoint. Reuse hash-verified results and native builds for unchanged inputs. Packaging, documentation, or a test-fixture-only correction does not require repeating unrelated suites. Preserve failed receipts and identify targeted reruns and reused coverage explicitly. Use inexpensive agents for distinct bounded checks; root remains sole hardware owner. Safety limits and physical acceptance requirements are unchanged.

---

<!-- serial-close-live-20261204 -->
## December 4 — serial supervision/close verified; cold-admission transition under repair

Installed host **6cdb7d9f49a82237ce4174172ed369d60f120bd1**, native0.305/build306(66609a5),
manifest2990cf1ee7118ed2d337e3c6cf94bd7f19bd10a4f996b87a9afbcea33efe3c5d.
1286aggregate tests(8skips,41missing-fixture omissions),496focused,8paired,14packaged rejections,12replay controls passed.

Trial1796453151720187000 verified the repaired process boundary and terminal close receipt on hardware.
FullOFF, released motors/power, serial close, child exit and unowned port all passed; no controller fault/reset requirement.
App/camera/driver closed. Q17 hold did not start: native arming_timeout during legitimate GA→SB generation transition.
GA took9.657s plus2.528s earlier camera/setup admission; fresh telemetry14°C, no serial stalls or authorityfaults.
The existing12s/conditional16s native monitor rejects any generation change, including this unqualified successor.
A typed, one-way successor proof with original deadlines/freshness and genuine dark-state completion is under offline design.
Keep unexplained-generation refusals and all12/16s, geometry, clearance and firmware limits. No blind hardware retry.

Seven accepted stones/pendingWhite8Q17 preserved. Game795388c1…; paused clocksB3605.0566662503406/W54.51870345789939
include12.999737833s naturally elapsed practice time. Original calibration/reference and327immutable backup files preserved;
current reference88f9c004… retained. a744ede remains withdrawn. Root sole hardwareowner; no physical assistance needed now.

[Physical result and causal evidence](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/serial-close-live-result-20261204.md>) ·
[Preservation and confirmed shutdown](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/serial-close-live-preservation-20261204.json>)

---

<!-- serial-callout-live-20261204 -->
## December 4 — callout update installed; terminal close receipt fix in progress

Host **3a675445b33e98a62fc9c289767293944c3cc4f1** is installed with unchanged native0.305/build306.
Manifest52e579127fb09c2a1e8948d5d005c76a3c3604ad95849d36a6a5f9a2742aa59e.
The reset controller is the same exact USB identity at `/dev/cu.usbmodem101`; the historical calibration port remains1101.
1282 aggregate tests(8optional skips),492focused,8paired stages,14packaged rejections and12exact replay controls passed.

Trial1796452428012849000 opened the controller and passed both camera preflights, but no point or illumination occurred.
Root omitted the native **Retry laser → wait for new OFF acknowledgement → Resume** sequence. Native remained paused/OFF.
Final OFF/STATUS barrier was accepted without controller error. The terminal child close receipt was truncated by an8192byte
macOS socket send; launcher full-OFF/serial-close acceptance failed. Serial child exited and port is unowned; app/camera closed.
Offline reproduction is established and bounded terminal receipt repair is in progress. Do not claim a passing indication or
complete shutdown receipt. No controller reset is indicated by current evidence. Keep hardware closed until the repair qualifies.

Seven accepted stones, pendingWhite8Q17, game245662f5… and clocks B3592.0569284171797/W54.51870345789939 unchanged.
327immutable backup files and original reference/calibration preserved. Native tracked-grid persistence is retained(plist8b904aa5…);
never restore older calibration or clocks. a744ede stays withdrawn. Root owns hardware; no board assistance is presently needed.

[Trial and next action](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/serial-callout-live-result-20261204.md>) ·
[Preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/serial-callout-live-preservation-20261204.json>)

---

<!-- serial-process-installed-20261204 -->
## December4 — isolated supervisor installed; bounded laser-only verification next

Host **a9762ac680e094481b2a2f6afac7fdbba679a0a0** is installed and selected with unchanged signed
native0.305/build306. Final host manifest **4c57f2fa96c5c76f9592d0f21a58e8d920d0673314756b23238666da64d85053**. Previous58b3155
is retained for rollback; a744ede remains withdrawn. Package validation passed:
486focused tests without skips,8paired stages,14rejection controls,12exact archived
Q17controls, source inventory/signature/runtime/final-path binding checks and independent review.
The prior1245-test gate remains valid(8optional skips;41historical missing-fixture omissions).

Installation opened no hardware or camera. Seven accepted stones/pendingWhite8Q17,
game245662f5…, pausedB3592.0569284171797/W54.51870345789939, current calibration/reference,
SGF/preferences and327immutable backup entries were preserved. Dave reports the
controller reset and is ready. Healthy startup is not yet observed. Root may now
run the authorized20second laser-only indication test; no stone placement or board
assistance is needed. The new child process must be absent and the serial port
unowned after independently verified fullOFF/STATUS/close. Preserve naturally
elapsed practice time; never restore older clocks/calibration to satisfy session pins.

[Installation receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/serial-process-install/install-receipt.json>) ·
[Release gate](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/serial-process-release/release-receipt.json>) ·
[Offline source result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/serial-process-result-20261204.md>)

---

<!-- serial-process-offline-20261204 -->
## December4 — isolated serial supervisor verified offline; installed host unchanged

Source **a9762ac680e094481b2a2f6afac7fdbba679a0a0** on `codex/serial-lock-timing-20261204` is implemented,
committed/pushed and offline-tested. Reviewed v44 feedback-first gameplay now has
a separate serial owner with original absolute command/lease/evidence expiry,
independent heartbeat/OFF supervision, retired-generation fences, bounded IPC,
atomic fault retention, partial-write inhibition and timestamp-fenced replies.
Parent800ms suspension and435ms validation stall were tested using real processes
and simulated serial endpoints. The1,245-test required gate had zero failures/errors and8optional skips;
41 absent historical-recording tests are explicitly omitted. Eight paired
native/host stages passed. No limits increased; no physical test occurred.

**NOT installed.** Host58b3155/native0.305build306 remain selected; a744ede remains
withdrawn. Hardware remains fullOFF from the prior verified shutdown, with its
heartbeat fault latched. App/camera/driver closed and physical serial unowned.
Dave must reset the controller before the next healthy-startup/laser-only test.
Prepare the reviewed release and new session pins from the current preserved
state; never restore older clocks or calibration. Source/package/live states are
distinct. FullOFF on expired child authority can precede warm recovery; this is
intentional fail-closed behavior, not proof of live availability.

Seven accepted stones and pendingWhite8Q17/301 preserved. Game245662f5…;
pausedB3592.0569284171797/W54.51870345789939; current calibration/reference,
commissioned model and all327 immutable backup entries byte-verified unchanged.
No capture migration, desktop screenshot, hardware or camera access.

[Implementation, tests and next gate](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/serial-process-result-20261204.md>) ·
[Paired acceptance](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/serial-process-release/paired-acceptance.json>) ·
[Preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/serial-process-preservation-20261204.json>)

This offline source checkpoint supersedes the prior “next offline work” item;
the preceding closed physical trial still defines installed/hardware state.

---

<!-- provisional-live-closed-1796448428585619000 -->
## December4 — distinction installed; laser trial stopped by heartbeat; fullOFF verified

Host58b31554df26e90d982631856aeb818876dbfaed remains installed with native0.305/build306. Provisional center feedback and reliable fractional off-center calibration distinction are implemented.693aggregate tests(8optional skips),391focused tests(no skips),8paired stages,14packaged rejection controls,12exact replay controls and independent review passed. Limits unchanged; a744ede stayswithdrawn.

Authorized20second laser-only trial1796448428585619000 FAILED before its first completed optical measurement. Camera preflights passed1.656/1.652px, DARK geometry/occupancy and motor admission passed, SWEEP enabled light, POSE2757/2178. Controller latched `heartbeat_timeout gpio_high_ms=726`; no provisional indication, correction, qualifiedhold or online calibration occurred. FullOFF and serial close verified; controller error remains latched. App/camera/driver/observer CLOSED and portunowned. Do not confuse fullOFF with reset/readiness; follow documented physical reset/healthy-startup procedure before another live test.

Evidence identifies440.978ms heartbeat wait for the shared serial-write lock; guarded telemetry validation overlaps280.9ms of that wait, with160ms unassigned. Validation435.073ms wall/0.310ms threadCPU refused before writing; completed heartbeat gap659.173ms. New provisional logic was not yet reached. Exact off-CPU/scheduling cause remains unassigned. Next OFFLINE work is the serial validation/heartbeat blocking path, preserving watchdog/freshness limits. No blindretry.

Seven accepted stones/pendingWhite8Q17/301 intact; game245662f5297da482ece5c029c6a7f47de8d53fe9bcd5e0af23faca830f567c7f. Paused clocksB3592.0569284171797/W54.51870345789939; native18.6863408seconds practice elapsed retained. Current tracked calibration coordinates, original reference/referenceCalibration, commissioned model, wooden-board calibration, SGF and all327backup entries unchanged. Native resaved plist savedAt, new hashd2a2e68b3ea3f0aa6dc396bcea19bdef47d0ffe7868c210574a9313839f28e55. Do not restore old clocks/calibration. Existing startup helper's pretrial game pin needs a new reviewed session binding before futuretesting.

[Implementation/test/preservation report](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/provisional-observation-result-20261204.md>) · [Heartbeat audit](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/provisional-live-heartbeat-audit-20261204.md>) · [Closed session](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/provisional-observation-install/attended/1796448428585619000/session-final.json>)

This closed-session state supersedes earlier trial-next/ready entries below.

---

<!-- provisional-installed-20261204 -->
## December4 — provisional correction distinction installed; physical trial next

Installed/selected host58b31554df26e90d982631856aeb818876dbfaed with unchanged native0.305/build306(66609a5). Final manifest24397b8be26bae0f3c5e7510e6a19dfa1dba5c27001e372e5eb575de0ae749af. Predecessor58d5bf8 retained; a744ede remains withdrawn. HardwareOFF, app/camera/driver closed at installation.

New user-authorized premise for GEO-03/LAS-01/LAS-02: provisional actual center observations may guide bounded fine correction while reliable measured fractional grid positions remain calibration evidence even when off-center. Unknown remains unknown; no target labels substitute for observations. Typed exact paired DARK/lit center proof requires separation from every stone/unknown contour. Frozen reviewed fine response only, DARK before motion, original geometry and optical age rechecked at actual writes, one-use observation, fresh board-wide post-settlement observation. Provisional indication stays approaching, consumes finite active work, and does not publish adequate, retain a board mapping or train. Requalification persists across DARK; only an exact exposed observation accepted after all completion guards clears it. All original numerical/freshness/controller limits retained.

693 aggregate tests passed(8optional skips),391 focused tests passed(no skips),8paired stages,12exact replay controls,14packaged rejection controls, independent review, signed pairing and final installation verification. Exact old DARK180/lit195 now has provisional center clearance0.25687856; original full surface staysunknown, planned target clearance stillrefuses, calibrationdeclines. This archival result authorizes no fresh light.

Installation preserved seven accepted stones and pendingWhite8Q17/301; game2ad819229b43cd126748a1cbdd16b3a3c218aae8eec58c357963df039b1047d3 and pausedB3573.370587625541/W54.51870345789939 unchanged. Current tracked calibration/cache, original reference and commissioned model, SGF and all327immutable backup entries preserved. Root may run authorized20second laser-only indication trial without Dave's board presence; retain elapsed native practice time and original calibration. Report provisional illumination separately from a fullyqualified hold. No placement or motion-compensation test.

[Installed receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/provisional-observation-install/install-receipt.json>) · [Independent review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/provisional-observation-release/independent-review.md>) · [Replay](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/provisional-live-pair-replay-20261204.json>)

---

<!-- acquisition-live-closed-1796446368114023000 -->
## December4 — installed acquisition fix passed; Q17 surface clearance stopped laser trial

Installed host58d5bf8/native0.305(build306) remains selected. Session1796446368114023000 is CLOSED: full controllerOFF and serial close verified, no controller error, app/camera/driver/observer closed and serial port unowned. No reset or board assistance is required by this result.922b22b remains rollback; a744ede remains withdrawn.

Offline acquisition and Q17 gates passed their qualified acceptance/refusal cases before installation. The real laser-only trial passed both fresh camera preflights and observed the actual dot. Exact installed-package replay gives live DARK180/lit195 fixed bounds0.05203819/0.05336909cell under unchanged0.10. Dot center was about0.03473cell(2.037camera pixels) fromQ17. This is a nominal position, not qualified hold authority.

The60second hold FAILED before confirmed arrival: host error `Reviewed local response requires final-fine separated margin proof`, followed by native camera_unverified OFF and observer scope-change stop. Exact paired surface replay reproduces7stones/2unknowns; unknown margin0.22988582 is below0.25. Actual final-fine positive separation also fails at neighboring native-stone-6-16-16:0.03945625distance−0.04uncertainty=−0.00054375cell. Separate planned-Q17 aim-region replay refuses neighbor clearance. The small miss distance passed fine-entry; clearance is the blocker. No correction or online model activation occurred. Do not blind-retry or count this as a hold pass.

Preserved7accepted stones and pendingWhite8Q17/raw301. Current game SHA2562ad819229b43cd126748a1cbdd16b3a3c218aae8eec58c357963df039b1047d3; paused Black3573.370587625541/White54.51870345789939. Native Resume charged20.0331864seconds of elapsed practice time; retained without rollback. All327immutable backup entries and original reference PNG/referenceCalibration/camera identity/commissioned calibration remain unchanged. Native saved its normal current tracked-grid and savedAt update; EmptyBoardReference.plist is nowcbcf608bc8800fc6126dcee9a258c3787fa270e2f529ef0bf44d87aeeed6ed64, not byte-identical to pretrial. No calibration/reference restoration, capture migration or cloud transfer.

Next OFFLINE: inspect the exact DARK180/lit195 surface projection, actual footprint and correlated uncertainty to determine whether this clearance refusal is necessary or overconservative. Preserve limits and unknown labels. User accepts a larger initial aiming miss followed by observed correction; aim distance should not be confused with this separate surface-proof refusal. Board/camera/laser movement compensation remains deferredGEO-07. Existing startup helper pins pretrial game/calibration; prepare a reviewed new-state session binding before any future live test, never restore old clocks to satisfy it.

[Trial and preservation report](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/acquisition-live-result-20261204.md>) · [Exact failure replay](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/acquisition-live-failure-audit.md>) · [Closed session](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/acquisition-clearance-install/attended/1796446368114023000/session-final.json>)

Earlier installation/live entries below are historical; this closed-session state supersedes them.

---

<!-- acquisition-coupled-installed-20261204 -->
## December4 — coupled acquisition and observed learning installed; laser trial next

Host **58d5bf84a26f55ca55f9ccdb2a254b010ffa597b** is installed and selected with
unchanged signed native0.305/build306 (66609a5). Installed manifest
7deb706fd08a164b58104cc674953ee12d2eacb8b79cdfe0061be049cd2c3a2a.
922b22b is retained for rollback; a744ede stays withdrawn.

Coupled ray/refit constraints preserve all supported alternatives, original
outline branches and unresolved pieces. Complete fixed-nominal and matched
paired-family bounds cover all361 intersections. Retained142/191/627 pass the
unchanged .10cell gate at .087936/.094159/.094224. Exact native Q17 clearance
passes191/627 at .265623/.267227 against unchanged .25.142 correctly refuses:
a verified admissible pose has at most .246594cell clearance. No threshold,
residual allowance, freshness, occupancy or firmware limit changed. New fresh
frames still require independent qualification; these archives authorize no light.
The session-owned observed motor/grid learning from e739886 is included.

Validation:670 aggregate tests,0 failures/errors,8 optional historical-policy
skips;316 release tests without skips;8 paired native/host stages;14 packaged
rejection controls; exact source/inventory/binding/signature/capture-root checks;
independent mathematical review. Full offline fixed checks took1.14–1.19s.
Installation used the transactional host-only path, preserving the current app,
seven stones, pending White8Q17/301, game648d6525, paused clocks
B3553.3374012089334/W54.51870345789939, current calibration/cache and all327
immutable backup entries. App/camera/driver closed; hardware remains OFF.

Next: user-authorized agent-supervised laser-only trial, initially60seconds after
confirmed Q17 arrival, then a longer hold if successful. No board assistance or
stone placement is needed. Physical availability and online learning activation
remain unvalidated. Board/camera/laser motion compensation stays deferred (GEO-07).

[Installation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/acquisition-clearance-install/install-receipt.json>) ·
[Release gate](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/acquisition-clearance-release/release-receipt.json>) ·
[Acquisition replay](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/acquisition-clearance-replay-20261204.json>) ·
[Q17 checks](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/q17-clearance-coupled-replay.md>)

---

<!-- observed-grid-learning-20261204 -->
## December 4 — ongoing observed motor/grid learning implemented offline

Dave explicitly authorized ongoing refinement from independently observed laser,
grid and encoder correspondences. This is the new premise for reopening LAS-01's
previous review-only restriction. A session-owned, bounded in-memory model now
collects qualified measured correspondences across corrections and targets.
A local response candidate needs a successful controlled move and then a later,
independent measured displacement proving improvement across the uncertainty
allowance before it can guide motion. The requested intersection never becomes
an observed training label. Current typed board/surface evidence supplies the grid
coordinates; single-frame and perimeter measurements use a separate live route,
without relaxing the existing serialized-training-data embargo.

Validated local responses require a fresh compatible exposed-board measurement
before reuse. Normal DARK and target transitions preserve validated knowledge;
new operations/generations break unfinished pairs. Physical scope changes or
lost geometry invalidate knowledge. Failed optical recovery breaks continuity.
Retained patches stay tied to their original verification rather than accumulating
reanchor drift. All learning is process-local; the commissioned calibration is
read-only. Storage is bounded to256 correspondences,16 patches and32 events.
The selected response drives planning and movement consistently. Both original
and learned path/landing envelopes are checked, including the supported portion
of the firmware's visible-motion corridor. Unsupported proposals can fall back
to the original response under the full original checks. Full observation
authority and original frame freshness are required before learned movement.

**Source e739886 implemented and pushed to local origin;658 tests run with
0 failures/errors and8 optional artifact skips; not packaged, installed or
physically validated.** The exact source checkpoint and gate result are in
[implementation evidence](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/observed-grid-learning-20261204.md>).
Installed host remains922b22b with native0.305/build306; a744ede stays withdrawn.
The .10cell fixed-view and .20cell final-aim limits remain unchanged. This work
does not resolve the retained partial-side fixed-view refusals or the separate
Q17 clearance refusal, and grants no new live-availability claim. Next integration
work remains the coupled-ray enclosure and evidence-based acquisition/subtraction
separation, followed by release qualification and a bounded laser-only trial.

Preservation recheck passed: seven accepted stones, pending White8Q17/301,
paused B3553.3374012089334/W54.51870345789939, current calibration/cache, selected
release and all327 immutable backup entries unchanged. App/driver remain closed,
controller port unowned; no camera, laser or motor operation occurred.

**Separate later task (GEO-07):** compensate for board translation/rotation,
camera movement and/or laser movement, including combined motion. Factor the
board-to-camera and motor-to-camera mappings; preserve unaffected information,
infer only identifiable changes, propagate uncertainty, and revalidate affected
relationships without discarding the game or requiring unnecessary full
recalibration. Motion compensation is not implemented by this learning patch.

---

<!-- acquisition-tolerance-clarification-20261204 -->
## December 4 — acquisition tolerance preference clarified; offline policy review next

Dave considers roughly0.15cell initial aiming error acceptable when a fresh dot
can be observed and corrected, and wants useful observations to improve the model.
The .10 fixed-view limit originated in54da775 as a geometry allocation within
.20cell total aiming tolerance, not a demonstrated physical boundary. It currently
gates dark-baseline reuse before dot detection. Reassess acquisition, subtraction
validity and final aim separately alongside the coupled-ray bound work. A larger
initial miss need not defeat acquisition; final proof must account for remaining
mapping uncertainty and current surface/clearance evidence. Dot/encoder evidence
can inform aiming response; grid refinement also needs independent board evidence
or an independently qualified laser-position constraint, avoiding circular updates.
The existing guarded fine-correction loop remains; optional refinement after an
already usable indication is still the separate LAS-03 proposal.

**Design preference recorded, no policy or threshold deployed.** Host922b22b/native
0.305 unchanged, a744 withdrawn; hardware OFF, seven stones/White8Q17/clocks,
calibration and backup preserved. No new physical test. [Updated plan](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/ArchitectureImplementationPlan.md>).

---

<!-- partial-side-investigation-20261204 -->
## December 4 — partial-side uncertainty isolated offline; installed host unchanged

Host **922b22b** remains selected with signed native **0.305/build306 (66609a5)**.
No production source, installation or hardware change occurred; withdrawn
**a744ede remains unselected**. Live availability remains unaccepted.

The exact retained frames142/191/627 reproduce paired fixed bounds
**.14505/.15774/.15061 cells**. Their separate motion-plus-uncertainty bounds are
**.10710/.12117/.12256**, also above the unchanged **.10** limit. All three
measure top/right/bottom over more than92% of the available chord. Right/bottom
sets every translation-box endpoint across all33 original-outline branches;
the noisiest top edge is not the limiting pair for those endpoints.

Independent outward verification certifies hypothetical stress-model witnesses
of **.109474775** (191) and **.106669851** (627) within the independent slope/offset
bands, using the matching original branch and finite DARK refit. Therefore merely
tightening final projection of that same model cannot pass these two cases.
The191 witness fails the joint two-ray check for top: no single refit covers
both endpoints. Correlated-ray searches found verified witnesses at
.069005/.079806/.080813, but these are **lower witnesses, not passing upper
bounds**. No actual physical displacement is inferred. All six witness checks
pass. Q17 clearance in142 remains a separate previously recorded refusal.

Next offline implementation: retain coupled ray-endpoint constraints and every
nominal/refit plus legacy parallel-shift alternative; constrain the same pose
with every credible side; preserve original-anchor branches and conservative
unresolved intervals. Prove complete fixed-nominal and paired upper bounds,
surface propagation and runtime costs before integration or another hold.
No measurement allowance, safety/freshness/clearance limit or firmware guard
was reduced. The architecture plan's failed-gate stopping rule still applies.

Preservation check passed: seven accepted stones, empty/pending White8Q17/301,
game648d6525, paused clocks B3553.3374012089334/W54.51870345789939, current
calibration/cache and all327 immutable backup entries unchanged. App/driver
closed; controller port unowned; prior full OFF never changed. No camera,
screenshot, capture write/migration, clock restore or calibration restore.
Dave's laser-only supervision authorization remains; no board assistance needed
for this offline work. Root remains hardware owner.

[Investigation and reproducible evidence](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/partial-side-investigation-20261204.md>)

---

<!-- milestone2-corrected-installed-20261204 -->
## December 4 — corrected adjacent-side integration installed; hardware remains off

Host **922b22bb7728c3a1b0bd90e3a199ff8968aeee8f** is installed and selected with unchanged signed native
**0.305/build306**, `66609a5d0ef1cf9b75734a0edcf83e7350843f56`.
Installed host manifest SHA256: `5b1fd2faf4a516a8f1da61fd6db6ba71ef90bc992edbdf4a8b08f996f96476b0`.
Source, final-path binding, default offline launcher, app signature and exact
inventories passed. Previous host4789e7d remains available; withdrawn candidate
a744ede remains preserved and unselected. Its mixed finite/rigid underbound is
fixed in this release, with regression tests in both transition directions.

The production adjacent-side path now retains original-outline branch identity
through current, retained and surface projections; verifies the branch correction
from original evidence; and carries edge-angle as well as parallel-position
uncertainty from actual retained detector rays. Incomplete production ray evidence,
wrong branch corrections and invalid ray normals refuse. All credible observed
sides still constrain the same fit. No threshold, freshness, clearance or firmware
limit was relaxed, and no empty-intersection quota was added.

Validation:320 combined tests passed, with two unavailable historical-recording
cases skipped; all248 release host tests, eight fresh paired stages,14 packaged
rejection controls and independent review passed. All58 surface tests passed.
Exact retained frames142/191/627 now qualify initial geometry, but fixed-view
bounds are .14505/.15774/.15061 cells against the unchanged .10 limit. Q17's
separate neighbor-clearance check also refuses in frame142. These conservative
bounds do not prove actual physical error is that large. **Live availability is
not accepted.** The corrected host was installed offline; no new camera or laser
run is claimed. The two earlier candidate attempts stopped before controller access.

App/camera/driver are closed. The preceding verified full OFF was never changed
by these attempts or this installation. Seven accepted stones, empty Q17 and
pending White8, plus paused clocks B3553.3374012089334/W54.51870345789939, remain
unchanged (game SHA648d6525e7dc4d63c444779dcba59ed05d206b8a638c3beac8b887cb82f5187a).
All327 pre-architecture backup entries reverified unchanged. The installer preserves
the current calibration/cache bytes, including EmptyBoardReference hash4bbd9390;
no old cache, clock, calibration or game was restored. No capture migration,
firmware update or native diagnostic0bd68c3 installation occurred.

Next limitation is precision of the partial-side fixed-view enclosure, not a
four-edge quota. Improve or tighten that evidence offline before another hold;
do not increase the .10 budget to make these recordings pass. Dave's prior
laser-only supervision authorization remains; no stone placement or board
attendance is requested. No current READY session exists.

[Installation receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/milestone2-corrected-install/install-receipt.json>) ·
[Release gate](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/milestone2-corrected-release/release-receipt.json>) ·
[Independent review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/milestone2-corrected-release/independent-review.md>) ·
[Corrected replay](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/milestone2-corrected-surface-replay.md>)

---

<!-- milestone2-withdrawn-20261204 -->
## December 4 — adjacent-side candidate deselected for coordinate correction

Root deselected host a744ede after reproducing an offline underbound in mixed
rigid/four-side surface projection. No controller access or laser illumination
occurred in either physical attempt. Previous host4789e7d and its exact launcher
are selected again; native0.305/build306 is unchanged. App/camera/driver remain
closed, and seven accepted stones, pending White8Q17 and paused clocks are unchanged.
Candidate a744ede remains intact for evidence. The installation receipt is historical;
its later withdrawal receipt is authoritative for selection.

The correction now preserves each original-outline branch through finite and rigid
current/retained/surface transforms. Detector ray endpoint residuals also carry
angle uncertainty using the existing empirical allowance. These source changes are
under offline test and review; no new release or physical acceptance is claimed.
Do not launch the deselected candidate. No board attention is requested.

[Withdrawal receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/milestone2-install/withdrawal-receipt.json>)

---

<!-- milestone2-preflight-20261204 -->
## December 4 — installed adjacent-side path exercised; camera preflight still refuses

The installed host a744ede is active with unchanged native0.305/build306. Two
agent-supervised attempts each passed their first camera check (1.641/1.682 px),
then refused the second frame **before controller access**. The adjacent-side
path was exercised: top/right/bottom measured, left insufficient. The two
adjacent pairs implied disjoint rigid-pose angle ranges. Every one of the33
stored anchor outlines also refused both frames. This is a conflict under the
current measurement/model bounds; it does not prove physical board movement.

No light or motor command was issued. Both drivers exited before opening serial;
app/camera are now closed and the controller port is unused. The preceding full
OFF was never changed; no new controller shutdown receipt applies to these
attempts. Seven accepted stones, pending White8Q17 and the paused clocks remain
byte-for-byte unchanged (game SHA648d6525e7dc4d63c444779dcba59ed05d206b8a638c3beac8b887cb82f5187a).

The integration and installation are complete. Live availability is not accepted.
Root retained both exact failed frames and is investigating the line-angle
uncertainty offline, without weakening clearance or movement limits. No board
attendance or stone placement is requested at this checkpoint.

[Physical attempt receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/milestone2-live-preflight.json>) ·
[Exact-frame diagnosis](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/milestone2-preflight-failure-diagnosis.md>)

---

<!-- milestone2-installed-20261204 -->
## December 4 — adjacent-side host integrated and installed; fresh physical test next

Host **a744ede79fc6eb0d05554fde5c2bd2c5bf7ea3f2** is now installed with unchanged signed native
**0.305/build306**, `66609a5d0ef1cf9b75734a0edcf83e7350843f56`.
Final host manifest SHA256: `7792850b4511a92ea17206b5d54e4179f90ae7b7babbbbdaf4990d4ea9b9c9c1`.
The exact source, final-path binding, offline launcher and native signature passed.
The prior host and 0.304 rollback app remain intact. Installation opened no camera
or controller; app/driver are closed and full OFF remains the last physical state.
Seven accepted stones, pending White8Q17, current game648d and paused clocks
B3553.3374012089334/W54.51870345789939 are unchanged. All327 pre-architecture
backup files verified unchanged; no calibration restore or capture migration.

The production tracker now fits sufficiently informative adjacent material sides
under the accepted fixed-camera/fixed-plane rigid-board premise. All credible
measured sides constrain it. Original-anchor and continuous current/retained pose
uncertainty propagate through all361 intersections, fixed DARK checks, paired
surface footprints and stone clearance. Exactly two sides retain the original
appearance reference without a self-fitted chroma offset; lighting drift can still
remain inconclusive. Existing motion, freshness, clearance and firmware limits stay.

Offline evidence:313 combined tests passed (two missing historical-recording cases
skipped), all241 release host tests, eight fresh paired stages,14 packaged rejection
controls and independent source review passed. Archived frame142 passes geometry
at .09580 cells against .10; Q17's separate center clearance remains .22020 against
.25 and correctly refuses. This is not a fresh optical or live availability result.
The old 190-second hold failed availability; the new host still needs a fresh
agent-supervised Q17 test. Dave authorized laser-only supervision without board
attendance; no stone placement is requested. Native diagnostic0bd68c3 is not installed.

[Installation receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/milestone2-install/install-receipt.json>) ·
[Release gate](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/milestone2-release/README.md>) ·
[Replay and limits](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/milestone2-surface-replay.md>)

---

<!-- milestone1-physical-20261204 -->
## December 4 — scheduling release tested; stationary availability failed

Installed native **0.305/build 306** (`66609a5`) and host `4789e7d` acquired the
unchanged pending White 8 Q17 target under Dave's authorization for agent-supervised
laser testing. Root ended the hold after **190.055 seconds** because of repeated
interruptions. This does **not** pass the 15–20 minute availability gate.

Both cold-start attempts stopped at camera preflight before controller access.
One retry with the same warm camera passed the unchanged checks at 1.676/1.756 px.
Fresh Q17 optical acquisition succeeded. During the hold, 14 DARK commands were
associated with perimeter-visibility recovery; 13 returned to light. Ten periodic
geometry renewals succeeded while lit. One separate camera-evidence gap caused
full OFF and automatic Q17 requalification in 12.626 seconds. At the last sample
before that gap, safety frame age was 598 ms; the later fresh frame does not prove
that control had fresh evidence when it stopped. The exact initiating scheduling
stage remains unassigned because the rolling trace was not archived at that event.

No request lease expiry was observed; 875 fresh matched point polls retained at
least 428 ms of the unchanged 600 ms lease. Adjacent-poll target confirmation
covered 44.60% of the hold; matching hardware-positive samples covered 49.65%.
Those are distinct sampled estimates, with unmatched polls left uncertain. The
command records independently establish the long dark interruptions.

**Current physical state: app/camera/driver closed; fresh full OFF and serial close
verified; no controller error.** Seven accepted cells and move history are
unchanged, Q17/301 remains empty and White 8 pending. The resumed practice clock
advanced naturally and is paused at B3553.3374012089334 / W54.51870345789939; no
clock or calibration was restored. Current game SHA256 is
`648d6525e7dc4d63c444779dcba59ed05d206b8a638c3beac8b887cb82f5187a`.
The saved thermal-telemetry recheck occurred during shutdown, 474 ms after raw
full OFF, when the app's cached prior status aged out; it is not evidence of
motor overheating or a fault during the measured hold. Keep that recheck state.

The observer now archives a fresh scoped native camera/lease OFF reason even
when polling misses the brief host fault status; ten offline tests pass. This
fix cannot recover the already rotated trace. Next work is offline partial-edge
measurement/uncertainty integration and, if needed, a bounded diagnostic run with
first-event retention. Existing per-side gates, lease limits and controller guards
remain unchanged. No stone placement or board attendance is needed for this work.
The prior startup script pins the pre-test game bytes and must reject the current
advanced clock state until a new run is explicitly pinned; never restore old clocks
to satisfy that check. The pre-architecture backup remains immutable.

[Timing and cause report](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/milestone1-live-timing-1796436627979152000.md>) ·
[Closed physical session](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/milestone1-install/attended/1796436627979152000/session-final.json>) ·
[Final observer result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/milestone1-install/attended/1796436627979152000/automatic-stop.json>)

---

<!-- milestone1-installed-20261204 -->
## December 4 — milestone 1 installed; agent-supervised laser test authorized

Physical Go **0.305/build 306**, native `66609a5`, and host `4789e7d` are installed
and selected. Installed host manifest SHA256 is
`02ac6f3fab8a6008646d80d57c2cfdd567b63c8c343b747860c01da8d314bbfb`.
Installation, final-path binding, exact app/host inventories, strict Developer ID
signature and default offline launcher checks pass. The signed capture directory
matches the shared registry. App, camera and driver remain closed at this checkpoint.

The previous 0.304 app is preserved at
`/Users/Dave/Applications/.PhysicalGo-0304-milestone1-rollback.app`, and the old
host package remains intact. Launcher and selector originals are recorded in the
installation snapshots. Seven accepted stones, pending White 8 Q17/301, paused
clocks and calibration are unchanged. All 327 pre-architecture backup entries
and all 1,402 paired-package entries reverified unchanged. No game/calibration
restoration, firmware upload or capture migration occurred.

Dave has now explicitly authorized agent-supervised laser-only tests without his
presence at the board; board assistance is needed for stone placement or physical
adjustment. This supersedes the earlier mandatory-human-attendance assumption.
Root alone owns hardware. Next: camera qualification, fresh Q17 acquisition and
up to 20 minutes of supervised stationary hold with White 8 unplaced, preserving
all existing host/native/firmware guards and recording gaps, leases and shutdown.
No physical result is claimed yet.

[Installation receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/milestone1-install/install-receipt.json>) ·
[Transaction journal](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/milestone1-install/install-journal.json>)

---

<!-- milestone1-paired-release-20261204 -->
## December 4 — milestone 1 paired offline release gate complete

Signed native **0.305/build 306**, `66609a5d0ef1cf9b75734a0edcf83e7350843f56`,
is now paired with host **`4789e7dfc6e6277cd59008c9c7d9bbf937a2faa3`**.
The host admits only the exact old 0.304 Q17 endpoint tuple to the exact signed
0.305 tuple; mixed equal-binary metadata is rejected. The original 17fe9e9 source
manifest, worker and full-OFF proof remain pinned. No safety limit, firmware,
calibration or geometry policy was relaxed.

117 focused host tests pass without skips, including eight new transition tests.
Fresh mandatory paired acceptance passes all eight stages. The actual packaged
binding loads; archived frames 2727 and 2724 qualify; all 14 altered-package
controls reject. The launcher passes in default offline mode without camera
preflight or run flags. Deep/strict Developer ID signature, exact inventories,
source commitments and signing requirement against the installed app all pass.
The bounded independent review found no blocking source/test/package issue.

**Not installed or physically validated. Hardware remains OFF.** Installed
0.304/build 305 and selected host 6fc7389 are unchanged. All 182 protected state/
installed files, all 300 earlier native-package entries and all 327 pre-architecture
backup entries reverified unchanged. Seven accepted stones, White 8 Q17/301
pending/unplaced, calibration and paused clocks B3347.205275500659 /
W54.51870345789939 remain intact. Current game SHA256 remains
`7a0d935b8843fba9328ea9acbc196afb9d24d51c2d8bbb3ef8b353ff89186928`.

Historical optical proof is still frame 2724 at 2750/2178. Reported 2757/2178
passes the existing acquisition envelope as an offline input only; a new run
still requires fresh encoders, dark geometry and a new dot. No app, camera,
live host or hardware was started, and no capture migration occurred.

Next: install this exact pair while OFF, then confirm current attendance for
fresh Q17 acquisition and the 15–20 minute hold with White 8 unplaced. The offline
host/native binding gate is now complete; earlier notes saying it is outstanding
are historical. Record physical latency, dark gaps and renewal margins separately.

[Paired package](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/milestone1-paired-release/README.md>) ·
[Final receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/milestone1-paired-release/release-receipt.json>) ·
[Packaged binding proof](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/milestone1-paired-release/binding-verification.json>)

---

<!-- milestone1-native-package-20261204 -->
## December 4 — signed milestone-1 native package; hardware remains OFF

Native **0.305/build306**, source `66609a5d0ef1cf9b75734a0edcf83e7350843f56`,
is signed and packaged offline. The only change from accepted milestone source
`da3fb59` is version/build metadata; all committed application inputs are identical.
Developer ID deep/strict signature verification passed, and the designated
requirement matches installed 0.304 for camera-permission identity continuity.

The prior 18-suite milestone acceptance remains applicable. Fresh standby,
continuity and point suites pass 3/3; all eight mandatory contract stages pass
against exact host `5ae32d871f304a7d91eb57f0dde6f251927a1730`. Build/storage checks:
42 pass, one optional smoke skipped. Compilation/source checks completed in the
sandbox; signing required normal keychain access, with the original builder exit
and separate successful signing commands retained in the receipt.

**Not installed or physically validated; not yet an attended-launch package.**
Installed app remains0.304/build305 (`d121fab`), selected host6fc7389 unchanged.
All182 protected installed/state files and all327 pre-architecture backup entries
reverified unchanged. Seven accepted stones, White8Q17/301 pending/unplaced,
paused clocksB3347.205275500659/W54.51870345789939 and calibration are preserved.
Current game SHA256 remains
`7a0d935b8843fba9328ea9acbc196afb9d24d51c2d8bbb3ef8b353ff89186928`.
No app/camera/driver/hardware startup or capture migration occurred.

Next offline release gate: prepare/review the exact signed app/host launch manifest
and Q17 endpoint native-version transition. Current host binding does not authorize
the new signed identity. Preserve the actual historical17fe9e9 optical endpoint
2750/2178 provenance separately from the latest physical2757/2178 measurement;
do not add0.305 to the unrelated b32131a transition or relabel old proof. See the
audit for exact tamper tests and packaged-binding replay. Then confirm current
attendance for freshQ17 acquisition and the15–20minute hold, White8 unplaced.
Synthetic/offline results do not establish physical/full-resolution reliability.

[Package and evidence](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/milestone1-release/README.md>) ·
[Signed release receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/milestone1-release/release-receipt.json>) ·
[Remaining release audit](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/milestone1-release/offline-release-audit.md>)

---

<!-- native-scheduling-isolation-20261204 -->
## December 4 — milestone 1 implemented and offline-tested; hardware remains OFF

Native `da3fb5901bcefa901cb2ea07422b91ca283cdcc8` isolates the existing control coordinator, 200 ms timer,
status and publication completion from MainActor. Capture now submits directly
to bounded safety analysis before UI delivery. Scoped frame joins preserve full
recognition without allowing old results to replace current safety. Leases remain
600 ms; no geometry/firmware policy or timing limit was relaxed.

All 18 focused suites pass. The final production-path synthetic/fake-host test
blocked Main for 3.455 seconds: during 2.252 healthy seconds, all 112 host reads
had fresh safety and live point authority, with 34 renewals and a 464 ms minimum
observed lease margin. Injected hand and camera revocation each reached observed
OFF in 22 ms. Vision pose is injected in the sandbox fixture; no physical or
full-resolution latency claim follows. Swift 5 complete-concurrency typecheck
passes with 117 surrounding-code warning locations and none in the new control/
safety-lane or coordinator/recovery files; this is not Swift 6-clean certification.

**Not packaged, installed or physically validated.** Installed native remains
`d121fab`, app 0.304/build305; selected host 6fc7389 and host source 5ae32d8 unchanged.
App, camera, laser and driver were never started. Seven accepted stones and paused
clocks are preserved; White 8Q17/301 remains pending/unplaced. Current game SHA256
`7a0d935b8843fba9328ea9acbc196afb9d24d51c2d8bbb3ef8b353ff89186928`
is unchanged after tests. All 327 pre-architecture backup entries reverified;
backup, calibration and recordings are unchanged. No capture migration occurred.

Next gate is a separately attended native release/Q17 acquisition and 15–20 minute
hold with White 8 unplaced. Hardware remains OFF; no current physical run is open.
Milestones 2/3 remain separate. Detailed validation retains intermediate failures,
fixture corrections, scope/race findings and limitations.

[Milestone report](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/milestone1-scheduling-isolation.md>) ·
[Checkpoint receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/milestone1-checkpoint.json>) ·
[Ownership/contracts](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/native/PhysicalGo/Documentation/NativeSchedulingIsolation.md>)

---

<!-- architecture-implementation-plan-20261204 -->
## December 4 — detailed architecture plan (proposed)

[Implementation plan](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/ArchitectureImplementationPlan.md>) now defines ownership,
versioned intent/evidence and revocation, native scheduling isolation, calibrated
partial-edge tracking, evidence outcomes, controller phases, offline acceptance
scenarios, physical gates and rollback. First coding checkpoint: expose then remove
the MainActor dependency through the production path with current timeouts intact.
No refactor, build, installation or hardware startup occurred in this planning step.
The pre-architecture backup is unchanged; seven stones and pending White8Q17 remain.

---

<!-- pre-architecture-checkpoint-20261204 -->
## December 4 — pre-architecture checkpoint saved

A labeled source/game/evidence checkpoint is at
[20261204-163129-PT-pre-architecture](</Users/Dave/Documents/SGF PLayer/work/physical-go-checkpoints/20261204-163129-PT-pre-architecture/README.md>).
It distinguishes current source (host5ae32d8/native0fc4112), physically tested
host8d46fb4, and the unchanged installed app. Seven accepted stones and pending
White8Q17 are preserved; hardware remains OFF. This is a known-failure baseline,
not a successful long-hold release. Raw recordings/calibration remain in place.

[Architecture work order](</Users/Dave/Documents/SGF PLayer/work/physical-go-checkpoints/20261204-163129-PT-pre-architecture/ARCHITECTURE-PATH.md>):
first isolate control renewal and camera-safety input from UI scheduling; then
integrate calibrated partial-edge tracking; then consolidate evidence outcomes
and controller phases. No architecture implementation is included in this checkpoint.

---

<!-- architecture-audit-20261204 -->
## December 4 — architecture audit and corrected lease-failure diagnosis

Hardware/app/camera remain OFF/closed. Current game and closed-session receipt
are in the next entry. Final measured endpoint was2757/2178 after one correction.
The camera was still fresh at lease failure (186ms capture age); the later808ms
reading was after the fault. Request sequence14 last refreshed9401.209426,
expired9401.809426 and faulted9401.862857 (Unix seconds179642xxxx). Do not infer a
camera-capture stall or overheating. Missing native trace coverage prevents
identifying the blocked function or OS scheduling cause.

Root architectural review confirms remaining shared MainActor dependency for
capture-to-analysis submission and request renewal, overly independent per-side
geometry admission, inconsistent inconclusive-versus-invalid evidence handling,
and a hold runner that aborts before transient recovery can be assessed. Existing
native reducers, background IO and host retained standby are implemented and
must not be proposed again. Next structural checkpoint is control/safety input
isolation from UI, supported by complete delayed/recovery conversations. The
adjacent-edge prototype is still offline and needs appearance/uncertainty
integration. No new timing limit or production permission was widened.

[Root architecture review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/architecture-reliability-review-20261204.md>) ·
[Exact lease timing](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/hold-lease-expiry-1796429402.md>).

---

<!-- q17-closed-1796428964 -->
## December 4 — Q17 acquired; hold stopped after70.677seconds; hardware OFF

Attended session1796428964109847000 is CLOSED. App, camera, driver and observer
are closed; final controller fullOFF verified with controller_error=null.
Temporary8d46fb4 acquiredQ17 (.087cell initially) but the long hold failed on
request_lease_expired. Both motors peaked16°C. Seven accepted stones and pending
White8Q17/301 remain; current saved game SHA
7a0d935b8843fba9328ea9acbc196afb9d24d51c2d8bbb3ef8b353ff89186928,
clocksB3347.205275500659/W54.51870345789939, paused. No old clock restoration.
Actual latest endpoint is to be read from final worker receipt before reuse.
Installed app0.304/build305 and selected host6fc7389 remain unchanged.

Six weak left-edge frames were successfully replaced without darkness; both
new frame and original camera lifetime were checked. Three earlier DARK gaps
(1.991/1.917/3.030s) came from two optional laser-mask radius refusals and one
competing right-edge transition. No reset was caused by those recoveries.
The ending request-lease/camera scheduling gap is under offline diagnosis.
Do not mark this a successful long hold or an unattended-ready system.

The first startup in this session encountered the previous latched controller
fault. Dave physically reset both cables and confirmed dark before the successful
startup. OFF alone does not clear that latch. Source5ae32d8 now preserves the
startup fault and separately reports explicit OFF acknowledgement, serial close
and reset requirement;95 focused offline tests pass. This is not packaged or
installed. User requested an architectural review while agents diagnose timings.

[Attended receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/q17-attended-1796428964.json>) ·
[Dark-gap diagnosis](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/q17-live-8d46fb4-dark-gaps.md>) ·
[GEO-06 prototype](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/q17-adjacent-rigid-prototype.md>).
Earlier live/ready entries below are historical. Root remains sole hardware owner.

---

<!-- weak-confirmation-8d46fb4 -->
## December 4 — corrected temporary host is in the attended Q17 hold

Temporary host8d46fb414a58110d4d25b260c366cc16783dc4f9 is packaged at
`/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/temporary-perimeter-host/candidate-8d46fb4`.
Manifest5d80a980a570feb7358c17c0058836e82c651efc67e5b3a42d52594ff421c265.
Source ee62009 adds narrowly typed one-weak-frame confirmation during an already
verified experimental stationary hold; caac6e3 fixes PREPARE phase recovery.
All207 related tests pass, including actual-path original geometry/light expiry.
Package inventory and offline launcher preflight passed. Installed app0.304/
build305 and selected host6fc7389 remain unchanged; no reinstall was required.

Root is currently the hardware owner, in attended session1796428964109847000.
Consult active-attended.json and monitor-summary.json before any device action.
After Dave power-cycled both controller cables and confirmed the dot dark,
startup succeeded and both camera checks passed (2.595/2.629px). Q17 acquisition
reached0.087cell at Unix1796429332.5955 and the monitored1200second hold began.
This is an in-progress test, not a completed long-hold result. White8Q17/301
remains unplaced; preserve seven accepted stones and the running/preserved game.
Do not restore earlier clocks or assume hardware is OFF from historical entries.

Correction to the preceding entry: OFF did not clear the controller fault latch.
Attempt1796429035154762000 encountered the prior stop_or_invalid_command at
startup STATUS, before arming. Its shutdown record also exposed a constructor
cleanup bug (NoneType.condition); that attempt lacks a fresh verified full-OFF
receipt. The driver closed; Dave then physically reset both cables. Firmware
v44 retains its latch across OFF, and STATUS re-emits the original failure.
A clean OFF receipt means stopped outputs, not readiness to arm. The latched-
startup/cleanup regression is being fixed offline, separate from this package.

Frame142's bin cutoff and the adjacent-edge design remain separate work.
GEO-06 now has an offline joint rigid-board prototype: right/bottom infer left/
top with a conditional0.070cell bound on frame142. No new metric measurement is
required in the prototype; unknown rectangular-cell aspect is constrained as a
nuisance parameter. Synthetic non-square rotations, biased edges, missing two
sides, opposite-only/one-side/degenerate and incompatible-edge controls are
covered. It is NOT integrated: continuous uncertainty must reach the surface
comparison, original-anchor uncertainty must be included, and current material
chroma qualification still depends on evidence from at least two other sides.
Do not claim two-side production support or full-board reliability yet.

Reports: [confirmation tests](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/weak-perimeter-confirmation-tests.log>),
[GEO-06 prototype](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/q17-adjacent-rigid-prototype.md>),
[package receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/temporary-perimeter-host/candidate-8d46fb4-receipt.json>).

---

<!-- q17-prelight-failure-1796427574 -->
## December 4 — latest Q17 attempt stopped before light; recovery fix under integration

Hardware full OFF is verified; app, camera and observer are closed. No Q17 light,
correction or hold occurred in trial1796427751499108000. No USB reset is indicated.
Preserve seven accepted stones, White8Q17/point301 unplaced, endpoint2750/2178,
and current saved game SHA256
`c0d4d3b961ba04b1f73e560cb4e9da859dd81abe51a8d51200ea960f1b2a86a4`.
Clocks are B3181.5417425003834/W54.51870345789939. Earlier hashes below are historical;
do not restore them. Installed app0.304/build305 and selected host6fc7389 unchanged.

Temporary2dec198 passed both camera preflights (1.962/1.750px). After PREPARE/READY,
DARK median135–137 qualified but separate verification frame142 rejected left-edge
coverage. Host incorrectly sent DARK into firmware's pending cue, which accepts
no DARK there; controller returned stop_or_invalid_command with gpio_high_ms=0.
The subsequent OFF receipt is clean. This was a host/controller phase mismatch,
not overheating, a 100ms renewal timeout, or evidence of actual board movement.

Source caac6e3 fixes that phase mismatch: keep the acknowledged dark cue and
retry fresh dark evidence with same scoped stationary pose; no DARK, POSE or
second PREPARE. Recheck evidence age and causal pose at the actual SWEEP write.
Unknown/cancelled/stale states retain existing OFF handling. All133 focused tests
passed. Committed/pushed to local origin; not yet packaged or physically tested.

Postfault camera-only sampling passed9/10 frames; the frame after the one weak
left-edge rejection passed. Exact frame142 has75 qualified left rays, with bins
[10,14,15,15,9,4,4,4]. The coverage gate counts bins only at5 samples, producing
insufficient span despite substantial total evidence. No threshold was relaxed.
Dave proposed two consecutive weak frames before response. Narrow two-distinct-
frame confirmation during established stationary hold is being implemented;
hand/stale/actual-motion/ambiguous-contour responses remain immediate. First weak
pixels must grant no new map, movement, renewal or positive status authority.

Next-test state is blocked pending integration/package validation. The prior
ready package below must not be mistaken for the corrected candidate. Final
broker latest.json disappeared at app closure; current reference plist is read
in place and original pixels/reference calibration remain protected. Review
staging provenance before updating pins; no calibration/capture restore or copy.

Evidence: [attended report](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/q17-attended-1796427574.json>),
[edge support](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/q17-frame142-support.json>),
[camera-only followup](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/attended/1796427574109688000/postfault-camera-only.json>).

---

<!-- material-profile-2dec198 -->
## December 4 — material-profile fix and renewal scheduling correction ready offline

Temporary host **2dec1982b5a2eb42801775253cfcddd4b3b7262a** is committed and pushed to local
origin, packaged at `/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/temporary-perimeter-host/candidate-2dec198`. Manifest SHA256:
`573ad2954553db0ae1045761c0ccf0ea32ee8dac8aca08259f67907589b5b8e7`. The package and offline launcher preflight pass.
Installed app **0.304/build305** and selected host **6fc7389** remain unchanged.
Hardware, app, camera and observers are OFF/closed. Root owns attended startup;
Dave's existing authorization applies without another READY keyword.

Preserve all seven accepted stones and pending **White 8 Q17 / point301**.
Actual endpoint remains **2750/2178**. Saved game SHA256:
`540b94c9e5ad60645dd95f1125613dcc2f4c42ec1a8001e1e85329dfbc32d824`.
Clocks are Black3166.977823167108 / White54.51870345789939, paused. Do not restore
an earlier clock snapshot, replay an accepted point, or recalibrate unnecessarily.

The new anchored BGR material profile tolerates gradual lighting variation while
rejecting returning stripes and competing material boundaries. Exact failed
frame644 and all ten earlier DARK frames pass, with the original all361-point
movement-plus-uncertainty bound below one third of an intersection. Material
shoulders and optional between-stone shape samples avoid an empty-point quota.
Source integration passed158 tests; the later renewal/feedback/runtime suite
passed136 tests (these suites overlap). Independent review found no blockers.

Dave challenged the100ms renewal budget. History5455728/November25 shows it was
a software allowance (initially50ms, revised to100ms) chosen for the old600ms
optical window. The later2second processed-image window did not remove the
extra veto. **A proof is no longer rejected solely for exceeding100ms.** That
runtime value remains only a pre-work scheduling reserve. Actual frame age,
original geometry lifetime and gated pose/controller/lease/hand/illumination
checks still govern acceptance. Tests accept valid150ms work and reject real
expiry during proof/commit; timestamps and production authority deadlines are
unchanged. Existing runtime profile/effective hashes are unchanged.

The packaged DARK135/lit157 replay passes explicit fine-only activation and all
six refusal controls. Recomputed total aim error is **0.207366cell**, beyond the
unchanged0.20cell hold tolerance. A fresh fine correction/qualification must
precede holding; the old measurement is not a hold authorization. No coarse
movement, learning, or adequate cue is granted by the replay. Computation was
also optimized: real masked proof measurements around81–93ms are useful latency
evidence, not a new safety boundary or a live tail guarantee.

Known limitation: a fully occupied mixed black/white outer row with a0.75cell
wood margin still produces a conservative competing-line refusal. The narrower
0.52cell mixed fixture passes. Grayscale exterior connectivity was tested and rejected on all11 real
frames because floor/wood brightness classes overlap. Synthetic outer-row stones
on the actual image also cause left-edge refusal. Full-board reliability is not
yet demonstrated; do not repeat grayscale threshold tuning as a solution.

Next attended test: use `start-next-surface-test.py --attended` only after Dave
is present; keep the game paused/OFF during launcher camera preflights. Enable
Keep motors ready, verify current request/driver identity, then Retry laser and
Resume after recheck settles. `run-monitored-cell-hold.py` uses the prepared
package and stops after1200seconds of target hold or a fault. Leave White8
unplaced until the hold and camera acceptance instructions. No reset is needed
from the last closed session. If camera evidence fails, diagnose the exact
failure rather than restarting or recalibrating blindly.

Receipts and reports: [package](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/temporary-perimeter-host/candidate-2dec198-receipt.json>),
[material replay](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/perimeter-material-profile-replay.md>),
[packaged surface replay](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/white8-material-profile-packaged-replay.md>),
[renewal tests](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/lit-renewal-deadline-tests.log>),
[next-test state](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/next-physical-test.json>).

Capture registry and installed-app path checks pass. Only existing metadata and
reference files were read in place; no capture migration, calibration restore,
cloud transfer, or cleanup occurred. The storage preparation restriction remains.

---

<!-- q17-offline-findings-1796416698 -->
## December 4 — findings saved; next physical hold blocked

No Q17 illumination or long hold was achieved in the attended attempts below.
Hardware, app and camera remain off. Seven stones and White8Q17 pending preserved;
current game SHA540b94c9e5ad60645dd95f1125613dcc2f4c42ec1a8001e1e85329dfbc32d824.
ClocksB3166.977823167108/W54.51870345789939. No restore/recalibration/controller reset.

Source `bd32ca382e8abc91d8ddf486b233f654a100bfa2` adds exact DARK input and detector-stage diagnostics, with35
focused regression tests passing; committed/pushed to local origin only. It is
not packaged or installed. The detector's likely original input149 replayed3/3
in0.270–0.279s, so no deterministic image-specific slowdown was reproduced.
The original live timeout remains unattributed; do not widen the2s limit.

Geometry fix rejected: shorter3.5px material context recovers frame644 but also
admits shaded printed strokes. Both short-or-wide and noise-qualified reversal
failed all8 combined shading/stroke controls. Original6px also has an independently
reproduced4–5px stroke ambiguity. All proposed perimeter edits were restored.
A displacement bound under1/3cell cannot prove the chosen contour is the physical
edge. Do not rerun ff83220 for another hold or package the rejected alternatives.
Next offline work is paired-flank/material identity under illumination variation,
then saved-frame and adversarial validation before a fresh camera sequence/live
hold. No new geometry candidate is ready.

Evidence: `/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/q17-attended-1796416698.json`,
`native-occupancy-timeout-1796416816.md`, `perimeter-material-aperture-replay.md`,
`perimeter-material-independent-review.md`, `dark-classification-diagnostic-tests.log`.
Automatic review refused an optional saved-frame archive copy under the capture
preparation restriction. It was not retried; the final broker frame649 was read
in place only. No capture/calibration files were copied, moved or deleted by that
blocked action. Existing capture paths and provenance remain unchanged.

<!-- q17-attended-1796416698 -->
## December 4, 2026 — attended Q17 attempt stopped before illumination

Dave confirmed he was at the unchanged board and requested a long hold. The
verified temporary ff83220 package was exercised; installed app0.304/build305
and selected6fc7389 release remain unchanged. **No hold or placement occurred.**
Hardware fullOFF verified on both controller runs; app/camera and read-only
observer closed, no serial client remains. Actual endpoint2750/2178 unchanged.
Seven accepted stones remain; White8Q17point301 is unplaced. New saved-game SHA
540b94c9e5ad60645dd95f1125613dcc2f4c42ec1a8001e1e85329dfbc32d824;
paused laser_operation_fault, clocks B3166.977823167108/W54.51870345789939.
Do not restore older571df clocks or reuse stale package game pins blindly.

First attempt: both camera preflights passed1.436/1.746px, native schema2 and
playSession were present, motor temperatures14–15C. DARK geometry passed but
native occupancy detector timed out at2s, beforeSWEEP. Run1796416765150297000,
worker1796416816155258000-feedback-14. This did not exercise the new lit-surface
activation. Retry preflight failed left-edge distributed contrast without
opening controller; saved camera-only bundle preflight-failure-1796416885090609000.
The following camera-only check passed2.822px. Next controller attempt passed
both preflights2.341/2.201px but failed motor admission with 'left edge has no end
support' (run1796417004921160000). Both launcher receipts explicitly confirm
fullOFF and no shutdown error. Failure is intermittent edge observability and
an independent detector timeout, not evidence of motor overheating or board motion.
Dave says lighting is close to the same but not exact. Saved edge-rejection image
shows no hand over the board. No threshold was loosened, no reset/recalibration.

Startup correction: the temporary launcher's preflights require a fresh paused
OFF request. Verify Keep motors ready during play ON through AX first, launch
while paused, wait for current driver status, then Retry laser and Resume after
recheck settles. Only the active request must contain schema2/playSession. The
monitor wrapper now enforces this order and stops for missing active scope.
The previous instruction to resume before launching was contradictory and is
superseded. Existing attendance authorization still avoids another READY keyword.

Current next-physical-test.json is marked blocked pending offline diagnosis;
start-next-surface-test.py must not be treated as current readiness. Diagnostics
are delegated offline for the exact DARK frame and failed left-edge image.
Report: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/q17-attended-1796416698.json
The attempted20-minute hold remains unperformed. All previous READY blocks below
are historical. Root must obtain renewed attendance after offline work before
any further hardware run; no need for a specific keyword.

<!-- surface-integration-offline-20261204 -->
## December 4, 2026 — overnight offline integration ready for attendance

**Hardware fully OFF; app/camera/observers closed. No new physical run tonight.**
Seven accepted stones remain unchanged. White 8 Q17/point301 remains unplaced;
actual retained endpoint2750/2178. Game SHA`571df5b02e056c4d564564cb3218d34e0ed72882dd3224ea0442a7edb754bcbc`, UUID
`25D977E1-9A0D-4D10-AD48-0F45CC0CC876`, paused `laser_operation_fault`;
Black3144.654887834098s, White54.51870345789939s. Do not restore older clocks,
replay D4, or recalibrate an unchanged setup. No controller reset is indicated.

Source `ff83220fa45a391af95fd90ca7b2bb0203c2bf96` is committed and pushed to its **local** origin. Temporary
package `/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/temporary-perimeter-host/candidate-ff83220` has manifest SHA`cde79b380fd0dc50796ae37979b8a72627b614462bf8ea92d89cf0b9b0060d7a`; receipt
`/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/temporary-perimeter-host/candidate-ff83220-receipt.json`. Installed native0.304/build305 and selected host6fc7389
are unchanged. The new package is staged only, not installed or physically validated.

The latest 54da775 run acquired lit frame157 at total aim error0.198893cell,
then rejected initial surface qualification; no target hold happened. The offline
fix compares the optical footprint and DARK135 native occupancy in the same
coordinate system, using the detector's pixel-center convention and paired
perimeter stress bounds. It preserves original camera provenance and timestamps.
Initial activation of the already-reviewed White8 response now permits the existing
bounded final-fine path only with strict positive uncertainty-adjusted separation.
Unknown remains unknown, with no coarse steering or online learning authority.
Missing coordinate proof rejects. Exact exposed-board evidence is still required
to retain a board mapping; a new DARK cycle qualifies its first held observation.
Historical departure/settled vacancy now use exact DARK-native geometry and absolute
anchor/current stresses, including both board-fixed and historical-camera hypotheses.
Surface rejection diagnostics survive teardown; short-edge distance units are fixed.

Validation: see `/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/surface-integration-tests.log` and
`/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/white8-common-basis-packaged-replay.md`. The packaged actual-frame
replay passes fine-only activation and all six rejection controls; adjusted gaps
are0.205578cell from unknown regions and0.222932cell from stones. It did not issue
motion, publish native adequate status, or hold the beam. Paired surface qualification
and activation took27.9ms and
2.8ms in that offline run; this is
not a live latency guarantee. The maximum-stress released-origin search timing
check is documented separately in the validation directory. Aim0.20cell, exposed
margin0.25cell and source freshness limits remain unchanged.

Protected reference audit: current plist SHA48901b3e7a80f01391605995a079cf1d00281583c51d02b755d81bacaa3dc5bb
reflects stopped-camera current-grid persistence. Original PNG/referenceCalibration
are unchanged. Staging verifies those semantics plus exact game/clocks and original
package artifacts. Shared capture-root installed-app check passed; no migration.

Next physical test is the remaining gate. When Dave is at the unchanged board:
run `/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/start-next-surface-test.py --attended` using existing authorization,
then camera preflight, enable “Keep motors ready during play”, and resume the
preserved game. Confirm schema2/current playSession before opening the reviewed
host. The compiled AX helper is
`/Users/Dave/Documents/SGF PLayer/work/attended-recheck-20261124-105259/ax`;
use its text dump/controls, not desktop screenshots. The monitored wrapper rejects
closed/stale attendance and schema1/missing playSession before controller access.
Use `/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/run-monitored-cell-hold.py` and record Q17 acquisition plus hold.
The existing wrapper stops automatically after20minutes on target or an earlier
fault/acquisition deadline. Observe actual dark gaps, recovery durations, pose,
thermal/sample ages and source frame times. Request White8 placement only after
the attended hold, then verify acceptance exactly once. Root must verify fullOFF
at test end and preserve the game. No further READY keyword from Dave is required.

<!-- cell-mapping-live-20261204 -->
December 4 CURRENT — physical attempt recorded; fresh Q17 dot detected, surface qualification rejected; hardware OFF. Dave is done for the night and explicitly authorizes continued offline fixes/replay/integration/package preparation until another physical test is necessary, without repeated approvals. No further hardware while absent.

Source/package54da775 remains temporary and uninstalled. First attempt failed before light because Keep motors ready during play was OFF: schema1 lacked the playSession required by the reviewed White8 model. Root missed this startup prerequisite. Corrected mode enabled schema2 and matching playSession on the second attempt. Future startup must explicitly enable and verify this mode; generic camera preflight alone does not exercise this request predicate. Use native AX helper work/attended-recheck-20261124-105259/ax for exact associated labels; avoid repeated System Events name queries, which omit SwiftUI labels.

Second run passed live edge geometry and detected dot frame157 at actual pose2750/2178. Measured point[15.9702263,14.8553553] is0.147677cell from Q17; geometry uncertainty0.051216 gives combined0.198893cell, within0.20. Optical age0.305s, temperatures15C. Required initial exposed-board proof nevertheless rejected: "Reviewed local response requires fresh exposed-board proof". No long hold began and no mapping update was accepted. Optical evidence retained; no motor GOTO was commanded. This is not a successful hold/placement and is not a camera-freshness or overheating incident.

Latest run: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796376695242334000
Worker: events/1796376721305566000-feedback-16/result.json
Attended session: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/attended/1796376603761080000
Summary: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/cell-mapping-live-test.json
Launcher full OFF verified, no controller error, app/camera/observer closed; process and serial-port absence verified. No reset needed. Last actual pose remains2750/2178. Seven accepted stones unchanged; White8Q17point301 unplaced. Current game SHA571df5b02e056c4d564564cb3218d34e0ed72882dd3224ea0442a7edb754bcbc. Paused elapsed clocks B3144.654887834098/W54.51870345789939, blackToPlaytrue. Earlier cf2fc35a/dfcac738 hashes and clocks are historical; preserve new state rather than restoring old bytes.

Next offline: diagnose the exact initial surface receipt using these pixels, consult GEO-03/END-01 before changing policy, fix the supported defect and validate with positive/negative replays. Do not silently bypass surface checks or revive empty-intersection quotas. Review/package corrected source before another attended test. Keep hardware OFF. User requested a15–20minute hold; the automatically bounded attempt never reached hold, so it remains unperformed. Earlier CURRENT/NEXT blocks below are historical.
<!-- /cell-mapping-live-20261204 -->

<!-- cell-mapping-20261204 -->
December 4 CURRENT — one-third-cell mapping correction implemented, tested and staged offline; hardware OFF.

Host 54da775a8b26121d3f6c0a190129257ae1a336b5 is committed and pushed to the local origin. The opt-in perimeter path measures board motion in intersection spacings, including empirical uncertainty, and accepts only a combined value strictly below one third at every one of the 361 intersections. This implements Dave's requested separation from half-cell ambiguity. Appearance and calibrated board shape remain anchored to the original independent DARK evidence; each current transform is fitted directly against that anchor, not accumulated image-to-image.

An accepted correction is retained only after fresh on-target optical evidence passes required surface qualification and the final hand/scope/pose/age publication gates. Shared in-memory state carries the corrected mapping through successive moves in the same game/camera epoch. Commissioned files are unchanged. Per-move confirmation remains required; a dot alone cannot distinguish board motion from laser pointing error. Native app-grid identity remains an independent gate.

The current DARK subtraction mapping stays fixed during its optical batch. If current geometry plus uncertainty differs by more than0.10cell, the existing bounded DARK recovery obtains fresh dark frames, pose and dot evidence. Final dot placement still has a0.20cell total budget, now including measured geometry uncertainty. One-third is a movement admission bound, not final aim tolerance. Partial edge/corner occlusion is supported when sufficient distributed physical-edge evidence remains; completely missing or ambiguous evidence still waits/refuses.

Validation: 261 regression tests passed in29.855s; all ten saved camera-only frames pass (old provider2/10), the first three qualify DARK geometry, and all seven following frames verify. Exact-frame fixed-grid uncertainty0.0596–0.0876cell. Synthetic0.10cell dot error fits the total budget;0.144cell plus that uncertainty requires further correction. Synthetic controls reject motion beyond one third/half and competing edges; cover perspective, partial occlusion, exclusion masks and replacing interior pixels. Review fixed cross-move state loss and premature mapping publication. Evidence: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/cell-mapping-tests.log and perimeter-cell-replay.md/json.

Temporary package: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/temporary-perimeter-host/candidate-54da775
Manifest SHA-256: bd69fdb4bce66cd871fdd67d80a5d1c43e072358b4d05dfea22abf010e28ac52
Exact packaged launcher and archived-frame binding checks passed; both archived lit2724 and2727 are checked. They are not DARK anchors. Original independently qualified DARK median is2646–2648. This is a temporary workspace package; installed host6fc7389/native0.304/build305 unchanged. Capture contract installed-app check and strict/deep app signature verified. No install/build/firmware flash or new camera/controller session.

Preserve game SHA cf2fc35a51e8022f5d2a1c86cf5267c8d4ef708e112c213eef86797b5fb1b613 and accepted points300/60/287/72/289/320/319; White8Q17point301 remains pending. Actual endpoint2750/2178, no replay/D4/reset/recalibration. App/observer closed and no serial client verified.

Next: current attended Q17 acquisition and ten-minute hold using the temporary package, recording every interruption; then White8 placement when requested. Software/replay success is not physical validation. Keep hardware OFF until Dave is at the board; existing authorization applies without another READY keyword. Continuous fine adjustment after acceptable aim remains deferred. Master history GEO-01/02/04/05 records this change. Earlier CURRENT/NEXT blocks below are historical.
<!-- /cell-mapping-20261204 -->

<!-- perimeter-camera-only-20261204 -->
December 4 CURRENT — attended camera-only preflight exposed intermittent perimeter admission; controller never opened, hardware OFF.

Dave confirmed attendance and unchanged board/stand/seven stones. Root launched installed native 0.304/build305 with camera tracing, kept the game paused, and enabled camera bridge publication. Camera frames were fresh (about 0.18 s), aligned and hand-clear. The new temporary package is host c25dc3e05e38944ef602cd52453c84bd7b8f9047 at /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/temporary-perimeter-host/candidate-c25dc3e, manifest d6496136d8e26c0c3b4ad06e8b7b312cea93c1635d5cb2e837ac624d448ea6e8. Installed selector remains6fc7389; no rebuild/install/flash.

Source c25dc3e adds exact restart provenance for frame2724 at2750/2178, with pinned worker/launcher/release, optical evidence, precise POSE/DARK tail and no post-dark movement/light. Original fixed response is preserved. Twenty-five focused tests and actual-run replay passed; altered pose, extra SWEEP, invalid OFF and wrong worker digest rejected.

The camera check is NOT a successful laser hold. A first diagnostic refused median0.505px against0.500px. Five subsequent consecutive current frames all refused: one median0.611px/P951.009px; three uncertainty bounds1.301/1.338/1.218px against1.000px; one top-edge segment residual1.288px. Checks took46–101ms. A later actual packaged launcher --preflight-only PASSED one current frame (native grid difference1.811px). This proves variable admission, not that the fault is resolved. Archived lit frame2724 also fails1.322px uncertainty while archived lit2727 passes; neither is the DARK anchor. The qualified dark anchor is median2646–2648. Do not select only passing frames or raise limits without examining noise/uncertainty and motion controls.

Root saved ten current dark camera frames with metadata/hashes in /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/CameraLatency/1796371848837873000/perimeter-preflight. Session /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/attended/1796371848837873000 contains final state and game before/after. Validation reports under the workroot: perimeter-current-camera-five-frames.json, perimeter-endpoint-replay.log, perimeter-endpoint-focused-tests.log; package verification-report.md records both passing and failing archived checks. Completed inexpensive-agent replay through the exact package: 2/10 saved dark frames passed, 8/10 refused (five median-displacement, three confidence/edge residual). Frame checks took47–113ms. No production correction yet; see validation/perimeter-live-replay.json and .md.

App, camera and observer closed; process/port absence verified. No driver child or controller session was started; no laser light, motor motion, stone placement or clock resumption. Saved game remains byte-identical SHA cf2fc35a51e8022f5d2a1c86cf5267c8d4ef708e112c213eef86797b5fb1b613: seven accepted points300/60/287/72/289/320/319, White8Q17 point301 pending. Actual endpoint remains2750/2178 from last hardware run; do not reuse2705/2194. No USB reset or recalibration indicated by this camera-only test.

Next: use the preserved frames to resolve perimeter measurement/uncertainty variability and retain movement/occlusion controls; then review the successor package before another attended hold. Current attendance has ended; hardware remains off until Dave is available again. No additional READY keyword. See DesignAndDecisionHistory.md GEO-01/GEO-04 for this result. Older CURRENT/NEXT text below is historical.
<!-- /perimeter-camera-only-20261204 -->

<!-- perimeter-history-complete-20261204 -->
December 4 CURRENT — perimeter source and design/history reference complete offline; hardware OFF.

Read /Users/Dave/SGFPlayerClean/PhysicalGo/Documentation/DesignAndDecisionHistory.md before further design work. Its 26 stable topic entries record problems, current solutions, prior attempts, rejection reasons, evidence and remaining gaps. An inexpensive agent assembled the first pass; root reviewed and corrected it. The original discussion rejecting empty-point quotas is still unlocated and explicitly marked as a history gap. Agent instructions, the project guide and documentation index now require consulting/updating this reference.

Host source 009db63eedc8dc5758bc80b345292214492f8536 on codex/warm-camera-recovery-20261203 is committed and pushed to the local origin. Worktree: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/host. The opt-in perimeter provider retains a SHA-pinned independently qualified dark transform, verifies visible physical wood-top edges and checks uncertainty across all 361 grid points. Selected initial/dark/lit geometry no longer needs empty-intersection quotas. Partial edge/corner obstruction is supported; unavailable edge evidence waits in acknowledged DARK within existing bounds. True movement, invalid scope and elapsed deadlines still reject. Historical calibration is not current pose/hand/dot authority. Scheduled dark-refresh intervals remain unresolved.

Validation: 143 integration tests passed (19.559 s). Subsequent finite-provenance hardening passed all seven focused loader tests (1.774 s). Independent review and the archived failure frame through the actual SHA loader/provider passed. Evidence in work/warm-camera-recovery-20261203/validation: perimeter-integration-final.log, perimeter-binding-hardening-tests.log, perimeter-recorded-loader-check.log and perimeter-recovery-replay.md. A separate legacy alignment suite lacks its historical fixture and is not claimed passing. These are offline results, not physical acceptance.

No new package, installation, native rebuild, firmware flash or hardware use occurred. Installed selection remains host 6fc7389e95e42c7d05f137cc3a524e28626cb51d and native 0.304/build 305. Preserve seven accepted points 300/60/287/72/289/320/319 and pending White 8 Q17 point 301. Game SHA-256 reverified cf2fc35a51e8022f5d2a1c86cf5267c8d4ef708e112c213eef86797b5fb1b613. Last actual endpoint is 2750/2178, matching optical frame 2724 and subsequent POSE/DARK/VIEW DONE. Older 2705/2194 startup authority is obsolete. Last verified full OFF remains 1796368638.6354122; no hardware was opened during this work.

Next: prepare/review a temporary host package with the perimeter policy and current endpoint provenance; perform capture-contract installed-app checks if packaging/release requires them. Then, with current attendance, test Q17 acquisition, partial-visibility recovery and a measured ten-minute hold with every dark gap reported. Preserve all stones and the paused game; no replay, unnecessary recalibration or additional READY keyword. Continued fine refinement after acceptable aim remains deferred. Earlier dated CURRENT/NEXT sections below are historical and subordinate to this checkpoint.
<!-- /perimeter-history-complete-20261204 -->

<!-- white8-target-hold-result-20261203 -->
December 3 CURRENT — attended temporary-host test finished; hardware OFF.

Temporary host 17fe9e94de604ec9ea325ee03af4f335c0418d43 acquired White 8 Q17 within the unchanged 0.20-cell tolerance. The hold then failed after 226.435 seconds elapsed, with four scheduled dark intervals totaling 10.696 seconds (2.485–2.760 seconds each). This is NOT a successful ten-minute or uninterrupted hold. The periodic root status watcher initially missed the short gaps; the complete 5 Hz observer retained them and root corrected the user-facing report. New read-only watch_target_hold.py reports cumulative gaps and handles absent thermal data.

Terminal worker failure: Dark geometry reassessment declined: Recovery lost target-local support. The preceding trigger was App grid changed since prepared alignment. Last optical frame 2724 measured [15.983711,14.858551] at actual pose [2750,2178]; subsequent POSE and DARK/VIEW DONE still reported 2750/2178. No reset to former 2705/2194 or 2820/2164 is authorized. The temporary package's old stationary endpoint cannot simply be reused for another startup; qualify the new actual endpoint first.

Full OFF verified at 1796368638.6354122, driver exit 0, no controller error, close error or shutdown runtime failure. App/camera/driver/observer all closed (process absence verified). No USB reset indicated. Preserve seven accepted points 300/60/287/72/289/320/319 and pending White 8 Q17 point 301. Current game SHA-256 cf2fc35a51e8022f5d2a1c86cf5267c8d4ef708e112c213eef86797b5fb1b613. Saved clocks Black 3123.9704837920144 / White 54.51870345789939, blackToPlay=true, paused with laser_operation_fault. Do not restore older game snapshots or replay accepted stones.

Run: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796368184070822000
Worker: events/1796368276157967000-feedback-14/result.json
Worker SHA-256: 556a1b4b50589eac5e1587cd4cb65f2030f95dbf1b59a4b11e173457c62aa048
Root session: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/attended/1796368063554691000
Session contains game-before.json, game-after.json, target-hold-start.json, complete attended-monitor.jsonl, hold-result-summary.json and shutdown-summary.json. Launcher receipt SHA-256 5f4cce47d22be8fe71ba57c15b62e0fa6c964147095ae49c329b471f6a1d5946.

Focused offline diagnosis is COMPLETE. Acquisition took 36.002 seconds and six corrections. During hold, 521 accepted measurements stayed at 0.117–0.170 cells with zero correction moves; both axes peaked at 18 C. Four scheduled refreshes followed the configured 55-second light cap minus 2-second reserve. Exact pixel replay retained 284/289 global probes: all five failures were occupied stone centers, including three of nine local probes. All six vacant local probes tracked, including Q17. The terminal native-grid change remains an independent issue: a last-accepted-corner proxy gives 2.045 pixels of disagreement against the 2-pixel limit, but exact prepared dark native corners were not retained, so that second refusal is conditional. Next bounded work is fresh dark reacquisition with unchanged gates and exact old/new corner and probe diagnostics; any local support exemption must be independently justified by current stationary stone coverage, never a blanket six-of-nine allowance. Also address scheduled dark-refresh interruption duration/frequency. Reports: validation/white8-target-hold-timing.md and validation/white8-target-hold-failure-diagnosis.md in the warm-camera-recovery-20261203 workroot. No further agents are running. No further source policy change, installation, rebuild or firmware flash occurred. Installed host 6fc7389/native 0.304 remain selected. Root owns hardware; require current attendance before any later startup, no additional READY keyword from Dave. Shared capture root and all historical data preserved.
<!-- /white8-target-hold-result-20261203 -->

<!-- white8-temporary-host-ready-20261203 -->
December 3 CURRENT — temporary host ready for attended White 8 Q17 testing.

Source 17fe9e94de604ec9ea325ee03af4f335c0418d43 is committed and pushed to the local origin. All 218 integration tests passed; independent review covers all six production files. Workspace-only packaging, native signature verification, offline launcher verification, exact binding load and protected-state checks passed. No app rebuild, installation, hardware use or selected-release change occurred. The first signature check failed inside the sandbox; the same installed app verified successfully outside it.

Temporary package:
/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/temporary-white8-host/candidate-17fe9e9
Manifest SHA-256: ebb0d09b36293700a81e1c96f4cfb8a6d44c5aff5d8e82f0c4097741ed424628
Stage receipt: sibling candidate-17fe9e9-receipt.json (SHA-256 00faed128f8cb6b412f2741a88a27cea9d60216de98c7e5bbb78f0ea3bf808eb).
Exact attended command: sibling attended-launch-command.txt. It includes --run and MUST NOT be executed offline. The installed selector still names host 6fc7389, signed native app 0.304/build 305. Firmware and frozen runtime settings are unchanged.

The temporary policy permits recovery from the reviewed final stopped endpoint [2705,2194]. Last optical frame 888 at [2709,2197] remains historical and distinct. Fresh actual pose, dark geometry and exposed-board optical proof are required. A separate fixed response derived from current-run measurements is scoped only to this White 8/game/setup, with signed pan steps [-15,+9], tilt [-9,+3], bounded pose/board regions and checks immediately before actual commands. No automatic learning or fallback to the old response after activation. Fine-only margin exceptions retain unknown classification and require complete fresh coverage plus strict separation from all uncertainty-expanded regions. Thresholds are unchanged.

Capped independent-plant simulations reached 0.170 cells in eight plans and 0.090 cells in four. These are simulated convergence results, not physical timing or hold validation. Next: confirm current attendance, use the temporary command with the existing app, verify fresh Q17 arrival, then attempt ten minutes of target hold. Count the hold only after confirmed target arrival. Preserve all seven stones; leave White 8 unplaced during hold. Root remains sole hardware owner; no additional READY keyword is required from Dave. No USB reset, origin replay or recalibration is currently indicated.

Hardware remains OFF and app/driver closed from the previous clean shutdown. Preserved accepted points: 300/60/287/72/289/320/319. White 8 point 301 (Q17) is pending. Game SHA-256 69ff9d0153ced2eb66a18f761e6183baccf3c7c33bfe9303b70682e21c396467; clocks Black 2850.662106083706 / White 54.51870345789939; paused with laser_optical_fault. Do not restore older snapshots or replay D4, White 6 or Black 7. CaptureStorage contract acknowledged; shared root remains /Users/Dave/SGFPlayerClean/PhysicalGo/Captures. No capture migration, deletion or cloud transfer.
<!-- /white8-temporary-host-ready-20261203 -->

<!-- white8-loop-offline-complete-20261203 -->
December 3 CURRENT: user requested the most efficient test path without rebuild/install. Complete-loop offline experiment and one-command runner are DONE, independently reviewed and run by root. Sourcee3226d4b37946b9d5f08afeb440c7add0b516a72 committed/pushedlocalorigin; clean tree. No active delegated work. Installedhost6fc7389/native0.304 unchanged, hardwareOFF, sevenacceptedstones/White8Q17pending preserved, savedgameSHA69ff9d0153ced2eb66a18f761e6183baccf3c7c33bfe9303b70682e21c396467.

Run /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/host/Firmware/Experiments/White8ResponseLoop/run_offline.command to repeat without rebuild, install, livecamera orcontroller. Existing pinned native detector reads only a saved image. Actual correction_loop/proposer/move/path-corridor/optical-age/budget logic is exercised. Syntheticcamera, controller, readiness, timing, geometry andauthority; no livelease/thermal/startup/hold. Newmodel is injected ONLY inexperiment, used consistently forplanning andmovementenvelopes. Controllerfit from443–649; independentplant fromfiveearlierR17moves. No historicalobservations spliced into changed trajectories.

Results with current00ef shortenedroute in bothcontrollers: start888/frozen5plans .189cells, local3plans .131; start768/frozen3plans thenlandingrefusal .755, local3plans .077. One-count-per-moving-axis undersettlement local768 still3plans .120. Validproposal deliberatelyexpired duringcomputation rejected at sparse_proposal with0commands/0plancharges. Existing .20cell acceptance/fine45px gatesunchanged. Modeled independentplant board margins119–133px. Plant extrapolates up to37pan beyond earliertraining+9; maps/staticgeometry are sensitivityfixtures (923camefromgeometry-rejectedlivebatch), so this doesNOT qualify physicalsuccess/timing/modelactivation.

Startup audit corroborates exact DARK/QG/POSE/PTO2702/TTO2193/PREPARE replies, settled2705/2194, no laterSWEEP and fullOFF1796362686.2722328. Last actualopticalframe888 is2709/2197. Existing stationaryreplay only handles otherreviewedterminal/coarsecommandsequences and doesnotadmitthisfineendpoint. Audit grantsNOstartupauthority. Nextlive requires reviewedcurrent-responseintegration, explicitendpointproof plusfreshsame-device pose/darkgeometry/historicalenvelope checks andfreshdot beforecorrection. Do notreset to2820/2164, replaystones, or assume another USBreset/calibration isrequired.

Temporary checked hostfolder can be selected with existinglauncher --release; no nativeapp rebuild or installedrelease replacement necessary. Do not run installed PhysicalGo-Play.command offline (--run openshardware). Userauthorizes necessaryofflinefollow-through withoutrepeatedapproval; currentattendance isstillneeded at hardwareboundary, no newREADYkeyword.

Evidenceworkroot /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203: validation/white8-response-loop.md, white8-response-loop-independent-review.md, white8-startup-audit.json, white8-loop-completion.json and rootrun validation/offline-loop-checks/1796364944609433000/. Sourceexperiment README documents exact simulated/actual layers and excludedchecks. No modelactivation, nativebuild, installation, firmwareflash, capturemigration/deletion/cloudtransfer.
<!-- /white8-loop-offline-complete-20261203 -->

<!-- white8-offline-backoff-complete-20261203 -->
December 3 CURRENT offline checkpoint: root proceeded under Dave's explicit instruction to do clear next steps without repeated approval. Two delegated offline replays, one independent earlier-run holdout, a bounded routing source fix, independent review and143 integration tests are COMPLETE. No active delegated work remains. Hardware remained off throughout; installed host6fc7389/native0.304 unchanged.

SOURCE successor00ef73094b59739afc1cc501620082f8ef53c5b2 committed and pushed to local origin; clean tree. Sparse coarse correction now tries at most six shortened direct vectors before whole-intersection diversion, only when ordinary surface selection fails. Exact existing planner integer reproduction, existing response/path/motor bounds and full modeled landing footprint plus allowance required. Candidate must make strict predicted progress inside BOTH existing fine-entry limits. Ultimate-target surface receipt is kept unchanged and labeled; fresh measured spot still controls actual fine entry. No timeouts, clearances, runtime profile, model or hardware settings changed. Candidate is NOT installed; routing alone is not a complete fix for observed response error.

Offline response replay:13 accepted optical observations,10 exposed-board,8 adjacent clean pairs. Fit on frames443–649 predicted4 disjoint later moves with3.445px RMS versus28.370px frozen; logged registration differences explain <=0.981px. Five eligible earlier R17 moves, including opposite pan direction, independently gave2.257px RMS versus15.498px frozen. Same board/reference mapping verified; separate epochs/controller sessions. This establishes a repeatable local prediction mismatch, not its mechanical/optical cause or authority to activate an archive fit. Single-frame experiment generated zero runtime learning observations; active seed stayed frozen.

Route sensitivity: original13 proposals reproduced but no selected endpoint within45px. On two separately labeled saved spatial maps, shortened production-helper endpoints from frames768/796/859/888 predict25.35/19.94/19.35/21.54px with unchanged clearance. Complete historical live occupancy payloads were not retained; later923 map follows rejected registration, earlier293 is from prior attempt. These are offline spatial sensitivities, NOT replacement historical/current occupancy authority. Same-J diagnostic local-fit route also checked. Helper max2.65ms over26 calls;26/26 artificially stale maps refused, excluding camera/detector/serial costs.19focused and143root integrated tests passed; independent review no blocker.

Preserve seven accepted points300/60/287/72/289/320/319, White8Q17point301 pending/unplaced, paused gameSHA69ff9d0153ced2eb66a18f761e6183baccf3c7c33bfe9303b70682e21c396467. Final motor endpoint2705/2194 has no matching optical observation; frame888 is2709/2197. FullOFF1796362686.2722328 verified, app/driverclosed. Never replay older2820/2164 origin, D4, White6 or Black7; no reset/recalibration requested.

Remaining release prerequisites: bounded current-response selection consistently used in proposal AND movement envelopes with independent validation; legitimate fresh acquisition from changed finaldark endpoint; complete successor packaging before next attended test. Do not silently turn diagnostic fit into the existing qualified three-sample seed or widen bounds. No ten-minute targethold has been validated. User authorization covers necessary offline follow-through; ask only for genuinely missing input/currentattendance at the final hardware boundary, no repeated READY keyword.

Evidence under /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/: white8-response-replay.py/.json/.md, white8-response-cross-run.py/.json, white8-route-replay.py/.json/.md, white8-backoff-independent-review.md, white8-backoff-integration-tests.log and white8-offline-completion.json with final hashes. All capture provenance preserved; no migration/deletion/cloud actions.
<!-- /white8-offline-backoff-complete-20261203 -->

<!-- acquisition-search-live-result-20261203 -->
December 3 CURRENT: attended host6fc7389/native0.304 test completed unsuccessfully. Hardware fully OFF; app, driver and observer closed. Controller OFF receipt1796362686.2722328, driverexit0, no controller/close/runtime error. No USB reset indicated by this receipt. User may step away; do not restart hardware without current attendance.

Acquisition search physically obtained a fresh exposed-board dot at settled pose2834/2202, frame180. Subsequent aiming did not confirm Q17. All13 correction proposals remained initial_coarse; no target hold and no ten-minute hold completed. Worker independently failed after83.50active seconds with: Dark geometry could not be verified: Dark geometry grid tracks disagree with fitted transform. This was not a work-budget timeout (66.50seconds remained), and not evidence of overheating or heartbeat fault. Root requested stopping after prolonged aiming, but the app already showed laser_optical_fault; do not mislabel the worker failure as manual cancellation. Initial monitor illumination/elapsed counters include acquisition and are not target-hold duration.

Preserve SEVEN accepted points300/60/287/72/289/320/319 and pending/unplaced White8 Q17 point301. Game UUID25D977E1-9A0D-4D10-AD48-0F45CC0CC876, current SHA69ff9d0153ced2eb66a18f761e6183baccf3c7c33bfe9303b70682e21c396467. Saved clocks Black2850.662106083706 / White54.51870345789939, blackToPlay=true. guidanceInterruption/recheck laser_optical_fault. Preserve these actual saved values; never restore an older snapshot or replay Black7/White6/D4.

IMPORTANT changed endpoint: last SETTLED2705/2194 after final correction, then PREPARE/READY followed by geometry rejection before SWEEP. Latest actual optical observation is frame888 at preceding pose2709/2197. It is not a matching final-pose anchor. Historical R17 origin2820/2164 is no longer current. No blind origin reset, startup replay or unnecessary recalibration.

The initial actual dot differed materially from predicted landing. Subsequent proposals used intermediate16/14 nine times and17/15 four times. Closest measured target distance53.4px and closest selected modeled landing51.2px both exceeded45px final_fine entry threshold. Initial measured landing missed prediction by100.1px despite onlyone count settlement error. Later mixed-axis encoder delta[-7,+8] yielded optical delta[+16.6,-12.9]px versus modeled[-18.9,-21.6]px; this demonstrates mismatch but does not isolate a single motor axis. Final dark geometry candidates had grid p95 residual2.302/2.265px versus1.733px limit. Thermal pair688 showed17C, stationary2705/2194 and no device error. Bounded offline diagnosis separates prediction mismatch, diversion logic and geometry rejection; none is fixed by this test. No thresholds changed; installed6fc7389 remains selected but this test DOES NOT validate Q17 arrival or hold. Next work is offline diagnosis and a reviewed route from the changed endpoint before another attended run.

Evidence: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796362531206254000/events/1796362591480220000-feedback-16/result.json and run launcher-result.json. Workspace /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/attended/1796362468259821000 contains game-before.json, game-after.json and shutdown-summary.json. Native trace shared CaptureStorage root/CameraLatency/1796362468259821000. Bounded diagnosis report validation/acquisition-search-live-diagnosis.md records evidence and next engineering step. Prior installed/readiness entries below are historical, not authority to retry the old endpoint.
<!-- /acquisition-search-live-result-20261203 -->

<!-- acquisition-search-installed-20261203 -->
December 3 CURRENT: acquisition-search host6fc7389e95e42c7d05f137cc3a524e28626cb51d INSTALLED and root independently verified. Package /Users/dave/Library/Application Support/Physical Go/LaserDriver/6fc7389e95e42c7d05f137cc3a524e28626cb51d-app0304-acquisition-search-v1; manifest63ae9b2b89d6fa00624fb56f57245e048f2a51d7b35659b01995fafb7d15f9bf. All950files verified, native0.304/build305 binary unchanged, firmwarev44/runtime/calibration/binding/historicalorigin unchanged. Previousfe4b2ce package and controls backup retained.

ReleasedOrigin-only acquisition fallback keeps unknown fulltargetfootprint receipt, separately proves uniqueemptytarget and conservative0.20-cell aimregion in bothnative/opticalmaps. A fixed17x17motorgrid retainsstrictprogress and admits onlyexactexistingstep_planner results with originalbounds/caps/responseenvelopes. Nominal and prospective±3settledfullfootprint clearances required. Planninghealth/authority/budget/originalframeage guarded; actualfreshposttravel targetandlanding rechecked beforefirstSWEEP; firstactualdot mustbeexposedboard beforeordinaryfinecorrection. No thresholds loosened.

39focusedtests passed, including synthetic completeworker darkdeparture->real sparsequalification->ordinaryfinecommands->hold and changedtarget/stale/settlement/firstlight rejection. Independentreview no blocker. Exactretainedframe293 reconstruction replay selected2834/2203 delta14/36,92.95px travel under110px interiorcap, nominalclearance0.44024/settled±3clearance0.32290, aimregionseparation0.06768. Finalsearch56.8ms. Offlineassumedexactsettlement/reconstructedH293 (livecachedH266unavailable), notphysicalvalidation.

PreservegameSHA227d44f9c95f7c1ce359131ef697bc231915addf4d19d1472f59fdb98601847a; SEVENaccepted300/60/287/72/289/320/319. Black7R16complete; White8Q17point301pending/unplaced. PausedclocksB2756.719651083462/W54.51870345789939; interruption/rechecklaser_operation_fault retained. NoBlack7/White6/D4 replay. LastfullOFF1796358084.4302428; app/driverclosed afterinstall, noresetneeded.

Dave NOW confirmed currentattendance forabout15minutes, sevenstonesretained/White8unplaced. Rootstartingchecked physicalsession next, noextraREADYkeyword. Native trace/stage/progress andPHYSICAL_GO_SERIAL_RECEIVER_TRACE=1. Establish freshidentity/camera/OFF, normalRetryrequiredforpreviouslaser_operation_fault thenResume. GenuinependingWhite8 owns acquisition. Ifarrivalverified hold10minutes beforepromptingWhite8; stoponfault/fullOFF andpreserveadvancedgame. Root solehardwareowner; agentsfinished. Never treatold installedsixstone records ascurrentgame.

Evidence in /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203: validation/white8-measurement-departure.md, white8-measurement-focused.log, white8-measurement-independent-review.md, white8-measurement-planner-replay.json, acquisition-search-installation-verification.json. Installreceipt acquisition-search-release/host-install-snapshot-502902b89bc440f898e064e6203db46b/install-receipt.json. Sourcecommitted/pushedlocalorigin; no nativebuild, capturemigration/deletion/cloudaction or hardwareoperation duringinstallation.
<!-- /acquisition-search-installed-20261203 -->

<!-- white8-outline-audit-complete-20261203 -->
December 3 current offline work COMPLETE: user authorized proceeding with exact retained footprint/outline diagnosis. Root independently viewed camera-only dark frame293 and historical lit588, with no desktop screenshot. Cheaper agents independently checked pixels/nativefit and planner architecture. No production source, thresholds, installation, game, capture files or hardware changed. Installed fe4b2ce/native0.304 remains selected; host tree clean. Hardware remains confirmedOFF1796358084.4302428; app absence independently checked; no new attendance/startup.

White8 Q17 center is visibly empty. Independent White6 pixel ellipse center15.919–15.924/15.817–15.826 agrees reasonably with native15.92/15.80; no evidence of a coordinate/calibration-label bug. Full translated historical dot rectangle is0.51412x0.57457 cells and comes within0.007–0.042cells of independent visibleWhite6outline (native0.01355). No actual beam overlap demonstrated: retainedcurrentframe is dark. Red/core alternative hulls do not establish sufficient existing clearance, and originaldarkmedian was unavailable, so they are sensitivity diagnostics only. Do not shrink certified footprint basedon them.

Architectural finding: held departure demands final-target full-footprint exposed-board margin before alternate landing search, while existing bounded final_fine uses surface receipt diagnostically and reserves exposed-board proof for acquisition/learning. Separating final target vacancy from observation-landing clearance is a design issue, but alone DOES NOT solve this case. Exact archived request/pose2820,2167/nativeoccupancy replay with reconstructed frame293registration (2.14691px; originalcachedH266unavailable) skipped only targetmargin after verifyingemptytarget: directlanding overlapsstone; alternatives16,14 and17,15 have adjustedclearances0.18585/0.18408 below0.25. No candidate reached settlement/prelight. A further bounded hypothetical permitted temporary retreat fromfinaltarget within SAMEexistingneighborhood: extra17,16 candidate waypoint2843,2167 increasedtargetdistance57.54→81.11px but clearance0.09700 failed. No evidence-supported first measurement route under existing bounds. No broadsearch, larger motion/clearance limits or guardsdisabled in production.

Do not repeat the unchanged live attempt. Next engineering task is a separately reviewed occupied-origin optical acquisition/planning design demonstrated against this retained case, with current target vacancy and actual measured clear landing kept distinct; additional geometry/pose evidence may be needed. This check provides no release-ready route. No reset/recalibration/stonemovement requested.

Preserve SEVENacceptedpoints300/60/287/72/289/320/319; Black7R16 accepted; White8Q17point301 pending/unplaced. CurrentgameSHA227d44f9c95f7c1ce359131ef697bc231915addf4d19d1472f59fdb98601847a, pausedclocksB2756.719651083462/W54.51870345789939; laser_operation_fault interruption/recheck remain. Eighthistoryentries include pendingWhite8. Earlier sixstone hashes/clocks are historical.

Evidence /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/white8-outline-audit.md with exactpixels/script/numericJSON, white8-frame293-occupancy.json; white8-departure-review.md and white8-departure-counterfactual.py/.json. Root verified unchangedgameSHA. CaptureStorage contract read androotqueried beforeimageaccess; no migration/deletion/cloudtransfer. All delegated checks completed.
<!-- /white8-outline-audit-complete-20261203 -->

<!-- white8-clearance-refusal-20261203 -->
December 3 latest physical result: fe4b2ce/native0.304 startup accepted Black7 once, then refused White8 before movement or illumination. User had placed Black7 before app launch. Seven accepted physical stones are points300/60/287/72/289/320/319. Black7 point319 displays R16 with current orientation3. White8 point301 (raw col16,row15) displays Q17 and is PENDING, unplaced. Eight history entries include the pending AI move; do not confuse this with eight accepted stones. Root initially mislabeled Black7 Q17 in chat, then corrected it. Preserve all seven stones; do not repeat Black7 or White6.

Current game SHA227d44f9c95f7c1ce359131ef697bc231915addf4d19d1472f59fdb98601847a, UUID25D977E1-9A0D-4D10-AD48-0F45CC0CC876, pendingPlacement=true; paused clocks Black2756.719651083462 / White54.51870345789939, blackToPlay=true. guidanceInterruption and laserRecheckReason are laser_operation_fault. Do not restore the previous six-stone snapshot3934501. Installed fe4b2cef4c438606a779614d0f625a4137a0e9d1 manifest11c907b511712a2b404cb2c197637beb769e9502a2b27323652a73dbb7961b54 unchanged.

Worker accepted fresh dark geometry, selected historical R17 frame588 and read actual encoders2820/2167. Command ledger: monitored resume plus two POSE; zero GOTO, PREPARE or SWEEP. Error: Current target patch is occupied or unverified. The ten-minute hold did NOT begin. Exact retained-frame detector replay found all seven stones, no target overlap and no coordinate mismatch. Proposed target footprint0.51412x0.57457 cells failed neighbor clearance: Black point300 adjusted gap0.18217 and White6 point320 adjusted gap-0.02645 vs required>0.25. Black7point319 adjusted gap0.50103 passed. This is a target footprint/neighbor-clearance refusal, not a new thermal, heartbeat or camera timeout. The receipt labels first failing stone as nearest, although White6 is geometrically nearer.

Full OFF confirmed1796358084.4302428, AimControlv44OFF, controller_error/close_error/runtime_failure null, receiver stopped. Driver, observer and actual app process exited; camera off. Recording/warning feedback disabled. No USB reset indicated. No motion, recalibration or new code changes this run. User need not remain at board for offline analysis; do not restart on the earlier attendance reply.

Next bounded OFFLINE check: independently compare White6 fitted polygon (fit center15.92,15.80) and projected historical dot footprint against exact retained calibration/pixels, distinguishing true clearance from projection/classification bias. Target check occurs before alternate landing search, so detouring alone cannot fix it. Do not relax margin or alter stones to force a hold. Review any resulting change before a new attended attempt on pending White8. All delegated work for this diagnosis is finished.

Evidence under /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203: attended/1796357912823098000/shutdown-summary.json and game-after.json; validation/white8-target-clearance-refusal.md includes exact replay. Driver /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796357971741406000; worker events/1796358026763098000-feedback-13/result.json; frame293 retained in optical-failure-evidence/attempt-00, SHA497fefc772e98889ec4fbf1a4a88f23ae5a64aa1b524814ceae2d8803ee86fa3. Native trace /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/CameraLatency/1796357912823098000. Capture contract read/root queried; no desktop screenshots, capture migration/deletion or cloud action.
<!-- /white8-clearance-refusal-20261203 -->

<!-- occupied-restart-installed-20261203 -->
December 3 current: host fe4b2cef4c438606a779614d0f625a4137a0e9d1 is installed and independently verified. Package /Users/dave/Library/Application Support/Physical Go/LaserDriver/fe4b2cef4c438606a779614d0f625a4137a0e9d1-app0304-occupied-restart-v1; manifest SHA 11c907b511712a2b404cb2c197637beb769e9502a2b27323652a73dbb7961b54. Signed native 0.304/build305, firmware v44, runtime profile, calibration and original White6 endpoint are unchanged. Predecessor d2cf13e package and selector backups retained. No hardware or app activation during this work.

A separate ReleasedOrigin policy admits one genuine White8 startup in the same game using historical exposed-board R17 frame588 at pose2820/2164. It does not replay White6, D4 or move back to the origin. Fresh encoders must be within the existing inclusive three-count departure allowance; last tilt2167 is at that boundary. Current dark geometry/occupancy, bounded dark movement, measured vacant landing and first actual exposed-board dot remain required. First optical expiry terminates this startup before generic relight; later ordinary recovery is unchanged. Certificate is limited to the explicit attended minimal experiment; no new permanent calibration or learned anchor.

32 focused offline tests passed using synthetic camera/controller/surface outcomes and production worker paths. Independent review caught and closed a stale first-light retry bypass, with regression. A separate probe used the actual archived correspondence and prior with synthetic current occupancy: one sampled target passed, three refused. This proves conditional admission only, not that arbitrary White8 can be reached. Do not weaken the planner or force a target if live admission refuses. Root verified all944 package files, selected manifest/launcher, exact saved game and unchanged app binary. No claim of physical hold success or solved intermittent camera/serial delay.

Current game SHA3934501ba47be0ce9cd1b8f360239284602148d1121c1a074c42d2fd4dc52a00, UUID25D977E1-9A0D-4D10-AD48-0F45CC0CC876. SIX accepted points300/60/287/72/289/320; White6 R17 accepted, pendingPlacement=false, Black7 next. Paused clocks Black2751.902141125407 / White40.11891245795414. App/driver/camera remain closed; prior full OFF receipt1796355923.4062958 remains latest hardware action. Cables reconnected, no reset indicated. Preserve all stones and current game; no recalibration or empty-board assertion.

Next: current attendance question is pending for about15minutes. WAIT for reply before app/camera/driver startup; no extra READY keyword from user. Start selected launcher with PHYSICAL_GO_SERIAL_RECEIVER_TRACE=1 and native stage/progress traces, establish current identity/clear geometry/healthy OFF then normal gameplay. Prompt Black7 only after startup is healthy. Genuine White8 target owns the new admission. If reached, hold the dot ten minutes while user attends, measuring blank intervals, camera/thermal age, serial stalls and exact fault reasons; only then prompt White8 placement. Any refusal/fault stops for confirmed full OFF and evidence review; no automatic reset/retry. Save advanced game and clocks rather than restoring this snapshot. Confirm actual app exit after shutdown.

Evidence under /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203: validation/released-r17-restart.md, released-r17-independent-review.md, released-origin-focused.log, released-r17-geometry-probe.json, occupied-restart-installation-verification.json; occupied-restart-release/host-install-snapshot-56575dd926f64f3780d9d8b112b1a425/install-receipt.json. Source committed and pushed to local origin; delegated jobs completed. Capture contract acknowledged and installed-root check passed; only one6231-byte pinned historical metadata JSON copied into package, no image access/migration/deletion/cloud action.
<!-- /occupied-restart-installed-20261203 -->

<!-- long-hold-startup-prerequisite-20261203 -->
December 3 latest: user proposes another longlaserhold. Ten-minute nextAI-target hold suggested conditionally, but offline review found NO existing supported cold-start admission for White8 with sixstones retained. Do notadvanceBlack7 yet. Currentusable opticalanchor was in-process only; savedanchor has differentcamera/setup/model. Initialanchor2397/2381 mismatches current2820/2164, andstationaryendpointfallback is immutableWhite6/R17-specific. Targetlesshelddark doesnotcreateopticalanchor. Existing --initial-spot-only qualification requires EMPTYBOARD in allmodes, so cannot run as-is; never falselyassertemptyboard orretargetoldevidence. No hardware,app,game orsource change occurred.

Next offlinework: review current-pose acquisition onoccupiedboard withfreshdarkscene, actualencoders, unambiguousspot/surface andboundedfirstdeparture, preservingstones/game. Fullread-onlyfindings: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/long-hold-startup-admission-review.md. Hardware remainsconfirmedOFF frompreviousshorttest; app/driverclosed; allagentsdone. Currentgame3934501ba47be0ce9cd1b8f360239284602148d1121c1a074c42d2fd4dc52a00, sixaccepted, pendingfalse, Black7next, pausedclocks2751.902141125407/40.11891245795414. Installedd2cf13e/native0.304 unchanged. Ten-minutehold question wasaskedbeforefindingblocker; technicalprerequisite supersedesstartup basedonthatreply. Noreset/recalibration/boardemptying requested.
<!-- /long-hold-startup-prerequisite-20261203 -->

<!-- short-dark-hold-pass-20261203 -->
December 3 CURRENT attended result: installedhostd2cf13e/native0.304 short diagnostic PASSED normal startup, targetless dark holding and clean shutdown. Initial paused OFF interval about105s followed by fresh OFF revision. Held-dark observed95.94s; both motors15–17C; maximum observer-derived causal thermal age350.03ms. No illumination confirmed; no new stone requested. No current-session host fault, receiver exception, firstHBoverdue or controllererror. Heartbeat suppression FALSE: the lateHBfault did NOT recur, so faulted receive-only shutdown was not exercised on hardware. Its33offlinechecks remain evidence for that branch. Do not claim intermittent latency eliminated or indefinite stability.

Full controller OFF verified1796355923.4062958, AimControlv44OFF, controller_error/close_error/runtime_failure null, receiver stopped. Recording/warnings disabled. App exit was checked after normal quit and any remaining verified app process terminated; driver/app/camera/observer CLOSED. No USB reset indicated; cables may remain connected. Existingphysicalpower-disconnect checkpoint below is historical; user reconnected for this test.

SIX stones remain300/60/287/72/289/320. White6accepted, pendingPlacementfalse, Black7next. NEW currentgame SHA3934501ba47be0ce9cd1b8f360239284602148d1121c1a074c42d2fd4dc52a00; pausedclockBlack2751.902141125407/White40.11891245795414. Previousfaultrequirements cleared normally; guidanceInterruption/laserRecheckReason absent. Clock advanced during diagnostichumanturn; do NOT restore old97f snapshot/clocks. No recalibration or endpoint replay.

Session /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/attended/1796355649220970000, shutdown-summary.json. Driver /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796355686300308000. Native timing /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/CameraLatency/1796355649220970000. Observer logged23startup rows of priorproducer3801EF3D faultstatus; excluded from current-session result by producer and timestamp. CurrentproducerD95E6B01-C4D4-492E-947B-DFE9D6BBA6C6. Installedmanifestd6bdeb476635d19520a75661a5fcfc79775398920caed925abf0c78d52881122 unchanged. No furtherhardwareaction withoutcurrentattendance. Nextwork: preserve this healthybaseline, investigate intermittenthostdelay; ordinaryplay beyondBlack7 requires valid newtargetadmission, inheritedendpoint2820/2164 remainsR17-specific.
<!-- /short-dark-hold-pass-20261203 -->

<!-- off-receiver-installed-20261203 -->
December 3 CURRENT: OFF receiver repair d2cf13ecca6ef8786fedf9ab96a9fcbecc3245a8 INSTALLED and root-verified. Package /Users/dave/Library/Application Support/Physical Go/LaserDriver/d2cf13ecca6ef8786fedf9ab96a9fcbecc3245a8-app0304-off-receiver-v1; manifest SHA d6bdeb476635d19520a75661a5fcfc79775398920caed925abf0c78d52881122. Signed native0.304/build305 remains byte-identical, firmwarev44/runtime/calibration unchanged. Launcher and selector updated; prior77c87a package preserved. Exact936-file inventory, app signature/capture-root checks and offline launcher passed; prior33focusedtests and rootreview pinned. No new suite/build or hardware action.

App closure correction: installer caught remaining PhysicalGo PID94240 despite earlier AppleScript quit. Game/UI verified paused and byte-unchanged; repeated normal quit did not close it. Root sent SIGTERM to that exact verified process and confirmed absence before successful installation. Earlier claims that the app/camera had closed immediately after the last test were inaccurate. Driver and observer had closed. No capture cleanup occurred. App and driver now VERIFIED CLOSED.

Both computerUSB and externalpower remain disconnected per last user confirmation; dotdark. Asked user to reconnect BOTH and confirm current attendance only if available for roughly five-minute check; WAIT for reply before launch. No extra READYkeyword. Six accepted stones preserved300/60/287/72/289/320; White6complete, pendingPlacementfalse, Black7next. Game SHA97f00ec9502b9a93597ea2887016f412cfe3a95065917a5586ff13e5519b36d0; clocksBlack2656.780796542298/White40.11891245795414. No move/recalibration.

Next attended plan: validation/off-receiver-next-live-plan.json under /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203. Trace env PHYSICAL_GO_SERIAL_RECEIVER_TRACE=1, native stage/progress traces as before. Initially paused OFF for up to90s, then normal Retry and require fresh exactOFF; any fault ends test for receipt inspection. If healthy and still attended, optionally90s targetless held-dark telemetry, no stone placement. Stop with confirmedOFF and verify app process exit, not merely successful quit-script return. Recorded endpoint2820/2164 remains R17-specific historical evidence, not new-target authority. Underlying140ms write-window delay remains unresolved. Repair preserves100msdeadline/fault latch and blocksnormalcommands while retaining reception forOFF/STATUS; no automatic recovery/relight. Physicalvalidation pending.

Receipt: off-receiver-host-release/host-install-snapshot-0e4da783dac6470d885055a75763986c/install-receipt.json. Rootverification: validation/off-receiver-installation-verification.json. Allagentsfinished. Earlier checkpoints below are historical.
<!-- /off-receiver-installed-20261203 -->

<!-- offline-off-receiver-repair-20261203 -->
December 3 current offline checkpoint: user confirms BOTH computerUSB and externalpower cables unplugged, dotdark. Hardware physicallyOFF; all app/camera/driver/observer processes closed. Keep both cables disconnected. Six accepted stones and paused clocks unchanged; gameSHA97f00ec9502b9a93597ea2887016f412cfe3a95065917a5586ff13e5519b36d0, pendingPlacementfalse, Black7next. Historical software shutdown remains unconfirmed; physical power removal is separate evidence.

Offline repair committed d2cf13ecca6ef8786fedf9ab96a9fcbecc3245a8 in work/warm-camera-recovery-20261203/host. Exact diff versus installed77c87a SHA9a4e74ade4c4a45bed90b905a13dcb1519d39408192d814c5fea3e4928f53019. Fully written first-attempt receiver HB that exceeds unchanged100ms deadline latches fault underwriterlock, blocks ordinary commands, suppressesfutureHB, and retains reception for existing freshOFF/DONE + exactSTATUS confirmation. Originalfault persists through cancellation/readerrors. Partial/uncertain/error writes retain stricttermination. No auto recovery/relight or timeout change.

Baseline socketpair regression reproduced unconfirmedOFF; candidate33focusedchecks passed in1.651s with actualreceiver + HardwareBackend.confirm_off. Rootsource review foundnoblocker. This is syntheticcontroller/hosttest, not hardwarevalidation or a fixfor initiating140mswritewindow. Evidence under /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation: late-heartbeat-off-before.log, late-heartbeat-off-focused.log, late-heartbeat-off-root-review.md. Allagentsdone. Installedhost77c87a/native0.304 remainunchanged; candidateUNINSTALLED. Next: stage/review/install thissmallhostrepair before anotherattendedrun. No newcamera/deviceaction thisturn.
<!-- /offline-off-receiver-repair-20261203 -->

<!-- physical-power-disconnected-20261203 -->
December 3 latest user confirmation: BOTH the computer USB cable and external power cable are unplugged, and the red dot is dark. Physical hardware OFF is confirmed by this disconnection. Keep both cables unplugged during offline repair; no reconnect/startup requested. App, camera, driver and observer are closed. The historical failed software shutdown receipt remains full_off_verified=false; do not relabel it as a successful controller acknowledgment. Six stones and paused clocks remain byte-unchanged (gameSHA97f00ec9502b9a93597ea2887016f412cfe3a95065917a5586ff13e5519b36d0), Black7 next.

A cheaper agent is implementing only the offline receive-only fault-latched repair and focused regression described in validation/latest-startup-off-failure.md. Preserve the HB write deadline and original fault, suppress subsequent heartbeats, retain reception only so existing OFF/DONE plus exact STATUS can be verified. No automatic relight/recovery, installation or hardware action authorized by this checkpoint. Root will review the candidate. Installedhost77c87a/native0.304 remain unchanged.
<!-- /physical-power-disconnected-20261203 -->

<!-- runtime-fault-startup-failed-20261203 -->
December 3 latest attended attempt FAILED BEFORE MOTOR HOLD. Installed host77c87a/native0.304 camera preflights passed, initial controller OFF confirmed at1796351421.348. The native app remained paused with OFF requests only; no stone or clock changed. Normal Retry produced revisions5/6, but OFF acknowledgements were unavailable. Driver closed1796351604.202802; full_off_verified FALSE, final raw OFF receipt null. App/camera/observer are now CLOSED. Do not claim confirmed hardware OFF. User was asked to disconnect the computer-to-OpenRB/Arduino USB and leave it disconnected; reply PENDING. No further hardware startup.

Captured cause of acknowledgement failure: host receiver's HB write at monotonic2609408.083265 returned3/3bytes after140.318ms (threadCPU0.060ms), exceeded100ms write-completion deadline and killed sole receiver at2609408.223665. Later OFF writes returned4/4bytes but no receiver remained to observe acknowledgements. This predates Retry/failure publication by about137s. Underlying OS-write/scheduling delay remains unresolved; no temperature or thermal payload implicated because held-standby never started. New first_runtime_failure diagnostic preserved evidence. Keep deadlines/fault handling intact while designing a receive path capable of verifying OFF after heartbeat-write failure.

Game SHA97f00ec9502b9a93597ea2887016f412cfe3a95065917a5586ff13e5519b36d0 unchanged: six accepted300/60/287/72/289/320, pendingPlacementfalse, Black7next, clocksBlack2656.780796542298/White40.11891245795414. Driver evidence /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796351418725754000. Session/shutdown summary /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/attended/1796351292313646000. Offline cheap agent completing validation/latest-startup-off-failure.md; no new code/install. No USB reconnection requested. This supersedes earlier hardware-OFF/ready-for-test checkpoints below.
<!-- /runtime-fault-startup-failed-20261203 -->

<!-- runtime-fault-host-installed-20261203 -->
December 3 current checkpoint: diagnostic host 77c87a5749a2ecb2597ca58f66956c01dd9f3d47 is INSTALLED. Manifest SHA 3270dd7e5ede59439397e609c469b94420da9c383581521faead3d74fe612030. Package: /Users/dave/Library/Application Support/Physical Go/LaserDriver/77c87a5749a2ecb2597ca58f66956c01dd9f3d47-app0304-runtime-fault-context-v1. Launcher and selector updated; predecessor preserved. Signed native 0.304/build305 is byte-unchanged. Firmware v44, runtime settings, calibration and capture registry unchanged. Root acknowledges CaptureStorage contract; no migration or cleanup.

Hardware, app and camera remain OFF/CLOSED. Six accepted stones preserved, including White6 R17; pendingPlacement false, Black7 next. Game SHA 97f00ec9502b9a93597ea2887016f412cfe3a95065917a5586ff13e5519b36d0; paused clocks Black2656.780796542298/White40.11891245795414. No USB reset indicated. Awaiting reply to current attendance question for roughly five-minute diagnostic, initially targetless held standby with the dot off and stones untouched. Root is sole hardware owner; no extra READY keyword.

At attended driver launch set PHYSICAL_GO_SERIAL_RECEIVER_TRACE=1. This diagnostic preserves raw thermal packets, write/ACK timestamps and receiver timing on first current runtime failure. Existing 42 focused tests and independent source review passed; offline stage and final 931-file installed inventory passed. No timeout or control-policy change; underlying latency cause remains unresolved. Optional native0fc4112 remains unbuilt/uninstalled. Observer now archives native first-health immediately as well as first host fault of each category, fenced by current session and producer. No observer is running.

Recorded endpoint2820/2164 is inherited R17-specific evidence, not authority for arbitrary new targets. Do not replay White6/D4 or recalibrate unnecessarily. Investigate normal new-target admission before subsequent AI guidance if needed. Verification: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/runtime-fault-host-installation-verification.json. Install receipt: runtime-fault-host-release/host-install-snapshot-44482aff9fca4f89bb3c4ebb057af7c7/install-receipt.json under the same workroot. Earlier checkpoints below are historical.
<!-- /runtime-fault-host-installed-20261203 -->

<!-- offline-delay-simulations-20261203 -->
December 3 CURRENT offline checkpoint: user prioritizes identifying delay over adaptive temperature timeouts and explicitly requested cheaper-agent in-silico timing. No freshness/temperature/watchdog policy changed. Hardware/app/camera remain CLOSED/OFF. SIX accepted stones and paused game SHA97f00ec9502b9a93597ea2887016f412cfe3a95065917a5586ff13e5519b36d0 reverified unchanged; White6 complete, nextBlack7. No USBreset indicated.

Measured live attribution: ACK3417 dispatch to pair3418 final host receipt423.673ms versus prior111.262ms, locating312ms extra upstream of supervisor validation/publication. Receipt-to-fault-status219.023ms. Raw3418 firmware/header/ACK details were not retained, so firmware sampling, USBdelivery/backpressure and hostreceiver delay remain unresolved. Host optical alignment was NOT running in targetless heldstandby; do not attribute this episode to OpenCVthreadpool without new evidence.

Cheap-agent real-host socketpair experiment (5.40s total, threecases) used actualreceiver/thermalparser/statuspublisher: baseline pair send-to-status48ms; induced430ms conditionwait ->475ms visibility and496ms HB gap; inducedPythonCPU ->211ms visibility whileHB max115ms. Syntheticpeer omittedfirmwarewatchdog, camera guardwaslease-only, Pythonreader10ms replacednative100ms poller. These distinguish mechanisms; not a fullsystem reliability pass.

Actualproduction-firmware simulator: nominal5msregister replies ->125ms pair; 10ms ->245ms; uniform29ms replies triggeredpose_stale OFF203ms (naive14x30ms healthyreport argument invalidforthiscase). DelayedACKdelivery orCDCoutput each yielded425ms pair withHN10/healthy18C fixture andnofault. Injectedmechanisms, notproof oflivecause. Artifacts/limits pinned in validation/offline-delay-experiments-index.json, receiver-timing-experiment/report.md, validation/firmware-thermal-cadence-report.md and placement-stop-thermal-timing-attribution.md under /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203.

Prepared diagnostic-only host77c87a5749a2ecb2597ca58f66956c01dd9f3d47, UNINSTALLED: existingPHYSICAL_GO_SERIAL_RECEIVER_TRACE=1 nowpins firstcurrentnonRejected runtimefailure beforecallerOFF: bounded96rawrowthermal tail,80writes, frozenreceivertrace via memorycopies/no newlocks orIO. Exports finite sanitized first_runtime_failure through existingchildshutdownreceipt, surviveslaterrotation.42focusedtests passed; independentread-onlyreview +root exactdiffmatch43c427c3e8a686e00758cc14afb8a991650446b96a306ee46ef8eff20e7bb025. Source committed/pushedonlytoexistingLOCALorigin. No newappbuild/release/install/deviceaction. Allagentsfinished.

Installedhost stillf1cfb8a manifestd0e7e0fd9df9c871f773cb6c710b875653e1b7381e43711b9ec88fcdcce533f1 with signednative0.304. Optionalnative0fc4112trace also remainsunbuilt. Next concrete step: stage/review newdiagnostic host beforeinstallation and anotherattendedrun; preserve current6stonegame and recordedendpoint, noD4/recalibration. Do not claimthe underlying latencyfaultfixed.
<!-- /offline-delay-simulations-20261203 -->

<!-- six-stones-accepted-20261203 -->
December 3 CURRENT attended result: White6 atR17 ACCEPTED ONCE. Six verified stones are now300/60/287/72/289/320, pendingPlacement FALSE, next logical turnBlack7. Do NOT resume oldWhite6 guidance or restore five-stone snapshots. Game25D977E1-9A0D-4D10-AD48-0F45CC0CC876 savedSHA97f00ec9502b9a93597ea2887016f412cfe3a95065917a5586ff13e5519b36d0; paused clocksBlack2656.780796542298/White40.11891245795414. Appfaultpaused afterplacement; game/historypreserved.

Hostf1cfb8a/native0.304 actual camera recovery observed after~321s: oldpoint14 -> standby17 -> point19, samecontroller sessionDDCF0FBE. Reported illumination gap7.0036s; warmrecovery improved but is STILL TOO SLOW. Scheduled geometry-refresh blanks2.5–3.9s also remain. No controller heartbeat fault reproduced; new receivertrace first_overdue=null, first_controller_error=null. Do not claim indefinite stablehold.

Postplacement native first-health snapshot at1796348899.890916 identifies exact expiredCausalAge: sample3417 upperage274.083ms + statusage490.172ms =764.255ms vs750ms limit. Bothmotors18C; run reported15–18C. This is stale MOTOR-STATUS DATA, NOT OVERHEATING. Native persisted thermal_telemetry_unavailable and paused. Host separately reported camera_frame_stale frame4500 age612.767ms vs600ms around1796348899.898. Detailed chronology underofflineanalysis; avoid conflating latepublication with faultonset.

Hardware fullOFFverified1796348951.4250405; controller_error=null, close_error=null, receiverclosed. Driver/app/camera/observerclosed. NO USB RESET INDICATED. Rootsolehardwareowner; noadditionalstartup withoutcurrentattendance. Firmware/runtime/calibrationunchanged; endpoint2820/2164 retained. No screenshots, capturedeletion/migration/cloudoperations.

Evidence: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/attended/1796348281798270000/shutdown-summary.json and first-health-17E15685-F0BD-497C-96AC-C6D8BE702F81.json. Driver /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796348363594675000. Nativearchives under /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/CameraLatency/1796348281798270000-fault-archives. Installedhostf1cfb8a manifestd0e7e0fd9df9c871f773cb6c710b875653e1b7381e43711b9ec88fcdcce533f1 remainsselected; optionalnative0fc4112traceunbuilt/uninstalled. Userasks whythermalfault: explained18C actualreadings and764ms freshnessrejection, notheat. Nextofflinefocus: whydataarrival delayed, avoid misleading faultlabel and unnecessary gamepause, reduce7sec opticalrevalidation path without weakening fresh-proof checks.
<!-- /six-stones-accepted-20261203 -->

<!-- heartbeat-driver-installed-20261203 -->
December 3 CURRENT: host-only successor f1cfb8a52fe2116bc274f5bbd1843110f5de2312 INSTALLED and independently verified; manifest d0e7e0fd9df9c871f773cb6c710b875653e1b7381e43711b9ec88fcdcce533f1. Installed path /Users/dave/Library/Application Support/Physical Go/LaserDriver/f1cfb8a52fe2116bc274f5bbd1843110f5de2312-app0304-heartbeat-receiver-v1. Launcher/selector updated; prior release preserved. Signed native0.304/build305 d121fab remains BYTE-UNCHANGED; testedda9 native pairing receipts explicitly inherited, not represented as new-host physical evidence. Firmwarev44/runtime/calibration unchanged. All hardware/app/camera CLOSED/OFF; no startup occurred during this update.

Includes reviewed TA predispatch recovery fix28fa5d3 and opt-in bounded receiver diagnostics. PHYSICAL_GO_SERIAL_RECEIVER_TRACE=1 MUST be set for next diagnostic driver launch. Trace records HB scheduling/select/read/condition/write-lock boundaries with monotonic+threadCPU, pins first>=400ms gap and first parsed controllererror, exports through child-shutdown.json diagnostics.serial_evidence.receiver_timing. No thresholds/scheduling policy changed.39 focused receiver/writer/receipt checks,19 independent checks and final host-only candidate36 touched-path checks passed; TAfix had55 focused/9 independent checks. New optional native admission trace0fc4112 passed79 checks but is UNBUILT/UNINSTALLED to avoid an unnecessary app rebuild for this heartbeat experiment.

The actual512ms live HB gap cause remains UNKNOWN. Concurrent native off-CPU delays measured; no matching sleep/thermal/pressure/stall event found in narrow retained systemlogs. Do not claim reliable indefinite hold or recovered physicalsuccess. Next test is diagnostic. Root solehardwareowner; allsubagentsfinished, avoid builds/stress tests duringlive measurement.

Game unchanged SHA87d0310e7a2f2083e0fde2ab592fcab21e9051dcb82a453dce09b135fdb5be3d: fiveaccepted300/60/287/72/289, White6 R17(point320) pending/unplaced; Black2205.8959491257556/White40.11891245795414. Endpoint2820/2164 retained; no D4/old2503 replay or unnecessary recalibration.

WAITING for user: asked whether available forshortdiagnostic and to reconnect controllerUSB because priorheartbeatfaultlatched. Userasked whichcable. Clarified computer-to-OpenRB150 USB DATA cable (Arduino-compatible board running motors/laserfirmware); awaitingreconnected+atboardreply. Hardware staysOFF untilthen, no extraREADYkeyword. Reverify identitiesafterreset; do notassumeoldportnumber. Evidence: validation/heartbeat-driver-installation-verification.json and validation/heartbeat-diagnostic-test-plan.json under /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203. Installreceipt: host-only-release-preparation/host-install-snapshot-154fbf7c2d9e4937bcf3b29ec77b7349/install-receipt.json. Prior failedtest/shutdownhistory follows.
<!-- /heartbeat-driver-installed-20261203 -->

<!-- warm-recovery-live-failed-20261203 -->
December 3 CURRENT: attended 0.304/build305 R17 hold FAILED. Hardware full OFF verified, serial driver/receiver closed, app/camera closed; recording/warnings disabled. Controller heartbeat fault remains latched; do not reopen/reset for another test now. Five accepted stones unchanged; White 6 R17 point320 remains pending and UNPLACED. Saved game SHA87d0310e7a2f2083e0fde2ab592fcab21e9051dcb82a453dce09b135fdb5be3d. Clocks Black2205.8959491257556 / White40.11891245795414; preserve these current clocks, do not restore earlier snapshots.

First failure: at unix1796345704.991, predispatch TA validation rejected cached camera evidence at615.117ms against600ms. Zero bytes sent; LeaseGate.send_auxiliary revoked before warm recovery could run, forcing full OFF/cold restart. Qualified recovery bypass is fixed OFFLINE in host28fa5d38c6fa38af58251e6463d9356d47d62c08: proven zero-byte predispatchTA expiry enters existingSB, then the same pendingACK is serviced under the new generation. Missing/uncertain/partial/completed-write failures retain fullOFF.55 focused checks and9 independent checks passed; root matched reviewed diff SHA bfaa65d58cd48c19f33d73bd984a6fe9a049da756087529f0d0cd7dfe7ef517d. UNINSTALLED, not physically tested. Reports: validation/ta-predispatch-expiry-report.md and ta-predispatch-expiry-independent-review.md. Second failure was reported at1796345849.4: controller heartbeat_timeout gpio_high_ms=16196. A512.215ms host heartbeat-write gap exceeded the400ms watchdog. Coordinator OFF completed at5848.8065, BEFORE native camera-stale OFF publication at5848.9439. Camera processing slowed concurrently; underlying receiver delay/common cause is unproven. See validation/second-heartbeat-fault-report.md. Do not claim recovery/stability passed. White6 acceptance was not tested. Ordinary scheduled geometry refreshes also produced roughly3s status intervals, separate from these failures.

Shutdown fullOFF receipt1796345944.6323102, close_error null, receiver_alive false. Evidence: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/attended/1796345149861783000/shutdown-summary.json. Driver run: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/MinimalFeedbackTrial/1796345399159151000. Native second-fault archive: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/CameraLatency/1796345149861783000-fault-archives/first-event-1796345849404511000. First-fault native ring was lost to rotation after observer archive permission failure; host serial evidence is retained. Replacement observer archived second fault and is now stopped.

Installed0.304/host7e21ad0 remains installed, firmware/runtime unchanged. Root sole hardware owner; cheaper agents work OFFLINE only. Completed: narrow TA write-boundary fix/review and bounded heartbeat/native diagnoses. Remaining: classify the half-second receiver delay; add bounded receiver timing and exact native warm-rejection evidence before another reviewed release/live test. The concurrent native detector stage took452ms wall/37ms thread CPU; capture detach311ms/4.7ms. Exact wait/scheduling cause remains unproven. See validation/second-camera-delay-analysis.md. All delegated jobs finished. No more user reset requested this turn. Future startup requires current attendance, no extra READY keyword. Retain endpoint2820/2164, no D4 replay/recalibration. Historical installation/offline success below does not supersede this failed physical result.
<!-- /warm-recovery-live-failed-20261203 -->

<!-- warm-recovery-installed-0304-20261203 -->
December 3: Physical Go0.304/build305 INSTALLED and root-verified, app/camera/controller remain CLOSED/OFF. Built native d121fab4b6a87619b0d1613d41029bdedbba45b0; tested native da9e15eb623d7decfb03e25254b795782d1dfaab differs only in a corrected cold-path test fixture; all191 application compile inputs byte-identical. Signed binary SHA5d8b634714a1c731ab33fd25d9aa87f4dc32c7ac5d0e65b80842b29127e9187e, sourcehash15573b22b45391afe48fea58224167b606bf6cc6ab49d9032f5e226e15228eb4. Selected host7e21ad0305f9b25d21b2726ab03f9a565fbc962a at LaserDriver/7e21ad0305f9b25d21b2726ab03f9a565fbc962a-app0304-warm-camera-recovery-v1; installed manifest84da424e020860ee2e01a131f63ead63bca756b6d917503a692a9ac0a46ade19. Launcher updated. Firmwarev44 and runtime settings unchanged.

The existing native recovery state machine now supports retained camera recovery. Fixed native-first skippedSB, premature host rejection of pending dark telemetry, exact target formatting, stale real safety-manifest latching, and old-revision cold restart after fallback. Actual native requests drove host point-worker geometry/detector and simulated firmware to relight in both orders; shifted dark geometry refused illumination. Actual host statuses returned to native exact-target resume. Synthetic camera/thermal timing and simulated motors/USB: physical latency and long-run camera stability remain UNPROVEN. Qualified camera recovery retains1.5s deadline;600ms live-camera/750ms thermal limits unchanged. Progress diagnostics from f778428 included to investigate remaining publication gaps, not claimed as underlying stall fix.

All focused release/native/paired/host checks green. Earlier supervision/cold-recovery fixture failures were corrected without weakening their assertions. Installation preserved212 protected files including exact game SHA970cb04e4edfed22124d23303184c346208d95fa140882e57c51551c23dfe590, game25D977E1-9A0D-4D10-AD48-0F45CC0CC876, five accepted stones, White6 R17(point320) pending, Black1831.8027114174329/White40.11891245795414 seconds. Capture-root installed check passed; no migration, deletion or cloud action. Root remains sole hardware owner.

Dave has been asked whether he is at the board. WAIT for attendance before startup; existing authorization applies, no extra READY keyword. Use current recorded endpoint2820/2164 tolerance[8,5], last observed2820/2167; do not replay D4 or old2503/2077 and do not recalibrate unnecessarily. Next live test: six-minute healthy R17 hold, measure any actual brief blank/resume, then White6 placement/one camera acceptance if Dave remains available. Set PHYSICAL_GO_CAMERA_STAGE_TRACE=1 and PHYSICAL_GO_CAMERA_PROGRESS_TRACE=1 with a new shared-root CameraLatency trace directory at attended startup.

Evidence: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/installation-verification.json; final-host-warm-recovery-receipt.json; native-host-status-final.json; next-live-test.md. Install receipt: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/release-preparation/install-native-pair-snapshots/6b7254a66b0c46fda96ead225b324da0/install-receipt.json. Rollback retained at /Users/dave/Applications/.PhysicalGo-0303-rollback-6b7254a66b0c46fda96ead225b324da0.app. All agents offline and finished; no competing device owner.
<!-- /warm-recovery-installed-0304-20261203 -->

<!-- host-warm-resume-20261203 -->
December 3: host prototype acd46e7785a00bb8ccab66ae3b51d7bbe321ea2d passes the bounded receipt-to-warm-resume test with real firmware simulator GS replies and synthetic camera/telemetry timing. Same-target fresh post-dark evidence permits RS to ready-dark RN10 without cold GA or motor/pose changes. Stale camera, hand, misalignment, wrong target, stale thermal data, changed pose and movement refuse resume. Fixed missing-receipt deadline regression passes. Found/fixed a host race: pending SB may still have fresh old I telemetry; permit only TA/QG supervision to consume dark updates, never treat I as dark proof. Strict dark receipt/resume guards remain. Existing native recovery state machine is extended in the uninstalled candidate; paired native/host relight remains UNPROVEN. No physical timing claim.

Evidence: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/warm-resume-report.md and warm-resume-result.json. Ten focused host unit tests pass. Host source committed; native source remains uncommitted. Nothing installed; hardware/app/camera OFF. Game SHA970cb04e4edfed22124d23303184c346208d95fa140882e57c51551c23dfe590 unchanged; five accepted stones, White6 R17 pending. Next narrow work: native-to-host recovery/optical relight integration, then release review and attended test. User asked about laser power: Orders.md specifies Quarton VLM-650-03 LPT; manufacturer rates it Class2, under1mW, not a measured output. No safety threshold changed.
<!-- /host-warm-resume-20261203 -->

<!-- approved-warm-entry-20261203 -->
December 3: user explicitly approved proposed-darkening-entry.patch; root applied it only to the offline warm-recovery host prototype after verifying source/patch hashes. No install or hardware startup. Bounded test now PASS for illuminated stale-camera -> host SB -> simulated firmware held-dark HN10 with unchanged positions/motor writes. Missing dark receipt plus repeated ordinary heartbeats cannot renew the fixed recovery deadline; expiry emits OFF and firmware replay confirms ON00/torque release. Fresh-frame relight and full native/host warm recovery remain UNPROVEN. This is synthetic command replay, not physical validation. Earlier OFF-expecting run/results retained; new result mode is --expect-darkening.

Evidence: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/approved-entry-report.md and approved-entry-result.json. Prototype remains uncommitted/uninstalled; no broad builds or new agents. Previous automatic rejection is not being bypassed: explicit user approval covered this exact prepared patch. Next narrow checkpoint: actual receipt consumption and same-target fresh-frame warm resume. App/camera/controller remain OFF, saved game SHA970cb04e4edfed22124d23303184c346208d95fa140882e57c51551c23dfe590 unchanged; five accepted stones, White6 R17 pending.
<!-- /approved-warm-entry-20261203 -->

<!-- bounded-warm-recovery-check-20261203 -->
December 3: bounded offline recovery check COMPLETE; result BLOCKED_AT_HOST_ENTRY. Production firmware simulated SB/QG/RS from illuminated IN11 to held-dark HN10 to ready-dark RN10 with unchanged motor positions/write count. Current host prototype's real stale-frame guard/point-worker path still emits fullOFF for the illuminated case; firmware replay confirmed ON00 and released torque. Fresh-frame relight NOT REACHED; missing-receipt fallback NOT EXERCISED. This is command replay with synthetic inputs, not native/host closed-loop or physical validation. No production changes, installation, hardware startup, new delegation or broad build. The previous rejected phaseI edit was not retried/bypassed.

Worker remains interrupted; prototype source remains uncommitted/uninstalled. Further implementation is stopped at this specific blocker. Report/results/source hashes: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/bounded-sequence-report.md and bounded-sequence-result.json. Root diagnostic candidate f778428 remains separately tested and uninstalled. Hardware/app/camera remain OFF. Game SHA970cb04e4edfed22124d23303184c346208d95fa140882e57c51551c23dfe590 reverified unchanged: five accepted stones, White6 R17 pending. Next work is a narrow review of the illuminated-to-confirmed-dark transition, not physical testing yet.
<!-- /bounded-warm-recovery-check-20261203 -->

<!-- offline-recovery-delegation-20261203 -->
December 3 offline follow-up: user authorized delegation of brief-camera-delay warm recovery to a cheaper model. Agent warm_camera_recovery owns isolated work/warm-camera-recovery-20261203/{native,host}; it acknowledged ownership. Paired implementation/tests are IN PROGRESS, not installed or approved for physical use. Root remains sole hardware owner. Root separately completed diagnostic candidate f778428 in work/camera-publication-gap-20261203/source: opt-in unfinished-stage progress and pending-safety queue/coalescing/rejection attribution.49 bounded trace checks,28 baseline/33 progress/9 disabled/33 no-capture pipeline checks,61 optimized worker-safety checks passed. Debug timing and sandbox failures are retained in the report, not hidden. Root and independent reviewer checked changes; no freshness/authority/game policy changed. Candidate NOT installed; no underlying stall fix claimed.

Report: /Users/Dave/Documents/SGF PLayer/work/camera-publication-gap-20261203/report.md. Latest fault analysis: /Users/Dave/Documents/SGF PLayer/work/camera-cache-attended-1796338474971796000/fault-analysis.md. Camera capture/main delivery continued; later analysis/safety completion was absent before the fault. Further progress tracing is needed to distinguish in-flight-stage stall from queue delay. App/camera/controller remain OFF, paused five-stone game and pending White6 preserved. No physical startup without renewed attendance; existing authorization applies, no extra READY keyword.
<!-- /offline-recovery-delegation-20261203 -->

<!-- camera-cache-attended-1796338474971796000-result -->
Latest attended result, December 3, 2026: native0.303/host97106f4 failed the long R17 hold after299.150s from first observed illumination, including scheduled dark refreshes. camera_frame_stale on frame3135, original capture age613.526ms against unchanged600ms gameplay limit. The2s setting applies only to processed optical results; it does not replace the gameplay camera/hand guard. Automatic first-fault trace archive succeeded. This release has NOT proved stable indefinite hold.

Test stopped: controller fullOFF verified1796338957.703370, driver exit0, receiver closed, no controller/close errors; app/camera quit. Game paused, five accepted stones preserved, White6 R17 still pending. Saved game SHA970cb04e4edfed22124d23303184c346208d95fa140882e57c51551c23dfe590; clocks Black1831.8027114174329/White40.11891245795414. Do not restore earlier game/clock snapshots.

Evidence and shutdown summary: /Users/Dave/Documents/SGF PLayer/work/camera-cache-attended-1796338474971796000/shutdown-summary.json. First-fault archive: /Users/Dave/SGFPlayerClean/PhysicalGo/Captures/CameraLatency/1796338474971796000-fault-archives/first-fault-1796338933694353. Offline investigation pending; no further startup without current attendance. Existing authorization remains; no extra user READY keyword.
<!-- /camera-cache-attended-1796338474971796000-result -->

<!-- camera-pixel-reuse-20261203-current -->
# December 3 — 0.303 installed; ready for attended R17 test, hardware CLOSED
