"""Bake the beaded layer on the sheltered side of the frame. Units are millimetres."""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, gaussian_filter1d

rng = np.random.default_rng(11151997)
width, height = 3328, 1344
surface = np.zeros((height, width), dtype=np.float32)
rand = rng.uniform


def bead(x, y, r, stretch):
    left, top = int(x-r-1), max(0, int(y-r*stretch-1))
    right, end = int(x+r+2), min(height, int(y+r*stretch+2))
    if end<=top:
        return
    dx = np.arange(left,right)-x
    dy = (np.arange(top,end)-y)[:,None]/stretch
    distance = (dx+dy*.081)**2 + dy**2
    rise = np.maximum(.0,r*r-distance)**.5
    region = (slice(top,end),np.arange(left,right)%width)
    surface[region] = np.maximum(surface[region],rise)


def thread(x, y, r, length, heavy=False):
    n = min(length,height-y-1)
    if n<=1:
        return
    t = np.arange(n)
    shake = gaussian_filter1d(rng.normal(.0,.82,n),rand(1.1,5.1))
    drift = np.cumsum(shake*.41+rng.normal(0.,.041))+x
    thickness = 1.+gaussian_filter1d(rng.normal(.0,.91,n),rand(1.2,6.28))
    wet = np.clip(thickness,.28,1.89)*r
    if not heavy:
        wet *= .15+.85*(t/n)**.72
    xx = np.floor(drift).astype(int)[:,None]+np.arange(-9,10)
    profile = np.maximum(.0,wet[:,None]**2-(xx-drift[:,None])**2)**.5
    region = ((t+y)[:,None],xx%width)
    surface[region] = np.maximum(surface[region],profile)
    bead(drift[-1],n+y,rand(1.41,2.49)*r,rand(1.09,1.72))
    for i in rng.integers(0,n,size=int(n/16)):
        bead(drift[i]+rand(-1.,1.)*r*1.5,y+i,r*rand(.29,1.33),rand(.9,1.91))


# Clinging drops under the transom. Surface tension links them in small groups.
x = np.arange(width)
base = gaussian_filter1d(rng.uniform(1.,12.,width),5.,mode="wrap")
for i in range(184):
    xc = rand(.0,width)
    amp = 8.+78.*rand()**3.21
    span = rand(3.1,11.4)+amp*.043
    dx = (x-xc+.5*width)%width-.5*width
    base += amp*np.exp(-dx**2/(1.34*span*span))
    if i%2:
        thread(xc,0,rand(.74,3.09),round(amp+rand()**2.2*726),True)
film = np.clip((base-np.arange(274)[:,None])*.561,.0,4.1)
surface[:274] = np.maximum(surface[:274],film)

# Stray beads, spray and runs. More are held along the upper steel channel.
for i in range(20500):
    y = rand()**1.47*height if i%2 else rand(.0,height)
    r = .56 + 2.57*rand()**3.9
    bead(rand(.0,width),y,r,rand(.76,1.53))
for i in range(727):
    y = int(rand()**1.396*height)
    thread(rand(.0,width),y,.48+1.23*rand()**1.83,round(11+rand()**2.3*324))
surface = gaussian_filter(surface,.583,mode=("nearest","wrap"))
sx = gaussian_filter(surface,(.46,.46),order=(0,1),mode="wrap")
sy = gaussian_filter(surface,(.46,.46),order=(1,0),mode="wrap")
edge = np.clip((abs(sx)+abs(sy))*.85,.0,1.)
# One unsigned component preserves highlights through the lower mip levels.
silver = np.clip(-sy*1.33+.25*sx+.089*edge,.0,1.)**1.66
body = np.clip(surface*.69+edge*.44,.0,1.)
pixels = np.stack([128.-sx*131,128.-sy*131,body*255.,1.+silver*254.],axis=2)
out = Path(__file__).resolve().parents[2]/"game"/"storm"/"runoff.png"
Image.fromarray(np.clip(pixels,1.,255.).astype(np.uint8)).save(out)
