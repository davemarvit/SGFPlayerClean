# Active and historical capture storage

## Active location

The signed app and machine-local registry select `/Users/Dave/Library/Application Support/Physical Go/ActiveCaptures` on APFS volume `989FC1DD-7626-4264-AA8B-9EC6A3AEFBC9`. Registry SHA-256 `f9957212bd942890df4c7330a3cc4bf46eaf911e4493995b82eee769b1467f11`. Active originals, metadata, and live fault archives use the internal volume. Host logs and the bridge use their existing internal locations. [Installed verification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-internal-active-package-2ed1c7821eaddaae2b111a9813624cb6073cc270/installed-verification.json>)

Query the shared registry before capture work. Before release or migration, verify the installed application against it. These checks inspect registry, app, and directory metadata.

```sh
python3 -B /Users/Dave/SGFPlayerClean/PhysicalGo/scripts/capture_storage.py --root
python3 -B /Users/Dave/SGFPlayerClean/PhysicalGo/scripts/capture_storage.py --check-installed
```

## Closed history

Verified R9–R12 copies at `/Volumes/T9/PhysicalGo/Captures/History/ClosedTrials-20261207` contain 4,556 originals, 4,871 files, and 10,683,067,449 bytes. Local originals remain retained. Source and destination bytes were independently pinned. The production historical reader checked every archived journal frame, with first, middle, and last images decoded in each run. [Archive and readback receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-contract-artifacts-20261207/closed-trial-archives/summary.json>)

Use the original session identity and journal timestamps for review or replay. The historic 20261206 snapshot and exact-path restoration instructions are indexed in [Historical capture access](HistoricalCaptureAccess.md).

## Ownership and preservation

The app/release and laser/analysis owners coordinate active readers, writers and root changes. Keep original recording paths and transfer provenance. Verify copies of closed sessions before treating them as durable archive evidence. Retain local data when the archive is unavailable. Root changes, cloud transfers, deletion and legacy path replacements require their own authorized plan. Keep games, clocks, calibration and the live bridge in their existing stores.

# Historical installed checkpoint — December 7, 2026: host lifecycle successor installed

Dave’s requested lifecycle simplification is implemented, offline-qualified and selected in host `0e44223da75afedf1e8748f33532d3bb69ce6d04`. The signed native app remains 0.311 build 312 / `423b678d`; firmware `91d1f4c` and the internal active recording root are unchanged. PG-W12 implementation and historical regression are complete. PG-W03 recorded physical validation is next; R8 remains the latest physical result. [Offline qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/lifecycle-simplification-artifacts-20261207/qualification-final.json>) · [Installed closed verification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-internal-active-package-0e44223da75afedf1e8748f33532d3bb69ce6d04/installed-verification.json>)

The visible runner now owns one cancellation scope; recorder composition uses explicit handoffs instead of temporary module interception; the supervised launcher performs one full preflight after token-bound READY; and one authorized recorder drain retains controller closure even when recorder I/O fails. Both setup probes are bounded, including the required current-control refresh. Manual preflights and independent safety/control loops remain intact. All existing deadlines and recording limits are unchanged. [Simplified process flowchart](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/lifecycle-simplification-20261207/review/lifecycle-simplification-20261207/review/candidate-flowchart.md>)

Qualification passed 191 focused test methods plus seven sealed-binding replay methods, including 21 combined materialized cancellation cases and seven closure-failure cases. Affected suites were rerun after the final closure-result change. Historical R8 remains 201 originals plus one omission, and R5 still refuses stop without causal shutdown evidence. The stopped 4,199-frame journal and sampled originals pass current readers; the previous complete byte-verification is reused for the unchanged native writer. PH-02 still preserves frame 64’s disagreement and frame 65’s first clear result. Three unchanged failing tests against a frozen pre-recorder helper remain documented separately; no all-repository green claim.

The host-only installation retained the exact native app and storage-registry identities. Game, seven stones, pending White 8 Q17, paused clocks, reference, preferences and calibration remain unchanged. App and driver are closed and the controller port is unowned. No camera/app launch, hardware operation, firmware flash or desktop screenshot occurred. Historical recordings and archive provenance are preserved. [Final preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/lifecycle-simplification-artifacts-20261207/final-preservation.json>)

