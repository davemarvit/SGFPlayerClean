# Physical Go failure reports

The user has authorized this response whenever they report that the app is stuck,
misreading the board, failing setup, or otherwise malfunctioning:

1. First stop diagnostic image saving and silence warning feedback. Run
   `osascript PhysicalGo/Tools/pause_recording_for_diagnosis.applescript`.
   Verify success; if the UI changed, inspect it and perform the same controls.
   Stop both continuous and automatic recordings and cancel next-game arming.
   Do not alter game history, timestamps, clock balances, or camera calibration
   as part of this diagnostic pause.
2. Inspect the relevant recording and logs. Trim a clearly repetitive tail without
   asking again, keeping at least 30 seconds after the last meaningful event and
   the final image. Use `PhysicalGo/Tools/trim_recording_tail.py` with a reviewed
   `--after-frame` and `--apply`; it preserves metadata and an audit. Do not guess
   from elapsed time alone or delete images still needed to understand a hand,
   stone cleanup, delayed capture removal, or camera gap. If no tail is redundant,
   keep it and say so.
3. Leave image saving and warnings off during investigation. Re-enable them when
   the user asks to test again. Prefer arming continuous recording for the next
   game's Start button to accumulating irrelevant setup images.

Use “recording” for camera images. Preserve unrelated working-tree changes.
Keep AUSDOM AF660 calibration separate from older zoomed iPhone 11 Pro Max data.

# Camera/AI/laser work tracking

Use `PhysicalGo/Documentation/AgentGuide/README.md` to get oriented in a new chat.
Its task routes point to focused capability, subsystem and troubleshooting pages.
Keep architecture/entry-point changes in the relevant guide page; the checklist
below remains the authority for current implementation, installation and tests.

Maintain `PhysicalGo/Documentation/IntegrationChecklist.md` as the current work
list, as requested by Dave. Read it when continuing integration work and update
it after meaningful changes or tests. Distinguish implemented, offline-tested,
installed and physically validated work. A shared handoff request is not an active
dependency unless the other agent has acknowledged ownership.

# Desktop screenshot privacy

Dave requires advance notice before any desktop screenshot because confidential
information may be visible. Prefer accessibility text for controls and camera-only
frames for board analysis; never treat a desktop screenshot as calibration data.

# Shared capture storage — preparation only

Before reading, writing, relocating or cleaning up camera captures, read
`/Users/Dave/SGFPlayerClean/PhysicalGo/Documentation/CaptureStorage.md` and query
`python3 -B /Users/Dave/SGFPlayerClean/PhysicalGo/scripts/capture_storage.py --root`.
Use that shared root for new capture work; do not assume this checkout owns the
active captures. Preserve explicit historical recording paths and provenance.
The installed app currently has a different capture path; run the contract's
installed-app check before release or migration. This preparation authorizes no
data move, cloud transfer, deletion, symlink replacement, or Google Drive restart.
The app/release and laser/analysis owners must acknowledge the contract before
migration. Incorporate its build resolver into the current release source; do not
install the older canonical app just to change a path.

# Design and decision history

Before proposing a camera, geometry, gameplay or laser design change, read the
relevant entries in [DesignAndDecisionHistory.md](/Users/Dave/SGFPlayerClean/PhysicalGo/Documentation/DesignAndDecisionHistory.md).
Check previous attempts and their rejection reasons. Update the matching stable
topic ID when an approach changes, with evidence, status and the reason. Reopening
an old approach requires an explicit new premise. The integration checklist
remains authoritative for current installation and physical test state.

# Implementation priorities and decision upkeep

Dave requests a maintained, ordered implementation list. Read [implementation roadmap](</Users/Dave/SGFPlayerClean/PhysicalGo/Documentation/ImplementationRoadmap.md>) at task start alongside the current checklist. When new work, blockers or evidence emerge, add or reorder affected items with the reason and dependencies; when work is completed, superseded or rejected, remove it from the active queue and retain its ID and evidence in the disposition ledger. Reconcile the roadmap and matching stable decision IDs at meaningful checkpoints and handoff. Keep proposed, implemented, offline-tested, installed and physically validated states distinct. Do not maintain a competing current list inside an older plan. This is event-driven documentation maintenance, not authorization for scheduled jobs or hardware actions.
