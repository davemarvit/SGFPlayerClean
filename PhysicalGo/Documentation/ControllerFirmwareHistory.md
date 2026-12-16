# Physical Go controller firmware history

## December 14 — C3 and C2 accepted, Black B3 placed and awaiting recognition

**Paused after White 78 C2. Black 79 B3 is on the board and saved, with camera acceptance pending. Leave all stones in place and hold White 80.** [White C2 and Black B3](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c2-continue-1/Result.md>) · [B3 edge investigation](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c2-continue/Result.md>)

Installed host 379ac2b with the split dot fix. Native 329 and controller 8b3fa36 v44 unchanged. Both sessions closed with verified full OFF, released ports and no new controller fault. No reset due. Neither split-center nor powered one-count recovery was observed. [Installation and Black C3](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c3-core-1/Result.md>)

## December 14 — Motor startup succeeded, camera reported competing spots at C3

**Paused after White 76 D2. Black 77 C3 saved and unplaced. Keep C3 empty, D3 and E3 in place and hold White 78.** Host and controller 8b3fa36 installed. Native 329 unchanged. Healthy full OFF verified. No reset due. [C3 and F7 camera replay and motor installation](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c3-powered-1/Result.md>)

After the confirmed reset, motor 1 recovered from one position retry before engagement. No retries dropped or new controller fault. The new powered recovery and nudge remain physically untested. The previous ten retries and first fault are preserved.

## December 14 — One-count recovery after ordinary engagement passed offline

**Paused after White 76 D2. Black 77 C3 saved and unplaced. Keep C3 empty, D3 and E3 in place and hold White 78.** Candidate 8b3fa36 built and tested offline only. Installed host and controller a2eb9d3 and native 329 unchanged. [Ordinary engagement, sensitivity history and offline tests](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c3-powered/Result.md>)

The [motor 1 E stop](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c3-window-1/Result.md>) remains latched after verified full OFF. No reset. After ordinary engagement and exhausted settling, 8b3fa36 requires three fresh, identical powered goal readings within the same measured adjacent pair. An adjacent goal needs direct position support. If the verified hold still fails to settle, one measured correction within that pair is allowed. Log J, H, N and Q and preserve the first refusal. Require the exact final hold.

## December 14 — One-count recovery installed, motor 1 stopped after ordinary engagement

**Paused after White 76 D2. Black 77 C3 saved and unplaced. Keep C3 empty, D3 and E3 in place and hold White 78.** Host and controller a2eb9d3 installed. Native build 329 unchanged. Full OFF verified. Motor 1 fault latched. [Installed one-count fix and post-engagement replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c3-window-1/Result.md>)

Four P retries followed by ordinary engagement. Motor 1 then read 1691 for 1692 at E. Five extra T checks ended with settle_p, position 1691, speed zero. Only one powered goal read. The new one-count path and nudge did not run. All ten retries, first fault and refusal preserved. No further reset.

## December 14 — Controlled one-count engagement and automatic correction passed offline

**Paused after White 76 D2. Black 77 C3 saved and unplaced. Keep C3 empty, D3 and E3 in place and hold White 78.** Candidate a2eb9d3 built and tested offline only. Installed host and controller 75ae752 and native 329 unchanged. [One-count engagement and correction tests](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c3-window/Result.md>)

The [motor 1 stop](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c3-settle-1/Result.md>) remains latched after verified full OFF. No reset. The released goal of 1691 returned 1692 after five goal and two position retries. The candidate checks three fresh observations inside a fixed pair before dark engagement. After engagement it verifies the powered goal and allows one automatic correction to the other endpoint only if four observations fail to show two consecutive matching positions. Exact final goal and recovered position required. The later obsolete renewal warning is separate.

## December 14 — Paired 75ae752 installed, motor 1 exhausted released retries at C3

**Paused after White 76 D2. Black 77 C3 saved and unplaced. Keep C3 empty, D3 and E3 in place and hold White 78.** Host and controller v44 75ae752 installed, native build 329 unchanged. Full OFF verified, fault latched. Dave chose offline investigation. [Motor 1 released retry limit and offline replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c3-settle-1/Result.md>)

Motor 1 stopped before torque at P on a goal of 1691 with 1692 returned. All seven retries retained. Five P or V goal retries spent the shared allowance, two S position changes restarted separately. REFUSE reported budget. Earlier E recovery remains physically untested. The obsolete renewal warning followed the raw P fault by 9.475 ms. No reset since this stop.

## December 14 — Fresh motor settling checks and refusal evidence passed offline