Next prepare fresh installed-pair/PH-02 continuity and camera bindings from the committed lifecycle source, then perform the bounded recorded physical baseline under the existing supervision contract. This offline result does not establish that the original live recorder bottleneck is fixed. Participant-dependent hand work follows the recorded visibility result.

# Historical checkpoint — December 7, 2026: internal active recording installed

The guarded cutover installed signed native `423b678d8d8d10ef8b2ad5b848746a4ede635427` / **0.311 build 312**, host `e4bd83917bd7c5d1e4ea07368341539ef295ca02`, and final manifest `f5dec51459c53934d17963cbfd468a9daf06762e281e14f7f1571e20affb6b77`. Independent closed verification passed. The signed app, host and active registry now match `/Users/Dave/Library/Application Support/Physical Go/ActiveCaptures`, APFS Data UUID `989FC1DD-7626-4264-AA8B-9EC6A3AEFBC9`. The shared resolver matches the tested native bytes (`d404068b`). The previous signed app, host and registry backup are retained for guarded rollback; reactivating that predecessor requires its verified T9 volume. [Installed pair verification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/internal-active-storage-20261206/q17-internal-active-package-e4bd83917bd7c5d1e4ea07368341539ef295ca02/installed-verification.json>)

The seven-minute production-path offline replay retained **4,199/4,199 in-window originals, zero omissions**, all byte-identical. It passed 1,624 production readbacks, maximum post-decode age 0.65164 seconds, and complete internal native/host trace retention. All timed inputs and outputs were internal. The 40 GB grant, 2 GB reserve, 420-second window, 4,201 ceiling, 12 reservations and two encoders remain unchanged. Targeted resolver/build checks and 100 final host checks passed. All 194 compiler inputs and 170 resources match the incumbent. The qualification is synthetic/offline and does not establish live-camera timing. [Internal recorder qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/internal-active-storage-20261206/qualification/internal-recorder-r8kv09qf/qualification-passed.json>)

Game `eb39dc95`, seven stones, pending White 8 Q17, paused Black 6363.4477282078005 / White 54.51870345789939, reference, calibration and firmware `91d1f4c` are unchanged. Of the 25 protected paths, 20 stayed byte-identical and five match the exact planned app/launcher/selector/registry replacements. App and driver are closed, controller port is unowned, and no hardware was opened or firmware flashed. R8 remains the latest physical result (201 originals / one gap before controller opening). No fresh physical authorization or optical/OFF proof is claimed. [Preservation and space](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/internal-active-storage-20261206/root-final-preservation.json>)

Internal free space was 97.23 GB at Dave's requested remeasurement and is **85.93 GB** after retaining the 9.55 GB qualification recording and new installation, about 43.93 GB above the 42 GB admission requirement. T9 retains the verified 49.653 GB historical snapshot. Historical retirement and exact-path restore/replay qualification are complete; use [HistoricalCaptureAccess.md](HistoricalCaptureAccess.md) for missing older local media. The one specifically approved December 6 local Time Machine snapshot was removed; subsequent snapshots were left alone. No automatic archival/deletion worker is selected.

The closed internal qualification recording and run/traces were also copied to T9: 4,227 files / 9.566 GB, with independent source/destination SHA-256, complete inventory and original provenance. The verified archive is `/Volumes/T9/PhysicalGo/Captures/History/InternalQualification-20261207/2e3a4438-d80f-4663-8388-4067363bef6b`; its `recording` subdirectory supports review/replay. Local originals remain retained. [Archive verification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/internal-active-storage-20261206/qualification/published-archive-2e3a4438-d80f-4663-8388-4067363bef6b.json>)

PG-W03's internal storage implementation, offline qualification and installation are complete. Next prepare fresh installed-pair/PH-02 continuity and camera bindings before a separate physical baseline. PG-W12 runtime simplification remains after one recorded ON/OFF baseline; the cheaper-agent flowchart work is complete and retains the original R8 source pins. [R8 process flowcharts](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/process-flowchart-20261206/process-flowchart.md>)

