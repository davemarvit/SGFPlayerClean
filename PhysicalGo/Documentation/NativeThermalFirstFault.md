# Native thermal rejection evidence — November 28, 2026

The attended run stopped with native `thermal_telemetry_unavailable`. This change
preserves the exact first native hard-health rejection; it does not establish the
lost live snapshot's cause or alter thermal admission, deadlines, firmware or
physical operation.

## Acquisition repair following the diagnostic checkpoint

`ec46e2a` is the first-fault diagnostic checkpoint. The following change repairs
a separately reproduced pull-driven acquisition problem: previously, a consumer
tick returned cached status and only then scheduled another read. If UI ticks
paused while the host kept publishing, the first resumed tick still consumed old
cached evidence. The offline timing test fails against the installed-base
`83ad73f` `LatestFileExchange.swift`, and passes with continuous acquisition.
This establishes that mechanism, not the exact lost snapshot from the live stop.

Live guidance now requests a single background reader at 100ms intervals,
independent of UI/recognition ticks. This matches the existing AI laser-camera
cadence; the consumer cannot add reads between timer firings. The serial timer
queue coalesces missed firings, with an additional one-in-flight gate. Read and
write queues remain independent. Actual payload timestamps are never refreshed.

Disabled guidance continues acquiring until actual full OFF, then stops reading.
Re-enabling resumes acquisition. Stop clears cached bytes and advances a read
epoch, so an in-flight old read cannot republish, even if resumed before that old
IO returns. Resume waits for the old read rather than opening a second reader.
Closing is terminal; the guidance owner closes an existing exchange on deinit.
A blocked OS read cannot be forcibly cancelled, but its result is discarded and
it cannot start further reads after stop/close. No zombie polling or catch-up
read queue is allowed.

`--bridge-acquisition-test --debug-tests` passes paused-consumer/fresh-host,
blocked independent request writer, 850ms status-read stall, original-byte
retention, one-reader, overlapping stop/resume, terminal-close and no-zombie
checks. The baseline control compiles the exact historical source with `-D
BASELINE`; only the initializer differs to omit the new polling option. The test
body waits until all priming reads have captured the OLD payload before updating
host bytes, excluding a lucky in-flight read from the baseline comparison.

```sh
git show 83ad73f:PhysicalGo/Sources/LatestFileExchange.swift > /tmp/physicalgo-baseline-LatestFileExchange.swift
xcrun swiftc -swift-version 5 -D BASELINE /tmp/physicalgo-baseline-LatestFileExchange.swift PhysicalGo/Tests/LatestFileExchangeTimingTests.swift -o /tmp/physicalgo-baseline-acquisition-test
/tmp/physicalgo-baseline-acquisition-test
python3 PhysicalGo/build.py --bridge-acquisition-test --debug-tests
```

Expected baseline result: exit 1, `first resumed consumer must receive
already-acquired newer host status`. Candidate: pass. Frozen acquisition source
`6e19e7f` also passes 408 native standby checks and 263 native guidance-continuity
checks using immutable runtime
`b272dddc962d451c68c6214445da6a1457a44d1e5fab4b0c5ba93a73868aa580`.
The installed runtime `7dd5b7b` and test/docs base `83ad73f` have identical
`LatestFileExchange.swift` and `PhysicalLaserGuidance.swift` production files.

Native artifact receipts are under this worktree's
`PhysicalGo/.build/RegressionModules/`: runtime `runtimes/<identity>/complete.json`,
standby runner `7625a58a39863765db457c5b7485d3b8c609f8ce9f8350bfcc96990f35006c1d`,
and continuity runner `2a38d92d2dd7db02f29234d0e29cc14405a1feac093f95d48e9a70efb29899e4`.
Root reports independent source approval and independently repeated baseline
failure/candidate success in reviewer checkpoint `e055bfd`.

This repair cannot make a genuinely blocked filesystem or global process stall
produce fresh evidence. During an 850ms blocked read the old bytes remain old;
the unchanged native guard rejects expired evidence. Host leases, host/firmware
thermal deadlines and hard fault latches remain unchanged. Recorder-pressure
repair and any bounded autonomous recovery are separate reviewed changes.

