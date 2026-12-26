# Physical Go · Restart and play

## December 21 · Installed 384 · White 180 paused

Use the [controller handoff](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/f7-controller/Handoff.md>), [current checkpoint](IntegrationChecklist.md) and [proposed attended test](NextPhysicalTestPlan.md). Black 179 P7 is already on the board and accepted. White 180 is Dave’s choice. Leave N10 and B3 as observed, M10 empty and both cables connected. Preserve the paused game and clocks until Dave requests attended play.

Compare the live save with the [final readback](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/activate384/verified-final.json>). The SGF alone cannot distinguish pending P7 from accepted P7. Check both pending flags, the player to move and all 361 intersections on fresh views before Resume. Verify the temporary preview is visible and current. The restart during the [attended cycle](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/activate384/Result.md>) recovered an interrupted placement. No restart is scheduled for the next turn.

## Historical · December 21 · Installed 377

[Build 377 stone centers](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/n11-377/Result.md>) · Integration installed 377 a1a6689b. [377 installation and attended check](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/activate377/Result.md>). Ordinary checks use the recognition outline. For a weak fit remeasured with neighbor masks, the candidate uses a separate placement center after three consistent dark scans of one uniquely associated disk at one point. Missing or ambiguous placement evidence leaves the original outline in force. First-pass contradictions, identity and duplicate checks, 0.09 movement threshold, quorum, track expiry and both strict 250 ms clocks remain unchanged. No game or controller policy changes.

## Restart recognition

## Installed 376 restart comparison

[376 accepted triplet](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/restart376/occupancy/pair/live/Result.md>) · Integration verified 376 6d757cb0 with supervisor 59831edc and occupancy 5be9616c. Both readers matched 361/361 on frames 64622, 64624 and 64626. The supervisor accepted all three together. All six N10 and M10 photo scores fell below 0.97 and remained diagnostic.

[Pair qualification](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/restart376/occupancy/pair/Result.md>) · Integration qualified supervisor 59831edc with occupancy 5be9616c offline against 376 6d757cb0. All 15 saved views matched 361/361. Both readers found the actual L11 and P11 differences on all six earlier images. The checker stopped 264/264 simulated changes or unsafe cases and accepted 28/28 harmless variations.

Once the current evidence uniquely accounts for the displaced Black stone and exposed wood, the N10 and M10 photo scores are diagnostic. The previous pair veto failed all three views in batch 5. Independent alignment rescued those views but still refused four harmless lighting cases. Both alternatives stopped the same 264 trials. Keep history, current visibility, native agreement, calibration and safety checks.

**Earlier live refusal.** [376 live occupancy check](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/restart376/occupancy/live/Result.md>) · Integration tested supervisor 8ed96787 and occupancy 396cf736 with paused 376 6d757cb0. All three native reads and all 1,083 occupancy labels matched. The supervisor stopped on 49385. Separate review found the retained N10 and M10 photo comparison below 0.97 on all three. A common two-pixel offset in the normalized board explains the refusal. Diagnostic alignment passed all six comparisons.

See the [integration checklist](IntegrationChecklist.md) for the installed state. The [Intersection occupancy plan](IntersectionOccupancy.md) describes the independent comparison. [Occupancy qualification](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/restart376/occupancy/Result.md>) records the offline result. The five earlier refusals stand. The sixth batch passed the paused camera check.

## December 20 · Historical stop before Black 177 N11

Build 364 (8d51c3e) and host f987be7 remain installed and paused after White 176 P11. Black 177 N11 is saved and unplaced. Both controller cables were disconnected and the box was unpowered and dark at last confirmation. The prior one-shot grant is spent. Keep N11 empty. Leave N10 and B3 as observed. [Installation and physical state](</Users/Dave/SGFPlayerClean/PhysicalGo/Documentation/IntegrationChecklist.md>) · [Copy the N11 prompt](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/f7-controller/Continue-N11.md>)

[368 interruption replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/n11-replay368/Result.md>) · The firmware already separates beam expiry from motor shutdown. The host currently routes this expiry to full OFF. Powered recovery for this case is a requested change, still unimplemented. Retain torque only while the independent motor permission, controller heartbeat, stationary pose, thermal evidence and bounded recovery window remain valid. Preserve full OFF for explicit shutdown, loss of safe motor supervision, hard faults and exhausted recovery. A dark hold cannot authorize movement or relighting. Prior instructions to activate, restart, reconnect or Resume are historical. Wait for fresh authorization.

## Historical 363 state and earlier procedure

**Paused before Black 177 N11 on 363.** [Resume qualification](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/n11-363/hold6/Result.md>) · [N11 observation procedure](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/n11-363/hold6/Procedure.md>) · The independent observer is qualified offline only. Hardware OFF 47, later paused software request OFF 48. Preserve White’s clock charge, game and evidence. Leave N11 empty. No current permission. Follow the [checklist](IntegrationChecklist.md) and fresh attendance rules. [Resume timings and proposal](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/n11-363/hold6/ResumeTiming.md>)

[Resume checkpoint and timing](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/n11-363/resume/Result.md>) · Offline experiments only. Leave all three candidates out of the current N11 procedure. The installed game has no new checkpoint requirement.

## Historical 361 state and earlier results

**Hold at Black 177 N11.** The OFF 20 procedure below was used once and is spent. Build 361 with cdad343 remains paused after White 176 P11. The [N10 recognition replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/n10-177/Result.md>) covers a native candidate with reconstructed images. The [Independent N11 comparison](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/n10-177/restart/Result.md>) passed offline as f997daa. Both changes still need physical verification and a new qualified route. Preserve N10 and leave N11 empty. No live action before a new route and fresh attendance.

