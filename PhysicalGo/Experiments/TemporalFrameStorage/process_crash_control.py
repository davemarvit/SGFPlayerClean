#!/usr/bin/env python3
"""Kill only an isolated prototype process group; verify committed and partial artifacts."""
import copy,json,os,pathlib,signal,subprocess,sys,time
from benchmark import ROOT
from segment_archive import SegmentWriter,ArchiveReader,recover_partial,durable_json
from sustained_archive_benchmark import tiny_source

def child(folder,source_path):
 source=json.loads(source_path.read_text());writer=SegmentWriter(folder,queue_size=4,segment_frames=10,frame_delay=.04)
 for ident in range(50):
  record=copy.deepcopy(source);record.update(id=ident,syntheticCaptureUptime=1000+ident*.07)
  writer.submit(record);time.sleep(.07)
 writer.close(drain=True)

def main():
 if len(sys.argv)>1 and sys.argv[1]=='child':child(pathlib.Path(sys.argv[2]),pathlib.Path(sys.argv[3]));return
 root=ROOT/'process-crash';root.mkdir(exist_ok=False)
 source=tiny_source(root/'fixtures');source_path=root/'source.json';durable_json(source_path,source)
 archive=root/'archive'
 with (root/'child.log').open('wb') as log:
  p=subprocess.Popen([sys.executable,__file__,'child',str(archive),str(source_path)],stdout=log,stderr=log,start_new_session=True)
  try:
   deadline=time.monotonic()+10;inputs=0
   while time.monotonic()<deadline:
    journal=archive/'journal.jsonl'
    if journal.exists():
     rows=[]
     for line in journal.read_text().splitlines():
      try:rows.append(json.loads(line))
      except ValueError:pass
     inputs=sum(r['event']=='encoder_input_written' for r in rows)
     if inputs>=15:break
    if p.poll() is not None:raise AssertionError('Child exited before planned crash')
    time.sleep(.005)
   assert inputs>=15,'Timed out before planned crash'
   # start_new_session gives this disposable experiment its own process group;
   # no application, camera, driver, or unrelated process is in this group.
   os.killpg(p.pid,signal.SIGKILL);code=p.wait()
  finally:
   if p.poll() is None:os.killpg(p.pid,signal.SIGKILL);p.wait()
 committed=[]
 for manifest in sorted(archive.glob('segment-*.json')):
  reader=ArchiveReader(manifest);committed.extend(record['id'] for record,_ in reader.frames())
  reader.read(0);reader.read(len(reader.data['frames'])-1)
  reader.movie.unlink();manifest.unlink()
 partial=[]
 for path in archive.glob('*.partial.mkv'):
  partial.append(recover_partial(path));path.unlink()
 assert committed==list(range(10)),committed
 assert len(partial)==1 and not partial[0]['hashMismatch']
 assert partial[0]['verifiedPrefix'] and all(i>=10 for i in partial[0]['verifiedPrefix'])
 result=dict(killedOnlyIsolatedPrototypeProcessGroup=True,childExitCode=code,encoderInputEventsBeforeKill=inputs,
             committedIDsVerifiedExact=committed,partialRecovery=partial,
             limitation='Process crash test, not a power-loss/fsync-failure guarantee. Partial recoverable frames were not previously committed.',
             originalRecordingFilesChanged=False)
 durable_json(root/'receipt.json',result);print(json.dumps(result))

if __name__=='__main__':main()
