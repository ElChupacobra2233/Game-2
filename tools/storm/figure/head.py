"""The head of the relief dispatcher: a tired woman near fifty, her hair pinned up, a headset over it.

Written the way game/world/relief.gd turns it: the origin is where the neck lets go, y is up,
the face looks along -z and her right ear is at +x.
"""
import numpy as np

import flesh
import model
from body import unit
from flesh import ball, blend, carve, chain, cone, spin
from model import BLACK, EYE as EYEBALL, FACE, HAIR, LIPS, METAL, VINYL

SKULL = np.array([0, .170, .013])
BUN = np.array([.002, .137, .121])          # the middle of the knot
HEART = np.array([0, .105, .020])           # strands are the meridians of a globe round this point, from the mouth to the knot
AXIS = unit(BUN + [0, 0, -.012] - HEART)
OVER = unit(np.array([0, 1., 0]) - AXIS * AXIS[1])
ASIDE = np.cross(AXIS, OVER)
EYES = ((.0315, .1296, -.0635), (-.0315, .1290, -.0635))
EYE = .0121


def sweep(line, outline, up):
    """a profile drawn along a line, with the edges it has. outline: (across, up) going round"""
    line, q = np.asarray(line, float), np.asarray(outline, float)
    d = unit(np.gradient(line, axis=0))
    x = unit(np.cross(np.broadcast_to(np.asarray(up, float), d.shape), d))
    y = np.cross(d, x)
    P, N, F, k = [], [], [], 0
    for i in range(len(q)):
        a, b = q[i], q[(i + 1) % len(q)]
        e = unit(np.array([(b - a)[1], -(b - a)[0]]))
        if e @ ((a + b) / 2 - q.mean(0)) < 0:
            e = -e
        for c in (a, b):
            P.append(line + x * c[0] + y * c[1]); N.append(x * e[0] + y * e[1])
        m = len(line)
        g = np.arange(2 * m).reshape(2, -1) + k
        F += [np.stack([g[0, :-1], g[0, 1:], g[1, 1:]], 1), np.stack([g[0, :-1], g[1, 1:], g[1, :-1]], 1)]
        k += 2 * m
    P, N, F = np.concatenate(P), np.concatenate(N), np.concatenate(F)
    return P, model.outward(P, F, N), N


def curve(points, k=6):
    """a smooth line through points"""
    from scipy.interpolate import CubicSpline
    q = np.asarray(points, float)
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]
    return CubicSpline(s, q)(np.linspace(0, s[-1], (len(q) - 1) * k + 1))


def both(shape):
    """a part of the right half and its mirror image, laid over each other"""
    def of(p):
        return np.minimum(shape(p), shape(p * [-1, 1, 1]))
    return of


def lids(p, grow=.0017):
    """skin that closes over the eyeballs. Hers are heavy"""
    d = None
    for s, (x, y, z) in zip((1, -1), EYES):
        q = p - np.array([x, y, z])
        k = np.clip(q[..., 0] * s / .0140, -1.2, 1.2)           # + is towards the ear
        arch = np.maximum(1 - k * k, 0) ** .75
        up = q[..., 1] - (.0042 * arch + .0010 * k)
        low = q[..., 1] - (-.0046 * arch + .0010 * k)
        gap = np.maximum(np.maximum(up, -low), q[..., 2] + .004)
        lid = carve(ball(q, (0, 0, 0), (EYE + grow, EYE + grow * .8, EYE + grow)), gap * .8, .0016)
        d = lid if d is None else np.minimum(d, lid)
    return d


def skull(p):
    return ball(p, SKULL, (.0750, .0840, .0915))