## Evidence inspected

Installed native source: `7dd5b7b`; review/test base: `83ad73f`. Host: `936bf10`.
Run evidence: `/Users/Dave/Documents/SGF PLayer/work/worker-publication-20261128/attended/1795933104837668000`.
Driver evidence: `/Users/dave/Library/Application Support/Physical Go/LaserDriverLogs/1795933293563633000`.

Every retained schema-2 holding status passes the native thermal predicate at its
monitor observation time. Temperatures near the stop are 13°C with 5.3V supply.
The monitor has a gap from `1795933348.688903` to `1795933349.254294`; request
revisions 11–13 are not retained there. Host tracing records a 125ms status
replacement ending at `1795933349.08018` and a 257ms request read ending at
`1795933349.153012`. OFF revision 14 was accepted at `1795933349.199796`.

| Thermal sample | Native causal-age deadline (Unix seconds) |
|---|---:|
| 171 | 1795933348.80475 |
| 172 | 1795933348.92499 |
| 173 | 1795933349.06631 |
| 174 | 1795933349.20151 |

The last monitored holding payload was sample 174. It would still pass before
the host accepted OFF 14. However, native automatic ticks consume a cached
`LatestFileExchange` snapshot, which may predate the monitor's disk read. An older
cached sample can fail thermal age while its status heartbeat is less than 750ms
old. The native trace ring starts at `1795933569.673`, too late to identify the
consumed snapshot. This makes delayed cache consumption plausible, not proven.
The deterministic regression uses the exact recorded sample-173/174 values at
one synthetic observation instant to demonstrate that distinction.

Root verified full OFF at `1795933433.4156876`, exit 0, raw `AimControl v44 OFF`,
with no reported controller, close or runtime failure. No retry is part of this
change.

The retained `Diagnostic 2026-11-28 22-21-08 29958ADD/events.jsonl` has a coincident
writer delay: frame 678 was submitted at `1795933348.487366`, waited 8.3ms, and
spent 851.7ms in PNG encoding plus saving (file modification time
`1795933349.338279`). Neighboring frames 669–677 took approximately 78–82ms;
frames 679 onward returned to 80–94ms with a 241–336ms queue. These measurements
do not distinguish encoder scheduling from filesystem latency. A manifest was
due after frame 675 (`1795933348.266748` PNG mtime), but frame 676 had no material
queue delay, so that manifest is not established as the cause.

Ten-FPS processing is explicit policy: `CameraProcessingCadence.interval`
returns 0.1s when laser guidance is enabled for AI play; ordinary non-guidance
operation defaults to 0.2s. It does not imply a manual FPS change. Root's retained
frame review places the new hand/stone observation approximately 32 seconds
after thermal OFF, excluding that later placement as the initiating event.

## Diagnostic behavior

`ThermalStatus.rejection` names the failed existing predicate (unavailable,
policy, sequence, receipt timestamp/order, sample/status age, inconsistent causal
age, expired causal age, invalid temperature or hard temperature limit).
`fresh` and `admissible` use those same predicates, with unchanged bounds.

The first native `hardHealth` call queues one `first-health-<producer>.json` in the
bridge directory. It includes validation wall/uptime, native request sequence,
reason and thermal predicate, plus the exact consumed status bytes encoded as
base64. Status bytes are capped at 128KiB with original length and a truncation
flag; the entire encoded artifact is capped at 256KiB. Automatic mode also
records the cached read's scheduling/start/completion uptime and any already
in-flight refresh. These read clocks are diagnostic, never freshness authority.

Encoding and disk writes happen on a separate utility queue. At most one write
is submitted per guidance instance. Subsequent healthy, OFF or fault statuses
cannot replace the first snapshot, and an existing producer-named file is not
overwritten. A write failure is reported to the latency trace; it does not change
the original fault or retry in a loop. The first in-memory queued snapshot is
immutable, but process termination or disk failure can still prevent persistence.

## Offline validation

