# Small recording progress snapshots

Candidate based on installed native `7dd5b7baedc84fddc54eb9336658232ef4a12cd4` (0.271). No app, camera, controller or original recording was modified during this work.

## Recorded evidence and exact redundant work

The retained `Diagnostic 2026-11-28 22-21-08 29958ADD` has 1,531 saved frames, 248 omitted images in 40 explicit gap events, a 40,010,357-byte `session.json`, 4,855,887,712 bytes of frame PNGs, and a 161,657,878-byte event journal. The existing 25-frame checkpoint policy performs 61 periodic full-manifest rewrites: approximately **2.44 GB of unnecessary application-level metadata writes** over 161 seconds, besides initial/final snapshots.

Frame 678's image encode/check-space/atomic-write interval was 851.729 ms. That interval precedes its event append and is not a 25-frame boundary. Correlated host status/request delays do not prove filesystem causation or prove that a previous manifest write caused this image tail. This fix removes measured redundant work; it does not claim to resolve every shared scheduling/IO stall.

## File and lifecycle contract

- `session.json` remains schema1 with the complete initial context, including replay checkpoints, inline. It is written initially and on final/abort lifecycle transitions. Clean completion and successfully persisted failure keep exact final counts and reasons.
- `progress.json` is a small atomic advisory snapshot every25 saved frames. It contains schema1/kind, `recordingID`, status, framesSaved, bytesWritten, omittedImages and updatedAt; it contains no images, reference data or checkpoint context. New session manifests expose the same recordingID and progressFile locator. Old recordings need no migration.
- Initial full context is written before initial progress. At close/abort, `finishing` progress publishes known counters before the potentially slow full manifest. Terminal `complete`/`failed` progress publishes only after that full manifest and journal synchronization succeed. If either fails, progress remains finishing/previous; failures do not recurse/retry indefinitely or replace the original failure reason.
- Every accepted frame and exact omitted-image gap remains in `events.jsonl`. Its existing once-per-second synchronization policy is unchanged; close and successful abort additionally synchronize before publishing terminal progress. Progress is advisory and may lag the journal or survive differently across a power loss. It is never a replacement for journal enumeration or proof of a clean close on its own.
- `bytesWritten` keeps its existing meaning: accepted PNG/asset payload plus journal bytes, not total physical metadata traffic. Directory accounting still measures actual files, including the small sidecar.

## Reader, interruption and retention audit

`ReplayDiagnosticSession.swift`, `recorded_data_audit.py` and the retained-frame analysis tools enumerate frame/gap events from `events.jsonl`; session metadata supplies the immutable initial context. They do not use periodically rewritten framesSaved as the frame inventory. The native live UI receives actual saved/omitted counters through writer callbacks, not manifest polling. No production live browser reads session counters. Existing closed-recording readers retain their full final schema and field values. The prior periodic-count test now reads progress and also asserts that the full checkpoint did not change.

During an interrupted recording, session counters may still be zero and progress may show25 while the journal contains26 frames. Recovery must enumerate journaled frame paths and preserve any incomplete tail; it must not manufacture final counts from either snapshot. A progress reader must match recordingID with session.json, tolerate absent progress on old recordings and treat only the full terminal manifest plus available journal/files as final evidence. Existing replay readers ignore progress entirely.

`DiagnosticArchiveStorage` protects active writers using their advisory writer lock, independent of an old initial updatedAt. A crashed writer releases its OS lock; the archive remains an interrupted recording, and KEEP still protects it. Allocation/cleanup recursively count actual bytes, including progress.json; they do not trust progress counters or change the existing byteLimit/metadata reservation policy. Tests snapshot actual in-progress files to emulate the interrupted on-disk state, verify journal enumeration, active-lock/KEEP protection, and a capacity boundary that only fails when sidecar bytes are included.

## Deterministic verification and scope

`--diagnostic-progress-test` injects a blocked final manifest, blocked PNG sink, periodic progress failure, final manifest failure, terminal sidecar failure, abort-manifest failure and abort-sync failure into the real asynchronous recorder. It verifies small progress before a blocked full close; independent real control and safety writers; original safety timestamps/unknown verdicts; bounded admitted image work with exact gap counts; unchanged checkpoint context; and honest terminal states. It checks that fifty frames cause exactly two full manifest writes, rather than initial+two periodic+final.

Related gates: `--diagnostic-manifest-writer-test`, `--diagnostic-manifest-test`, `--async-diagnostics-test`, `--camera-safety-test`, `--archive-storage-test`, and `--diagnostic-cleanup-test`. These synthetic writer/control tests use no camera, app UI, engine or controller.

Camera sampling cadence, hand/stone detection, safety freshness limits, PNG contents and frame metadata remain unchanged. Broker and recording PNG encoders still perform duplicate work for shared frames; eliminating that CPU work is a separate bounded follow-up, not part of this lifecycle repair. No new image queue or recording-frame suppression was introduced. Installation and physical validation remain root-owned.

## Validated receipt

Frozen production/test commit `0a638e6242637b5389209983c0840bb988a797ae` passed all seven suites on shared runtime `c40b9c1022ee4674efffb104ac9dc766f38335476e2685eafdfe393e4ebd22d2`: progress57, manifest lifecycle18, manifest compatibility25, async diagnostics131, camera safety18, cleanup20, and archive-storage PASS. No production edits followed the test run. The deterministic fifty-frame test recorded two full writes totaling241,628 bytes and five small progress snapshots totaling1,094 bytes. The stalled-image test admitted exactly3 of100 offered frames and journaled all97 omissions.

`validation.json` records source hashes and immutable executable/runtime receipts. Logs and pointers are preserved at `/Users/Dave/Documents/SGF PLayer/work/recording-progress-sidecar-20261128`. Tests used a debug runtime because these are synchronization/lifecycle checks; there is no live timing improvement claim. Swift/heavy slot was released to root for combined integration validation. Installation and attended validation remain pending/root-owned.
