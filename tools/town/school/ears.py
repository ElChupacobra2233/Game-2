#!/usr/bin/env python3
"""Owen in the low cupboard, on his knees with his back to whoever looks in and his head down on his chest. Twice, the
same boy in the same jacket: as he waits for whoever talked to him, his arms folded under him, and behind the door
that was broken, with both hands over his ears.

	/tmp/venv/bin/python tools/town/school/ears.py [waits] [ears] [--quick]

The cloth is hung by tools/town/people. What plastic does and hung cloth does not is added here: it hangs from the
shoulders and does not cling (stroked), has ridges from under his arms down to the hem (folded), falls over the boots
(over), its sleeves end where the hands were laid (drawn), the hood gives way under them (dented), seams (bands).

Writes game/town/people/crouched_owen.glb and game/town/school/owen_ears.glb. The cloth takes a minute the first time,
after that it is kept in build/people. --quick hangs a coarser one and writes NAME_bare.glb, to be looked at and
thrown away. place.gd puts both up.

The hands come from child_hand.py. A palm on an ear with the fingers round the back of the head has its thumb
below, towards the nape, and the little finger above.
"""
import sys
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parents[3]
sys.path[:0] = [str(ROOT/"tools/town"/n) for n in ("people", "school")] + [str(ROOT/"tools/storm/figure")]
import bodies, cast, clothes, finish, flesh, make
from bodies import cones, joints, unit
from finish import Part, join, slab
from flesh import ball, blend, cone


def fewer(v, f, share):
    """as flesh.fewer(), for whoever has no Blender"""
    import fast_simplification as fs
    v, f = fs.simplify(v.astype('f4'), f.astype('i4'), target_count=max(8, int(len(f) * share)))
    return v.astype(float), f.astype(int)


try: import bpy
except ImportError: flesh.fewer = fewer
SKIN = (.532, .390, .328)
RED = np.array([.278, .088, .076])         # of the plastic; the drops on it are people/raincoat.webp
MUD = np.array([.120, .094, .064])
DENIM = (.046, .074, .134)
DEEP = .46              # of the cupboard


ANKLE, SHAFT = np.array([0, .040, -.018]), .150


def boot(size, up=(0, 1, 0), tint=(.026, .040, .034), sole=(.150, .128, .096), most=1400):
    """a child's rubber boot, the ankle over the origin and the toes along +z. A heel, and bars across the
    sole inside a flat rim. The shaft goes along up and is open above, with a band round its edge"""
    up = np.asarray(up, float); top = ANKLE + up * SHAFT
    def d(q):
        u = q / size
        x, y, z = np.moveaxis(u, -1, 0)
        w = u / [1.10, 1, 1]
        flat = np.minimum(ball(w, (0, .012, .088), (.049, 9., .098)), ball(w, (0, .012, -.012), (.037, 9., .072)))
        arch = np.clip((z + .004) / .004, 0, 1) * np.clip((.040 - z) / .004, 0, 1)          # hollow between heel and ball
        cut = np.clip((np.abs(((z + .35 * np.abs(x)) / .0165) % 1. - .5) - .30) / .07, 0, 1) * np.clip((-flat - .0065) / .0015, 0, 1)
        low = .0040 * np.maximum(cut * (1 - arch), 0) + .0085 * arch
        base = np.maximum(np.maximum(flat, y - .019), low - y)
        e = blend(ball(w, (0, .024, .100), (.045, .045, .082)), ball(w, (0, .032, .020), (.038, .050, .085)), .025)
        e = blend(e, ball(w, (0, .034, -.045), (.034, .045, .037)), .02)
        e = blend(e, cone(u, ANKLE, top, .043, .057), .03)
        e = np.minimum(e, cone(u, top - up * .014, top + up * .02, .0600, .0600))
        e = np.maximum(e, (u - top) @ up)
        return np.minimum(np.maximum(e, .012 - y), base) * size
    lo, hi = np.minimum([-.075, -.004, -.10], top - .06) * size, np.maximum([.075, .10, .20], top + .06) * size
    q = make.shape(d, lo, hi, .0026, .9, tint, most=most)
    k = np.clip((.0205 * size - q.p[:, 1]) / (.0015 * size), 0, 1)[:, None]
    q.tint = q.tint * (1 - k) + np.asarray(sole) * k
    q.tint = q.tint * (1 - .45 * k * np.clip((q.p[:, 1:2] - .0012 * size) / (.0022 * size), 0, 1) * (q.p[:, 1:2] < .0085 * size))        # dirt between the bars
    low = (k[:, 0] > .5)[q.f].all(1)
    return part_of(q, ~low), part_of(q, low)


