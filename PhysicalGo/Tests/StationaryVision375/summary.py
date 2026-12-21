from pathlib import Path
import json,statistics as s,collections as c,sys
for name in sys.argv[1:]:
 rows=[json.loads(v) for v in (Path(__file__).resolve().parents[4]/name/'data.jsonl').read_bytes().splitlines()]
 for kind in dict.fromkeys(v['kind'] for v in rows):
  rr=[v for v in rows if v['kind']==kind]
  def stats(k):
   a=[r[k] for r in rr]
   return [round(f(a),3) for f in (min,s.median,max)]
  print(kind,len(rr),*(str(k)+str(stats(k)) for k in ('shift','warp','rim','priorMS','shiftMS','warpMS') if k in rr[0]),{k:sum(0<=r[k]<=1.5 for r in rr) for k in ('shift','warp','rim') if k in rr[0]},c.Counter(r.get('prior') for r in rr))
