## December 16 — Internal writer replay cleanup

Dave then authorized removal of redundant local copies. Removed 4,199 generated December 7 replay PNGs (9.554 GB) after complete T9 comparison and independent APFS reconstruction from 29 retained inputs. All camera originals remain local. The immediate free-space reading stayed at 102.2 GB with a pre-cleanup snapshot present. [Replay cleanup](</Users/Dave/Documents/SGF PLayer/work/storage-recovery-20261216/local-cleanup/Result.md>)

Use the catalog ID `2e3a4438-d80f-4663-8388-4067363bef6b` for the complete recording on T9. The local journal remains for timing and offline reconstruction. Preserve its 29 inputs and recorded frame map. Retain unique recordings while independent backup coverage remains unresolved. [Operator guide](</Users/Dave/Documents/SGF PLayer/work/storage-recovery-20261216/Guide.md>)

## December 16 — Shared lookup and verified R15 and R20 copies

Use the local catalog in `~/Library/Application Support/Physical Go Storage` to search by original path, session, move, date or build. Run `python3 -B storage.py find R15` in the operator guide directory. Resolve a specific version with its exact ID. Use `--archive` to verify and read its T9 copy. The catalog also indexes the earlier helpers below. Archived release entries provide restoration instructions. Never use historical evidence as live input.

Both runs and their companion material passed file verification. Both journals passed the production reader on T9 and after isolated APFS restore. All originals remain on the Mac. The local index rebuilt with 19 records. The T9 snapshot shares the same disk as the payloads. Independent backup coverage remains unverified.

[Operator guide](</Users/Dave/Documents/SGF PLayer/work/storage-recovery-20261216/Guide.md>) · [Evidence and limitations](</Users/Dave/Documents/SGF PLayer/work/storage-recovery-20261216/Result.md>)

## December 7 — verified closed trials R9–R12

Additional copies are available below `/Volumes/T9/PhysicalGo/Captures/History/ClosedTrials-20261207`. Each `rN-<run UUID>` directory retains `recording`, original bundle/review material, an index of original absolute paths, and its verification receipt. R9/R10/R11 also retain their host logs; R12 never opened its controller. The complete catalog and production-reader check are in [the readback summary](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-contract-artifacts-20261207/closed-trial-archives/summary.json>).

These copies contain 4,556 originals and 4,871 files, totaling 10,683,067,449 bytes. Read historical media from the `recording` child using its original session identity and original journal times. A successful historical read does not create current camera/control authority. All local originals remain; these new copies require no restore or path replacement. The existing retirement/restore catalog below continues to own older media.

# Historical recording access

The verified history snapshot lives at `/Volumes/T9/PhysicalGo/Captures/History/20261206-from-internal/recordings`. It preserves all original image bytes, journals, session metadata, reference images, gray anchors and relative paths. Original path, link, hardlink and timestamp provenance is pinned in the checksum index; old receipts have not been rewritten.

The helper is:

`/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/history-retirement-20261206/tools/archive_access.py`

## Review or simulate directly from T9

Use `resolve` with the original recording directory or a file path. It verifies the mounted T9 identity, the pinned index and the selected archive contents, and returns `archive_path`. Pass that canonical T9 directory to the existing replay tool or use it for review.

```sh
python3 -B '/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/history-retirement-20261206/tools/archive_access.py' resolve '/original/recording/directory'
```

`list` accepts an original recording directory and lists its mapping without opening images. `verify-entry` checks one original file. Both original capture aliases and their original resolved workspace paths are recognized. The tool refuses a missing/wrong volume, a changed index/file, symlink redirection or paths not in this archive.

## Legacy simulation that pins an original absolute path

Restore the needed file or recording subtree first:

```sh
python3 -B '/Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/history-retirement-20261206/tools/archive_access.py' restore '/original/recording/directory'
```

This restores regular files to their exact original canonical paths and checks every byte before publication. Existing matching files are reused; different files are never overwritten. No symlink substitution is used. Restored mode and modification time match the index, with any unavailable extended metadata reported. Original source creation time/inode are provenance in the index, not claims about the new filesystem object.

The default restore reserve leaves 42 GB free for the current full-rate recorder. An explicitly selected `--reserve-gb N` may reduce that reserve to at least 2 GB for a bounded offline analysis; it does not authorize starting a full-rate session below its 42 GB admission requirement. Restore only the recording needed for that analysis. T9 being disconnected is an access error, never permission to manufacture an empty history path or remove a local copy.

## Scope and evidence

Recent `Incidents`, `MinimalFeedbackTrial`, ancillary screenshots, metadata/code and files with other hardlinks remain local. Selected older single-link media may be restored on demand. All original directories and existing historical alias relationships remain. The verified 0.311 paired release now records active data on the internal ActiveCaptures root. T9 retains closed historical recordings.

The source/archive comparison covers every selected retirement file. `replay-comparison.json` proves actual native replay equality at the original, historical alias and archive paths. `hydration-qualification.json` proves real restore/rerun/idempotence plus unchanged native replay for canonical captures and both external linked recording groups. `retirement-result.json`, when present, is the completed retirement receipt; its absence means completion has not been recorded.

No cloud copy, app/camera/controller launch, calibration change or game/clock change is involved. Keep this guide, the pinned checksum index and the access helper together for future work.

## Durable backup

The verified helper, pinned index and qualification evidence are also stored at `/Volumes/T9/PhysicalGo/Captures/History/AccessTools-20261206`. Its `COMPLETE.json` records the backup. The helper there supports the same commands; use the local copy above while available.

## December 7 internal qualification archive

The closed internal qualification recording and run/traces were also copied to T9: 4,227 files / 9.566 GB, with independent source/destination SHA-256, complete inventory and original provenance. The verified archive is `/Volumes/T9/PhysicalGo/Captures/History/InternalQualification-20261207/2e3a4438-d80f-4663-8388-4067363bef6b`; its `recording` subdirectory supports review/replay. Local originals remain retained. [Archive verification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/internal-active-storage-20261206/qualification/published-archive-2e3a4438-d80f-4663-8388-4067363bef6b.json>)

This new archive has its own index and receipt. The older historical access helper applies only to its pinned December 6 snapshot; use the explicit new archive recording path for this qualification.