[N10 camera result](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/n10-177/camera-result/Result.md>) · The camera-only procedure has been used. No further live route. Both candidates recognized N10 on one real view. Independent A3 was unresolved. Keep the app paused.

### Earlier procedures and results

[Qualified host-only procedure](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/l11/recovery/activate_hold/Procedure.md>) · **Await fresh hands-clear confirmation.** Use only the new same-process route for the latest 361 optical interruption. It binds the saved decision and paused OFF 20, installs and registers the host after approval, then checks the board and controller for Retry and Resume. The earlier launch and trial are spent.

[L11 hold fix and storage tests](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/l11/recovery/hold361/Result.md>) · **Hold play at White 174 M12.** The saved Black 175 decision is L11. Host cdad343 and the rolling supervisor have offline results only. The old procedure is spent. A fresh qualified transaction and attendance are required before activating these changes. Keep the installed game paused.

[Build 361 L11 hold](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/l11/recovery/continue361/Result.md>) · **361 is installed and paused.** Its installation, launch and first L11 trial are consumed. The paused reconnection required a separately qualified continuation. Preserve the current fault and verify the physical position before planning a new trial. Follow the [current integration checkpoint](IntegrationChecklist.md).

[Build 360 shadow comparison](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/white172/shadow360/Result.md>) · [O17 restart procedure](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/white172/play360/Procedure.md>) · Use the integration checklist for the installed version and current authority. Build 360 pairs the existing camera callbacks without changing the play or safety paths. Observe a start row belonging to the new process and check subsequent paired coverage. No observer event authorizes movement, Resume or a stone. A drop ends comparison coverage for that interval. The prior one-count standby refusal remains possible.

If installation finishes after the operator approval expires, keep the signed release and the original transaction receipts. Verify both packages and the saved game while closed. Obtain a new hands-clear confirmation before opening the installed app. Check it again before launching the driver, allowing hardware access and dispatching a control. The operator window governs admission. During play, continue independent supervision until Pause or a stop condition.

[O17 shadow trial and replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/white172/o17/shadow-stop/Result.md>) · **Build 360 and ff687db paused with shadow mode active. Black 173 O17 physically placed, still pending in the save. Hold White 174.** Dave confirmed no later stone. The paused log has 133 complete matches with O17 present and no captures. Full OFF 23 verified, both ports released. White +45.294321 s, Black unchanged. Preserve the decision, clocks, calibration, first mismatch and both trials. The empty-O17 restart is spent. Require fresh hands-clear approval and a laser-off camera check for the occupied point before accepting it once. Keep the strict under-200 ms limit.

[Architecture review](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/hold171/architecture/Review.md>) · [35 attempts](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/hold171/architecture/Timeline.html>) · The operator deadline, optical verification and cache ages remain independent. The archived trace shows a host refusal before the local change at L17. The isolated camera and fault-reporting prototypes have no role in live authorization.

**P5 · Renewing a verified indication.** [Stationary spot evidence](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/hold171/Result.md>) · Staged host 99f6d36 distinguishes an early weak flash from a later change against only one background. A steady primary and a persistent highlight must remain supported through the existing seven frames. A repeated or competing return still blocks renewal. Preserve the first fault and paused position before any reset. Placement, vacancy, alignment, full OFF and operator clearance under 200 ms remain independent checks. Host 84a0d40 is still installed.

**P5 · Laser spot evidence.** [L17 spot detection](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/spot171/Result.md>) · Host 84a0d40 checks an additional border for a complete illuminated region and distinguishes two weak single-exposure changes on persistent, widely separated highlights during an existing stationary hold. The first five frames still cannot clear a competing highlight. Surface, vacancy, current camera clearance and full OFF checks are unchanged. See the integration checklist for installation and physical results.

**Cold optical alignment in host 6ba829b, physically verified at L17.** [L17 grid correction](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/grid171/Result.md>) · In the distributed adjacent-edge fallback, scale and rigid image motion can be estimated from two alternating sets of current-frame crossing patches. The proposal must agree across the board and with the measured sides. Camera comparison, independent feature checks, grid flow, native alignment, hardware OFF and the strict 200 ms safety deadline remain separate. No calibration, firmware or interface change. Installed host 01d6937 lacks this correction.

**K18 recovery and admission on 357.** [Build 357 trial](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/k18/Trial357.md>) · Preserve the sealed replay separately from live cache transitions. Select the current release after binding it to the installed process in both parent and driver. For this position the observer can verify uncertain A3 or E14 vacancy against current grid and wood evidence and all three registered prior views. Verify each fresh full position. On disconnect match the disabled native request to the new camera authority, then check fresh clearance after the slower Pause and OFF checks. Reject an age of 200 ms or greater. A receipt failure after acceptance calls for readback before any new Resume.

**Attended supervision.** [New monitor](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/k18/attended357/README.md>) · New open-ended attendance is separate from the previous timed permission. Stop on Pause, lost supervision, resource or safety failures, and game end. Retain the 200 ms safety limit and dark, screen-only capture cleanup. The previous 310-second session, 220-second placement and 420-second launcher limits applied to the historical runner. A verified stationary dot may remain on while its target stays empty and supervision remains valid. Restore it after verified hand withdrawal if still empty.