def face(p):
    """her skin"""
    p = p + np.stack([.0010 * np.sin(p[..., 1] * 31 + 1.1), .0006 * np.sin(p[..., 0] * 44), 0 * p[..., 0]], -1)       # nobody is the same on both sides
    d = skull(p)
    d = blend(d, ball(p, (0, .1130, -.0170), (.0550, .0740, .0585)), .022)
    d = blend(d, both(lambda q: chain(q, [(.0440, .0830, .0020), (.0310, .0600, -.0330), (.0100, .0440, -.0680)], (.0125, .0125, .0125), .012))(p), .020)
    d = blend(d, ball(p, (0, .0440, -.0735), (.0150, .0120, .0110)), .012)
    d = blend(d, both(lambda q: ball(q, (.0340, .0940, -.0480), (.0250, .0310, .0255)))(p), .020)           # cheeks
    d = blend(d, both(lambda q: chain(q, [(.0600, .1190, -.0060), (.0530, .1160, -.0360), (.0370, .1110, -.0600)], (.0075, .0090, .0100), .010))(p), .018)
    d = blend(d, ball(p, (0, .0740, -.0620), (.0290, .0300, .0265)), .016)
    d = carve(d, both(lambda q: ball(q, (.0830, .1520, -.0440), (.0100, .0270, .0280)))(p), .018)
    d = carve(d, both(lambda q: ball(q, (.0300, .1325, -.0885), (.0165, .0088, .0130)))(p), .012)
    d = blend(d, chain(p, [(-.0420, .1480, -.0585), (-.0270, .1510, -.0695), (-.0085, .1480, -.0755), (.0085, .1480, -.0755), (.0270, .1510, -.0695), (.0420, .1480, -.0585)], (.0035, .0050, .0056, .0056, .0050, .0035), .010), .018)
    # nose
    d = blend(d, ball(p, (0, .1130, -.0730), (.0170, .0240, .0140)), .014)
    d = blend(d, chain(p, [(0, .1450, -.0765), (.0004, .1260, -.0845), (.0008, .1080, -.0930)], (.0056, .0066, .0080), .008), .011)
    d = blend(d, ball(p, (.0008, .1040, -.0955), (.0090, .0082, .0078)), .007)
    d = blend(d, both(lambda q: ball(q, (.0098, .1015, -.0880), (.0064, .0064, .0084)))(p), .006)
    d = carve(d, both(lambda q: ball(q, (.0060, .0955, -.0925), (.0032, .0034, .0056)))(p), .003)
    # what years of nights have done
    d = carve(d, both(lambda q: chain(q, [(.0175, .1000, -.0890), (.0240, .0860, -.0870), (.0285, .0710, -.0790)], (.0014, .0016, .0010), .004))(p), .008)
    d = blend(d, both(lambda q: chain(q, [(.0200, .1190, -.0725), (.0310, .1165, -.0725), (.0420, .1195, -.0650)], (.0030, .0036, .0026), .006))(p), .007)
    d = carve(d, both(lambda q: chain(q, [(.0250, .0600, -.0800), (.0270, .0510, -.0750)], (.0006, .0004), .003))(p), .007)
    # mouth
    d = blend(d, chain(p, [(-.0225, .0690, -.0795), (-.0110, .0722, -.0872), (0, .0716, -.0890), (.0110, .0722, -.0872), (.0225, .0686, -.0795)], (.0014, .0034, .0033, .0034, .0014), .003), .005)
    d = blend(d, chain(p, [(-.0205, .0670, -.0795), (-.0100, .0630, -.0868), (0, .0622, -.0880), (.0100, .0630, -.0868), (.0205, .0668, -.0795)], (.0014, .0040, .0044, .0040, .0014), .003), .005)
    d = carve(d, chain(p, [(-.0245, .0678, -.0800), (-.0120, .0682, -.0898), (0, .0674, -.0918), (.0120, .0682, -.0898), (.0245, .0674, -.0800)], (.0008, .0009, .0009, .0009, .0008), .002), .0025)
    d = carve(d, ball(p, (0, .0830, -.0945), (.0030, .0070, .0036)), .006)
    d = blend(d, lids(p), .0026)
    # ears sit under the cups
    d = blend(d, both(lambda q: ball(q, (.0755, .1130, .0070), (.0050, .0290, .0160), spin([0, 1, 0], -14)))(p), .006)
    d = blend(d, cone(p, (0, .072, .012), (0, .006, .004), .0425, .0400), .026)        # throat, goes down into the neck
    return d


