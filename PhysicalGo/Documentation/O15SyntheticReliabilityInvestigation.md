# O15 holding investigation and synthetic validation

**Installation follow-up:** the validated candidate was installed as0.277/build278 after a verified rollback backup. App and driver remain closed; physical acceptance is pending. [Current install receipt](</Users/Dave/Documents/SGF PLayer/work/o15-install-0277-20261129/install-receipt.json>). Results and pre-install statements below describe the earlier offline stage.

November 29, 2026. This record concerns offline candidate work after the attended
0.276/build277 test. The installed app/host and physical board remain unchanged.
No synthetic result below establishes physical acceptance.

## Recorded incidents

The first interruption rejected cached frame251 at capture age608.017ms while
native frames252–255 and request heartbeats continued publishing. Native main
completion delay was at most1.319ms in the bounded window. A **native** bridge
status read took545.701ms; no enabled host trace measured the corresponding host
read. The exact OS/read/cache blocking cause is unresolved. The associated
request_lease_expired receipt is a recovery consequence, not sufficient evidence
that native request production stopped.

The second interruption rejected frame906 at609.208ms. Its pixel analysis took
81.74ms and completed, but its main completion waited374.050ms. Frame907 had
already reached the main-owned pending slot. ProcessingBusy remained set until
the old main completion; by the time907 was drained it exceeded the existing
200ms input admission age. The serial analysis worker was unnecessarily idle.
Later capture callbacks continuing does not prove their main delivery was timely.

A separate scheduled dark geometry refresh lasted3.198s; it must not be counted
as either camera-stale fault. The actual controller full-OFF receipt remains
1795993420.4040282. No White placement was invited or attempted.

## Repairs and architectural scope

The earlier coordinator redesign established transition ownership, revisions,
recovery and effect delivery. It did not guarantee that data needed by those
transitions would advance independently of UI completion or every filesystem
syscall. These scheduling boundaries belong in the overall architecture and
should have had fault-injection integration coverage. A correct state machine can
still lose freshness when its inputs or revocation lock are blocked.

The host candidate makes one bounded reread when an otherwise valid clear metadata
file was atomically replaced during reading. Original capture times and all
existing freshness limits remain authoritative. Observed hand, unknown/invalid
metadata, changed identity and future data cannot be hidden by the retry. The
second read cannot chase replacements indefinitely. This closes a reproduced
near-expiry cache weakness; it does not establish the cause of physical fault251
or cure indefinitely blocked filesystem reads.

Synthetic status-write stalls exposed an additional real defect: final atomic
status rename held the lease/command gate. The candidate performs all status file
I/O outside that gate. Delayed observations retain their original identity and
timestamps; a bounded correction follows a state change. Shutdown obtains and
caches its actual full-OFF observation before closing the backend. It does not
wait for shared-status publication. A stalled writer retains driver.lock until
it retires, preventing an old process from overwriting a successor's namespace.
The direct shutdown receipt and its publication diagnostics remain separate.

The native candidate processes a coalesced, already-delivered pending frame on
the serial analysis queue while older UI completion waits. It publishes only that
frame's own safety/pixels, with original timestamps and current epoch/ordering
fences. Hand history continues on the worker within the same valid scope. Game,
clock, calibration, recognition and UI application remain on their existing
owner; pending safety does not apply those results. Invalid/future/stale/revoked
input is rejected. No pending frame, an extended capture-to-main stall or truly
slow pixel analysis still means evidence expires and the system must go dark.

## Synthetic methodology and limits

The host harness injects read delays from25ms to1.1s, capture ages, clear/hand/
unknown/alignment verdicts, clock discontinuities, cancellation and changed
session/revision/admission into actual FrameReader, GameplayHardware and LeaseGate
code using fake clocks and temporary atomic files.320 generated schedules plus
independent timestamp-boundary controls are reproducible. Saved incident fixtures
retain original timestamps and source hashes; replay clocks are explicitly rebased.
No generated receipt is a controller receipt.

Native tests hold main completion while real pixel analysis and broker publication
run, test hand-history and revocation boundaries, and exercise generated stone
observations through isolated controllers. Synthetic occupancy/confidence inputs
test decisions after recognition; they cannot measure recognition accuracy on a
real board. Existing recorded-pixel fixtures remain a separate evidence category.

Final candidate validation is complete; installation and physical acceptance are
pending. Native runtime source is `0b24576`, with reviewed test/export checkpoint
`71f686a`; host tested source is `d71d2a1`. The host full suite ran 1,388 tests
with 57 explicit skips and no failures. All 14 selected native suites passed, including 592,888
coordinator invariants. Final worker tests passed 61 checks; the actual host
consumer passed 24 checks on exported Swift files. The new pending-model export
has invalid alignment and remains rejected for clearance; it proves identity and
same-frame pairing, not physical optical admission. Fresh eight-stage paired
native→host→native acceptance passed.

The 64 seeded O15 observation schedules and direct controls passed 2,476 checks.
They exposed and reproduced a separate recognition defect: partial placement
witnesses could cross camera contexts or stream epochs. The repair scopes each
transient witness independently of saved verified-board history and resets it
before reuse under new authority. Repeated context changes and absent saved
verification are covered. BoardObservation itself has no epoch field; rejecting
an old worker's delayed result still depends on the existing model revision and
broker-ticket fences.

The complete [validation receipt](</Users/Dave/Documents/SGF PLayer/work/host-freshness-repair-20261129/validation.json>) records exact source IDs,
baseline-negative controls, intermediate failures and corrected reruns. Broad
host failures were missing ignored recording fixtures and test cleanup racing
new asynchronous publication retirement; isolated copies and owner-aware cleanup
resolved them without delaying production shutdown. Initial native test mistakes
about initialized hand history and no-op epoch invalidation are explicitly
retained, with corrected controls. Root reviewed source integration, and the
second agent independently reviewed metadata and both native repairs.

All 211 protected files match the offline starting snapshot. Installed0.276/build277
binary/source hash/signature and the pinned host package were independently
reverified unchanged. The app and driver are closed, and the controller port has
no owner. The physical board was not reimaged or manipulated during this work.

## Continuous follow-up

The [continuous composed campaign](O15ComposedSyntheticCampaign.md) now exercises
one native/host session across delayed reads, stream restart, late callbacks,
lease expiry, hand recovery and synthetic placement. The final105-event run and
27 independent corruption controls pass. No further production change was
needed. Its controlled scheduling and simulated optical/controller boundary
remain explicit; this is additional composition coverage, not physical acceptance.

## Next attended evidence

Use the pinned launcher in a fresh PTY only after candidate integration/install
verification and a new attended READY. Enable native **and host** latency tracing
explicitly; setting the native app environment alone did not enable the host trace
in the previous test. Host variable: PHYSICAL_GO_LATENCY_TRACE_DIRECTORY, with a
new absolute output directory. Confirm both trace producers before Resume.
Recheck actual webcam alignment; preceding six checks passed, so no calibration
tour is indicated. Preserve13 stones/14 logical moves and unplaced WhiteO15.
Time confirmed indication, click, holding through geometry renewals, distinct
interruptions and recovery. Invite White only while the user is present and after
confirmation. Do not start another Black move. End with a fresh actual full-OFF
receipt. Remaining intermittent I/O and capture-ingress causes need real telemetry.
