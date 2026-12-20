#!/usr/bin/env python3
"""Compare archived callback opportunities to a candidate schedule without opening pixels."""
import argparse
from bisect import bisect_left, bisect_right
from collections import Counter, defaultdict
import hashlib
import json
from pathlib import Path
from statistics import median


ATTENDED = Path("/Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended")
SESSIONS = (
    "w92-live-1", "d8-live-1", "e7-support-1", "o11-349-1/session",
    "screen352-352-1/session", "screen352-white120-1/session",
    "d17-353-1/session", "white126-353-5/session", "black171-358-10/session",
    "black173-359-4/session",
)
FULL = "camera_safety_ready"
DIRECT = "camera_safety_applied"
AGE_LIMIT = .2
CLOCK_GAP = .65
INTERVAL = 10.
START_LATENCIES = (.025, .050, .100)
JOIN_TOLERANCE = .002


def read(path):
    return json.loads(path.read_text())


def stats(values, scale=1):
    values = sorted(values)
    if not values:
        return {}
    return {
        "n": len(values),
        "p50": round(median(values) * scale, 4),
        "p95": round(values[int((len(values) - 1) * .95)] * scale, 4),
        "p99": round(values[int((len(values) - 1) * .99)] * scale, 4),
        "max": round(values[-1] * scale, 4),
    }


def join_full(full, direct):
    """Join stamped IDs first. Approximate the exposure on older trace fields."""
    by_id = {(r["fields"].get("streamEpoch"), r["fields"].get("frameID")): r for r in direct}
    ordered = sorted(direct, key=lambda r: r["metrics"]["captureUptime"])
    captures = [r["metrics"]["captureUptime"] for r in ordered]
    for row in full:
        fields = row["fields"]
        match = by_id.get((fields.get("streamEpoch"), fields.get("frameID")))
        if match is not None:
            yield row, match, "frame_id"
            continue
        capture = row["uptimeSeconds"] - row["metrics"]["captureAgeSeconds"]
        left = bisect_left(captures, capture - JOIN_TOLERANCE)
        right = bisect_right(captures, capture + JOIN_TOLERANCE)
        if right - left == 1:
            yield row, ordered[left], "capture_time"
        else:
            yield row, None, "unjoined" if left == right else "ambiguous"


def periodic_only_controls(direct, windows):
    """Negative control that wrongly makes the 10 s lane the only stone reader."""
    good = [r for r in direct if r["fields"]["valid"] == "true"
            and r["fields"]["handObstructed"] == "false"
            and 0 <= r["metrics"]["captureAgeSeconds"] < AGE_LIMIT]
    offered = [r["uptimeSeconds"] for r in good]
    result = []
    if not offered:
        return result
    for start, end, name, move in windows:
        missed = 0
        delays = []
        for phase_index in range(100):
            # Sweep the timer's due boundary at this event. Long unrelated
            # sequences of near-regular samples can otherwise collapse phases.
            due = start - INTERVAL + phase_index / 10
            found = None
            while due <= end:
                ix = bisect_left(offered, due)
                if ix == len(good) or offered[ix] > end:
                    break
                if start <= good[ix]["metrics"]["captureUptime"]:
                    found = offered[ix]
                    break
                due = offered[ix] + INTERVAL
            if found is None:
                missed += 1
            else:
                delays.append(found - start)
        result.append({"kind": name, "move": move, "timer_phase_trials": 100,
                       "phases_without_eligible_exposure": missed,
                       "first_possible_dispatch_ms": stats(delays, 1000)})
    return result