def hairline(p):
    """how far from the edge of her hair, + is hair. A high forehead, bare temples, close at the nape"""
    x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]
    front = y - (.2040 - .26 * np.maximum(x - .018, 0) - 6.5 * np.maximum(x - .046, 0) ** 1.6)
    side = z + .0200 + .10 * (y - .13)                          # in front of the ear
    behind = np.minimum(z - .0190, y - .0490 - .30 * np.maximum(x - .012, 0) + .006 * np.exp(-(x / .010) ** 2))       # behind it and down to the nape
    d = np.maximum(np.minimum(front, side + .05), np.minimum(side, y - .1220))
    return np.maximum(d, behind)


def combed(p):
    """strands by their angle round the way to the knot (0 runs over the crown), and how far from it they are"""
    d = unit(p - HEART)
    return np.arctan2(d @ ASIDE, d @ OVER), np.arccos(np.clip(d @ AXIS, -1, 1))


def along_strand(way, along):
    """the direction those two mean"""
    out = np.multiply.outer(np.cos(way), OVER) + np.multiply.outer(np.sin(way), ASIDE)
    return np.cos(along)[..., None] * AXIS + np.sin(along)[..., None] * out


def locks(way, along, seed=11):
    """height of the comb's furrows, about -1 to 1"""
    rng = np.random.default_rng(seed)
    h = 0
    w = way + .07 * np.sin(2.3 * along + 1.7 * np.sin(way)) + .030 * np.sin(4.1 * along + 3 * way)
    for k, a in ((7, .34), (15, .46), (27, .44), (46, .30)):
        ph = rng.uniform(0, 6.28, 3)
        h = h + a * np.sin(k * w + ph[0] + .8 * np.sin(3 * w + ph[1]) + .5 * np.sin(2.1 * along + ph[2]))
    return h


def hair(p, fine=1.):
    """the cap of hair: fullest over the crown, tight over the ears where the band and the cups press, and hardly more
    than its own colour where it is swept up from the nape"""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    edge = hairline(p)
    way, along = combed(p)
    low = np.clip((.118 - y) / .060, 0, 1); low = low * low * (3 - 2 * low)
    full = .0118 + .0034 * np.exp(-((y - .235) / .03) ** 2)
    full = full * (1 - .66 * low)
    full = full - .0050 * np.exp(-((np.abs(x) - .080) / .018) ** 2) * np.exp(-((y - .125) / .045) ** 2)
    band = np.exp(-((z - .013) / .012) ** 2) * np.clip((y - .20) / .04, 0, 1)
    full = full - .0022 * band
    lift = np.where(edge > 0, full * (1 - np.exp(-np.maximum(edge, 0) / (.009 + .014 * low))), 1.6 * edge)
    near = np.exp(-(along / .50) ** 2)
    d = blend(skull(p), cone(p, (0, .100, .022), (0, .034, .006), .050, .0450), .030)
    return d - lift - .0013 * fine * locks(way, along) * np.clip(edge / .014, 0, 1) * (1 - .6 * near) * (1 - .35 * low)


def mane(ways=88, rows=13):
    """the cap as a grid that runs with the strands, from the hairline to under the knot"""
    w = np.linspace(-np.pi, np.pi, ways + 1)

    def out(way, along, fine=1.):
        d = along_strand(way, along)
        t = np.full(way.shape, .175)
        for _ in range(90):
            t = t - .42 * hair(HEART + d * t[..., None], fine)
        return HEART + d * t[..., None]
    a = np.linspace(.40, 2.75, 150)
    W, A = np.meshgrid(w, a, indexing='ij')
    e = hairline(out(W, A, 0.))
    last = np.array([a[np.flatnonzero((r[1:] < -.0040) & (r[:-1] >= -.0040))[0] + 1] if (r < -.0040).any() else a[-1] for r in e])
    last[-1] = last[0]
    s = np.linspace(0, 1, rows) ** .92
    W = np.repeat(w[:, None], rows, 1)
    A = .20 + (last[:, None] - .20) * s
    q = out(W, A)
    p, f = model.strip(q)
    n = flesh.normal(hair, p, .0008)
    f = model.outward(p, f, n)
    return p, f, n, W.ravel(), A.ravel()


