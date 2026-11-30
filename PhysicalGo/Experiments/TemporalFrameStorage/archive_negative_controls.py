#!/usr/bin/env python3
"""Context-boundary and corruption guards for the offline archive prototype."""
import copy,json,pathlib,time
from benchmark import ROOT
from segment_archive import SegmentWriter,ArchiveReader,durable_json
from sustained_archive_benchmark import tiny_source

root=ROOT/'archive-negative-controls';root.mkdir(exist_ok=False)
source=tiny_source(root/'fixtures');writer=SegmentWriter(root/'archive',queue_size=4,segment_frames=10)
for i in range(14):
 record=copy.deepcopy(source);record.update(id=i,context='before' if i<4 else 'after',syntheticCaptureUptime=1000+i*.07)
 writer.submit(record);time.sleep(.07)
receipt=writer.close(drain=True);assert receipt['committed']==14 and receipt['omitted']==0
readers=[ArchiveReader(p) for p in writer.commits]
assert [len(r.data['frames']) for r in readers]==[4,10]
assert [[f['context'] for f in r.data['frames']] for r in readers]==[['before']*4,['after']*10]
for r in readers:
 list(r.frames());r.read(0);r.read(len(r.data['frames'])-1)
first=writer.commits[0];original=first.read_bytes();bad=json.loads(original)
bad['frames'][0]['rgbaSHA256']='0'*64;durable_json(first,bad)
pixel_rejected=False
try:ArchiveReader(first).read(0)
except ValueError as e:pixel_rejected='pixel hash' in str(e)
assert pixel_rejected;first.write_bytes(original)
movie=readers[0].movie;raw=movie.read_bytes();badbytes=bytearray(raw);badbytes[len(badbytes)//2]^=0x80;movie.write_bytes(badbytes)
container_rejected=False
try:ArchiveReader(first)
except ValueError as e:container_rejected='Container hash' in str(e)
assert container_rejected;movie.write_bytes(raw)
duplicate_rejected=False
w=SegmentWriter(root/'duplicate-id',queue_size=4)
w.submit(copy.deepcopy(source))
try:w.submit(copy.deepcopy(source))
except ValueError:duplicate_rejected=True
assert duplicate_rejected;second=w.close(drain=True);assert second['committed']==1
for manifest in writer.commits+w.commits:
 r=ArchiveReader(manifest);list(r.frames());r.movie.unlink();manifest.unlink()
result=dict(contextChangeCutsSegment=True,contextSegmentLengths=[4,10],pixelHashTamperRejected=pixel_rejected,
            containerTamperRejected=container_rejected,duplicateFrameIDRejected=duplicate_rejected,
            exactFramesVerified=15,sourceRecordingFilesChanged=False)
durable_json(root/'receipt.json',result);print(json.dumps(result))