**Paused after White 76 D2. Black 77 C3 saved and unplaced. Keep C3 empty, D3 and E3 in place and hold White 78.** Paired candidate 75ae752 built and tested offline only. Installed host b14fb7e, v44 controller 969abc8 and native build 329 unchanged. [Motor 1 settling tests and refusal records](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c3-settle/Result.md>)

The [motor 1 stop](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c3-resume-2/Result.md>) remains latched after verified full OFF. No reset. For a small post-engagement goal discrepancy, the candidate allows up to five extra direct two-motor checks per motor under the existing deadline. A transient must return to the original position with two consecutive quiet samples. Exact goal verification remains required. Ordered RETRY rows include settling checks. REFUSE preserves the direct readings and reason alongside the original fault.

## December 14 — Motor 1 stopped again before the C3 cue

**Paused after White 76 D2. Black 77 C3 saved and unplaced. Leave C3 empty, D3 and E3 in place and hold White 78.** Host b14fb7e including 7d2f387 installed with native build 329 and v44 firmware 969abc8 unchanged. Full OFF verified with the first fault preserved and latched. Dave chose offline investigation. [Motor 1 recurrence and offline reproduction](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c3-resume-2/Result.md>)

After engagement motor 1 goal register 116 returned 1691 for 1692, the same E packet as c3-contrast-1. No retry records. In 35 simulations only an initial direct position offset or excess speed reproduced the observed partial GT1, E and missing diagnostics together. The actual decision sample is absent. No reset. White elapsed increased 20.829 s across both attempts. Black unchanged.

## December 14 — Motor 2 recovered and the C3 cue was interrupted

**Paused after White 76 D2. Black 77 C3 is saved and unplaced. Keep C3 empty, D3 and E3 in place and hold White 78.** Host and v44 firmware 969abc8 installed with native build 329 unchanged. Healthy full OFF confirmed, both ports released. [Attended C3 and restart replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c3-prime-1/Result.md>)

After Dave’s power cycle, 183 packaged tests passed and paired installation was verified. Motor 2 recovered before engagement from three position discrepancies followed by three consecutive one-count goal discrepancies. All [six retries](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c3-prime-1/motor-retries.json>) were logged. No new controller fault. Two- and three-count recovery and recovery under torque remain offline evidence.

## December 14 — Released motor retries and ordered diagnostics verified offline

**Paused after White 76 D2. Black 77 C3 is saved and unplaced. Keep C3 empty and D3 and E3 in place. Wait on White 78.** Host and v44 controller 6778258 remain installed with native build 329. Paired candidate 969abc8 is compiled and tested offline only. [Motor 2 retry design and evidence](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c3-prime/Result.md>)

The [last attended fault](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c3-engage-1/Result.md>) was a released motor 2 goal of 2353 for 2352. [All 22 preserved hashes](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c3-prime/verify-fault.log>) match. Full OFF was verified with a latched fault and both ports free. No subsequent reset. Two offline builds produced identical 40,100-byte images. [Build receipt](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c3-prime/build-tools/969abc8a4d32a310fa001406ac0f39af0f784f52/firmware-build-receipt.json>). No installation or game change.

At cold startup the [candidate firmware](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/host/Firmware/AimControl/AimControl.ino>) can remeasure and retry either released goal check up to five times for one to three counts in either direction. A verified release after engagement starts a fresh budget with the original position fixed. Require two exact goal reads, a matching final position and acceptable speed before engagement. Preserve the original deadline, quiet hold and exact checks after engagement. [Host evidence](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/host/Firmware/bridge_serial_evidence.py>) retains ordered RETRY records alongside the first refusal. All five simulated paths matching the old packet recovered with fresh exact replies. Persistence still stopped. Physical recovery and C3 guidance remain unverified.

## December 14 — Paired 6778258 installed, C3 paused on a motor 2 goal mismatch

**Paused for offline investigation at Dave’s request. White 76 D2 is verified. Black 77 C3 remains saved and unplaced. Keep C3 empty, D3 and E3 in place and hold White 78.** Host and controller v44 6778258 are installed with native build 329. No placement cue. [Motor 2 evidence and offline investigation](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c3-engage-1/Result.md>)

