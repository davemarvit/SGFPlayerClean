#!/usr/bin/env python3
"""Offline prototype: bounded FFV1 segments, auditable outcomes, indexed exact-pixel reads.

No source images are changed. This is not integrated with Physical Go. Nominal
codec timestamps transport frame indexes; the sidecar is authoritative for time.
"""
import hashlib, json, os, pathlib, queue, subprocess, threading, time
from PIL import Image

def digest(data): return hashlib.sha256(data).hexdigest()

def read_exact(pipe,n):
 result=bytearray()
 while len(result)<n:
  data=pipe.read(n-len(result))
  if not data:break
  result.extend(data)
 return bytes(result)

def durable_json(path,data):
 temporary=path.with_suffix(path.suffix+'.temporary')
 with temporary.open('w') as f:
  json.dump(data,f,separators=(',',':'));f.flush();os.fsync(f.fileno())
 temporary.replace(path)

def sync_directory(path):
 fd=os.open(path,os.O_RDONLY)
 try:os.fsync(fd)
 finally:os.close(fd)

class ArchiveReader:
 def __init__(self,manifest,decode_threads=2):
  self.decode_threads=decode_threads
  self.manifest=pathlib.Path(manifest);self.data=json.loads(self.manifest.read_text())
  self.movie=self.manifest.parent/self.data['movie']
  if digest(self.movie.read_bytes())!=self.data['movieSHA256']:raise ValueError('Container hash mismatch')

 def frames(self,index=None):
  records=self.data['frames'];cmd=['ffmpeg','-hide_banner','-v','error','-threads',str(self.decode_threads)]
  if index is not None:cmd+=['-ss',str(index/10)]
  cmd+=['-i',str(self.movie),'-threads',str(self.decode_threads),'-pix_fmt','rgba','-f','rawvideo']
  if index is not None:cmd+=['-frames:v','1']
  cmd+=['pipe:1'];expected=records if index is None else [records[index]]
  with self.movie.with_suffix('.read.log').open('wb') as log:
   process=subprocess.Popen(cmd,stdout=subprocess.PIPE,stderr=log)
   try:
    for record in expected:
     pixels=read_exact(process.stdout,record['width']*record['height']*4)
     if digest(pixels)!=record['rgbaSHA256']:raise ValueError('Decoded pixel hash mismatch')
     yield record,pixels
    if process.stdout.read(1):raise ValueError('Unexpected trailing decoded frames')
    if process.wait()!=0:raise ValueError('Decoder failed')
   finally:
    if process.poll() is None:process.kill();process.wait()

 def read(self,index):
  result=list(self.frames(index))
  if len(result)!=1:raise ValueError('Missing indexed frame')
  return result[0]

