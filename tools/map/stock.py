"""What happens to a sheet between the press and tonight.

The copier in the station's hall, the punch, thirty-two years in a drawer. Each
document says for itself what it has been through, see LIVES. Holes, torn edges and
missing corners are really missing: the printed sheet carries an opacity for them.
"""
import math
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, zoom

TONER = np.array([34, 35, 38], "f")
VOID = (24, 20, 16)     # What a hole is filled with where it cannot be seen through.


def soft(rng, h, w, scale):
    """Smooth noise with a unit spread and features of about that many dots."""
    if scale <= 1:
        return rng.standard_normal((h, w)).astype("f")
    z = rng.standard_normal((max(3, h//scale+2), max(3, w//scale+2))).astype("f")
    out = np.asarray(Image.fromarray(z).resize((w, h), Image.Resampling.BICUBIC))
    return out/max(out.std(), 1e-4)


def step(a, b, x):
    t = np.clip((x-a)/(b-a), 0, 1)
    return t*t*(3-2*t)


def photocopy(sheet, paper, skew=.5, shift=(0, 0), ghosts=(), dark=.0, streaks=()):
    """Put the drawn sheet on the glass, a little crooked, and take what comes out.

    Broad black starves in the middle, light tints drop out, letters break at the
    edge. The lid leaves a shadow where the original ended, and the holes of the
    original come out black. Anything written afterwards goes on with sheet.at()."""
    rng = np.random.default_rng(sheet.seed+7)
    w, h = sheet.w, sheet.h
    img = sheet.img.convert("L").rotate(skew, Image.Resampling.BICUBIC, translate=shift, fillcolor=255)
    level = np.asarray(img, "f")/255
    # Where the original lay on the glass.
    on = Image.new("L", (w, h), 255).rotate(skew, Image.Resampling.BICUBIC, translate=shift, fillcolor=0)
    on = np.asarray(on, "f")/255
    want = step(.93, .46, level)*on
    # Fine lines spread and close up. A half tone is only ever a scatter of dots.
    ink = gaussian_filter(want, 1.05)
    ink = step(.33, .60, ink+.075*gaussian_filter(rng.standard_normal((h, w)).astype("f"), .8)*1.6)
    deep = gaussian_filter(want, 15)
    starved = step(.80, 1., deep)*step(.86, 1., gaussian_filter(want, 5))
    drum = gaussian_filter(rng.standard_normal(w), 3.)*3.2+gaussian_filter(rng.standard_normal(w), 26.)*9.
    cloud = .40+.055*soft(rng, h, w, 110)+.075*np.clip(drum, -2, 2)[None, :]+.030*soft(rng, h, w, 22)
    grain = gaussian_filter(rng.standard_normal((h, w)).astype("f"), .9)*3.1
    ink *= 1-starved*np.clip(cloud+.085*grain, .10, .66)
    # Background: dust on the glass, a scratch on the drum, hairs.
    dirt = np.zeros((h, w), "f")
    specks = Image.new("L", (w*2, h*2))
    d = ImageDraw.Draw(specks)
    for _ in range(620):
        x, y, r = rng.uniform(0, 2*w), rng.uniform(0, 2*h), abs(rng.normal(0, 1.9))+.7
        d.ellipse((x-r, y-r*rng.uniform(.6, 1.3), x+r, y+r), fill=int(rng.uniform(90, 255)))
    # A nick in the drum prints once with every turn.
    nick = rng.uniform(.2, .8)*w*2
    for k in range(3):
        y = (rng.uniform(.05, .2)+k*.41)*2*h
        d.ellipse((nick-5, y-7, nick+5, y+7), fill=235)
        d.ellipse((nick+13, y+9, nick+17, y+13), fill=190)
    for _ in range(4):
        x, y, a = rng.uniform(0, 2*w), rng.uniform(0, 2*h), rng.uniform(0, 6.28)
        path = []
        for _k in range(26):
            path.append((x, y))
            x, y, a = x+7*math.cos(a), y+7*math.sin(a), a+rng.normal(0, .17)
        d.line(path, fill=int(rng.uniform(110, 210)), width=2)
    dirt = np.asarray(specks.resize((w, h), Image.Resampling.BOX), "f")/255
    for at, force in streaks:
        x = np.arange(w)-at*w-2.5*soft(rng, h, 1, 200)
        dirt = np.maximum(dirt, force*np.exp(-np.abs(x)/1.5)*np.clip(.62+.5*soft(rng, h, 1, 30), 0, 1))
    # The lid was not quite down. It is dark beyond the edge of the original.
    rim = gaussian_filter(1-on, 2.2)
    rim = np.clip(rim*1.5, 0, 1)*(.42+.18*soft(rng, h, w, 90)+.10*rng.standard_normal((h, w)))
    line = np.exp(-((gaussian_filter(on, 3.)-.55)/.16)**2)*step(.12, .02, np.abs(gaussian_filter(on, 26)-.5)*0+.0)
    dirt = np.maximum(dirt, np.clip(rim+.55*line*np.clip(.5+.4*soft(rng, h, w, 34), 0, 1), 0, .92)*(dark+.75))
    for x, y, r in ghosts:
        yy, xx = np.ogrid[:h, :w]
        q = np.hypot(xx-x, yy-y)
        dirt = np.maximum(dirt, step(r+2.5, r-2.5, q)*(.86-.16*step(r*.5, r, r-q)+.10*soft(rng, h, w, 9)+.05*rng.standard_normal((h, w))))
    ink = np.clip(np.maximum(ink, dirt), 0, 1)
    # Toner lies on the paper. It never gets quite as black as ink.
    base = np.array(paper, "f")[None, None]*(1-.018*step(.35, .9, np.abs(soft(rng, h, w, 7))[..., None]*.4))
    out = base*(1-ink[..., None]*.965)+TONER*ink[..., None]*.965
    sheet.img = Image.fromarray(np.uint8(np.clip(out, 0, 255)))
    sheet.draw = ImageDraw.Draw(sheet.img)
    a = math.radians(skew)
    cx, cy = w/2, h/2

    def at(x, y):
        u, v = x-cx, y-cy
        return (cx+u*math.cos(a)+v*math.sin(a)+shift[0], cy-u*math.sin(a)+v*math.cos(a)+shift[1])
    sheet.at = at


# ---- Edges and holes -----------------------------------------------------------

def outline(sheet, life):
    """How much of the sheet is still there, from 0 to 1."""
    w, h = sheet.w, sheet.h
    rng = np.random.default_rng(sheet.seed+31)
    im = Image.new("L", (w, h), 255)
    d = ImageDraw.Draw(im)
    rough = life.get("rough", 1.5)
    # No guillotine cuts true. Each side has its own slant and its own nibbles.
    for side in range(4):
        n = w if side < 2 else h
        t = np.arange(0, n+3, 3)
        cut = rough*(1.3+.9*np.interp(t, np.arange(0, n+90, 90), rng.normal(0, 1, len(np.arange(0, n+90, 90))))
                     + .7*np.interp(t, np.arange(0, n+18, 18), rng.normal(0, 1, len(np.arange(0, n+18, 18)))))
        cut += rng.uniform(0, life.get("slant", 5.))*t/n
        cut = np.maximum(cut, 0)
        for where, wide, deep in life.get("nicks", {}).get("tblr"[side], []):
            # A tear runs in at a slant, and one lip of it is always gone.
            jag = 1+.30*np.interp(t, np.arange(0, n+9, 9), rng.normal(0, 1, len(np.arange(0, n+9, 9))))
            lip = np.sort(rng.uniform(.12, 1.25, 2))[::rng.choice([-1, 1])]*wide
            u = t-where*n
            cut = np.maximum(cut, deep*np.clip(1-np.abs(u)/np.where(u < 0, lip[0], lip[1]), 0, 1)**rng.uniform(.7, 1.6)*jag)
        if side == 0:
            path = [(a, b) for a, b in zip(t, cut)]+[(w+9, -9), (-9, -9)]
        elif side == 1:
            path = [(a, h-1-b) for a, b in zip(t, cut)]+[(w+9, h+9), (-9, h+9)]
        elif side == 2:
            path = [(b, a) for a, b in zip(t, cut)]+[(-9, h+9), (-9, -9)]
        else:
            path = [(w-1-b, a) for a, b in zip(t, cut)]+[(w+9, h+9), (w+9, -9)]
        d.polygon(path, fill=0)
    for corner, size in life.get("gone", {}).items():
        x, y = (0 if corner[1] == "l" else w), (0 if corner[0] == "t" else h)
        sx, sy = (1 if x == 0 else -1), (1 if y == 0 else -1)
        pts = [(x, y), (x+sx*size, y)]
        for k in range(1, 12):
            f = k/12
            r = size*(1-.16*math.sin(f*math.pi))+rng.normal(0, size*.035)
            pts.append((x+sx*r*(1-f), y+sy*r*f*1.15))
        pts.append((x, y+sy*size*1.15))
        d.polygon(pts, fill=0)
    for x, y, r in sheet.holes:
        # The punch is never quite round any more, and a ring binder pulls on it.
        pull = life.get("pull", 0.)
        t = np.linspace(0, 6.283, 60)
        q = r*(1+.012*np.sin(3*t+x)+.010*rng.normal(0, 1, 60))
        px = x+q*np.cos(t)+pull*np.clip(-np.cos(t), 0, 1)**3*rng.uniform(.4, 1.3)
        d.polygon(list(zip(px, y+q*np.sin(t))), fill=0)
    return np.asarray(im, "f")/255


# ---- Age and accidents ---------------------------------------------------------

def crease(shape, a, b, sharp, rng, wander=9.):
    """Distance across and place along a line that hands pressed into the sheet."""
    h, w = shape
    (x0, y0), (x1, y1) = a, b
    long = math.hypot(x1-x0, y1-y0)
    ux, uy = (x1-x0)/long, (y1-y0)/long
    yy, xx = np.ogrid[:h, :w]
    along = (xx-x0)*ux+(yy-y0)*uy
    off = (xx-x0)*-uy+(yy-y0)*ux
    bends = np.interp(np.arange(0, int(long)+2), np.arange(0, long+80, 70), rng.normal(0, wander, len(np.arange(0, long+80, 70))))
    off = off-bends[np.clip(along, 0, long).astype(int)]
    inside = step(-20, 60, along)*step(long+20, long-60, along)
    return off, inside*sharp


def live(sheet, folds, life, wear):
    """Return the aged sheet and what is left of it."""
    rng = np.random.default_rng(sheet.seed)
    w, h = sheet.w, sheet.h
    a = np.asarray(sheet.img, "f").copy()
    left = outline(sheet, life)
    old = life.get("old", 0.)
    xs = np.arange(w, dtype="f")[None, :]
    ys = np.arange(h, dtype="f")[:, None]
    # Pulp. New copy paper is smooth and even, ledger stock is not.
    pulp = life.get("pulp", .45)
    tone = pulp*(2.6*soft(rng, h, w, 1)+1.3*soft(rng, h, w, 4)+1.7*soft(rng, h, w, 50)+2.6*soft(rng, h, w, 270))
    if old:
        # It browns from the edge inwards, and faster where the drawer let the air in.
        edge = np.minimum(np.minimum(xs, w-xs)*rng.uniform(.8, 1.3), np.minimum(ys, h-ys)*rng.uniform(.8, 1.3))
        reach = np.clip(1+.55*soft(rng, h, w, 330)+.24*soft(rng, h, w, 80), .25, 3)
        brown = old*(17*np.exp(-edge/(70*reach))+15*np.exp(-edge/(12*reach))+12*np.exp(-edge/(400*reach)))
        tone -= brown
        # Foxing.
        fox = Image.new("L", (w, h))
        d = ImageDraw.Draw(fox)
        for _ in range(int(150*old)):
            x, y, r = rng.uniform(0, w), rng.uniform(0, h), abs(rng.normal(0, 4.5))+1.2
            d.ellipse((x-r, y-r, x+r, y+r), fill=int(rng.uniform(30, 150)))
        tone -= 26*old*gaussian_filter(np.asarray(fox, "f")/255, 2.2)
    for axis, place in folds:
        p = xs-place+.004*ys if axis == "x" else ys-place-.002*xs
        depth = life.get("fold", 1.)
        tone -= depth*(8*np.exp(-abs(p+8)/14)+5*np.exp(-abs(p)/3))
        tone += depth*10*np.exp(-abs(p-4)/7)
    result = a
    tint = np.array(life.get("tint", (.76, .93, 1.13)), "f")
    result += tone[..., None]*tint*wear
    for (x0, y0, x1, y1, force) in life.get("creases", []):
        off, sharp = crease((h, w), (x0*w, y0*h), (x1*w, y1*h), force, rng)
        # One flank faces the light, and the coat has cracked along the ridge.
        result += (sharp*(9*np.exp(-np.abs(off-5)/6)-13*np.exp(-np.abs(off+4)/5)-4*np.exp(-np.abs(off)/45)))[..., None]
        rub = sharp*np.exp(-np.abs(off)/1.5)*np.clip(.45+.6*soft(rng, h, w, 5), 0, 1)
        result += (np.array([236, 230, 212], "f")-result)*(.42*rub)[..., None]
    for kind, x, y, r, force in life.get("marks", []):
        _mark(result, rng, kind, x*w, y*h, r, force)
    for corner, size in life.get("dogs", {}).items():
        x, y = (0 if corner[1] == "l" else w), (0 if corner[0] == "t" else h)
        sx, sy = (1 if x == 0 else -1), (1 if y == 0 else -1)
        off = ((xs-x)*sx+(ys-y)*sy*.86)/1.32-size/1.32
        near = np.abs(off) < 60
        result += np.where(near, 11*np.exp(-np.abs(off-4)/5)-17*np.exp(-np.abs(off+3)/4), 0)[..., None]
        result -= np.where(off < 0, 7., 0.)[..., None]
    # The paper is a tenth of a millimetre thick and catches light at a cut.
    rim = gaussian_filter(left, 2.)
    shade = np.roll(np.roll(rim, 2, 0), 2, 1)-np.roll(np.roll(rim, -2, 0), -2, 1)
    result += (shade*-46*np.where(left > .5, 1., 0.))[..., None]
    worn = gaussian_filter(1-left, 6.)*(left > .5)
    result -= (worn*life.get("grime", 26.))[..., None]*np.array([.8, 1., 1.25], "f")
    return np.clip(result, 0, 255).astype(np.uint8), left


def _mark(a, rng, kind, x, y, r, force):
    """Lay one accident on a patch of the sheet."""
    h, w = a.shape[:2]
    reach = int(r*1.7)+12
    x0, x1 = max(0, int(x)-reach), min(w, int(x)+reach)
    y0, y1 = max(0, int(y)-reach), min(h, int(y)+reach)
    if x1 <= x0 or y1 <= y0:
        return
    yy, xx = np.mgrid[y0:y1, x0:x1].astype("f")
    dx, dy = xx-x, yy-y
    q = np.hypot(dx, dy)
    ang = np.arctan2(dy, dx)
    patch = a[y0:y1, x0:x1]
    n = patch.shape[:2]
    if kind == "cup":
        # Coffee dries from the rim. The ring breaks where the cup sat close.
        line = r*(1+.010*np.sin(2*ang+1)+.006*np.sin(5*ang))
        wide = 5+5*np.clip(np.sin(ang*1.+rng.uniform(0, 6)), 0, 1)
        ring = np.exp(-np.abs(q-line)/wide)+.55*np.exp(-np.abs(q-line-3)/1.6)
        ring *= np.clip(.55+.55*np.sin(ang+rng.uniform(0, 6))+.28*soft(rng, *n, 24), 0, 1.25)
        dose = force*(ring*.36+.035*(q < line))
        color = np.array([112, 68, 34], "f")
    elif kind == "tide":
        # Water came in from one side, and carried the dirt to its edge.
        edge = r*(1+.16*np.sin(2*ang+rng.uniform(0, 6))+.10*np.sin(3*ang+rng.uniform(0, 6))+.05*np.sin(7*ang)+.030*soft(rng, *n, 40))
        inside = step(1.5, -1.5, q-edge)
        line = np.exp(-np.clip(edge-q, 0, 999)/7.)*inside
        dose = force*(.30*line*np.clip(.7+.4*soft(rng, *n, 18), 0, 1.4)+.10*inside*(1+.2*soft(rng, *n, 60)))
        color = np.array([128, 98, 58], "f")
    elif kind == "thumb":
        # Ridges of a dirty finger, half of them missing.
        u = dx*math.cos(force*7)+dy*math.sin(force*7)
        v = -dx*math.sin(force*7)+dy*math.cos(force*7)
        whorl = np.hypot(u*1.35, v+r*.25*np.cos(u/r*2.2))
        ridges = .5+.5*np.sin(whorl*2*math.pi/5.4+1.4*np.sin(ang*2))
        inside = step(1.05, .55, np.hypot(u/(r*.62), v/r))
        dose = force*.30*inside*ridges*np.clip(.55+.6*soft(rng, *n, 12), 0, 1)
        color = np.array([62, 55, 48], "f")
    elif kind == "rust":
        # Where a wire clip has sat for years.
        long, wide = r, r*.24
        def slot(l, b, cx=0.):
            return np.abs(np.hypot(np.clip(np.abs(dy-cx)-(l-b), 0, 1e4), dx)-b)
        line = np.minimum(slot(long, wide), slot(long*.80, wide*.62, long*.10))
        dose = force*np.clip(np.exp(-line/2.6)*.8+.35*np.exp(-line/9.), 0, 1)*np.clip(.6+.5*soft(rng, *n, 9), 0, 1.1)
        color = np.array([128, 70, 34], "f")
    elif kind == "smear":
        # A sleeve drags the lead along in fine lines.
        drawn = gaussian_filter(rng.standard_normal(n).astype("f"), (1.3, 40.))
        drawn = drawn/drawn.std()*.42+.30*gaussian_filter(rng.standard_normal(n).astype("f"), (9., 60.))*40.
        dose = force*.24*np.exp(-(dy/(r*.15)+.15*np.sin(dx/r*2.))**2)*step(r, r*.1, np.abs(dx))*np.clip(.42+drawn, 0, 1)
        color = np.array([58, 56, 58], "f")
    else:   # "drops": rain that was let in with somebody's sleeve.
        dose = np.zeros(n, "f")
        for _ in range(int(7+9*force)):
            u, v = rng.normal(0, r*.5, 2)
            s = abs(rng.normal(0, r*.07))+r*.03
            e = np.hypot(dx-u, dy-v)
            dose = np.maximum(dose, force*(.24*np.exp(-np.abs(e-s)/3.)+.10*(e < s)))
        color = np.array([120, 104, 78], "f")
    dose = np.clip(dose, 0, .85)[..., None]
    # Stains darken what is there. They never cover the ink.
    patch *= 1-dose*(1-color/255)


# One entry for each page. Brown stock is from 1965. What came out of the copier
# this autumn is white or goldenrod and has only been through a few hands.
LIVES = {
    "archive": dict(old=.93, pulp=1., rough=2.2, slant=11, tint=(.72, .95, 1.22),
                    creases=[(.885, -.02, 1.02, .205, .9), (.02, .60, .16, .72, .5)], gone={"tr": 0},
                    nicks={"b": [(.492, 34, 44), (.18, 16, 14)], "r": [(.70, 20, 30)], "t": [(.36, 13, 17)]},
                    marks=[("tide", 1.01, 1.02, 520, .9), ("rust", .7055, .022, 74, .42), ("thumb", .955, .47, 64, .55),
                           ("cup", .885, .285, 176, .34)]),
    "inquest": dict(old=.86, pulp=1., rough=2.0, slant=8, tint=(.72, .95, 1.2),
                    creases=[(-.02, .13, .115, -.02, 1.)], gone={"br": 92},
                    nicks={"r": [(.3695, 26, 40), (.705, 18, 24)], "b": [(.24, 15, 15)]},
                    marks=[("tide", .40, -.05, 330, .75), ("thumb", .955, .93, 66, .6), ("smear", .62, .655, 300, .5)]),
    "relief": dict(old=.62, pulp=.8, rough=1.4, slant=6, tint=(.74, .94, 1.18), dogs={"bl": 170},
                   creases=[(.60, 1.02, .70, .86, .6)],
                   marks=[("cup", .905, .70, 186, .55), ("thumb", .022, .50, 62, .7), ("thumb", .984, .36, 60, .6)]),
    "directory": dict(old=.0, pulp=.34, rough=.3, slant=5, tint=(1., 1., 1.), pull=7., grime=20., dogs={"tr": 128},
                      creases=[(.90, 1.02, 1.02, .80, .45)],
                      marks=[("cup", .915, .80, 182, .62), ("thumb", .972, .53, 60, .5), ("drops", .30, .94, 150, .5)]),
    "roster": dict(old=.0, pulp=.36, rough=.3, slant=5, tint=(.9, 1., 1.15), pull=5., grime=20.,
                   creases=[(.30, -.02, .385, .10, .5), (.985, .60, 1.02, .52, .6)],
                   marks=[("drops", .80, .13, 190, .7), ("smear", .70, .64, 170, .45), ("thumb", .982, .92, 58, .5)]),
    "routes": dict(old=.0, pulp=.36, rough=.4, slant=6, tint=(1., 1., 1.02), grime=26.,
                   creases=[(.96, -.02, 1.02, .09, .8), (.10, 1.02, -.02, .90, .7)],
                   nicks={"b": [(.34, 18, 26)], "t": [(.6603, 15, 20)]},
                   marks=[("tide", -.01, .32, 250, .8), ("thumb", .50, .975, 58, .5)]),
    "gates": dict(old=.12, pulp=.6, rough=1.8, slant=10, tint=(1., 1., 1.), fold=1.5, grime=-30.,
                  creases=[(.74, -.02, .80, .12, .5)], gone={"tl": 58},
                  nicks={"b": [(.5367, 34, 46)], "l": [(.4795, 20, 28)]}, marks=[("drops", .52, .10, 160, .55)]),
    "pairs": dict(old=.22, pulp=.62, rough=1.2, slant=5, tint=(.86, .95, 1.1), dogs={"br": 142},
                  creases=[(.02, .20, .13, -.02, .5)],
                  marks=[("smear", .30, .81, 380, .5), ("thumb", .975, .60, 62, .7), ("rust", .335, .036, 70, .5)]),
    "carbon": dict(old=.55, pulp=.8, rough=1.4, slant=5, marks=[("tide", 1.0, .98, 300, .6), ("thumb", .035, .88, 60, .6)]),
    "booth": dict(old=.25, pulp=.7, rough=1.4, slant=5, marks=[("drops", .12, .94, 200, .7), ("thumb", .97, .06, 60, .5)]),
    "sol": dict(old=.30, pulp=.7, rough=1.4, slant=5, marks=[("smear", .95, .60, 200, .6), ("thumb", .03, .10, 60, .6)]),
    # In the door pocket of a county truck since August.
    "crossings": dict(old=.10, pulp=.6, rough=.7, slant=5, tint=(.8, .95, 1.12), fold=1.35, grime=30.,
                      creases=[(-.02, .10, .06, -.02, .8), (.95, 1.02, 1.02, .93, .7)],
                      nicks={"b": [(.3367, 20, 26), (.6647, 14, 16)], "r": [(.75, 16, 18)]},
                      marks=[("cup", .945, .19, 178, .42), ("thumb", .030, .70, 62, .7), ("smear", .15, .975, 420, .5), ("drops", .52, .03, 170, .5)]),
    # The office sent it over folded in a shirt pocket.
    "duty": dict(old=.0, pulp=.55, rough=.35, slant=5, tint=(.8, .95, 1.2), grime=24., fold=1.25,
                 creases=[(-.02, .93, .10, 1.02, .8), (.90, -.02, 1.02, .07, .5)],
                 nicks={"r": [(.5225, 20, 24)], "t": [(.40, 12, 14), (.56, 10, 12)]},
                 marks=[("cup", .86, .885, 205, .38), ("smear", .34, .97, 420, .6)]),
    "timecard": dict(old=.0, pulp=.5, rough=.12, slant=2, tint=(.8, .95, 1.12), grime=22.,
                     marks=[("thumb", .90, .955, 62, .9), ("thumb", .085, .93, 56, .6), ("smear", .55, .985, 260, .5)]),
}
for _twin, _of in (("carbon_named", "carbon"), ("sol_late", "sol"), ("timecard_late", "timecard"),
                   ("directory_town", "directory")):
    LIVES[_twin] = LIVES[_of]


def save(pixels, left, path):
    """A palette keeps the sheet small. The last entry is nothing at all. It has
    the tone of the edge, because a small picture of the sheet mixes the two."""
    flat = Image.fromarray(pixels).quantize(colors=220, dither=Image.Dither.NONE)
    index = np.asarray(flat).copy()
    palette = flat.getpalette()[:660]
    gone = left < .5
    rim = ~gone & (gaussian_filter(left, 3.) < .97)
    edge = pixels[rim].mean(0) if rim.any() else np.array(VOID)
    palette += [0]*(765-len(palette))+[int(c) for c in edge]
    index[gone] = 255
    out = Image.fromarray(index, "P")
    out.putpalette(palette)
    out.save(path, optimize=True, transparency=255)
