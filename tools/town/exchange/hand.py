"""Handwriting of 1965, drawn as pen strokes. No typeface is used: every letter is a
line led through a few points, so no two letters come out the same.

Units of a letter: the foot of the line is 0, a small letter is 1 high, a tall one 2.
A letter that begins with JOIN goes on from the letter before it. The pen turns
sharply at a point with a third value.
"""
from math import cos, hypot, pi, sin, tan

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

JOIN = "join"
K = 1   # A sharp turn.
# letter: (step to the next letter, strokes)
FORMS = {
    "a": (1.08, [[(.72, .80), (.46, 1.), (.13, .68), (.13, .16), (.40, .02), (.66, .42), (.76, .98, K), (.73, .30), (.86, .02), (1.08, .28)]]),
    "b": (.86, [[JOIN, (0, .28), (.30, 1.25), (.43, 1.92), (.32, 2.06), (.21, 1.6), (.17, .02, K), (.22, .62), (.50, .97), (.75, .60), (.60, .08), (.20, .10)]]),
    "d": (1.08, [[(.72, .80), (.46, 1.), (.12, .66), (.13, .14), (.42, .03), (.68, .45), (.84, 2.02, K), (.74, .35), (.87, .02), (1.08, .28)]]),
    "e": (.88, [[JOIN, (0, .28), (.36, .46), (.61, .78), (.42, 1.02), (.15, .58), (.26, .07), (.58, .04), (.88, .28)]]),
    "h": (1.05, [[JOIN, (0, .28), (.32, 1.25), (.45, 1.90), (.33, 2.06), (.22, 1.6), (.16, .0, K), (.24, .60), (.50, .99), (.70, .72), (.68, .22), (.82, .02), (1.05, .28)]]),
    "i": (.62, [[JOIN, (0, .28), (.26, .98, K), (.24, .28), (.38, .02), (.62, .28)], [(.36, 1.52), (.39, 1.47)]]),
    "á": (1.08, [[(.72, .80), (.46, 1.), (.13, .68), (.13, .16), (.40, .02), (.66, .42), (.76, .98, K), (.73, .30), (.86, .02), (1.08, .28)], [(.70, 1.62), (.50, 1.30)]]),
    "'": (.4, [[(.27, .46), (.0, .0)]]),
    "í": (.62, [[JOIN, (0, .28), (.26, .98, K), (.24, .28), (.38, .02), (.62, .28)]]),
    "k": (.92, [[JOIN, (0, .28), (.30, 1.25), (.43, 1.90), (.32, 2.06), (.21, 1.6), (.16, .0, K)], [(.70, .98), (.45, .68), (.20, .50, K), (.44, .36), (.66, .04), (.92, .20)]]),
    "l": (.62, [[JOIN, (0, .28), (.32, 1.25), (.45, 1.86), (.32, 2.06), (.20, 1.5), (.20, .32), (.36, .02), (.62, .28)]]),
    "m": (1.42, [[JOIN, (0, .28), (.21, .97, K), (.20, .0, K), (.28, .66), (.48, .98), (.62, .70), (.59, .0, K), (.67, .66), (.87, .98), (1.02, .70), (1.01, .20), (1.16, .02), (1.42, .28)]]),
    "n": (1.04, [[JOIN, (0, .28), (.21, .97, K), (.20, .0, K), (.28, .64), (.50, .99), (.68, .70), (.67, .20), (.81, .02), (1.04, .28)]]),
    "o": (.96, [[(.50, .98), (.14, .72), (.13, .14), (.44, .02), (.74, .40), (.62, .92), (.40, .96), (.58, .80), (.98, .86)]]),
    "r": (.70, [[JOIN, (0, .28), (.21, .97, K), (.20, .0, K), (.26, .58), (.44, .93), (.66, .90)]]),
    "s": (.68, [[(.58, .84), (.36, 1.01), (.15, .80), (.34, .53), (.55, .26), (.36, .0), (.06, .12)]]),
    "t": (.66, [[JOIN, (0, .28), (.27, 1.1), (.34, 1.66, K), (.26, .35), (.39, .02), (.66, .28)], [(.02, 1.12), (.64, 1.20)]]),
    "u": (1.04, [[JOIN, (0, .28), (.20, .97, K), (.18, .28), (.36, .02), (.60, .36), (.71, .97, K), (.69, .28), (.82, .02), (1.04, .28)]]),
    "v": (.78, [[(.04, .95), (.18, .80), (.36, .02, K), (.70, 1.02)]]),
    "y": (1.0, [[JOIN, (0, .28), (.19, .97, K), (.18, .40), (.38, .18), (.62, .46), (.74, .97, K), (.62, -.25), (.42, -.92), (.20, -.86), (.34, -.34), (1.0, .28)]]),
    # Other people's ways.
    "s*": (.72, [[JOIN, (0, .28), (.30, .72), (.44, 1.10, K), (.50, .72), (.62, .34), (.50, .03), (.24, .02), (.12, .16)]]),
    "y*": (.86, [[(.10, .97), (.14, .45), (.36, .22), (.60, .5)], [(.74, .97), (.56, .1), (.28, -.92)]]),
    "b*": (.86, [[(.24, 2.0), (.16, .9), (.13, .05, K), (.18, .55), (.48, .93), (.74, .55), (.55, .04), (.16, .10)]]),
    "d*": (.98, [[(.68, .78), (.42, .98), (.10, .60), (.16, .06), (.50, .10), (.70, .55)], [(.82, 2.0), (.74, 1.), (.70, .02)]]),
    "e*": (.80, [[(.12, .52), (.58, .60), (.52, .94), (.30, .98), (.10, .55), (.24, .04), (.66, .16)]]),
    "m*": (1.22, [[(.12, .95), (.12, .0, K), (.18, .62), (.40, .97), (.55, .70), (.54, .0, K), (.60, .62), (.82, .97), (.98, .68), (.98, .02)]]),
    "o*": (.82, [[(.46, .97), (.12, .70), (.12, .14), (.42, .01), (.72, .40), (.60, .88), (.40, .98)]]),
    "T": (1.0, [[(.0, 1.80), (.10, 1.94), (.55, 1.93), (1.16, 2.02)], [(.62, 1.94), (.55, 1.0), (.48, .0)]]),
    "R": (1.10, [[(.20, 1.92), (.14, 1.), (.08, .0)], [(-.02, 1.70), (.40, 2.04), (.92, 1.82), (.80, 1.22), (.22, 1.0, K), (.60, .62), (1.12, .02)]]),
    "P": (1.0, [[(.20, 1.92), (.14, 1.), (.08, .0)], [(-.02, 1.70), (.42, 2.04), (.98, 1.76), (.80, 1.10), (.20, .92)]]),
    "A": (1.14, [[(.0, .02), (.36, 1.), (.70, 2.0, K), (.82, 1.), (.98, .0)], [(.16, .70), (.98, .78)]]),
    "W": (1.36, [[(-.04, 1.82), (.05, 1.95), (.28, .0, K), (.70, 1.55, K), (.92, .0, K), (1.38, 2.04)]]),
    "D": (1.26, [[(.24, 1.90), (.14, .02)], [(-.04, 1.82), (.46, 2.0), (1.12, 1.45), (1.0, .45), (.46, .0), (.04, .06)]]),
    "J": (.98, [[(.12, 1.92), (.92, 2.0)], [(.62, 1.96), (.56, .9), (.46, .06), (.20, -.10), (.0, .22)]]),
    "L": (.96, [[(.24, 2.0), (.16, .9), (.12, .04, K), (.50, .0), (.96, .12)]]),
    "M": (1.36, [[(.02, .0), (.22, 1.96, K), (.62, .50, K), (1.10, 2.0, K), (1.18, .0)]]),
    "G": (1.18, [[(.98, 1.62), (.66, 2.0), (.17, 1.40), (.13, .45), (.52, -.02), (.92, .36), (.98, .92, K), (.52, .90)]]),
    "Y": (.98, [[(.02, 1.95), (.14, 1.45), (.46, 1.02)], [(1.02, 2.0), (.50, 1.05), (.26, .0)]]),
    "F": (.96, [[(.24, 1.92), (.17, 1.), (.10, .0)], [(.0, 1.84), (.50, 1.94), (1.06, 2.02)], [(.16, 1.03), (.76, 1.10)]]),
    "B": (1.12, [[(.22, 1.92), (.10, .02)], [(-.02, 1.80), (.46, 2.03), (.86, 1.62), (.24, 1.08, K), (.90, .88), (.90, .24), (.44, -.03), (.06, .06)]]),
    "N": (1.24, [[(.02, .0), (.20, 1.96, K), (.90, .02, K), (1.08, 2.02)]]),
    "0": (.98, [[(.52, 1.78), (.14, 1.25), (.13, .35), (.44, .0), (.80, .50), (.80, 1.40), (.48, 1.80), (.36, 1.62)]]),
    "1": (.62, [[(.40, 1.80), (.30, .9), (.22, .0)]]),
    "2": (.94, [[(.10, 1.38), (.42, 1.80), (.76, 1.42), (.48, .70), (.04, .02, K), (.44, .08), (.84, .04)]]),
    "3": (.90, [[(.12, 1.58), (.46, 1.80), (.74, 1.42), (.34, .98, K), (.78, .62), (.62, .10), (.28, .0), (.04, .22)]]),
    "4": (.98, [[(.30, 1.78), (.10, .74, K), (.88, .82)], [(.68, 1.40), (.62, .7), (.56, -.04)]]),
    "5": (.92, [[(.24, 1.74), (.16, 1.04, K), (.56, 1.10), (.76, .62), (.50, .04), (.06, .16)], [(.24, 1.75), (.84, 1.80)]]),
    "6": (.92, [[(.66, 1.80), (.28, 1.20), (.12, .45), (.36, .0), (.74, .34), (.58, .84), (.18, .62)]]),
    "7": (.90, [[(.04, 1.70), (.40, 1.74), (.86, 1.76, K), (.52, .9), (.32, -.02)]]),
    "8": (.92, [[(.72, 1.56), (.46, 1.80), (.18, 1.48), (.42, 1.0), (.72, .50), (.44, .0), (.12, .34), (.44, .95), (.70, 1.36), (.68, 1.62)]]),
    "9": (.94, [[(.76, 1.42), (.46, 1.80), (.12, 1.40), (.30, .94), (.66, 1.18), (.80, 1.70, K), (.70, .8), (.58, .0)]]),
    ":": (.52, [[(.20, 1.24), (.23, 1.19)], [(.16, .30), (.19, .25)]]),
    ".": (.42, [[(.12, .05), (.15, .01)]]), ",": (.44, [[(.18, .10), (.18, -.10), (.04, -.36)]]),
    "/": (.74, [[(.72, 2.0), (.36, .9), (.0, -.2)]]), " ": (.62, []), '"': (.6, [[(.22, 1.35), (.13, .70)], [(.52, 1.38), (.42, .74)]]),
}