def part_of(q, keep):
    """only these triangles of it"""
    use, inv = np.unique(q.f[keep], return_inverse=True)
    return Part(q.p[use], inv.reshape(-1, 3), q.n[use], q.uv[use], q.tint[use])


def jeans(how, shafts, coat, most=900):
    """wet jeans, hung on him as the jacket is, stuffed into his boots and under his coat. shafts: middle, way and
    width of their edges"""
    c = clothes.worn('owen', 'owen_' + how, 'slacks', steps=18, pad=.010, B=4e-5); x, legs = c['x'].copy(), c['panel'].astype(str)
    out = np.zeros(len(x))
    for side, (top, up, r) in shafts.items():
        own = np.char.endswith(legs, side); q = x[own] - top; along = q @ up; off = q - along[:, None] * up; far = np.linalg.norm(off, axis=1)
        most_ = r * .90 + np.maximum(along, 0) * .40 + np.maximum(along - .06, 0) * 1.8
        x[own] = top + along[:, None] * up + off * np.minimum(1, most_ / np.maximum(far, 1e-9))[:, None]; out[own] = along
    from scipy.spatial import cKDTree
    far, i = cKDTree(coat.p).query(x); over = ((x - coat.p[i]) * coat.n[i]).sum(1)
    hem = np.zeros(len(coat.p), bool); hem[np.concatenate(finish.borders(coat.f))] = True
    x -= coat.n[i] * np.where((far < .045) & ~hem[i], np.maximum(over + .005, 0), 0)[:, None]
    keep = out[c['f']].max(1) > -.012
    q = make.welded(dict(c, x=x, f=c['f'][keep]), most, DENIM, 0.); q.dirt = .5
    return q


def round_each(t, many):
    """the edges of the cloth in both directions, and what leads each point to the middle of those round it"""
    e = np.unique(np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1), axis=0); e = np.concatenate([e, e[:, ::-1]])
    n = np.bincount(e[:, 0], minlength=many).astype(float)[:, None]
    def way(q):
        s = np.zeros_like(q); np.add.at(s, e[:, 0], q[e[:, 1]])
        return s / n - q
    return e, way


def stroked(q, t, n, c, times=46):
    """Where he bends, hung cloth bunches up in round knobs down his sides and clings to him, as wool would. Plastic does
    not: the knobs are stroked flat here, the hollow over his waist is filled, for a raincoat hangs from the shoulders,
    and folded() lays its hard ridges over the place"""
    from glb import normals
    soft = lambda t: (lambda t: t * t * (3 - 2 * t))(np.clip(t, 0, 1))
    m = c['panel'].astype(str) == 'back'; u, v = np.abs(c['uv'][m, 0]), c['uv'][m, 1]; w = np.zeros(len(q))
    w[c['part'][m]] = soft((u - .055) / .045) * soft((v - .10) / .05) * soft((.485 - v) / .04)
    way = round_each(t, len(q))[1]; q = q.copy()
    for _ in range(times): q += way(q) * w[:, None] * .6
    o = normals(q, t); o = o * np.sign((o * n).sum()); i = c['part'][m]; at = c['uv'][m]
    from scipy.interpolate import LinearNDInterpolator as Between, NearestNDInterpolator as Nearest, RegularGridInterpolator
    a, b = np.linspace(-.28, .28, 57), np.linspace(.06, .50, 45); g = np.stack(np.meshgrid(b, a, indexing='ij')[::-1], -1)
    def grid(x): y = Between(at, x)(g); hole = np.isnan(y[..., 0]); y[hole] = Nearest(at, x)(g[hole]); return y
    x, o = grid(q[i]), unit(grid(o[i])); y = x.copy()             # thread by thread from the shoulders to the hem, u across and v down
    for _ in range(900): y[1:-1] += o[1:-1] * np.maximum((((y[:-2] + y[2:]) / 2 - y[1:-1]) * o[1:-1]).sum(-1), 0)[..., None]
    d = (y - x) * soft((.280 - np.abs(a)) / .07)[None, :, None]
    for _ in range(3): d[:, 1:-1] = (d[:, :-2] + 2 * d[:, 1:-1] + d[:, 2:]) / 4
    q[i] += RegularGridInterpolator((b, a), d, bounds_error=False, fill_value=0.)(at[:, ::-1])
    print('stands off his waist by', np.linalg.norm(d, axis=-1).max().round(3))
    return q


