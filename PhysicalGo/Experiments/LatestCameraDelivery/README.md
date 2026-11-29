# Latest camera delivery after a blocked main owner

Base: installed native `4cbe814f237d52d136e7fa6e052e37ba9b70310b` (0.273), host `936bf10e3942a0a32a47e57eb1b58cfba5af07d8`.

The capture delegate previously returned at `guard !deliveryPending` until its main callback **finished**. While main was occupied, every newer camera buffer was discarded, before cadence, conversion and feed-health evaluation. Main resumed with the oldest queued image, then capture could supply another image. This amplified a finite main interruption with an unnecessary old-frame analysis cycle.

The replacement retains one latest detached image and its original `CameraFrameTimestamp`, and schedules one main callback per mailbox generation. A newer usable image replaces the pending payload at the existing processing cadence. Taking releases the slot before invoking the consumer, allowing one pending successor while a callback executes. There is at most one pending image in addition to the executing callback's image; no image backlog. Conversion, image disposal, feed-health work and callbacks stay outside the mailbox lock. Feed health is refreshed only after a real usable frame. Repeated/unusable frames retain their existing rejection/recovery rules.

Main Start/Stop revoke pending generations immediately; camera queue `endSession` also revokes on recovery. A callback captures an exact generation and cannot take or clear a successor generation's payload. An in-flight conversion with an obsolete generation cannot offer its result. The existing main request check remains. Downstream analysis revision, worker publication epoch and consumer lease fences are unchanged.

This is **not** background ownership of analysis admission: prolonged main blockage still prevents camera admission, latest-analysis-slot draining and main request heartbeat. Stale evidence remains stale under the unchanged 600ms consumer deadline. No timestamp is reset, no unknown safety is cached as clear, and no complete resolution of live freshness faults is claimed.

## Retained second fault: evidence and limits

Recording: `PhysicalGo/Captures/Diagnostics/Diagnostic 2026-11-29 00-37-35 45CA8DD1` in the requirements integration tree. Attended evidence: `work/recognition-transition-20261129/attended/1795941423498703000` in the user workspace. Reduction: `work/camera-latest-delivery-20261129/second-fault-reduction.json`; the included `analyze_recording.py` regenerates it without decoding images.

- Diagnostic634 / camera977: inferred original capture Unix1795941527.813648; main delivery1527.896884; operation715 starts1527.896989 and ends1528.337267 (440.275ms).
- Diagnostic635 / camera978: original capture1527.925648; main delivery1528.337654, already412.006ms old. Operation716 ends1528.432713.
- Recognition trace records critical634 at1528.333595 with original age517.778ms, phase **thinking**, move13. This phase already existed at1522.766032, over five seconds earlier. No occupied-reference refreshed/anchored/quarantined/restored points or stone-tracker scan are recorded for634. An immediate F3 commit/reference save is therefore not established as this interruption's cause.
- PNG durations634/635/636 are78.779/113.534/82.349ms; these do not reproduce the earlier851ms PNG event. Request heartbeat timestamps plateau1527.863905–1528.331278.
- Second host fault reports frame387 capture601.146ms, capture-uptime601.161ms, checked8.705ms, publication444.845ms. First-fault exact trace anchors broker147/148 to camera737/738. Extrapolating the unchanged stream numbering maps387 to977 and implies safety publication about156.301ms after original capture, then expiry check approximately1528.414794. This mapping is an inference; second stage trace was overwritten. It does **not** prove when successor388 published.
- Recorder operation intervals include worker processing, post-safety work, main delivery, application and diagnostic serialization. The440ms interval is **not** CPU time. These records cannot identify which synchronous main operation, worker post-processing, or scheduler interruption initiated the delay. KataGo identity hashing/initial startup and game persistence do run on main in some transitions; this trace does not locate one at the fault. Diagnostic detail encoding also runs during main completion. No speculative changes to those paths are included.

## Offline validation

`LatestCameraDeliveryTests.swift`, registered as `--camera-delivery-test`, has27 checks. Its actual main queue is held until a background producer offers five controlled frames; queued callbacks provably have not run. The source-equivalent legacy `!deliveryPending` control resumes with450ms-old input; the candidate with50ms-old input. These are deterministic fixture ages, not measured physical performance. `--require-latest-baseline` deliberately exits1 on the old gate's oldest input.

Checks also cover exact original capture/arrival values, duplicate callback suppression, a successor offered while a consumer executes, stop/restart and recovery invalidation, obsolete in-flight offer rejection, old callback unable to consume successor payload, stale input remaining over600ms, and1000 offers retaining one pending value. Payload-release callbacks reenter the mailbox to prove destruction occurs outside its lock.

Standalone invocation (no app, camera, engine or assets):

```sh
swiftc -parse-as-library PhysicalGo/Sources/LatestCameraDelivery.swift PhysicalGo/Tests/LatestCameraDeliveryTests.swift -o /tmp/LatestCameraDeliveryTests
/tmp/LatestCameraDeliveryTests
/tmp/LatestCameraDeliveryTests --require-latest-baseline # expected exit1
```

`swiftc -frontend -parse` passes for both production files. Eight build registry/source-resolution Python checks pass; CameraCapture declares the new helper dependency for reduced source builds. Full native combined compile/regressions are root-owned and pending at this checkpoint; no installation or physical validation by this worker. Initial fixture run failed because a decimal literal differed from the producer's floating-point arithmetic; exact equality now compares the original producer expression, with the failed receipt retained. The full CameraCapture delegate is source-reviewed, not exercised with a camera by the standalone mailbox harness.
