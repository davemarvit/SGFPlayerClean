"""Evaluate the frozen spread experiment on reviewed pairs from other games."""
import csv,hashlib,io,json,sys
from pathlib import Path
from collections import defaultdict
from PIL import Image
import numpy as np
from spatial import samples,probe

folder=Path(sys.argv[1])/'Tests/Fixtures/ShadowRegression/v1'
sums=json.loads((folder/'checksums.json').read_text())
def load(key):
    data=(folder/key).read_bytes()
    assert hashlib.sha256(data).hexdigest()==sums[key]
    return data

labels=defaultdict(dict)
for row in csv.DictReader((folder/'labels.csv').open()):
    labels[row['session'],int(row['frame'])][int(row['point'])]=row['truth']
cases=sorted(json.loads((folder/'manifest.json').read_text())['cases'],key=lambda c:(c['session'],c['capture_time']))
prev=None
results=[]
for c in cases:
    key=c['session'],c['frame']
    with Image.open(io.BytesIO(load(c['image']))) as im:
        assert im.size==(1920,1080)
        img=np.asarray(im.convert('L'),dtype=np.int16)
    if prev and prev[0]==key[0]:
        changes=sorted(i for i,t in labels[key].items() if t!='occluded' and labels[prev].get(i) not in (None,t,'occluded'))
        if changes:
            for name,comp in [('raw',img),('plus24',np.clip(img+24,0,255))]:
                r=probe(base,comp,grid,changes)
                r.update(session=key[0],start=prev[1],end=key[1],trial=name,reviewed_changes=changes)
                results.append(r)
                print(name,key,len(changes),r['changed'],r['same_direction'],r['votes'],r['peak'],r['peak_point'] in changes)
    prev,base,grid=key,img,samples(c['calibration']['h'])
assert len(results)==20
Path(__file__).with_name('transfer.json').write_text(json.dumps(results,indent=2)+'\n')

for name in ('raw','plus24'):
    cases=[r for r in results if r['trial']==name]
    values=[v for r in cases for v in r['reviewed_residuals'].values()]
    assert len(values)==22 and min(values)>16
    print(name,'pairs',len(cases),'minimum',min(values),'over 16',sum(v>16 for v in values),'lighting-like',sum(r['widespread_same_direction'] for r in cases))
