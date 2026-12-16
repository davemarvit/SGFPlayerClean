# Troubleshooting and known problems

[Start here](README.md) · [Current status](../IntegrationChecklist.md)

This page is a navigation aid. The checklist owns current open/closed status;
[LivePositionIssues.md](../LivePositionIssues.md) covers earlier incidents.
The linked trial reports preserve recent evidence.
Do not turn a plausible explanation into a diagnosed cause without reproducing
or measuring it.

## Bug and fix history

**Start with what the player saw.** Find the closest symptom below, then match the failing step, motor or camera evidence and deployed version. A different step with the same symptom is a possible variant. Call it a regression when an earlier passing case fails again under comparable conditions. A clean restart alone cannot establish a fix. Each linked report gives the original observations and the checks available at that checkpoint.

[Motor startup](#motor-startup) · [Dot disappeared or never arrived](#dot-disappeared-or-never-arrived) · [Stone and board recognition](#stone-and-board-recognition) · [Time and recovery](#time-and-recovery) · [How to update](#maintaining-the-history)

### Motor startup

Search for `write_readback`, register 116 or the first character after `R=`. P is the goal check immediately after writing. V is the second check while released. E is the first check under torque. D is after settling. A position reading alone cannot tell us what the motor stored as its target. In GT1 and GT2, velocity precedes torque.

| ID and symptom | What separates this case | Change and regression evidence |
| --- | --- | --- |
| M01 · R4 says moving at startup | Released tilt at 2114 with velocity +2. No proven target mismatch. | [d6a929a](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/r4-hold/Result.md>) captured a fresh position before engagement. Simulated settling reached 2121. The parked physical start and pointing passed. |
| M02 · J3 one count off | [Motor 1 requested 1577, read 1578](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/j3-current-1/Result.md>). The old WRITE record predates P/V stage reporting. | [5b1cb25](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/j3-recovery/Result.md>) allowed two one-count retries while released. Installed. It could still stop after engagement or after repeated failures. Compare M04 and M05. |
| M03 · Generic error, no values | [N6 and Q7](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/n6-readback/Result.md>), [F6](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/white56-3/Result.md>) and [F7](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/f7-fault/Result.md>) lack the necessary register details. At F7 a partial thermal message could delay a diagnostic until shutdown erased it. | Host 5f7753d retained available context. [f9d2dba](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/f7-controller/Result.md>) preserved the terminal packet, rechecked V and confirmed the position before torque. Both later C3 faults recorded exact tuples. F7’s original stage remains unknown. |
| M04 · C3 stops at E | [1692 → 1691 on motor 1](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c3-contrast-1/Result.md>) after engagement on f9d2dba. The prior released-only fix did not cover this phase. | [6778258](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c3-engage/Result.md>) added a fresh check and one verified release for a stationary axis. Installed. [Engagement replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/host/Firmware/Host tests/ColdStartupRepeat/run_c3_engagement.py>) covers both directions, refusal on movement and repeated failures. Physical recovery unproven. On 969abc8 the same fault recurred. [Motor 1 recurrence and offline reproduction](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c3-resume-2/Result.md>) matched two initial refusals with no retry logged. A separate GT1 cannot prove direct position or speed. [Motor 1 settling tests and refusal records](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c3-settle/Result.md>) shows both explanations recovering on 75ae752 when readings settle. Installed. Physical E recovery remains open. See M07 for the subsequent P stop. Inspect goal_retries, first_goal_refusal and the first fault before reset. |
| M05 · C3 stops at P | [2352 → 2353 on motor 2](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c3-engage-1/Result.md>) while released on 6778258. The same packet can follow exhaustion of the two retries or a first failed prime after release. A successful start also showed both positions. | [969abc8](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c3-prime/Result.md>) retries ±1–3 up to five times and logs the path. [Released replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/host/Firmware/Host tests/ColdStartupRepeat/run_c3_prime.py>) recovered all five matching simulated paths on subsequent agreement. Persistent and ±4 failures stopped. Installed. [Attended C3 and restart replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c3-prime-1/Result.md>) logged three position retries and three consecutive one-count goal discrepancies before successful engagement. Larger errors remain offline only. |
| M06 · One count during dark standby | Acknowledgment for F4 sample 199 was refused while already holding. The two positions were missing. This was a host check, outside startup. | [F4 evidence](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/f4/Result.md>) tests one-count variation against the original stationary dark pose. Later hold succeeded. The original discrepancy remains unconfirmed. |
| M07 · Motor 1 P budget exhausted | [Motor 1 released retry limit and offline replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c3-settle-1/Result.md>) records seven retries before engagement, P V S P P V S then P refused. Related to M05. M04 occurs after torque. | 75ae752 confirmed first refusal logging. Separate the primary fault from a later obsolete renewal warning. [One-count engagement and correction tests](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c3-window/Result.md>) covers the P, V and S paths on a2eb9d3. Compare O and W before torque, H for powered observations, N for one corrective command and Q for subsequent checks. Persistent alternation after the correction must stop. Installed. Physical window recovery unverified. See M08. |
| M08 · Motor 1 E settle_p | [Installed one-count fix and post-engagement replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c3-window-1/Result.md>) records four P retries then ordinary engagement, E and five T checks. Same packet as M04. M07 recovery never ran. | Inspect direct position and velocity. T carries forward the E readback. Only one powered goal read. No release or nudge. Reproduced on installed code offline. On 8b3fa36 compare fresh J readings before any N correction, then require Q checks and the final quiet hold. Installed 8b3fa36. Latest start needed only one P retry. Powered branch still untested. See L11. [Ordinary engagement, sensitivity history and offline tests](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c3-powered/Result.md>) |

### Dot disappeared or never arrived

First establish whether there was light, a usable location, a click and a sustained hold. Those are four separate events. If a second startup failed, keep the first interruption and the restart fault as linked events.

| ID and symptom | What separates this case | Change and regression evidence |
| --- | --- | --- |
| L01 · F7 darkened and restarted | A fresh frame arrived within 22 ms, but the proactive standby request omitted the camera recovery reason. The restart later hit M03. | [f9d2dba](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/f7-controller/Result.md>) sends the same reason on both paths. Replay exercised the handoff. [Earlier reset success](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/f7-retry-1/Result.md>) preceded the fix. |
| L02 · E3 darkened during recovery | Native joined standby, but four comparisons spanned 391 ms of the required 450 ms. The old deadline expired while evidence was arriving. | [Paired recovery update](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/e3-fix/Result.md>) allows up to 2.5 s from the original trigger. The simulated 1.61 s verdict restored the target. A missing reason still stopped. |
| L03 · F4 click without a visible dot | [Readiness was reported](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/white70/Result.md>), then the camera check interrupted the hold. Investigate registration on a crowded board even when the interior looks stable. | [F4 registration and hold](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/f4/Result.md>) replayed the edge failures. Dave later saw the dot, 32 adequate reports spanned 53.27 s and F4 was accepted. |
| L04 · C3 stops after a second stone encounter | [Sequence 15](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c3/Attended.md>) improved from 0.502 to 0.352 cells. A one-use recovery flag blocked the next correction. | [4059e85](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c3-progress/Result.md>) uses measured progress to continue steering. The 0.30-cell limit governs the cue. Replay passed. Three visible steps from D3 led to a physical C3 cue. See L09 for the interrupted continuation. |
| L05 · C3 red signal fades | [Sequence 29](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c3/Attended.md>) retained a bright core across Black D3 while red support fell to 2/7. Red loss alone cannot identify a surface. | [60eb83e](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c3-contrast/Result.md>) uses the dark view and repeated compact returns for coarse direction. Original C3 replays passed, competing F7 reflections still failed. Installed. C3 reached a cue in L09. The contribution of the pale-spot path is unconfirmed. |
| L06 · One bright spot split into pieces | N6 red fragments touched opposite sides of one clipped core during an established hold. Independent rival cores are a separate case. | [df8d650](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/n6-core/Result.md>) checked the shared core and prior center. [Later N6 hold](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/n6-core-4/Result.md>) gives the attended outcome. |
| L07 · A single patch rejects the dot | At S4, one merged image skewed rough steering. At F6, the order of five patches changed the decision to remeasure a confirmed hold. | [08bfef1 at S4](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/s4-consensus/Result.md>) used six agreeing centers including the newest for direction. [4e05c93 at F6](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/f6-order/Result.md>) permitted remeasurement in all 120 test orders. Neither result alone authorizes a cue. |
| L08 · Q7 has no clear path beside R7 | The same Black stone appeared twice. An exact polygon match failed again when refinement changed its outline by 0.0602 cells. | [39fb068](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/q7-duplicate/Result.md>) handled exact duplicates. [81a9ede](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/q7-refined/Result.md>) used corroborated same-stone outlines. The [next failure](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/q7-hull/Result.md>) involved a generated polygon, a different check. |
| L09 · C3 disappears after the click and returns on D3 | [Attended C3 and restart replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c3-prime-1/Result.md>) shows 5.597 s to dark standby. Same motor position on return. Host traveled back to its initial estimate. Frame 537 identified D3. | Variant of L04 across camera standby. Replay retained the previous stone attempt without continuous visible progress. Omitting the earlier encounter reached the planner. Host 7d2f387 checks the held pose before travel and allows fresh measured corrections on the resumed light. [C3 restart fix and pixel replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c3-resume/Result.md>) reproduced the original refusal and passed the correction check. Installed in b14fb7e. Both new trials stopped before light. Physical restart validation pending. [Motor 1 recurrence and offline reproduction](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c3-resume-2/Result.md>) |
| L10 · Rigid wood disagrees with dark grid | [Host installation and dark grid check](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c3-resume-1/Result.md>) reproduced frame 114 before travel. All six later frames passed. | Compare distributed support on fresh views under identical limits. No physical shift established. Automatic retry unverified. |
| L11 · C3 or F7 reports competing spots | [C3 and F7 camera replay and motor installation](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c3-powered-1/Result.md>) and [C3 and F7 pixel comparison](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c3-powered/SpotEvidence.svg>) show red pieces touching a stable bright center. C3 counted the same red area twice in three frames. F7 had insufficient red around the center in three frames. | [C3 and F7 split dot fix and replays](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c3-core/Result.md>) · 9a91e9f installed in 379ac2b. Look for gameplay_split_core_resolved after five and seven competing frames. Require all seven steady centers and check for independent sources. L06 ran first. L05 covers weak red. C3 was accepted and B3 indicated without this branch. Await a natural split. [Installation and Black C3](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c3-core-1/Result.md>) |
| L12 · No cue after withdrawing an empty hand | Simulated hand standby returned toward nominal aim. Uncertain targets also counted as empty. [Dot simulation](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/dot-hand-return/Result.md>) | G1 physically returned to adequate after two hand flags. Trigger pixels unavailable. [Attended G1 and B4 evidence](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/g1-live-1/Result.md>) |
| L13 · G1 measured but rejected | Five frames agree on a visible dot 3.15 pixels inside the configured polygon. The mapped wood extends farther. No lit correction occurred. | Installed d772d77 corrected G1 visibly on sequence 34. Black G1 was accepted. [Attended G1 and B4 evidence](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/g1-live-1/Result.md>) |
| L14 · Dark detector timeout | G1 frame 163 and D4 frame 191 hit the 350 ms wait. Host 2a3c1e2 retried on a fresh frame at C7. Both calls timed out. [C7 trial and timing](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/dot-live-1/Result.md>) | Retain both child records and original images where available. Compare wait, cleanup, exit and output. Exit 0 at cleanup cannot prove a timely result. [Detector replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/dot-live/detector-analysis/Result.md>) |
| L15 · D4 stops before light with a motor holding message | [D4 frame 173 and replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/b4-continue-1/D4.md>). Both axes settled. The native detector was uncertain. One of 25 center samples was 201, just above 200, despite exposed wood and three clear grid lines. Later views passed. | Installed in 2a3c1e2. Both D4 replays passed and the physical test reached light. Check exposed wood against the saved position and stone outlines. [Host installation and packaged tests](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d4-live/Install.md>) |
| L16 · Verified dot disappears and returns with hands clear | D4 requests 36 and 41, earlier B3. camera_frame_stale includes camera_preexpiry_standby. [D4 interruptions and acceptance](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/d4-live-1/Result.md>) | Native 0f2e5e6 installed in 335. C7 had three interrupted holds and one acquisition stop. Compare the next handoff to previous capture + 460 ms. [Host guard timing](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/dot-live/host-analysis/Result.md>) Compare camera_direct_safety_ready, laser_safety_live_handoff, mirror completion and host read. Separate hand, controller and optical stops. [Camera interruption replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d4-hold/Result.md>) · [Earlier interruptions](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d4-hold/history/Result.md>) |
| L17 · Possible placement suppresses the cue on an empty target | D4 request 15, stone_seen_at_target followed by 135 empty readings. [D4 interruptions and acceptance](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/d4-live-1/Result.md>) | Open. Inspect the initial signal and the conditions for clearing it. Keep separate from the later camera interruptions. |
| L18 · A verified dot goes dark during approach | Compare verified_dot_changed with the earliest hand and standby events. In build 335 the only alert came 158 ms after standby. Request 51 was still approaching with no reference. | Twenty simulated returns passed. C7 relit once after hand withdrawal. Track L16 for the next interruption and L14 for subsequent dark recovery. A change-first stop and repeated returns still need evidence. [C7 trial and timing](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/dot-live-1/Result.md>) |

### Stone and board recognition

| ID and symptom | What separates this case | Change and regression evidence |
| --- | --- | --- |
| C01 · E3 placed, D3 ambiguous | A single off-center disk covered E3 and missed the neighboring crossing. Review independent color and coverage before asking for adjustment. | [E3 replay and attended result](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/e3-fix/Result.md>) checked a unique new disk and margin. Existing E3 was accepted once without issuing a new point command. |
| C02 · D3 placed, C3 ambiguous | [235 observations](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d3-live/Result.md>) favored D3, but its outline fell below the earlier quality threshold. A neighboring empty crossing was visible. | [Native build 329](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d3-accept/Result.md>) used the dark view, exposed grid and both centers. Existing D3 was accepted once and White D2 followed. |
| C03 · C3 empty, dot refused before light | After C02, the host checked vacancy for a new target. The neighboring D3 outline was missing even though wood and three grid arms were visible at C3. | [54410d5](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c3/Result.md>) added a narrowly scoped vacancy check. [Both attended checks passed](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c3/Attended.md>) at frames 187 and 141. Later aiming stops are L04 and L05. |
| C04 · Resume waits for alignment | Separate an initial native alignment wait from a host registration refusal and from a new stone. Verify the same pending move and the actual time of successful Resume. | [D3 registration](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d3/Result.md>) replayed adjacent edges. [C3 startup](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c3-engage-1/Result.md>) passed after a fresh manual alignment retry. That success does not prove the fallback ran. |
| C05 · Hand remains or old camera image returns | Check outline clearance at R13 and stream identity separately. Repeated frame numbers across sessions can fetch an older image. | [Historical checks](#important-investigation-conclusions-and-limits) cover a partial physical R13 check and the 0.252 stream cache fix. A same-session interruption needs independent evidence. |
| C06 · B3 placed, A3 unresolved | [B3 edge investigation](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c2-continue/Result.md>) reproduced the stop. All 245 readings favored B3. The A3 center was exposed despite B3 darkening seven samples. The C02 check requires an interior crossing. | Native 09c5968 included in installed build 330. Build 332 accepted B3 once with four fresh A3 wood observations. See C11. [Attended B3 and B2 evidence](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/hand-recovery-2/Result.md>) [Build 330 installation and test preparation](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c07-hand/Install.md>) Verify edge ink and exterior wood or the projected silhouette with a unique strong target. Check edgeProfiles and projectedEmptyNeighbors. B5 lacked independent target evidence. [B3 edge change and far-edge study](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/b3-edge/Result.md>) |
| C07 · Hand remains after edge stones removed | The frozen A12/B12 pair projected across the wood. Its removal reproduced the broad edge hold. A17/B17 occurred during movement. Compare C05, R13 and A18. [C07 implementation and offline results](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c07-hand/implementation/Result.md>) | Build 330 installed. Build 330 failed other hand cases C08 and C09. Actual pair removal remains unverified. [Build 330 installation and test preparation](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c07-hand/Install.md>) Check for two agreeing views of rim, wood and ink and for another crossing. A dark sleeve can blend into a Black stone. Preserve both AI Games hand-clearance-stall JSON snapshots promptly, including while paused. Replay the checkpoint, original camera time and empty reference. Never clear by time alone. |
| C08 · Stationary fingertip missed | A12 finger present in 578 and 596, reported clear. Both tracker versions lost the ordinary outline. [Build 330 attended hand check](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c07-hand-1/Result.md>) | **Build 332 paused check detected the fingertip.** [Build 332 installation and trial preparation](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/rim331/release332/Install.md>) At the measured rim, a faint color change can support a solid crossing. In the late-start 331 replay the installed tracker missed 42 of 55 sampled contacts. The candidate held all 55. [A12 repair and both camera replays](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/rim331/Result.md>) C08 recurred. The short rim contact was missed at 316. The repeat triggered briefly, then cleared while the finger remained. Only 2 of 34 sampled crossing views at 1134–1224 reported a hand. [Build 331 attended hand check](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/hand-recovery-1/Result.md>) Check diagonal support at the measured rim and merged shadow position. Retain the original entry crossing. Preserve full support during learned-color reacquisition. [Hand replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/hand-recovery/Result.md>)  Build 332 paused check detected the bare fingertip at 394–527 and cleared at 528. The cuff held at 2783–2842. [Hand test](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/hand-recovery-2/HandTest.md>) |
| C09 · Hand remains after lighting change | No pose, broad brightened area, false hold after off-board test. [Build 330 attended hand check](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c07-hand-1/Result.md>) | **Build 332 paused check cleared after withdrawal.** [Build 332 installation and trial preparation](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/rim331/release332/Install.md>) The tracker can verify exposed printed texture against the independent empty board when the frozen background disagrees. Both fresh observations and the existing coverage, dark surface and flat-strip checks remain required. The already stuck 331 checkpoint took 33.5 seconds of sampled camera time to clear. [A12 repair and both camera replays](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/rim331/Result.md>) C09 recurred after withdrawal. The camera showed exposed wood, yet 480 consecutive aligned readings reported a hand over 67.703 seconds. The largest changed region brightened from 144 to 175 relative to the stored background. [Build 331 attended hand check](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/hand-recovery-1/Result.md>) Verify two matching registered views of exposed wood and preserved local texture across the full board. Never release by duration. Keep both snapshots. [Hand replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/hand-recovery/Result.md>)  Build 332 cleared after withdrawal in the paused check. The first hover/cuff recording had an lsof gap; the repeat showed a brief hover transient at 2648–2649, then clear. Lighting-change performance remains untested. [Hand test](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/hand-recovery-2/HandTest.md>) |
| C10 · Bright wood counted as White | External fixed-brightness board helper flagged different empty points on 843 and 1690. [Build 330 attended hand check](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c07-hand-1/Result.md>) | The external helper was prepared for the 331 trial. Use current color, footprint and printed-grid checks. Require three fresh aligned clear views. [Board comparison](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c10-helper/Result.md>)  The independent helper still showed uncertain wood readings before three full matches at 3377/3385/3394. Further pre-resume full matches were 6073/6081/6090. Retain the helper uncertainty as a separate limitation. [Hand test](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/hand-recovery-2/HandTest.md>) |
| C11 · White B2 blocked by diagonal A3 | All 119 blocked readings identified White B2. A2 was clear. A3 was uncertain. Compare C06. Check the accepted B3 baseline, the human outline, the changed target and the neighbor evidence separately. | Build 332 physical stop. [Build 333 installation](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/b2-fix/release333/Install.md>) passed the live B2 check on Resume. [B2 and G1 attended result](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/b2-continue-1/Result.md>) Native 2fcf1e5 tested offline with both outlines in play and on Resume. Check freshEmptyPlacementNeighbors, edgeProfiles and locatedPlacementPoints. Verify one accepted move before Black 81. [B2 repair and qualification](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/b2-fix/Result.md>) |
| C12 · Second same-color candidate | Distinguish an uncertain crossing from a second labeled stone. Compare historical E7/F6, A12/H6, captures, fast replies and physical evidence beyond the intersection. | Investigation only. In game D710D336, 187 distinct captured times across 24 moves met the history comparison. H6 sometimes scored 0.958. Positive alternatives still block. [Previous games and other modes](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/b2-fix/Scope.md>) · [Earlier game audit](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/b2-prior-ai/Result.md>) |
| C13 · Black B4 blocked by A3 | All 214 ambiguous readings identified B4 alone and left only A3 unresolved. Each recorded wood outside A3. B3 was orthogonal and B2 had an outline. B4 is diagonal and the two retained fits scored 0.761 and 0.758 below the 0.78 admission threshold. The current frame reached the edge check. The separate appearance comparison flag does not establish an image omission. | [Build 334 installation](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/b4-fix/release334/Install.md>) includes 7c05ce8. B4 passed at the board. [B4 physical confirmation](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/b4-continue-1/B4.md>) Compare C06 and C11. Check placementSupport, signedTarget and strongestOther where history is available, then freshEmptyPlacementNeighbors and edgeProfiles. A narrow strip can have a high score. Verify body width and any competing changes. [B4 repair and offline results](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/b4-fix/Result.md>) [Attended G1 and B4 evidence](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/g1-live-1/Result.md>) |

### Time and recovery

| ID and symptom | What separates this case | Change and regression evidence |
| --- | --- | --- |
| T01 · White charged before Black’s cue | Compare saved elapsed values around each attempt, distinguishing paused alignment time, engine time, failed startup and play. | [First two C3 refusals](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d3-accept/Result.md>), [two optical attempts](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/c3/Attended.md>) and [7.585 s startup increase](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c3-engage-1/Result.md>). [Attended C3 and restart replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c3-prime-1/Result.md>) added 54.717 s through camera standby and restart. Open under TIME-01. Preserve actual balances. The subsequent E stop added 6.576 s before a cue. See M08. The prior P stop added 7.644 s before light. See M07. The preceding two attempts charged 13.745 s and 7.084 s before light. [Motor 1 recurrence and offline reproduction](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c3-resume-2/Result.md>) L11 added 33.036 s before a cue. White gained 52.787 s through C3 acceptance and 122.055 s after the B3 decision. [White C2 and Black B3](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/c2-continue-1/Result.md>) |
| T02 · Invalid telemetry age | A negative calculated motor age can come from clock drift. A later camera freshness stop has a different source. | [Thermal run and clocks](#important-investigation-conclusions-and-limits) records the change to causal acknowledgments and what the subsequent run could establish. |
| T03 · Long wait for a reply | Separate time before the request, dark travel, first light, centering and cue. A restart can add several stages to the same turn. | [Seven-turn review](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/turn-review/Review.md>) and [White 56 changes](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/white56/Result.md>) distinguish preparation costs from movement. Verify with original turn timestamps. |

### Maintaining the history

This is a symptom index. The [checklist](../IntegrationChecklist.md) owns the installed state, the [roadmap](../ImplementationRoadmap.md) owns priorities and the [decision history](../DesignAndDecisionHistory.md) owns design rationale. Coverage begins with recurring issues from December 11–14 and selected older incidents. See [the earlier chronology](../LivePositionIssues.md) for other incidents.

At each new fault, fix, installation or attended result, use a lower-cost agent for the read-only history search and draft when available. The integration owner checks the evidence and updates this table at handoff. No scheduled job is needed.

1. Search by symptom, exact error, failing phase and nearby coordinates. Compare the deployed versions and the closest passing and failing fixtures. For earlier reports search the [execution](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution>) and [attended](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended>) folders for the exact term in Result.md.
2. Reuse the ID for the same defect. Link a related ID for a new variant. Record an unconfirmed cause as open. Preserve the original failure and explain which earlier change failed to cover the new case.
3. Add the fix version, reproducer or test, a nearby case that must still be refused and the observed result. Distinguish an offline pass, installation, a clean live run and a live recovery that actually exercised the fix.
4. Replay the earlier example and the new case together when possible. If a previous pass now fails on comparable evidence, record the last good and first failing versions. Update the corresponding stable decision and roadmap entry.

## First response to a reported malfunction

Follow the application [AGENTS.md](../../../AGENTS.md). When the user reports a
stuck app, wrong board reading, failed setup or another malfunction, first stop
recording image saving and silence warning feedback:

```sh
osascript PhysicalGo/Tools/pause_recording_for_diagnosis.applescript
```

Verify continuous/automatic recording and next-game arming are off. Preserve game
history, timestamps, clock balances and calibration. If the UI changed, inspect
and operate the equivalent controls; a script exit alone is not proof of success.

Inspect the relevant recording and logs. Trim only a demonstrably repetitive tail,
keeping at least 30 seconds after the last meaningful event plus the final image,
using the documented trim tool and its audit. Do not remove evidence needed for
a hand transition, stone cleanup or camera gap. Leave saving/warnings off during
investigation; re-enable them when testing is requested. Prefer next-game arming
to recording irrelevant setup time.

## Historical investigation route for November 29–30

Read [the overnight fault and historical-architecture review](../OrdinaryPlayOvernightReview.md)
for the November29–30 lifecycle repairs,267-move baseline, timing decomposition,
synthetic coverage and remaining evidence gaps. Use the checklist for installation
and current board state; the findings below are historical.

## Historical reliability findings — November 24

- The 600 ms camera-evidence expiry is still open. Read
  [the measured pipeline and proposed fixes](../CameraFreshnessReliability.md).
  Background IO fixed one blockage; later expiry and handoff failures were distinct.
- 0.260/host `1ae717e` adds bounded `transitioning` and pauses an unrecoverable
  own-game outage. It does not enlarge camera/status freshness limits or prove
  sustained physical recovery.
- Camera/laser-to-board alignment changed after the successful calibration. The
  launcher is blocked pending qualification; do not simply toggle holding or Resume.
- Calibration/host beeps are not the AI stone click. The click is deduplicated per
  game/move and now has independent controls. Keep AirPod Pro 3 output; test audibility
  only with Dave present. A repeated E3 request intentionally produces no new click.
- Use actual app-camera files, never a desktop screenshot as calibration evidence.
  Desktop capture requires advance notice. Accessibility text is preferred for UI.

Do not repeatedly open diagnostic panels when saving/warnings are already verified
off; UI work itself can affect a timing investigation. If the AppleScript does not
find its process, inspect accessibility process names (`PhysicalGo` in the latest
launch) and operate equivalent controls; do not treat a successful script exit as
verification. These instructions do not require opening a closed app for offline work.

## Symptom routes

| Symptom | First distinction | Read/inspect |
|---|---|---|
| “Wrong camera” | App-selected device versus a separately opened diagnostic camera | [CameraRecognition](CameraRecognition.md); device ID and current app preview/broker identity. |
| Hand never clears | Current hand outline/motion evidence versus retained stone/old background evidence | `HandOutlineTracker`, incident R13 fixture and latest clearance entries. |
| Stone missing or misread | Lighting/shape classification versus ambiguity, alignment loss or stale results | `BoardVision`, `KnownEmptyLighting`, occupied references and incident-specific recording. |
| Cleared board cannot recover grid | Ended history incorrectly constraining recovery versus an intentionally unfinished saved game | `ExperimentModel.recoveryExpected`; recovery lifecycle tests. |
| Laser does not appear | Physical switch, controller identity/OFF handshake, lease, camera, binding, target evidence or latched fault | [LaserControlCalibration](LaserControlCalibration.md); request/status and controller log. |
| Laser is dark but motors remain held | Explicit monitored holding versus full OFF | New state-specific receipt; never infer power release from laser darkness. |
| Camera evidence remains blocked after light | Requested OFF versus confirmed dark receipt and post-dark watermark | `PhysicalLaserGuidance.acceptsObservation`; exact frame epoch, ID and timestamp source. |
| Capture marker points incorrectly or cleanup stalls | Legal prisoner set, placement-first priority, current present/empty witnesses | [Markers](Markers.md); all three capture test layers. |
| Suspected suicide or ko gets generic correction | Confident illegal input versus uncertain vision or capture cleanup | [Installed screen diagnostic and laser proposal](../IllegalMoveMarkerDesign.md), current rule policy and `PhysicalMoveInference` filtering. |
| Incorrect time charged during cleanup/recovery | Local, AI-practice or online clock owner | [GameAIClocks](GameAIClocks.md); original accepted event and clock anchor. |
| Motor “moving too fast” while apparently still | Raw velocity estimate, encoder movement and optical spot movement are different measurements | Motor logs and motion safeguards; do not widen a guard to force a pass. |
| Temperature test stops on a timestamp | Camera age, motor causal age and independent clock drift are distinct | The exact failing age field, retained manifest, accepted sample sequence and ACK provenance. |

## Important investigation conclusions and limits

**False hand clearance.** The R13 investigation reproduced a hand-outline boundary
defect and an offline fix. A paused single-stone/hand check later returned to clear
without leaving the stone classified as a hand. Live move acceptance, clocks and
beam shutoff still require their own physical test. Do not relabel the partial
check as complete gameplay validation.

**Stream-cache identity.** A deterministic broker race could pair a new stream's
metadata with cached pixels keyed only by frame ID. The epoch-plus-frame-ID fix
was installed in 0.252. It is a separate established defect, not the proven cause
of a later same-epoch thermal-run camera interruption.

**Thermal run and clocks.** One earlier host converted MCU elapsed time to Mac
time as if their clock rates were identical; drift produced an invalid negative
age. Causal ACK provenance replaced that subtraction. The later v43 run held for
about 15 minutes with a maximum reported internal temperature of 17°C before a
generic camera-age gate stopped it. The rejected manifest/which age was not
retained. A subsequent ten-minute passive audit found no failing checks. This
does not establish a periodic timeout, a camera freeze, a two-hour thermal pass
or a proven permanent fix.

**Untouched motor speed reports.** The released startup sample and the longer held
run were different conditions. Small raw velocity values and nearly fixed encoder
counts do not by themselves prove either visible motion or sensor noise. A future
attended optical comparison can bound movement at the camera's resolution; it
cannot justify overriding the controller guard in advance.

**Private dark-test override.** The explicit camera-independent option belongs
only to the private stationary firmware that cannot illuminate or travel. It
retains the app OFF lease and motor protections. It is not permission to skip
camera/hand/calibration checks in gameplay.

**Old handoffs.** An incoming laser note about a live Q16 marker or a pending
service restart can refer to the previous setup/day. Compare timestamps with the
latest outgoing checkpoint and actual process/device state before acting.

## Preserve a useful incident record

Record the user-visible symptom and exact trigger, selected play mode, saved game
identity/turn, installed app/source hash, firmware/binary identity, request
producer/revision/session, camera context/epoch/frame, relevant timestamps and
final hardware state. Link a bounded recording or transcript and the regression
that reproduces the failure. Separate observation, hypothesis, demonstrated cause,
fix, offline result and physical follow-up.

The November 22 integration session artifacts are under
`/Users/dave/Documents/SGF PLayer/work/ai-laser-integration/fresh-board-20261122-133741`.
Use the checklist's evidence index to choose the relevant subdirectory; do not
treat the latest filename or all archived candidate versions as the current
production implementation.
