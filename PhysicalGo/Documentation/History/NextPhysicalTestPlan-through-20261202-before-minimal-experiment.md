# Next Physical Go test — December 2

Goal: fresh game on **0.301/build302**, first White acquisition/click/normal-refresh/
placement acceptance, and fresh fully-OFF shutdown. Software is installed inactive;
there is no qualified sparse binding or pending READY.

## Delegation

Dave explicitly requests **less expensive models** for bounded implementation,
independent review, offline tests and saved-data replay. Parallelize independent
work when the time/cost benefit exceeds coordination overhead. Use clear
interfaces and separate file ownership; reuse agents when useful. Root owns
architecture, integration and final review and is the **sole hardware/controller
owner**. Camera/serial/app actions and dependent operations stay coordinated and
sequential. This guidance and authorization carry into the new conversation.
Six lower-cost agents performed the current component work and reviews.

## Test sequence

1. Read the current handoff, this plan and IntegrationChecklist, then
   `work/new-location-20261201/session-status.json`. Check existing runs before
   opening any device. Reconfirm empty board/final position, physical power state,
   actual board webcam/controller identity, installed app and paused game.
2. Recheck grid, empty readings and wooden boundary with **actual board webcam
   frames**. Give Dave advance notice before any desktop screenshot; never use
   one as board evidence. Refit the grid or refresh the reference only if its
   corresponding check fails, with backup first. A USB-port change alone does
   not warrant geometric recalibration. Future grid reacquisition after moving
   equipment should also reestablish the wooden boundary.
3. Obtain **one fresh stationary initial-spot observation**, using the frozen
   `Firmware/Tools/commission_gameplay_calibration.py --initial-spot-only`
   workflow with reviewed arguments/paths and actual READY. It establishes the
   current released pose/dot; it does not recollect the three seed points or run
   a dense tour. Prepare the concrete wrapper and verify its source pins before
   asking READY. No `initial_spot_verified` report exists yet. Retain actual
   camera/pose evidence and the clean fully-OFF result; do not fabricate either.
4. Create a NEW versioned qualified package from the inactive preview, actual
   stationary report, explicit camera requalification and preserved seed source.
   Use `feedback_sparse_binding.py` and `feedback_sparse_detector_config.py`;
   pin every artifact and the native helper. Independently verify admission and
   package inventory before repinning the production launcher. Keep the preview
   immutable and the native app at 0.301/build302.
5. Use `/Users/Dave/Documents/SGF PLayer/work/PhysicalGo-Play.command` in a **PTY**
   for gameplay. At its actual READY prompt, ask Dave here and WAIT for a fresh
   reply. Historical READY replies do not authorize a new run. Tell him when to
   reconnect power if needed and when to play Black. The old production setup
   must not be used for play at this new location.
6. On the first White reply, measure acquisition time (separate internal feedback
   time from request-to-indication), verify the intended crossing, click and
   holding through a normal refresh, then invite White placement and verify
   acceptance. Stop cleanly and obtain a **fresh controller fully-OFF receipt**:
   laser OFF and motor power released. Save stalls/exact frames for replay.

The first trial uses the frozen three-point seed plus optical corrections.
Learned updates remain review-only. Preserve all games, original references and
calibrations. Exact installation, backup, seed, clock-setting and permission
details are in [current handoff](/Users/Dave/SGFPlayerClean/PhysicalGo/Documentation/NextConversationHandoff.md).
[Previous test-plan history](/Users/Dave/SGFPlayerClean/PhysicalGo/Documentation/History/NextPhysicalTestPlan-through-20261202-before-sparse-handoff.md) is preserved intact.