OUT = unit(np.array([0, .10, 1.]))          # the way the knot stands off her head
RIGHT = unit(np.cross([0, 1., 0], OUT))
UP = np.cross(OUT, RIGHT)


def ropes():
    """hair wound round itself and pinned: middle lines and thickness. A ring, the coil that closes it and one strand over both"""
    t = np.linspace(0, 1, 22)

    def coil(w0, turns, r0, r1, h0, h1, thick, oval=1.10):
        w = w0 + 2 * np.pi * turns * t
        r = r0 + (r1 - r0) * t
        c = np.outer(r * np.cos(w) * oval, RIGHT) + np.outer(r * np.sin(w) * .96, UP) + np.outer(h0 + (h1 - h0) * t, OUT)
        return BUN + c, thick
    over = curve([(-.035, .007, -.004), (-.027, .016, .016), (-.009, .017, .0330), (.010, .003, .0360), (.026, -.015, .020), (.032, -.026, -.004)], 4)
    return [coil(2.0, 1.12, .0295, .0245, -.002, .007, (.0068 + .0060 * np.sin(np.pi * np.clip(t * .8 + .15, 0, 1)) ** .6) * (1 + .10 * np.sin(9 * t + 1))),
            coil(2.0 + 2.24 * np.pi, 1.30, .0195, .0030, .0125, .0255, (.0122 - .0010 * t) * (1 + .08 * np.sin(11 * t))),
            (BUN + over @ np.stack([RIGHT, UP, OUT]), .0040 + .0040 * np.sin(np.pi * np.linspace(.06, .94, len(over))) ** .7)]


def wound(p, ropes_):
    """for every rope: how far off it is, how far along it and the angle round it, and its direction there"""
    p = p.reshape(-1, 3)
    D, L, G, T = [], [], [], []
    for c, r in ropes_:
        a, b = c[:-1], c[1:]
        e = b - a
        l = np.linalg.norm(e, axis=1)
        s = np.clip(((p[:, None] - a) * e).sum(-1) / l ** 2, 0, 1)
        q = p[:, None] - a - s[..., None] * e
        d = np.linalg.norm(q, axis=-1) - (r[:-1] + (r[1:] - r[:-1]) * s)
        i = d.argmin(1); k = np.arange(len(p))
        t = unit(e[i])
        x = unit(OUT - t * (t @ OUT)[:, None]); y = np.cross(t, x)
        D.append(d[k, i]); L.append(np.r_[0, np.cumsum(l)][i] + s[k, i] * l[i])
        G.append(np.arctan2((q[k, i] * y).sum(1), (q[k, i] * x).sum(1))); T.append(t)
    return tuple(np.array(v) for v in (D, L, G, T))


KNOT = ropes()          # held for the whole build


def knot(p):
    d, l, g, _ = wound(p, KNOT)
    k = np.arange(3)[:, None]
    d = d - .0008 * np.sin(5 * (g + l * 26) + 2 * k) - .0006 * np.sin(9 * (g + l * 26) + 1.7 * k + 2 * np.sin(l * 90))
    e = blend(blend(d[0], d[1], .0022), d[2], .0016).reshape(p.shape[:-1])
    return blend(e, ball(p, BUN - OUT * .002, (.031, .029, .016)), .004)


PALE, LIP = 'b99a85', '96695e'
DARK, BROWN, GREY = '3c2d22', '4b392a', '7a695c'


def split(shape, lo, hi, step, target, keep):
    """the skin of a shape as far as somebody can see it, in about so many triangles"""
    v, f, _ = flesh.skin(shape, lo, hi, step)
    v, f = model.only(v, f[keep(v[f].mean(1))])
    if len(f) > target:
        v, f = flesh.fewer(v, f, target / len(f))
    return v, f


def comb(v, n):
    """the way hair lies there: towards the knot"""
    d = unit(v - HEART)
    t = AXIS - d * (d @ AXIS)[:, None]
    return unit(t - n * (t * n).sum(1, keepdims=True))


