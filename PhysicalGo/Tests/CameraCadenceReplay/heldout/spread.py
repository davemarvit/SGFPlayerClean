"""Offline attribution probe. Read only the already identified evidence. Emit measurements only."""
import base64, hashlib, io, json, plistlib
from pathlib import Path
import numpy as np
from PIL import Image

here = Path(__file__).resolve().parent
index = json.loads((here/'results.json').read_text())
views = index['frames']
def read(key):
    item = views[key]
    path = Path(item['path'])
    data = path.read_bytes()
    if path.suffix == '.plist':
        data = plistlib.loads(data)['png']
    assert hashlib.sha256(data).hexdigest() == item['png_sha256']
    with Image.open(io.BytesIO(data)) as im:
        return np.asarray(im.convert('L'), dtype=np.int16)
images = {k: read(k) for k in views}
def transform(ctx):
    return json.loads(base64.b64decode(ctx.split('/')[1].split('.')[0]))['h']
root = Path(views[index['comparisons'][0]['baseline']]['evidence']).parents[2]
h = transform(json.loads((root/'screen352-352-1/session/move-119-screen-capture-prompt.json').read_text())['request']['cameraContext'])
ph = Path(views['PH02/26']['path']).parents[1]/'events.jsonl'
ph_h = next(transform(x['cameraContext']) for x in map(json.loads, ph.open()) if x['event']=='frame' and x['frameID']==26)
nov_h = plistlib.loads(Path(views['nov25-empty-before']['path']).read_bytes())['referenceCalibration']['h']

from spatial import samples, probe
points = {k:samples(t) for k,t in [('old',nov_h),('ph',ph_h),('play',h)]}

out = {}
events = ('placement','removal','edge-placement')
for case in index['comparisons']:
    if not case['current']: continue
    k=case['baseline']
    a,b = images[k],images[case['current']]
    group = 'ph' if k.startswith('PH02') else 'old' if k.startswith('nov25') else 'play'
    variants = {'':b}
    if case['category'] in events or case['id']=='before-quiet-1':
        variants.update(brighter=np.clip(b+24,0,255), darker=np.clip(b-24,0,255),
                        shifted=np.roll(b,(1,-2),axis=(0,1)))
    for suffix,current in variants.items():
        name = case['id'] + ('-'+suffix if suffix else '')
        r=probe(a,current,points[group])
        out[name]=r
        if case['category'] in events:
            r['target']=int(next(iter(case['local'])))
        print(name,*r.values(),flush=True)
print(json.dumps(dict(count=len(out),matched=sum(r.get('target')==r['peak_point'] for r in out.values()))))
(here/'spread.json').write_text(json.dumps(out,indent=2)+'\n')

# Descriptive controls only. Scores never grant authority or mutate the grid.
assert len(out)==56
moves=[r for r in out.values() if 'target' in r]
assert len(moves)==36 and all(r['target']==r['peak_point'] and r['peak']>16 for r in moves)
for suffix in ('brighter','darker'):
    light=out['before-quiet-1-'+suffix]
    assert light['widespread_same_direction'] and light['residual_over16']==0 and not light['geometry_review']
shifted=out['before-quiet-1-shifted']
assert shifted['translation']==[-2,1] and shifted['geometry_review'] and shifted['residual_over16']==0
mixed=out['Nov25-empty-light-and-alignment']
assert mixed['widespread_same_direction'] and mixed['geometry_review']
assert all(r['widespread_same_direction'] for k,r in out.items() if 'target' in r and k.endswith(('-brighter','-darker')))
assert all(r['geometry_review'] for k,r in out.items() if k.endswith('-shifted'))
