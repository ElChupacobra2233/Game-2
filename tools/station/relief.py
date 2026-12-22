"""The relief dispatcher of CAM 03 and of the lens in the south door: python tools/station/relief.py [--again]

Writes game/world/relief.glb, figure_wool.png and figure_slicker.png. Her cardigan, shirt and trousers are cut and draped
by tools/storm/figure (a drape is kept in build/figures until --again), her head and hands are sculpted there. The slicker
over the back of her chair is Kit's: cut from the pattern of the coats in the hall and dyed from their sheet.

game/world/relief.gd turns the parts from the clock: Spine, Head, Fore and Hand are rigid, the cardigan hangs on
bones that follow them. Everything is in the game's axes: she faces -z, her right is at +x.
"""
import sys
import time
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.interpolate import LinearNDInterpolator, NearestNDInterpolator
from scipy.spatial import cKDTree

HOME = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(HOME / 'tools/storm/figure'))
import finish
import flesh
import head
import model
import seated
import sew
import slung
import uniform
from body import unit
from flesh import ball, blend, cone
from model import BLACK, CLOTH, METAL, SKIN, VINYL
from uniform import ease, turned

WORLD = HOME / 'game/world'
WOOL, SLATE, SHIRT, BRASS = '24383a', '333c41', 'aebbab', '8d7f5c'
PALE = head.PALE
HAND = .90              # a woman's
WAIST = seated.WAIST


def drapes(say, again):
    """cardigan and trousers as they hang, where their panels lie on the sheet, and what of the trousers can be seen"""
    c, x, d, y = uniform.dressed(say, again)
    atlas = uniform.lay_out(('cardigan_', c), ('trousers_', d))
    hips = np.array([0, .60, -.02])                 # under the cardigan the trousers keep close
    s = 1 - .16 * ease(y[:, 1:2], .50, .60) * ease(-y[:, 2:3], -.16, -.06)
    y = np.where(y[:, 1:2] > .48, (y - hips) * np.c_[s, np.ones_like(s), s] + hips, y)
    return c, x, d, y, atlas, d.tri[y[d.part[d.tri]][..., 1].min(1) < .640]


def clothes(say, again):
    c, x, d, y, atlas, seen = drapes(say, again)
    a = uniform.Thin(c, x, 'cardigan_', atlas, 5000)
    b = uniform.Thin(d, y, 'trousers_', atlas, 1300, seen)
    uniform.write(WORLD / 'figure_wool.png', atlas, (a, b))
    return a, b, atlas


def garment(node, g, tint, rough, bone=None):
    """a thinned drape in the game's axes"""
    u = g.use
    node.add(turned(g.x[g.c.part])[u], g.to[g.f], CLOTH, tint, rough, n=turned(g.n)[u], t=turned(g.t)[u], side=g.side, uv2=g.uv[u], bone=None if bone is None else bone[g.c.part][u])


class Surface:
    """where a point of the flat pattern has gone"""

    def __init__(s, g, share):
        s.g, s.share, s.made = g, share, {}

    def __call__(s, panel, uv):
        c = s.g.c
        if panel not in s.made:
            i = np.flatnonzero(c.panel == c.names.index(panel) if isinstance(c.names, list) else c.panel == list(c.names).index(panel))
            q = c.uv[i]
            v = np.c_[s.g.x[c.part[i]], s.g.n[i], s.share[c.part[i]]]
            s.made[panel] = LinearNDInterpolator(q, v), NearestNDInterpolator(q, v)
        a, b = s.made[panel]
        uv = np.atleast_2d(uv)
        v = a(uv)
        v = np.where(np.isnan(v), b(uv), v)
        return v[:, :3], unit(v[:, 3:6]), v[:, 6:]


