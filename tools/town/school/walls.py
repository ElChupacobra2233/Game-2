#!/usr/bin/env python3
"""Walls, floors and ceilings of Bellwether Elementary, 1951, thirty-odd years later.

	/tmp/venv/bin/python tools/town/school/walls.py [wall|floor|top]     needs numpy, scipy, Pillow. 15 s.

Writes game/town/school/{wall,floor,top}_{tone,shape}.webp. Tone is colour as the
eye sees it. Shape: red and green the slope to the right and upwards (.5 is level,
a slope of 1 is .5), blue the roughness. walls.gdshader lays them over the boxes.

wall   4.00 m wide, 2.90 m high, from the floor of the corridor to its ceiling:
       seven courses of glazed tile, a cap, plaster under four coats of paint.
floor  1.829 m square, asphalt tiles of nine inches.
top    2.438 m square, acoustic tiles of twelve inches with drilled holes.
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd

OUT = Path(__file__).resolve().parents[3]/"game/town/school"

def noise(shape, scale, seed, stretch=1.):
    """Even in both directions, spread 1. Scale in pixels, stretch upwards."""
    x = np.random.default_rng(seed).standard_normal(shape)
    fy, fx = np.fft.fftfreq(shape[0])[:, None], np.fft.fftfreq(shape[1])[None, :shape[1]//2+1]
    fx = np.fft.rfftfreq(shape[1])[None]
    x = np.fft.irfft2(np.fft.rfft2(x)*np.exp(-2*np.pi**2*((fy*scale*stretch)**2+(fx*scale)**2)), s=shape)
    return x/x.std()

def rough_noise(shape, scale, seed, stretch=1.):
    return (noise(shape, scale, seed, stretch)+.55*noise(shape, scale/2.7, seed+1, stretch)+.3*noise(shape, scale/7, seed+2, stretch))/1.18

def step(a, b, x):
    t = np.clip((x-a)/(b-a), 0, 1); return t*t*(3-2*t)

def mix(a, colour, m):
    m = np.clip(m, 0, 1)[..., None]; return a*(1-m)+np.asarray(colour)*m

def save(name, tone, high, rough, metre):
    """High is the relief in metres, metre the pixels in one."""
    right = (np.roll(high, -1, 1)-np.roll(high, 1, 1))*.5*metre
    up = (np.roll(high, 1, 0)-np.roll(high, -1, 0))*.5*metre
    if name == "wall": up[0] = up[1]; up[-1] = up[-2]
    shape = np.stack([.5+.5*np.clip(right, -1, 1), .5+.5*np.clip(up, -1, 1), np.clip(rough, 0, 1)], -1)
    for label, a in (("tone", tone), ("shape", shape)):
        Image.fromarray((np.clip(a, 0, 1)*255+.5).astype(np.uint8)).save(OUT/f"{name}_{label}.webp", quality=93, method=4)
    print(name, tone.shape, "slope", round(float(np.abs(right).max()), 2), "mean tone", tone.mean((0, 1)).round(3))

def wall():
    W, H = 2048, 1536; metre = W/4.
    y, x = np.mgrid[0:H, 0:W]; X = (x+.5)/metre; Y = (H-y-.5)*2.9/H      # metres, Y upwards from the corridor floor
    s = (H, W); rng = np.random.default_rng(51)
    high = np.zeros(s)
    # -- glazed tile, .40 x .195, half a tile to and fro
    course = np.floor(Y/.195).astype(int); shift = np.where(course % 2, .2, 0.)
    col = np.floor((X+shift)/.4).astype(int) % 10; c = np.clip(course, 0, 6)
    u, v = (X+shift) % .4, Y % .195
    edge = np.minimum(np.minimum(u, .4-u), np.minimum(v, .195-v))+.0004*noise(s, 5, 1)
    joint = 1-step(.0022, .0042, edge)
    pick = lambda spread: rng.standard_normal((7, 10))[c, col]*spread
    green = np.array([.545, .60, .515])
    tile = np.ones(s+(3,))*green*(1+pick(.032))[..., None]
    tile *= 1+np.stack([pick(.012), pick(.004), pick(.018)], -1)
    # Dark specks in the glaze, and where it ran thin at the rims.
    speck = noise(s, 1.1, 5); tile = mix(tile, [.30, .31, .25], .55*step(2.05, 2.7, speck))
    tile = mix(tile, [.70, .72, .62], .35*step(1.9, 2.8, noise(s, 1.5, 6)))
    tile = mix(tile, [.63, .60, .49], .42*(1-step(.003, .009, edge)))
    hx, hy = pick(.0050), pick(.0062)      # No tile sits quite flat.
    high_t = hx*(u-.2)+hy*(v-.0975)+.00055*step(.002, .012, edge)+.00006*noise(s, 26, 7)
    rough_t = .11+.05*np.abs(noise(s, 30, 8))+.10*step(.4, 2, rough_noise(s, 70, 9))
    # Chips: the glaze is off and shows buff clay.
    chip = step(2.75, 3.0, rough_noise(s, 7, 11)+1.25*(1-step(.0, .016, edge)))*(rng.random((7, 10))[c, col] < .45)
    tile = mix(tile, [.52, .43, .33], chip); rough_t = rough_t*(1-chip)+.8*chip; high_t -= .0011*chip
    # A few cracked through.
    for k in range(2):
        cx, cy = rng.random()*4, rng.random()*1.2+.1; a = rng.random()*3
        line = np.abs((X-cx)*np.sin(a)+(Y-cy)*np.cos(a)+.006*noise(s, 34, 30+k)+.001*noise(s, 6, 40+k))
        inside = (col == int(((cx+(.2 if int(cy/.195) % 2 else 0)) % 4)/.4) % 10) & (course == int(cy/.195))
        crack = (1-step(.0006, .0019, line))*inside; tile = mix(tile, [.16, .14, .10], crack*.9); high_t -= .0004*crack
    grime = .5+.5*np.tanh(rough_noise(s, 40, 13)); tile = mix(tile, np.array([.36, .345, .29])*(.8+.3*grime[..., None]), joint)
    rough_t = rough_t*(1-joint)+.85*joint; high_t -= .0017*joint
    # -- plaster
    base = np.array([.735, .705, .61]); plaster = np.ones(s+(3,))*base*(1+.022*rough_noise(s, 160, 15)+.010*noise(s, 2.2, 16))[..., None]
    high_p = .00010*noise(s, 2.6, 17)+.00022*noise(s, 7, 18)+.0011*noise(s, 60, 19)+.0016*noise(s, 170, 20)   # roller, trowel, old wall
    rough_p = .46+.05*noise(s, 60, 21)+.02*noise(s, 2.5, 22)
    # Hairline cracks: where two slow fields are equal.
    for k, amount in ((0, .42), (1, .3)):
        f = rough_noise(s, 120, 50+4*k, 1.4)+.05*noise(s, 5, 52+4*k); g = np.hypot(*np.gradient(f))+1e-6
        crack = (1-step(.5, 1.3, np.abs(f)/g))*step(1.0, 1.7, rough_noise(s, 150, 61+4*k))
        plaster = mix(plaster, [.36, .32, .24], crack*amount); high_p -= .0006*crack
    # Damp from above: brown borders that dried, one inside the other, and runs.
    damp = rough_noise(s, 95, 71)+1.9*step(2.05, 2.9, Y)-1.35
    for level, share in ((.75, .16), (1.25, .13), (1.8, .12)):
        plaster = mix(plaster, [.57, .45, .27], share*np.exp(-(np.where(damp > level, (damp-level)/.22, (damp-level)/.035))**2)*(.5+.5*np.tanh(noise(s, 40, 72)))); plaster = mix(plaster, [.66, .58, .42], .7*share*step(level, level+.5, damp))
    runs = step(1.0, 2.2, noise(s, 4.5, 73, 60.)+.4*noise(s, 60, 74))*step(1.9, 2.9, Y+.35*noise(s, 50, 75))
    plaster = mix(plaster, [.50, .41, .27], .20*runs)
    # Paint has come off: cream over green over gray plaster, with a lifted rim.
    bare_f = rough_noise(s, 24, 81)+.8*step(.4, 1.5, damp)+.75*step(1.62, 1.40, Y)
    bare = step(3.15, 3.21, bare_f); under = step(3.5, 3.56, bare_f); rim = step(3.02, 3.15, bare_f)-bare
    plaster = mix(plaster, [.55, .59, .49], bare); plaster = mix(plaster, [.60, .575, .52], under)
    high_p += .0007*rim-.0004*bare-.0004*under; rough_p = rough_p*(1-bare)+.72*bare
    # Thirty years of hands, shoulders and tape above the tiles.
    plaster = mix(plaster, [.52, .46, .36], .33*step(1.95, 1.38, Y)*(.35+.65*step(-.4, 1.3, rough_noise(s, 55, 83))))
    for k in range(13):
        tx, ty = rng.random()*4, 1.55+rng.random()*.75; w, h = (.05, .019) if k % 3 else (.019, .05)
        a = rng.normal(0, .12); dx = (X-tx+2) % 4-2; dy = Y-ty; m = (np.abs(dx*np.cos(a)+dy*np.sin(a)) < w/2) & (np.abs(dy*np.cos(a)-dx*np.sin(a)) < h/2)
        soft = nd.gaussian_filter(m.astype(float), .8); ghost = k % 2
        plaster = mix(plaster, [.80, .78, .70] if ghost else [.70, .63, .44], soft*(.35 if ghost else .55)); rough_p = rough_p-(0 if ghost else .16)*soft
    scuff = step(1.9, 2.6, noise(s, 1.6, 85)*.0+noise((H, W), 2.0, 86, .5)*0+rough_noise(s, 12, 87, .25))*step(1.9, 1.45, Y)
    plaster = mix(plaster, [.30, .28, .24], .35*scuff)
    # -- the cap between them: a round course, dark brown green
    line = 1.365; up = step(line+.030, line+.032, Y); cap = step(line, line+.002, Y)-up
    t = np.clip((Y-line)/.031, 0, 1); capj = 1-step(.0015, .003, np.minimum((X+.1) % .2, .2-(X+.1) % .2))
    tone = tile*(1-step(line-.001, line+.001, Y))[..., None]+plaster*up[..., None]
    capc = np.array([.235, .27, .215])*(1+.05*rng.standard_normal(20)[(np.floor((X+.1)/.2).astype(int)) % 20])[..., None]
    capc = mix(capc, [.30, .29, .24], capj); tone = np.where((cap > .5)[..., None], capc, tone)
    low = Y < line
    high = np.where(low, high_t, np.where(up > .5, high_p, .0045*np.sqrt(np.clip(1-(2*t-1)**2, 0, 1))-.001*capj))
    rough = np.where(low, rough_t, np.where(up > .5, rough_p, .13+.6*capj))
    # -- the river. Local y -.54 is 0 here, so the water stands at .48 now and stood at .60.
    wave = .008*noise((1, W), 90, 91)[0]+.0025*noise((1, W), 12, 92)[0]
    Yw = Y-wave[None]
    silt = step(.612, .592, Yw); film = (.52+.16*np.tanh(rough_noise(s, 26, 93, 1.6))+.10*np.tanh(noise(s, 2.5, 96))+.25*joint)*silt*(.55+.45*step(.62, .50, Yw))
    tone = mix(tone, [.335, .27, .175], film*.8)
    for level, share, wide in ((.600, .42, .006), (.572, .14, .004), (.545, .20, .005), (.52, .12, .004)):
        tone = mix(tone, [.20, .155, .095], share*np.exp(-((Yw-level)/wide)**2)*(.6+.4*step(-1, 1, noise(s, 14, 94))))
    drip = step(1.2, 2.4, noise(s, 3.2, 95, 26.))*step(.62, .585, Yw)
    tone = mix(tone, [.24, .185, .11], .28*drip); rough = rough*(1-.8*film)+.62*.8*film
    wet = step(.545, .50, Yw); rough = rough*(1-wet)+.10*wet; tone = tone*(1-.30*wet)[..., None]
    save("wall", tone, high, rough, metre)

def floor():
    N = 1024; L = 1.8288; metre = N/L; y, x = np.mgrid[0:N, 0:N]; s = (N, N); rng = np.random.default_rng(9)
    q = L/8; i, j = (x*8//N).astype(int), (y*8//N).astype(int); u, v = (x+.5)/metre % q, (y+.5)/metre % q
    edge = np.minimum(np.minimum(u, q-u), np.minimum(v, q-v)); joint = 1-step(.0004, .0016, edge)
    dark = (i+j) % 2 == 1
    tone = np.where(dark[..., None], np.array([.225, .165, .125]), np.array([.50, .455, .35]))*(1+rng.normal(0, .05, (8, 8))[j, i])[..., None]
    vein = np.where((rng.random((8, 8)) < .5)[j, i], noise(s, 3, 1, 5.), noise(s, 15, 2, .2))   # every other one is laid crosswise
    tone = mix(tone, [.62, .56, .44], .40*step(.9, 2.2, vein)); tone = mix(tone, [.13, .10, .08], .35*step(.9, 2.2, -vein))
    tone = mix(tone, [.10, .085, .065], joint); mud = step(-.6, 1.6, rough_noise(s, 70, 5)); tone = mix(tone, [.30, .245, .165], .55*mud)
    high = rng.normal(0, .004, (8, 8))[j, i]*(u-q/2)+rng.normal(0, .004, (8, 8))[j, i]*(v-q/2)-.0006*joint+.0002*noise(s, 20, 6)
    save("floor", tone, high, .30+.35*mud+.4*joint, metre)

def top():
    N = 1024; L = 2.4384; metre = N/L; y, x = np.mgrid[0:N, 0:N]; s = (N, N); rng = np.random.default_rng(3)
    q = L/8; i, j = (x*8//N).astype(int), (y*8//N).astype(int); u, v = (x+.5)/metre % q, (y+.5)/metre % q
    edge = np.minimum(np.minimum(u, q-u), np.minimum(v, q-v)); joint = 1-step(.0015, .0055, edge)
    tone = np.ones((N, N, 3))*np.array([.69, .665, .585])*(1+rng.normal(0, .022, (8, 8))[j, i]+.02*rough_noise(s, 60, 1))[..., None]
    p = q/21; hole = np.hypot((u % p)-p/2, (v % p)-p/2); hole = (1-step(.0019, .0043, hole))*step(.012, .016, edge)
    damp = rough_noise(s, 75, 2)+rng.normal(0, .35, (8, 8))[j, i]
    for level, share in ((1.7, .30), (2.1, .25)):
        tone = mix(tone, [.47, .34, .18], share*np.exp(-(np.where(damp > level, (damp-level)/.25, (damp-level)/.035))**2)); tone = mix(tone, [.60, .49, .32], .16*step(level, level+.25, damp))
    tone = mix(tone, [.17, .15, .12], .85*hole); tone = mix(tone, [.25, .22, .17], .8*joint)
    sag = rng.random((8, 8))[j, i]**5*.006*np.sin(np.pi*u/q)*np.sin(np.pi*v/q)
    high = -.0018*joint-.0015*hole-sag+rng.normal(0, .006, (8, 8))[j, i]*(u-q/2)
    save("top", tone, high, np.full(s, .82), metre)

if __name__ != "__main__": pass
elif len(sys.argv) > 1: globals()[sys.argv[1]]()
else:
    import subprocess
    for part in [subprocess.Popen([sys.executable, __file__, each]) for each in ("wall", "floor", "top")]: part.wait()
