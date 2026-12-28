"""Validate the frozen-reference replay at all original frame times."""
from collections import Counter
from pathlib import Path
import json
import sys
import score

def parse(text):
    return set(map(int, text.split(','))) if text else set()

def check(groups, log):
    records = {}
    for line in log.splitlines():
        if line.startswith('window\t'):
            _, name, i, attempted, remaining = line.split('\t')
            assert (name, int(i)) not in records
            records[name, int(i)] = parse(attempted), parse(remaining)
    assert len(records) == 2140
    for gap in (.115, .300, .840):
        counts = Counter()
        disagreements = set()
        for name, stream in groups.items():
            if not name.startswith('fulllab'):
                continue
            end = stream[max(stream)]['t']
            prior = None
            last = set()
            for i, frame in stream.items():
                attempted, remaining = records[name, i]
                expected = {a for a in last if frame['t'] - stream[a]['t'] < .840}
                if (prior and prior['pose']=='clear' and prior['regular']=='clear'
                        and score.consistent(prior)):
                    expected.add(i)
                assert expected == attempted and remaining <= expected, (name, i, expected, attempted)
                prior, last = frame, remaining
                if not score.consistent(frame) or frame['label']=='lastHand':
                    assert not remaining
                for a in attempted:
                    if stream[a]['t']+gap > end or frame['t']-stream[a]['t']>=gap:
                        continue
                    if a == i:
                        counts['eligible starts'] += 1
                    if a not in remaining:
                        counts['interrupted'] += 1
                        continue
                    counts['consistent comparisons'] += 1
                    if frame['regular']!='clear' or frame['pose']!='clear':
                        counts['disagreements'] += 1
                        disagreements.add((name, i))
        print('delay ms', round(gap*1000), dict(counts),'distinct disagreement frames',sorted(disagreements))
    print('PASS frozen history, prior eligibility, expiry of simulated intervals, no restart after change')

if __name__=='__main__':
    assert __debug__
    data=Path(sys.argv[1]).read_text()
    check(score.read(data,json.loads(Path(sys.argv[2]).read_bytes())),data)
