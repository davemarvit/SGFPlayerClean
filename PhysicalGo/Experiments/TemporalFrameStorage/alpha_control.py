#!/usr/bin/env python3
"""FFV1 preserves nonopaque RGBA; RGB-only alternatives must reject it."""
import hashlib, json, subprocess
import numpy as np
from benchmark import ROOT

out=ROOT/'alpha-control.mkv'
a=np.arange(64*64*4,dtype=np.uint8).reshape(64,64,4)
a[:,:,3]=np.arange(64,dtype=np.uint8)[None,:]*4
subprocess.run(['ffmpeg','-hide_banner','-v','error','-f','rawvideo',
                '-pixel_format','rgba','-video_size','64x64','-i','pipe:0',
                '-frames:v','1','-c:v','ffv1','-level','3','-pix_fmt','bgra',
                '-threads','1','-y',str(out)],input=a.tobytes(),check=True)
b=subprocess.check_output(['ffmpeg','-hide_banner','-v','error','-threads','1',
                           '-i',str(out),'-pix_fmt','rgba','-f','rawvideo','pipe:1'])
assert b==a.tobytes()
result=dict(transparentRGBAFFV1Exact=True,
            x264RGBWouldBeRejectedByOpaqueInputGuard=not bool(np.all(a[:,:,3]==255)),
            sourceSHA256=hashlib.sha256(a.tobytes()).hexdigest())
(ROOT/'alpha-control.json').write_text(json.dumps(result,indent=2))
out.unlink()
print(json.dumps(result))