# What the pen does. fat is the width of the line for a small letter one high.
PENS = {
    "nib": dict(fat=.105, swell=.55, pool=.45, dry=.05), "ball": dict(fat=.092, swell=.10, pool=.10, dry=.18),
    "pencil": dict(fat=.110, swell=.18, pool=.0, dry=.0), "fine": dict(fat=.085, swell=.35, pool=.35, dry=.08),
}


def through(points, step=.02):
    """Smooth line through points (centripetal, so that it never makes loops of its own)."""
    out, part = [], []

    def close():
        if len(part) == 1: out.append(np.array(part)); return
        p = np.array(part)
        p = np.vstack([2*p[0]-p[1], p, 2*p[-1]-p[-2]])
        for a, b, c, d in zip(p, p[1:], p[2:], p[3:]):
            t1 = max(1e-4, hypot(*(b-a))**.5); t2 = t1+max(1e-4, hypot(*(c-b))**.5); t3 = t2+max(1e-4, hypot(*(d-c))**.5)
            n = max(2, int(hypot(*(c-b))/step))
            t = np.linspace(t1, t2, n, endpoint=False)[:, None]
            u = a*(t1-t)/t1+b*t/t1; v = b*(t2-t)/(t2-t1)+c*(t-t1)/(t2-t1); w = c*(t3-t)/(t3-t2)+d*(t-t2)/(t3-t2)
            x = u*(t2-t)/t2+v*t/t2; y = v*(t3-t)/(t3-t1)+w*(t-t1)/(t3-t1)
            out.append(x*(t2-t)/(t2-t1)+y*(t-t1)/(t2-t1))
        out.append(p[-2:-1])
    for q in points:
        part.append((q[0], q[1]))
        if len(q) > 2 and len(part) > 1:
            close(); part = [(q[0], q[1])]
    if len(part) > 1: close()
    return np.vstack(out)


