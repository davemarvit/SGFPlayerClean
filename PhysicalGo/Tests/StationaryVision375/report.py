from pathlib import Path
import json,statistics as s,collections as c,sys
base=Path(__file__).resolve().parents[4]
def load(name):return [json.loads(v) for v in (base/name/'data.jsonl').read_bytes().splitlines()]
def stats(rows,k):
 a=sorted(r[k] for r in rows)
 return [round(v,3) for v in [s.median(a),a[int(.95*len(a))],a[-1]]]
def summarize(rr):
 z=dict(n=len(rr),passed=sum(v['pass'] for v in rr),elapsed=stats(rr,'elapsed'),local=stats(rr,'local'))
 z['veto']={k:sum(not v[k] for v in rr) for k in ('visible','dot','fit','poseClear','outline')}
 z['veto']['drift']=sum(not 0<=v['move']<=1.5 for v in rr)
 z['veto']['timeout']=sum(v['timeout'] for v in rr)
 if 'index' in rr[0]:
  z.update(service=stats(rr,'service'),age=stats(rr,'receiptAge'),prior=stats(rr,'prior'),lost=sum(r['skipped'] for r in rr),eligible=sum(r['eligible'] for r in rr),miss240=sum(r['prior']>=240 for r in rr),miss250=sum(r['prior']>=250 for r in rr),hand=stats(rr,'handMS'),warp=stats(rr,'registrationMS'))
 return z
def result(n):
 rows=load(n)
 return {mode+'/'+kind:summarize([v for v in rows if v['route']==mode and v['kind']==kind]) for mode,kind in dict.fromkeys((r['route'],r['kind']) for r in rows)}
if __name__=='__main__':
 for n in sys.argv[1:]:
  for k,r in result(n).items():
   if not k.endswith('paced'):print(k,r['passed'],'/',r['n'],r['elapsed'],{s:v for s,v in r['veto'].items() if v})
   else:print(k,r)