**Optical evidence during a stationary hold.** The player can take time to place Black. Keep the indication while the target is empty and supervision stays valid. The retired 310-second trial window was separate from the optical checks. With host 01d6937, compare both dark references independently for brightness and relative area, then count time by lit exposure. Only identical weak patches can share an exposure. Initial aim, hand clearance, motion and full OFF use their existing checks. See [the E15 replays](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/e15/Result.md>).

**Holding position.** An invalid board view can wait only in verified, stationary darkness. No steering or light during uncertainty. A newer clear aligned exposure under 200 ms is required before release. Missing evidence expires after 2.5 s. Preserve independent fault, movement, shutdown and observed hand handling.

**D17 timing and recovery.** [Decision to dot](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d17/Qualification.md>) · A virtual Black move records the decision. Wait for a verified steady indication before reaching. An actual hand during dark travel cancels the move and can require a cold start. The D17 candidate distinguishes that case from a hand over an already stationary dark hold. Positive obstruction may maintain that hold, never initiate movement or light. Camera permission for action must be younger than 200 ms. See the checklist for the installed release.

**Earlier build 352 trial.** [352 trial](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/screen352/Trial.md>) · M11 recovery and its separate continuation are complete. Check the [current checkpoint](IntegrationChecklist.md) before any Resume. Within an authorized interval follow the app without a per-move chat exchange. Play White when the turn is confirmed. Place Black only at the requested empty point with a steady matching dot. Follow screen-only capture prompts with the beam dark. Wait for camera acceptance. Stop on mismatch, Pause or interval expiry.

Use the [integration checklist](IntegrationChecklist.md) for the current installation, position, controller state and attended checks. Follow the [controller handoff](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/f7-controller/Handoff.md>) through the history divider before resuming the saved game.

**Screen-only captures, build 352.** [352 qualification](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/screen352/Qualification.md>) · [Placement-only change](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/capture-screen/Result.md>) · Keep placement guidance. On verified placement retire the optical request while the game retains the legal capture set. Show the next coordinate and count in the app. Wait for positive camera evidence of each removal and the correct resulting position. The saved pending move and clock rules still apply. The recovery monitor must verify a dark controller and the native prompt. A physical capture beam is a failure in this mode. Do not use the old capture-light runner.

**Historical build 351 behavior.** [M11 capture recovery](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/n11-capture/Qualification.md>) · Compare against the saved board plus the already placed Black M11. White N11 must still be present. Preserve the original pending decision. Recheck while dark before Retry and Resume. Only the White N11 capture may be indicated. Await a sustained indication and a matching native capture prompt. Pause immediately after camera acceptance before White 120. If the board or request disagrees, retain the first mismatch and verify shutdown.

[N11 trial](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/n11-cue/Trial.md>) · The saved move, the camera’s placement confirmation, the removal prompt, the optional light and the final board comparison are distinct. An interrupted light leaves the original move pending. Never infer a removal from the cue or from a missing reflection. Verify the actual board and recorded progress before choosing a recovery procedure.

[M11 trial](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/m11/Trial.md>) · Installed 350 and 91b80ab detected Black M11 and asked for White N11 removal. After loss of standby, capture startup checked an older optical origin and paused. The save still expects M11 placement until capture acceptance. Preserve the physical M11 stone and use the pending capture checkpoint. No duplicate placement or White 120 before cleanup.

**Original 350 activation procedure, now superseded.** [M11 qualification and activation](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/m11/Qualification.md>) · Verify the preserved decision and controller shutdown, then require new attendance before Quit and installation. The launch must remain paused. The new monitor checks both connection and Keep motors ready, and the complete board before connecting the controller, Retry laser and Resume. At M11 wait for the verified steady cue. Remove only White N11 after Black placement is recognized. Play White 120 after cleanup is accepted. Continue using the app’s cues while monitored.

[O11 through M11 and motor timing](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/o11/Trial.md>) · The installed host 16e305c resolved O11 in replay and completed it in play. A separate isolation test rejected M11. For a future attended fast-play trial, use a steady verified cue on the matching empty point, then wait for the app to confirm Black, clear any captures and show White to play. An approaching light or a virtual reply alone cannot authorize placement. Stop on pause or disagreement.

**Stationary AI placement in d2ab3cb.** [N12 hold](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/n12-hold/Result.md>) · After a fully qualified first cue, use the existing verified position and current on-target measurement to continue the same stationary indication. A broken scene, changed pose or competing measurement requires fresh qualification. The app still recognizes placement independently. Camera, equipment and 200 ms protections remain in force. Only the host changed. See [measurement and publication](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/host/Firmware/bridge_feedback.py>), [saved board check](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/host/Firmware/feedback_play_vacancy.py>) and [vacancy scope](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/host/Firmware/feedback_sparse_session.py>).

**Board comparison.** Start from the saved legal position. On this runner an uncertain edge vacancy can use the accepted registered photo if the label agrees and the grid is visible. A changed label still stops the check. This change belongs to the external observer.

[A2 trial](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/a2-continuous/Trial.md>) · The dot stayed lit past one minute, went dark on an empty reach and returned on withdrawal. Actual placement exposed a rejected transition from target-bound dark standby to ordinary standby. All nine independent post-placement views matched. Native Resume then blocked on the A2 outline and its low-confidence A3 neighbor. Both the attended runner and camera-only attempts are spent.