Root acknowledges the contract as app/release and laser/analysis owner. T9 is the closed-session archive; active originals, journals, progress and fault archives now use the signed internal root. Host logs and bridge remain internal. Copy closed sessions to verified T9 with source/destination hashes and immutable provenance; an unavailable archive leaves the local recording intact. Do not delete local originals automatically.

---

# Historical checkpoint — December 7, 2026

Dave authorized preserving historical access and recovering local space. The verified T9 snapshot retains 19,323 files / 49.653 GB, including original path and link provenance. After fresh source/archive SHA-256 verification and real native replay/restore qualification, 9,469 older single-link media files (28.564 GB logical) were retired locally. Metadata, original directories, existing aliases, recent incidents and files with other hardlinks were retained. The resolver supports direct T9 review/simulation and verified restoration to exact original paths. Access tools and evidence also have a verified T9 backup. [Verified retirement](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/history-retirement-20261206/retirement-result.json>) · [Historical capture access](HistoricalCaptureAccess.md)

Dave separately approved removal of the December 6 23:10:41 local Time Machine restore point. Removal succeeded and its absence was verified; the new December 7 snapshot and macOS update snapshots were left alone. Following that removal and Dave's own cleanup, the December 7 measurement was **97.18 GB immediately free**, about 55.18 GB above the unchanged 40 GB grant plus 2 GB reserve. Logical cleanup totals are not a measurement of reclaimed blocks. [Space measurement](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/history-retirement-20261206/space-recheck-20261207.json>)

The internal-root candidate is implemented and signed, **not installed or physically validated**. Native `423b678d8d8d10ef8b2ad5b848746a4ede635427` / 0.311 build 312 retains all 194 application compiler inputs byte for byte; its build resolver corrects APFS Data-volume identification. The prepared root is `/Users/Dave/Library/Application Support/Physical Go/ActiveCaptures`, UUID `989FC1DD-7626-4264-AA8B-9EC6A3AEFBC9`. Host release preparation `1b9c5f5` passed 99 focused checks; exact signed tuple registration and bounded internal recorder qualification remain in progress. The installed native 0.310 build 311 / host `788f7f1` and active T9 registry remain selected.

All 25 protected files matched again on December 7. Game `eb39dc95`, seven stones, pending White 8 Q17, paused Black 6363.4477282078005 / White 54.51870345789939, calibration/reference and firmware `91d1f4c` remain preserved. No app, camera, controller or desktop screenshot was opened. R8 (201 saved originals / one gap, before controller opening) remains the latest physical result; its exact slow operation remains unresolved. [Fresh preservation check](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/history-retirement-20261206/protected-recheck-20261207.json>)

The cheaper-agent process map is complete: four source-linked diagrams cover wrappers, startup, recorder queues, independent safety loops and shutdown. It identifies duplicate preflights, the second unbounded accessibility probe, nested signal handlers and duplicate flush waits as review targets, not proven causes of R8. PG-W12 runtime simplification remains after one recorded ON/OFF baseline. [Process flowcharts](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/process-flowchart-20261206/process-flowchart.md>)

Next finish the bounded internal recorder workload and exact paired release verification before the guarded cutover and fresh physical preflight. Full-rate recording limits, game/clock authority and independent safety loops remain unchanged.

Root acknowledges this contract as app/release and laser/analysis owner. Existing T9 history remains the immutable review/simulation archive. New active recording uses the currently selected registry until the coordinated release is verified. Missing retired historical media must use the verified archive resolver or exact-path restoration described in [HistoricalCaptureAccess.md](HistoricalCaptureAccess.md); do not rewrite historical receipts or substitute symlinks. Cloud transfer and Drive changes remain deferred.

---

# Historical direction — December 6, 2026: internal active recording, T9 archive

Dave selected moving real-time recording data to internal storage to remove T9 from the active recorder path. The proposed new root is `/Users/Dave/Library/Application Support/Physical Go/ActiveCaptures`; it has not been created or activated. Existing T9 historical recordings stay in place. The current installed app and registry still select `/Volumes/T9/PhysicalGo/Captures` with UUID `77F3A7FC-474F-355F-AEBB-B6517A0681D2`. No source retirement, registry edit, migration or installation occurred in this checkpoint.