def clock_sample(receipt, direct, full, decisions):
    press = receipt["clockPressUptime"]
    acceptance = receipt["capturedAtUptime"] + receipt["ageSeconds"]
    number = receipt["moveNumber"]
    received = decisions.get(number + 1)
    window = [r for r in direct if press - CLOCK_GAP <= r["metrics"]["captureUptime"] <= acceptance]
    before = [r for r in window if r["metrics"]["captureUptime"] <= press + 1e-6
              and r["fields"]["handObstructed"] == "true"]
    clear = [r for r in window if r["metrics"]["captureUptime"] >= press - 1e-6
             and r["fields"]["handObstructed"] == "false" and r["fields"]["valid"] == "true"]
    available = [r for r in full if press <= r["uptimeSeconds"] <= acceptance]
    return {
        "move": number, "point": receipt["point"], "press_source": receipt["clockPressSource"],
        "press_uptime": press, "acceptance_uptime": acceptance,
        "exit_to_recognition_ms": round(1000 * (acceptance - press), 3),
        "exit_to_ai_receipt_ms": round(1000 * (received - press), 3) if received else None,
        "direct_hand_inside_frames_in_prior_650ms": len(before),
        "direct_clear_frames_in_650ms_after_press_before_acceptance":
            sum(r["metrics"]["captureUptime"] <= press + CLOCK_GAP for r in clear),
        "first_clear_direct_after_press_ms":
            round(1000 * (clear[0]["metrics"]["captureUptime"] - press), 3) if clear else None,
        "full_callbacks_from_press_until_acceptance": len(available),
        "full_callbacks_inside_650ms_after_press_until_acceptance":
            sum(r["uptimeSeconds"] <= press + CLOCK_GAP for r in available),
        "crossed_pause": receipt.get("clockPressCrossedPause", False),
    }