**B6 accepted.** Two scheduled refreshes restored B6. The thermal proof fault did not recur. The specific interrupted-write path was exercised offline only. The trial observer timed out during cleanup. Three paused views matched the final board. After separate approval, three fresh views matched again and native camera-only Resume saved the capture once, then paused. [B6 physical and camera results](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/b6-ack/Trial.md>) Nine GA commands followed the cue without a capture point request. The White 102 runner now gives confirmed capture cleanup its own bounded window.

**Stationary standby through captures · offline only.** Native 74df328 and host c398dcc preserve a verified dark hold when placement changes to prisoner guidance, between prisoners and into the human turn. New targets require fresh evidence. The B6 replay passed with zero, three and seven prisoners removed on the placement reach. 810 host tests passed. 22 of 23 native suites passed. PG-W14 also failed on unchanged 343 in the separate Local recorder. [Standby regression results](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/b6-standby/Result.md>)

**Standby to aiming.** After a complete thermal write, a new request or camera snapshot could interrupt validation before the host stored the dispatch time. Both 808f0b7 and a6cf73a reproduce the failure. In 73edfcf the same active session retains one completed receipt and propagates the interruption. A newly authorized supervisor checks the original telemetry before committing that timestamp and reading another report. No second write, no new timestamp and no extension of the 200 ms camera limit. OFF discards the pending receipt. [Acknowledgment replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/b6-ack/Result.md>) Thermal freshness still matters. The failure came from losing proof across a request change in replay. The live trace lacks the rejected header.


Use this map to find the first check that stopped a turn and to see where the same decision is repeated. Follow the **question** across components. A board position, an image-to-board map, a motor position and a measured laser landing can each be correct while another is wrong.

**Earlier B6 checkpoint** · December 17, 2026. Native 344, host c398dcc, AimControl v44. [B6 trial and replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/b6-ready/Trial.md>) records the scheduled dark refresh failure and closure. [Setup and play review](PlayCheckReview.md) covers setup through shutdown. [D6 physical trial][rim] · [Point timing][cost]. [Installation and live evidence](IntegrationChecklist.md) · [Priorities](ImplementationRoadmap.md) · [Decision history](DesignAndDecisionHistory.md) · [Source and package tests][qualification]

**Timed SWEEP history.** Host a6cf73a introduced the scheduled renewal retained in 73edfcf and c398dcc. A POSE query that cannot fit before renewal can yield only with current permission and proof of no attempt. Go dark and verify the next dot independently. [B6 renewal qualification](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/b6-refresh/Result.md>)

**P5 · Continuous placement on d5ada18.** [Continuous placement](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/a2-continuous/Result.md>) separates the duration of a pending reply from the timer on a calibration sweep. Continue on the same measured light while supervised. A genuine interruption needs an independently verified dark state. After an empty reach, use the same pending move, check fresh vacancy and remeasure without an unnecessary motor excursion. If the stone is already there, stay dark and go to P6. A fresh attended session is still required after Pause and full OFF.

## Black A2 · recognition and standby changes tested offline

PhysicalBoardTransitionEvidence.reconcile evaluates a weak neighbor along the same perimeter using the current printed line, exterior wood, a separately located Black outline and the established inward Black stone. The AI controller still requires three stable observations. Compare reference pixels with the archive’s own referenceCalibration. The broker’s binding grid identifies the setup.

PhysicalGuidanceCoordinator keeps the same cameraRecoveryTarget and retainOnly during a provisional AI stone sighting. A matching saved point can produce a newer ordinary standby with reason point_accepted and completedTarget. LeaseGate and FeedbackWorkHandoff require the same session, camera, epoch, target, setup, quiescent worker, verified hold, current telemetry and unexpired limits. Completion does not issue a serial command. A missing terminal request or a generic successor still stops guidance. [A2 trial and offline fixes](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/a2-continuous/Trial.md>)

## Start here

| Where are we? | Enter at | What survives? |
| --- | --- | --- |
| Reopening the app and starting a monitored trial driver | R1 | The paused save, recorded clocks, pending decision and calibration. Recheck the physical position. |
| Pressing Resume with a driver already running | R5 | The same game. An unresolved guidance fault requires a successful recheck. Resume alone does not establish motor readiness. |
| Waiting for a human move during continuous play | P1 | The live session may have monitored dark standby. The hand leaving can supply the clock time once the move is confirmed. |
| Restoring with an AI reply already on the board | R5 → P6 | Match the saved reply and any capture cleanup before asking for a new move. Never issue a duplicate reply. |
| Cue disappears during placement | P5 → P6 or recovery | Keep the pending reply. Check the actual board change, light state and first refusal independently. |

## How the paths join

```mermaid
flowchart TD
  subgraph cold["Attended restart"]
    R1["R1  Verify release and paused save"] --> R2["R2  Match stones in 3 views"]
    R2 --> R3a["R3a  Check mapping in 3 images"]
    R3a --> Ready{"READY received?"}
    Ready -->|Yes| R3b["R3b  Check mapping in 3 new images"]
    R3b --> R4["R4  Start controller and confirm OFF"]
    R4 --> R4b["Match stones in 3 new views"]
  end
  R4b --> R5["R5  Resume and reconcile physical board"]
  UI["Resume with running driver"] --> R5
  R5 -->|Human to play| P1
  R5 -->|Pending AI reply, point empty| P3
  R5 -->|Already placed or cleanup due| P6
  subgraph normal["Ordinary AI practice"]
    P1["P1  Observe human move and withdrawal"] -->|Legal change| P2["P2  Ask engine and save reply"]
    P2 -->|Point to place| P3["P3  Admit target and verify pose"]
    P3 --> P4["P4  Travel dark and verify landing area"]
    P4 --> P5["P5  Measure dot, correct and hold"]
    P5 -->|Placement or scene change| P6["P6  Confirm dark and recognize stones"]
    P6 -->|Capture pending| P6
    P6 -->|Accepted once| P1
  end
  Ready -->|No| Stop["Remain paused, preserve first failure"]
  R3a -.->|Mapping refused| Stop
  P5 -.->|Hard fault on 482| Paused["OFF, freeze clock and preserve reply"]
  P5 -.->|Unsafe or unresolved| Recover["Darken, verify and recover or pause"]
  Recover -.->|Same pending reply, requalified| P3
```