def wisps(rng):
    """hair that will not stay up: middle lines, half widths and which way they lie flat"""
    out = []

    def strand(at, way, length, fall, curl, wide, flat):
        q, p, w = [], np.array(at, float), unit(np.asarray(way, float))
        k = 5
        bend = rng.normal(0, 1, 3)
        for i in range(k):
            q.append(p.copy())
            w = unit(w + np.array([0, -fall, 0]) / k + np.cross(bend, w) * curl / k)
            p = p + w * length / (k - 1)
        out.append((np.array(q), wide * np.linspace(1, .55, k), flat))
    for _ in range(22):             # at the nape
        a = rng.uniform(-1.15, 1.15)
        y = .050 + .012 * abs(a) + rng.uniform(-.004, .014)
        at = np.array([.0470 * np.sin(a), y, .008 + .0480 * np.cos(a)])
        o = unit(np.array([np.sin(a), 0, np.cos(a)]))
        strand(at - o * .002, o * .45 + [0, -.8, 0] + rng.normal(0, .22, 3), rng.uniform(.018, .050), 1.1, rng.uniform(.2, .9), rng.uniform(.0030, .0060), o)
    for s in (1, -1):               # in front of the ears
        for _ in range(6):
            at = np.array([s * .0705, rng.uniform(.150, .176), rng.uniform(-.036, -.022)])
            strand(at, [s * .06, -1, -.12 + rng.normal(0, .12)], rng.uniform(.035, .075), .8, rng.uniform(.2, .8), rng.uniform(.0024, .0046), [s, 0, -.2])
    n = 0
    while n < 46:                   # broken ends all over the crown
        d = unit(rng.normal(0, 1, 3) + [0, .5, .1])
        at = SKULL + d * [.0880, .0985, .1040]
        if hairline(at[None])[0] < .012 or at[1] < .13 or np.linalg.norm(at - BUN) < .045:
            continue
        o = unit(d / [.0750, .0840, .0915])
        t = comb(at[None], o[None])[0]
        strand(at - o * .0035, t + o * rng.uniform(.10, .42) + rng.normal(0, .18, 3), rng.uniform(.020, .050), .25, rng.uniform(.2, 1.0), rng.uniform(.0030, .0065), np.cross(t, o) * rng.uniform(-.7, .7) + o)
        n += 1
    for _ in range(20):             # round the knot
        a = rng.uniform(0, 2 * np.pi)
        o = np.array([np.cos(a), np.sin(a) * .95, .10])
        w = np.array([-np.sin(a), np.cos(a), .15])
        strand(BUN + o * [.034, .031, .1] + [0, 0, .002], w * rng.uniform(.3, 1.) + o * .5 + rng.normal(0, .3, 3), rng.uniform(.014, .036), .5, rng.uniform(.3, 1.4), rng.uniform(.0024, .0050), o + [0, .2, .8])
    return out