def trimmings(node, g, share, plain):
    """shoulder tabs and buttons, sewn to the cloth they sit on"""
    at = Surface(g, share)
    m = seated.CARDIGAN
    N, T = np.array([m['neck'], -.018]), np.array([m['tip'], m['drop']])
    along = unit(N - T)
    down = np.array([-along[1], along[0]])
    down = down if down[1] > 0 else -down
    for k, s in (('l', 1), ('r', -1)):
        rows, norms, bones = [], [], []
        for t in np.r_[-.004, np.linspace(.004, .088, 9), .096, .102]:
            w = .0215 - .0040 * t / .10
            w = w * (1 if t < .09 else (.72 if t < .10 else .20))
            line = T + along * t
            for v in np.linspace(-1, 1, 9):
                panel = 'back' if v < 0 else 'front_' + k
                q, n, b = at(panel, (line + down * abs(v) * w) * [s, 1])
                rows.append(q[0]); norms.append(n[0]); bones.append(b[0])
        r = np.array(rows).reshape(-1, 9, 3); n = np.array(norms).reshape(-1, 9, 3); b = np.array(bones).reshape(len(r) * 9, -1)
        off = np.full(r.shape[:2], .0034); off[:, [0, -1]] = .0012; off[[0, -1]] = .0012
        p, f = model.strip(turned(r + n * off[..., None]))
        nn = turned(n.reshape(-1, 3))
        node.add(p, model.outward(p, f, nn), CLOTH, '1f3032', .86, n=unit(finish.normals(p, model.outward(p, f, nn)) + nn), uv2=np.tile(plain, (len(p), 1)), bone=b)
        i = 9 * 9 + 4
        button(node, p[i], nn[i], .0062, b[i])
    for h in seated.BUTTONS:
        q, n, b = at('front_l', (-.004, h))
        button(node, turned(q[0] + n[0] * .0015), turned(n[0]), .0088, b[0])


def button(node, at, n, r, bone=None):
    p, f, nn = model.lathe([(.0, r), (.0024, r * .96), (.0020, r * .60), (.0024, 0)], at, n, 9, .6)
    node.add(p, f, METAL, BRASS, .42, .7, n=nn, bone=None if bone is None else np.tile(bone, (len(p), 1)), shade=False)


# Neck and shirt, about the point she turns on

def neck(node):
    rows = [(.501, .042, .098, .079), (.534, .042, .086, .073), (.551, .044, .073, .068), (.565, .047, .063, .063), (.576, .048, .057, .060), (.586, .050, .0525, .057),
            (.598, .052, .0495, .054), (.608, .053, .0485, .0525), (.618, .054, .0485, .0515), (.628, .055, .0490, .0515), (.638, .056, .0500, .0515), (.649, .057, .0515, .0520), (.662, .058, .0525, .0510), (.678, .057, .0500, .0490)]
    a = np.linspace(0, 2 * np.pi, 36, endpoint=False)
    out = []
    for y, c, rx, rz in rows:       # a from the throat round to the nape
        slim = ease(y, .55, .60)
        rx, rz = rx * (1 - .095 * slim), rz * (1 - .05 * slim)
        u = np.clip((y - .564) / .091, 0, 1)
        phi = np.abs((a + np.pi) % (2 * np.pi) - np.pi)
        tendon = np.exp(-((phi - .31 - 1.44 * u) / .243) ** 2) * np.sin(np.pi * u) ** .67
        ridge = np.exp(-((phi - .02) / .218) ** 2 - ((y - .603) / .016) ** 2)
        groove = np.exp(-((phi - .62 - 1.32 * u) / .241) ** 2) * np.sin(np.pi * u)
        nape = np.exp(-((phi - np.pi) / .30) ** 2) * np.sin(np.pi * u)
        d = .0034 * tendon + .0014 * ridge - .0018 * groove - .0016 * nape
        out.append(np.stack([(rx + d) * np.sin(a), np.full(36, y), -(c + (rz + d) * np.cos(a))], 1))
    p, f = model.strip(out, True)
    n = unit(p - np.repeat([[0, r[0], -r[1]] for r in rows], 36, 0))
    node.add(p, model.outward(p, f, n), SKIN, PALE, .55)