The two sets of three **stone comparisons** belong to the attended trial runner. The two sets of three **geometry checks** belong to the ordinary READY launcher. They answer different questions. They do not run on every move. The supervised READY entry performs its internal camera check after READY. Preflight-only ends after its initial check. The minimal experiment asks for one image per phase. The diagram shows the D6 runner, omits pass and resignation, and draws the usual one-move loop. Native recognition can also reconcile a pending AI placement and the following human move together.

## Restart · where work repeats

| Step and owner | Decision and evidence | If it fails | Review |
| --- | --- | --- | --- |
| R1 · [Trial runner][runner] | Does the chosen host match the app, signed release, prior closure, SGF, clocks and saved decision? | Stay closed or paused. Retain identity and failure receipts. | Separate release integrity from board alignment. |
| R2 · [Trial observer][compare] | Before launching, do three increasing, clear camera views match all 361 saved intersections? | Hold before starting the controller. Preserve every difference. | First of two position comparisons. It can catch a stone moved while the app was closed. |
| R3a · [Launcher][launch] | With the request still OFF, can the host map the board? Inspect three successive images, then ask for READY. | A visibility or residual refusal can get one newer image under the same deadline. Preserve the first failure. Stop before the controller if unresolved. | **Installed and observed.** Fit 232 and check 250 and 251 against it. |
| R3b · [Launcher][launch] | After READY, recheck the release and camera before opening the controller. | Record the phase. A failure here still precedes controller access. | **Review boundary.** READY may involve an unbounded wait. Keep a new reference. The automated READY fitted 280 and checked 283 and 284. This does not bound a player’s wait at READY. |
| R4 · [Driver and trial runner][resume] | Verify controller identity, active host and matching full OFF. Repeat the three board comparisons after startup, then confirm a current clear frame and OFF before Resume. | Keep paused. After controller access, require a shutdown receipt and port release. | **Review repetition.** Compare the cost and disagreements of both position checks. One precedes hardware startup, the other protects against intervening changes. |
| R5 · [Native game][native] | Is play allowed? Does the save call for placement, capture cleanup or checking whose turn it is? | Preserve the pending move. A guidance fault needs its own readiness check. | The game clock and turn belong to the app. For B6 White is selected and multi-stone cleanup pauses both clocks. |

A clean run of R3a and R3b requests six fresh image checks. For that path the change reduces **six full fits to two full fits and four comparisons**. This is a count of work, not a measured sixfold speedup. No reference crosses READY. The [earlier startup][trial] stopped on the third check of R3a. Both phases passed on [D6 Rim][rim]. [Original trial][trial] · [Offline comparison][result]

## Continuous play · what needs to stay fresh

| Step and owner | What can carry forward | What must be measured again | Failure behavior |
| --- | --- | --- | --- |
| P1 · [Native game][native] | Last accepted board, side to play and clock state | Physical change, legality, hand withdrawal and captures | An empty reach keeps the turn. An ambiguous change remains pending. |
| P2 · [Native game][native] and KataGo | The accepted position and running engine | A reply for that position. Save the reply and receipt time once. | A saved pending reply bypasses this step on Resume. Human elapsed time includes AI stone placement. |
| P3 · [Host standby][standby] and [point admission][feedback] | An eligible monitored dark receipt can support warm motor admission. A saved game alone cannot. | Target scope, current map, clear view, occupancy, actual pose and authority | Cold standby checks geometry before motor admission. The point operation checks initial geometry even when warm. See [measured costs][cost] and the age boundary below. |
| P4 · [Dark travel][feedback] and [landing][optics] | Reuse a supported initial mapping for the eligible AI route, including the short motor test if selected. | Measure movement and acquire fresh unlit pixels for subtraction. Check occupancy and verify before lighting. | A declined reuse can require an independent fit. A disagreement about actual motion must be resolved before further guidance. |
| P5 · [Host optics][feedback] and [native guidance][guidance] | The verified map, eligible optical history and recent same-scope hold evidence | Actual dot on the correct intersection, current pose, hand clearance and light authority | A useful direction can support correction before a placement cue is warranted. Withhold or darken if authority or evidence runs out. Requalify locally when possible. |
| P6 · [Native recognition][native] | Saved pending reply and expected capture set | Confirm darkness and use a newer board observation. Record placement once and resolve remaining captures. | D6 required only D7 removal. Pending B6 requires seven removals after verified placement. Do not infer cleanup from a saved decision. |

**Two meanings of “resume”.** An explicit Pause normally clears the active guidance session and requests full OFF. Native Resume changes the saved game’s phase. The host decides whether motor admission can be warm from a current dark receipt. A new point still calls `check_initial_geometry()` before the branch on `token.dark_receipt`. A full OFF releases power. Monitored dark standby may retain motor power. A standby trace or earlier motor position cannot establish a new optical landing.

