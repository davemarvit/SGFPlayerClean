#!/usr/bin/env python3
"""Independent invariants over literal composed-test transport and command logs.

No production modules are imported. This does not certify simulated optics or a
real controller receipt. Missing evidence is an error, never an implicit pass.
"""
import argparse
import hashlib
import json
import math
from pathlib import Path


class InvalidCampaign(ValueError):
    pass


def require(value, message):
    if not value:
        raise InvalidCampaign(message)


def finite(value):
    return type(value) in (int, float) and math.isfinite(value)


def same_uuid(a, b):
    return isinstance(a, str) and isinstance(b, str) and a.upper() == b.upper()


def point(request, session):
    target = request.get('target') or {}
    require(target.get('source') == 'ai' and same_uuid(target.get('session'), session), 'Foreign game target')
    require((target.get('moveNumber'), target.get('size'), target.get('row'), target.get('col'), target.get('black'))
            == (14, 19, 5, 4, False), 'Target moved beyond preserved White O15')


def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(',', ':'))


def frame_key(frame):
    return str(frame.get('streamEpoch', '')).upper(), frame.get('frameID')


def check_light(command, session, producer, publications, metadata_by_frame):
    """Recompute scope and all age bounds; do not trust harness allowed=True."""
    request = command.get('acceptedRequest') or {}
    require(request.get('action') == 'point', 'Light without an accepted point request')
    point(request, session)
    require(command.get('requestSequence') == request.get('sequence'), 'Light uses obsolete revision')
    require(same_uuid(command.get('producer'), request.get('producer')), 'Light producer mismatch')
    require(same_uuid(command.get('streamEpoch'), request.get('streamEpoch')), 'Light epoch mismatch')
    now, wall = command.get('now'), command.get('wall')
    require(finite(now) and finite(wall), 'Missing command clocks')
    require(finite(request.get('sentAtUnix')) and finite(request.get('expiresAtUnix'))
            and request['sentAtUnix'] <= wall < request['expiresAtUnix'], 'Light after request expiry')
    require(same_uuid(request.get('producer'), producer)
            and canonical(request) in publications, 'Light request was not emitted by the native producer')
    metadata = command.get('cameraEvidence') or {}
    frame = metadata.get('frame') or {}
    require(metadata.get('handObstructed') is False and metadata.get('alignmentValid') is True,
            'Light borrowed unknown/hand/unaligned camera evidence')
    require(not command.get('cameraFailure'), 'Light despite latched camera failure')
    require(metadata.get('cameraContext') == request.get('cameraContext')
            and same_uuid(frame.get('streamEpoch'), request.get('streamEpoch')), 'Light borrowed another camera scope')
    for name, value, clock in (
        ('capture uptime', frame.get('capturedAtUptime'), now),
        ('arrival uptime', frame.get('arrivedAtUptime'), now),
        ('capture wall', frame.get('capturedAtUnix'), wall),
        ('publication wall', metadata.get('publishedAtUnix'), wall),
        ('camera check', command.get('cameraCheckedAt'), now),
        ('configuration check', command.get('configurationCheckedAt'), now),
    ):
        require(finite(value) and 0 <= clock-value <= .6, f'Light with invalid {name} age')
    require(canonical(metadata) in metadata_by_frame.get(frame_key(frame), set()),
            'Light camera evidence differs from native broker publication')


