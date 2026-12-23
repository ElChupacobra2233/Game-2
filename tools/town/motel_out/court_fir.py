"""The shape of the neon fir and its tubes. Metres, x from its middle, y above the
ground, for paint, model and light alike."""
import numpy as np

# Four rows of boughs: top, tips, half as wide as this.
TIER = ((3.90, 3.24, .37), (3.42, 2.66, .57), (2.90, 2.08, .77), (2.34, 1.52, .94))
LOW, TALL, WIDE = 1.28, 2.66, 1.96
PANEL = (-.95, .74, .95, 1.30)
SMALL = (-.45, .50, .45, .71)
NAME = (0., 1.105, .20)       # Middle and height of a capital of PINE REST.
SEAMS = (2.10, 2.98)
FACE, BOARD = .11, .135       # Of the tin on both sides of the middle, of the panel.
STAND = .045                  # The tubes stand so far before it.
RADIUS = .0068


def half():
    """The right hand side from the top down to the panel."""
    out = [(0., TIER[0][0])]
    for k, (top, low, w) in enumerate(TIER):
        start = np.array(out[-1])
        tip = np.array([w, low])
        for t in np.linspace(.2, 1., 5): out.append(tuple(start*(1-t)+tip*t-np.array([.10*w, .05])*np.sin(np.pi*t)))
        inner = np.array([TIER[k+1][2]*.42 if k < 3 else .13, low+.10])
        for t in (.5, 1.): out.append(tuple(tip*(1-t)+inner*t+np.array([0., .02])*np.sin(np.pi*t)))
    out.append((.13, LOW))
    return np.array(out)


def outline():
    a = half()
    return np.vstack([a, (a*[-1., 1.])[:0:-1]])


def inside(x, y):
    """How far inside its edge a point lies, less than 0 outside."""
    q = outline()
    best = np.full(np.shape(x), 9.)
    odd = np.zeros(np.shape(x), bool)
    for a, b in zip(q, np.roll(q, -1, 0)):
        d = b-a
        t = np.clip(((x-a[0])*d[0]+(y-a[1])*d[1])/max(1e-12, d@d), 0., 1.)
        best = np.minimum(best, np.hypot(x-a[0]-t*d[0], y-a[1]-t*d[1]))
        if a[1] != b[1]: odd ^= ((a[1] > y) != (b[1] > y)) & (x < a[0]+(y-a[1])*d[0]/d[1])
    return np.where(odd, best, -best)


def bend(line, r=.022):
    """Glass has no corners."""
    q = np.asarray(line, float)
    out = [q[0]]
    for a, b, c in zip(q[:-2], q[1:-1], q[2:]):
        u, v = a-b, c-b
        lu, lv = np.linalg.norm(u), np.linalg.norm(v)
        k = min(r*2., lu*.45, lv*.45)
        if (u@v)/(lu*lv) < -.985:
            out.append(b)
            continue
        s, e = b+u/lu*k, b+v/lv*k
        for t in (0., .5, 1.): out.append(s*(1-t)**2+2*b*t*(1-t)+e*t*t)
    return np.array(out+[q[-1]])


def _arc(x, y, rx, ry, a, b, n=7):
    t = np.radians(np.linspace(a, b, n))
    return [(x+rx*np.cos(s), y+ry*np.sin(s)) for s in t]


