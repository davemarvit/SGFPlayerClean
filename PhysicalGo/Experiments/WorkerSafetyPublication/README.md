# Worker camera safety publication

Candidate based on installed native `7188dc4`; implementation and offline tests only. No camera, controller, installed app or game was operated by this experiment.

## Problem and bounded change

The November 27 fault snapshot showed frame 9900 taking 72.867 ms of worker analysis, then waiting 352.434 ms for the main safety callback. Its original capture timestamp expired at the unchanged host 600 ms deadline. The diagnostic stop happened later; opening its settings sheet may have overlapped the main wait, but the UI cause was not measured. Evidence: `work/morning-readiness-20261127/attended/1795800002735537000/camera-stage-attribution` in the working evidence directory.

The main owner now snapshots a `WorkerTicket` containing the exact frame, camera identity, reference context/calibration and alignment-recovery flag only when the current session permits publication. The pipeline invokes the broker directly after the same complete exposure/alignment/detection/pose/outline/lighting checks. The existing paired offer admits safety metadata and optical pixels together; shared frame counters still reject duplicate observations. Unknown hand/lighting evidence stays unknown/invalid. Original capture, arrival and publication timestamps keep their meanings. Neither the native 1.5-second analysis discard nor the host 600 ms deadline changes.

Final main completion updates presentation and game state. It checks the frame epoch before applying evidence, after synchronous guidance callbacks, and after reference/recovery adoption. A changed reference can be adopted, but its first game observation must come from the new authority. A delayed callback cannot restore camera clearance or republish an old result.

## Authority transitions

| Transition | Action |
| --- | --- |
| AI/local mode; camera identity, running/live, frozen state | Immediately revoke outstanding captured frames/tickets through the broker epoch; invalidate guidance camera evidence. |
| Explicit analysis revision, reference image or reference calibration replacement | Same revocation, including an in-flight worker and queued publications. |
| Alignment-recovery flag changes | Same revocation; recovery UI is retained, game evidence waits for a new-epoch capture. |
| Play-session identity or enabled toggle | Revoke before the caller's ordinary guidance tick publishes the changed request. |
| Loss of the permission union `enabled || mayHaveIlluminated || mayHaveMotorSession` | Revoke. Internal motor-state transitions while the union remains true do not rotate epochs. |
| Ordinary tracked calibration, hand results, target/move/phase changes, holding preference | Do not rotate the epoch. Existing context, hand, darkness and target gates still apply. |

Several synchronous setters in one transition coalesce when no new frame/ticket has been created. No MainActor model state is read from the worker. Lock ownership covers admission, epoch and pending slots; filesystem work remains outside the lock.

## In-flight filesystem boundary

Local generation checks cannot cancel a rename already underway without putting filesystem work under the admission lock. The consumer-visible stream epoch is therefore the authority fence, not a promise that old files never finish writing. An old safety or optical manifest can finish last. After the host receives the new request epoch, its actual `FrameReader` must reject that old file even when camera identity/context are unchanged and all age checks would otherwise pass. Before the new request arrives, the previous request's existing 600 ms lease remains the cross-process bound. No schema migration or host behavior change is required.

## Tests and remaining limitation

`--worker-safety-test` uses synthetic pixels and temporary files. It blocks the main thread while the actual pipeline publishes safety, checks same-frame optical pairing/duplicate handling/unknown evidence, invalidates a worker before admission, and blocks safety/optical filesystem writes across revocation. It exercises real model flag/reference setters and delayed completion after session replacement. `Tools/test_worker_safety_consumer.py` reads literal exported Swift manifests and requests with the specified real host module, including the revoked write that finishes last and the 600 ms no-new-capture control.

This is **not sustained independence from the main thread**. Camera conversion/feed-health already run on the delegate queue, but delivery to `ExperimentModel`, frame-ticket creation, `processingBusy` release and latest-slot draining remain main-owned. A sufficiently long main stall can still prevent a new captured frame from reaching analysis, and the existing request heartbeat also remains main-owned. The no-new-capture control must continue to expire. A future background capture/analysis input owner would need the same immutable authority fencing and original timestamp contract; it is not included here.

See `validation.json` and logs for exact tested source/runtime provenance when available. Physical validation remains root-owned and open.

### Reproduction and build mode

Run `PHYSICAL_GO_SHARED_REGRESSIONS=1 python3 PhysicalGo/build.py --worker-safety-test` from the repository root **without `--debug-tests`**. The suite declares production optimization because it includes unchanged capture-age/deadline assertions. For resource-prepared offline runs, the equivalent builder call is `compile_suite(root, SUITES['worker-safety-test'], resolve_sources(root, SUITES['worker-safety-test'].sources(root)), executable, 'arm64-apple-macosx14.0', debug=False)`; it bypasses the asset preflight and downloads nothing. Set `PHYSICAL_GO_WORKER_FIXTURES` to an output directory when executing the identified runner, then run `python3 PhysicalGo/Tools/test_worker_safety_consumer.py --host-firmware /path/to/host/Firmware --fixtures /path/to/output`.

The initial forced-`-Onone` runtime failed the 5-second publication wait. A 1-second process sample recorded 840/840 worker samples active inside full-board `BoardAppearanceDetector`/`GrayFrame.patchMean`, while main was correctly blocked on the semaphore. This is an invalid performance configuration for this test, not proof of main dependency. The original failure logs/sample remain in `.build/worker-safety-validation`; neither the 600 ms consumer budget nor any test wait was relaxed.

### Validated result

The production-optimized runtime `5161085986b68107740a3b063b019d854d841f908ab3da71a71cddf75a3b340c` passed **37** focused checks. During the blocked-main synthetic test, original capture age at safety publication was **62.862 ms**, worker analysis wall **62.475 ms**, thread CPU **61.219 ms**. This is a synthetic dispatch/fencing result, not a live-board speed claim.

The unchanged installed host `936bf10e3942a0a32a47e57eb1b58cfba5af07d8` passed **17** real-reader checks against literal Swift exports. The first optical-control assertion correctly rejected a test clock chosen before the later optical publication; the harness now observes after both original writes. No recorded timestamps, freshness limits or consumer source were changed. Both failed attempts are retained with the final receipts at `/Users/Dave/Documents/SGF PLayer/work/worker-safety-publication-20261128`.

A next-phase background input owner would need immutable main-provided analysis configuration, ownership of the busy/latest-frame slot, and frame creation conditional on the configuration's expected epoch. It must not mint a new-current-epoch frame from stale configuration. Synchronous revocation must precede any queued configuration replacement. That larger input/heartbeat change is deliberately not part of this candidate.