def collar(node, g, plain):
    """a pale shirt collar, turned down over the cardigan and open at the throat"""
    tree = cKDTree(turned(g.x) - WAIST)
    cn = turned(finish.normals(g.x, g.c.face))

    def clear(p, gap):              # it lies on the wool
        d, i = tree.query(p)
        h = ((p - tree.data[i]) * cn[i]).sum(1)
        return p + cn[i] * np.where(d < .035, np.maximum(gap - h, 0), 0)[:, None]
    a = np.linspace(-2.62, 2.62, 37)
    k = np.abs(a) / 2.62
    front = ease(k, .55, 1.)
    fold = np.stack([.0600 * np.sin(a), .6140 - .0565 * k ** 2.4, -.0505 + .0605 * np.cos(a)], 1)
    away = unit(np.stack([np.sin(a), 0 * a, np.cos(a)], 1))
    edge = fold + away * (.0225 + .006 * front)[:, None] + np.stack([.014 * np.sign(a) * front, -.0565 + .0005 * front, -.018 * front], 1)
    rows = [fold + away * [-.0045] + [0, -.026, 0], fold + away * -.0040 + [0, -.012, 0], fold + away * -.0028 + [0, -.003, 0], fold + [0, .0008, 0]]
    for t in (.10, .28, .50, .74, .93, 1.):
        q = fold + (edge - fold) * t + away * (.0052 * np.sin(np.pi * t ** .7))[..., None] if np.ndim(t) else fold + (edge - fold) * t + away * .0052 * np.sin(np.pi * t ** .7)
        rows.append(clear(q, .0034 if t < .95 else .0024))
    rows = np.array(rows)
    rows = rows + .0008 * np.sin(np.arange(37) * 1.7 + 2)[None, :, None] * np.linspace(0, 1, len(rows))[:, None, None]
    p, f = model.strip(rows)
    n = finish.normals(p, f)
    if (n[4 * 37 + 18] @ away[18]) < 0:
        f, n = f[:, ::-1], -n
    node.add(p, f, CLOTH, SHIRT, .78, n=n, uv2=np.tile(plain, (len(p), 1)))


def shirt(node, g, plain):
    """what the opening of the cardigan shows"""
    rows, grip = seated.cones(seated.REST, pad=.010)
    a, b, ra, rb = rows[:, :3], rows[:, 3:6], rows[:, 6], rows[:, 7]
    body = lambda p: np.min([cone(p, a[i], b[i], ra[i], rb[i]) for i in range(len(a) - 6)], 0)
    y, x = np.meshgrid(np.linspace(1.140, .895, 11), np.linspace(-1, 1, 11), indexing='ij')
    x = x * np.interp(y, [.895, 1.10], [.034, .092])
    q = np.stack([x, y, np.full(x.shape, .32)], -1)
    for _ in range(24):
        q[..., 2] -= np.clip(body(q), -.01, .05)
    q[..., 2] += .0025 * np.sin(x * 60 + y * 22) * np.exp(-((y - .93) / .07) ** 2)
    tree, cn = cKDTree(g.x), finish.normals(g.x, g.c.face)
    for _ in range(3):              # always under the wool
        d, i = tree.query(q)
        h = ((q - g.x[i]) * cn[i]).sum(-1)
        q -= cn[i] * np.where(d < .045, np.maximum(h + .0065, 0), 0)[..., None]
    p, f = model.strip(turned(q) - WAIST)
    n = np.tile(turned(np.array([0, .25, 1.])), (len(p), 1))
    f = model.outward(p, f, n)
    n = finish.normals(p, f)
    node.add(p, f, CLOTH, SHIRT, .78, n=n, uv2=np.tile(plain, (len(p), 1)))
    m = n.reshape(11, 11, 3)[:, 5]
    band = np.stack([q[:, 5] + turned(m) * .0016 + [w, 0, 0] for w in (-.0130, 0, .0130)], 1)[1:]
    p, f = model.strip(turned(band) - WAIST)
    node.add(p, model.outward(p, f, np.repeat(m[1:], 3, 0)), CLOTH, SHIRT, .78, uv2=np.tile(plain, (len(p), 1)), shade=False)
    for i in (2, 4, 6):
        o = turned(q[i, 5]) - WAIST + m[i] * .0018
        p, f, nn = model.lathe([(.0, .0050), (.0013, .0048), (.0010, .0)], o, m[i], 8)
        node.add(p, f, METAL, 'd6d3c4', .35, n=nn, shade=False)


