# AI play clock layout

## December 16 — D8, E6 and interrupted clocks tested offline

Candidate native `952df57` and host `f5352a8` are offline changes. Installed Physical Go 0.336 build 337 (`091bee9`) and host `c36c3c5` still exhibit the failures. No install, reset, calibration change, retrospective clock edit or physical retest.

An observed hand exit can survive Pause and Resume in the running AI session. Bind it to a uniquely located legal change, turn, session and camera context. Apply the accrued balance only on confirmation of that move. A later reach or contradictory board invalidates the earlier estimate. Cold restart cannot recover it. The suspended interval is excluded. AI receipt starts human time including mirroring. Online clocks remain server-owned.

Do not infer the human press time from the delayed acceptance frame. For an interrupted move confirmed on Resume the engine starts at confirmation, avoiding any charge during suspension.

[D8 and E6 offline report](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d8-fix/Result.md>)

## December 16 — White 92 saved, Black 93 D8 paused after two interruptions

White accrued 57.205 s before the first pause, including roughly 27 s after clearance. Resume used acceptance because the original exit was lost. Black accrued 1.108 s until the reply. AI receipt started White’s next 70.119 s through the D8 pause. No clock correction was made.

Hand withdrawal remains the intended human clock press. The interrupted White 92 trial exercised the fallback. Online server clocks remain authoritative.

[D8 trial and offline evidence](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/w92-live/Trial.md>)

The AI play view follows the local two-player layout: two large clock cards,
move totals below them and a prominent central Pause/Resume button. Each card
names the stone color and You or KataGo. Clock options can switch display sides
or open a larger clock sheet. These are presentation settings only.

Board coordinates appear on all four sides, using the existing shared Go label
generator (including skipped I) and the same display rotation as the stones.
The human/local board already used that generator; camera pixels and calibration
are unaffected.

The clocks explicitly show **elapsed practice time**, counting up. Their values
and highlighted side come directly from `PhysicalAITiming`; they do not infer a
turn from the screen marker or pending physical placement.

**Offline candidate.** AI reply receipt starts human time, including aiming and
placing the AI stone. The camera can measure a human hand leaving the board
before it can identify the stone. On confirmation, apply that exit time. Use
the observed transition from hand present to clear when there is no motion
estimate, and use acceptance time if the camera missed the exit. An empty
withdrawal keeps the same turn. No provisional press is saved.

Passes and the practice pause for two or more captures are unchanged.
The online server remains authoritative for online clocks. [Dot and clock test report](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/dot-only/Result.md>)

Placement and capture instructions remain visible. Connection/laser status and
camera warnings remain in the primary play view. Timing explanations, laser
centering hints and test/practice controls are grouped below the board. The board
uses the same viewport-derived height budget as local play.

Sources:
- `Sources/PhysicalAIClockView.swift` owns clock layout and calls existing game
  pause/resume actions.
- `Sources/PhysicalAIClockFace.swift` renders supplied clock values only.
- `Sources/PhysicalAIView.swift` embeds the panel and groups secondary controls.

Installed in 0.260/build 261 on November 24; first-launch accessibility smoke
confirmed the controls with the saved game paused. The original offline UI work
below was separate from camera delivery and did not access the live game,
camera or controller. Light/dark clock-card previews are stored
outside Git in `work/ai-play-clock-layout-20261124` in the integration workspace.
They are rendering checks, not a live gameplay acceptance test.

Original isolated-branch verification (superseded build, retained evidence): 278 AI laser lifecycle/clock/dark-frame checks, 133
guidance-fault continuity checks and 680 four-edge label checks passed. The
final shared-runtime identity is
`313863f995b27b5118f3c66fa805c93d9e06982e412387207846c7dbd553e9dc`.
Offscreen full-play previews use an isolated paused synthetic game and verify
0°/90° rotation and a compact board height; no live app was controlled.

## First-light stone click

The existing first-confirmed-illumination event still plays at most one click
per AI move. Refinement, retries of the same pending move and centering hints do
not replay it. The UI now exposes a dedicated enable switch, volume slider and
**Test click** in AI settings and the play view's timing/sound options. Testing
the sound does not activate the laser or alter the game.

`PhysicalAIMoveClick` owns a separate persisted preference. On first use it
preserves the prior clock-audio volume, then subsequent clock-volume or warning
feedback changes cannot mute the move cue. `StonePlacementAudio` continues to
prepare/play on its background queue and now reports missing-asset/playback
failures. Optional latency tracing records cue requests and playback results.
A successful playback-start result does not prove the user heard it: macOS's
selected output, system volume and connected headphones still control routing.

The focused `--ai-move-click-test` checks preference migration, warning
independence, mute controls, preview and asset-failure reporting with injected
audio only. No sound is played by this test. Installation is complete; audible
validation through the selected AirPod Pro 3 output remains pending.

Audio follow-up verification passed 13 dedicated preference/audio checks, 278
laser lifecycle checks, 133 guidance continuity checks and eight build-registry
checks. The final control also compiled and rendered offscreen after removing
dense volume-slider tick marks. Test/preview audio was injected; no sound was
played during those isolated checks. Later installation and first-launch results
are recorded in [IntegrationChecklist.md](IntegrationChecklist.md).