### AI play changes tested offline · December 17

* **P6, active capture cleanup.** A verified dark hold belongs to the game and camera setup. Select the prisoner before releasing alignment preparation so the confirming request still matches. Clear previous target evidence and require a new dark observation before pointing. A cold start requires a confirmed remaining prisoner, then a fresh post-start observation. Only a fully verified lit prisoner can use same-target dark recovery on an unknown camera verdict. A hand blanks a prisoner cue. Pause and true faults still require full OFF.

* **P2–P3, temporary camera loss.** A verified lit AI placement gets priority beam-off standby for the same target. A confirmed dark hold can keep the motors stationary on the original receipt. The host checks pose, power, thermal telemetry, lease and setup throughout a fixed 2.5 s window. Repeated unknowns cannot extend it. A fresh positive hand verdict can sustain ordinary retain-only standby. Require new clearance and vacancy before action. A degraded controller or expired authority requires full OFF. The 200 ms direct camera limit is unchanged.
* **P3, cold standby to aim.** The next eligible point may reuse the original registration if current adjacent wood and the game grid agree, both clocks remain within 10 s, and the dark receipt, controller, setup and session match. A gap invalidates the shortcut. Failure to verify sends the image to independent registration. No vacancy or illumination permission carries over.
* **P5, sufficient aim.** Stop optional centering within 0.30 cell including uncertainty on ordinary AI placement. A fresh hold still has to confirm the cue. Resume correction on measured drift.

[Three changes and regression evidence](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/morning-checks/Result.md>)

## What deserves simplification?

**P3 and P4 · Current board observation.** [Shared camera observation](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/shared-board/Result.md>) · Build 346 omits the camera’s readings. In 347, PhysicalLaserFrameBroker publishes board.json with the original frame, matching image hash, aligned grid, readings, outlines and unconfirmed fits. Aiming and final dark verification read this pair, preserving the original capture time. An expired or missing result can wait for a replacement while dark. Current hand evidence and actual landing in P5 remain independent.

| Finding | Evidence | Decision |
| --- | --- | --- |
| **Confirmed repeat at P3** | [FeedbackOperation.check_initial_geometry][feedback] calls [SetupBinding.check][setup], which prepares the current frame and fits it. It prepares the same immutable frame again to construct the alignment reference. Decoded pixels may already be cached. | On frame 111, cached repeat preparation took 0.044 ms median. Repeat plus copy took 0.515 ms. Defer changing ownership of the pixels for this saving. |
| **Standby and point registration** | In the installed release, the [point worker][feedback] fits the board again. The offline host can verify the [standby][standby] map from a new image. | Retain the original 10 s expiry. Refit when the map cannot be verified. Count successful reuses separately from attempts. |
| **Two vacancy checks on a cold turn** | The [native coordinator][guidance] uses the first clear observation to authorize standby. A newer view after the controller confirms darkness authorizes the point. | Retain the second observation. A hand or new stone can arrive during arming. This check is independent of the host’s beam footprint. |
| **Two dark travel legs near a target** | In the calibrated cold approach, travel beyond 9 encoder counts on either axis can demonstrate following. Nearer starts may exercise both axes by 12 counts and return. | D6 Rim exercised the 12-count check and return. Frames 122 and 142 reused the point map. The motor test verified following. Same-target recovery can avoid a new trip when the retained pose agrees within 3 counts and evidence permits. |
| **Two recoveries with different outcomes** | An ordinary first landing can decline reuse and try independent registration. In R3 the installed launcher stops on a failed fixed-map check. A visibility retry during initial registration has a different owner. | Capture reference, current image and reason. Determine which refusals are genuine contradictions before adding any fallback. |

### Stationary hold after the D6 review

**Earlier P5 on c36a692.** Interior feature tracking can reject a frame before the host examines the wood. This happened on frame 482.

**P5 in the earlier 346ec5f release.** After an adequate AI observation, an unchanged target, map and light plus a fresh exact motor pose permit the stationary check. Confirm the frame identity, age, alignment and clear view. Compare all visible wooden sides with the original DARK view. Any adjacent pair can supply the two directions. Extra strong sides must agree.

* When apparent motion is small, check fixed patches one row in and sample for broad coverage loss. These fixed comparisons guard against perspective changes and covers without searching for moving crossings. With adequate evidence, check the native grid and continue to actual dot verification.
* Missing adjacent support, possible motion or uncertain detail calls the detailed tracker on the same image. Retain changed patches as suspects for the local check. A contradictory fit or definite movement still interrupts guidance.
* This branch neither changes the map nor refreshes it. Initial acquisition, board-wide retry, renewal and the independent 200 ms limit keep their existing checks. The right and bottom sides worked on all 42 retained D6 views. The other pairs passed synthetic tests. [D6 edge-first qualification](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d6-edge-first/Result.md>)

**Offline P5 in 6ddf360.** For a verified stationary AI hold, assume a fixed camera and a rigid board on a flat surface. Any well-supported adjacent wooden pair that agrees with the original unlit view settles movement. Do not add interior brightness, texture or perspective checks to this decision. If support is missing or borderline, use the detailed check on that frame. Respond to measured movement or conflicting strong edges. Keep the independent hand, camera identity, pose, native grid, actual dot and 200 ms checks. [Edge-only replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/b6-edges/Result.md>)

### Review after the monitored D6 trial

