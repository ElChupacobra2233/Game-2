#!/usr/bin/env python3
"""The three little cupboards as thirty years of five-year-olds have left them.

	/tmp/venv/bin/python tools/town/school/cupboard.py      needs numpy, scipy, Pillow. 10 s.

Writes game/town/school/cupboard_{tone,shape}.webp, 2048 square, 880 pixels to a metre.
Tone is colour as the eye sees it, shape a normal map (green up) with the roughness in
blue. stuff.gdshader lays them on:

	top left, top right, middle left    door 1, 2, 3 seen from the room, 1.16 by .90 m
	middle right                        the back wall inside the third, 1.20 by .90 m
	the rest                            boards inside and between, 2.33 by .52 m
"""
from math import cos, sin, pi
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from walls import OUT, noise, rough_noise, step
import prints

W, H, M = 1024, 792, 880.
Y, X = np.mgrid[0:H, 0:W]; X = X/M; UP = (H-Y)/M
PAINT, OLD, WOOD, RAW = np.array([.238, .312, .262]), np.array([.62, .58, .45]), np.array([.47, .36, .235]), np.array([.30, .22, .14])

def shade(a, m): return a*(1-np.clip(m, 0, 1)[..., None])
def mix(a, c, m): m = np.clip(m, 0, 1)[..., None]; return a*(1-m)+np.asarray(c)*m

class Board:
    """A sheet of plywood, cream paint, green paint over it with a wide brush."""
    def __init__(self, w, h, seed, fresh=1.):
        s = (h, w); self.s, self.seed = s, seed; r = self.r = np.random.default_rng(seed)
        brush = nd.gaussian_filter1d(noise(s, 1.5, seed+1), 90, axis=1); brush /= brush.std(); self.broad = rough_noise(s, 120, seed+2)
        grain = nd.gaussian_filter1d(noise(s, 1.3, seed+3), 40, axis=1); grain /= grain.std()
        self.a = np.ones(s+(3,))*PAINT*(1+.035*brush+.085*self.broad+.02*noise(s, 1., seed+4))[..., None]*np.array([1., 1., 1.])
        self.a = mix(self.a, PAINT*[1.25, 1.12, .82], .30*step(.2, 1.6, rough_noise(s, 200, seed+5)))		# Gone yellow unevenly.
        self.wood = np.ones(s+(3,))*WOOD*(1+.16*grain)[..., None]; self.high = .000035*brush+.00002*grain+.00010*noise(s, 25, seed+6)
        self.rough = .36+.05*np.abs(brush)+.10*np.abs(self.broad); self.fresh = fresh
    def chip(self, where, seed, most=1.):
        """Where is how likely paint has come off, 0 to 1. Cream shows round the bare wood."""
        n = .5+.17*rough_noise(self.s, 9, seed)+.10*noise(self.s, 2.2, seed+1); gone = step(1.-where-.02, 1.-where+.02, n)*most; bare = step(1.-where+.05, 1.-where+.09, n)*most
        self.a = mix(self.a, OLD*(1+.05*noise(self.s, 3, seed+2))[..., None], gone); self.a = mix(self.a, self.wood, bare)
        rim = np.clip(nd.gaussian_filter(gone, 2.2)-gone, 0, 1); self.a = shade(self.a, rim*.8)
        self.high = self.high-.00022*gone-.00014*bare; self.rough = self.rough+.30*gone
    def scratch(self, many, low, high, seed, colour=OLD, slant=.5):
        r = np.random.default_rng(seed); h, w = self.s; p = prints.Page(w, h)
        def d(draw):
            for _ in range(many):
                x, y = r.uniform(0, w), h-r.uniform(low, high)*M; a = r.normal(0, slant); long = abs(r.normal(.05, .09))*M+12; bow = r.normal(0, .12)
                q = [(3*(x+long*t*cos(a+bow*t)), 3*(y+long*t*sin(a+bow*t))) for t in np.linspace(0, 1, 7)]; draw.line(q, fill=int(r.uniform(60, 220)), width=int(r.choice([2, 2, 3, 4])))
        m = p.mask(d); self.a = mix(self.a, colour, m*.62); self.high -= .00008*m; self.rough += .2*m
    def smear(self, at, wide, tall, seed, share=.5, colour=(.045, .040, .028)):
        h, w = self.s; y, x = np.mgrid[0:h, 0:w]; d = ((x/M-at[0])/wide)**2+(((h-y)/M-at[1])/tall)**2
        m = np.exp(-d)*(.7+.18*rough_noise(self.s, 22, seed)); self.a = mix(self.a, colour, m*share); self.rough -= .10*np.clip(m, 0, 1)
    def wax(self, lines, wide, colour, seed, press=.8):
        """Crayon: points in metres from the left and the floor."""
        h, w = self.s; p = prints.Page(w, h, (.5, .5, .5), seed); clean = p.a.copy(); mark = np.zeros(self.s)
        for line in lines: mark = np.maximum(mark, p.line([(x*M, h-y*M) for x, y in line], wide*M))
        p.crayon(mark, (1., 1., 1.), seed, press); m = np.clip((p.a-clean).mean(2)/(1-clean.mean(2)), 0, 1)
        self.a = mix(self.a, colour, m); self.rough = self.rough+.12*m
    def wet(self, to, seed):
        """The river has stood there: a brown skin, darker at its upper edge."""
        h, w = self.s; y, _ = np.mgrid[0:h, 0:w]; up = (h-y)/M; edge = to+.012*nd.gaussian_filter1d(np.random.default_rng(seed).standard_normal(w+80), 22)[40:-40]*6
        m = step(.012, -.01, up-edge); line = np.exp(-((up-edge)/.006)**2)
        self.a = mix(self.a, (.105, .088, .055), m*.55+line*.35); self.a = shade(self.a, m*.25); self.rough = np.where(m > .5, self.rough*.62, self.rough)

