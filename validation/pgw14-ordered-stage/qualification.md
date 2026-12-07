# PG-W14 native ordered-move qualification

## Installed source correspondence

The installed app is Physical Go 0.311 build 312. Its Info.plist, executable, and embedded source hashes match the signed native build receipt for `423b678d8d8d10ef8b2ad5b848746a4ede635427`. The closed-pair verification pins host `d726c387f78890535fd1ce5f459bcb6378538ecb` to that native commit. The installed plist does not enable deferred stone locations. All 68 production Swift files in this test closure match the installed build inventory byte for byte. Seven directly involved game, history, clock, storage, and review files also match the older native commit `157311792a0c763b00c6016c6d0d0c33ce2c2ecc`. [Installed native build receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/internal-active-storage-20261206/native-build-result.json>) · [Closed-pair verification](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/q17-internal-active-package-d726c387f78890535fd1ce5f459bcb6378538ecb/installed-verification.json>)

## Ordered stages and clocks

The original focused run passed **92 checks** in **63.268 seconds**, comprising 15 existing timing checks and 77 new checks. [Independent review of that checkpoint](independent-review.md)

- `GameRecorder.consume` retains three directly observed turns and their original clock presses while the first location is ambiguous. Approval writes the three SGF moves in order and preserves each press time and balance. A legal reordering and a duplicate approval leave the recorded state intact.
- A two-ply sequence where the second move captures the first commits together when both stages are directly observed. A clear first stage remains usable when an ordinary hand interruption occurs between stages. Capture removal confidence of exactly 0.95 qualifies. Confidence of 0.949 leaves the sequence pending for review.
- A final board alone reaches the multi-move order guard and remains in review without appending SGF moves or creating clock presses. Future, duplicate, and decreasing capture timestamps fail intake. Clocks stop at the last reliable view and receive no increments for unseen turns.
- Direct evidence permits uncertainty over an unchanged occupied intersection and refuses uncertainty on an empty intersection that could conceal an extra move. The resume and rebase boundaries discard prior stage evidence. Each matched capture must be strictly newer than the previous stage and the retained floor.
- Shutdown and reopen preserve the SGF move order, recovery and timing provenance, reviewed clock snapshots and estimates, unreviewed clock holds, and the supported `C`, `BL`, `WL`, `OB`, and `OW` properties on the accepted prefix. The round-trip uses a synthetic prior recording with the supported false-detection correction comment and documented clock provenance. The exact 0.156 recording and arbitrary root comments were outside this check.

Commit `ceb318429fe37d73167642bb0f7af0a17153deed` describes certifying observed stages **across** hand gaps. Ordinary hand entry invokes the existing selective shadow discount. `retainedForResume` and `rebase` advance `directStageFloor`. The older reconciliation wording treated all pre-hand frames as stale and should reflect these distinct boundaries. The installed source and change history both retain the ordinary hand-gap behavior.

## Independent boundary follow-up

The follow-up passed **110 checks** in **63.526 seconds**, comprising 15 existing timing checks and 95 post-hand and clock checks. The same 68 production compiler inputs match the installed inventory. [Follow-up receipt](boundary-followup.json)

### Recorder intake age

Recorder intake rejects a strictly newer frame at exactly 1.5 seconds of age and accepts a strictly newer frame inside that boundary at the same processing time. Both frames use the same occupancy and hand state. The age predicate runs inside `GameRecorder.consume` before admission to observation history.

### Rebase floor

Rebasing retains the two-ply suffix and drops the old stage witnesses. The suffix qualifies when captured again strictly above the rebase floor. With the same sequence, captures below or exactly at the floor fail to certify it.

### Hand-entry shadow discount

Ordinary hand entry can discount a 0.96 black reading when two established occupied points in the same image were uncertain. The recorder preserves the original readings and marks the suspect stone uncertain in their interpreted views. Those stage readings no longer certify the capture. The clean comparison uses the same 0.96 stone confidence.

## Build and evidence scope

The focused entry point is `python3 -B PhysicalGo/build.py --live-issue-timing-test`. It uses the existing recorder source group and the review-presentation state object. Qualification compiled Swift 6.2.4 in Swift 5 language mode for arm64 macOS 14 with `-Onone`, a single compiler job, and an isolated module cache. Each invocation had a 540-second process-group limit. The headless tests use the exact production source contents, synthetic observations, and temporary SGF and state files. [Machine-readable receipts](qualification.json)

## Existing persistence regression

`python3 -B PhysicalGo/build.py --persistence-test` passed all **30 checks** in **62.996 seconds**. Its 67 production Swift files match the signed native build inventory. It exercises pending history after stop and reopen, save retry, and preservation of unreadable sidecars.

## Earlier attempts

The December 5 sandbox cache denial and 180-second timeout remain unexecuted test attempts. The headless baseline passed 15 existing checks in 80.367 seconds. The first expanded run passed 44 added checks in 63.179 seconds. A later fixture guessed that the final-board-only hold populated `timingNote`. The run failed that assertion. The hold's explanation is persisted as `automaticPause`, and the final test checks that exact reason and its round-trip. The capture and SGF-prefix assertions passed in that run. [December 5 compile receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/pgw14-native-qualification/validation/pgw14-live-position-issues/qualification-receipt.md>)

## Roadmap reconciliation

Close the PG-W14 offline verification gap for ordered native stages, timestamp and confidence refusals, and the checked SGF and clock boundaries. Keep the broader PG-W14 historical reconciliation and participant-dependent PG-W03 and PG-W05 physical validation open. PLAY-01 records ordered acceptance and refusal with the supported clock boundary. PLAY-02 records the synthetic evidence confidence, hand, and capture controls. PLAY-03 records the checked SGF and timing round-trip. TEST-01 records the targeted headless build and exact installed source correspondence.