* **Keep both attended position checks.** Image captures spanned 2.101 s before launch and 1.915 s after controller startup. The 26.193 s between those groups allows a hand or stone to enter. Neither group found a change in this trial. These spans exclude processing outside the first and last exposure. Startup geometry can agree even when a stone changes.
* **Profile the rest of arming first.** The standby worker took 7.960 s after its geometry result. The trace does not isolate the cause of that interval. Standby frame 17 and point frame 111 share an epoch. By point admission completion the standby map would have been 10.033 s old against a 10 s lifetime. An earlier check might have fit inside that limit. Do not renew the original age or assume the map would still pass dark travel and landing.
* **Separate copying from registration.** Across 40 warmed runs on the real point frame, ORB fitting took 229.59 ms median and constructing the reference took 13.61 ms. Standby fitting on that same image took 231.35 ms. Frame 17 was unavailable for a true two-image offline comparison. Measure an actual pair before sharing a map. Keep independent target clearance on each side of arming. [Measurements and limits][cost]
* **Distinguish local appearance from whole-board tracking.** On P5 the app still saw the same D6 dot, but a remote repeated crossing failed the reverse match. A local check cannot rule out movement elsewhere. The [offline wider-context experiment][rim] resolves the patch with more image support in both directions. Test affected callers before changing shared matching. A hard fault ends the guidance session. A later clear frame cannot resume it.
* **Keep the first fault available.** Join the observer to the original transition and request. Here the hand poll missed the fault between adequate and OFF. End acceptance observation on a confirmed interrupted pause. Test against normal temporary darkness and capture cleanup, neither of which alone means the trial ended.

**Observed costs versus limits.** The earlier D6 trial reached first light 19.070 s after Resume and paused at 22.015 s. Two attempted reuses declined before the illuminated check. The [recorded trial][lit] does not assign all that time to registration. The later [offline benchmark][bench] measured only the additional same-intersection calculation at 0.164 ms median, 0.202 ms p95. Keep those measurements separate from player wait time.

### D6 completion and the B6 interruption

[D6 trial](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d6-edges/Trial.md>) retained independent preflight and pre-Resume views. Distinguish the local refusal during the reach, later standby camera transitions and successful D7 cleanup. The D7 recognition log records 73 observations waiting for dark evidence. The 6.933 s cold arming command overlapped most of the 9.425 s from a complete independent view to native confirmation. Check whether a prisoner still needs guidance before cold arming. This proposal remains for discussion. [D7 intervals](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/b6-edges/timing.json>)

Request 20 measured steady adjacent right and bottom wood on frames 334 and 409. The lit B6 patch and simultaneous brightness changes at P2 and R2 sent both frames to detailed tracking. Only B6 had a valid local displacement over 3 px. The old error overstated the evidence for coherent movement. The first refusal allowed one dark recheck. The second ended guidance. [B6 trial and replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/w100-live/Trial.md>)

The intermediate 3419ef9 brightness check passed offline and was retired before installation. Dave chose to stop at the wooden edges for this one motion decision. The [current checks](PlayCheckReview.md) distinguish an unnecessary admission from missing proof of darkness.

## Four questions behind an alignment stop

| Question | Decision owner | Reuse and limits |
| --- | --- | --- |
| Are the stones where the game expects? | Native recognition, with separate attended checks | Stone positions can change without board movement. Use fresh observations to accept a change. |
| Where are the intersections in this image? | [Dark registration][dark], [wood motion][wood], [fixed-map reuse][align] | Two well-observed adjacent physical edges constrain translation and rotation with calibrated camera geometry. Other matched details can contradict the fit. A crowded quadrant need not expose crossings. Sparse isolated edge patches still need corroboration. |
| Did the mechanism reach the requested pose? | Host and controller | Verify encoders, settling, thermal state and command authority. A motor step alone supplies no evidence that the board moved. |
| Where is the visible dot? | [Optical measurement][optics] and [feedback][feedback] | Inspect new light against the unlit image. Check target identity, optical uncertainty and renewed hold. A valid map alone cannot issue a cue. |

## Parameters worth challenging

Values below describe different operations. Durations are limits, not expected delays. Instrument how often each condition causes extra work, a visible interruption or an incorrect placement before changing it.

| Check | Applicable value | What to look for |
| --- | --- | --- |
| Trial position comparison | Three full views in under 10 s, last under 30 s old. Final same-stream clear view under 350 ms. | Did the second set catch a change the first set missed? These are attended safeguards. |
| Launcher | Three images per ordinary phase, 5 s per image, 600 ms frame age, 700 ms OFF-request age | Count independent fits separately from frame checks. A typed wait does not reset the deadline. |
| Fixed alignment for reuse | 10 s from the original capture | A long delay can require requalification. Never roll the timestamp forward on a successful comparison. The lit fixed-map lifetime has separate image checks. |
| Strong adjacent wood edges | At least nine accepted samples on each qualifying side, including support near both ends. Rigid residual at most 0.025 cell. | Whole-side support matters. Weak patches, one side and parallel sides cannot supply this proof. Look for changed perspective even when two edge lines match. |
| Dark fit in a crowded position | 35 retained feature matches for the ordinary feature fit. Installed strong-edge route has no crossing quota per quadrant. Below 40 grid tracks it checks for at least four distinct matched locations spanning area, including non-grid features. | Interior texture alone can be misleading. Four matches are a minimum plausibility check, not a guarantee against every perspective change. The sparse-edge fallback still asks for two tracks in each quadrant. |
| Fixed-map motion | 40 retained tracks and 85% retention, median 0.5 px and p95 1 px before any correspondence repair | These tracks can be stone features. The installed host separates a sparse starting quadrant from loss of previously adequate coverage. Check both whole-board occlusion and local warp. |
| Native corner estimate | Above 2 px change during reuse, check every crossing’s usable indication against the half-cell boundary. Setup limit is the smaller of 8 px and 20% of minimum optical spacing. | No new exposure. The earlier D6 interruption was caused by the old single-corner veto. The conservative whole-board comparison can still refuse a distant ambiguity. |
| Initial point and landing | Initial geometry allows up to two additional eligible samples within 6 s and the operation budget. The unlit landing normally uses three dark sources plus a later validation frame. | Time new registration separately from capture, target clearance, encoder settling and subtraction. |
| Optical indication and trial cue | Ordinary indication up to 0.30 cell including uncertainty. The observer requires renewed evidence over at least 1.05 s. | The observer’s instruction is separate from the app’s own click and the first appearance of light. |
| Safety and light | [Native safety][safety] 200 ms from capture. Host camera age 600 ms. Optical publication age 5 s. Host light lifetime 55 s. | Independent clocks. A screen update, a reusable alignment or a fresh optical result cannot extend light or safety authority. Record which one expired first. |