def folded(q, n, c, ears):
    """The coat is half as wide again as he is, and plastic does not lie smooth. From under his arms long ridges run
    down to his hips, steepest where the arms are up, and at the hem what is too much of it stands in flutes. Drawn on
    the cut pieces, u across and v down. Gives the points and how deep in a fold each one lies"""
    from scipy.spatial import cKDTree
    rng = np.random.default_rng(5 if ears else 12); part, panel, uv = c['part'], c['panel'].astype(str), c['uv']
    up = np.zeros(len(q)); soft = lambda t: (lambda t: t * t * (3 - 2 * t))(np.clip(t, 0, 1))
    def ridge(w, at, turn, long, high, wide):
        a = np.radians(turn); way = np.array([np.sin(a), np.cos(a)]); r = w - at; t = r @ way / long
        s = r @ [way[1], -way[0]] - rng.uniform(-.10, .10) * long * np.clip(t, 0, 1) ** 2; k = wide * (.62 + .9 * np.clip(t, 0, 1))
        return high * soft(t / .20) * (1 - soft((t - .52) / .48)) * (np.exp(-np.abs(s / k) ** (1.6 if ears else 1.35)) - .5 * np.exp(-(s / (2.3 * k)) ** 2))
    for name in ('back', 'front_l', 'front_r'):
        m = panel == name; w = uv[m]; h = np.zeros(len(w)); low = w[:, 1].max()
        if name == 'back':
            fan = ((-3., .26, .0085, .012), (13., .28, .0100, .012), (29., .25, .0095, .011), (47., .22, .0085, .010), (66., .17, .0070, .010)) if ears else ((-2., .27, .0085, .011), (15., .28, .0100, .012), (31., .25, .0095, .011), (49., .21, .0080, .010))
            for s in (1, -1):
                for turn, long, high, wide in fan:
                    h += ridge(w, np.array([s * .205, .215] if ears else [s * .150, .185]) + rng.normal(0, .006, 2), -s * (turn + rng.normal(0, 3.)), long * rng.uniform(.88, 1.12), high * rng.uniform(.8, 1.2), wide)
                h += ridge(w, np.array([s * .085, .10]), s * rng.uniform(2, 9), .26, .0080 if ears else .0070, .011)
        at = w[:, 0].min() + .045                   # and between the seams the flutes
        while at < w[:, 0].max() - .035:
            k = rng.uniform(.013, .021); s = w[:, 0] - at - (w[:, 1] - low) * rng.uniform(-.12, .12)
            h += (.0115 if ears else .0110) * rng.uniform(.7, 1.25) * soft((w[:, 1] - low + .20) / .20) * (np.exp(-(s / k) ** 2) - .55 * np.exp(-(s / (2.2 * k)) ** 2))
            at += k * rng.uniform(3.6, 4.8)
        h *= soft((w[:, 0].max() - w[:, 0]) / .022) * soft((w[:, 0] - w[:, 0].min()) / .022)
        h += .010 * soft((w[:, 1] - low + .085) / .085)          # stiff as it is, the hem stands off
        up[part[m]] = np.where(np.abs(h) > np.abs(up[part[m]]), h, up[part[m]])
    i = cKDTree(q).query(q, 24)[1]; m = unit(n[i].mean(1))
    return q + m * up[:, None], np.clip(-up / .0042, 0, 1)