def analyze(folder, label):
    assert (folder / "closed.json").is_file(), folder
    raw = (folder / "native-play.jsonl").read_bytes()
    rows = sorted((r for r in map(json.loads, raw.splitlines()) if r["source"] == "native"),
                  key=lambda r: (r["uptimeSeconds"], r["eventSequence"]))
    assert len({r["clockDomain"] for r in rows}) == 1, folder
    offset = median(r["unixSeconds"] - r["uptimeSeconds"] for r in rows)
    origin, finish = rows[0]["uptimeSeconds"], rows[-1]["uptimeSeconds"]
    direct = [r for r in rows if r["event"] == DIRECT and "captureUptime" in r["metrics"]]
    full = [r for r in rows if r["event"] == FULL and "captureAgeSeconds" in r["metrics"]]
    decisions = {int(r["fields"]["moveNumber"]): r["uptimeSeconds"] for r in rows
                 if r["event"] == "ai_decision_received"}
    thinking = {int(r["fields"]["moveNumber"]): r["uptimeSeconds"] for r in rows
                if r["event"] == "ai_thinking_requested"}
    ai_windows = [(start, decisions[number], number) for number, start in thinking.items()
                  if number in decisions and start < decisions[number]]
    moves = {r["number"]: (r, r["at_unix"] - offset) for r in
             (read(p) for p in sorted(folder.glob("move-*-complete.json")))}
    clocks = [clock_sample(read(p), direct, full, decisions) for p in
              sorted(folder.glob("withdrawal-*.json"))]
    human = [(moves[n - 1][1], at, n) for n, (move, at) in moves.items()
             if n - 1 in moves and "decisionReceivedAtUnix" not in move
             and "decisionReceivedAtUnix" in moves[n - 1][0] and moves[n - 1][1] < at]
    protected = [(at - CLOCK_GAP, at + .65, "move_confirmation") for _, at in moves.values()]
    protected += [(c["press_uptime"] - CLOCK_GAP, c["acceptance_uptime"] + .65, "clock_evidence")
                  for c in clocks]
    protected += [(at, at + .65, "ai_decision") for at in decisions.values()]
    protected += [(r["uptimeSeconds"], r["uptimeSeconds"] + .65, "camera_scope_or_recovery")
                  for r in rows if r["event"] in ("camera_authority_epoch_changed", "camera_recovery_admission")]
    capture_windows = []
    for prompt in sorted(folder.glob("move-*-screen-capture-prompt.json")):
        move = int(prompt.name.split("-")[1])
        record = read(prompt)
        start = record["at_unix"] - offset
        completion, end = moves[move]
        capture_windows.append((start, end, move, completion["removed"]))
        protected.append((start, end, "confirmed_capture_prompt_to_save"))
    for number, (move, at) in moves.items():
        if move["removed"] and number not in [c[2] for c in capture_windows]:
            # The retained receipt confirms the count but does not time individual removals.
            protected.append((origin, at, "capture_cleanup_start_unknown"))

    control_windows = [
        (c["press_uptime"], min(c["press_uptime"] + CLOCK_GAP, c["acceptance_uptime"]),
         "clock_binding_window", c["move"])
        for c in clocks if c["press_source"] != "acceptance"
    ]
    control_windows += [(max(start, end - 1), end, "last_second_before_capture_save", move)
                        for start, end, move, _ in capture_windows]
    controls = periodic_only_controls(direct, control_windows)
    ready = {(r["fields"].get("streamEpoch"), r["fields"].get("frameID")): r for r in rows
             if r["event"] == "camera_direct_safety_ready"}
    latest_request = latest_status = None
    phases = {}
    prior = None
    classifications = {}
    for r in rows:
        event, now, fields = r["event"], r["uptimeSeconds"], r["fields"]
        if event == "request_published":
            latest_request = fields
        if event == "driver_status_observed":
            latest_status = fields
        if event != DIRECT or "captureUptime" not in r["metrics"]:
            continue
        cap = r["metrics"]["captureUptime"]
        age = r["metrics"]["captureAgeSeconds"]
        invalid_hand = fields["handObstructed"] != "false"
        unsafe_age = not 0 <= age < AGE_LIMIT
        discontinuity = prior is not None and (
            fields.get("streamEpoch") != prior["fields"].get("streamEpoch")
            or not 0 < cap - prior["metrics"]["captureUptime"] < AGE_LIMIT)
        prior = r
        labels = [reason for start, end, reason in protected if start <= now <= end]
        action = latest_request.get("action") if latest_request else None
        state = latest_status.get("state") if latest_status else None
        illumination = latest_status.get("illuminationConfirmed") if latest_status else None
        if action == "point" or state in {"approaching", "arming", "transitioning"} or illumination == "true":
            labels.append("guidance_or_motion")
        if invalid_hand:
            labels.append("hand_" + fields["handObstructed"])
        safety_ready = ready.get((fields.get("streamEpoch"), fields.get("frameID")))
        pose_reliable = safety_ready is not None and safety_ready["fields"].get("poseReliable") == "true"
        if unsafe_age or fields["valid"] != "true" or discontinuity or not pose_reliable:
            labels.append("invalid_stale_or_gap")
        phase_window = next(((start, number, "ai_thinking") for start, end, number in ai_windows
                             if start <= now < end), None)
        if not phase_window:
            phase_window = next(((start, number, "human_thinking_outer_bound") for start, end, number in human
                                 if start <= now < end), None)
        phase = phase_window[2] if phase_window else "phase_unproven"
        if labels:
            classification = labels[0]
        elif not phase_window:
            classification = "phase_unproven"
        elif action not in ("off", "standby") or state not in ("off", "holding") or illumination != "false":
            classification = "dark_stationary_unproven"
        else:
            classification = phase
        classifications[r["eventSequence"]] = classification
        phases[r["eventSequence"]] = (phase_window, classification)

    quiet_phases = ("ai_thinking", "human_thinking_outer_bound")
    full_counts = Counter()
    join_counts = Counter()
    for _, match, method in join_full(full, direct):
        join_counts[method] += 1
        full_counts[classifications[match["eventSequence"]] if match is not None else method] += 1

    runs, run = [], []
    previous_phase = None
    for r in direct:
        phase_window, classification = phases[r["eventSequence"]]
        if classification not in quiet_phases or phase_window != previous_phase:
            if run:
                runs.append(run)
            run = []
        if classification in quiet_phases:
            run.append((r, classification))
        previous_phase = phase_window
    if run:
        runs.append(run)

    audits = defaultdict(list)
    outcomes = {}
    for latency in START_LATENCIES:
        outcomes[str(int(1000 * latency))] = Counter()
    # Compare trace-derived starts with explicit boundary tests. A disruptive event
    # during processing must prevent publication even when worker age is acceptable.
    preemption_stress = Counter()
    for run in runs:
        due = run[0][0]["uptimeSeconds"] + INTERVAL
        # Stop at last observed good sample when the actual transition is not measurable.
        end = run[-1][0]["uptimeSeconds"]
        for r, phase in run:
            now = r["uptimeSeconds"]
            if now < due:
                continue
            capture = r["metrics"]["captureUptime"]
            audits[phase].append({
                "relative_uptime_s": round(now - origin, 4),
                "age_ms": round((now - capture) * 1000, 3),
                "until_last_quiet_observation_ms": round((end - now) * 1000, 3),
            })
            for latency in START_LATENCIES:
                outcome = ("cannot_prove_pre_interrupt" if now + latency > end else
                           "stale_at_completion" if not 0 <= now + latency - capture < AGE_LIMIT else
                           "within_time_only")
                outcomes[str(int(1000 * latency))][outcome] += 1
            for key, before, expected in (
                ("event_1ms_before_completion", -.001, False),
                ("event_at_completion", 0., False),
                ("event_1ms_after_completion", .001, True),
            ):
                completion = now + .025
                event = completion + before
                accepted = completion < event and completion - capture < AGE_LIMIT
                if completion - capture < AGE_LIMIT:
                    assert accepted == expected
                    preemption_stress[key + ("_publish" if accepted else "_reject")] += 1
            due = now + INTERVAL

    safety_ages = [r["metrics"]["captureAgeSeconds"] for r in direct]
    exposure_gaps = [b["metrics"]["captureUptime"] - a["metrics"]["captureUptime"]
                     for a, b in zip(direct, direct[1:])]
    full_age = [r["metrics"]["captureAgeSeconds"] for r in full]
    latest_ages = [r["metrics"]["captureAgeSeconds"] for r in rows
                   if r["event"] == "laser_safety_live_handoff" and "captureAgeSeconds" in r["metrics"]]
    no_override = Counter(classifications.values())
    direct_ready_problems = Counter(
        r["fields"].get("heartbeatDetail", "unknown") for r in ready.values()
        if r["fields"].get("poseReliable") != "true")
    capture_delivery = [r for r in rows if r["event"] == "camera_capture_delivery"]
    recognized_busy = sum(any("busy" in value.lower() for value in r["fields"].values()
                             if isinstance(value, str)) for r in ready.values())
    assert sum(no_override.values()) == len(direct)
    assert sum(full_counts.values()) == len(full)
    capture_results = []
    for start, end, move, removed in capture_windows:
        old = [r for r in full if start <= r["uptimeSeconds"] <= end]
        safety = [r for r in direct if start <= r["uptimeSeconds"] <= end]
        capture_results.append({"move": move, "points_removed": removed,
                                "prompt_to_completed_save_s": round(end - start, 4),
                                "protected_full_callbacks": len(old), "direct_checks": len(safety),
                                "positive_hand_checks": sum(r["fields"]["handObstructed"] == "true" for r in safety)})
    return {
        "trace": str(folder / "native-play.jsonl"), "trace_sha256": hashlib.sha256(raw).hexdigest(),
        "session": label, "duration_s": round(finish - origin, 3), "direct_checks": len(direct),
        "max_cumulative_dropped_native_events": max(r["droppedEvents"] for r in rows),
        "max_cumulative_native_writer_failures": max(r["writerFailures"] for r in rows),
        "direct_age_ms": stats(safety_ages, 1000),
        "direct_age_at_least_200_ms": sum(age >= AGE_LIMIT for age in safety_ages),
        "handoff_age_ms": stats(latest_ages, 1000),
        "handoff_age_at_least_200_ms": sum(age >= AGE_LIMIT for age in latest_ages),
        "admitted_motion_or_light_from_these_ages": None,
        "direct_exposure_gap_ms": stats(exposure_gaps, 1000),
        "direct_exposure_gap_at_least_200_ms": sum(gap >= AGE_LIMIT for gap in exposure_gaps),
        "positive_hand_checks": sum(r["fields"]["handObstructed"] == "true" for r in direct),
        "unknown_hand_checks": sum(r["fields"]["handObstructed"] == "unknown" for r in direct),
        "full_callbacks": len(full), "full_age_ms": stats(full_age, 1000),
        "full_processing_ms": stats([r["metrics"]["analysisSeconds"] for r in full], 1000),
        "full_queue_ms": stats([r["metrics"]["queueSeconds"] for r in full], 1000),
        "full_age_at_least_200_ms": sum(age >= AGE_LIMIT for age in full_age),
        "direct_ready_unreliable_detail": direct_ready_problems,
        "direct_ready_busy_indicators": recognized_busy,
        "capture_delivery_trace_count_when_enabled": len(capture_delivery),
        "full_joins": join_counts, "full_exposure_classification": full_counts,
        "direct_exposure_classification": no_override,
        "ai_thinking_windows": [{"next_move": n, "seconds": round(b-a, 4)} for a, b, n in ai_windows],
        "human_thinking_outer_windows": [{"next_move": n, "seconds": round(b-a, 4)} for a, b, n in human],
        "timing_only_audits": audits, "fixed_completion_latency_ms_sensitivity": outcomes,
        "captured_moves_in_save": {str(n): m["removed"] for n, (m, _) in moves.items() if m["removed"]},
        "capture_prompt_windows": capture_results, "clock_receipts": clocks,
        "periodic_only_negative_control": controls, "simulated_preemption_at_publish": preemption_stress,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--attended", type=Path, default=ATTENDED)
    args = parser.parse_args()
    sessions = [analyze(args.attended / s, s) for s in SESSIONS]
    aggregate = Counter()
    full_classification = Counter()
    all_outcomes = {str(int(latency * 1000)): Counter() for latency in START_LATENCIES}
    starts_by_phase = Counter()
    for session in sessions:
        for key in ("direct_checks", "full_callbacks", "direct_age_at_least_200_ms",
                    "handoff_age_at_least_200_ms", "full_age_at_least_200_ms",
                    "direct_exposure_gap_at_least_200_ms", "positive_hand_checks", "unknown_hand_checks",
                    "direct_ready_busy_indicators"):
            aggregate[key] += session[key]
        full_classification.update(session["full_exposure_classification"])
        for phase, audits in session["timing_only_audits"].items():
            starts_by_phase[phase] += len(audits)
        for latency, outcomes in session["fixed_completion_latency_ms_sensitivity"].items():
            all_outcomes[latency].update(outcomes)
    print(json.dumps({
        "method": {
            "interval_s": INTERVAL, "strict_maximum_refresh_age_s": AGE_LIMIT,
            "direct_full_timestamp_join_tolerance_s": JOIN_TOLERANCE,
            "clock_evidence_gap_s": CLOCK_GAP,
            "replay": "Legacy callbacks classify by the matching direct exposure, never by arbitrary proximity to the full completion. Audit offers use direct verdict time; full callbacks never stand in for verified audit completion.",
            "limitations": [
                "Single underlying AI game across ten attended sessions on several builds.",
                "A human outer window runs between a recorded physically complete AI move and the next human save. An earlier unlabelled event or delayed receipt can change its bounds.",
                "The 650 ms guard around save receipts protects the measured timing comparison. It cannot identify reach onset, first physical placement or full application authority.",
                "Logged dark and stationary states, fresh direct hand, uninterrupted exposure order and recorded-event guards identify possible audit starts. Baseline, actual pixel changes, accurate audit publication and additional work contention are unknown.",
                "The success-timing model assumes an eligible baseline at the first qualifying sample and resets the interval at each offer. It does not model detector success or retry policy.",
                "In the periodic-only negative control, 100 timer phases are spaced at 0.1 s. A candidate exposure in the requested interval is only an opportunity. The last second before capture save is a timing probe and does not identify actual removal.",
                "Simulated preemption tests define the publication rule only. They do not execute the Swift worker or measure live contention.",
                "The capture cleanup clock suspension, early and partial removal outcomes, legal moves and actual clock acceptance require full saved-image and state replay.",
                "Direct safety checks and handoff entries are retained identically by assumption. Age and gap tails characterize the original trace, not production candidate safety or demonstrated live improvement.",
            ],
        }, "aggregate_counts": aggregate, "full_classification": full_classification,
        "audit_starts_by_phase": starts_by_phase, "fixed_completion_latency_ms_sensitivity": all_outcomes,
        "sessions": sessions,
    }, indent=2, sort_keys=True))


if __name__ == "__main__":
    main()
