# Physical Go integration checklist — December 2

This is the current checkpoint. All earlier PG issues and acceptance history
remain intact in the archive linked below. Read the relevant historical issue
before changing that subsystem; older installation statuses are not current.

## Delegation

Dave explicitly requests **less expensive models** for bounded implementation,
independent review, offline tests and saved-data replay. Parallelize independent
work when the time/cost benefit exceeds coordination overhead. Use clear
interfaces and separate file ownership; reuse agents when useful. Root owns
architecture, integration and final review and is the **sole hardware/controller
owner**. Camera/serial/app actions and dependent operations stay coordinated and
sequential. This guidance and authorization carry into the new conversation.
Six lower-cost agents performed the current component work and reviews.

## Current acceptance

- [x] Prior286-move SGF/reference/calibration preserved;208-file pre-port and
  211-file current pre-install backups hash-verified.
- [x] Actual new-port board frames verified grid, empty reference and wooden
  boundary. No geometric refit for USB identity alone. Recheck before live use.
- [x] Sourceb824954 integrates sparse seed, camera correspondence admission,
  dark-only stone map, surface-gated observations, bounded proposals, existing
  optical holding and replay retention. Learning candidates remain review-only.
- [x] Focused tests and targeted resolutions of full regression failures passed;
  all8paired native/host stages, actual packaged detector replay, package/source
  inventory and native app signature checks passed.
- [x] Inactive code preview installed beside production; app remains0.301/build302.
  No firmware, production launcher/pointer, game or active binding changed.
- [ ] Fresh stationary initial-spot-only observation with actual READY and clean
  fully-OFF report.
- [ ] Create/admit sparse binding; install a qualified versioned package and
  repin `/Users/Dave/Documents/SGF PLayer/work/PhysicalGo-Play.command` after review.
- [ ] First Black/White attended trial: timing, crossing, click, holding through
  normal refresh, White acceptance and fresh full-OFF shutdown.
- [ ] Automatic local/global learned-response activation at an OFF boundary.

The installed inactive preview is `/Users/dave/Library/Application Support/Physical Go/LaserDriver/b824954578667d1ca245b85f2c38fd9c29230ab4-app0301-sparse-preview`;
manifest SHA256 `12e5ef9f05fb599d21d90c2e7c890f02dec95342b49a9bd6e56a19e3e76a45ab`.
[Install receipt](/Users/Dave/Documents/SGF PLayer/work/new-location-20261201/sparse-preview-b824954/install-receipt.json).
The deliberate uncommissioned binding refuses before camera/controller access.
Production still targets old host840016b; do not use its stale setup at this location.

[Current handoff](/Users/Dave/SGFPlayerClean/PhysicalGo/Documentation/NextConversationHandoff.md) has exact identities,
validation evidence and preserved state. [Next physical test](/Users/Dave/SGFPlayerClean/PhysicalGo/Documentation/NextPhysicalTestPlan.md)
defines the attended sequence. [Complete prior integration/PG issue register](/Users/Dave/SGFPlayerClean/PhysicalGo/Documentation/History/IntegrationChecklist-through-20261202-before-sparse-handoff.md)
preserves every earlier entry.
