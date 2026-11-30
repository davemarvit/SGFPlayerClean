# Diagnostic recording startup and the O15 heartbeat gap

November 29, 2026. Native candidate only; no installation or physical validation.

The native recording-start path performed large JSON conversion synchronously on
MainActor, where the guidance heartbeat also runs. `ExperimentModel.startDiagnostics`
called `DiagnosticRecorder.value(handOutlineTracking.checkpoint)` before starting
the asynchronous writer. That helper encoded every pixel to JSON and immediately
parsed the JSON into boxed dictionaries. The writer already handled PNG, archive
allocation, manifest encoding and disk work asynchronously; its boundary began
**after** this expensive preparation.

The latest retained O15 checkpoint has a 48,841-pixel background and six temporal
reference frames of the same size. Its final `session.json` is 28,053,405 bytes;
the initial `capture started` event is 28,052,490 UTF-8 bytes. The event timestamp
1796019462.1279402 falls inside the native heartbeat publication gap
1796019461.313105–1796019462.220660 (907.555 ms). The already-OFF request expired
during that gap. Camera callbacks continued while main publication stopped.

An offline harness linked to the exact verified current native test runtime
(`16d819cf7bc832672afefb98d88637cda570cfc6b262af7e8143c1dac4135672`, every source
hash checked against the tested worktree) decoded the retained checkpoint before
timing and invoked the production `DiagnosticRecorder.value` conversion on
MainActor. Three repetitions occupied it for **766.4, 811.8 and 759.8 ms**; a
previously queued main heartbeat could not run until conversion returned. This
reproduces a sufficient cause at the exact source seam and expected magnitude.
There is no saved stack sample from the historical gap, so its exact CPU split
and any additional OS scheduling delay remain unproved. Host evidence does not
show a comparable half-second file-read stall in this gap.

The candidate snapshots the typed checkpoint on MainActor, then converts it on
the diagnostic writer's existing serial queue. The checkpoint and all nested
frames/history are value types with copy-on-write arrays; the worker reads no
live tracker or UI state. The complete original checkpoint remains in both the
initial event and schema-1 manifest. The event timestamp is taken at the start
request, and its write precedes every accepted frame and a concurrent Stop. The
conversion still consumes writer CPU and can delay saved frames; the bounded
backlog may omit images with explicit gap records. This is not a claim that
startup has no I/O pressure or saves every delivered image. The
existing bounded image backlog, failure propagation, final manifest and close
rules remain. No freshness, lease, thermal, OFF or optical deadline changes.

This was in scope for architecture quality, but not automatically solved by the
guidance state-machine redesign. That work made transitions, evidence ownership
and recovery explicit; it did not move all unrelated MainActor work off the
heartbeat's executor. Earlier recording tests exercised blocked archive I/O and
small synthetic context, missing realistic checkpoint construction **before** the
writer boundary. A new regression uses the retained dimensions/history depth and
also accepts a saved session checkpoint, measures old/new main work, compares
complete data to the old conversion, and exercises immediate Stop, startup I/O
failure, snapshot mutation, event ordering and backpressure. Future latency tests
must include full entry-point preparation and realistic payload sizes, not only
the asynchronous worker body.

Data comparison uses sorted serialized JSON from the same in-memory typed
checkpoint on both paths. The exploratory baseline's direct `NSDictionary`
equality returned false before reserialization; that result does not establish
changed checkpoint data. A complete recursive Python comparison found no changed
values, and both Foundation dictionary equality and sorted JSON byte equality
passed after the converted checkpoint was serialized and read back. The new
regression therefore compares the actual serialized representation, including
all pixel/history fields.

Evidence directory:
`/Users/Dave/Documents/SGF PLayer/work/o15-stop-recovery-20261129/native-stall`.
The original 534 images and recording metadata remain untouched.

## Offline validation

The five focused native suites pass (285 checks total): recording progress 57,
large checkpoint startup 17, manifest writer 18, asynchronous diagnostics 131 and
diagnostics 62. Command from the isolated candidate worktree:

```sh
PHYSICAL_GO_SHARED_REGRESSIONS=1 python3 PhysicalGo/build.py --diagnostic-startup-test --diagnostic-manifest-writer-test --diagnostic-progress-test --async-diagnostics-test --diagnostic-test
```

The new full-size synthetic test measures the old synchronous conversion at
770.5 ms, candidate start at 1.81 ms, 102 main timer beats while the writer finishes,
and maximum main timer gap 24.0 ms. It asserts identical complete serialized
checkpoint data in manifest and initial event, immutable snapshot behavior after
caller mutation, original start timestamps, event/frame/Stop order, bounded image
omissions and asynchronous startup failure. Existing suites cover stop/exit
flushes, final/abort checkpoints, storage rotation/allocation failures and clock
integration. The shared runtime and identified test runner have complete input
hash receipts; `native-tests.log` retains build warnings and full output. No
physical result or installed-version change follows from these offline tests.


Independent review found no actionable source issue. Its retained-checkpoint
rerun passed the same 17 checks: 782.2 ms old main conversion, 3.64 ms candidate start,
105 timer beats and 23.4 ms maximum main gap. Three additional native contract
suites passed: 423 standby, 293 guidance continuity and 2 point conversation checks
(the external fixture block is exercised by paired acceptance separately).
`native-contract-tests.log` and `independent-startup-recorded.log` retain these
results. Fresh paired acceptance against host
`b79cd0ac21157144555b8d1fc5276c6269ce2fcf` passed all eight stages. Full receipts and stage artifacts are in
`native-stall/paired-acceptance/acceptance.json`. Root integrated the candidate as
`3666f73` and verified all183 compiled runtime sources match the tested worktree.
