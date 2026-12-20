"""Make the seamless fibre relief used by the field sheet and wax strokes.

RGB stores two slopes and the paper tooth. One repeat covers 79 mm.
"""
import argparse
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import printshop


def make(folder):
    n=512
    rng=np.random.default_rng(64219)
    def bumps(scale):
        k=n//scale
        raw=rng.normal(size=(k,k)).astype('f')
        raw=Image.fromarray(np.tile(raw,(3,3)))
        return np.asarray(raw.resize((n*3,n*3),Image.Resampling.BICUBIC).crop((n,n,2*n,2*n)))
    # The warp of the original laid stock shows through the softer pulp.
    y,x=np.mgrid[0:n,0:n]
    height=.37*bumps(2)+.19*bumps(8)+.13*bumps(16)+.09*bumps(64)
    height+=.18*np.cos(x*np.pi*.5+.48*np.sin(y*np.pi/32))
    height+=.38*bumps(1)
    # Loose fibres are deposited in narrow, broken tufts along the grain.
    lines=Image.new("L",(n,n),127)
    pen=ImageDraw.Draw(lines)
    for _ in range(5900):
        i,j=rng.uniform(0,n,2)
        dx=rng.uniform(1.3,15.4)
        dy=rng.normal(0,5.1)
        shade=int(rng.choice([16,77,180,213,250]))
        for u in [i-n,i,i+n]:
            if u+dx<0 or u>=n:continue
            for v in [j-n,j,j+n]:
                if max(v,v+dy)<0 or min(v,v+dy)>=n:continue
                pen.line([(u,v),(u+dx*.46,v+dy*.49+.74),(u+dx,v+dy)],shade,1)
    height+=(np.asarray(lines.filter(ImageFilter.GaussianBlur(.49))).astype('f')-127)*.009
    layers=[height-np.roll(height,1,axis) for axis in (1,0)]+[height]
    pixels=np.stack([127.5+52.*a for a in layers],axis=2)
    Image.fromarray(np.clip(pixels,0,255).astype('uint8')).save(folder/"rag.png",optimize=True)


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--output",type=Path,default=printshop.OUT)
    args=p.parse_args()
    args.output.mkdir(parents=True,exist_ok=True)
    make(args.output)