def ragged(points, r, by=.004): return [(x+r.normal(0, by), y+r.normal(0, by)) for x, y in points]
def loop(x, y, a, b, n=22, turn=1.08): return [(x+a*cos(2*pi*turn*i/n), y+b*sin(2*pi*turn*i/n)) for i in range(n+1)]

def door(k):
    b = Board(W, H, 100+k*17); r = b.r; near = np.minimum.reduce([X, W/M-X, UP, H/M-UP])
    knob = (1.10, .525); d = np.hypot((X-knob[0])/1.0, (UP-knob[1])/1.25)
    b.smear((knob[0]-.015, knob[1]), .085, .13, 200+k, .55); b.smear((1.13, .62), .05, .25, 210+k, .5); b.smear((.5, .06), .7, .07, 220+k, .5)
    # Shoes, chairs and toys against its foot, fingers at its free edge.
    b.chip(-.09+.60*np.exp(-near/.010)+.30*np.exp(-UP/.06)+.30*np.exp(-d/.035)+.22*np.exp(-(1.16-X)/.03)*step(.95, .5, UP), 300+k)
    b.scratch(60, .02, .30, 400+k, OLD, .25); b.scratch(26, .25, .85, 410+k, PAINT*1.7, .8); b.scratch(9, .30, .62, 420+k, WOOD, 1.2)
    b.scratch(22, .02, .16, 430+k, (.03, .03, .03), .12)						# Rubber soles.
    # Drops that ran and dried when it was painted.
    for _ in range(5):
        x = r.uniform(.05, 1.1); y = r.uniform(.35, .85); run = np.exp(-((X-x)/.0035)**2)*step(y-r.uniform(.03, .10), y-.02, UP)*step(y+.004, y, UP); b.high += .00045*nd.gaussian_filter(run, 1.4)
    # Tape has kept its corners, and what hung there its paler shade.
    x, y = [(.33, .60), (.60, .66), (.36, .63)][k]; w, h = [(.28, .215), (.215, .28), (.28, .215)][k]
    inside = step(.004, -.004, np.maximum(np.abs(X-x)-w/2, np.abs(UP-y)-h/2)); b.a = mix(b.a, PAINT*[1.32, 1.30, 1.18], .42*inside)
    for i, (sx, sy) in enumerate(((-1, -1), (1, -1), (-1, 1), (1, 1))):
        if (i+k) % 4 == 3: continue
        t = r.uniform(.5, 1.); u, v = X-x-sx*w/2, UP-y-sy*h/2; u, v = u*cos(.785*sx*sy)+v*sin(.785*sx*sy), v*cos(.785*sx*sy)-u*sin(.785*sx*sy)
        m = step(.001, -.001, np.maximum(np.abs(u)-.026*t+.0016*noise(b.s, 3, 500+i), np.abs(v)-.0095)); b.a = mix(b.a, (.52, .43, .25), m*.75); b.high += .0001*m; b.rough = np.where(m > .5, .30, b.rough)
        if i == 2:
            m = step(.002, -.002, np.maximum(np.abs(X-x+w/2-.016)-.018, np.abs(UP-y-h/2+.014)-.016)+.004*noise(b.s, 6, 520+k)); b.a = mix(b.a, (.66, .62, .50), m*.9)
    if k == 0: b.wax([ragged([(.14+.055*i+(.05 if i % 2 else 0)*.4, .27+(.09 if i % 2 else 0)) for i in range(12)], r, .008), ragged([(.2+.04*i, .33+.03*sin(i*1.9)) for i in range(11)], r, .006)], .006, (.56, .13, .10), 600, .8)
    if k == 1:
        b.wax([ragged(loop(.30, .26, .075, .036), r, .003), ragged([(.373, .262), (.425, .295), (.422, .228), (.373, .258)], r, .003)], .005, (.70, .56, .16), 610, .85); b.wax([ragged(loop(.268, .272, .005, .005, 8), r, .001)], .004, (.08, .08, .10), 611, .9)
        b.wax([ragged(loop(.60, .20, .05, .03), r, .004), ragged([(.65, .20), (.69, .225), (.685, .175), (.65, .198)], r, .003)], .005, (.20, .32, .60), 612, .7)
    if k == 2:		# Where he has counted.
        b.wax([ragged([(.70+.019*i, .345), (.702+.019*i, .295)], r, .003) for i in range(4)]+[ragged([(.688, .302), (.772, .338)], r, .003)]+[ragged([(.80+.019*i, .343), (.802+.019*i, .296)], r, .003) for i in range(2)], .0042, (.80, .77, .66), 620, .75)
    b.wet(.075, 700+k); b.a = shade(b.a, .22*np.exp(-near/.02)); return b