def pin(node, g, share, plain):
    """her name on the left breast"""
    p, n, _ = Surface(g, share)('front_l', (.112, .262))
    o, n = turned(p[0]) - WAIST, turned(n[0])
    x = unit(np.cross([0, 1., 0], n)); turn = np.stack([x, np.cross(n, x), n], 1)
    for off, size, tint, rough, metal, r in ((.0032, (.070, .0205, .0030), 'b29a5c', .36, .75, .0010), (.0050, (.0655, .0165, .0012), 'd9d5c2', .42, 0., 0)):
        q, f, nn = model.block(o + n * off, size, turn, r)
        node.add(q, f, METAL, tint, rough, metal, n=nn, shade=False)
    for k in range(9):
        q, f, nn = model.block(o + n * .0058 + turn @ [-.0250 + .0062 * k, .0012, 0], (.0034 + .0008 * np.sin(k * 3.1), .0062, .0004), turn)
        node.add(q, f, BLACK, '1c201f', .7, n=nn, shade=False)


# Forearms and hands. Along -z, the desk is at +x of a forearm and at -y of a hand.

def forearm(name, side, plain, end):
    """a wrist in a shirt cuff that shows a finger's breadth of itself. end: where the wool stops"""
    node = model.Node(name)
    z = np.array([.150, .185, .215, .236, .2510])
    p, f, n, t = model.tube(np.c_[np.zeros((5, 2)), -z], [(.0300, .0330), (.0270, .0305), (.0225, .0275), (.0198, .0258), (.0190, .0250)], 16, up=(0, 1, 0), cap=False)
    p, n = p[:, [1, 0, 2]], n[:, [1, 0, 2]]         # wider across than deep
    p, n = np.c_[p[:, 1], p[:, 0], p[:, 2]], np.c_[n[:, 1], n[:, 0], n[:, 2]]
    node.add(p, model.outward(p, f, n), SKIN, PALE, .55, n=n)
    a = np.linspace(0, np.pi / 2, 5)
    p, f, n = model.lathe(np.c_[.2510 + .0190 * np.sin(a), .0250 * np.cos(a)], (0, 0, 0), (0, 0, -1), 14, 0)
    node.add(p * [.76, 1, 1], f, SKIN, PALE, .55, n=unit(n * [1.3, 1, 1]))
    a = np.linspace(0, 2 * np.pi, 20, endpoint=False)
    rows = []
    for zz, rx, ry in ((end - .050, .0315, .0355), (end - .012, .0347, .0385), (end + .0085, .0357, .0393), (end + .0120, .0353, .0389), (end + .0105, .0330, .0364), (end - .010, .0310, .0340)):
        w = 1 + .025 * np.sin(3 * a + side) + .015 * np.sin(5 * a + 2)
        rows.append(np.stack([rx * w * np.cos(a), ry * w * np.sin(a), np.full(20, -zz)], 1))
    p, f = model.strip(rows, True)
    n = finish.normals(p, f)
    if n[20] @ p[20] < 0:
        f, n = f[:, ::-1], -n
    node.add(p, f, CLOTH, SHIRT, .78, n=n, uv2=np.tile(plain, (len(p), 1)))
    if side < 0:                    # a small watch with the face on the back of the wrist
        ring = np.stack([.0222 * np.cos(a), .0282 * np.sin(a), np.full(20, -(end + .0205))], 1)
        p, f, n, t = model.tube(ring, (.0060, .0011), 6, up=(0, 0, 1), close=True)
        node.add(p, f, VINYL, '2a2019', .55, n=n, t=t)
        o = np.array([-.0225, 0, -(end + .0205)])
        for prof, tint, rough, metal in (([(-.001, .0118), (.0040, .0122), (.0056, .0112), (.0054, .0100)], 'a48f58', .33, .8), ([(.0050, .0102), (.0052, .0)], 'd9d4bd', .25, 0.)):
            p, f, n = model.lathe(prof, o, (-1, 0, 0), 16)
            node.add(p, f, METAL, tint, rough, metal, n=n)
        for w, l in ((.7, .0075), (2.5, .0052)):
            c, s = np.cos(w), np.sin(w)
            q, f, n = model.block(o + [-.0056, .5 * l * s, .5 * l * c], (.0003, l * abs(s) + .0007, l * abs(c) + .0007))
            node.add(q, f, BLACK, '15181a', .5, n=n, shade=False)
    return node


