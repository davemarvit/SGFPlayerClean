#!/usr/bin/env python3
"""Sustained synthetic-time replay plus queue/failure controls; originals are read-only."""
import argparse, copy, json, os, pathlib, queue, re, shutil, statistics, threading, time
import numpy as np
from PIL import Image
from benchmark import ROOT,sha
from segment_archive import SegmentWriter,ArchiveReader,recover_partial,durable_json
OUT=ROOT/'sustained-v2'

def record_from_source(source,ident,when):
 return dict(id=ident,source=source['source'],sourcePNGSHA256=source['sourcePNGSHA256'],rgbaSHA256=source['rgbaSHA256'],
             width=1920,height=1080,context=source['event']['cameraID']+'/'+source['event']['referenceImage'],
             syntheticCaptureUptime=when,syntheticCapturedAtUnix=1800000000+when,
             syntheticTimeNotice='Saved source repeated; these are NOT fresh physical observations',
             originalFrameEvent=source['event'],pngNonIDATChunksBase64=source['pngNonIDATChunksBase64'])

class Verifier:
 def __init__(self,root):
  self.root=root;self.q=queue.Queue(2);self.receipts=[];self.errors=[];self.maximum_disk=0;self.maximum_completed_queue=0
  self.worker=threading.Thread(target=self.run,name='offline-segment-verifier');self.worker.start()
 def put(self,manifest):
  size=0
  for path in self.root.rglob('*'):
   try:
    if path.is_file():size+=path.stat().st_size
   except FileNotFoundError:pass # The verifier may just have retired its own generated segment.
  self.maximum_disk=max(self.maximum_disk,size)
  if size>=300_000_000:raise AssertionError('Prototype disk cap exceeded')
  self.q.put(manifest);self.maximum_completed_queue=max(self.maximum_completed_queue,self.q.qsize())
 def run(self):
  while True:
   manifest=self.q.get()
   if manifest is None:break
   try:
    reader=ArchiveReader(manifest);expected=reader.data['frames'];count=0
    for record,pixels in reader.frames():
     assert record==expected[count];count+=1
    assert count==len(expected)
    # Seek independently across both ends of every segment, including partial final segments.
    seeks=0
    # Full pixel verification always runs. Repeated seek stress is sampled so it
    # does not intentionally make the verification consumer the capture bottleneck.
    if int(manifest.stem.split('-')[-1])%5==0 or count<10:
     first,_=reader.read(0);last,_=reader.read(count-1)
     assert first==expected[0] and last==expected[-1];seeks=2
    receipt=dict(segment=manifest.name,frames=count,firstID=expected[0]['id'],lastID=expected[-1]['id'],bytes=reader.movie.stat().st_size,
                 pixelHashesExact=True,metadataExact=True,boundarySeeks=seeks,movieSHA256=reader.data['movieSHA256'])
    self.receipts.append(receipt)
    # Only newly generated prototype artifacts are removed after successful verification.
    reader.movie.unlink();manifest.unlink()
   except Exception as error:self.errors.append(repr(error))
 def close(self):self.q.put(None);self.worker.join();assert not self.errors,self.errors

def sustained(fps,seconds=30,defer_verification=False):
 sources=[]
 for name in ['paused','hand_entry','weak_spot','settled_dot']:
  records=json.loads((ROOT/'results'/name/'frames.json').read_text())
  sources.extend(records[10:20])
 folder=OUT/(f'{fps}fps-deferred' if defer_verification else f'{fps}fps');verifier=Verifier(folder)
 raw_cache={}
 for record in sources:
  with Image.open(record['source']) as image:raw_cache[record['source']]=image.tobytes()
 pending=[];peak_deferred=0
 def after_commit(manifest):
  nonlocal peak_deferred
  if defer_verification:
   pending.append(manifest)
   size=sum(p.stat().st_size for p in folder.rglob('*') if p.is_file())
   peak_deferred=max(peak_deferred,size)
   if size>=300_000_000:raise AssertionError('Deferred verification disk cap exceeded')
  else:verifier.put(manifest)
 writer=SegmentWriter(folder,queue_size=4,segment_frames=10,callback=after_commit,pixel_provider=lambda r:raw_cache[r['source']])
 start=time.monotonic();attempts=int(fps*seconds);submit_times=[]
 for ident in range(attempts):
  delay=start+ident/fps-time.monotonic()
  if delay>0:time.sleep(delay)
  record=record_from_source(sources[ident%len(sources)],ident,1000+ident/fps)
  tick=time.monotonic();writer.submit(record);submit_times.append(time.monotonic()-tick)
 result=writer.close(drain=True);capture_wall=time.monotonic()-start
 for manifest in pending:verifier.put(manifest)
 verifier.close();wall=time.monotonic()-start
 assert result['partialUncommitted']==0 and result['error'] is None
 assert sum(r['frames'] for r in verifier.receipts)==result['committed']
 assert result['committed']+result['omitted']==attempts
 assert result['maxPending']<=14
 events=[json.loads(x) for x in (folder/'journal.jsonl').read_text().splitlines()]
 accepted={x['id']:x['observedMonotonic'] for x in events if x['event']=='accepted'}
 latency=[x['observedMonotonic']-accepted[x['id']] for x in events if x['event']=='committed']
 result.update(fps=fps,syntheticDurationSeconds=seconds,wallSeconds=wall,sourceSequence='40 saved frames across4 real scenes repeated, with newly synthetic times',
               benchmarkPredecodedSourceBytes=sum(map(len,raw_cache.values())),verificationDecoderThreads=2,
               pixelVerificationDeferredUntilCaptureClosed=defer_verification,captureCloseWallSeconds=capture_wall,
               maxSubmitSeconds=max(submit_times),medianSubmitSeconds=statistics.median(submit_times),
               commitLatencySeconds=dict(median=statistics.median(latency),maximum=max(latency)),
               segmentReceipts=verifier.receipts,maximumPrototypeDiskBytes=max(verifier.maximum_disk,peak_deferred),
               maximumVerifierQueue=verifier.maximum_completed_queue,originalsChanged=False)
 durable_json(folder/'receipt.json',result);print(json.dumps({k:v for k,v in result.items() if k!='segmentReceipts'}),flush=True)
 return result

