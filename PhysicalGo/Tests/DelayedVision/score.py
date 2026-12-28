"""Score a completed offline replay. No app imports or control actions."""
from collections import Counter, defaultdict
import json
from pathlib import Path
import statistics
import sys

def read(log, inputs):
    groups = defaultdict(dict)
    lookup = {s['name']: {v['row']['frameID']:v for v in s['images']} for s in inputs}
    for line in log.splitlines():
        if not line.startswith('photo\t'):
            continue
        _, name, i, label, scene, quiet, missing, core, outside, change, both, micros, pose, rim, regular, stalled, scene_us, *extra = line.split('\t')
        i = int(i)
        assert i not in groups[name] and len(extra) in (0, 2)
        v = lookup[name][i]
        assert v['label']==label
        groups[name][i] = dict(i=i, label=label, t=v['row'].get('captureUptime'), scene=scene,
                               quiet=quiet=='1', missing=int(missing), core=int(core),
                               changed=int(change), total=int(both), latency=int(micros), pose=pose,
                               rim=rim=='1', regular=regular, stalled=stalled,
                               fixed=extra[0]=='1' if extra else None, prior=extra[1]=='1' if extra else None)
    assert set(lookup)==set(groups)
    assert all(rows.keys()==lookup[name].keys() for name,rows in groups.items())
    return groups

def consistent(r):
    return r['scene']=='stationary_scene' and r['rim']

def checked(r):
    return consistent(r) and r['fixed'] is True

def summarize(groups):
    rows = [r for stream in groups.values() for r in stream.values()]
    assert len(rows)==2168
    print('label / count / quiet / scene stable / scene missing / rim intact / both / eventual Vision negative')
    for label in sorted({r['label'] for r in rows}):
        s = [v for v in rows if v['label']==label]
        print(label,len(s),sum(v['quiet'] for v in s),sum(v['scene']=='stationary_scene' for v in s),
              sum(v['scene']=='unavailable' for v in s),sum(v['rim'] for v in s),
              sum(map(consistent,s)),sum(v['pose']=='clear' for v in s))
    for label in ('hold','overlap','lastHand','firstClear'):
        s=[r for r in rows if r['label']==label]
        print(label,'ranges',[(key,min(v[key] for v in s),max(v[key] for v in s))
                              for key in ('missing','core','changed','latency')])
    assert not any(consistent(v) for v in rows if v['label'] in ('overlap','lastHand'))
    assert all(consistent(v) for v in rows if v['label']=='hold')
    print('median C18 post-decode comparison us',statistics.median(v['latency'] for v in rows if v['label']=='hold'))
    if rows[0]['fixed'] is not None:
        for label in ('hold','lastHand','overlap','firstClear','clear','context'):
            s=[v for v in rows if v['label']==label]
            print('with unmasked crossing',label,sum(map(checked,s)),len(s))
        def conflicts(f):
            return [(name,v['i']) for name,t in groups.items() for v in t.values()
                    if f(v) and (v['pose']=='hand' or v['regular']=='hand')]
        print('scene/rim conflicts',conflicts(consistent))
        print('fixed reference conflicts',conflicts(checked))
        print('prior tracker conflicts (single-frame delay only)',conflicts(lambda v:consistent(v) and v['prior']))
        assert all(not checked(v) for v in rows if v['label'] in ('overlap','lastHand'))
    print('Vision present at scene stable' ,[(n,v['i']) for n,t in groups.items() for v in t.values()
                                              if v['scene']=='stationary_scene' and v['pose']=='hand'][:15])
    for name,stream in groups.items():
        if not name.startswith('fulllab'):continue
        ids=list(stream)
        assert ids==list(range(ids[0],ids[-1]+1))
        assert all(0<stream[i]['t']-stream[i-1]['t']<.05 for i in ids[1:])
        for last in [i for i in ids if stream[i]['label']=='lastHand']:
            clear=next(i for i in ids if i>last and stream[i]['label']=='firstClear')
            def after(k):
                i=next((j for j in range(clear,min(clear+31,ids[-1]+1)) if stream[j][k]=='clear'),None)
                return (i,round((stream[i]['t']-stream[clear]['t'])*1000)) if i else (None,None)
            early=[j for j in range(last-5,clear) if stream[j]['stalled']=='clear']
            print('exit',name,last,clear,'ordinary',after('regular'),'delayed',after('stalled'),'early',early)
            assert not early and after('stalled')[0] is not None
            assert stream[last]['stalled']=='waiting' and stream[clear]['stalled']=='waiting'

def gaps(groups,test):
    # Delay the pose channel for a sliding interval at each possible exposure.
    # Compare image-only observations with a separate, timely replay. Do not
    # accept new background, infer withdrawal, or use future pose to vote.
    for gap in (.115,.300,.840):
        counts=Counter()
        for name,stream in groups.items():
            if not name.startswith('fulllab'): continue
            frames=list(stream.values())
            for start in range(1,len(frames)):
                stop=frames[start]['t']+gap
                if stop>frames[-1]['t']:continue
                counts['windows']+=1
                prior=frames[start-1]
                watch=prior['regular']=='clear' and prior['pose']=='clear' and test(prior)
                for row in frames[start:]:
                    if row['t']>=stop:break
                    counts['masked']+=1
                    if not watch:continue
                    if not test(row):
                        watch=False
                        counts['change']+=1
                        continue
                    counts['quiet observations']+=1
                    if row['pose']=='hand':counts['pose conflict']+=1
                    if row['regular']=='hand':counts['tracker conflict']+=1
                    if row['label']=='lastHand':counts['labeled overlap']+=1
        print(test.__name__,'sliding gap ms',round(gap*1000),dict(counts))
        assert not counts['labeled overlap']

if __name__=='__main__':
    assert __debug__
    data=read(Path(sys.argv[1]).read_text(),json.loads(Path(sys.argv[2]).read_bytes()))
    summarize(data)
    gaps(data,consistent)
    if next(iter(next(iter(data.values())).values()))['fixed'] is not None:
        gaps(data,checked)
    print('PASS replay invariants')
