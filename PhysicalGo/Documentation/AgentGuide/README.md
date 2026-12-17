# Physical Go: start here

**Start every session with the [design principles](../DesignPrinciples.md).** Read the current [checklist](../IntegrationChecklist.md) and [roadmap](../ImplementationRoadmap.md) next.

[Restart and play](../RestartAndPlay.md) maps repeated alignment, recognition and safety checks. Consult the relevant rows before changing any of those paths.

This guide explains the project for a new chat or a human reader. Read only the
pages relevant to the task; the source links are entry points, not an exhaustive
file inventory. Updated November 24, 2026 from inspected code, repository
documentation, shared laser handoffs and the current integration conversation.
No tool for reading other historical chats was available. Historical claims are
therefore grounded in the durable project records, not a purported review of all
past conversations.

**Read the [current integration checklist](../IntegrationChecklist.md) before
acting.** It owns current implementation, validation, installation and hardware
state. This guide owns architecture and reading routes. A source change, passing
offline test, installed binary and successful physical test are four different
facts.

Before redesigning a subsystem, read its entries in the [design and decision history](../DesignAndDecisionHistory.md). It records prior attempts, rejection reasons and evidence gaps. Update the relevant entry when a decision changes.

Read the [implementation roadmap](../ImplementationRoadmap.md) when choosing work. Keep its order, dependencies and completion ledger current as tasks emerge or finish; update matching decision IDs and reconcile it before handoff. The checklist still owns installation and physical state.

For normal game operation and the impact review before changing behavior or interfaces, read [How Physical Go works](../SystemOperation.md). Update it with the same change; the checklist and roadmap keep their separate authorities.

## Resume in five minutes

1. Read the application [AGENTS.md](../../../AGENTS.md) and the checklist's current
   checkpoint and immediate next steps. Preserve game history, clocks and
   calibration; do not infer current hardware state from an old chat.
2. Inspect both repositories' branch, status and recent commits. Check the
   installed app/firmware separately. Read the authoritative
   [checklist](../IntegrationChecklist.md) and
   [current release manifest](</Users/Dave/Documents/SGF PLayer/work/feedback-play-release-20261124/current-release.json>)
   for installed identities, setup qualification and current execution state.
   Use the installed-source worktrees named in the checklist; the canonical
   repositories carry current documentation but older runtime code.
3. For laser work, read the latest shared outgoing and incoming handoff files.
   A request is not an active dependency until the other agent acknowledges it.
4. Select a page from the table below. Follow its source links and targeted
   regression suite before changing the relevant subsystem.
5. Before physical work, establish the current hardware owner and verify the
   moved setup/calibration. The root integration chat is the sole hardware owner
   unless ownership is explicitly transferred. Other agents work offline.

For capture paths or future cloud storage, first read [Capture storage contract](../CaptureStorage.md). Query the shared registry; do not infer the data location from a worktree. Use that contract for current owner acknowledgements, active storage and historical access; this architecture guide does not set migration status.