def strokes(text, rng, loose=.030, other="", gap=0., tall=1.):
    """Lines of a word in letter units, and how wide it is. other names the letters written the other way."""
    out, open_, x, high = [], None, 0., False
    for i, c in enumerate(text):
        c = c+"*" if c in other else c
        step, parts = FORMS[c]
        size = 1+rng.normal(0, loose)*1.2
        lift, lean = rng.normal(0, loose)*.9, rng.normal(0, loose)*1.3
        for k, part in enumerate(parts):
            joined = part[0] == JOIN
            pts = part[1:] if joined else part
            put = []
            for q in pts:
                y = q[1] if q[1] < 1.05 else 1.05+(q[1]-1.05)*tall
                jitter = rng.normal(0, loose, 2)*(.55 if len(q) > 2 else 1.)
                put.append((x+q[0]*size+lean*y+jitter[0], y*size+lift+jitter[1])+tuple(q[2:]))
            if k == 0 and joined and open_ is not None and rng.random() > .06:
                open_ += put[1:]
            else:
                out.append(put)
            if k == 0: main = out[-1]
        # A letter ends in a hook to the right, or the pen is lifted there.
        hook = bool(parts) and c[0].islower() and parts[0][-1][0] >= step-.02 and c != "o*"
        open_ = main if hook or c == "o" else None
        x += step*size+gap+rng.normal(0, loose)*.8
    return out, x