The [paired release](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c3-engage/release/transaction/paired-install-receipt.json>) passed 182 package checks. [Upload receipt](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c3-engage/release/transaction/candidate-flash/receipt.json>) verifies 39,440 bytes, SHA-256 66dfe3599d7633c3fef32e85a31d25dbe456b235e85395bb9e6db6434605661f and healthy OFF. [Rollback to f9d2dba](</Users/dave/Library/Application Support/Physical Go/Firmware Backups/2026-12-14-v44-f9d2dba/archive.json>). On cold start 16 motor 2 returned goal 2353 for 2352 while released. [First packet](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c3-engage-1/first-readback.json>) and [shutdown evidence](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c3-engage-1/first-fault/SHA256SUMS>) preserved. [Full OFF](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c3-engage-1/closed.json>) confirmed with fault latched, both ports free. No reset since that fault.

All 361 intersections agreed in both comparisons. Resume needed a fresh alignment retry. No first light or click. The installed post-engagement recovery and C3 steering remain unverified physically. Motor 2 reported torque off in all six final samples. A successful prior start had the same one-count position variation. Eighteen offline cases favor exhaustion of the two shared released retries. A failed prime after release for recapture can produce the same packet. Earlier attempts were not logged. The physical cause is open.

## December 14 — Paired f9d2dba installed, Black 67 E3 on the board and pending

**Paused after White 66 H8 was accepted. Black 67 E3 is physically present and pending camera acceptance. Do not add another stone, recenter E3 or start White 68.** App closed. Healthy full OFF, ports released, no cleanup or reset. Host and v44 firmware f9d2dba installed with native 0.325 build 326. [Paired installation](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/f7-controller/release/Installation.md>) · [White H8 and Black E3](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/white66-1/Result.md>)

Installed v44, 38,528 bytes, SHA-256 5fc58adcc8735040828d93bd20ba85ae8d604f8f0fc76086611f752a106d29fd. The 38,232-byte 5b1cb25 rollback remains archived. [Paired installation](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/f7-controller/release/Installation.md>)

Both cold motor starts reached monitored hold. No write_readback or physical fault reset. The intermittent cause remains open. All four shutdown packets were retained. Preserve the first mismatch before any reset on recurrence. [Four-run audit](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/e3-confirm-2/closed-audit.json>)

## December 14 — F7 paired update staged, awaiting attendance

**White 66 paused after Black 65 F7. Dave is away and requested preparation only.** The app is closed. Host f447cc6, native 326 and firmware v44 5b1cb25 remain installed. Candidate f9d2dba is staged and inactive. [Preparation and verification](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/f7-controller/release/Preparation.md>)

All 180 focused checks passed on the staged package. The audit verified 3,760 files, 38 protected paths and the unchanged save. The independent rollback copy contains 13 verified files. No serial connection, upload, activation, camera session or Resume. Both ports were free. [Packaged tests](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/f7-controller/qualification/packaged.json>) · [Rollback archive](</Users/Dave/Library/Application Support/Physical Go/Firmware Backups/2026-12-14-v44-5b1cb25/archive.json>)

The installed 38,232-byte image remains available separately. The 38,528-byte candidate has no device receipt yet.

## December 14, 2026 · F7 paired candidate built offline

**White 66 paused after Black 65 F7.** No pending placement, cleanup or reset. Last shutdown verified healthy full OFF and both ports released. Installed host f447cc6, native build 326 and firmware v44 5b1cb25 remain unchanged. **Candidate f9d2dba is offline only.** [F7 diagnosis and tests](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/f7-controller/Result.md>)

[AimControl](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/host/Firmware/AimControl/AimControl.ino>) and host `f9d2dba76edb9d2a0e95780c62f246238830e205` produced a reproducible v44 image of 38,528 bytes with SHA-256 `5fc58adcc8735040828d93bd20ba85ae8d604f8f0fc76086611f752a106d29fd`. [Paired build receipt](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/f7-controller/build-tools/f9d2dba76edb9d2a0e95780c62f246238830e205/firmware-build-receipt.json>) verifies the installed 38,232-byte predecessor and rollback inputs from disk. No upload or device check. The previous independent backup remains in place.

A partial thermal report could hide the register values on shutdown. F7 most closely matches the first goal check after motor 1 engaged. The exact discrepancy and physical cause remain unknown. The candidate rechecks goal and position while released, requires exact alignment and carries the first terminal mismatch in the error itself. Any energized mismatch still stops and latches. An early camera standby now tells native to request recovery before the 1.5-second window expires. [Host and native replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/f7-controller/wire-final.log>)

## December 13, 2026 · J3 recovery installed