- `python3 PhysicalGo/build.py --bridge-io-test --debug-tests` passed: independent
  blocked reads/writes, original timestamps, bounded coalescing, blocked first
  snapshot persistence, first-event retention, exclusive destination collision
  and temporary-file cleanup.
- `PHYSICAL_GO_SHARED_REGRESSIONS=1 python3 PhysicalGo/build.py --laser-standby-test --debug-tests`
  passed 408 checks, including exact thermal rejection/consumed bytes surviving
  later healthy/OFF reports and deliberately blocked cache refresh with the
  recorded sample-173/174 values.
- `PHYSICAL_GO_SHARED_REGRESSIONS=1 python3 PhysicalGo/build.py --guidance-continuity-test --debug-tests`
  passed 263 checks. Both app suites used immutable runtime `32add2568e07`.

The first persistence regression caught Foundation's prohibition on combining
atomic and without-overwriting Data options. The corrected implementation writes
one same-directory temporary file and publishes it with an exclusive hard link;
an existing destination remains unchanged. The passing results above apply to
that corrected implementation. No application installation or physical test was
performed by this work.

## Causal-fix assessment

Read and write queues are already separate; a blocked request write cannot queue
a status read behind itself. A reader is started by `latest()` and returns the
previous cached bytes immediately. Delayed filesystem reads, queue scheduling or
native tick scheduling can therefore age the cache. The missing native snapshot
and its read times prevent attributing this event to one of those causes.

This patch deliberately adds no grace period, synchronous UI-thread read,
timestamp renewal, automatic fault recovery or admission change. Evaluate the
pinned failure and read provenance before choosing a causal repair. An expired
cached safety snapshot remains rejected even if a different observer saw a
newer on-disk status.

## Recovery option for review, not implemented

Native consumption freshness and the independent host/firmware thermal guards
have different responsibilities. The host checks causal thermal age and ACKs;
firmware checks sample freshness, advancing ACKs, temperatures and bus health.
Those guards do not make an expired native snapshot fresh, so native must still
revoke guidance and request full OFF immediately on expiry.

A later bounded recovery could be restricted to the precise
`expiredCausalAge` predicate with otherwise well-formed, scoped telemetry. It
must never treat missing/malformed telemetry, temperature limits, controller or
transport faults, unmatched session/epoch, or unconfirmed OFF as that transient.
`PhysicalGuidanceRecovery` already provides an authenticated same-scope OFF
barrier, three distinct clear-camera witnesses spanning at least 450ms, and
purpose-specific target verification. It currently has no overall recovery
deadline or attempt budget, and its recognized causes exclude native thermal
expiry; adding a cause alone would therefore be insufficient.

The proposed stages are:

1. Preserve the first diagnostic; immediately suppress guidance/recognition
   acceptance and request a new OFF revision. Preserve game, target and clocks
   under an explicitly defined temporary recovery state.
2. Require a fresh independently healthy full-OFF receipt with matching producer,
   session, camera epoch, setup and watermark. A subsequent host/firmware fault
   always wins; recovery never clears a controller latch.
3. Require fresh distinct clear camera witnesses and the existing target-specific
   verification. A new or ambiguous physical stone cannot be silently committed.
4. Permit only the existing dark cold-admission protocol, with its causal thermal
   bootstrap and same-controller monitor checks. Require fresh admissible thermal
   evidence before holding/light authority. Full-OFF status correctly marks its
   cached temperatures `power_off`; requiring current powered telemetry while
   staying OFF would deadlock, so these must be separate stages.
5. Bound total attempts and duration. Stop with an explicit paused/recheck state
   on repeated expiry, exhausted budget, changed identity, unknown clearance or
   any hard fault. Do not reset the budget by renewing requests or revising targets.

Required regressions include successful one-off cache-delay recovery, recurrent
expiry, each non-expiry thermal failure, delayed/unconfirmed OFF, host fault
during recheck, changed setup/camera/controller session, stale/duplicate camera
witnesses, new stone during recovery, and target/clock continuity. This proposal
does not authorize installation or another attended activation.
