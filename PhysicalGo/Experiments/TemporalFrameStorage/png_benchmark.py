#!/usr/bin/env python3
"""Standalone lossless PNG alternatives; bytes stay in memory, originals are read-only."""
import collections, io, json, pathlib, statistics, struct, time, zlib
import cv2
import numpy as np
from PIL import Image
from benchmark import ROOT,sha

def chunks(data):
 pos=8;out=[]
 while pos+12<=len(data):
  n=struct.unpack('>I',data[pos:pos+4])[0];out.append((data[pos+4:pos+8],data[pos+8:pos+8+n]));pos+=n+12
 return out

def chunk(kind,data):return struct.pack('>I',len(data))+kind+data+struct.pack('>I',zlib.crc32(kind+data))

def recompress(original,level):
 parts=chunks(original);packed=zlib.compress(zlib.decompress(b''.join(d for k,d in parts if k==b'IDAT')),level)
 emitted=False;out=bytearray(original[:8])
 for k,d in parts:
  if k==b'IDAT':
   if not emitted:out.extend(chunk(k,packed));emitted=True
  else:out.extend(chunk(k,d))
 return bytes(out)

def main():
 report=[];variants=['idat_zlib1','idat_zlib6','idat_zlib9','pillow_level1','pillow_level6','pillow_level9','opencv_all_level1','opencv_paeth_level1']
 for manifest in sorted((ROOT/'results').glob('*/frames.json')):
  records=json.loads(manifest.read_text());records=[records[n] for n in [0,10,20,30]]
  rows={name:[] for name in variants}
  for r in records:
   original=pathlib.Path(r['source']).read_bytes();im=Image.open(io.BytesIO(original));im.load();raw=im.tobytes();array=cv2.cvtColor(np.array(im),cv2.COLOR_RGBA2BGRA)
   for name in variants:
    start=time.perf_counter();cpu=time.process_time()
    if name.startswith('idat_'):out=recompress(original,int(name[-1]))
    elif name.startswith('pillow_'):
     f=io.BytesIO();im.save(f,format='PNG',compress_level=int(name[-1]),optimize=False);out=f.getvalue()
    else:
     flags=cv2.IMWRITE_PNG_ALL_FILTERS if 'all' in name else cv2.IMWRITE_PNG_FILTER_PAETH
     ok,b=cv2.imencode('.png',array,[cv2.IMWRITE_PNG_COMPRESSION,1,cv2.IMWRITE_PNG_FILTER,flags]);assert ok;out=b.tobytes()
    duration=time.perf_counter()-start;cpu=time.process_time()-cpu
    decoded=Image.open(io.BytesIO(out));decoded.load();assert decoded.mode=='RGBA' and sha(decoded.tobytes())==r['rgbaSHA256']
    same_metadata=[x for x in chunks(original) if x[0]!=b'IDAT']==[x for x in chunks(out) if x[0]!=b'IDAT']
    if name.startswith('idat_'):assert same_metadata
    rows[name].append(dict(frameID=r['frameID'],bytes=len(out),sourceBytes=len(original),seconds=duration,cpuSeconds=cpu,allNonIDATChunksPreserved=same_metadata,pixelSHA256Exact=True))
  for name,items in rows.items():
   times=sorted(x['seconds'] for x in items)
   item=dict(sample=manifest.parent.name,codec=name,frames=len(items),ratioToPNG=sum(x['bytes'] for x in items)/sum(x['sourceBytes'] for x in items),encodeSecondsMedian=statistics.median(times),encodeSecondsMaximum=max(times),records=items)
   report.append(item);print(json.dumps({k:v for k,v in item.items() if k!='records'}),flush=True)
  (ROOT/'png-report.json').write_text(json.dumps(report,indent=2))

if __name__=='__main__':main()
