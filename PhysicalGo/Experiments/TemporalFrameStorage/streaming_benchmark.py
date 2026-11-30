#!/usr/bin/env python3
"""Measure paced, already-decoded input; every generated file is verified then removed."""
import json, os, pathlib, statistics, subprocess, threading, time
from benchmark import ROOT, rgba, decode_verify

CONFIGS={
 'ffv1_range_1thread': ['-c:v','ffv1','-level','3','-coder','1','-context','1','-g','10','-slicecrc','1','-pix_fmt','bgra','-threads','1'],
 'ffv1_range_2threads': ['-c:v','ffv1','-level','3','-coder','1','-context','1','-g','10','-slicecrc','1','-pix_fmt','bgra','-slices','4','-threads','2'],
 'ffv1_rice_1thread': ['-c:v','ffv1','-level','3','-coder','0','-context','0','-g','10','-slicecrc','1','-pix_fmt','bgra','-threads','1'],
}

def percentiles(values):
 values=sorted(values)
 return dict(median=statistics.median(values),p95=values[int(.95*(len(values)-1))],maximum=max(values))

def main():
 records=json.loads((ROOT/'results/hand_entry/frames.json').read_text())
 # At most40RGBAframes (~332MB); this removes PNG-decoding time from encoding measurements.
 frames=[rgba(pathlib.Path(r['source'])) for r in records]
 hashes=[r['rgbaSHA256'] for r in records]
 output=ROOT/'streaming';output.mkdir(exist_ok=True);report=[]
 for name,options in CONFIGS.items():
  for fps in [5,10]:
   movie=output/f'{name}-{fps}fps.mkv';log=movie.with_suffix('.log')
   cmd=['ffmpeg','-hide_banner','-v','error','-stats_period','0.01','-progress','pipe:1',
        '-f','rawvideo','-pixel_format','rgba','-video_size','1920x1080','-framerate',str(fps),'-i','pipe:0','-an']+options+['-cluster_time_limit','1000','-flush_packets','1','-y',str(movie)]
   observed={};submitted=[];writes=[];file_progress=[]
   with log.open('wb') as err:
    p=subprocess.Popen(cmd,stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=err)
    def read_progress():
     for line in p.stdout:
      if line.startswith(b'frame='):
       n=int(line.split(b'=')[1]);observed.setdefault(n,time.perf_counter())
    reader=threading.Thread(target=read_progress);reader.start();start=time.perf_counter()
    for i,raw in enumerate(frames):
     delay=start+i/fps-time.perf_counter()
     if delay>0:time.sleep(delay)
     t=time.perf_counter();submitted.append(t);p.stdin.write(raw);p.stdin.flush();writes.append(time.perf_counter()-t)
     file_progress.append(movie.stat().st_size if movie.exists() else 0)
    p.stdin.close();_,status,usage=os.wait4(p.pid,0);code=os.waitstatus_to_exitcode(status);p.returncode=code
    reader.join();wall=time.perf_counter()-start
   assert code==0
   # Progress timestamps are observation upper bounds, not encoder-internal timings.
   latencies=[t-submitted[n-1] for n,t in observed.items() if 1<=n<=len(frames)]
   verify=decode_verify(movie,hashes);assert verify['decodedFrames']==len(frames) and verify['exitCode']==0
   item=dict(codec=name,inputFPS=fps,frames=len(frames),wallSeconds=wall,
             bytes=movie.stat().st_size,ratioToPNG=movie.stat().st_size/sum(r['sourcePNGBytes'] for r in records),
             encoderCPUSeconds=usage.ru_utime+usage.ru_stime,encoderPeakRSSBytes=usage.ru_maxrss,
             retainedInputRGBABytes=sum(map(len,frames)),
             inputPipeWriteSeconds=percentiles(writes),outputProgressLatencyUpperBoundSeconds=percentiles(latencies),
             outputProgressSamples=len(latencies),lastInputScheduleLagSeconds=submitted[-1]-(start+(len(frames)-1)/fps),
             bytesOnDiskAfterInputs=file_progress,verification=verify,command=cmd)
   report.append(item);(output/'report.json').write_text(json.dumps(report,indent=2));movie.unlink()
   print(json.dumps({k:v for k,v in item.items() if k not in ['command','bytesOnDiskAfterInputs','verification']}),flush=True)

if __name__=='__main__':main()