class PlacementOracle:
    """External evidence contract, not an inspection of native witness state."""
    def __init__(self):
        self.scope = None
        self.count = 0
        self.first = self.last = None

    def reset(self):
        self.count = 0
        self.first = self.last = None

    def observe(self, command, state, status, prior_request, prior_state, now, wall):
        scope = state.get('cameraContext'), state.get('streamEpoch')
        if scope != self.scope:
            self.reset()
            self.scope = scope
        if command.get('op') in ('pause', 'resume', 'camera_reset'):
            self.reset()
        if command.get('op') != 'observe':
            return False
        frame = state.get('frame') or {}
        stamp = command.get('captureAt', frame.get('capturedAtUptime'))
        valid = (finite(stamp) and 0 <= now-stamp < 1.5
                 and command.get('hand', False) is False and not command.get('lighting', False)
                 and (prior_state or {}).get('active') is True)
        # A physical observation after illumination requires a literal matching
        # darkness receipt and a later camera frame. Do not use the native
        # acceptsObservation return value as an independent oracle.
        status = status or {}
        request = prior_request or {}
        dark = status.get('state') in ('off', 'holding', 'cooling') and status.get('laserOn') is False
        marker = status.get('evidenceAfter') if status.get('state') == 'off' else status.get('darkEvidenceAfter')
        since = status.get('offSinceUnix') if status.get('state') == 'off' else status.get('beamOffSinceUnix')
        dark = (dark and status.get('sequence') == request.get('sequence')
                and same_uuid(status.get('producer'), request.get('producer'))
                and (status.get('schemaVersion') == 1 or same_uuid(status.get('streamEpoch'), state.get('streamEpoch')))
                and finite(status.get('updatedAtUnix')) and 0 <= wall-status['updatedAtUnix'] < .75
                and finite(since) and finite(frame.get('capturedAtUnix')) and frame['capturedAtUnix'] >= since+.3
                and isinstance(marker, dict) and same_uuid(marker.get('streamEpoch'), state.get('streamEpoch'))
                and type(frame.get('frameID')) is int and type(marker.get('frameID')) is int
                and frame['frameID'] > marker['frameID'] and frame.get('timestampSource') == marker.get('timestampSource')
                and frame.get('capturedAtUptime') == stamp)
        if not valid or not dark:
            self.reset()
            return False
        if self.last is not None and stamp <= self.last:
            return False
        if self.last is not None and stamp-self.last > .6:
            self.reset()
        confident = command.get('placed') is True and command.get('confidence', 1) >= .8
        # This campaign's placement oracle uses an otherwise exact board. More
        # complicated recognition fixtures need their own explicit contract.
        confident = (confident and not command.get('readings') and not command.get('coveredGridPoints')
                     and 'cells' not in command)
        if not confident:
            self.reset()
            return False
        self.last = stamp
        if self.first is None:
            self.first = stamp
        self.count += 1
        return self.count >= 3 and stamp-self.first >= .45


