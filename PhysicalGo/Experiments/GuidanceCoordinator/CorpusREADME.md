# Offline regression campaign

This is a bounded historical-failure map for the guidance coordinator migration,
not a claim that all retained recordings are executable or that physical
acceptance has passed. The canonical IntegrationChecklist owns installation and
hardware state. All commands below are offline, with private test state; they do
not run the application or open camera/controller devices.

`corpus-manifest.json` partitions selected cases by actual test layer:

- `lifecycle`: native guidance facade, normalized O15 ordering, independent event
  permutations and the existing subordinate recovery reducer.
- `recognition`: retained O16 weak-neighbor and halfway-placement observations
  through the real AI controller, accepted-state transitions and checking help.
- `history`: recorded rapid-reply/shadow observations, captures, clocks and resume.
- `vision`: selected recorded glare, alignment and hand/edge pixel cases.
- Optional `remaining-fixtures`:63 additional registered suites associated with
  retained fixture directories. Entry points were inspected for direct camera/
  controller opens and real-state initializers; private recorder/pixel cases are
  runnable. Existing assertions define expected behavior, without inventing
  chronology for incomplete recordings.
- Optional `isolated-ui-fixtures`:16 legacy UI/pipeline suites now use reviewed
  private AI/bridge/settings/evidence state (`e27d1f6`). They do not load the live
  AI game or open the camera/controller. The constructor still reads resumable
  stone-calibration metadata before the helper clears that display hint; these
  tests do not start calibration or save corrections. Runtime acceptance is
  separate from the source-isolation review.

The manifest states intended outcomes and known limitations per case. Mapping an
issue to a test never closes that issue. The issue-register inventory lists open
issues that are not mapped. `issue-dispositions.json` assigns every current open
issue an explicit test mapping, scope exclusion, evidence gap or installation/
physical acceptance reason. A newly added issue without a disposition is reported
as untriaged. Native-to-host-to-native paired acceptance remains a
separate required gate; its command and receipt are owned by the integrator.

## Run

From the candidate repository, first validate the reporting tool:

```sh
python3 PhysicalGo/Tools/coordinator_regression_campaign.py --self-test
```

Create an inventory without compiling or running tests (choose a new output
directory each time):

```sh
python3 PhysicalGo/Tools/coordinator_regression_campaign.py \
  --host-root /Users/Dave/DYNAMIXEL-Go-Pointer-worktrees/requirements-integration-20261126 \
  --work-root '/Users/Dave/Documents/SGF PLayer/work' \
  --issue-register /Users/Dave/SGFPlayerClean/PhysicalGo/Documentation/IntegrationChecklist.md \
  --output '/Users/Dave/Documents/SGF PLayer/work/coordinator-redesign-20261129/corpus/inventory-new'
```

Add `--run --group recognition --group history` to execute those partitions
serially. Omit `--group` to select the four core groups. Explicitly request
`--group remaining-fixtures --group isolated-ui-fixtures` for broader coverage.
The runner also supports explicit isolation blockers, which cannot become silent
passes. `--repo` can point to a separate
immutable checkout for a baseline run; the manifest still comes from this tool's
checkout unless explicitly overridden. Such a baseline run is not merged-candidate
validation. The new adversarial suite may be unregistered while its owner is
working: that partition is reported blocked, never silently skipped or passed.

The builder's normal optimization policy is preserved. Do not force debug mode
for timing acceptance. Run heavy image/compiler partitions through the root's
bounded work queue. The default per-partition timeout is 3,600 seconds; timed-out
offline subprocess groups are terminated and reported inconclusive.

## Evidence and checks

`inventory.json` records source hashes, Git commit, selected fixture hashes,
expected outcomes, unavailable inputs and issue coverage. Raw archives are read
in place; selected tracked fixture trees are hashed without copying them.
`corpus-index.json` also enumerates every tracked fixture directory, its direct
test references, and which references are outside the selected partitions. Add
repeatable `--diagnostics-root` arguments to enumerate immediate child diagnostic
session manifests, and `--saved-recordings-root` to enumerate SGF/sidecar names and
sizes. This inventory does not read/archive every PNG or replay every saved game.
Known diagnostic roots at this checkpoint are:

```text
/Users/Dave/SGFPlayerClean/PhysicalGo/Captures/Diagnostics
/Users/Dave/SGFPlayerClean-worktrees/lit-geometry-native-20261125/PhysicalGo/Captures/Diagnostics
/Users/Dave/SGFPlayerClean-worktrees/requirements-integration-20261126/PhysicalGo/Captures/Diagnostics
```

The November29 inventory found103 fixture directories,31 diagnostic archives and
70 saved SGF/sidecar groups under the explicitly supplied roots. Only selected
excerpts enter the current tests; counts do not imply full replay coverage. Its
machine-readable report is under
`work/coordinator-redesign-20261129/corpus/inventory-02`. The adversarial test
owner's development logs are under `work/guidance-coordinator-20261129/adversarial`;
those are separate from final immutable-candidate campaign receipts.

`progress.json` checkpoints completed groups. `results.json` contains per-group
and per-case results, individual suite outcomes and explicit coverage limits.

A run passes only when all selected groups finish, every requested suite appears
exactly once in the builder's execution list, the final completion count is
consistent with the exit status, and source, reporting tool/manifest plus selected inputs remain unchanged
throughout the campaign. Missing required inputs, changed pinned evidence,
unregistered suites, incomplete reports and timeouts cannot become passes.
Source fingerprints include untracked Swift/Python implementation/test files so
an in-progress coordinator cannot evade the source-change check.

`o15-ordering.json` preserves exact events18580/18609/18613/18614/18643 and offsets
from the retained0.274 native trace. Native camera expiry precedes the late
host timeout by about200ms; the baseline subsequently entered targetless standby.
Those standby rows are **observed bad outputs**, not commands the candidate test
must replay. The adversarial suite supplies deliberately constructed authenticated
receipt fields and fresh post-OFF witnesses, because the compact trace does not
contain every original consumed field. The exact failed standby geometry image
is unavailable. This test establishes corrected ordering, not physical optical
accuracy or the kernel/resource cause of the original frame delay.

Do not infer production performance from synthetic timing or a pass count.
Recordings cannot reveal a changed physical trajectory under new commands.
After the full combined offline gate, the root still owns an attended integrated
acceptance session and actual final full-OFF receipt.