def tiny_source(folder):
 folder.mkdir(parents=True,exist_ok=True);path=folder/'synthetic-rgba.png'
 a=np.arange(64*64*4,dtype=np.uint8).reshape(64,64,4);a[:,:,3]=255;Image.fromarray(a).save(path)
 return dict(id=0,source=str(path),sourcePNGSHA256=sha(path.read_bytes()),rgbaSHA256=sha(a.tobytes()),width=64,height=64,
             context='synthetic-control',syntheticCaptureUptime=1000,syntheticCapturedAtUnix=1800001000,
             syntheticTimeNotice='Fully synthetic tiny control; not board evidence',originalFrameEvent={},pngNonIDATChunksBase64=[])

def control(name,source,*,count=50,pace=.01,frame_delay=0,commit_delay=0,interrupt=None,cancel=False):
 folder=OUT/name
 writer=SegmentWriter(folder,queue_size=4,segment_frames=10,frame_delay=frame_delay,commit_delay=commit_delay,interrupt_after_inputs=interrupt)
 for ident in range(count):
  record=copy.deepcopy(source);record.update(id=ident,syntheticCaptureUptime=1000+ident*pace)
  writer.submit(record)
  if pace:time.sleep(pace)
 result=writer.close(drain=not cancel);assert result['maxQueue']<=4 and result['maxPending']<=14
 exact=0;seeks=0
 for manifest in writer.commits:
  reader=ArchiveReader(manifest)
  exact+=sum(1 for _ in reader.frames());reader.read(0);reader.read(len(reader.data['frames'])-1);seeks+=2
  reader.movie.unlink();manifest.unlink()
 recovery=[]
 for partial in folder.glob('*.partial.mkv'):
  recovery.append(recover_partial(partial));partial.unlink()
 result.update(name=name,exactCommittedFrames=exact,boundarySeeks=seeks,recovery=recovery,allInputsAccounted=True)
 assert exact==result['committed']
 durable_json(folder/'receipt.json',result);print(json.dumps(result),flush=True);return result

def main():
 global OUT
 parser=argparse.ArgumentParser()
 parser.add_argument('--run-name',default='sustained-v2')
 parser.add_argument('--seconds',type=int,default=30)
 parser.add_argument('--deferred-only',action='store_true')
 args=parser.parse_args()
 if not re.fullmatch(r'[A-Za-z0-9_-]+',args.run_name):parser.error('Use a simple directory name for --run-name')
 if not 1<=args.seconds<=30:parser.error('--seconds must be in1...30 for this bounded experiment')
 if args.deferred_only and args.seconds>15:parser.error('Deferred verification is capped at15seconds to stay below300MB')
 OUT=ROOT/args.run_name
 root=OUT;root.mkdir(exist_ok=True)
 if args.deferred_only:
  result=sustained(10,seconds=args.seconds,defer_verification=True)
  durable_json(root/'report.json',dict(sustained=[result],controls=[],noOriginalChanges=True,productionIntegrated=False))
  return
 results=[sustained(5,seconds=args.seconds),sustained(10,seconds=args.seconds)]
 source=tiny_source(root/'fixtures')
 controls=[]
 controls.append(control('normal-final-drain',source,count=37,pace=.05))
 assert controls[-1]['omitted']==0 and controls[-1]['committed']==37
 controls.append(control('slow-encoder',source,count=80,pace=.005,frame_delay=.04))
 assert controls[-1]['omitted']>0 and controls[-1]['committed']>0
 controls.append(control('slow-disk',source,count=80,pace=.005,commit_delay=.25))
 assert controls[-1]['omitted']>0 and controls[-1]['committed']>0
 controls.append(control('cancel-and-pending-queue',source,count=15,pace=.005,frame_delay=.04,cancel=True))
 assert controls[-1]['partialUncommitted']>0 and controls[-1]['omitted']>0
 controls.append(control('kill-active-encoder',source,count=12,pace=.07,frame_delay=.04,interrupt=5))
 assert controls[-1]['partialUncommitted']==5 and len(controls[-1]['recovery'])==1
 assert controls[-1]['recovery'][0]['verifiedPrefix'] and not controls[-1]['recovery'][0]['hashMismatch']
 controls.append(control('zero-input-close',source,count=0))
 assert controls[-1]['inputs']==0 and controls[-1]['committed']==0
 report=dict(sustained=results,controls=controls,noOriginalChanges=True,productionIntegrated=False)
 durable_json(root/'report.json',report)

if __name__=='__main__':main()