def over(q, t, n, boots):
    """the hem falls over the shafts, they do not come through it: out of the boots by the shortest way that is not
    into the coat, and stroked smooth in between"""
    from child_hand import Surface
    from scipy.spatial import cKDTree
    e, way = round_each(t, len(q))
    q = q.copy(); was = q.copy(); m = unit(n[cKDTree(q).query(q, 16)[1]].mean(1)); hulls = [Surface(b.p, b.n, .006) for b in boots]
    def out(times):
        for s in hulls:
            near = np.flatnonzero((s.t.query(q)[0] < .060) & (m[:, 2] < .35))          # not what hangs before his knees
            for _ in range(times):
                d = s.far(q[near]); g = s.out(q[near]); on = (g * m[near]).sum(1, keepdims=True)
                q[near] += np.where(on > -.25, unit(g + .5 * m[near]), m[near]) * np.clip(.0052 - d, 0, .006)[:, None]
    out(8); w = np.clip(np.linalg.norm(q - was, axis=1) / .006, 0, 1)
    for _ in range(8): a = np.zeros(len(q)); np.maximum.at(a, e[:, 0], w[e[:, 1]]); w = np.maximum(w, a * .84)
    for _ in range(9):
        out(8)
        for _ in range(9): q += way(q) * w[:, None] * .5
    out(14); far = np.linalg.norm(q - was, axis=1)
    print('over the boots', int((far > .0005).sum()), 'points, at most', far.max().round(3))
    return q


def drawn(q, c, side, h, back=.135, wide=.050, high=.031):
    """The hand lies where the approved one was laid, and the end of the sleeve has to go there as well: its last hand's
    breadth is bent to the wrist and stands open round it, a soft oval. Gives the points and the line down the sleeve"""
    d, out, little = h['frame']; at = h['p'][h['x'] < -34.].mean(0); soft = lambda t: t * t * (3 - 2 * t)
    m = c['panel'].astype(str) == 'sleeve_' + side; u, v = c['uv'].T; part = c['part']; top = v[m].max(); i = np.flatnonzero(m & (v > top - back)); t = (v[i] - top + back) / back
    ring = lambda far: q[part[m & (np.abs(v - top + back - far) < .006)]]
    first = ring(0.); a0 = first.mean(0); way0 = unit(ring(.02).mean(0) - a0); goal = at + out * .012 - d * .004; way1 = unit(d + way0 * .35); far = np.linalg.norm(goal - a0)
    k = np.linspace(0, 1, 28)[:, None]
    line = (2 * k ** 3 - 3 * k ** 2 + 1) * a0 + (k ** 3 - 2 * k ** 2 + k) * way0 * far + (3 * k ** 2 - 2 * k ** 3) * goal + (k ** 3 - k ** 2) * way1 * far * 1.1
    ahead = unit(np.gradient(line, axis=0)); a, b = np.zeros_like(line), np.zeros_like(line); x, y = little, out
    for n in range(27, -1, -1): x = unit(x - ahead[n] * (x @ ahead[n])); y = y - ahead[n] * (y @ ahead[n]); y = unit(y - x * (y @ x)); a[n], b[n] = x, y
    round_ = 2 * np.pi * (u - u[m].min()) / np.ptp(u[m]); near = np.flatnonzero(m & (np.abs(v - top + back) < .006)); r = q[part[near]] - a0
    big = [np.abs(r @ a[0]).max(), np.abs(r @ b[0]).max()]; oval = lambda w, s, f, n, size: a[n] * (np.cos(s * w + f) * size[0])[:, None] + b[n] * (np.sin(s * w + f) * size[1])[:, None]
    s, f = min(((s, f) for s in (1, -1) for f in np.linspace(0, 2 * np.pi, 73)), key=lambda z: ((oval(round_[near], *z, np.zeros(len(near), int), big) - r) ** 2).sum())
    n = np.clip((t * 27).round().astype(int), 0, 27); size = [big[0] + (wide - big[0]) * soft(t), big[1] + (high - big[1]) * soft(t)]
    mid = np.stack([np.interp(t, k[:, 0], line[:, z]) for z in range(3)], 1); goal = mid + oval(round_[i], s, f, n, size); w = soft(np.clip(t / .5, 0, 1))[:, None]
    q = q.copy(); was = q[part[i]]; q[part[i]] = was * (1 - w) + goal * w
    print('sleeve', side, 'bent to the wrist, at most', np.linalg.norm(q[part[i]] - was, axis=1).max().round(3), 'long', far.round(3))
    return q, line