GRIP = {'index': (13, 18, 9, 4), 'middle': (11, 20, 10, 0), 'ring': (13, 22, 11, -4), 'little': (15, 21, 11, -10), 'thumb': dict(out=34, down=7, bend=(9, 14), roll=0)}


def hand(name, side):
    node = model.Node(name)
    shape = flesh.hand(GRIP, slim=.92, cuff=.020)
    to = lambda q: np.stack([q[..., 0] * side, -q[..., 2], q[..., 1]], -1) / HAND        # the game's axes to those of the sculptor
    back = lambda q: np.stack([q[..., 0] * side, q[..., 2], -q[..., 1]], -1) * HAND
    dist = lambda q: shape(to(q)) * HAND
    lo, hi = shape.box
    corner = np.array([[a, b, c] for a in (lo[0], hi[0]) for b in (lo[1], hi[1]) for c in (lo[2], hi[2])])
    q = back(corner)
    v, f, _ = flesh.skin(dist, q.min(0), q.max(0), .0021)
    v, f = flesh.fewer(v, f, 1500 / len(f))
    J = shape.joints
    p = to(v)
    names = list(flesh.ROOT) + ['thumb']
    far = np.stack([np.min([cone(p, J[k][i], J[k][i + 1], 0, 0) for i in range(3)], 0) for k in names], 1)
    who = far.argmin(1)
    finger = np.tile([-1., 0.], (len(v), 1))
    for i, k in enumerate(names[:4]):
        here = who == i
        s = np.zeros(here.sum())
        best = np.full(here.sum(), 9.)
        for j in range(3):          # which bone, and how far along it
            a, b = J[k][j], J[k][j + 1]
            t = (p[here] - a) @ (b - a) / ((b - a) @ (b - a))
            d = np.linalg.norm(p[here] - a - np.clip(t, -.8 if j == 0 else 0, 1.2 if j == 2 else 1)[:, None] * (b - a), axis=1)
            s = np.where(d < best, j + np.clip(t, -.8 if j == 0 else 0, 1.2 if j == 2 else 1), s); best = np.minimum(best, d)
        finger[here] = np.c_[np.full(here.sum(), i), s]
    # one finger to a triangle: between two of them the palm stays where it is
    low = finger[f][..., 1].max(1) < -.3
    n = flesh.normal(dist, v, .0008)
    tips = np.clip((finger[:, 1] - 2.0) / .8, 0, 1) * (who < 4)
    knuckle = np.exp(-(np.abs(finger[:, 1]) / .22) ** 2) * (who < 4)
    thin = np.clip(.10 + .55 * tips + .25 * knuckle + .30 * (who == 4), 0, 1)
    node.add(v, f, SKIN, PALE, .55, n=n, thin=thin, finger=finger)
    if side < 0:                    # a plain ring
        a, b = J['ring'][0], J['ring'][1]
        w = np.linspace(0, 2 * np.pi, 16, endpoint=False)
        d = unit(b - a); x = unit(np.cross(d, [0, 0, 1.])); y = np.cross(x, d)
        r = (flesh.GIRTH['ring'][0] * .92 + .0006)
        ring = a + (b - a) * .46 + np.cos(w)[:, None] * x * r + np.sin(w)[:, None] * y * r
        p, f, nn, t = model.tube(back(ring), (.0019, .0008), 5, up=back(d[None])[0], close=True)
        node.add(p, f, METAL, 'b0935a', .28, .85, n=nn, t=t, finger=np.tile([2., .46], (len(p), 1)))
    pivots = np.array([[back(J[k][j][None])[0][1:] for j in range(3)] for k in names[:4]])
    return node, pivots