Dave requested a preserved copy of the old firmware. Before changing the controller, the verified previous binary, source, receipts, checksum list and previous launcher and selector were saved in [the independent backup folder](</Users/Dave/Library/Application Support/Physical Go/Firmware Backups/2026-12-13-v44-d6a929a>). The previous binary is [Preserved v44 binary](</Users/Dave/Library/Application Support/Physical Go/Firmware Backups/2026-12-13-v44-d6a929a/AimControl.ino.bin>).

The controller and host now use source `5b1cb254311c025502eab13672e73ab460864e75` with native 0.325 build 326. The 38,232-byte image has SHA-256 `31fac376bf44cd6ebce1e3b5150deb59fa91ead907b069aef8f170a1351d149a`. The controller verified its checksum and returned healthy full OFF after reset. Both serial ports were released. No motion or light was requested. Attended play validation remains pending.

[Controller upload](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/j3-recovery/release/transaction/candidate-flash/receipt.json>) · [Paired installation](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/j3-recovery/release/transaction/paired-install-receipt.json>) · [Testing and installation](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/j3-recovery/Result.md>)

The recovery change retries a transient one-count discrepancy before torque, compares the last settling sample with the same one-count range as the rest of the dwell, and skips an optional one-count AI correction when its effect would be too small to measure reliably.


## December 13, 2026 · Before the J3 recovery update

The OpenRB-150 controller uses AimControl v44. The host and replacement firmware both keep the v44 protocol. Use the binary hash and upload receipt to identify an image.

The previous firmware has a dedicated local backup in [Firmware Backups](</Users/Dave/Library/Application Support/Physical Go/Firmware Backups/2026-12-13-v44-d6a929a>). Keep this folder and the previous package during cleanup or migration. The binary was copied before upload from the verified installation package and matched the original build byte for byte.

- [Preserved v44 binary](</Users/Dave/Library/Application Support/Physical Go/Firmware Backups/2026-12-13-v44-d6a929a/AimControl.ino.bin>) is 38,068 bytes from source `d6a929ab0142890f46c80b4691b9b43d76e3da1f`.
- Its SHA-256 is `1bb4faaccc119bd7592325096f36377d56e503c1373409610d9be5c09ed4ccd9`.
- [Source sketch](</Users/Dave/Library/Application Support/Physical Go/Firmware Backups/2026-12-13-v44-d6a929a/AimControl>) · [Build receipt](</Users/Dave/Library/Application Support/Physical Go/Firmware Backups/2026-12-13-v44-d6a929a/firmware-build-receipt.json>) · [Previous upload receipt](</Users/Dave/Library/Application Support/Physical Go/Firmware Backups/2026-12-13-v44-d6a929a/firmware-install-receipt.json>) · [File checksums](</Users/Dave/Library/Application Support/Physical Go/Firmware Backups/2026-12-13-v44-d6a929a/SHA256SUMS>)
- The [old selector](</Users/Dave/Library/Application Support/Physical Go/Firmware Backups/2026-12-13-v44-d6a929a/selector-before.json>) identifies host 0ad8cca with native app 0.325 build 326. The [archive record](</Users/Dave/Library/Application Support/Physical Go/Firmware Backups/2026-12-13-v44-d6a929a/archive.json>) lists the original package and restore transaction.

### Restoration

Check the current installation first. This restore plan belongs only to the December 13 J3 recovery transaction. It returns the matching firmware, selector and launcher together. With the saved game paused and verified, close the app and driver, verify full OFF and both ports free, and check the backup with `shasum -a 256 -c SHA256SUMS` inside the backup folder. Verify the [paired plan](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/j3-recovery/release/transaction/paired-plan.json>) against SHA-256 `58aef29a040837fba41594f54823e99447a4d610b57c02187b3bb9857474e640` and confirm the selected controller identity. The rollback checks the original saved state and protected files. If the game, preferences or calibration have changed, preserve the newer data and prepare a fresh verified restore transaction. Do not overwrite newer data to satisfy the old checks. When the original transaction still applies, run the [paired rollback tool](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/j3-recovery/release/paired.py>) from its release folder with the production Python interpreter.

```sh
cd "/Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/j3-recovery/release"
/Library/Frameworks/Python.framework/Versions/3.13/bin/python3 -B paired.py rollback --plan-sha256 58aef29a040837fba41594f54823e99447a4d610b57c02187b3bb9857474e640
```

The transaction normally uses the verified identical image in the old package. If the old package is missing, preserve the independent archive, recover the matching package and verify the plan before any upload. Confirm uploader checksum, healthy full OFF, port release, original launcher and selector, settings, calibration and saved state. Never select a package by the v44 label alone.
