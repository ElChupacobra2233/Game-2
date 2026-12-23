"""A hanging coat put in order by hand, as somebody does in passing: the fronts pushed in between the sleeves, the
collar opened, an arm turned, the whole coat turned on its hook. Rubbered cotton also keeps the folds of the winters it
spent packed in a locker. They are pressed in along lines of the pattern and become the shape it has at rest."""
import numpy as np
from scipy.interpolate import LinearNDInterpolator, NearestNDInterpolator, interp1d
from scipy.ndimage import gaussian_filter1d, median_filter
from scipy.sparse import coo_matrix
from scipy.spatial import cKDTree
import cut
import tidy
import wear
from drop import HOOK, WALLS, bent
GRAIN = (dict(thick=.0034, margin=.007, substeps=17, every=2, vmax=.9), dict(thick=.0029, margin=.0025, substeps=26,
        every=2, vmax=.6), dict(thick=.0024, margin=.0011, substeps=34, every=4, vmax=.35))
# The sleeves lay flat: two hard edges, and between them ridges and furrows from being stuffed. Line in the pattern,
# radians, positive outwards.
PACKED = {
    'sleeve_l': [([(.155, .06), (.165, .285)], 2.3), ([(-.085, .05), (-.090, .285)], 2.3),
                 ([(.045, .03), (.050, .18), (.060, .285)], .8), ([(.000, .10), (.006, .28)], -.55),
                 ([(-.036, .12), (-.040, .28)], .35), ([(.118, .39), (.108, .55), (.100, .67)], 2.4),
                 ([(-.098, .38), (-.104, .55), (-.090, .67)], 2.4), ([(.066, .38), (.052, .55), (.047, .65)], .85),
                 ([(.020, .39), (.008, .64)], -1.0), ([(-.030, .37), (-.036, .64)], .75)],
    'sleeve_r': [([(.160, .05), (.172, .30), (.148, .67)], 2.4), ([(-.050, .05), (-.054, .30), (-.050, .67)], 2.4),
                 ([(.092, .25), (.080, .45), (.066, .66)], .9), ([(.125, .30), (.112, .60)], -.6),
                 ([(.034, .30), (.016, .62)], -.5)]}
# Folds of the amber coat: line, height, half width. The lettering on the right arm lies on calm cloth.
FOLDS = {
    'sleeve_l': [([(.045, .00), (.048, .15), (.074, .315)], .014, .017), ([(.098, .05), (.118, .30)], -.012, .018),
                 ([(.004, .03), (.008, .17), (.022, .31)], -.013, .017), ([(-.038, .07), (-.030, .30)], .008, .016),
                 ([(.092, .352), (.064, .47), (.056, .645)], .013, .014), ([(.050, .356), (.022, .50), (.018, .630)],
                 -.015, .015), ([(.004, .362), (-.016, .50), (-.014, .610)], .012, .013),
                 ([(-.050, .38), (-.060, .625)], -.011, .015), ([(.120, .362), (.082, .44)], -.007, .012),
                 ([(-.02, .345), (-.085, .47)], .007, .012)],
    'sleeve_r': [([(.088, .235), (.082, .45), (.070, .650)], .013, .015), ([(.130, .20), (.124, .60)], -.013, .016),
                 ([(.046, .24), (.030, .45), (.028, .625)], -.013, .016), ([(.002, .26), (-.012, .640)], .010, .015),
                 ([(.120, .33), (.040, .39)], .006, .012), ([(.030, .30), (.085, .40)], -.005, .012),
                 ([(.062, .02), (.058, .23)], .0035, .020), ([(.012, .05), (.008, .24)], -.0035, .020)]}
# A collar that hangs from one point falls in flutes, and a back that nobody fills in long folds.
FLUTES = {
    'leaf': [([(.045, -.100), (.026, .000)], .0075, .012), ([(.105, -.100), (.078, .004)], -.0080, .013),
             ([(.165, -.100), (.128, .006)], .0085, .013), ([(.225, -.100), (.180, .006)], -.0070, .012),
             ([(-.045, -.100), (-.026, .000)], -.0070, .012), ([(-.110, -.100), (-.082, .004)], .0085, .014),
             ([(-.175, -.100), (-.138, .006)], -.0080, .012), ([(-.235, -.100), (-.190, .006)], .0070, .012)],
    'back': [([(.040, .05), (.052, .45), (.058, .84)], .015, .015), ([(.100, .06), (.128, .45), (.138, .84)], -.014, .017),
             ([(.170, .08), (.205, .45), (.222, .84)], .015, .015), ([(.235, .12), (.268, .45), (.290, .84)], -.013, .017),
             ([(-.020, .05), (-.026, .45), (-.030, .84)], -.013, .017), ([(-.085, .06), (-.105, .45), (-.115, .84)], .015,
             .015), ([(-.150, .08), (-.180, .45), (-.196, .84)], -.013, .017), ([(-.215, .10), (-.250, .45), (-.272, .84)],
             .014, .015)]}