## Preventing a repeat

For the current held movement rule, use [Edge-only replay](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/b6-edges/Result.md>) and its updated nine required methods. A geometric pass on an interior-only change is intentional. Test hand, grid, pose and actual dot separately.

The [held-operation test](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/host/Firmware/Host tests/test_alignment_contract.py>) fails if interior tracking runs before adequate edges settle the question. The [offline qualifier](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d6-edge-first/qualify.py>) requires it and the seven stationary cases by name, then compares the exact recorded reports on source and an isolated runtime. Repeat on the actual release before activation.

1. **Trace one decision across every entry.** Check R3a, R3b, P3 standby and point, P4 travel and landing, P5 lit acquisition and hold, then P6 recovery. Record bypasses. The [feedback-first runtime][runtime] uses standby preparation for diagnostics where enabled. The separate legacy alignment worker does not establish a reusable point mapping on this route.
2. **Make the failure executable.** Add the failing behavior and the nearest case where continuing would be wrong to the [alignment regression suite][contract]. Run it against the previous host to establish that the test distinguishes the behavior. Preserve the exact failure, original reference, frame identities and setup for replay.
3. **Check source and the package.** The [D6 qualifier][qualifier] and [release guard][guard] require the suite in the test plan and passing log entries. They also bind the [recorded startup replay][replay]. Carry these checks into successor release tools. A different packaging route can otherwise skip them. This is not a universal repository CI gate.
4. **Keep the evidence levels distinct.** Code review, replay, staged package, installation and observed play answer different questions. The [independent controls][controls] test hidden perspective changes, obscured quadrants, absent edges and legitimate rigid shifts. No offline result establishes a sustained dot or a recognized move.
5. **Edit this document in place.** When an owner, threshold, retry or entry path changes, edit its row and the relevant decision ID in the same checkpoint. Update the checklist and roadmap separately. Keep historical failures in [troubleshooting](AgentGuide/Troubleshooting.md).

### Evidence to collect at the next attended retry

Use a new runner bound to the latest paused clocks and closure. Keep the [frame 482 replay][holdtest], B6 frames 334 and 409 and their controls in successor qualification. Record the camera epoch and original reference ID, fit or reuse result, reason for any refusal, elapsed time and the first affected event. Separate launch-to-READY, READY-to-Resume, Resume-to-first-light, first-light-to-stable-cue and cue-to-recognition. Check the saved move, elapsed clocks, controller, exact capture set and final paused position. Preserve the first mismatch before changing state.

[runner]: </Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d6-rim/Attended.md>
[compare]: </Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d6-rim/qualification/board_compare.py>
[resume]: </Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d6-rim/trial-tools/e3.py>
[launch]: </Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/host/Firmware/Tools/launch_reviewed_feedback.py>
[setup]: </Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/host/Firmware/bridge_setup.py>
[lit]: </Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d6-align/Trial.md>
[bench]: </Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d6-playable/bench.json>
[standby]: </Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/host/Firmware/bridge_gameplay.py>
[feedback]: </Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/host/Firmware/bridge_feedback.py>
[optics]: </Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/host/Firmware/bridge_optical_geometry.py>
[align]: </Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/host/Firmware/bridge_alignment.py>
[dark]: </Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/host/Firmware/dark_geometry_registration.py>
[wood]: </Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/host/Firmware/bridge_wood_motion.py>
[runtime]: </Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/host/Firmware/bridge_runtime.py>
[native]: </Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/native/PhysicalGo/Sources/PhysicalAI.swift>
[guidance]: </Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/native/PhysicalGo/Sources/PhysicalGuidanceCoordinator.swift>
[safety]: </Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/native/PhysicalGo/Sources/CameraSafetyLane.swift>
[contract]: </Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/host/Firmware/Host tests/test_alignment_contract.py>
[trial]: </Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d6-playable/Trial.md>
[qualification]: </Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d6-rim/host342/Result.md>
[qualifier]: </Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d6-rim/host342/qualify.py>
[guard]: </Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d6-rim/host342/host_update.py>
[replay]: </Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d6-rim/replay.py>
[result]: </Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d6-rim/Result.md>
[controls]: </Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d6-rim/validation/Result.md>
[rim]: </Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d6-rim/Trial.md>
[cost]: </Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d6-rim/p3-review/Result.md>
[holdtest]: </Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/d6-rim/replay482.py>
