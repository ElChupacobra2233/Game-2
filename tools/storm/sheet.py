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


def thread(x, y, r, length, heavy=False, toward=None):
    n = min(length,height-y-1)
    if n<=1:
        return
    t = np.arange(n)
    shake = gaussian_filter1d(rng.normal(.0,.82,n),rand(1.1,5.1))
    drift = np.cumsum(shake*.41+rng.normal(0.,.041))+x
    if toward is not None:
        # Heavy trails merge at the bottom of a shallow Y. Water takes
        # the path of a prior droplet, following the slope of the gasket.
        drift += (toward-drift[-1]) * (t/(n-1))**1.47
    thickness = 1.+gaussian_filter1d(rng.normal(.0,.91,n),rand(1.2,6.28))
    wet = np.clip(thickness,.28,1.89)*r
    if not heavy:
        wet *= .15+.85*(t/n)**.72
    xx = np.floor(drift).astype(int)[:,None]+np.arange(-9,10)
    profile = np.maximum(.0,wet[:,None]**2-(xx-drift[:,None])**2)**.5
    region = ((t+y)[:,None],xx%width)
    surface[region] = np.maximum(surface[region],profile)
    bead(drift[-1],n+y,min(6.4,rand(1.32,2.11)*r),rand(1.09,1.72))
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

# Menisci hanging from rain gutters and old glazing seals. The long run
# underneath the awning collects in thicker forks across the sheltered end.
for i in range(29):
    x0 = rand(.0, width)
    reach = round(rand(99., 311.))
    xs = x0 + rand(-58., 57.)
    low = rand(1.68, 3.66)
    thread(x0, 0, low, reach, True, xs)
    thread(xs+rand(-47., 54.), 0, low*rand(.53, .81), reach, True, xs)
    if i % 3:
        thread(xs, reach, low*.54, round(rand(76., 299.)), True)

# Fine channels between the hanging drops. The face above the sill is
# sheltered except where gusts drive the spray under the eaves.
for i in range(1210):
    x0 = rand(.0, width)
    y0 = int(rand()**2.74*height*.893)
    if i%4 == 0:
        x0 = rand(.688*width,.997*width)
    thread(x0, y0, rand(.61, 1.62), round(38+rand()**1.96*411), True)

# Aero mist persists on the windward side. Short tails form around the
# lamp's reflection and over the lower sash where raindrops splash back.
for i in range(456):
    y0 = int(rand(.231,.947)*height)
    x0 = rand(.412,.634)*width if i%3 else rand(.03,.997)*width
    thread(x0, y0, rand(.53, 1.16), round(19+rand()**1.76*184), True)

# Cascading threads just inside the north transom. Widely separated
# hanging runs have thinner parallel seams where the paint edge leaks.
for i in range(456):
    x0 = rand(.0, width)
    y0 = int(rand()**2.24*height*.338)
    thread(x0, y0, rand(.61, 1.95), round(124+rand()**1.47*307), True)
surface = gaussian_filter(surface,.583,mode=("nearest","wrap"))
sx = gaussian_filter(surface,(.46,.46),order=(0,1),mode="wrap")
sy = gaussian_filter(surface,(.46,.46),order=(1,0),mode="wrap")
edge = np.clip((abs(sx)+abs(sy))*.85,.0,1.)
# One unsigned component preserves highlights through the lower mip levels.
silver = np.clip(-sy*1.29+.29*sx+.137*edge,.0,1.)**1.66
body = np.clip(surface*.69+edge*.44,.0,1.)
pixels = np.stack([128.-sx*131,128.-sy*131,body*255.,1.+silver*254.],axis=2)
out = Path(__file__).resolve().parents[2]/"game"/"storm"/"runoff.png"
Image.fromarray(np.clip(pixels,1.,255.).astype(np.uint8)).save(out)
