"""Press a repeating pebble grain into cast vinyl with scuffs and splits."""
from pathlib import Path
import numpy as np
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree
from PIL import Image, ImageDraw

N=512
rng=np.random.default_rng(38511)
root=Path(__file__).resolve().parents[2]
y,x=np.mgrid[:N,:N]


def noise(sigma):
    f=gaussian_filter(rng.normal(size=(N,N)),sigma,mode="wrap")
    return f/f.std()


def pebble(count):
    points=rng.uniform(0,N,(count,2))
    query=np.dstack((x+.73*noise(1.4),y+.73*noise(1.8)))
    field,_=cKDTree(points,boxsize=N).query(query,k=2,workers=1)
    return field[...,1]-field[...,0]


grit=noise(.59)
grain=pebble(11562)
leather=134-48*np.exp(-grain/.8)+.46*noise(2)+6*grit
worn=119+24*noise(4)+17*noise(18)+13*noise(.66)
cracks=np.exp(-pebble(117)/.71)*np.clip(.4*noise(16)+.43*noise(5)+.31,0.,1.)
cuts=Image.new("L",(N,N))
d=ImageDraw.Draw(cuts)
for _ in range(119):
    x0,y0=rng.uniform(17,N-17,2)
    dx,dy=rng.normal(0,1,2)
    trail=[(x0+t*dx+rng.uniform(-.47,.47),y0+t*dy) for t in np.arange(rng.uniform(3,17))]
    d.line(trail,fill=int(rng.integers(32,210)),width=int(rng.choice([1,1,2])))
scuff=cracks*194+np.asarray(cuts)
im=Image.fromarray(np.clip(np.dstack((leather,worn,scuff)),0,255).astype('uint8'))
im.save(root/"game/world/finishes/vinyl.png")