Root acknowledges the contract as app/release and laser/analysis owner for this selected preparation. Active originals, intent/journal/session/progress and live fault archives must all stay local; closed-session copies may be archived to verified T9 with content verification and original provenance. No automatic deletion or symlink substitution is selected. Internal free space is approximately 16.9 GB against the unchanged 42 GB requirement. The historical-space estimate is 34.7 GB potentially recoverable after archive compatibility and authorized retirement; APFS retained blocks may reduce actual free-space gain. [Selected local-storage contract](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/r8-offline-recorder-20261206/local-storage-contract.md>) [Historical space check](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/r8-offline-recorder-20261206/historical-space-check.md>)

The first sandboxed root query failed because DiskManagement was inaccessible. The authorized read-only retry resolved the configured T9 root successfully. Internal Data-volume metadata reports UUID `989FC1DD-7626-4264-AA8B-9EC6A3AEFBC9`; qualify the exact new path against Foundation and the resolver before signing. Older status below records completed T9 migration and remains authoritative for current installation until a coordinated successor is verified.

---

# Current status — December 6, 2026, verified T9 history and active T9 recording root

Dave approved new recordings at `/Volumes/T9/PhysicalGo/Captures` and requested consolidating the existing library there. Root acknowledges the capture contract as app/release and laser/analysis owner and coordinates all writers. Game, clocks, calibration and live bridge state stay outside this recording move. Cloud transfer and Drive changes remain deferred.

The verified T9 snapshot is published at `/Volumes/T9/PhysicalGo/Captures/History/20261206-from-internal` with 19,323 files and 49,653,246,103 payload bytes. Independent source and destination SHA-256 comparisons passed. Original paths and external link targets remain in place while legacy reader relocation is unqualified. Source retirement is deferred. [Archive verification receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/t9-migration-artifacts-20261206/archive-verification-receipt.json>) The archive includes regular copies of the nine linked recording directories with original path and link provenance. The checksum index SHA-256 is `a825bb74fa71fe71f2003736a91b454e7e4b8c97058e2bcdd5dce178eeb60c0a` and the verification receipt SHA-256 is `e6e6c56f93488dc6edb181e3f4ea976aab43a3c3f9bf890844b47410c0951851`. Archive audit `5733d5b` records completion. Keeping history outside the live quota keeps the 49.65 GB snapshot out of the new recorder allowance.

The host-only repair installed `788f7f195753c14d4ce0a358a9bf5364d82a6737`, final manifest `b76f53c22390ff18403888c05853d8df33b612adef82b8eea8438c233b5046f5`. Independent verification confirmed final binding with the existing signed native `69c7d908` / 0.310 build 311 and T9 root. The native app and registry inodes were preserved. Game `eb39dc95`, reference `abea0c`, seven accepted stones, pending White 8 Q17 and paused Black 6363.4477282078005 / White 54.51870345789939 remain preserved. App and driver were closed and port unowned at verification. Fresh r6 preflight and physical ON/OFF remain pending. [Install receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-t9-package-788f7f195753c14d4ce0a358a9bf5364d82a6737/transaction/install-receipt.json>) · [Independent installed verification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-t9-package-788f7f195753c14d4ce0a358a9bf5364d82a6737/installed-verification.json>) · [Post-install preservation](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-t9-package-788f7f195753c14d4ce0a358a9bf5364d82a6737/post-install-preservation.json>)

The actual T9 synthetic writer passed 21 checks and production Python decoded the stopped PNG bracket. Legacy readers still resolve the original absolute paths. Keep those paths and link targets while relocation remains unqualified and source retirement is deferred.

The installed T9 root remains active after r4. The live recorder stopped before controller admission with 97 original frames saved and one omission, with room under the 40 GB grant. The completed cutover and synthetic writer evidence are retained. The 12-slot write queue filled under live load. The idle T9 replay retained all 180 originals. PG-W03 selected two profile-scoped encoders and one ordered writer under the existing 12-original bound. The successor completed the actual-T9 concurrent-analysis run with 4,198 eligible offers and saves, zero omissions and fresh original readback. The verified successor now uses the same active T9 root. [Production throughput result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r4-writer-review/native-throughput-result.md>) [Throughput contract](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r4-writer-review/native-throughput-contract.md>) [Original r4 result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-visible-test-20261206-r4/attended/1796606651459743000/q17-visible-result.json>)