def bands(q, n, c, name, wide, high, tint, step=3):
    """seams welded flat, or a hem that is turned over: a band round the borders of these panels, a little higher than the
    plastic and with an edge that catches the light"""
    m = c['panel'].astype(str); out = []
    for row in finish.borders(c['f'][(m[c['f']] == name).all(1)]):
        r = c['part'][np.array(row[:-1:step] + row[-1:])]
        if len(r) < 6: continue
        p, o = q[r], n[r]; d = unit(np.gradient(p, axis=0)); b = unit(np.cross(o, d))
        ring = np.stack([p - b * wide * .5 - o * .0006, p - b * wide * .40 + o * high, p + b * wide * .40 + o * high, p + b * wide * .5 - o * .0006], 1)
        g = np.arange(len(r) * 4).reshape(-1, 4); f = np.concatenate([np.concatenate([np.stack([g[:-1, k], g[1:, k], g[1:, k + 1]], -1), np.stack([g[:-1, k], g[1:, k + 1], g[:-1, k + 1]], -1)]) for k in range(3)])
        x = ring.reshape(-1, 3); w = np.stack([unit(o * .5 - b), unit(o - b * .25), unit(o + b * .25), unit(o * .5 + b)], 1).reshape(-1, 3)
        a = x[f]
        if (np.cross(a[:, 1] - a[:, 0], a[:, 2] - a[:, 0]) * w[f].mean(1)).sum() < 0: f = f[:, ::-1]
        out.append(Part(x, f, w, np.repeat(c['uv'][np.array(row[:-1:step] + row[-1:])], 4, 0), tint))
    return join(*out)


def lining(q, n, c, name, deep=.10):
    """the inside of a sleeve, as far as one sees into it: no light gets there"""
    m = c['panel'].astype(str) == name; v = c['uv'][:, 1]; f = c['f'][(m & (v > v[m].max() - deep))[c['f']].all(1)]
    x = (q - n * .0022)[c['part']]
    p = make.welded(dict(c, x=x, f=f[:, ::-1]), 190, RED * .5, 0.)
    from scipy.spatial import cKDTree
    far = cKDTree(q[c['part'][m & (v > v[m].max() - .004)]]).query(p.p)[0]
    p.tint = p.tint * np.clip(1. - far / .055, .06, 1.)[:, None]
    return p


def forearm(h, line):
    """from the end of the approved hand on into the sleeve"""
    d, u, w = h['frame']; end = h['p'][h['x'] < -34.]; at = end.mean(0); r = end - at; a, b = np.abs(r @ u).max() * .97, np.abs(r @ w).max() * .97
    run = np.concatenate([[at + d * .004, at - d * .010], line[[22, 18, 14]]]); ahead = -unit(np.gradient(run, axis=0)); rows = []; x, y = u, w; o = np.linspace(0, 2 * np.pi, 14, endpoint=False)
    for k in range(len(run)):
        x = unit(x - ahead[k] * (x @ ahead[k])); y = y - ahead[k] * (y @ ahead[k]); y = unit(y - x * (y @ x))
        rows.append(run[k] + (np.cos(o)[:, None] * x * a + np.sin(o)[:, None] * y * b) * (1 + .05 * k))
    x = np.array(rows).reshape(-1, 3); g = np.arange(len(x)).reshape(-1, 14); g = np.c_[g, g[:, :1]]
    f = np.concatenate([np.stack([g[:-1, :-1], g[1:, :-1], g[1:, 1:]], -1).reshape(-1, 3), np.stack([g[:-1, :-1], g[1:, 1:], g[:-1, 1:]], -1).reshape(-1, 3)])
    o = unit((np.array(rows) - np.array(rows).mean(1, keepdims=True)).reshape(-1, 3)); t = x[f]
    if (np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]) * o[f].mean(1)).sum() < 0: f = f[:, ::-1]
    return Part(x, f, o, None, SKIN)


def dented(q, n, hands):
    """the hood gives way under palms and fingers, and what has to go somewhere stands up round them"""
    from child_hand import Surface
    q = q.copy()
    for h in hands:
        near = np.flatnonzero(np.linalg.norm(q - h['p'].mean(0), axis=1) < .11)
        s = Surface(h['p'][::3], h['n'][::3], .004)
        far, d = s.far(q[near]), s.t.query(q[near])[0]
        q[near] -= n[near] * np.where(d < .014, np.clip(.0006 - far, 0., .013), 0.)[:, None]
        at = h['p'][(h['x'] > 10.) & (h['x'] < 60.)].mean(0); r = q[near] - at; e1 = unit(np.cross(n[near].mean(0), [0, 1, .1])); e2 = np.cross(n[near].mean(0), e1)
        a = np.arctan2(r @ e2, r @ e1); star = np.maximum(np.cos(a * 7 + 1.3 * np.sin(a * 2 + 1)), -.3)
        q[near] += n[near] * (np.exp(-((d - .015) / .009) ** 2) * (.0016 + .0022 * star) * (d > .0065))[:, None]
    return q