STROKES = {
    "P": (.56, [[(0, 0), (0, 1), (.28, 1)]+_arc(.28, .75, .25, .25, 80, -80)+[(.28, .5), (.05, .5)]]),
    "I": (.08, [[(.04, 0), (.04, 1)]]),
    "N": (.60, [[(0, 0), (0, 1), (.58, 0), (.58, 1)]]),
    "E": (.50, [[(.48, 1), (0, 1), (0, 0), (.48, 0)], [(.06, .52), (.40, .52)]]),
    "R": (.58, [[(0, 0), (0, 1), (.28, 1)]+_arc(.28, .76, .25, .24, 80, -80)+[(.28, .52), (.20, .52), (.56, 0)]]),
    "S": (.54, [_arc(.27, .75, .25, .25, 25, 240)+_arc(.27, .25, .26, .25, 60, -155)]),
    "T": (.56, [[(0, 1), (.56, 1)], [(.28, .94), (.28, 0)]]),
    "V": (.60, [[(0, 1), (.30, 0), (.60, 1)]]),
    "A": (.60, [[(0, 0), (.30, 1), (.60, 0)], [(.14, .34), (.46, .34)]]),
    "C": (.56, [_arc(.30, .5, .28, .5, 45, 315, 11)]),
    "Y": (.58, [[(0, 1), (.29, .48), (.58, 1)], [(.29, .42), (.29, 0)]]),
    " ": (.30, []),
}


def word(text, middle, y, tall, wide):
    """Tubes of a word, as lines of x and y."""
    gap = .22
    long = sum(STROKES[c][0]+gap for c in text)-gap
    k = wide/long
    at = middle-wide*.5
    out = []
    for c in text:
        w, lines = STROKES[c]
        for q in lines: out.append(bend([(at+a*k, y+(b-.5)*tall) for a, b in q], .012))
        at += (w+gap)*k
    return out


def tubes():
    """Of the fir and of the name, then those of VACANCY."""
    out = []
    a = half()
    # The rim, seven centimetres in, one half after the other.
    n = np.gradient(a, axis=0)
    n = np.c_[n[:, 1], -n[:, 0]]/np.linalg.norm(n, axis=1)[:, None]
    q = a+n*.055
    keep = inside(q[:, 0], q[:, 1]) > .047      # In the thin tips there is no room for it.
    keep[[0, -1]] = True
    q = q[keep]
    q[0] = (.022, TIER[0][0]-.15)
    q[:, 0] = np.maximum(q[:, 0], .022)
    q[-1] = (.075, LOW+.09)
    for s in (1., -1.): out.append(bend(q*[s, 1.], .016))
    # In each row of boughs a garland.
    for top, low, w in TIER:
        out.append(bend([(-w*.66, low+.115), (-w*.33, low+.235), (0., low+.165), (w*.33, low+.235), (w*.66, low+.115)], .03))
    for top, low, w in TIER[1:]:
        out.append(bend([(-w*.40, low+.36), (0., low+.29), (w*.40, low+.36)], .03))
    name = word("PINE REST", 0., NAME[1], NAME[2], 1.60)
    small = word("VACANCY", 0., .605, .105, .68)
    return out+name, small


def light(size=(256, 384), box=(-1.5, .1, 1.5, 4.6)):
    """What the tubes throw on the tin (red), what hangs in the wet air round
    them (green), and the same of VACANCY (blue, alpha). Square roots."""
    from scipy import ndimage
    W, H = size
    x = box[0]+(np.arange(W)+.5)/W*(box[2]-box[0])
    y = box[3]-(np.arange(H)+.5)/H*(box[3]-box[1])
    X, Y = np.meshgrid(x, y)
    out = []
    for group in tubes():
        near, air = np.zeros((H, W)), np.zeros((H, W))
        for q in group:
            for a, b in zip(q[:-1], q[1:]):
                l = np.linalg.norm(b-a)
                m = max(1, int(l/.012))
                for t in (np.arange(m)+.5)/m:
                    d2 = (X-a[0]-t*(b-a)[0])**2+(Y-a[1]-t*(b-a)[1])**2
                    near += l/m*STAND**2/(d2+STAND**2)**2
                    air += l/m/(d2+.05**2)
        out += [near/(np.pi*.5/STAND)/2.6, air/180.]
    fade = np.clip(np.minimum(np.minimum(X-box[0], box[2]-X), np.minimum(Y-box[1], box[3]-Y))/.5, 0., 1.)
    out[1] *= fade**2
    out[3] *= fade**2
    print("glow at most", [round(float(a.max()), 2) for a in out])
    return np.clip(np.stack(out, -1), 0., 1.)**.5