def shoe(node, k):
    """black lace-ups with a low heel"""
    a = seated.ANKLE[k]
    s = 1 if k == 'l' else -1

    def shape(q):
        p = (q - a) * [s, 1, 1]
        up = cone(p, (.004, -.052, .100), (-.002, -.046, .040), .036, .038, ((0, 1, 0), .80))
        up = blend(up, cone(p, (0, -.040, -.030), (0, .010, -.012), .036, .036), .03)
        up = blend(up, ball(p, (.002, -.060, .125), (.036, .026, .042)), .02)
        sole = np.maximum(np.minimum(cone(p * [1, 0, 1], (.003, 0, .112), (0, 0, -.024), .044, .036), 9), np.abs(p[..., 1] + .088) - .0085)
        heel = np.maximum(cone(p * [1, 0, 1], (0, 0, -.020), (0, 0, -.034), .035, .034), np.abs(p[..., 1] + .090) - .0085)
        return np.minimum(np.maximum(up, -(p[..., 1] + .084)), np.minimum(sole, heel))
    v, f, _ = flesh.skin(shape, a + [-.055, -.099, -.075], a + [.055, .050, .175], .0055)
    v, f = flesh.fewer(v, f, 380 / len(f))
    n = flesh.normal(shape, v, .002)
    p = turned(v)
    node.add(p, model.outward(p, f, turned(n)), VINYL, '17171a', .30, n=turned(n))
    sock = np.array([a + [0, .075, -.008], a + [0, .02, -.002]])
    p, f, n, t = model.tube(sock, .043, 12)
    node.add(turned(p), model.outward(turned(p), f, turned(n)), CLOTH, '1a1f24', .9, n=turned(n), shade=False)


def slicker(say, again):
    """Kit's coat over the back of the chair. It has the dirt, the seams and the tape of the coat on the peg"""
    import atlas as peg                                 # tools/station/coat, where the pattern is
    h, x = uniform.kept('slicker', lambda: slung.drape(say=say), again)
    c, _ = slung.cloth(float(h))
    sheet = finish.Atlas(1.80, pixels=512, gap=3)
    sheet.lay({n: (c.uv[c.panel == i].min(0), c.uv[c.panel == i].max(0)) for i, n in enumerate(c.names)})
    g = uniform.Thin(c, sew.untangle(c, x), '', sheet, 3200)
    n = sheet.pixels
    at, hit = finish.paint(g.uv, c.tri, np.c_[c.panel, c.uv], n)
    dye = np.asarray(Image.open(WORLD / 'finishes/coat_cloth.png'), float)
    k = len(dye)
    per = peg.SIDE / k / (sheet.side / n)
    dye = ndimage.gaussian_filter(dye, (.42 / per, .42 / per, 0))
    out = np.zeros((n, n, 4))
    for i, name in enumerate(c.names):
        here = hit & (np.rint(at[..., 0]) == i)
        q = peg.sheet(name, at[here][:, 1:]) * k - .5
        out[here] = np.stack([ndimage.map_coordinates(dye[..., m], [q[:, 1], q[:, 0]], order=1, mode='nearest') for m in range(4)], 1)
    out = finish.spread(out, hit)
    Image.fromarray((np.clip(out, 0, 255) + .5).astype('uint8'), 'RGBA').save(WORLD / 'figure_slicker.png', optimize=True)
    node = model.Node('Drape')
    u = g.use
    node.add(turned(g.x[c.part])[u], g.to[g.f], CLOTH, 'ffffff', .6, n=turned(g.n)[u], t=turned(g.t)[u], side=g.side, uv2=g.uv[u], material='Slicker')
    say('slicker', len(g.f), 'faces', 'mean', out[hit].mean(0).round(1))
    return node