R5 reached the controller on the active T9 installation, then stopped on recorder loss. ExFAT rejected the `os.link` publication of the child shutdown receipt with Errno 45. Root verified closure and the unowned port independently. The original OFF and serial-close verification flags remain false. Selected response. Bind authoritative host logs, child OFF receipts and native/host latency traces to the existing internal `bridge.parent/LaserDriverLogs` root. Original camera PNGs and fault archives stay on T9. The actual volume refused the hard-link and exclusive-rename publication operations. Retain the existing atomic no-replace receipt writer and OFF predicate, and verify actual destination write/readback before controller admission. The new observer and root binding are implemented in the candidate. Historical bundles and installed native 0.310 remain unchanged. [Shutdown storage contract](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r5-live-review/shutdown-storage-contract.md>) The verified T9 archive and active recording root remain in place. [Original r5 result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-visible-test-20261206-r5/attended/1796609778441067000/q17-visible-result.json>) · [Launcher output](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-visible-test-20261206-r5/attended/1796609778441067000/driver-output.log>)

Matched replay retained 600/600 originals with internal traces, and the sustained separated run retained 4,198/4,198. All images passed byte comparison and host `aa3ad72` passed 128 focused checks. Host-only installation passed independent verification. Final host `788f7f1` is installed and independently verified with native 0.310 build 311. [Combined qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r5-live-review/qualified-result.json>) [Mixed-I/O qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r5-live-review/mixed-io-qualification.md>) · [Focused host qualification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r5-live-review/shutdown-storage-qualification.json>) The T9 capture registry and native app stay in place. [Matched short replay](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r5-live-review/mixed-short-replay.json>) PG-W13 defers the legacy fault-archive worker’s parent-creation fallback when the mounted volume is unavailable. The scoped successor preflight archive requires an existing destination. [Independent storage review](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r5-live-review/independent-storage-review.md>)

With the internal log split installed, r6 stopped during PH-01 after 68 saved originals and one omission, before the launcher. The successful offline mixed-I/O replay remains scoped to that workload. R6 did not exercise controller receipt publication. The R6 recorder stalled during a T9 USB reset and re-enumeration. Further live attempts are on hold while Dave is away. When he returns, inspect the T9 cable and port and follow up on USB client ownership to isolate the transport interruption before another ON/OFF baseline. Leave recorder queue and timeout policies at their existing settings. [Read-only transport inspection](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r6-live-review/transport-inspection.json>) [Native recorder diagnosis](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r6-live-review/native-recorder-diagnosis.md>) [Original r6 result](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-visible-test-20261206-r6/attended/1796611738950127000/q17-visible-result.json>) · [R6 closure checks](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-internal-log-visible-review-20261206-r6/system-closure-checks.json>)

[Migration audit](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/t9-migration/audit.md>) · [Bounded recording and closure contract](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/startup-lifecycle-20261206/review/q17-visible-preparation-20261206/r3-capacity-review/implementation-contract.md>) · [Current order](ImplementationRoadmap.md)

---

# Installation acknowledgement — December 4, 2026, 0.306

Root acknowledges this contract as release/analysis owner. Signed native0.306/build3076555a2d retains the current build resolver, and the installed-app check matches `/Users/Dave/SGFPlayerClean/PhysicalGo/Captures`. No capture migration, deletion, cloud transfer, symlink replacement or older-app installation occurred. Installation left app/camera/driver closed and game/calibration preserved. Receipt: `/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/admission-install/install-receipt.json`.

---

# Installation acknowledgement — December 4, 2026, 0.305

Root acknowledges the shared capture contract as release/analysis owner.
Installed signed native0.305/build306 (`66609a5`) retains the current resolver;
its capture directory matches `/Users/Dave/SGFPlayerClean/PhysicalGo/Captures`.
Installed-app check passed. No migration, deletion, cloud transfer, symlink
replacement, Google Drive restart or older-canonical-app installation occurred.
Installation did not launch the camera/app/driver or change game/calibration.
Receipt: `/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/milestone1-install/install-receipt.json`.