def eased(q, t, n, seam, bent):
    """under his arms the cloth is drawn into a point where sleeve and back are sewn together, so deep that it
    looks like a hole. It is let out there. And in a sleeve that is bent double the folds run into each other
    and look like cracks: they are stroked flat round the elbow"""
    drawn = round_each(t, len(q))[1]
    def stroke(q, at, wide, times):
        far = np.linalg.norm(q - at, axis=1); w = np.exp(-(far / wide) ** 2)[:, None] * (far < wide * 2.7)[:, None]
        for _ in range(times): q += drawn(q) * w * .6
    deep = (drawn(q) * n).sum(1); q = q.copy()
    for at in bent: stroke(q, at, .046, 45)
    for side in seam:
        if deep[side].max() < .003: continue
        at = q[side[np.argmax(deep[side])]].copy(); stroke(q, at, .026, 60)
        print('let out under the arm at', at.round(3), 'as deep as', deep[side].max().round(4))
    return q


def edges(q):
    """the open edges of the sewn thing, not of its panels"""
    _, first = np.unique((q.p / 1e-5).round().astype(np.int64), axis=0, return_inverse=True)
    one = np.zeros(first.max() + 1, int); one[first.ravel()] = np.arange(len(q.p))
    return [r for r in finish.borders(one[first.ravel()][q.f]) if len(r) > 12]


def worn(q):
    """not one red all over: rubbed and washed out in patches, and the hem has been in the water"""
    finish.soiled(q, .45)
    a = flesh.noise(q.p, .085, 3); b = flesh.noise(q.p, .030, 5)
    a, b = (a - a.mean()) / a.std(), (b - b.mean()) / b.std()
    q.tint = np.asarray(q.tint, float) * np.clip(1. + .060 * a + .040 * b, .72, 1.20)[:, None]
    from scipy.spatial import cKDTree
    hem = np.concatenate([r for r in edges(q) if q.p[r, 1].mean() < .30])
    far = cKDTree(q.p[hem]).query(q.p)[0]
    low = np.clip((.105 + .034 * a + .020 * b - far) / .060, 0, 1)[:, None]
    q.tint = q.tint * (1. - .62 * low) + MUD * (.22 * low)


def shown(h, hood, most=1300):
    """what can be seen of a hand: not what lies in the cloth, and not what is far up the sleeve"""
    from scipy.spatial import cKDTree
    keep = (hood.far(h['p']) > -.0012) & (h['x'] > -52.)
    f = h['f'][keep[h['f']].any(1)]
    use, inv = np.unique(f, return_inverse=True)
    v, g = flesh.fewer(h['p'][use], inv.reshape(-1, 3), most / len(f))
    i = use[cKDTree(h['p'][use]).query(v)[1]]
    red, nail = h['red'][i, None], h['nail'][i, None]
    c = np.asarray(SKIN) * (1 - red * [.0, .20, .20]) * (1 + nail * [.08, .14, .15])
    return Part(v, g, h['n'][i], np.zeros((len(v), 2)), c)