def write(shape, text, at, size, pen="nib", slant=.22, seed=0, loose=.030, other="", gap=0., wide=1., tall=1., room=None, rise=0., fat=1.):
    """Ink of a line of writing, 0 to 1, on a field of shape (h, w). at is the start of its foot,
    size the height of a small letter in pixels. room is the width it has to fit into."""
    rng = np.random.default_rng(seed)
    lines, width = strokes(text, rng, loose, other, gap, tall)
    if room and width*size*wide > room: wide = room/(width*size)
    h, w = shape
    z = 3
    p = PENS[pen]
    drift = rng.normal(0, 1, 3)
    total = np.zeros(shape)
    for line in lines:
        path = through(line)
        if len(path) < 2: continue
        x, y = path[:, 0], path[:, 1]
        wave = .05*(sin(drift[0])*np.sin(x*.9+drift[1])+.6*np.sin(x*2.1+drift[2]))
        px = at[0]+(x+slant*y)*size*wide
        py = at[1]-(y+wave)*size-rise*(px-at[0])
        dx, dy = np.gradient(px), np.gradient(py)
        speed = np.hypot(dx, dy)+1e-6
        down = nd.gaussian_filter1d(np.clip(dy/speed, -1, 1), 5, mode="nearest")
        n = len(px)
        t = np.arange(n)
        ends = np.minimum(t, n-1-t)/6.
        noise = np.clip(nd.gaussian_filter1d(rng.normal(0, 1, n+80), 14)[40:-40]*4.5, -1, 1)
        thick = p["fat"]*size*fat*(1+p["swell"]*(down*.55)+.07*noise)
        # The line starts firmly and runs out where the pen leaves the paper.
        tail = np.clip((n-1-t)/14., 0, 1)
        thick *= .62+.38*np.clip(tail*1.4, 0, 1)
        dot = hypot(px[-1]-px[0], py[-1]-py[0]) < .12*size
        if dot: thick = np.full(n, 1.38*p["fat"]*size*fat)
        dark = np.clip(.88+p["pool"]*.25*np.exp(-ends)-p["dry"]*np.clip(noise-.5, 0, 1)-.10*(1-tail)-.05*(down < 0), .3, 1)
        if dot: dark = np.full(n, .97)
        r = thick.max()+3
        x0, y0 = int(max(0, px.min()-r)), int(max(0, py.min()-r))
        x1, y1 = int(min(w, px.max()+r+1)), int(min(h, py.max()+r+1))
        if x1 <= x0 or y1 <= y0: continue
        tile = Image.new("L", ((x1-x0)*z, (y1-y0)*z), 0)
        d = ImageDraw.Draw(tile)
        for i in range(n-1):
            a, b, c, e = [(v-o)*z for v, o in ((px[i], x0), (py[i], y0), (px[i+1], x0), (py[i+1], y0))]
            q = thick[i]*z/2
            shade = int(255*dark[i])
            d.line((a, b, c, e), shade, max(1, int(round(q*2))))
            d.ellipse((a-q, b-q, a+q, b+q), fill=shade)
        one = np.asarray(tile.resize((x1-x0, y1-y0), Image.BOX), float)/255
        old = total[y0:y1, x0:x1]
        total[y0:y1, x0:x1] = np.maximum(old, one)+.10*old*one
    return np.clip(total, 0, 1)


def graphite(mask, seed):
    """Pencil catches only on the high places of the paper."""
    rng = np.random.default_rng(seed)
    tooth = nd.gaussian_filter(rng.normal(0, 1, mask.shape), .8)
    return np.clip(mask*(.84+.24*tooth/tooth.std()), 0, 1)

