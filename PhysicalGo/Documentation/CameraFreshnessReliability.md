# Camera freshness: current evidence and reliability work

## December 16 — D4 and B3 cue continuity tested offline

Native 0f2e5e6 passed offline tests. Installation and attended verification are pending. Physical Go 0.333 build 334 (472d0ad), host 2a3c1e2 and AimControl v44 remain installed. [Camera interruption replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d4-hold/Result.md>)

Direct camera checks can finish while full recognition is busy or a safety.json write is stalled. Live reports and disk copies share the same original timestamps. Hand pose and stone analysis overlap and both must finish. Crowded-board fits and independent appearance rows merge in the original order. An explicit hand stop remains immediate. A stalled camera can leave the host and controller communicating normally. Keep the 600 ms camera limit and 140 ms shutdown reserve alongside the independent 400 ms heartbeat and USB disconnect check. No host or firmware change.

Look for camera_direct_safety_ready, laser_safety_live_handoff, laser_safety_published and the first host camera_metadata_read by epoch and frame. The live handoff records callback return. The host read establishes receipt. The pose timing stage now measures any wait remaining after detection. Keep the original capture age when comparing traces.

## Earlier evidence

Updated November 24, 2026. **The repeated 600 ms expiry is not solved.** Moving
request/status IO off the UI thread fixed a measured source of blocking, but a
later attended run still expired. Installed 0.260 adds instrumentation and recovery
repairs. The later installed 0.261 now separates safety metadata from PNG delivery
and passes injected-stall/paired tests; it has not passed sustained physical gameplay. See the
[checklist](IntegrationChecklist.md) for exact installed/host identities.

**Latest installed audit (0.262/build263, host `3f5802f`): the earlier repairs are
present, verified from installed bytes and build fingerprints.** All 173 native
build inputs reproduce the installed source fingerprint, the installed executable
matches its release receipt, and all 482 packaged host files match the pinned
manifest. The native IO/safety implementation files match `9c516f1`; the host
camera-safety reader, cached guard and supervision files match `04b76c7` exactly.
This is not merely an ancestry check. [Detailed audit and two-gate comparison](FreshnessInstalledAudit20261124.md).

The latest three completed acquisitions successfully detected a spot, then failed
the **separate processed-optical-result age check**. At the earlier measurement
event, newest pixels were already 2.122 s, 1.169 s and 0.960 s old, before the final
pose/response checks. Registration alone took 0.513–1.632 s. No target travel was
issued. These failures identify the rejection site and a measured optical-processing
bottleneck; they do not show that the installed IO repair disappeared or that
native delivery can never stall.

## What the deadline measures

The host evaluates the age of the original camera evidence when it uses it.
600 ms is not a six-tenths-of-a-second image-analysis timer. Camera capture,
delivery, analysis, PNG preparation/publication, file reading and scheduling can
all consume its budget. A worker thread prevents one caller from blocking the UI;
it does not guarantee that new evidence arrives before a deadline.

```mermaid
flowchart LR
    A[Camera capture and original timestamp] --> B[Fresh hand and alignment analysis]
    A --> C[Background PNG preparation]
    B --> D[Broker waits for exact frame pixels]
    C --> D
    D --> E[PNG write then atomic manifest publication]
    E --> F[Host metadata refresh and cached ages]
    F --> G[Guard at command use]
```

The diagram describes the 0.259/0.260 failure path. In 0.261, checked safety metadata
has its own bounded writer and host reader; it no longer waits for the PNG.
The image-backed manifest still waits for its exact pixels and remains the only
source for optical location. See [implementation and limits](CameraSafetyDelivery.md). The native broker has replaceable pending
work; there is no evidence here of an unbounded analysis backlog. Dropping old
work is useful, but the most recent completed evidence can still become stale.

## Measured episode, not a universal latency estimate

The retained 0.259 bedtime run is
[bedtime-play-20261124-023109](</Users/Dave/Documents/SGF PLayer/work/ai-laser-integration/laser-position-recovery-20261123/calibration-acceptance-redesign/gameplay-activation-20261124/bedtime-play-20261124-023109>), with 560 PNGs,
native/host timelines and request/status evidence over 126.9 seconds.

| Interval | Median | p95 | Maximum |
|---|---:|---:|---:|
| Capture → manifest timestamp | 133.2 ms | 170.0 ms | 387.1 ms |
| Safety callback → manifest timestamp | 19.3 ms | 33.6 ms | 237.6 ms |
| Native analysis | 60.1 ms | 67.1 ms | 173.6 ms |
| Main callback delivery | 0.050 ms | — | 16.25 ms |

Analysis queue delay peaked at 8.8 ms. Frame 27830 reached capture age
`0.601021528` seconds at the failing host check; publication age was `0.214029074`
seconds. Nearby status-read/request-write durations were 159.5/136.8 ms. This
supports investigating scheduling/IO contention; it does not identify fsync,
PNG compression or a particular filesystem operation as the proven cause.
Manifest timestamps are sampled before their writes become visible, and the
collector's `observedAt` precedes reads. Do not interpret those as exact visibility
times or apparent future-frame evidence.

A later hand near the right board edge/bowl was a separate conservative clearance
episode, with approximately 127–161 ms delivery. Do not classify all laser stops
as the same timeout or dismiss real hand evidence as noise.

## Changes already installed

- **0.259:** independent bounded background status reads and latest-only request
  writes; original status ages and request expiry retained. F5 was physically
  verified, but the later camera expiry shows this was a partial repair.
- **0.260:** atomic temporary-write/close/rename for ephemeral IPC, bounded image
  retention and trace stages for encode, directory preparation, pruning, pixel
  write and manifest publication. Benchmarks did not establish a speedup.
- **0.260 with host `1ae717e`:** a separate 1.788-second warm handoff had exceeded
  the native 750 ms status freshness limit. Explicit scoped `transitioning`
  reports liveness without inventing dark or first-light evidence. Native bounds
  continuous transitions to three seconds across revision changes. Unrecoverable
  own-game link loss pauses the game/clock; classified camera/lease recovery stays
  available. This repairs handoff semantics, not camera delivery speed.

## Follow-up after the 0.261 delivery change

1. The independent checked-metadata path is now implemented, installed and
   offline/paired-tested. Verify it during attended play after setup qualification.
   Original frame/epoch/context/timestamps remain authoritative; missing or bad
   safety metadata cannot fall back to older clear image evidence. UI delivery and
   filesystem contention remain possible sources of delay.
2. Use stage timings to locate tail delays. Consider a bounded socket/shared-memory
   image path only if file delivery is measured as the limiting stage. Transport
   changes need explicit ownership, cancellation, reconnect and loss behavior.
3. Evaluate board regions/frame differences as a work-saving hint, using retained
   lighting, shadows, hands and real moves. “Unchanged” does not make old evidence
   fresh, prove visibility, or substitute for hand/board checks. A smaller workload
   may help CPU cost; it does not alone fix an IO stall.

Injected encoding/pixel stalls longer than 600 ms, metadata failures and epoch resets
now have passing regressions. Before claiming resolution, extend coverage as needed to
reads and UI delivery. Verify stale frames never relight the beam, epoch changes
never mix pixels/verdicts, faults preserve history/clocks, and recovery needs fresh
evidence. Then run a bounded attended game on the requalified setup, retaining
tail-latency/loss data and final full-OFF receipt. No operating-system scheduling
guarantee follows from a passing test. Do not simply increase 600 ms or refresh
timestamps to hide missing evidence.
