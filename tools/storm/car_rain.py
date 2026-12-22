"""Rain on waxed paint and on plastic, half a metre of it that repeats.

Red and green hold the slope of the drops, blue how much of a place they cover,
alpha the strings in which water comes down an upright face. A string sweeps
the drops off its way. Writes game/storm/car_rain.png.
"""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage
sys.dont_write_bytecode = True
from lot_kit import STORM,smooth

N,WIDE = 512,.5


def main():
    rng = np.random.default_rng(199711)
    m = N/WIDE
    x,y = np.meshgrid(np.arange(N)+.5,np.arange(N)+.5)
    # Strings first: a path down, thick where a drop is on its way.
    run = np.zeros((N,N))
    for _ in range(13):
        u = rng.random()*N
        wide = rng.uniform(1.6,3.6)
        a,b = rng.uniform(0.,6.28,2)
        path = u+3.2*np.sin(2.*np.pi*np.arange(N)/N*2.+a)+1.7*np.sin(2.*np.pi*np.arange(N)/N*5.+b)
        d = np.abs((x-path[:,None]+N*.5)%N-N*.5)
        thick = .55+.45*np.sin(2.*np.pi*(np.arange(N)/N*rng.integers(1,4)+rng.random()))
        run = np.maximum(run,(1.-smooth(wide*.5,wide,d))*(.35+.65*thick[:,None]))
    slope,cover,high = np.zeros((N,N,2)),np.zeros((N,N)),np.zeros((N,N))
    free = run<.08
    for r_mm,count in ((7.,34),(5.2,120),(3.6,520),(2.4,1500),(1.6,2600)):
        for _ in range(count):
            r = r_mm*rng.uniform(.75,1.15)*.001*m
            cx,cy = rng.random(2)*N
            if not free[int(cy)%N,int(cx)%N] or cover[int(cy)%N,int(cx)%N]>.1: continue
            k = int(r*1.4)+2
            i = (np.arange(-k,k+1)+int(cx)); j = (np.arange(-k,k+1)+int(cy))
            X,Y = np.meshgrid(i+.5-cx,j+.5-cy)
            e = rng.uniform(.0,.22); t = rng.uniform(0.,3.14)
            p = X*np.cos(t)+Y*np.sin(t); q = -X*np.sin(t)+Y*np.cos(t)
            d = np.hypot(p*(1.+e),q*(1.-e))/r
            on = 1.-smooth(.86,1.10,d)
            J,I = np.meshgrid(j%N,i%N,indexing="ij")
            put = on>cover[J,I]
            tilt = np.clip(d,0.,1.)*.86
            away = np.maximum(1e-6,np.hypot(X,Y))
            slope[J[put],I[put],0] = (X/away*tilt)[put]
            slope[J[put],I[put],1] = (-Y/away*tilt)[put]
            cover[J[put],I[put]] = on[put]
    # The strings stand up from the paint as well.
    soft = ndimage.gaussian_filter(run,1.,mode="wrap")
    slope[...,0] += -(np.roll(soft,-1,1)-np.roll(soft,1,1))*1.1
    out = np.dstack([slope*.5+.5,cover,run])
    Image.fromarray((np.clip(out,0.,1.)*255.+.5).astype(np.uint8),"RGBA").save(STORM/"car_rain.png",optimize=True)
    print("car_rain  drops cover",round(float(cover.mean()),3),"strings",round(float(run.mean()),3))


if __name__=="__main__": main()
