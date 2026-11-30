#!/usr/bin/env python3
"""Bounded offline, exact-RGBA camera storage experiment. Never edits sources."""
import argparse, base64, hashlib, json, os, pathlib, resource, statistics
import struct, subprocess, time, zlib
import numpy as np
from PIL import Image

from experiment_paths import ROOT, PLAY, PAUSED
SAMPLES = [('paused', PAUSED, 500), ('hand_entry', PLAY, 1045),
           ('weak_spot', PLAY, 1365), ('settled_dot', PLAY, 2420)]
CODECS = {
 'ffv1': ['-c:v','ffv1','-level','3','-coder','1','-context','1','-g','10','-slicecrc','1','-pix_fmt','bgra'],
 'x264rgb_veryfast': ['-c:v','libx264rgb','-qp','0','-preset','veryfast','-tune','zerolatency','-g','10','-keyint_min','10','-sc_threshold','0','-bf','0','-pix_fmt','rgb24'],
 'x264rgb_fast': ['-c:v','libx264rgb','-qp','0','-preset','fast','-tune','zerolatency','-g','10','-keyint_min','10','-sc_threshold','0','-bf','0','-pix_fmt','rgb24'],
}

def sha(data): return hashlib.sha256(data).hexdigest()

def rgba(path):
 with Image.open(path) as im:
  if im.mode != 'RGBA' or im.size != (1920,1080): raise ValueError('Unexpected pixel layout')
  return im.tobytes()

def png_ancillary(path):
 data=path.read_bytes(); result=[]; pos=8
 while pos+12<=len(data):
  size=struct.unpack('>I',data[pos:pos+4])[0]; kind=data[pos+4:pos+8]
  if kind not in (b'IDAT', b'IEND'): result.append(base64.b64encode(data[pos:pos+12+size]).decode())
  pos+=12+size
 return result

def read_exact(pipe, count):
 b=bytearray()
 while len(b)<count:
  part=pipe.read(count-len(b))
  if not part: break
  b.extend(part)
 return bytes(b)

def decode_verify(path, expected, selected=None):
 cmd=['ffmpeg','-hide_banner','-v','error','-threads','1']
 if selected is not None: cmd+=['-ss',str(selected/10)]
 cmd+=['-i',str(path),'-threads','1','-pix_fmt','rgba','-f','rawvideo']
 if selected is not None: cmd+=['-frames:v','1']
 cmd+=['pipe:1']
 err=path.with_suffix('.decode.log')
 with err.open('wb') as log:
  p=subprocess.Popen(cmd,stdout=subprocess.PIPE,stderr=log)
  got=[]; start=time.perf_counter()
  while True:
   b=read_exact(p.stdout,1920*1080*4)
   if not b: break
   if len(b)!=1920*1080*4: raise AssertionError('Partial decoded frame')
   got.append(sha(b))
  code=p.wait()
 elapsed=time.perf_counter()-start
 wanted=expected if selected is None else [expected[selected]]
 assert got==wanted[:len(got)], (path.name, 'pixel mismatch',len(got))
 return dict(decodedFrames=len(got),expectedFrames=len(wanted),exitCode=code,seconds=elapsed,prefixExact=True)

