"""Compare placement rules offline from a native latency trace. No device or app I/O.

Replay ends at the first observed interruption of each point. Once light goes
out there is no counterfactual footage of an illuminated approach. Never
interpret absence of a changed event as evidence of an unchanged dot.
"""
import argparse
import json
from pathlib import Path


def indication(*, valid, changed, hand, local):
    if not valid or changed is None:
        return 'unavailable'
    if changed:
        return 'dark for local change'
    if not local and hand is not False:
        return 'dark for hand'
    return 'continue observation'


def after_dark(*, clear, confirmed_off, verdict):
    # The caller supplies the result of independent board recognition, not a
    # raw vote. This is a proposal for evaluating play, never a clock command.
    if not confirmed_off or not clear:
        return 'wait'
    return {'matching placement': 'complete placement',
            'confirmed vacancy': 'recheck same target'}.get(verdict, 'wait')


def compare(path):
    comparisons = {}
    flags = {}
    for row in map(json.loads, path.open()):
        if row['event'] not in ('camera_safety_applied', 'verified_dot_comparison'):
            continue
        f = row['fields']
        scope = (row['runID'], f['streamEpoch'], int(f['sequence']))
        key = (*scope, int(f['frameID']))
        if row['event'] == 'verified_dot_comparison':
            assert key not in comparisons and f['changed'] in ('true', 'false')
            comparisons[key] = row
        elif f.get('handObstructed') == 'true':
            flags.setdefault(scope, (key, row))
    print(path.parent.name, len(comparisons), 'comparisons,',
          sum(r['fields']['changed']=='true' for r in comparisons.values()), 'local stops')
    for key, flag in flags.values():
        match = comparisons.get(key)
        if match is None:
            continue
        # No verdict from a previous frame, another request or a late crop.
        delay = match['uptimeSeconds'] - match['metrics']['captureUptime']
        current = (0 <= delay < .2 and match['uptimeSeconds'] <= flag['uptimeSeconds']
                   and abs(match['metrics']['captureUptime']-flag['metrics']['captureUptime']) < .000001)
        kwargs = dict(valid=flag['fields']['valid']=='true', hand=True,
                      changed=match['fields']['changed']=='true' if current else None)
        print('request', key[-2], 'frame', key[-1], 'comparison ms', round(1000*delay,1),
              indication(local=False, **kwargs), '->', indication(local=True, **kwargs))


def controls():
    for hand in (True, False, None):
        assert indication(valid=True, changed=True, hand=hand, local=True)=='dark for local change'
        assert indication(valid=True, changed=False, hand=hand, local=True)=='continue observation'
        assert indication(valid=True, changed=None, hand=hand, local=True)=='unavailable'
        assert indication(valid=False, changed=False, hand=hand, local=True)=='unavailable'
    for clear in (False, True):
        for off in (False, True):
            for verdict, result in [('matching placement','complete placement'),
                                    ('confirmed vacancy','recheck same target'), ('ambiguous','wait')]:
                assert after_dark(clear=clear, confirmed_off=off, verdict=verdict)==(
                    result if off and clear else 'wait')
    print('24 simulated decisions passed')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('trace', type=Path, nargs='*')
    controls()
    for path in parser.parse_args().trace:
        compare(path)