def looking(way, up):
    """the turn of a node that looks along a line, as the engine makes it"""
    z = -unit(np.asarray(way, float))
    x = unit(np.cross(up, z))
    return np.stack([x, np.cross(z, x), z], 1)


def main(again=False):
    t0 = time.time()
    say = lambda *a: print(round(time.time() - t0, 1), *a, flush=True)
    a, b, atlas = clothes(say, again)
    share = uniform.share(a.c, a.x)
    plain = (np.array([.060, .300]) + atlas.at['cardigan_sleeve_l']) / atlas.side         # smooth cloth on the sheet
    say('clothes', len(a.f), len(b.f), 'plain at', plain.round(4))
    j = seated.REST
    along = lambda k: (a.x[np.unique(np.concatenate([a.c.part[a.c.edges['sleeve_' + k, e]] for e in ('cufff', 'cuffb')]))] - j['elbow_' + k]) @ unit(j['wrist_' + k] - j['elbow_' + k])
    ends = {k: float(np.median(along(k))) for k in 'rl'}
    say('sleeves end', {k: round(v, 3) for k, v in ends.items()}, 'of', seated.FORE)

    cloth = model.Node('Cardigan')
    garment(cloth, a, WOOL, .93, share)
    trimmings(cloth, a, share, plain)
    spine = model.Node('Spine')
    neck(spine), shirt(spine, a, plain), collar(spine, a, plain), pin(spine, a, share, plain)
    skull = head.build()
    base = model.Node('Base')
    garment(base, b, SLATE, .90)
    for k in 'rl':
        shoe(base, k)
    arms = {'ForeR': forearm('ForeR', 1, plain, ends['r']), 'ForeL': forearm('ForeL', -1, plain, ends['l'])}
    (right, pivots), (left, _) = hand('HandR', 1), hand('HandL', -1)
    say('knuckles, y and z', *(('%.4f,%.4f' % tuple(v)) for v in pivots.reshape(-1, 2)))
    still = np.eye(3)
    q = {k: turned(v) for k, v in j.items()}
    fore = {k: looking(q['wrist_' + k] - q['elbow_' + k], [1., 0, 0]) for k in 'rl'}
    nodes = [cloth, spine, skull, base, arms['ForeR'], arms['ForeL'], right, left, slicker(say, again)]
    places = [(still, np.zeros(3)), (still, WAIST), (still, WAIST + [0, .593, -.057]), (still, np.zeros(3)), (fore['r'], q['elbow_r']), (fore['l'], q['elbow_l']), (still, q['wrist_r']), (still, q['wrist_l']), (still, np.zeros(3))]
    model.openness(nodes, places)
    say('light')
    bones = {k: (turned(v), still) for k, v in uniform.bones().items()}
    model.save(WORLD / 'relief.glb', nodes, bones, ('UpperR', 'UpperL'))
    say('done')
    return nodes, places


if __name__ == '__main__':
    main('--again' in sys.argv)