class SegmentWriter:
 def __init__(self,root,*,queue_size=4,segment_frames=10,frame_delay=0,commit_delay=0,
              callback=None,interrupt_after_inputs=None,pixel_provider=None):
  self.root=pathlib.Path(root);self.root.mkdir(parents=True,exist_ok=False)
  self.q=queue.Queue(queue_size);self.segment_frames=segment_frames
  self.frame_delay=frame_delay;self.commit_delay=commit_delay;self.callback=callback
  self.interrupt_after_inputs=interrupt_after_inputs
  self.pixel_provider=pixel_provider
  self.lock=threading.RLock();self.closed=False;self.abort=threading.Event();self.error=None
  self.outcomes={};self.records={};self.accepted=0;self.committed=0;self.omitted=0;self.uncommitted=0
  self.max_queue=0;self.max_pending=0;self.next_segment=0;self.total_inputs=0;self.commits=[]
  self.journal=(self.root/'journal.jsonl').open('w',buffering=1)
  self.worker=threading.Thread(target=self.run,name='offline-segment-writer');self.worker.start()

 def event(self,event,**fields):
  with self.lock:self.journal.write(json.dumps(dict(event=event,observedMonotonic=time.monotonic(),**fields),separators=(',',':'))+'\n')

 def terminal(self,record,status,reason=None):
  with self.lock:
   ident=record['id']
   if ident in self.outcomes:raise AssertionError('Duplicate terminal result')
   self.outcomes[ident]=status
   if status=='committed':self.committed+=1
   elif status=='omitted':self.omitted+=1
   else:self.uncommitted+=1
   self.event(status,id=ident,reason=reason,syntheticCaptureUptime=record['syntheticCaptureUptime'])

 def submit(self,record):
  with self.lock:
   ident=record['id']
   if ident in self.records:raise ValueError('Duplicate frame identifier')
   self.records[ident]=record
   if self.closed or self.abort.is_set():self.terminal(record,'omitted','writer_closed');return False
   try:self.q.put_nowait(record)
   except queue.Full:self.terminal(record,'omitted','bounded_queue_full');return False
   self.accepted+=1;self.max_queue=max(self.max_queue,self.q.qsize())
   self.max_pending=max(self.max_pending,self.accepted-self.committed-self.uncommitted)
   self.event('accepted',id=ident,syntheticCaptureUptime=record['syntheticCaptureUptime'])
   return True

 def begin(self,record):
  number=self.next_segment;self.next_segment+=1
  partial=self.root/f'segment-{number:05d}.partial.mkv'
  sidecar=self.root/f'segment-{number:05d}.partial.frames.jsonl'
  log=partial.with_suffix('.encoder.log').open('wb')
  cmd=['ffmpeg','-hide_banner','-v','error','-f','rawvideo','-pixel_format','rgba',
       '-video_size',f'{record["width"]}x{record["height"]}','-framerate','10',
       '-thread_queue_size','2','-i','pipe:0','-an','-c:v','ffv1','-level','3',
       '-coder','1','-context','1','-g','10','-slicecrc','1','-slices','4','-threads','2',
       '-pix_fmt','bgra','-cluster_time_limit','100','-flush_packets','1','-y',str(partial)]
  p=subprocess.Popen(cmd,stdin=subprocess.PIPE,stdout=subprocess.DEVNULL,stderr=log)
  return dict(number=number,path=partial,sidecar=sidecar,journal=sidecar.open('w'),process=p,log=log,frames=[],command=cmd)

 def write(self,segment,record):
  if self.frame_delay:time.sleep(self.frame_delay)
  if self.pixel_provider is None:
   with Image.open(record['source']) as image:
    if image.mode!='RGBA' or image.size!=(record['width'],record['height']):raise ValueError('Source layout changed')
    pixels=image.tobytes()
  else:pixels=self.pixel_provider(record)
  if digest(pixels)!=record['rgbaSHA256']:raise ValueError('Source pixels changed')
  segment['journal'].write(json.dumps(record,separators=(',',':'))+'\n')
  segment['journal'].flush();os.fsync(segment['journal'].fileno())
  segment['frames'].append(record)
  start=time.monotonic();segment['process'].stdin.write(pixels);segment['process'].stdin.flush()
  self.total_inputs+=1;self.event('encoder_input_written',id=record['id'],seconds=time.monotonic()-start,durable=False)
  if self.interrupt_after_inputs==self.total_inputs:self.abort.set()

 def finish(self,segment):
  p=segment['process'];p.stdin.close();code=p.wait();segment['log'].close();segment['journal'].close()
  if code:raise ValueError(f'Encoder failed: {code}')
  if self.commit_delay:time.sleep(self.commit_delay)
  with segment['path'].open('rb') as f:os.fsync(f.fileno())
  movie=segment['path'].with_name(f'segment-{segment["number"]:05d}.mkv');segment['path'].replace(movie)
  manifest=movie.with_suffix('.json')
  data=dict(schemaVersion=1,prototype=True,sourceFramesRepeatedWithSyntheticTimes=True,
            codecTimeMeaning='frame index / 10; never actual capture time',movie=movie.name,
            movieSHA256=digest(movie.read_bytes()),frames=segment['frames'],encoderCommand=segment['command'])
  durable_json(manifest,data);sync_directory(self.root);segment['sidecar'].unlink()
  with self.lock:
   for record in segment['frames']:self.terminal(record,'committed')
  self.commits.append(manifest)
  segment['committed']=True
  self.event('segment_committed',segment=segment['number'],frames=len(segment['frames']),bytes=movie.stat().st_size)
  if self.callback:self.callback(manifest)

 def abandon(self,segment,reason):
  p=segment['process']
  if p.poll() is None:p.kill()
  p.wait();p.stdin.close();segment['log'].close();segment['journal'].close()
  for record in segment['frames']:self.terminal(record,'partial_uncommitted',reason)
  self.event('partial_segment_retained',path=str(segment['path']),frames=len(segment['frames']),reason=reason)

 def run(self):
  segment=None;in_hand=None
  try:
   while True:
    if self.abort.is_set():break
    try:record=self.q.get(timeout=.02)
    except queue.Empty:
     if self.closed:break
     continue
    in_hand=record
    if segment and (record['width'],record['height'],record['context']) != (segment['frames'][0]['width'],segment['frames'][0]['height'],segment['frames'][0]['context']):
     self.finish(segment);segment=None
    if segment is None:segment=self.begin(record)
    self.write(segment,record);in_hand=None
    if self.abort.is_set():break
    if len(segment['frames'])>=self.segment_frames:self.finish(segment);segment=None
   if segment:
    if self.abort.is_set():self.abandon(segment,'interrupted_before_commit')
    else:self.finish(segment)
    segment=None
  except Exception as error:
   self.error=repr(error);self.abort.set();self.event('writer_error',error=self.error)
   if segment and not segment.get('committed'):self.abandon(segment,'writer_error')
   segment=None
  finally:
   if in_hand is not None and in_hand['id'] not in self.outcomes:self.terminal(in_hand,'omitted','writer_error_before_input')
   while True:
    try:record=self.q.get_nowait()
    except queue.Empty:break
    self.terminal(record,'omitted','cancelled_pending_input')

 def close(self,*,drain=True):
  with self.lock:
   self.closed=True
   if not drain:self.abort.set()
  self.worker.join()
  assert set(self.outcomes)==set(self.records), 'An input has no auditable terminal outcome'
  assert self.max_queue<=self.q.maxsize
  self.event('closed',drained=drain,accepted=self.accepted,committed=self.committed,
             omitted=self.omitted,partialUncommitted=self.uncommitted,maxQueue=self.max_queue,maxPending=self.max_pending,error=self.error)
  self.journal.flush();os.fsync(self.journal.fileno());self.journal.close()
  return dict(inputs=len(self.records),accepted=self.accepted,committed=self.committed,omitted=self.omitted,
              partialUncommitted=self.uncommitted,maxQueue=self.max_queue,maxPending=self.max_pending,error=self.error)

