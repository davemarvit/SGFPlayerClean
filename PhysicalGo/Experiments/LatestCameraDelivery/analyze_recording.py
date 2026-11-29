#!/usr/bin/env python3
"""Read-only reduction of retained second-fault evidence; no images are decoded."""
import argparse,json,statistics
from pathlib import Path
p=argparse.ArgumentParser()
p.add_argument('recording',type=Path)
p.add_argument('recognition_trace',type=Path)
a=p.parse_args()
frames={};operations={};offsets=[]
for line in (a.recording/'events.jsonl').open():
    x=json.loads(line)
    if 1795941525<x.get('time',0)<1795941530 and 'uptime' in x:
        offsets.append(x['time']-x['uptime'])
    frame=x.get('frameID')
    if frame is None or not 621<=frame<=644:continue
    if x['event']=='frame':frames[frame]=x
    elif x['event'].startswith('operation '):operations.setdefault(frame,{})[x['event']]=x
clock_offset=statistics.median(offsets)
rows=[]
for number,x in sorted(frames.items()):
    capture=x['captureUptime']+clock_offset
    op=operations.get(number,{})
    start=op.get('operation started',{});end=op.get('operation finished',{})
    rows.append(dict(frameID=number,cameraFrameNumber=x['cameraFrameNumber'],captureUptime=x['captureUptime'],
        inferredCaptureUnix=capture,mainDeliveryUnix=x['time'],sourceToMainSeconds=x['time']-capture,
        operationStartUnix=start.get('time'),operationFinishUnix=end.get('time'),
        operationElapsedSeconds=end['time']-start['time'] if start and end else None,
        imageWriteSeconds=x.get('imageWriteSeconds'),writerQueueSeconds=x.get('writerQueueSeconds'),
        occupiedReference=end.get('occupiedReference'),stoneTracking=end.get('stoneTracking')))
trace=json.loads(a.recognition_trace.read_text())
interesting=[{k:r.get(k) for k in ['atUnix','phase','moveNumber','reason','ageSeconds','capturedAtUptime','witnesses']} for r in trace if 1795941527.8<r.get('atUnix',0)<1795941528.6]
first=next((r for r in trace if r.get('phase')=='thinking' and r.get('moveNumber')==13),{})
print(json.dumps(dict(recording=str(a.recording),recognitionTrace=str(a.recognition_trace),
    wallMinusUptime=clock_offset,clockOffsetSpreadSeconds=max(offsets)-min(offsets),
    firstThinkingMove13Unix=first.get('atUnix'),frames=rows,recognition=interesting,
    limits=['Wall conversion inferred from nearby paired recorder clocks.','Operation interval includes worker, queue wait, main application and diagnostics; not CPU time.','Second-fault stage trace was overwritten; publication mapping and missing input arrivals cannot be independently reconstructed.']),indent=2))