def verify(rows, *, require_complete=True):
    expected = [60, 300, 53, 288, 111, 40, 41, 59, 79, 97, 66, 98, 263, 99]
    inputs, operations = {}, set()
    producer = session = root = None
    sequence = -1
    cue_count = 0
    accepted = False
    observations = lights = completed = 0
    shutdown = None
    white_seconds = None
    black_elapsed = prior_now = None
    prior_request = prior_state = None
    publications, metadata_by_frame = set(), {}
    publication_count = 0
    prior_safety = None
    faults, recoveries, delays = set(), set(), []
    barriers = 0
    recorded_cue_events = []
    placement = PlacementOracle()
    for row in rows:
        operation = row.get('operation')
        for emitted in row.get('host', {}).get('commands', []):
            require(shutdown is None or emitted.get('command') != 'SYNTHETIC_LIGHT',
                    'Light after final shutdown receipt')
            if row.get('native') is None and emitted.get('command') == 'SYNTHETIC_LIGHT':
                check_light(emitted, session, producer, publications, metadata_by_frame)
                lights += 1
        if operation == 'native_input':
            command = row.get('nativeInput') or {}
            require(command.get('id') not in inputs, 'Duplicate native command ID')
            inputs[command['id']] = command
            continue
        operations.add(operation)
        if operation == 'final_shutdown':
            shutdown = row.get('shutdownReceipt')
            require(row.get('syntheticActuator') is True, 'Synthetic receipt mislabeled physical')
            require(isinstance(shutdown, dict), 'Missing synthetic shutdown receipt')
            final = shutdown.get('final_status') or {}
            barrier = (shutdown.get('diagnostics') or {}).get('shutdown_barrier') or {}
            controller = shutdown.get('controller_off') or {}
            started, closed, off = (shutdown.get('shutdown_started_at_unix'),
                                    shutdown.get('closed_at_unix'), controller.get('off_since_unix'))
            require(final.get('state') == 'off' and final.get('laserOn') is False
                    and final.get('motorsHeld') is False and final.get('motorBusPowered') is False
                    and final.get('illuminationConfirmed') is False and final.get('mode') == 'hardware'
                    and same_uuid(final.get('producer'), producer)
                    and final.get('sequence') == (prior_request or {}).get('sequence')
                    and barrier.get('attempted') is True and barrier.get('gate_accepted') is True
                    and not barrier.get('gate_rejection_reasons') and not barrier.get('error')
                    and barrier.get('raw_receipt') == controller
                    and controller.get('status') == 'AimControl v44 OFF'
                    and not controller.get('controller_error') and not controller.get('controller_error_code')
                    and not shutdown.get('close_error') and row.get('host', {}).get('workers') == 0,
                    'Invalid structured synthetic full-OFF receipt')
            require(all(finite(x) for x in (started, closed, off))
                    and finite(final.get('updatedAtUnix'))
                    and started <= off <= final['updatedAtUnix'] <= closed <= row['wall']
                    and final.get('offSinceUnix') == off,
                    'Synthetic full-OFF receipt lacks fresh shutdown evidence')
            continue
        bootstrap = row.get('bootstrapNative')
        if bootstrap:
            for published in bootstrap.get('requestPublications', []):
                publications.add(canonical(published)); publication_count += 1
        native = row.get('native')
        if native is None:
            continue  # Injection-only rows never substitute for native progress.
        completed += 1
        command = row.get('nativeInput') or {}
        require(command.get('op') != 'show_again' and (command.get('op') != 'resume' or operation == 'resume'),
                'Automatic recovery used manual retry/resume assistance')
        require(inputs.get(command.get('id')) == command and native.get('id') == command.get('id'),
                'Native response not paired with original input')
        require(native.get('ok') is True, 'Native peer failed')
        state = native.get('state') or {}
        current_session = state.get('gameID', state.get('session'))
        if producer is None:
            producer, session, root = state.get('producer'), current_session, native.get('root')
            require(producer and session and root, 'Missing persistent instance identity')
        require(same_uuid(producer, state.get('producer')) and same_uuid(session, current_session)
                and native.get('root') == root, 'Scenario reset native state midway')
        require(state.get('moves', state.get('movePoints')) == expected and state.get('moveCount') == 14,
                'Synthetic scenario changed preserved logical history')
        timing = state.get('timing') or {}
        require(timing.get('blackToPlay') is True, 'Placement/recovery switched clock turn')
        require(finite(timing.get('blackSeconds')) and finite(timing.get('whiteSeconds')), 'Invalid game clocks')
        if white_seconds is None:
            require(timing['blackSeconds'] == 2133.188979874132
                    and timing['whiteSeconds'] == 67.45629591704346
                    and state.get('active') is False and timing.get('anchor') is None,
                    'Initial synthetic clocks differ from the preserved O15 fixture')
            white_seconds = timing['whiteSeconds']
        require(timing['whiteSeconds'] == white_seconds, 'Inactive White clock changed')
        require(finite(state.get('blackElapsed')) and (black_elapsed is None or state['blackElapsed'] >= black_elapsed),
                'Elapsed Black clock decreased')
        black_elapsed = state['blackElapsed']
        require(state.get('engineRequests', 0) == 0, 'Scenario attempted another AI move')
        require('engineRequests' in state, 'Missing engine request instrumentation')
        if prior_state is not None:
            delta = row['now']-prior_now
            require(delta >= 0, 'Virtual monotonic clock regressed')
            expected_elapsed = prior_state['blackElapsed'] + (delta if prior_state['active'] else 0)
            require(abs(state['blackElapsed']-expected_elapsed) < 1e-6,
                    'Black clock differs from independently accumulated active intervals')
        anchor = timing.get('anchor')
        require((state.get('active') and finite(anchor)) or (not state.get('active') and anchor is None),
                'Clock anchor disagrees with active state')
        require(abs(state['blackElapsed']-(timing['blackSeconds']+(row['now']-anchor if anchor is not None else 0))) < 1e-6,
                'Elapsed clock differs from stored clock and anchor')
        require(state.get('whiteElapsed') == white_seconds, 'Inactive elapsed White clock changed')
        current_sequence = state.get('sequence')
        require(type(current_sequence) is int and current_sequence >= sequence, 'Request revision regressed')
        sequence = current_sequence
        require(isinstance(native.get('requestPublications'), list), 'Missing native request publication audit')
        for published in native['requestPublications']:
            require(same_uuid(published.get('producer'), producer), 'Published request has foreign producer')
            publications.add(canonical(published)); publication_count += 1
        require(publication_count == state.get('publishedRequests'), 'Native request publication audit is incomplete')
        request = native.get('request')
        require(isinstance(request, dict) and json.loads(native['requestJSON']) == request,
                'Native request transport was rewritten')
        require(same_uuid(request.get('producer'), producer), 'Request has foreign producer')
        require(canonical(request) in publications, 'Request file was not emitted by native publisher')
        if request.get('action') == 'point':
            point(request, session)
            require(state.get('pendingPlacement') is True, 'Native retained point authority after placement')
        raw_safety = native.get('brokerSafetyJSON')
        if raw_safety is not None:
            require(hashlib.sha256(raw_safety.encode()).hexdigest() == native.get('brokerSafetySHA256'),
                    'Native broker safety hash mismatch')
            safety = json.loads(raw_safety)
            identity = frame_key(safety.get('frame') or {})
            originals = metadata_by_frame.setdefault(identity, set())
            require(not originals or canonical(safety) in originals,
                    'Native camera frame identity was republished with altered evidence')
            originals.add(canonical(safety))
        if operation == 'late_prior_native_frame':
            require(raw_safety == prior_safety, 'Retired native frame replaced current broker evidence')
        prior_safety = raw_safety
        host = row.get('host') or {}
        host_status = host.get('status') or {}
        if host_status.get('reasonCode'):
            faults.add(host_status['reasonCode'])
        if 'recovery' in operation and host_status.get('state') == 'adequate':
            recoveries.add(operation.split('_acquire_')[0])
        for emitted in host.get('commands', []):
            if emitted.get('command') == 'SYNTHETIC_LIGHT':
                check_light(emitted, session, producer, publications, metadata_by_frame)
                lights += 1
        for adapter in native.get('publicationClockAdapters', []):
            require(adapter.get('changedFields') == ['publishedAtUnix'], 'Camera clock adapter changed evidence identity')
        injection = row.get('injection') or {}
        if injection.get('released') is True:
            require(injection.get('entered') is True and injection.get('completed') is True,
                    'Blocking read lacks actual entry/release/completion evidence')
            entered, released, done = [injection.get(k) for k in ('readEnteredAt','readReleasedAt','readCompletedAt')]
            require(all(finite(x) for x in (entered,released,done,injection.get('delaySeconds')))
                    and entered <= released <= done <= row['now']
                    and abs(released-entered-injection['delaySeconds']) < 1e-6,
                    'Blocking read duration differs from recorded clocks')
            barriers += 1
            if 'plannedDelay' in injection:
                require(abs(injection['plannedDelay']-injection['delaySeconds']) < 1e-6,
                        'Generated delay did not execute as planned')
                delays.append(injection['plannedDelay'])
            if 'oldRequestJSON' in injection:
                require(canonical(json.loads(injection['oldRequestJSON'])) in publications,
                        'Blocked request snapshot was not an emitted native request')
        if 'lateFeedback' in injection:
            late = injection['lateFeedback']
            require(late.get('accepted') is False and late.get('errorType') == 'Rejected',
                    'Retired host callback regained authority')
            require(late.get('generation') != host.get('generation'), 'Late callback never lost generation authority')
        if 'oldSnapshot' in injection:
            old = injection['oldSnapshot'] or {}
            require(injection.get('entered') is True and injection.get('released') is True,
                    'Old-read experiment did not enter and release its barrier')
            require(canonical(old) in metadata_by_frame.get(frame_key(old.get('frame') or {}), set()),
                    'Blocked read snapshot differs from original native evidence')
            if operation == 'old_read_released':
                require(not same_uuid((old.get('frame') or {}).get('streamEpoch'), state.get('streamEpoch')),
                        'Camera restart did not retire the captured read epoch')
        # The publisher lock freezes the literal host file for this native
        # event; no status identity is normalized to the current native request.
        if native.get('hostStatusFrozenForEvent'):
            raw = native.get('statusJSON')
            require(raw == native.get('statusAfterJSON'), 'Host status changed during claimed frozen event')
            digest = hashlib.sha256(raw.encode()).hexdigest() if raw is not None else None
            require(digest == native.get('frozenStatusSHA256'), 'Frozen status byte hash mismatch')
        cues = state.get('cueCount')
        require(type(cues) is int and cue_count <= cues <= 1, 'O15 indication repeated across recovery')
        events = state.get('cueEvents') or []
        require(len(events) == cues and events[:cue_count] == recorded_cue_events,
                'Cue callback history changed or is incomplete')
        if cues > cue_count:
            require(native.get('hostStatusFrozenForEvent'), 'Cue lacks exact consumed status evidence')
            events = state.get('cueEvents') or []
            require(len(events) == cues, 'Missing exact cue callback evidence')
            event = events[-1]
            point({'target':event.get('target')}, session)
            require(event.get('targetID') == 'ai/'+session+'/14'
                    and event.get('now') == row['now'] and event.get('wall') == row['wall'],
                    'Cue callback target or timing differs from the accepted event')
            require(event.get('statusJSON') == native.get('consumedStatusJSON') == native.get('statusJSON'),
                    'Cue did not consume the recorded literal host status')
            status = json.loads(event['statusJSON'])
            proof = status.get('opticalEvidence') or {}
            require(status.get('state') == 'adequate' and status.get('laserOn') is True,
                    'Cue without adequate illuminated host result')
            require(same_uuid(status.get('producer'), producer) and status.get('sequence') == request.get('sequence')
                    and same_uuid(status.get('streamEpoch'), state.get('streamEpoch')), 'Cue from retired host result')
            point({'target': proof.get('target')}, session)
            require(proof.get('requestSequence') == request.get('sequence'), 'Cue from obsolete optical evidence')
            require(finite(proof.get('expiresAtUptime')) and proof['expiresAtUptime'] > row['now']
                    and finite(proof.get('expiresAtUnix')) and proof['expiresAtUnix'] > row['wall'], 'Cue from expired optical evidence')
            require(same_uuid(proof.get('producer'), producer)
                    and same_uuid(proof.get('streamEpoch'), state.get('streamEpoch'))
                    and proof.get('cameraContext') == state.get('cameraContext'), 'Cue optical scope mismatch')
            originals = [json.loads(x) for x in metadata_by_frame.get(frame_key(proof), set())]
            require(any(all(proof.get(k) == original.get('frame', {}).get(k)
                            for k in ('capturedAtUptime','arrivedAtUptime','capturedAtUnix'))
                        and proof.get('publishedAtUnix') == original.get('publishedAtUnix')
                        and proof.get('cameraContext') == original.get('cameraContext')
                        for original in originals), 'Cue source timestamps were not preserved from native evidence')
            require(0 <= row['now']-proof['capturedAtUptime'] <= .6
                    and 0 <= row['wall']-proof['capturedAtUnix'] <= .6
                    and proof['expiresAtUptime'] <= proof['capturedAtUptime']+.600001
                    and proof['expiresAtUnix'] <= proof['capturedAtUnix']+.600001,
                    'Cue proof renewed the source freshness window')
        cue_count = cues
        recorded_cue_events = events
        raw_status = native.get('consumedStatusJSON', native.get('statusJSON'))
        status = json.loads(raw_status) if raw_status else None
        eligible_placement = placement.observe(command, state, status, prior_request, prior_state, row['now'], row['wall'])
        pending = state.get('pendingPlacement')
        require(type(pending) is bool and not (accepted and pending), 'Confirmed O15 became pending again')
        if not pending and not accepted:
            require(command.get('op') == 'observe' and command.get('placed') is True,
                    'Placement accepted outside explicit synthetic placement observation')
            require(command.get('hand', False) is False and not command.get('lighting', False)
                    and command.get('confidence', 1) >= .8, 'Placement accepted on invalid observation')
            require(eligible_placement, 'Placement accepted without three fresh scoped dark witnesses')
            accepted = True
        if command.get('op') == 'observe':
            observations += 1
        prior_request = request
        prior_state, prior_now = state, row['now']
    if require_complete:
        require(completed and lights and cue_count == 1 and accepted and observations >= 3,
                'Missing acquisition, cue or successful placement finale')
        require(shutdown is not None and shutdown.get('full_off_verified') is True,
                'Missing successful synthetic shutdown receipt')
        required = {'blocked_read_camera_restart', 'late_prior_native_frame', 'old_read_released',
                    'late_prior_host_feedback', 'hand_forces_dark', 'stone_sighting_forces_dark',
                    'fresh_placement_witness_1', 'fresh_placement_witness_2', 'fresh_placement_witness_3',
                    'final_pause', 'final_shutdown', 'request_reader_expired', 'request_reader_released'}
        require(required <= operations, 'Required combined fault/placement stages missing: '+str(sorted(required-operations)))
        require('request_lease_expired' in faults and {'restart_recovery','lease_recovery','hand_clear_recovery'} <= recoveries,
                'Missing actual lease expiry or automatic same-target recovery evidence')
        if any(str(op).startswith('generated_begin_') for op in operations):
            require(sorted(delays) == sorted([.025,.1,.37405,.545700958,.608017167])
                    and barriers == 7 and 'camera_frame_stale' in faults
                    and len([r for r in recoveries if r.startswith('generated_recovery_')]) == 5,
                    'Generated delay/fault/recovery coverage incomplete')
    return dict(completedEvents=completed,lightCommands=lights,observations=observations,
                cues=cue_count,placementAccepted=accepted,barriers=barriers,generatedReadDelays=delays,
                faultCodes=sorted(faults),automaticRecoveries=sorted(recoveries),
                operations=sorted(operations),physicalValidation=False)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('journal', type=Path)
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    result = verify([json.loads(line) for line in args.journal.read_text().splitlines() if line.strip()])
    text = json.dumps(result, indent=2)+'\n'
    if args.output:
        args.output.write_text(text)
    print(text, end='')


if __name__ == '__main__':
    main()