def owen(how, quick):
    from child_hand import Surface, lay
    from glb import normals
    b, p, _ = getattr(cast, 'owen_' + how)(); j, f = joints(b, p); things = []; ears = how == 'ears'
    c = clothes.worn('owen', 'owen_' + how, 'oilskin', **dict(clothes.JACKET, **(dict(sizes=clothes.JACKET['sizes'][:2]) if quick else {})))
    q = np.zeros((c['part'].max() + 1, 3)); q[c['part']] = c['x']; t = c['part'][c['f']]; n = normals(q, t)
    hood = np.unique(t[np.char.startswith(c['panel'][c['f']][:, 0].astype(str), 'hood')])
    if ((q[hood] - j['atlas'] - f['head'] @ np.array([0, .08, 0.])) * n[hood]).sum() < 0: n = -n
    size = b.k * 1.16; shafts = {}; boots, soles = [], []
    for side in 'lr':
        toe, down = unit(np.asarray(p['toe_' + side], float)), unit(np.asarray(p['sole_' + side], float)); toe = unit(toe - down * (toe @ down))
        way, at = np.stack([np.cross(-down, toe), -down, toe], 1), j['ankle_' + side] + down * .062 * size
        up = unit((j['knee_' + side] - at) @ way / size - ANKLE)            # the shaft goes with the shin, not with the sole
        s = [q_.turned(way, at) for q_ in boot(size, up)]; lift = min(q_.p[:, 1].min() for q_ in s)
        for part, all_ in zip(s, (boots, soles)): part.p[:, 1] -= lift; all_.append(part)
        shafts[side] = at + way @ (ANKLE + up * SHAFT) * size - [0, lift, 0], way @ up, .057 * size
    hands = lay(q, n, hood, j, f) if ears else []
    on = {}
    for i, a in zip(c['part'], c['panel'].astype(str)): on.setdefault(i, set()).add(a)
    q = eased(q, t, n, [np.array([i for i, a in on.items() if {'back', 'sleeve_' + side} <= a and q[i, 1] < j['atlas'][1] - .07]) for side in 'lr'], [j['elbow_' + side] for side in 'lr'] if ears else [])
    if not ears: q = stroked(q, t, n, c)
    q, deep = folded(q, n, c, ears); q = over(q, t, n, boots)
    lines = []
    for side, h in zip('lr', hands): q, a = drawn(q, c, side, h); lines.append(a)
    q = dented(q, n, hands); m = normals(q, t); n = m * np.sign((m * n).sum())
    c = dict(c, x=q[c['part']])
    coat = cloth = make.welded(c, 6100, RED, 0.); worn(coat)
    from scipy.spatial import cKDTree
    coat.tint = coat.tint * (1 - .36 * deep[cKDTree(q).query(coat.p)[1]])[:, None]           # little light finds its way into a fold
    coat = join(coat, *finish.rim(coat, .0016, 3, .96, rows=edges(coat)))
    r = j['ribs'] + f['ribs'] @ np.array([0, .02, -.10]) * b.k
    coat.breath = np.exp(-(((coat.p - r) / .15) ** 2).sum(1))[:, None] * (f['ribs'] @ np.array([0, .25, -1.])) * (.0040 if ears else .0065)		# Holding his ears he breathes flat.
    seams = [bands(q, n, c, 'hood_m', .0075, .0011, RED), bands(q, n, c, 'back', .0070, .0010, RED)]
    for s in seams: s.tint = cloth.tint[cKDTree(cloth.p).query(s.p)[1]] * .96
    things.append(('Jacket', 'raincoat', join(coat, *seams, *([lining(q, n, c, 'sleeve_' + side) for side in 'lr'] if ears else []))))
    things += [('Boots', 'rubber', join(*boots)), ('Soles', 'sole', join(*soles)), ('Trousers', 'denim', jeans(how, shafts, cloth))]
    d, lo, hi = make.neck_and_face(b, p); things.append(('Dark', 'skin', make.shape(lambda q: d(q) + .012, lo, hi, .020, .5, (.04, .032, .032))))
    under = Surface(q[hood], n[hood])
    if hands: things.append(('Hands', 'skin', join(*[shown(h, under) for h in hands], *[forearm(h, a) for h, a in zip(hands, lines)])))
    q = np.concatenate([t[2].p for t in things]); lo, hi = q.min(0), q.max(0); flat = min(1., DEEP / (hi[2] - lo[2]))
    for _, _, q in things:
        q.p = (q.p - [(lo[0] + hi[0]) / 2, min(lo[1], 0), (lo[2] + hi[2]) / 2]) * [1, 1, flat]; q.n = unit(q.n / [1, 1, flat]); q.breath = q.breath * [1, 1, flat]
    print('size', (hi - lo).round(3), 'made flatter', round(flat, 3))
    things.append(('Contact', 'contact', make.contact([t[2] for t in things], grow=.14, cell=.055)))
    print({n[0]: len(n[2].f) for n in things}, sum(len(n[2].f) for n in things))
    finish.OUT = ROOT/"game/town"/("school" if ears else "people")
    finish.write(('owen_ears' if ears else 'crouched_owen') + ('_bare' if quick else ''), things, ground=slab((0, -.05, 0), (.31, .05, .30)))


if __name__ == "__main__":
    for name in [a for a in sys.argv[1:] if a in ('waits', 'ears')] or ('waits', 'ears'): owen(name, '--quick' in sys.argv)