def inside():
    """The back wall in the third one. By his flashlight somebody has drawn the same man, over and over."""
    b = Board(W, H, 911); r = b.r; b.a *= np.array([1.22, 1.17, 1.02]); near = np.minimum.reduce([X, W/M-X, UP, H/M-UP])
    b.chip(-.07+.42*np.exp(-near/.012)+.10*np.exp(-((UP-.47)/.012)**2), 920)
    # A shelf has been in here until lately: its shadow, its strips, four holes.
    b.a = mix(b.a, PAINT*[1.45, 1.38, 1.22], .5*step(.012, .009, np.abs(UP-.47))); b.a = shade(b.a, .30*np.exp(-np.clip(UP-.482, 0, 9)/.05)*step(.480, .484, UP))
    for x in (.05, .43, .81, 1.12):
        hole = np.hypot(X-x, UP-.47); b.a = shade(b.a, 1.1*step(.0042, .003, hole)); b.a = mix(b.a, (.20, .10, .04), .5*np.exp(-((X-x)/.004)**2)*step(.47, .465, UP)*np.exp(-np.clip(.47-UP, 0, 9)/.045)); b.high -= .0012*step(.0045, .003, hole)
    b.scratch(45, .01, .5, 930, OLD, .6); b.scratch(26, .05, .85, 931, PAINT*1.8, 1.); b.smear((.25, .12), .22, .13, 932, .45); b.smear((.8, .16), .2, .15, 933, .4)
    # He has the hood up and no face. He comes nearer.
    yellow, dark = (.70, .53, .10), (.055, .05, .045)
    for i, (x, s) in enumerate(((.16, .055), (.245, .072), (.345, .098), (.475, .135), (.655, .190))):
        y = .115-.010*i; f = lambda u, v: (x+u*s, y+v*s*1.55)
        for turn in range(2): b.wax([ragged([f(*q) for q in ((-.17, 0), (-.16, .72), (-.26, .70), (-.32, .38), (-.38, .39), (-.30, .82), (-.13, .92), (-.11, 1.07), (0, 1.17), (.11, 1.07), (.13, .92), (.30, .82), (.38, .39), (.32, .38), (.26, .70), (.16, .72), (.17, 0))], r, .0016)], .0042, yellow, 940+i*3+turn, .75)
        b.wax([ragged([f(-.13+.26*(j % 2), .06+.80*j/(9+5*i)) for j in range(9+5*i)], r, .0012)], .0045, yellow, 960+i, .55)
        b.wax([ragged(loop(*f(0, 1.02), .055*s, .085*s, 12, 1.6), r, .0006)], .0040, dark, 980+i, .95)
    b.wax([ragged([(.09, .098), (.30, .093), (.52, .083), (.76, .070)], r, .003)], .004, (.20, .32, .55), 990, .6)
    b.a = shade(b.a, .35*np.exp(-near/.035)); return b

def boards():
    b = Board(2048, 464, 811); b.a *= np.array([1.16, 1.12, 1.0]); y, x = np.mgrid[0:464, 0:2048]
    b.chip(-.02+.09*np.sin(x/2048*2*pi)**2, 820); b.scratch(150, .0, .52, 830, OLD, 1.5); b.scratch(60, .0, .52, 831, PAINT*1.7, 1.5)
    for i in range(5): b.smear((.25+.45*i, .1+.09*(i*2 % 5)), .16, .09, 840+i, .4)
    return b

def main():
    tone, high, rough = np.zeros((2048, 2048, 3)), np.zeros((2048, 2048)), np.zeros((2048, 2048)); lean = np.zeros((2048, 2048, 2))
    for b, x, y in ((door(0), 0, 0), (door(1), W, 0), (door(2), 0, H), (inside(), W, H), (boards(), 0, 2*H)):
        at = (slice(y, y+b.s[0]), slice(x, x+b.s[1])); tone[at] = b.a; rough[at] = b.rough
        up, right = np.gradient(b.high); lean[at] = np.dstack([-right*M, up*M])
    n = np.dstack([lean, np.ones((2048, 2048))]); n /= np.linalg.norm(n, axis=2, keepdims=True); shape = np.dstack([n[..., :2]*.5+.5, np.clip(rough, .12, .95)])
    for label, a in (("tone", tone), ("shape", shape)): Image.fromarray((np.clip(a, 0, 1)*255+.5).astype("u1")).save(OUT/f"cupboard_{label}.webp", quality=93, method=4)
    print("cupboard", tone.mean((0, 1)).round(3), "slope", round(float(np.abs(lean).max()), 2))

if __name__ == "__main__": main()
