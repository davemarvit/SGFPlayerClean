# Current authorization — December 6, 2026, T9 recording storage

Dave selected **“Use T9 for new recordings”** at `/Volumes/T9/PhysicalGo/Captures`, then requested moving the existing recordings there so the library is together. This supersedes the historical preparation-only restriction below for this local T9 work. It does not authorize cloud transfer, Drive restart, unverified deletion or changing game/clock/calibration storage.

Root acknowledges this contract as the application/release and laser/analysis owner and coordinates all writers. The app and controller are closed. The active registry and installed 0.308 signed app still name `/Users/Dave/SGFPlayerClean/PhysicalGo/Captures`; neither has switched yet. Incorporate the resolver into the current successor source, qualify the recording budget and installed path, and verify the T9 volume identity before activation. Never install the older canonical app to change a path.

Target T9 is a mounted 4 TB USB SSD, ExFAT, volume UUID `77F3A7FC-474F-355F-AEBB-B6517A0681D2`, with about 3.5 TB free at inspection. The inventoried library contains about 49.65 GB across 19,323 files including nine linked historical recording directories. Preserve the link provenance while making regular verified copies on ExFAT. The proposed historical snapshot is `/Volumes/T9/PhysicalGo/Captures/History/20261206-from-internal`; future recordings use the normal children of the shared T9 root. Keeping history outside the ordinary diagnostic quota prevents protected archives from consuming the new recording allowance.

Copy into a unique staging directory on T9, independently verify every destination byte hash and source stability, preserve metadata/provenance in a manifest, then publish the historical snapshot. Keep original files and external link targets until historical readback and active pinned references are qualified. Existing absolute source paths remain provenance; replacing the old root with a symlink is incompatible with current canonical-path checks and is not the migration mechanism. No original is removed before verified-copy and reader compatibility checks. Root retains ownership of source retirement and installed-root cutover.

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