def recover_partial(path):
 path=pathlib.Path(path)
 # segment-N.partial.mkv -> segment-N.partial.frames.jsonl
 journal=path.parent/(path.name.replace('.partial.mkv','.partial.frames.jsonl'))
 expected=[json.loads(line) for line in journal.read_text().splitlines()]
 if not expected:return dict(verifiedPrefix=[],discarded=[])
 log=path.with_suffix('.recovery.log').open('wb')
 cmd=['ffmpeg','-hide_banner','-v','error','-threads','1','-i',str(path),'-threads','1','-pix_fmt','rgba','-f','rawvideo','pipe:1']
 p=subprocess.Popen(cmd,stdout=subprocess.PIPE,stderr=log);valid=[];mismatch=False
 for record in expected:
  raw=read_exact(p.stdout,record['width']*record['height']*4)
  if not raw:break
  if digest(raw)!=record['rgbaSHA256']:mismatch=True;break
  valid.append(record['id'])
 if mismatch:p.kill()
 else:p.stdout.read()
 code=p.wait();log.close()
 return dict(verifiedPrefix=valid,uncommittedIDs=[r['id'] for r in expected],
             discarded=[r['id'] for r in expected if r['id'] not in valid],decoderExitCode=code,hashMismatch=mismatch,
             note='Recovery receipt only; does not retroactively claim these frames were committed before interruption')