def headset(h):
    """steel strip, a padded sleeve on it, two cups in forks and a microphone on a thin neck"""
    z = .013
    arc = lambda a, r=0.: np.stack([(.103 + r) * np.sin(a), .133 + (.141 + r) * np.cos(a), np.full(np.shape(a), z)], -1)
    p, f, n = sweep(arc(np.linspace(-1.42, 1.42, 23)), [(-.0065, 0), (.0065, 0), (.0065, .0011), (-.0065, .0011)], [0, 1, 0])
    h.add(p, f, METAL, '8f9791', .34, .8, n=n)
    a = np.linspace(-1.02, 1.02, 21)
    swell = np.minimum(1, (1.02 - np.abs(a)) / .10) ** .5
    r = np.stack([.0036 + .0024 * swell + .0004 * np.sin(a * 21), .0108 + .0018 * swell], 1)
    p, f, n, t = model.tube(arc(a, .0008), r, 10, up=(0, 0, 1))
    h.add(p, f, VINYL, '1c1f1e', .47, n=n, t=t)
    for s in (1, -1):
        c = np.array([s * .001, .122, z])
        p, f, n = model.lathe([(.0783, .0270), (.0783, .0350), (.0825, .0415), (.0890, .0433), (.0955, .0426), (.0985, .0400)], c, (s, 0, 0), 20, .5)
        h.add(p, f, VINYL, '171a19', .52, n=n)
        p, f, n = model.lathe([(.0980, .0412), (.1010, .0412)], c, (s, 0, 0), 20)
        h.add(p, f, METAL, '7d8580', .36, .8, n=n)
        p, f, n = model.lathe([(.1008, .0405), (.1062, .0400), (.1110, .0372), (.1138, .0318), (.1158, .0290), (.1166, .0258), (.1169, .0)], c, (s, 0, 0), 20, .80)
        h.add(p, f, BLACK, '1a1d1c', .43, n=n)
        for j in range(-2, 3):
            p, f, n = model.block(c + [s * .1170, .0052 * j, 0], (.0008, .0017, .030 - .0032 * abs(j) ** 1.5))
            h.add(p, f, BLACK, '050606', .8, n=n, shade=False)
        w = np.linspace(np.radians(-8), np.radians(188), 12)
        fork = np.stack([np.full(12, s * .1080), .122 + .0462 * np.sin(w), z + .0462 * np.cos(w)], 1)
        p, f, n, t = model.tube(fork, (.0048, .0019), 6, up=(s, 0, 0))
        h.add(p, f, METAL, '6f7772', .38, .75, n=n, t=t)
        for k in (0, -1):
            p, f, n = model.lathe([(-.0030, .0040), (.0022, .0042), (.0030, .0)], fork[k], (s, 0, 0), 8)
            h.add(p, f, METAL, '8c938d', .33, .8, n=n)
        # the slider goes up beside the strip
        p, f, n = model.block((s * .1056, .1830, z), (.0085, .0400, .0170), flesh.spin([0, 0, 1], s * 5.5), .0022)
        h.add(p, f, BLACK, '1b1e1d', .46, n=n)
        p, f, n = model.lathe([(.0, .0040), (.0016, .0036), (.0020, .0)], (s * .1101, .1700, z), (s, 0, 0), 8)
        h.add(p, f, METAL, 'a08a55', .40, .7, n=n)
    # the microphone, on her right
    boom = curve([(.1190, .1170, z), (.1240, .1080, -.0120), (.1140, .0820, -.0640), (.0900, .0660, -.1010), (.0560, .0615, -.1210)], 4)
    p, f, n, t = model.tube(boom, .0017, 6)
    h.add(p, f, METAL, '7a827d', .38, .75, n=n, t=t)
    p, f, n, t = model.tube(boom[:3], .0034, 7)
    h.add(p, f, BLACK, '191c1b', .5, n=n, t=t)
    p, f, n = model.lathe([(-.0030, .0105), (.0030, .0112), (.0050, .0085), (.0052, .0)], (.1175, .1170, z), (1, 0, 0), 14)
    h.add(p, f, BLACK, '1a1d1c', .45, n=n)
    way = unit(np.array([-.60, -.02, -.14]))
    turn = np.stack([way, unit(np.cross([0, 1., 0], way)), unit(np.cross(way, np.cross([0, 1., 0], way)))], 1)
    foam = lambda q: ball(q, (.0440, .0620, -.1220), (.0140, .0098, .0098), turn) + .00035 * flesh.noise(q, .0011, 5)
    h.shape(foam, (.024, .046, -.139), (.064, .078, -.106), .0024, .45, BLACK, '141615', .96)
    # the lead leaves the other cup at the bottom
    p, f, n, t = model.tube([(-.1040, .0830, .0140), (-.1040, .0760, .0150), (-.1040, .0690, .0160)], [.0046, .0042, .0032], 7)
    h.add(p, f, BLACK, '171918', .55, n=n, t=t)


UPPER_LIP = [(-.0225, .0690, -.0795), (-.0110, .0722, -.0872), (0, .0716, -.0890), (.0110, .0722, -.0872), (.0225, .0686, -.0795)]
LOWER_LIP = [(-.0205, .0670, -.0795), (-.0100, .0630, -.0868), (0, .0622, -.0880), (.0100, .0630, -.0868), (.0205, .0668, -.0795)]