| Immediate concern | Read |
|---|---|
| Next attended test, preserved game and candidate inclusion | [Consolidated physical test plan](../NextPhysicalTestPlan.md) |
| Where decisions live; how components connect | [Architecture and state ownership](Architecture.md) |
| Historical overnight results, diagnostics and adaptive-map experiments | [Software results and rollback](../OvernightSoftwareResults.md) |
| Structural weaknesses and incremental improvement priorities | [Independent architecture/process review](../ArchitectureReview.md) |
| Wrong camera, hand not clearing, missed stone, glare, stale image | [Camera and recognition](CameraRecognition.md) |
| AI speed, legal moves, turn transitions, clocks, saved games | [Game, AI and clocks](GameAIClocks.md) |
| Local recording, unresolved chronology, corrections, scoring | [Recording, review and scoring](RecordingReviewScoring.md) |
| Laser doesn't appear, holding/cooling, firmware, calibration | [Laser control and calibration](LaserControlCalibration.md) |
| Ambiguous stone, captured stone, wrong/illegal placement | [Markers and physical corrections](Markers.md) |
| Workflow stages, duration policies, timestamp schema and logging gaps | [Workflow timing contract](https://github.com/davemarvit/DYNAMIXEL-Go-Pointer/blob/a4867ea1f713648aee7b817127411750c89903ef/Firmware/Experiments/WorkflowTiming/README.md) — reviewed model with opt-in host adoption; use the checklist for integration and activation status. |
| Build, targeted tests, source hash, repository workflow | [Development and validation](DevelopmentValidation.md) |
| A specific failure or unresolved investigation | [Troubleshooting and known problems](Troubleshooting.md) |

## Repositories and durable records

Use [NextConversationHandoff.md](../NextConversationHandoff.md) for exact active
source paths and launcher pins, and [DocumentationIndex.md](../DocumentationIndex.md)
to distinguish operating guides, proposals and historical evidence. Do not rebuild
from the canonical directory below without checking it matches the desired runtime.

| Location | Responsibility |
|---|---|
| `/Users/dave/SGFPlayerClean` · [GitHub](https://github.com/davemarvit/SGFPlayerClean) | Native macOS applications, Go model/engine, camera recognition, game decisions and app-side bridge. Physical Go lives under `PhysicalGo/`. |
| `/Users/dave/Personal/Fab Files/DYNAMIXEL Go Pointer` · [private GitHub](https://github.com/davemarvit/DYNAMIXEL-Go-Pointer) | Pointer firmware, Python hardware bridge, optical setup, host/native tests, mechanical design and assembly records. |
| [IntegrationChecklist.md](../IntegrationChecklist.md) | Current work list, accepted behavior, latest installed/physical checkpoint. |
| [LivePositionIssues.md](../LivePositionIssues.md) | Numbered problem cases and chronological investigation/validation record. Later entries can supersede earlier conclusions. |
| [Shared outgoing handoff](</Users/dave/Personal/Fab Files/DYNAMIXEL Go Pointer/Firmware/AI play integration reply.txt>) / [incoming handoff](</Users/dave/Personal/Fab Files/DYNAMIXEL Go Pointer/Firmware/AI play integration response.txt>) | Cross-chat coordination. Check dates and explicit ownership acknowledgements. |

The pre-holding checkpoints were app `e8b2b14` and laser `1060bef`, both pushed.
Development then moved to `codex/monitored-gameplay-holding` in both repositories.
Use Git to inspect what followed; do not reset a later working tree to these
checkpoints merely to match this guide.

## A useful new-chat prompt

> Continue Physical Go work in `/Users/dave/SGFPlayerClean` and the laser project
> in `/Users/dave/Personal/Fab Files/DYNAMIXEL Go Pointer`. Read both AGENTS.md
> files, `PhysicalGo/Documentation/AgentGuide/README.md`, the current integration
> checklist and latest shared handoffs. My immediate task is **[specific task]**.
> Inspect current branches and installed/runtime state before acting. Preserve
> game/clocks/calibration and coordinate exclusive hardware ownership. Distinguish
> implementation, offline tests, installation and physical validation in the result.

Add the user's current readiness and physical changes to that prompt. An old
authorization or old camera/laser photograph is not evidence that equipment has
remained in the same place.

## Maintaining this guide

For a recurring symptom, start with the [bug and fix history](Troubleshooting.md#bug-and-fix-history). At incident and release checkpoints, use a lower-cost agent when available to compare similar failures and draft updates. The integration owner verifies the evidence and records the outcome.

Update the relevant page when responsibility, a contract or a source entry point
changes. Put current task status in the checklist and incident evidence in
LivePositionIssues. Link detailed protocol/test plans instead of copying their
full contents. Keep proposed features labelled as proposals until implementation
and validation are recorded.
