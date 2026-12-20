"""Pair actual BoardDetector readings and reference comparisons. No camera inputs are written."""
import json,csv,statistics,sys,hashlib,collections
from pathlib import Path
root=Path(sys.argv[1])/'Tests/Fixtures/ShadowRegression/v1'
sums=json.loads((root/'checksums.json').read_text())
for key in ['labels.csv','manifest.json']:
 if key in sums: assert hashlib.sha256((root/key).read_bytes()).hexdigest()==sums[key]
labels=collections.defaultdict(dict)
split={}
for row in csv.DictReader(open(root/'labels.csv')):
 key=(row['session'],int(row['frame']))
 split[key]=row['split']
 labels[key][int(row['point'])]=dict(black="B",white="W",empty=".",occluded="X")[row['truth']]
def rows(name):
 for line in open(name+'.txt'):
  v=line.split()
  if len(v)<8:continue
  if v[0]=='board':
   _,s,f,prior,p,ms,cells,h=v
   yield (s,int(f)),int(prior),float(p),float(ms),cells,h
base=list(rows('base')); trial=list(rows('candidate'))
assert len(trial)==len(base)==34
for x,y in zip(base,trial):
 assert x[:3]==y[:3] and x[4:]==y[4:] and len(x[4])==361
c=collections.Counter()
d=collections.defaultdict(list)
for key,prior,peak,ms,cells,h in trial:
 kind=split[key]
 c['paired_positions']+=len(cells)
 c['frames']+=1
 c['unknown_any']+=int('?' in cells)
 for i,label in labels[key].items():
  c['reviewed']+=1
  if label=='X':c['occluded']+=1
  elif label==cells[i]:c['match']+=1
  elif cells[i]=='?':c['uncertain']+=1
  else:c['conflict']+=1
 if prior!=-1:
  old=labels[(key[0],prior)]
  common=set(old)&set(labels[key])
  changed=[i for i in common if old[i]!=labels[key][i] and 'X' not in [old[i],labels[key][i]]]
  if changed:
   d[kind].append({'session':key[0],'id':key[1],'prior':prior,'peak':peak,'changes':len(changed)})
  c['pairs']+=1
  c['reviewed_changes']+=len(changed)
  c['pairs_with_reviewed_change']+=int(bool(changed))
assert c['paired_positions']==12274 and c['reviewed']==455 and c['conflict']==0
assert c['reviewed_changes']==22 and c['pairs_with_reviewed_change']==10
print(c)
print({k:(len(v),min(x['peak']for x in v))for k,v in d.items()})
print('median ms',statistics.median(x[3]for x in trial))
rim=collections.defaultdict(list)
for line in open('candidate.txt'):
 vals=line.split()
 if len(vals)==9 and vals[0]=='rim':
  _,s,f,t,b,p,h,a,sha=vals
  rim[s].append((int(f),float(t),int(b),float(p),int(h),int(a)))
r={}
for s,seq in rim.items():
 good=[x for x in seq if x[2]>=0]; hands=[x[3]for x in good if x[4]==1];clear=[x[3]for x in good if x[4]==0 and x[5]]
 r[s]=dict(frames=len(seq),hand=sum(x[4]==1 for x in seq),comparable=len(good),handCompared=len(hands),minHand=min(hands,default=None),clearCompared=len(clear),medianClear=statistics.median(clear) if clear else None,under12=sum(x<12 for x in hands),under12clear=sum(x<12 for x in clear))
 print(s,r[s])
if len(sys.argv)>2:
 assert len(r)==6 and sum(x['frames']for x in r.values())==1849
 Path(sys.argv[2]).write_text(json.dumps(dict(counts=c,pairs=d,streams=r,ms=[x[3]for x in trial]),indent=2)+'\n')