def build(face_share=2700, knot_share=1280):
    """the node Head"""
    h = model.Node('Head')
    v, f = split(face, (-.095, .0, -.118), (.095, .262, .110), .0019, face_share, lambda q: (hair(q) > -.0045) & (q[:, 1] > .012))
    n = flesh.normal(face, v, .0008)
    lip = np.minimum(np.abs(chain(v, UPPER_LIP, (.0014, .0034, .0033, .0034, .0014), .003)), np.abs(chain(v, LOWER_LIP, (.0014, .0040, .0044, .0040, .0014), .003)))
    nose = np.exp(-(np.linalg.norm(v - [0, .1000, -.0960], axis=1) / .013) ** 2)
    ear = np.clip((np.abs(v[:, 0]) - .0735) / .003, 0, 1)
    thin = np.clip(.12 + .55 * nose + .85 * ear, 0, 1)
    red = (lip[f].mean(1) < .0010) & (np.abs(v[f].mean(1)[:, 0]) < .0225)
    for m, kind in ((~red, FACE), (red, LIPS)):          # the shader paints them
        q, g, nn, th = model.only(v, f[m], n, thin)
        h.add(q, g, kind, PALE, .52, n=nn, thin=th)
    for e in EYES:
        ev, ef, en = flesh.skin(lambda q: ball(q, e, (EYE,) * 3), np.array(e) - .014, np.array(e) + [.014, .014, .001], .0028)
        ev, ef, en = model.only(ev, ef[ev[ef].mean(1)[:, 2] < e[2] - .0045], en)
        h.add(ev, ef, EYEBALL, '6d6f66', .16, n=en)
        gv, gf, gn = model.lathe([(.0, .0), (.0004, .0013), (.0, .0018)], np.array(e) + [.0014, .0020, -EYE - .0004], (0, .1, -1), 8, 0)
        h.add(gv, gf, METAL, 'cdceae', .22, n=gn, material='Return', shade=False)
    p, f, n, way, along = mane()
    p, f, n, way, along = model.only(p, f[face(p)[f].max(1) > -.0015], n, way, along)
    h.add(p, f, HAIR, DARK, .52, n=n, t=comb(p, n), uv2=np.stack([way * .092, along * .100], 1))
    v, f = split(knot, BUN - [.052, .050, .034], BUN + [.052, .050, .046], .0021, knot_share, lambda q: hair(q, 0.) > -.0030)
    n = flesh.normal(knot, v, .0007)
    d, l, g, t = wound(v, KNOT)
    # one rope to a triangle, or the strands of two would run into each other
    own = d[:, f].sum(-1).argmin(0)
    for i, tint in enumerate((DARK, BROWN, DARK)):
        q, e, nn, ll, gg, tt = model.only(v, f[own == i], n, l[i], g[i], t[i])
        gg, e, q, nn, ll, tt = model.seam_free(gg, e, q, nn, ll, tt)
        h.add(q, e, HAIR, tint, .52, n=nn, t=tt + np.cross(tt, nn) * .26, uv2=np.stack([gg * .0110 + ll * .28 + i * .1, ll], 1))
    rng = np.random.default_rng(1409)
    for i, (c, r, flat) in enumerate(wisps(rng)):
        d = unit(np.gradient(c, axis=0))
        x = np.cross(d, flat); x = unit(x + 1e-6)
        p, f = model.strip(np.stack([c - x * r[:, None], c + x * r[:, None]], 1))
        n = unit(np.cross(np.repeat(x, 2, 0), np.repeat(d, 2, 0)))
        n = np.where((n * np.asarray(flat, float)).sum(1, keepdims=True) < 0, -n, n)
        k = len(c)
        h.add(p, f, HAIR, (BROWN, DARK, GREY)[int(rng.choice(3, p=(.5, .3, .2)))], .5, n=n, t=np.repeat(d, 2, 0), uv2=np.stack([np.tile([.02, .98], k) + i, np.repeat(np.linspace(0, 1, k), 2)], 1), shade=False, material='Strand')
    headset(h)
    return h