---

# Installation acknowledgement — December 3, 2026, 0.304

Physical Go0.304/build305 is installed from current combined native source d121fab
(tested source da9e15e has identical application inputs). Root acknowledges this
contract as release/analysis owner. The installed signed capture directory matches
the registry root /Users/Dave/SGFPlayerClean/PhysicalGo/Captures; installed-app check
passed. App/camera/driver are closed. No migration, recording deletion, cloud
transfer, symlink replacement, Google Drive restart or older-canonical-app install.
Evidence: /Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/validation/installation-verification.json.

---

# Installation acknowledgement — December 3, 2026

Physical Go0.303/build304 is installed from current native source e645a522.
Its signed capture directory still matches the active registry root
`/Users/Dave/SGFPlayerClean/PhysicalGo/Captures`; the installed-app check passed.
Root acknowledges the contract as release/analysis owner. The app and driver
remain closed. No migration, capture deletion, cloud transfer, symlink replacement
or Google Drive restart occurred. The resolver was retained in the current
release source; no older canonical app was installed. Prior history follows.
Evidence: `/Users/Dave/Documents/SGF PLayer/work/camera-pixel-reuse-20261203/installation-verification.json`.

---

# Installation acknowledgement — December 2, 2026

Physical Go0.302/build303 is now installed from the current release source
b83261d7d796331a1ea56a91a2cfeba36a76ce0b. Its signed PhysicalGoCaptureDirectory
matches the active registry root /Users/Dave/SGFPlayerClean/PhysicalGo/Captures.
The installed-app check passed. This supersedes the historical0.301 mismatch
below; it does not authorize any migration, deletion, upload or cloud transfer.

App/release owner (continuity_native_audit with root installation) acknowledges
this contract and integrated/tested the resolver in the current release. Its
native recording/diagnostic/sample writers use the signed bundle setting; the
app is closed, so none is active. Laser/analysis owner (root with host reviewers)
also acknowledges the contract: only pinned historical JSON was read/copied for
startup provenance; existing captures and their paths are preserved. The host
trial logs retain the already-shared local destination. The registry is unchanged.
No capture images were moved or deleted, no Google Drive was restarted, and no
new camera session or disposable capture write/read test was performed.

Starting native diagnostic recordings may invoke existing archive rotation;
installation did not start them or grant permission to clean existing archives.
Cloud storage/cache work and a data migration remain unstarted and subject to
the original contract below. Source/build integration and installed-path matching
are complete; any future migration still needs its own coordinated plan.

Evidence: /Users/Dave/Documents/SGF PLayer/work/game-position-install-20261202/install-receipt.json

---

# Capture storage contract

Status: preparation only, December 1, 2026. Dave identified
`/Users/Dave/SGFPlayerClean/PhysicalGo/Captures` as the data to eventually store
in Google Drive. He explicitly requires application and agent coordination before
moving anything. No capture has been moved, deleted, uploaded or redirected by
this preparation. Google Drive desktop need not be running for these checks.

## One shared location

The machine-local registry is:

`~/Library/Application Support/Physical Go/capture-storage.json`

Its `active_root` remains `/Users/Dave/SGFPlayerClean/PhysicalGo/Captures`.
`planned_cloud_folder` is a proposal, not an active filesystem location or a
verified Drive folder. Do not switch it on merely because this document exists.

All agents working on captures must read this contract and query the shared path:

```sh
python3 -B /Users/Dave/SGFPlayerClean/PhysicalGo/scripts/capture_storage.py --root
python3 -B /Users/Dave/SGFPlayerClean/PhysicalGo/scripts/capture_storage.py --check-installed
```

The commands inspect configuration and directory metadata only. They do not scan
or open image contents, create capture directories, or trigger a cloud transfer.
The second command exits 2 when the installed app is missing, points elsewhere,
or the configured root is missing. An error is a migration blocker, not permission
to patch or replace the installed app.

