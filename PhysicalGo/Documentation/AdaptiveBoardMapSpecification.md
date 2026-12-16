## December 11 current execution contract — observed play first

Dave approved replacing broad coverage, mandatory legacy affine commissioning and narrow prediction bounds as universal start prerequisites. A fresh observed origin plus independently measured local directions can start guarded closed-loop play while a broad map remains incomplete. Spatial coverage and model validation still describe map quality; they do not veto an available independently bounded local correction. Independent prospective evidence remains necessary to promote a learned revision. This supersedes the earlier map-before-play wording below; historical implementation revisions retain their evidence, not active execution priority.

Installed host5257701 (successor to c64e496) has this local path, fresh-anchor ray transfer and between-move refinement. Native0.322/323 physically completed calibration, Resume and Black D16 acceptance; installed native0.323/324 reconciliation repair621fd0b now physically accepted WhiteQ4 and obtained the actual legal BlackQ16 reply. The pointer corrected to0.856cells; the requested0.30-cell final criterion with bounded continued refinement is installed5257701 and offline-tested, with physical testing pending. No later learned ray revision was physically published or used. The reconciliation fix stays downstream of camera observation and upstream of legal game transition; it does not use a predicted laser point as a stone measurement. [Current roadmap](ImplementationRoadmap.md) · [Installed and physical status](IntegrationChecklist.md) · [Component boundaries](AgentGuide/Architecture.md#board-sensing-mapping-and-learning)

## December 11 runtime ray/plane allowance — ABM-D01 / ABM-D03 / ABM-D06

Dave explicitly authorized substantially wider coarse prediction error because optical correction and continual learning finish the aim. The implemented candidate adds a provisional one-cell model discrepancy floor, retaining the three-cell coarse ceiling and strict held-out error-plus-observation-radius comparison. This is a nominal acquisition allowance, not a measured confidence guarantee or final-indication tolerance. The original standalone zero-floor fit remains immutable; the new allowance has a different candidate identity and identical fitted coordinates/support. Startup and idle fitting use the same runtime policy.

Fresh-anchor transfer preserves original scopes and requires a current independently qualified witness. Idle publication requires disjoint later measurements; original measured support is not expanded. That earlier integration checkpoint is historical. The current observed-local path and ray transfer/refinement are installed; first startup and stone acceptance have physical evidence, while the reply cycle and physical learned-revision use remain open. [December 11 integration and qualification](</Users/Dave/Documents/SGF PLayer/work/calibration-play-20261211/Result.md>)

# Adaptive board mapping specification

<!-- ABM implementation checkpoint -->
## Historical quick-calibration implementation checkpoint

**December 10, 2026.** Quick calibration and its first-game map transfer are implemented in host `926151c` and native `ce76d2c`. A fresh assisted 19-line AI game checks the empty board, takes adaptive stationary-dot measurements and keeps both clocks stopped until calibration finishes and full OFF is confirmed. Readiness requires independent later measurements. Incomplete calibration can fall back to ordinary pointing after OFF. [Implementation and evidence](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/quick-adaptive-calibration-20261210/Result.md>)

**First aim and play.** The validated map and measured anchor remain in memory for that game and setup. The first aim admits the current controller, verifies current dark geometry and measures a fresh dot before using the map. A camera stream identifier or controller session change receives this same fresh check. The learned estimate supplies a nominal step within the existing motion envelope. Optical correction and background refinement continue through the ordinary path.

**Verified offline.** 90 host tests and 16 native point checks pass. Two older native suite failures reproduce against `a1b5ab68`. Five of six simulated starts reached the provisional interior criterion in 15–20 observations. One fell back. Actual startup time, edge coverage and performance with the live camera and engine are open. The objective is coarse readiness for optical acquisition. There is no new performance timeout. Sweeps and light timing codes remain optional.

**Staged and verified.** Signed Physical Go 0.318 build 319 (`9e4a5fe`) and host `1d0385b` are paired in the offline stage. The original signing identity, resources, capture path, v44 firmware, frozen settings and paused save match. The production launcher verified the pair, and 16 additional startup/wire checks passed on its exact profile. [Stage and startup checklist](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/quick-calibration-test-stage-20261210/StartupChecks.md>)

**Attended check.** Current camera geometry passed on frame 555 at 2.051 px. The stationary laser-off check measured 2660/2263, outside the saved 2651/2200 anchor by 9/63 counts against the original 8/5 tolerance. Full OFF and serial release were verified with the game unchanged. [Attended receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/quick-calibration-test-stage-20261210/attended-20261210/Result.json>)

**Next.** Keep the paused game and stones in place. Qualify a starting optical origin through a guarded laser-off adjustment and a new verification before archiving or clearing. The signed paired stage remains ready for later activation.

**Preserved.** The live camera and dark stationary checks were performed with the paused game intact. No pointing, movement command or installation occurred. Host f5b5e24, native 0.317 build 318 and firmware v44 remain installed. Saved game SHA-256 `297b0b64d6a8c83ee844c54a4d09ccc815a17a8810d85e64615fc8fdde219f92` and paused clocks verified. R72 is historical closure evidence.

<!-- /ABM implementation checkpoint -->


**Revision 0.6 — December 10, 2026.** Product requirements reflect Dave's clarifications in the December 10 continuation chat. Implementation mechanisms and unset numerical criteria below remain design decisions. Stable requirement IDs make changes and evidence traceable across conversations.

Physical Go will maintain a continually improving map from actual motor positions to the laser spot's measured position on the Go grid. Adaptive calibration will establish the initial map on an empty board. During ordinary play, every laser appearance will supply an observation opportunity, including the first landing, intermediate correction positions, and the final indication. Map refinement will run between moves on a subordinate background thread and yield to board activity. Aiming and gameplay must never wait for refinement.

The earlier game was archived and the empty-board sparse diagnostic is complete. The frozen nine-point fit was evaluated on three separate in-support landings and nine representative regional landings. The test endpoints inform current-setup qualification while runtime pose support remains bounded by the admitted snapshot. Ordinary play, current-setup response binding, ray/plane map transfer and live refinement remain open. [Nine-region, pan and closure receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/calibration-after-grid-recovery-20261210/sparse-ray-plane-20261210/attended-20261210/skip-ambiguous/recenter/boardwide/east-and-north/reconnected/pan-stability/after-reset/PanRecoveryAndCoverage.json>)

## Authority and status

This specification owns the adaptive-map requirements, interfaces, acceptance criteria, and requirement-level progress. The [implementation roadmap](ImplementationRoadmap.md) owns project priority and task order. The [integration checklist](IntegrationChecklist.md) owns installed and physically validated state. The [decision history](DesignAndDecisionHistory.md) owns rationale and superseded approaches. The [conversation handoff](NextConversationHandoff.md) points to the next executable work.

Related stable topics are PG-W07 and LAS-01 for learning, CAL-01 for setup identity, GEO-07 for geometry changes, TIME-01 and ARCH-02 for scheduling, TEST-01 for evidence, and PG-W05 for ordinary play. Changes to this specification must reconcile those records rather than create another current task queue.

| Capability | Historical state on December 10 — current state above and in checklist |
| --- | --- |
| Adaptive selection of calibration measurements and evidence-based stopping | Coarse point selector, guarded empty-board workflow, full-OFF completion and same-session handoff implemented and offline-tested. Sweep acquisition remains proposed. |
| Continually maintained board-wide map used for nominal aiming | Coarse affine runtime profile, qualified inbox/retention, prospective publication and pinned nominal goal implemented/offline-tested; the first game aim uses the startup map in the offline integration test. Whole-board physical support and attended startup remain open. |
| Observation and local response infrastructure | Qualified per-aim intake and passive report export added to the existing source; bounded cross-aim inbox is consumed by the idle service; full per-aim reports remain separate from the 128-observation retained fitting window |
| Learning from recent physical runs | No validated patches in the reviewed recent runs; repeated O17 observations were stationary and the R72 edge hit was unqualified |
| Subordinate between-move map refinement | Monitored DARK idle admission, cancellation, prospective publication and planner consumption implemented/offline-tested; full-OFF idle and live-load latency comparison remain open |
| Installed system at this checkpoint | Host da06a14, native 0.322 build 323, firmware v44. The paired source includes adaptive startup, intake and idle refinement. The moved setup already has independent diagnostic measurements. First-game admission still needs a qualified measured response, fallback and a compatible ray/plane transfer. See the [current checklist](IntegrationChecklist.md). |

The existing local fine-correction learner is a component to reuse. It does not by itself satisfy the board-wide map, adaptive calibration, first-aim selection, or background scheduling requirements. [Existing learning assessment](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/landing-learning-20261208/LandingLearningAudit.md>)

The [component architecture](AgentGuide/Architecture.md#board-sensing-mapping-and-learning) defines the ownership and interfaces for board observation, geometry, learning and scheduling. The first integration slice covers one current setup and a continuous game. Later recovery can requalify camera and motor relationships independently when components move.

## Product requirements

| ID | Requirement | Observable completion criterion |
| --- | --- | --- |
| ABM-01 | Maintain a standard system map from actual motor positions to measured grid position, with uncertainty and coverage. | Aiming obtains a versioned map through the ordinary host path; unsupported regions are explicit. |
| ABM-02 | Build a coarse initial map by selecting useful measurements on an empty board, comparing stationary dots with measured sweeps. | Each selection uses preceding evidence and records information benefit and estimated acquisition cost. |
| ABM-03 | Minimize players’ wait for a map adequate for optical acquisition and correction, recognizing time, sample count and accuracy trade-offs. | Compare elapsed startup time, movements, observations, error and coverage at the same coarse criterion. A performance target adds no failure or stop state. |
| ABM-04 | Record every distinct laser appearance and all observed positions during correction and holding. | Each observation has a retained disposition; no observation is discarded solely because it missed the requested target. |
| ABM-05 | Update from independently qualified measured evidence, using actual encoders and the measured grid coordinate. | Requested coordinates, unexecuted goals, ambiguous detections, and duplicate evidence cannot become ground-truth labels. |
| ABM-06 | Use eligible observations from ordinary play to improve later aiming. | A later aim can select an updated validated map; errors are measured against predictions frozen before the observations. |
| ABM-07 | Refine the map between moves on a subordinate background thread. | Fitting is admitted only in an eligible idle interval and yields when board or control activity resumes. |
| ABM-08 | Keep board response, camera processing, aiming, controller supervision, and OFF independent of refinement. | No foreground operation waits for a fit, worker shutdown, model serialization, or a lock held during numerical fitting. |
| ABM-09 | Keep one map version through an aiming sequence. | First aim, corrections, and final result identify one immutable map snapshot; late updates become eligible for subsequent aims. |
| ABM-10 | Preserve setup identity and model provenance through calibration and play. | The first aim uses a compatible validated map from the current session. If the setup or controller scope changes, the map requires fresh qualification. Recovering a saved map after a process restart is a later deliverable. |
| ABM-11 | Preserve normal motion, illumination, hand, camera, geometry, and final-indication checks. | A map proposal cannot grant motion/light authority or replace measurement of the resulting dot. |
| ABM-12 | Make progress and failures traceable between conversations. | Requirements link to source, tests, installation receipts, and physical results separately, with current blockers and decisions. |
| ABM-13 | Initial calibration may land several intersections from the intended point when normal optical tracking can acquire and correct it. | Coarse startup readiness and final measured indication use separate criteria; precision refinement does not hold up starting a game. |
| ABM-14 | Evaluate sweep acquisition and optional coded-light synchronization as ways to reduce calibration time. | Sweep samples match exposure-time encoder poses, account for timing/blur/correlation, and compare with dots. Modulation is an optimization, not a new gameplay prerequisite. |

## Intended user flow

1. **Retire the current test game.** Preserve its complete save, clocks, pending-placement state, calibration provenance, and recordings. End/archive it through the supported game lifecycle. Leave White 12 at N18 recorded as unplaced; do not manufacture a placement or result. Physical board clearing belongs to the attended transition to the new session.
2. **Enter empty-board calibration.** Verify the board is empty through normal camera analysis, identify the current camera, board geometry, pointer, controller, and commissioned setup, and establish the normal hardware state. The first measurement uses a qualified acquisition route; uncertainty reduction alone cannot authorize an otherwise inadmissible first probe.
3. **Acquire initial spatial evidence.** A stationary dot anchors one position; a measured sweep may supply many useful positions. A single straight path does not distinguish all two-axis response uncertainties.
4. **Collect informative subsequent measurements.** Compare dots and short sweeps by useful information and elapsed time. Update from eligible positions and choose the next motion to resolve consequential uncertainty. An unexpected miss is evaluated at its actual location.
5. **Begin play when the map supports coarse acquisition and optical correction.** A first landing several intersections away can be adequate. Readiness does not demand final centering accuracy from the initial map. A fixed quota or elapsed-time performance target is neither success nor a new reason to stop the system.
6. **Start a fresh game using the validated map from the same running session.** Verify its compatibility at the calibration-to-play boundary, including current camera, geometry and controller admission. Measure initial landing, each observed correction position, and final indication through the normal camera path.
7. **Refine between moves.** The background worker incorporates eligible observations and publishes a validated revision when resources and the idle window permit. The next aim starts with the latest already available valid snapshot.

The calibration UI should show the current measurement, remaining uncertainty or coverage gaps, and whether the map is ready. It should explain an inability to find another admissible informative probe and support cancellation with the existing shutdown behavior. It must not report completion simply because a probe budget expired.

## What the map represents

The primary prediction is the board coordinate of a laser spot for a measured pair of motor encoders under a particular setup. Its inverse proposes motor positions for a requested board coordinate. The inverse must stay inside mechanically supported poses and identify ambiguity or lack of support instead of silently extrapolating.

The map must expose at least:

- A forward prediction from motor pose to grid coordinate, its uncertainty, and support status.
- A bounded inverse proposal for a target grid coordinate, with predicted landing and uncertainty.
- The local response needed for correction, or an explicit unsupported result.
- Spatial coverage and the conditions under which a prediction is supported.
- The model version, setup identity, contributing observation IDs, fit/validation split, and validation result.

The numerical foundations support affine and quadratic maps; the current runtime uses a provisional coarse affine profile. The final representation and refinement-selection policy remain open. Candidate choices must be compared using the same saved evidence and acceptance tests. A physical mapping model, a local correction field, or a combination may be appropriate; choosing one by name does not establish adequate uncertainty or edge behavior.

Uncertainty must distinguish measurement noise, geometry uncertainty, mechanical settlement, and uncertainty about the mapping itself. More observations must not automatically imply more confidence. Nearby frames of a stationary dot share errors; duplicates and correlated frames cannot be counted as independent spatial evidence. Repeated stationary observations can refine local stability and noise estimates, while motor displacements reveal response direction and scale.

A large discrepancy can increase uncertainty, invalidate a region, or trigger setup revalidation. The fit must not absorb a camera/board/pointer movement into an apparently precise correction to the old setup. General automatic movement compensation remains a separate GEO-07 capability.

## Observation contract

ABM-04 means every laser appearance enters the evidence pipeline. It does not mean every video frame runs another expensive fit or every detected red component enters training. Continuous visibility is one appearance with distinct measured samples, grouped so their correlation is retained. Each appearance ends with its observed outcome, including no reliable localization.

| Record group | Required content |
| --- | --- |
| Identity | Observation and appearance IDs; game/calibration session; aim and correction sequence; setup, camera stream, geometry, controller, and model identities |
| Timing | Original capture and arrival times, measurement completion, command and settlement association, and publication time; retain original clocks |
| Intent | Requested intersection or calibration probe, selected motor goal, prediction made before measurement, predicted uncertainty, and reason for selecting the probe |
| Actual measurement | Actual encoder readings with causal timing evidence, measured camera center, measured grid coordinate, localization and geometry uncertainty |
| Qualification | Current geometry, camera and hand evidence; material/surface result; full receipt and rejection reason; missing or ambiguous input flags |
| Movement | Actual dispatched command, departure and settlement evidence, intervening motion, and link to the preceding compatible measured endpoint |
| Outcome | First landing, intermediate correction, final indication, stationary observation, loss/reacquisition, or failed localization |
| Disposition | Eligible for correspondence fitting, eligible for a response pair, diagnostic only, duplicate/correlated, rejected, or deferred, with reason and policy version |

Preserve the distinction between an absolute correspondence and a response pair. One eligible point can constrain the absolute map locally. A response pair additionally needs two compatible measured endpoints and causal movement evidence. A stationary pair supplies no independent derivative estimate.

Evaluate three errors separately:

1. **Mapping error:** measured grid position minus the pre-measurement model prediction evaluated at the actual settled encoders.
2. **Aiming error:** measured grid position minus the requested target.
3. **Settlement error:** actual settled encoders minus commanded motor goal.

Never substitute the requested target for a measured training label. Preserve off-target but qualified observations. Retain unqualified and uncertain hits for diagnosis, without silently admitting them to a qualified fit. Record why a useful-looking point could not be used.

The R72 edge observation illustrates this separation: it was localized and useful for diagnosing a 127.7-pixel prediction discrepancy, but lacked exposed-board qualification. Its evidence remains diagnostic under the installed policy. A future policy admitting additional material or edge observations requires explicit qualification criteria and matching tests; this specification does not relabel that historical sample.

## Adaptive calibration algorithm contract

For each calibration iteration:

1. Take the latest validated snapshot and any current provisional candidate. Keep the existing commissioned prior as recorded evidence rather than overwriting it.
2. Enumerate a bounded set of mechanically reachable candidate probes under current geometry and normal motion/light constraints. Include choices that separate uncertainty in different motor directions and expose poorly covered board regions.
3. Score the expected reduction in predictive uncertainty over the declared play domain. Account for observations already available, correlated measurements, movement cost, and the chance that a probe cannot be localized. The exact score is a design decision to be evaluated offline.
4. Select the most useful admissible probe under that score. Save the candidate model version, planned motor position, prediction, uncertainty, and selection score before movement or measurement.
5. Execute through the existing motion, settlement, prelight, and optical checks. Use the actual encoder pose when comparing the new measured dot with the frozen model.
6. Score the old prediction before incorporating the new observation. Update the provisional candidate using eligible data and re-evaluate readiness.

The aim is a short useful startup, balancing information gain, travel/settling time, exposure/processing cost and the correction work left for ordinary aiming. Fewest dots is one metric, not the entire objective: a sweep may collect many samples quickly. Compare cost-aware adaptive selection with a well-spread fixed sequence and sweep paths. No globally optimal sequence is claimed. Existing motion and measurement checks still apply.

Elapsed time is a performance measure and optional soft target, never an added timeout or failure gate. Missing duration estimates fall back to information/distance ordering. Bounded computation and finite replay batches remain implementation resource limits; a batch ending is not a mandate to stop the product. The integrated workflow must continue, choose another useful measurement, or use an already qualified coarse map/fallback as appropriate. If progress stalls, distinguish redundancy, visibility, model mismatch and missing directions without converting a performance shortfall into a new global fault.

## Readiness and validation

Map quality must be evaluated over a declared domain in motor and board coordinates. A broad map remains the intended result; partial coverage and extrapolation must be labeled. Gameplay readiness is separate: a fresh observed origin and usable measured local direction can admit ordinary independently bounded correction without completing that map. Local correction or reacquisition outside map support does not count as learned coverage. A prediction alone never supplies its own physical containment proof.

Use named, versioned criteria rather than scattering numerical constants:

| Criterion | Meaning | Draft status |
| --- | --- | --- |
| Coarse acquisition tolerance | Initial landing error that ordinary optical acquisition/correction can recover; several intersections can be acceptable | Exact operational range must reflect current acquisition and correction behavior; not final-centering tolerance |
| Prediction confidence | Required uncertainty coverage at that tolerance | Confidence level and empirical coverage test to be selected |
| Spatial support | Regions, directions, and pose conditions that must pass | Whole-board intent agreed; discretization and continuous-region checks to be specified |
| Validation sufficiency | Evidence independent of fitting that is needed before promotion | Sequential prediction scoring required; held-out final-candidate rule to be specified |
| Startup performance target | Desired time to begin play; guides comparisons and ordering, never terminates calibration | Measure actual motion, settling, capture, analysis and correction costs; no hard elapsed-time limit added |
| Gameplay responsiveness | Maximum tolerated refinement-induced scheduling delay | No foreground wait is required; measurable latency budget must be established before release |

The coarse-start completion rule uses current observed acquisition and local-response evidence, not the later broad-map or precision goal. Low training residual alone is insufficient to promote a learned map. Each prospective prediction must be frozen before seeing its measured outcome. A measurement can validate the preceding model and then improve its successor, but it cannot independently validate the successor that just fitted it. The final promoted candidate needs independent validation under the selected policy.

Validate uncertainty against observed errors, including edge, interior, direction, settlement, and visibility strata. If error exceeds the predicted bound, record the miss and revise or reject the uncertainty model rather than silently narrowing the evaluation set. Compare against the commissioned baseline on the same held-out observations.

Keep calibration readiness, initial aiming accuracy, final measured indication, and optical clearance as separate criteria. The ordinary runtime distinguishes a 1.0-cell ordinary-play indication tolerance from a 0.20-cell fine/experimental criterion. Older prose sometimes describes 0.20 as universal. Neither number automatically becomes the new calibration threshold, and this draft does not change either runtime setting. The desired degree and timing of precise final centering must be reconciled explicitly with ordinary-play behavior.

## Sweeps and optional light timing codes

Dave proposed diagonal sweeps to collect many spatial observations without repeated stop/settle/capture cycles. Evaluate them as a startup optimization. Crossing diagonals can identify an affine two-axis map, while a single diagonal cannot. Two exact diagonals still leave one quadratic curvature direction unobservable; an offset path or later game observations can supply that information. Do not require extra precision paths before play when a coarse map already supports acquisition and correction.

Each moving observation needs a motor pose for the camera exposure interval. The current production correspondence path uses causally later **stationary** encoder evidence; it cannot qualify a moving sweep by relabeling that later pose as the exposure pose. A sweep adapter must preserve measured encoder timestamps, clock alignment uncertainty, exposure duration, motion blur and correlated samples. Shared timing error is systematic and must not disappear merely because many nearby frames were collected. Until a moving-sample adapter exists, the sweep replay is an offline experiment only.

A known, nonperiodic light pattern could help estimate camera/controller clock offset. Current firmware uses binary GPIO on/off on pin 2 and exposes no brightness-level command. Controller-timestamped coded pulses are a proposed option; true brightness/PWM support depends on the actual laser driver and remains unverified. The source command named `SWEEP` enables an illuminated session; its name does not establish synchronized diagonal acquisition or intensity modulation. Neither the firmware nor the current hardware configuration was changed for this proposal.

Compare unmodulated sweeps, coded pulses and stationary measurements using startup time, usable independent spatial information, acquisition/correction success and timing error. Simulated code recovery is not a physical synchronization precision claim. Camera exposure integration, possible rolling shutter, dropped frames, ambient light and exposure changes require measured evaluation. Modulation is optional: inability to decode a timing pattern must not add a global stop condition or make an otherwise usable stationary/coarse path unavailable.

## Learning during ordinary play

At aim start, the host pins one completed validated snapshot compatible with the current setup. The snapshot may propose the first motor goal and local corrections within its support. Existing measured feedback and clearance checks continue to govern the move. Where the map cannot support a proposal, use the existing qualified fallback or report that the move cannot be acquired.

Collect observations from first light through every measured adjustment to final indication. The current aim can respond to its newly measured error using ordinary feedback, while its map coefficients remain fixed. Those observations enter the background refinement input for later aims. No extra motion, dwell, or illumination is introduced solely to collect gameplay training data.

A miss does not automatically disqualify a sample. The measured location is useful if its localization, encoders, geometry, and material qualification are adequate. Conversely, an on-target appearance does not establish a reliable label when its evidence is ambiguous.

Map refinement is standard behavior, enabled as part of normal operation. It may abstain, defer, or retain the incumbent when new evidence is insufficient. The user should not need to run a separate learning experiment or manually promote every normal update.

## Background scheduling and publication

Use a subordinate background thread for orchestration and bounded refinement work. The foreground owns board activity and hardware actions. A thread label or nominal low priority is insufficient: the implementation must demonstrate that fitting does not starve critical work through shared locks, the Python interpreter, native numerical-library threads, memory pressure, or I/O.

An eligible between-move interval requires verified OFF or an explicitly monitored DARK state, no active aim or move preparation, and no current board event demanding processing. Waiting for a human while the dot remains lit is not automatically a fitting window. Gathering an already available observation and fitting a new map are separate operations.

On board activity, hand detection, a new move/aim request, geometry loss, cancellation, or shutdown, revoke the refinement window immediately. The worker must yield at bounded checkpoints; foreground work must proceed without joining it. If a numerical kernel cannot be interrupted, bound its size and resource consumption so it cannot block the critical paths. Measure and constrain any internally spawned numerical threads.

Use a bounded observation queue or bounded batches. Queue pressure must never block camera delivery or controller work. Coalesce redundant stationary samples, defer fitting, or record explicit omissions under the retention policy. Preserve useful distinct positions and exact diagnostic evidence where available; do not delete historical recordings to manage a live queue.

The worker reads an immutable input snapshot and builds a private candidate. It validates the candidate outside foreground locks. Publication is a short versioned pointer/state exchange with no fitting, filesystem write, or serialization inside the critical section. Publication must recheck setup identity, input generation, and worker cancellation so obsolete work cannot replace a newer map.

A new aim takes the latest already published valid snapshot and never waits for an unfinished fit. If a candidate completes after that selection, it can become available for a subsequent aim, subject to the same publication checks. OFF, hardware supervision, and board analysis have no dependency on this publication.

For the first continuous-session trial, keep the calibrated map and observation provenance in memory from calibration into play. Test the transfer with normal controller admission and any session identity change it causes. The process lifetime alone does not establish compatibility.

For later interruption recovery, persist maps and observation provenance away from the foreground path. A model loaded after restart requires current setup compatibility and revalidation before use. Corrupt, obsolete, or incompatible candidates leave the existing fallback available and retain a diagnostic reason.

## Sparse ray/plane candidate and comparison

The first sparse trial uses the existing ray/plane solver on qualified, distinct measured encoder and board pairs. Its inverse stays within the existing host bounds and the observed pose hull. The candidate keeps camera geometry and motor response separate. Before each aim, freeze the initial sparse map, the last learned candidate and the dense reference. Score each eligible landing against all three at its actual measured encoder pose. Within an aim the predictions share one frozen snapshot of each model. Once the aim ends, the replay or background path may update the learned candidate. Preserve a separate test set through all revisions, and report extrapolation separately from coverage. The operational path needs its own later validation and current setup admission.

The dense reference is a fixed comparator. In a live comparison it must predate the scored aims and share the exact current scope. In offline blocked replay it may use a larger training partition. The holdout remains disjoint from that partition, and a reference fit from later training cannot stand in for a model available at an earlier live aim. Elapsed time and lag from measurement to candidate availability are distinct from prediction error and coverage. See the [current work and trial stage](ImplementationRoadmap.md#pg-w07-handoff-and-parallel-work).

## Runtime integration at revision 0.3

The host creates the optional map service without starting a thread in the backend constructor. An aim registers its setup, camera epoch, geometry digest, controller session and commissioned seed after controller admission. The idle scheduler drains qualified measurements and fits only while the existing monitored DARK/clear-board scope remains current. Both scheduler and numerical worker request thread-local background QoS. Fitting uses bounded pure-Python work with cancellation checks, without an internal numerical thread pool. A failed or late refinement does not stop play or replace a version already pinned by an aim.

The evidence bank retains up to 128 observations, combining up to 16 spatial-support observations with recent evidence. Cancelled intake retains its pending batch. Independent validation excludes training identities, groups and poses. Contradictory later qualified evidence can revoke older map selection even when it is correlated and cannot validate a fit. Reports retain first, correction, final and diagnostic dispositions plus frozen-map residuals.

The provisional runtime profile uses a commissioned affine inverse, a one-cell discrepancy floor and a three-cell conditional prediction threshold. Its evaluation sites are the commissioned 3-by-3 board lattice filtered by existing motor limits. These are explicit implementation choices for coarse nominal proposals, **not measured acquisition limits, whole-board certification, final-indication tolerances or new motion/light permissions**. Optical correction and original independent route/landing checks still govern use. Higher-order model selection and precise refinement remain unresolved under ABM-D01/D02. Archive serialization exists, but the runtime does not yet save or restore models automatically.

[Runtime service](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/adaptive_map_service.py>) · [Runtime admission](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/bridge_runtime.py>) · [Nominal departure](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/Firmware/feedback_held_departure.py>) · [Evidence](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/adaptive-map-runtime-20261210/Result.md>)

## Quick calibration in the native game flow (revision 0.5)

The ordinary Start path for an assisted 19-line AI game requests calibration after the existing stable empty-board check when the host supports it. Clocks stay stopped. The host runs one guarded calibration worker, with separate training and later validation, and sends a completion receipt only after verified full OFF. The finite coarse criterion evaluates an interior 3-by-3 grid at board indices 5, 9 and 13 under a three-intersection conditional threshold. The fit never supplies beam or travel authority. Incomplete optional calibration returns to ordinary play through the same OFF flow. Existing safety failures keep their original handling.

The candidate is retained in memory with its original evidence and the exact game and commissioned setup identities. At the first assisted aim, normal admission and fresh dark geometry checks precede a new qualified measurement at the calibration anchor. The new dot must agree at the actual encoders before the host selects that map. This allows a new controller session and native camera stream identifier with unchanged setup identity and fresh proof. An eligible map can propose a bounded nominal step through the existing response envelopes. Optical correction decides the indicated result. A target outside observed support retains the ordinary fallback. [Evidence and open physical work](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/quick-adaptive-calibration-20261210/Result.md>)

## Integration boundaries

| Existing source | Intended use and required change |
| --- | --- |
| `Firmware/bridge_feedback.py` | Capture the complete aim sequence and pin one map version. Preserve current write and publication guards. |
| `Firmware/feedback_sparse_session.py` and `feedback_observed_grid.py` | Reuse observation identity, motion associations, model ownership, and validated local response patterns. Extend or adapt rather than claim the local learner is already a board-wide map. |
| `Firmware/feedback_observed_correspondence.py` and `feedback_response_capture.py` | Reuse qualified correspondence and typed evidence paths; make first, intermediate, final, and rejected observations traceable. |
| `Firmware/feedback_response_evidence.py` | Reuse bounded retention and explicit omission reporting; keep disk work outside critical control. |
| `Firmware/feedback_held_departure.py` | Accept an eligible nominal proposal from the pinned map while preserving independently governed route/landing checks and qualified fallback. |
| `Firmware/calibration_three_point_feedback.py` and commissioning tools | Reuse measurement and setup plumbing. Replace fixed probe selection for the new adaptive workflow; retain original commissioning evidence. |
| Existing preparation and work-budget mechanisms | Reuse cancellation and critical-work precedence. The existing optional preparation caller waits for completion, so it cannot be used unchanged as the first-aim learning call path. |

Source paths are relative to the current [host worktree](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207>). Native game/archive and calibration UI changes must use the actual release source named in the integration checklist; the canonical documentation checkout is not assumed to be current application source.

The first implementation uses learned predictions for nominal aiming. Changing clearance envelopes or claiming a physically certified error bound is a separate evidence-backed change. A narrower statistical uncertainty estimate cannot silently relax motion or illumination checks.

## Acceptance tests

| ID | Required scenario and pass condition | Requirements |
| --- | --- | --- |
| ABM-T01 | A single observation anchors one position but leaves unobserved motor directions uncertain; a rank-deficient sequence cannot declare a validated broad map. A separate qualified directional prior can support observed local readiness. | 01–03, 05 |
| ABM-T02 | Adaptive selection responds to a changed uncertainty field and prefers informative admissible probes over redundant points; it never selects an inadmissible probe. | 02–03, 11 |
| ABM-T03 | On disjoint synthetic scenarios and available retained real evidence, compare adaptive and fixed sequences at identical readiness criteria. Publish dot counts, errors, coverage, and failures without promising universal superiority. | 03, 12 |
| ABM-T04 | An off-target qualified dot trains on its measured grid coordinate and actual pose. Altering the requested target does not alter that training label. | 04–06 |
| ABM-T05 | First landing, multiple corrections, final indication, repeated stationary samples, and a failed appearance have complete sequence/disposition records. Duplicate frames do not inflate confidence. | 04–06 |
| ABM-T06 | Wrong encoders, missing causal motion, ambiguous spots, stale frames, geometry mismatch, hand entry, and unqualified surfaces are rejected or retained diagnostically with reasons. | 05, 10–11 |
| ABM-T07 | Frozen predictions are scored before fitting. A candidate cannot validate on its own fitting data; overconfident and edge-failing candidates fail promotion for their claimed domain without blocking an independently available local correction. | 01–03, 06 |
| ABM-T08 | An intentionally slow or stuck refinement never blocks board events, next-aim start, or OFF. Test saturated input and numerical-thread contention, and compare critical-path latency with refinement disabled. | 07–08 |
| ABM-T09 | A fit completing during an aim cannot change that aim's version. A later aim can use the completed revision. | 06, 09 |
| ABM-T10 | Setup change, worker cancellation, stale input generation, and out-of-order completion prevent obsolete publication. Restarted/corrupt maps cannot gain control authority without revalidation. | 08–10 |
| ABM-T11 | Out-of-region targets may use explicit advisory extrapolation or the measured local route, subject to independent current step and landing checks; unavailable evidence requires reacquisition or pause. Learned predictions cannot bypass travel, settlement, prelight, or final measured-indication checks. | 01, 11 |
| ABM-T12 | Attended transition preserves the archived game and recordings, verifies an empty board, completes adaptive calibration under the declared criteria, then starts a fresh game using a fresh observed origin and measured local direction, selecting a validated current-session map when one is available and compatible. Record actual map use separately from successful local guidance. | 02, 10–12 |
| ABM-T13 | Ordinary new-game aims retain intermediate samples and demonstrate background updates used on later aims, with physical error and responsiveness measurements. | 04–09, 11–12 |
| ABM-T14 | Exceeding a startup performance target does not stop or filter useful calibration work; missing time estimates fall back. Compare coarse startup and later precision costs separately. | 03, 13 |
| ABM-T15 | A coarse initial miss within the optical acquisition/correction range reaches the final measured indication and supplies learning observations. Several-cell misses do not fail solely for exceeding a precision-map target. | 06, 11, 13 |
| ABM-T16 | Compare one diagonal, crossed diagonals and an additional independent path; correlated samples cannot fake rank or precision. Moving exposure poses and optional timing codes are tested under delay/blur/dropouts before live qualification. | 02–05, 14 |

Unit/synthetic tests establish logic and bookkeeping. Saved-frame replay establishes behavior on those original inputs. Only attended measurements establish physical calibration quality, board responsiveness, and benefit during play. Report each category separately.

## Implementation milestones and evidence tracking

This table tracks this specification's deliverables; global order remains in the roadmap. A milestone is not complete until its stated evidence exists. Use the states **specified**, **implemented**, **offline-tested**, **installed**, and **physically validated** independently.

| Milestone | Deliverable and exit evidence | Current state |
| --- | --- | --- |
| ABM-M1 | Observation/model interfaces, uncertainty representation comparison, readiness parameters, and deterministic replay harness; T01, T04–07 | Model/observation interfaces, conditional uncertainty, qualification adapter and replay implemented/offline-tested. Physical coverage/confidence and retained-camera replay remain open. |
| ABM-M2 | Adaptive selector and stopping logic, with fixed-sequence comparison; T02–03, T07 | Point selector and guarded in-app fit/freeze/validate flow implemented and offline-tested at 926151c / ce76d2c. Installed timing and acquisition coverage remain open. Sweep and light-code replay is synthetic. |
| ABM-M3 | Complete gameplay observation intake, subordinate refinement, immutable publication, and version pinning; T05, T08–10 | Qualified intake/retention, monitored DARK idle admission/cancellation, subordinate refinement, prospective publication and aim-version pinning implemented/offline-tested at 3a24074. Live-load latency comparison and full-OFF idle integration remain open. |
| ABM-M4 | Normal first-aim/correction integration, qualified fallback, same-session calibration-to-play map transfer, and calibration/game lifecycle UI; T06, T10–11 | Bounded inverse, normal rapid/bounded nominal aiming with independent checks/fallback, and replay archive implemented/offline-tested. Quick native calibration and same-session transfer after fresh geometry and dot revalidation implemented and offline-tested at 926151c / ce76d2c. Disk persistence and restart revalidation are deferred under ABM-D06. |
| ABM-M5 | Scoped release and attended empty-board calibration followed by a fresh game; T12–13 | No new installation, calibration or physical execution; game and hardware state preserved. |

For each implementation checkpoint record: requirement IDs, source commit or exact diff, affected files, test command and result, evidence paths, known failures, installed identity if changed, and physical claim if measured. Keep prior failed attempts and explain why a successor differs.

## Open design decisions

| ID | Decision to resolve | What must determine it |
| --- | --- | --- |
| ABM-D01 | Map representation and uncertainty estimator | Behavior with one point, two-axis observability, nonlinear response, edge error, calibration cost, and runtime budget |
| ABM-D02 | Coarse acquisition readiness, later refinement tolerance, coverage and validation | Several-intersection initial misses are acceptable if current optical acquisition/correction can recover; do not delay play for fine map accuracy |
| ABM-D03 | Measurement selection score and startup time trade-off | Useful information per elapsed time, visibility, travel/settling cost, correlated samples, and adaptive/fixed/sweep comparisons; time goals never add stop conditions |
| ABM-D04 | Evidence qualification and correlation policy | Reuse of current exact-frame and encoder checks; qualified use of single-frame measurements; explicit handling of uncertain or edge/material hits |
| ABM-D05 | Background thread admission, yield latency, numerical parallelism, queue bounds, and publication mechanics | Contention and cancellation tests on the target machine with current camera/controller deadlines |
| ABM-D06 | Persistence and setup revalidation | For the first trial, define the current-session transfer and qualify any scope change at gameplay admission. After that trial, decide what evidence should survive a process restart and how it earns revalidation. |
| ABM-D07 | Usable indication versus precise final centering | Reconcile the desired precise corrections with the installed ordinary-play 1.0-cell and fine/experimental 0.20-cell behaviors; record any policy change explicitly |
| ABM-D08 | Stationary dots versus crossing sweeps and hybrid startup | Coarse acquisition sufficiency, exposure-pose alignment, correlation, uncertainty and measured startup cost |
| ABM-D09 | Optional controller-timestamped light code; brightness capability | Binary output exists; PWM driver support unverified. Compare practical timing information without adding a calibration prerequisite |

These decisions do not reopen the product direction. Continual learning, adaptive empty-board initialization, learning from the full aim sequence, and subordinate between-move refinement are agreed requirements. Numerical and implementation choices need evidence.


## Current checkpoint and conversation handoff

The latest morning trial closed with full OFF and released serial after successful Resume/Black placement and a reproduced White acceptance blocker. Complete the focused native reconciliation repair and legal reply cycle, then demonstrate physical prospective learned-revision use under ABM-T13. Current admission implementation and first local indication are complete; do not repeat the older diagnostic qualification as a prerequisite. Use the [paste-ready handoff](CalibrationHandoffPrompt.md) and the [implementation roadmap](ImplementationRoadmap.md#pg-w07-handoff-and-parallel-work). [Nine-region, pan and closure receipt](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/calibration-after-grid-recovery-20261210/sparse-ray-plane-20261210/attended-20261210/skip-ambiguous/recenter/boardwide/east-and-north/reconnected/pan-stability/after-reset/PanRecoveryAndCoverage.json>) [Installed binding and runtime audit](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/calibration-after-grid-recovery-20261210/sparse-ray-plane-20261210/attended-20261210/skip-ambiguous/recenter/boardwide/startup-admission.json>)

### Earlier N18 baseline

The December 10 clarification supersedes the older instruction to finish N18 recovery before adaptive calibration. Preserve R72 as historical evidence; do not keep N18 recovery first in a competing plan.

At the earlier checkpoint the saved game was `25D977E1-9A0D-4D10-AD48-0F45CC0CC876`, with 12 decisions, White 12 at N18 pending and unplaced. Its readback SHA-256 is `297b0b64d6a8c83ee844c54a4d09ccc815a17a8810d85e64615fc8fdde219f92`. Elapsed clocks are Black `8375.871151706204` and White `213.44609124958515` seconds. No game-ending, board-clearing, camera, motor, or laser action was performed while drafting this specification. R72 was the full-OFF and serial-closure evidence for that historical checkpoint.

Before this priority correction, a small diagnostic source fix was prepared: preserve the temporary surface-qualification receipt when first-light admission fails, without publishing the rejected observation or its model. Its focused regression fails on the original code and passes with the fix. A 29-method check has 28 passing methods and one pre-existing refusal-message test with three failing subcases, reproduced against the original source. This fix is uninstalled and is not an adaptive-map implementation. [Check output](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/adaptive-map-20261210/receipt-regression-tests.log>) · [Original-source failure](</Users/Dave/Documents/SGF PLayer/work/warm-camera-recovery-20261203/indication-binding-20261207/review/adaptive-map-20261210/preexisting-refusal-test.log>)

At the next handoff, update this checkpoint with completed milestone/test IDs, unresolved decisions, exact current source and installation, preserved game/archive state, and the next concrete action from the roadmap. Keep `geometry.prof` and the pre-existing learning/operation documentation edits intact. Follow the shared capture-storage contract before recording work and give advance notice before any desktop screenshot.

## Revision history

| Revision | Date | Change |
| --- | --- | --- |
| 0.6 | December 10, 2026 | Records the completed current-setup sparse diagnostic and regional validation, and separates measured coverage from runtime admission and live refinement. |
| 0.5 | December 10, 2026 | Records guarded quick calibration, confirmed OFF completion, fresh-dot map transfer, fallback and offline evidence. |
| 0.4 | December 10, 2026 | Prioritizes quick calibration and in-memory map transfer into a continuous first game. Defers automatic recovery of learned maps after app or driver restart. |
| 0.3 | December 10, 2026 | Records implemented/offline runtime idle refinement, bounded retention, prospective publication, pinned nominal aiming and fallback; documents provisional coarse profile, preserved baseline/test timing failures, and remaining persistence/calibration/physical work. |
| 0.2 | December 10, 2026 | Initial calibration is coarse acquisition, potentially several intersections off; precision improves during optical correction/play. Startup time is an optimization, never a new timeout. Adds sweep and optional coded-light timing investigation, implemented/offline status and tests. |
| 0.1 | December 10, 2026 | Captures Dave's clarified standard operating model: adaptive empty-board initialization, continual learning from every measured appearance, full aiming-sequence evidence, and subordinate between-move refinement. Replaces N18-first project priority; physical game transition remains unexecuted. |
