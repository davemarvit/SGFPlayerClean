# Physical Go design principles

**Let people play an uninterrupted game of Go on a real board.** People place the stones. The camera follows play. When the other player is KataGo or a remote opponent, a visible dot shows where to put the reply. Two local players can record a game without guidance. Players should be able to keep their attention on the board.

This page records the intended experience. The [integration checklist](IntegrationChecklist.md) records what actually works. Read both and the [roadmap](ImplementationRoadmap.md) at the start of every Physical Go session.

## How to make tradeoffs

1. **Allow recoverable errors and correct them.** A rough first aim is useful if optical feedback can improve it. Start from the current measured motor position. A prediction can guide the first move. A fresh observation can overrule it. A neighboring stone, an incomplete outline or an imperfect landing can still tell us which way to go.
2. **Ask for only the evidence needed for the next action.** Steering needs a useful direction. A placement cue needs an unmistakable intersection. Saving a move needs evidence of the actual board change. Updating calibration needs reliable geometry. A sample can be good enough for one purpose and inadequate for another. A failure to learn should not interrupt play.
3. **Make the click a promise the player can use.** Aim promptly, improve the dot and keep it available long enough to place the stone. A momentary arrival followed by darkness is a failed hold. Distinguish first light, placement readiness, sustained indication and accepted placement. Check for an already placed stone before starting or restarting guidance.
4. **Recover locally.** If a reading is doubtful, take a fresh one. If a hand obscures the board, check what changed when it clears. Preserve the turn, pending decision, history, captures and clocks. Retry only the affected step within a bounded time. If uncertainty persists, explain the specific problem and preserve a way to continue. Never invent a move to keep play flowing.
5. **Optimize time the player spends waiting.** Measure from the player's move to recognition, then through the opponent's decision, first light and a usable cue. Do preparation while the player thinks. Reuse alignment, a running engine and monitored motor standby while their assumptions still hold. Reset only what changed. Compare first and subsequent turns separately.
6. **Keep hardware faults distinct from doubtful images.** A weak visual estimate alone should not end a game. If control is uncertain, stop the affected output, preserve the game and verify recovery before resuming it. A dark beam with powered motors is standby. Full OFF also releases motor power. Routine play should not depend on a human power cycle.
7. **Design for the whole board and the whole game.** Include crowded positions, edge and corner points, captures, early placement, changing light and hands entering the view. Solve the general failure and retain the original position as a regression case.

## Before adding or keeping a rule

- What player-visible error does it prevent? What would go wrong if the system tried, observed and corrected?
- Does the measurement describe the quantity we care about? Distinguish distance to the target from variation between readings. Check the raw pixels and units before changing a threshold.
- What is the smallest action to withhold? What evidence lets play continue automatically? What state survives?
- Replay the failure and a case where continuing would be wrong. Verify the player experience at the board before claiming a physical fix.

**Example — F6.** The combined dot estimates stayed within 1.11 camera pixels of one another. Individual patches selected inside the last group spanned 12.47 pixels. The player heard the click and saw no lasting dot. The design question is whether the indication still unambiguously identifies F6. A numerical limit is one way to answer that question, subject to testing. [Measured example](F6PixelEvidence.md)

## Keep this page small

When Dave clarifies a lasting principle, update it here and record the reasoning under the relevant stable ID in [decision history](DesignAndDecisionHistory.md). Use [system operation](SystemOperation.md) for current mechanisms and impact checks, the [checklist](IntegrationChecklist.md) for release and test state, and the [roadmap](ImplementationRoadmap.md) for priorities. Keep dated progress and tuning constants out of this page.