`scripts.capture_storage.capture_root()` is the resolver for Python tools and
future builds. A missing registry preserves checkout-local behavior on other
machines. An invalid existing registry fails explicitly instead of silently
choosing another destination. Explicit audit CLI paths still permit reviewing
historical recordings in other worktrees; do not relabel their provenance.

## Consumer inventory and rollout

| Consumer | Location behavior | Preparation status |
| --- | --- | --- |
| Future app builds from this checkout | `build.py` resolves the registry into signed `PhysicalGoCaptureDirectory` | Wired in source; not built or installed |
| Camera recordings and sample save dialog | Swift `CaptureFolders` reads that Info.plist key; derives `Diagnostics` and `Samples` | Existing implementation; no Swift behavior changed |
| Archive browser / recording controls | Uses `CaptureFolders` and explicit historical roots | Keep historical recordings discoverable |
| `recorded_data_audit.py` | Shared root by default; explicit `--captures` remains supported | Wired in source |
| `confidence_audit.py` | Shared root plus `Diagnostics`; explicit `--archives` remains supported | Wired in source |
| Other replay/analysis tools | Caller-supplied paths and historical receipts | Resolve new input paths through the registry; preserve historical paths |
| Agents in app, laser and worktree projects | AGENTS entry points link to this contract | Published; live receipt/acknowledgement not established |

The inspected installed app is 0.301/build302. Its Info.plist points to
`/Users/Dave/SGFPlayerClean-worktrees/a12-release-0301-20261201/PhysicalGo/Captures`,
which did not exist at inspection. This differs from the requested shared root.
Do not claim the running app already uses the registry. Older worktrees also
retain old build scripts until the owner incorporates this change. The canonical
checkout's runtime is older than the installed app: never install it just to pick
up this storage preparation. Incorporate the resolver/build change into the
current reviewed release, preserve signing/provenance, then rerun the check.

Saved games, clocks, calibration, move evidence and the live camera/laser broker
have separate storage. This contract does not relocate them. Never put the live
camera/laser exchange on a cloud-backed path or introduce network latency into
its timing checks.

## Before any migration

1. The application/release owner and laser/analysis owner acknowledge this contract
   in the shared coordination records and enumerate their active readers/writers.
   A posted handoff alone is not an acknowledgement. No live-chat messaging tool
   was available in the preparation chat.
2. Integrate and test the storage change in the current release source. Verify the
   installed app's path and test a disposable write/read/replay without touching
   historical capture data or changing the current game/hardware state.
3. Choose and verify the actual Google Drive account/folder and upload method.
   A Drive streaming folder still needs local space for creation and reads; it
   does not provide a hard cache limit. The intended cloud library needs verified
   uploads, retrieval on demand, bounded local working storage, and backpressure
   when offline or when the reserve is reached. This is not implemented yet.
4. Agree the local cache size/reserve and handle active recordings, pinned/KEEP
   evidence, relative frame references, timestamps and offline failures. Preserve
   all image bytes and provenance; use hashes to verify completed uploads before
   considering local eviction. Do not hash or read the entire corpus just to check
   configuration; that would download any future cloud-only files.
5. Obtain Dave's explicit go-ahead for the concrete migration. Inventory/copy/verify
   first; retain a rollback path and compatibility for old references. No bulk
   moves, deletions, symlink replacements or background transfers are authorized
   by this preparation request.

## Current acknowledgement ledger

- Storage preparation: published in the canonical app instructions, agent guide,
  integration checklist, continuation handoff, laser instructions/shared outgoing
  handoff, and the app/laser worktree-parent instructions.
- Application/release owner: pending acknowledgement and release integration.
- Laser/analysis owner: pending acknowledgement.
- Installed app path check: mismatch; migration remains blocked.
- Cloud storage/cache implementation and data migration: not started.

## Preparation validation

Six isolated storage tests passed: shared location across checkouts, missing-config
fallback without creation, invalid-config refusal, installed-app mismatch without
modification, existing aliases, and read-only CLI/error status. Eight build/CLI
tests passed; the aggregate build checks now include the storage tests. Both audit
tools and the build CLI load from an unrelated working directory. The real
installed-app preflight intentionally reports exit 2 for the mismatch above.
No full application build, installation, cloud transfer or capture replay was run.