# Folds of any arm, by where they lie across the side that shows (-1 to 1): first the upper arm, then the forearm.
ARM = ([(.05, .014, .017), (.52, -.012, .017), (-.45, -.013, .017), (-.85, .006, .014)],
       [(.46, .012, .014), (.02, -.015, .015), (-.40, .012, .014), (-.80, -.009, .014)])
SEEN = np.array([.79, -.61])


def smooth(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def normals(x, F):
    p = x[F]
    n = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    a = np.linalg.norm(n, axis=1)
    return n / np.maximum(a, 1e-12)[:, None], a * .5


def packed(C, ang, much=1.):
    """rest angles with the hard edges of a sleeve that lay flat"""
    c, H, wide = C.c, C.H, .75 * C.h
    ang = ang.copy()
    for name, lines in PACKED.items():
        g = np.full(c.n, -1)
        m = np.flatnonzero(c.pn == name)
        g[c.part[m]] = m
        # the underarm seam has two places in the pattern: it is left alone
        g[c.part[c.edges[(name, 'underb_' + name[-1])]]] = -1
        q = g[H]
        ok = np.flatnonzero((q >= 0).all(1))
        P = c.uv[q[ok]]
        e = P[:, 1] - P[:, 0]
        e /= np.linalg.norm(e, axis=1)[:, None]
        n = np.stack([-e[:, 1], e[:, 0]], 1)
        # from the middle of one face to the middle of the other
        far = (np.abs(((P[:, 2] - P[:, 0]) * n).sum(1)) + np.abs(((P[:, 3] - P[:, 0]) * n).sum(1))) / 3
        u, v = (.5 * (P[:, 0] + P[:, 1])).T
        for line, turn in lines:
            line = np.array(line)
            lv = np.linspace(0, .7, 141)
            slope = np.interp(v, lv, np.gradient(np.interp(lv, line[:, 1], line[:, 0]), .005))
            t = np.stack([np.ones_like(slope), -slope], 1) / np.sqrt(1 + slope * slope)[:, None]
            o = (u - np.interp(v, line[:, 1], line[:, 0])) * t[:, 0]
            end = np.clip(np.minimum(v - line[0, 1], line[-1, 1] - v) / .05 + .5, 0, 1)
            k = turn * np.exp(-.5 * (o / wide) ** 2) / (wide * np.sqrt(2 * np.pi)) * end
            ang[ok] += wear.SIGN * much * k * (t * n).sum(1) ** 2 * far
    return ang


def pressed(C, x, folds, much=1., cap=.0042):
    """folds pushed out of the cloth along their lines, steep on both sides and round on top"""
    c = C.c
    n, a = normals(x, c.face)
    N = np.zeros_like(x)
    for k in range(3):
        np.add.at(N, c.face[:, k], n * a[:, None])
    N /= np.linalg.norm(N, axis=1)[:, None]
    d = np.zeros(c.n)
    for name, lines in folds.items():
        m = np.flatnonzero(c.pn == name)
        q = c.uv[m]
        h = np.zeros(len(m))
        for k, (line, high, wide) in enumerate(lines):
            line = np.array(line)
            u = np.interp(np.clip(q[:, 1], line[0, 1], line[-1, 1]), line[:, 1], line[:, 0]) + .0035 * wear.noise(q, .06, 900 + k)
            run = line[-1, 1] - line[0, 1]
            slope = (line[-1, 0] - line[0, 0]) / run
            o = (q[:, 0] - u) / np.sqrt(1 + slope * slope)
            t = (q[:, 1] - line[0, 1]) / run
            e = smooth(np.minimum(t + .10, 1.10 - t) / .28) * (.82 + .30 * wear.noise(np.c_[q[:, 1], 0 * q[:, 1] + k], .09, 950 + k))
            h += high * np.exp(-1.15 * (np.sqrt(o * o + cap * cap) - cap) / wide) * e
        old = d[c.part[m]]
        d[c.part[m]] = np.where(np.abs(h) > np.abs(old), h, old)
    return x + N * (d * much)[:, None]


def across(C, x, side):
    """the strip of a sleeve that shows from the walkway: height on the pattern, its middle, half its width"""
    c = C.c
    m = c.pn == 'sleeve_' + side
    u, v = c.uv[m].T
    p = x[c.part[m]][:, [0, 2]] @ np.array([-SEEN[1], SEEN[0]])
    lv = np.linspace(.03, cut.SLEEVE - .03, 30)
    o = []
    for q in lv:
        g = np.abs(v - q) < .016
        o.append([np.median(u[g][p[g] < np.quantile(p[g], .06)]), np.median(u[g][p[g] > np.quantile(p[g], .94)])])
    a, b = gaussian_filter1d(median_filter(np.array(o), (7, 1)), 3, axis=0).T
    return lv, .5 * (a + b), .5 * (b - a)


def stuffed(C, x, seed, side):
    """folds for one arm as it hangs now"""
    r = np.random.default_rng(seed)
    lv, mid, half = across(C, x, side)
    lines = []
    for arm, (a, b) in zip(ARM, ((.02, .31), (.365, .645))):
        for s, high, wide in arm:
            s = s + r.uniform(-.09, .09)
            e = s * r.uniform(.75, 1.1) + r.uniform(-.08, .08)
            v = np.linspace(a + r.uniform(0, .05), b - r.uniform(0, .06), 5)
            u = np.interp(v, lv, mid) + np.interp(v, lv, half) * np.linspace(s, e, 5)
            lines.append((np.c_[u, v], high * r.uniform(.7, 1.2), wide * r.uniform(.85, 1.2)))
    return {'sleeve_' + side: lines}


class Hands:
    """what is done to one coat, in order"""

    def __init__(s, C, x, level=1):
        s.C, s.x, s.v, s.ang, s.q, s.led, s.tied = C, x, None, C.rest.copy(), GRAIN[level], [], []

    def on(s, *panels):
        c = s.C.c
        return np.isin(np.arange(c.n), c.part[np.isin(c.pn, panels)])[s.C.H].all(1)

    def shape(s, where, much=1.):
        """what it looks like now is how it will rest"""
        s.ang = np.where(where, s.ang * (1 - much) + np.clip(wear.angles(s.x, s.C.H), -2.6, 2.6) * much, s.ang)

    def rest(s, frames, damp=3., **q):
        q = {**s.q, **q, 'led': [*q.get('led', ()), *s.led]}
        s.x, s.v, s.ang = s.C.fall(s.x, s.v, s.ang, frames=frames, damp=damp, quiet=True, **q)

    def calm(s, frames=6):
        s.rest(frames, 25., visc=.1)

    def kept(s, much):
        s.shape(True, much)

    def parted(s, times=3, frames=6):
        """layers that were pushed through each other are eased apart, and settle again"""
        for i in range(times):
            s.x = tidy.untangle(s.C.c, s.x, 10, 1, True, np.ones(s.C.c.n))
            s.v = None
            s.rest(frames, 12.)

    def firm(s, k, *panels):
        s.C.k = np.where(s.on(*(panels or ('sleeve_l', 'sleeve_r'))), s.C.k * k, s.C.k)

    def dry(s, k):
        """less water between the layers holds them together less"""
        s.C.draw = s.C.draw * k

    def packed(s, much, firm):
        s.ang = packed(s.C, bent(s.C, s.x, s.C.rest, (1., 0.), 5.), much)
        s.firm(firm)

    def cuffs(s, firm=30., wide=.052, flat=.35):
        """The ends of the sleeves are double and taped. They stand open, a little flattened by their own weight."""
        c, C = s.C.c, s.C
        for side in 'lr':
            name = 'sleeve_' + side
            m = c.pn == name
            g = np.zeros(c.n, bool)
            g[c.part[m][c.uv[m, 1] > cut.SLEEVE - wide]] = True
            g = g[C.H].all(1)
            round_ = sum(np.linalg.norm(np.diff(c.uv[c.edges[name, k]], axis=0), axis=1).sum() for k in ('cufff_' + side, 'cuffb_' + side)) / (2 * np.pi)
            e = s.x[C.H[g, 1]] - s.x[C.H[g, 0]]
            along = (e[:, 1] / np.linalg.norm(e, axis=1)) ** 2
            s.ang[g] = wear.SIGN * .577 * C.h / round_ * along * (1 - flat) + np.clip(wear.angles(s.x, C.H[g]), -1.2, 1.2) * flat
            C.k = C.k.copy()
            C.k[g] = C.k0[g] * firm

    def folds(s, much, seed=None, side=None):
        s.x = pressed(s.C, s.x, FOLDS if seed is None else stuffed(s.C, s.x, seed, side), much)
        s.v = None
        s.shape(s.on('sleeve_l', 'sleeve_r'))

    def dried(s, arms, collar, body):
        """it has dried as it hangs: every fold of now stays, and gives way less"""
        s.ang = np.clip(wear.angles(s.x, s.C.H), -2.6, 2.6)
        s.C.k = s.C.k0 * np.where(s.on('sleeve_l', 'sleeve_r'), arms, np.where(s.on('leaf', 'collar'), collar, body))

    def fluted(s, much, *panels):
        s.x = pressed(s.C, s.x, {k: FLUTES[k] for k in panels}, much)
        s.v = None
        s.shape(s.on(*panels), .9)

    def ridges(s, side, *places):
        """Folds that run from the shoulder to the cuff: where they lie at both ends across the side that shows (-1 to
        1), height, half width."""
        lv, mid, half = across(s.C, s.x, side)
        v = np.linspace(.035, .655, 9)
        r = np.random.default_rng(int(1000 * abs(places[0][0])) + ord(side))
        lines = []
        for a, b, high, wide in places:
            u = np.interp(v, lv, mid) + np.interp(v, lv, half) * np.linspace(a, b, len(v)) + .002 * np.cumsum(r.normal(size=len(v)))
            lines.append((np.c_[u, v], high, wide))
        s.x = pressed(s.C, s.x, {'sleeve_' + side: lines})
        s.v = None
        s.shape(s.on('sleeve_' + side))

    def spin(s, deg, step=1.6):
        n = int(abs(deg) / step) + 1
        a = np.radians(deg / n)
        for i in range(n):
            d = s.x - HOOK
            s.x = HOOK + np.stack([d[:, 0] * np.cos(a) + d[:, 2] * np.sin(a), d[:, 1], d[:, 2] * np.cos(a) - d[:, 0] * np.sin(a)], 1)
            s.rest(1, 4.)

    def swing(s, deg, rub=.6, limit=-.585, steps=40):
        """Taken off the wall, turned on its loop and let back. Rubber grips the panelling, so it stays turned, and one
        shoulder stands out into the hall."""
        a, d = np.radians(deg), s.x - HOOK
        s.x = HOOK + np.stack([d[:, 0] * np.cos(a) + d[:, 2] * np.sin(a), d[:, 1], d[:, 2] * np.cos(a) - d[:, 0] * np.sin(a)], 1)
        s.v = None
        s.q = {**s.q, 'wall_friction': rub, 'limit': limit}
        deep = min(s.x[:, 0].min() - WALLS['wall'], 0.)
        for i in range(steps):
            t = 1 - (i + 1) / steps
            s.rest(2, 6., **{k: v + deep * t for k, v in WALLS.items()})
        s.rest(30)
        s.calm(8)

    def arm(s, side, deg, a=.18, b=.50, step=1.06):
        """a forearm turned about its own middle line, faster than which cloth would slip through cloth"""
        c = s.C.c
        m = c.pn == 'sleeve_' + side
        v, p = c.uv[m, 1], c.part[m]
        lv = np.linspace(0, cut.SLEEVE, 47)
        n = int(abs(deg) / step) + 1
        t = np.radians(deg / n) * smooth((v - a) / (b - a))
        for i in range(n):
            mid = interp1d(lv, [s.x[p][np.abs(v - q) < .02].mean(0) for q in lv], axis=0, fill_value='extrapolate')(v)
            d = s.x[p] - mid
            s.x = s.x.copy()
            s.x[p, 0] = mid[:, 0] + d[:, 0] * np.cos(t) + d[:, 2] * np.sin(t)
            s.x[p, 2] = mid[:, 2] + d[:, 2] * np.cos(t) - d[:, 0] * np.sin(t)
            s.rest(1, 4.)

    def edges(s, way, low, high, steps):
        """the front edges led along a way, given from the hook: out into the hall, then towards the door"""
        c = s.C.c
        e = np.unique(np.concatenate([c.part[c.edges[('front_' + k, 'edge_' + k)]] for k in 'lr']))
        e = e[(s.x[e, 1] > low) & (s.x[e, 1] < high)]
        way = np.array(way) + HOOK[[0, 2]]
        for i in range(steps):
            w = interp1d(np.arange(len(way)), way, axis=0)(max((i + 1) / steps * len(way) - 1, 0))
            s.rest(1, 4., led=[(e[k:k + 1], np.array([w[0], s.x[p, 1], w[1]]), .012) for k, p in enumerate(e)])

    def leaf(s, side, turn, firm):
        """how far the collar leaf stands off its stand, towards the front"""
        c, C = s.C.c, s.C
        e = c.edges[('collar', 'cfold')]
        p = np.sort(np.stack([c.part[e[:-1]], c.part[e[1:]]], 1), 1)
        at = dict(zip(map(tuple, p), .5 * (c.uv[e[:-1], 0] + c.uv[e[1:], 0])))
        j, u = np.array([(k, at[q]) for k, q in enumerate(map(tuple, np.sort(C.H[:, :2], 1))) if q in at]).T
        j, w = j.astype(int), smooth((u * (1 if side == 'l' else -1) - .05) / .08)
        s.ang[j] = s.ang[j] * (1 - w) - wear.SIGN * turn * w
        C.k = C.k.copy()
        C.k[j] *= 1 + (firm - 1) * w
        s.firm(1 + .4 * (firm - 1), 'leaf')

    def corner(s, side, lift=None, frames=10, reach=.15, off=.008):
        """The point of a leaf has dried where it is now, or where fingers bend it to: three places near it stay there."""
        c, P = s.C.c, dict(cut.panels()['leaf'])
        end, out = P['lend_' + side], P['lout']
        end, out = (end, out[::-1]) if side == 'r' else (end[::-1], out)
        if lift is not None:
            m = np.flatnonzero(c.pn == 'leaf')
            w = smooth(1 - np.linalg.norm(c.uv[m] - end[0], axis=1) / reach)
            m, w = m[w > .12][::2], w[w > .12][::2]
            p, at = c.part[m], s.x[c.part[m]].copy()
            for i in range(frames):
                way = at + np.outer(w, lift) * smooth((i + 1) / frames)
                s.rest(1, 4., led=[(p[k:k + 1], way[k], .002) for k in range(len(p))])
            s.shape(s.on('leaf'))
        p = s.C.points('leaf', [end[0], end.mean(0), out[np.searchsorted(cut.arc(out), .08)]])
        s.led = s.led + [(p[k:k + 1], s.x[p[k]].copy(), off) for k in range(3)]

    def under(s, side, low, high, lift=45., turn=172., back=9., frames=(14, 40, 16), round_=.0035):
        """The point of a leaf turned in under it, along a line from its front end to its outer edge (distance along the
        fold from the middle of the neck, distance from the fold)."""
        c = s.C.c
        m = np.flatnonzero(c.pn == 'leaf')
        q, a = c.uv[m], 1 if side == 'l' else -1
        u = np.arctan2(q[:, 0], cut.BOW - q[:, 1]) * cut.BOW * a
        d = np.hypot(q[:, 0], cut.BOW - q[:, 1]) - cut.BOW
        g = u > .04
        m, u, d = m[g], u[g], d[g]
        p, at = c.part[m], s.x[c.part[m]].copy()
        low, high = np.array(low), np.array(high)
        k = (high - low) / np.linalg.norm(high - low)
        k = np.array([k[1], -k[0]])
        o = (np.c_[u, d] - low) @ k
        # the leaf as it hangs: where each place of it is, and which way is out
        line = np.linspace(0, u.max(), 40)
        flat = lambda r: np.c_[a * (cut.BOW + r) * np.sin(line / cut.BOW), cut.BOW - (cut.BOW + r) * np.cos(line / cut.BOW)]
        fold = gaussian_filter1d(s.x[s.C.points('leaf', flat(0.))], 2, axis=0, mode='nearest')
        mid = gaussian_filter1d(s.x[s.C.points('leaf', flat(.06))], 2, axis=0, mode='nearest')
        seam = s.x[s.C.points('collar', np.c_[a * line, 0 * line])]
        t = np.gradient(fold, axis=0)
        t /= np.linalg.norm(t, axis=1)[:, None]
        out = np.cross(t, mid - fold)
        out /= np.linalg.norm(out, axis=1)[:, None]
        way = np.sign((((mid + fold) / 2 - seam) * out)[10:].sum())
        of = lambda f, v: interp1d(line, f, axis=0, bounds_error=False, fill_value='extrapolate')(v)
        place = LinearNDInterpolator(np.c_[u, d], at)
        near = NearestNDInterpolator(np.c_[u, d], at)
        led = np.flatnonzero((o > -.025) | (np.arange(len(m)) % 2 == 0))
        for i in range(sum(frames)):
            up, over, down = (smooth((i + 1 - a) / b) for a, b in zip(np.r_[0, np.cumsum(frames)], frames))
            rise = np.radians(lift * up + (back - lift) * down)
            bend = max(np.radians(turn) * over, 1e-3)
            e = np.clip(o, 0, None)
            r = np.minimum(e / round_, bend)
            along = round_ * np.sin(r) + (e - round_ * r) * np.cos(r)
            deep = round_ * (1 - np.cos(r)) + (e - round_ * r) * np.sin(r)
            v = np.c_[u, d] + (np.where(o > 0, along - o, 0))[:, None] * k
            x = place(v)
            x = np.where(np.isfinite(x), x, near(v)) - of(out, v[:, 0]) * way * deep[:, None]
            h, w = of(fold, v[:, 0]), of(t, v[:, 0]) * way
            w /= np.linalg.norm(w, axis=1)[:, None]
            f = (rise * smooth((v[:, 0] - .04) / (line[-1] - .04)))[:, None]
            y = x - h
            x = h + y * np.cos(f) + np.cross(w, y) * np.sin(f) + w * (w * y).sum(1, keepdims=True) * (1 - np.cos(f))
            s.rest(1, 4., led=[(p[j:j + 1], x[j], .002) for j in led])
        s.shape(s.on('leaf'))

    def shut(s, frames=14, up=.05, low=.285, apart=.007):
        """The snap at the throat is closed. From there up to the hook the stand rises off the neck on both sides, and
        its two folds lie against each other."""
        u = np.linspace(up, low, 11)
        fold = lambda k: s.C.points('leaf', np.c_[cut.BOW * np.sin(k / cut.BOW), cut.BOW - cut.BOW * np.cos(k / cut.BOW)])
        neck = lambda k: s.C.points('collar', np.c_[k, 0 * k])
        p, seam = np.stack([fold(-u), fold(u)]), np.stack([neck(-u), neck(u)])
        at = s.x[p].copy()
        # the way out of the neck, across the gap and across the line of the hook
        gap = at[1] - at[0]
        run = np.gradient(at.mean(0), axis=0)
        out = np.cross(run, gap)
        out *= np.sign(-out[:, 2:]) / np.linalg.norm(out, axis=1)[:, None]
        gap /= np.linalg.norm(gap, axis=1)[:, None]
        mid = s.x[seam].mean(0) + out * (cut.STAND - .002)
        to = np.stack([mid - gap * apart / 2, mid + gap * apart / 2])
        w = smooth((u - up) / .10)[None, :, None]
        to = at + (to - at) * w
        for i in range(frames):
            q = at + (to - at) * smooth((i + 1) / frames)
            s.rest(1, 4., led=[(p[k, j:j + 1], q[k, j], .003) for k in range(2) for j in range(len(u)) if w[0, j] > .02])
        s.tied = s.tied + [(p[:, -1], apart), (seam[:, -1], .010)]
        s.tie()
        s.shape(s.on('collar'))

    def snapped(s, frames=16, low=.105, high=.80, rows=9):
        """the front closed, one edge against the other"""
        v = np.linspace(low, high, rows)
        l, r = (s.C.points('front_' + k, np.c_[0 * v, v]) for k in 'lr')
        a, b = s.x[l].copy(), s.x[r].copy()
        mid, off = (a + b) / 2, np.array([.0022, 0, 0])
        for i in range(frames):
            k = smooth((i + 1) / frames)
            s.rest(1, 4., led=[(p[j:j + 1], q[j] + (mid[j] + o - q[j]) * k, .003) for p, q, o in ((l, a, -off), (r, b, off)) for j in range(rows)])
        s.tied = s.tied + [(np.array(q), .0045) for q in zip(l, r)]
        s.tie()
        s.shape(s.on('front_l', 'front_r'), .6)

    def lapped(s, by=.013, lift=.016, frames=(10, 14, 12), low=.03, high=.285):
        """from the throat up to the hook one fold of the stand is laid over the other, and stays there"""
        u = np.linspace(low, high, 12)
        fold = lambda k: s.C.points('leaf', np.c_[cut.BOW * np.sin(k / cut.BOW), cut.BOW - cut.BOW * np.cos(k / cut.BOW)])
        p = np.stack([fold(-u), fold(u)])
        at = s.x[p].copy()
        gap = (at[1] - at[0]) * [1, 0, 1]
        gap = (gap / np.linalg.norm(gap, axis=1)[:, None]).mean(0)
        gap /= np.linalg.norm(gap)
        out = np.cross(gap, [0, 1., 0])
        out *= np.sign(-out[2])
        mid, w = at.mean(0), smooth((u - low + .015) / .06)[:, None]
        for i in range(sum(frames)):
            up, over, down = (smooth((i + 1 - a) / b) for a, b in zip(np.r_[0, np.cumsum(frames)], frames))
            to = (at[0] * (1 - over * w) + (mid + gap * by) * over * w + out * (lift * (up - down) + .005 * down) * w,
                  at[1] * (1 - over * w) + (mid - gap * by) * over * w - out * (.004 * up) * w)
            s.rest(1, 4., led=[(p[k, j:j + 1], q[j], .003) for k, q in enumerate(to) for j in range(len(u))])
        s.shape(s.on('collar'))
        s.shape(s.on('leaf'), .8)
        s.led = s.led + [(p[k, j:j + 1], q[j].copy(), .004) for k, q in enumerate(to) for j in range(1, len(u), 2)]

    def tie(s):
        """what a snap holds together stays together in every grain of the cloth"""
        q, l, k = s.C.tacks
        s.C.tacks = (np.r_[q, np.stack([a for a, _ in s.tied])], np.r_[l, [d for _, d in s.tied]],
                np.r_[k, np.full(len(s.tied), 2e-6)])

    def elbow(s, side, mid, at, deep, out, sag, back, way, half=.075, up=.095, hold=3., gap=.003):
        """an arm that dried bent: the cloth above hangs out over the forearm, and a deep crease under it"""
        c, C = s.C.c, s.C
        old = C.tacks
        C.stick(C.tuck(side, deep, at, mid, gap=gap), .03)
        C.tacks = tuple(np.concatenate(k) for k in zip(old, C.tacks))
        m = c.pn == 'sleeve_' + side
        u, v = c.uv[m].T
        w = smooth(1 - np.abs((u - mid) / half) ** 1.8)
        d = deep * (1 - np.clip(np.abs(u - mid) / .105, 0, 1))
        a, b = at - .45 * d, at + .55 * d
        e = np.where(v > a, np.clip((at - v) / np.maximum(at - a, 1e-6), 0, 1), 1 - smooth((a - v) / up))
        low = np.clip((v - at) / np.maximum(b - at, 1e-6), 0, 1) * np.clip(1 - (v - b) / .05, 0, 1)
        way = np.array([way[0], 0., way[1]])
        o = (w * (out * e - back * low))[:, None] * way - (e ** 2 * w * sag)[:, None] * [0, 1., 0]
        y = np.zeros_like(s.x)
        np.add.at(y, c.part[m], o)
        s.x = s.x + y / np.maximum(np.bincount(c.part[m], minlength=c.n), 1)[:, None]
        s.v = None
        g = np.zeros(c.n, bool)
        g[c.part[m][(np.abs(v - at) < .10) & (np.abs(u - mid) < .12)]] = True
        g = g[C.H].all(1)
        s.shape(g)
        C.k = np.where(g, C.k * hold, C.k)

    def against(s, panels, by, high, low, frames=16, off=.010):
        """the outer edge of a shoulder or an arm pressed to the damp wall, where it stays"""
        c = s.C.c
        p = np.unique(c.part[np.isin(c.pn, panels)])
        reach, y = s.x[p] @ np.array([-.93, 0., -.36]), s.x[p, 1]
        k, w = [], []
        for q in np.arange(low, high, .012):
            g = np.flatnonzero(np.abs(y - q) < .007)
            if len(g):
                k.append(p[g[np.argmax(reach[g])]])
                w.append(smooth((high - q) / .07) * smooth((q - low) / .09))
        k, w = np.array(k), np.array(w)[:, None]
        x = s.x[k].copy()
        for i in range(frames):
            to = x + w * by * smooth((i + 1) / frames)
            s.rest(1, 4., led=[(k[j:j + 1], to[j], .002) for j in range(len(k))])
        near = cKDTree(to).query(s.x)[0] < .07
        s.shape(near[s.C.H].any(1) & s.on(*panels))
        s.led = s.led + [(k[j:j + 1], to[j].copy(), off) for j in np.flatnonzero(w[:, 0] > .9)[::5]]

    def slide(s, other, start, end, steps):
        """a neighbour pushed along the rail against it"""
        x, F = other
        for i in range(steps):
            s.C.neighbours([(x + [0, 0, start + (end - start) * (i + 1) / steps], F)])
            s.rest(1, 4.)


def linked(n, e):
    A = coo_matrix((np.ones(2 * len(e)), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (n, n)).tocsr()
    return A, np.maximum(np.asarray(A.sum(1)).ravel(), 1)


def free(c):
    """the free edges of the cloth"""
    e = np.sort(np.concatenate([c.face[:, [0, 1]], c.face[:, [1, 2]], c.face[:, [2, 0]]]), 1)
    k, n = np.unique(e[:, 0].astype(np.int64) * c.n + e[:, 1], return_counts=True)
    return np.stack([k[n == 1] // c.n, k[n == 1] % c.n], 1)


def eased(c, x, times=10):
    """the zigzag of coarse triangles goes; free edges are eased along themselves only"""
    b = free(c)
    (A, d), (Q, q) = linked(c.n, c.edge), linked(c.n, b)
    on = np.zeros(c.n, bool)
    on[b.ravel()] = True
    for _ in range(times):
        for l in (.5, -.52):
            x = x + l * np.where(on[:, None], (Q @ x) / q[:, None] - x, (A @ x) / d[:, None] - x)
    return x, on, A, d


def gathered(c, x, keep=.13, rounds=70, soft=3, rate=.2):
    """Rubbered cotton bends in ridges with planes between them: normals spread through the cloth, but not across a fold
    that turns more than `keep` from face to face, and the points follow."""
    x, on, A, d = eased(c, x)
    F, w = c.face, on.astype(float)
    for _ in range(4):
        w = np.maximum(w, (A @ w) / d)
    hold = 1 - np.clip(w * 1.6, 0, 1)
    e = np.sort(np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1)
    k = e[:, 0].astype(np.int64) * c.n + e[:, 1]
    f = np.tile(np.arange(len(F)), 3)
    o = np.argsort(k, kind='stable')
    k, f = k[o], f[o]
    m = k[1:] == k[:-1]
    i, j, k = f[:-1][m], f[1:][m], k[:-1][m]
    L = np.linalg.norm(x[k // c.n] - x[k % c.n], axis=1)
    L = L / L.mean()
    P = coo_matrix((np.r_[L, L], (np.r_[i, j], np.r_[j, i])), (len(F), len(F))).tocsr()
    q = np.asarray(P.sum(1)).ravel()[:, None]
    n, a = normals(x, F)
    for _ in range(rounds):
        # a fold is judged on slightly smoothed normals, so that no single face makes one
        s = n
        for _ in range(soft):
            s = s + .5 * ((P @ s) / q - s)
        s = s / np.linalg.norm(s, axis=1)[:, None]
        g = (n[j] - n[i]) * (L * np.exp(-((s[i] - s[j]) ** 2).sum(1) / keep ** 2) * rate * 1.5)[:, None]
        y = np.zeros_like(n)
        np.add.at(y, i, g)
        np.add.at(y, j, -g)
        n = n + y
        n /= np.linalg.norm(n, axis=1)[:, None]
    t = np.maximum(sum(np.bincount(F[:, k], a, c.n) for k in range(3)), 1e-12)
    for _ in range(40):
        mid = x[F].mean(1)
        y = np.zeros_like(x)
        for k in range(3):
            np.add.at(y, F[:, k], (a * ((mid - x[F[:, k]]) * n).sum(1))[:, None] * n)
        x = x + y / t[:, None] * hold[:, None]
    return x


def finest(h, frames=14, crumple=.8, firm=2.5, collar=4., tuck=.09, gap=.003, near=(), **new):
    """half the grain: the bending gathers into ridges, the small creases come back, and it falls on a little"""
    C, x = h.C.finer(h.x, **new)
    if near:
        C.neighbours(near)
    f = Hands(C, gathered(C.c, x), 2)
    f.led = h.led
    f.q = {**f.q, **{k: h.q[k] for k in ('wall_friction', 'limit') if k in h.q}}
    plain = wear.rest(C.c, C.H, 1e-6, C.made['wseed'], fold=C.made['fold'])
    f.ang = np.clip(wear.angles(f.x, C.H), -2.7, 2.7) + crumple * (C.rest - plain)
    C.k = C.k0 * np.where(f.on('sleeve_l', 'sleeve_r'), firm, np.where(f.on('leaf', 'collar'), collar, 1.3))
    C.stick(C.tuck('l', tuck, gap=gap), .03)
    if h.tied:
        f.tied = h.tied
        f.tie()
    f.rest(5, 20., visc=.2)
    f.rest(frames)
    f.dry(.2)
    f.calm()
    return f