def codec_bench(name, records, folder, keep):
 pattern=str(pathlib.Path(records[0]['source']).parent/'%06d.png')
 output=folder/(name+'.mkv'); log=folder/(name+'.encode.log')
 cmd=['ffmpeg','-hide_banner','-v','error','-threads','1','-framerate','10','-start_number',str(records[0]['frameID']),'-i',pattern,
      '-frames:v',str(len(records)),'-an']+CODECS[name]+['-threads','1','-cluster_time_limit','1000','-flush_packets','1','-y',str(output)]
 before=resource.getrusage(resource.RUSAGE_CHILDREN); start=time.perf_counter()
 with log.open('wb') as f: subprocess.run(cmd,stdout=subprocess.DEVNULL,stderr=f,check=True)
 wall=time.perf_counter()-start; after=resource.getrusage(resource.RUSAGE_CHILDREN)
 hashes=[r['rgbaSHA256'] for r in records]
 verification=decode_verify(output,hashes)
 assert verification['decodedFrames']==len(records) and verification['exitCode']==0
 seeks={str(n):decode_verify(output,hashes,n) for n in [0,9,10,17,len(records)-1] if n<len(records)}
 assert all(v['decodedFrames']==1 and v['exitCode']==0 for v in seeks.values())
 # Simulate a process dying mid-container: only complete exact prefix frames are recoverable.
 truncated=folder/(name+'.partial.mkv')
 with output.open('rb') as src,truncated.open('wb') as dst: dst.write(src.read(output.stat().st_size//2))
 crash=decode_verify(truncated,hashes)
 assert 0<crash['decodedFrames']<len(records)
 truncated.unlink()
 result=dict(codec=name,command=cmd,bytes=output.stat().st_size,encodeWallSeconds=wall,
             encodeCPUSeconds=(after.ru_utime+after.ru_stime)-(before.ru_utime+before.ru_stime),
             processMaxRSSBytes=after.ru_maxrss,processMaxRSSCumulative=True,
             verification=verification,randomSeeks=seeks,truncatedHalf=crash)
 if not keep: output.unlink()
 return result

def delta_bench(records, folder, xor=False):
 output=folder/('xor_zlib1.delta' if xor else 'moddiff_zlib1.delta')
 prior=None; times=[]; indices=[]; start=time.perf_counter(); cpu=time.process_time()
 with output.open('wb') as f:
  f.write(b'PGDELTA1\n')
  for index,record in enumerate(records):
   current=np.frombuffer(rgba(pathlib.Path(record['source'])),dtype=np.uint8).reshape(-1,4)
   assert np.all(current[:,3]==255), 'RGB-only prototype must reject non-opaque input'
   rgb=current[:,:3].copy(); tick=time.perf_counter(); key=index%10==0
   raw=rgb if key else np.bitwise_xor(rgb,prior) if xor else np.subtract(rgb,prior,dtype=np.uint8)
   data=zlib.compress(raw.tobytes(),1)
   header=json.dumps(dict(frame=index,keyframe=key,bytes=len(data),rgbaSHA256=record['rgbaSHA256'],metadata=record['event']),separators=(',',':')).encode()
   indices.append(f.tell()); f.write(struct.pack('>I',len(header)));f.write(header);f.write(data)
   times.append(time.perf_counter()-tick);prior=rgb
 encode=time.perf_counter()-start; encode_cpu=time.process_time()-cpu
 def decode(index=None, limit=None):
  got=[]; prev=None
  with output.open('rb') as f:
   assert f.read(9)==b'PGDELTA1\n'
   if index is not None: f.seek(indices[index//10*10])
   while True:
    if limit is not None and f.tell()+4>limit: break
    length=f.read(4)
    if not length: break
    size=struct.unpack('>I',length)[0]
    if limit is not None and f.tell()+size>limit: break
    h=json.loads(f.read(size))
    if limit is not None and f.tell()+h['bytes']>limit: break
    raw=np.frombuffer(zlib.decompress(f.read(h['bytes'])),dtype=np.uint8).reshape(-1,3)
    rgb=raw if h['keyframe'] else np.bitwise_xor(raw,prev) if xor else np.add(raw,prev,dtype=np.uint8)
    image=np.empty((len(rgb),4),dtype=np.uint8);image[:,:3]=rgb;image[:,3]=255
    assert sha(image.tobytes())==h['rgbaSHA256'];prev=rgb
    if index is None or h['frame']==index:got.append(h['frame'])
    if index is not None and h['frame']==index:break
  return got
 start=time.perf_counter(); assert decode()==list(range(len(records))); decode_time=time.perf_counter()-start
 for n in [0,9,10,17,len(records)-1]:assert decode(n)==[n]
 crash=decode(limit=output.stat().st_size//2);assert 0<len(crash)<len(records)
 result=dict(codec='xor_zlib1' if xor else 'moddiff_zlib1',bytes=output.stat().st_size,encodeWallSeconds=encode,encodeCPUSeconds=encode_cpu,
             compressionFrameSeconds=dict(median=statistics.median(times),p95=sorted(times)[int(.95*(len(times)-1))],maximum=max(times)),
             decodeSeconds=decode_time,exactRoundTripFrames=len(records),randomSeeksPassed=5,truncatedHalfExactPrefixFrames=len(crash))
 output.unlink();return result

def main():
 ap=argparse.ArgumentParser();ap.add_argument('--count',type=int,default=40);ap.add_argument('--keep',action='store_true');args=ap.parse_args()
 out=ROOT/'results';out.mkdir(exist_ok=True)
 assert os.statvfs(ROOT).f_bavail*os.statvfs(ROOT).f_frsize>1_000_000_000
 report=dict(startedAt=time.time(),ffmpeg=subprocess.check_output(['ffmpeg','-version'],text=True).splitlines()[0],samples=[])
 for name,source,first in SAMPLES:
  folder=out/name;folder.mkdir(exist_ok=True)
  events={}
  for line in (source/'events.jsonl').open():
   if '"event":"frame"' not in line:continue
   d=json.loads(line)
   if first<=d['frameID']<first+args.count:events[d['frameID']]=d
  records=[]
  for n in range(first,first+args.count):
   e=events[n];p=source/e['image'];raw=rgba(p)
   assert all(np.frombuffer(raw,dtype=np.uint8)[3::4]==255), 'x264RGB alpha policy violation'
   records.append(dict(frameID=n,source=str(p),sourcePNGBytes=p.stat().st_size,sourcePNGSHA256=sha(p.read_bytes()),rgbaSHA256=sha(raw),pngNonIDATChunksBase64=png_ancillary(p),event=e))
  (folder/'frames.json').write_text(json.dumps(records,indent=2))
  sample=dict(name=name,source=str(source),frames=len(records),pngBytes=sum(r['sourcePNGBytes'] for r in records),captureSpanSeconds=records[-1]['event']['captureUptime']-records[0]['event']['captureUptime'],results=[])
  for codec in CODECS:
   r=codec_bench(codec,records,folder,args.keep);r['ratioToPNG']=r['bytes']/sample['pngBytes'];sample['results'].append(r)
   print(json.dumps(dict(sample=name,codec=codec,ratio=r['ratioToPNG'],seconds=r['encodeWallSeconds'],crashFrames=r['truncatedHalf']['decodedFrames'])),flush=True)
  for xor in [False,True]:
   r=delta_bench(records,folder,xor);r['ratioToPNG']=r['bytes']/sample['pngBytes'];sample['results'].append(r)
   print(json.dumps(dict(sample=name,codec=r['codec'],ratio=r['ratioToPNG'],seconds=r['encodeWallSeconds'])),flush=True)
  report['samples'].append(sample);(out/'report.json').write_text(json.dumps(report,indent=2))
 report['finishedAt']=time.time();(out/'report.json').write_text(json.dumps(report,indent=2))

if __name__=='__main__':main()
