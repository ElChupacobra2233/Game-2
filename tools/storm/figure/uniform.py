"""What the county gives its dispatchers: a dark ribbed cardigan with twill on the shoulders and elbows, a pale
shirt and slate trousers. Draped once on a seated body, for the relief and for the operator's own lap.

The sheet holds two slopes (right and up, .5 is flat), cavity, and what is not knitted: the patches.
"""
import numpy as np
from PIL import Image
from scipy.sparse import coo_matrix
from scipy.spatial import cKDTree

import finish
import seated
import sew
from body import unit

SIDE = 2.04             # metres of cloth on the sheet
BONES = ('seat', 'trunk', 'upper_r', 'fore_r', 'upper_l', 'fore_l', 'hand_r', 'hand_l')       # the hands carry nothing, they say where a forearm points


def kept(name, make, again=False):
    path = sew.KEEP / (name + '.npz')
    if path.exists() and not again:
        with np.load(path) as z:
            return float(z['h']), z['x']
    c, x = make()
    x = sew.untangle(c, x)
    np.savez(path, h=c.h, x=x)
    return c.h, x


def dressed(say=print, again=False):
    """both garments as they hang"""
    h, x = kept('seated_cardigan', lambda: seated.drape_cardigan((.024, .0125), say), again)
    c = seated.knit(h)[0]
    g, y = kept('seated_trousers', lambda: seated.drape_trousers((.024, .0125), say), again)
    return c, x, seated.cloth_trousers(g)[0], y


def ease(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def needle(p, name, edges, wool):
    """height in metres, cavity and patches at points of one panel"""
    h, k, twill = np.zeros(len(p)), np.ones(len(p)), np.zeros(len(p))
    m = seated.CARDIGAN

    def near(curve):
        q = sew.sample(np.asarray(curve, float), 900)
        d, i = cKDTree(q).query(p)
        s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]
        return d, s[i]

    def nearest(names):
        """the same for edges that run on into each other"""
        both = [near(curve) for edge, curve in edges if edge in names]
        d, s = (np.stack(v) for v in zip(*both))
        i = d.argmin(0)[None]
        return np.take_along_axis(d, i, 0)[0], np.take_along_axis(s, i, 0)[0]
    if wool:
        ribbed, along = np.zeros(len(p)), np.zeros(len(p))
        have = {edge for edge, _ in edges}
        for names, w, upright in ((('hem', 'hem_l', 'hem_r'), .058, True), (('cufff', 'cuffb'), .056, True), (('edge',), .032, False), (('fneck',), .027, False), (('neck_l', 'neck_r'), .027, False)):
            if have & set(names):
                d, s = nearest(names)
                on = 1 - ease(d, w - .0015, w + .0015)
                along = np.where(on > ribbed, p[:, 0] if upright else s, along)
                ribbed = np.maximum(ribbed, on)
                h += .0010 * on * (0 if upright else 1) - .0011 * np.exp(-((d - w) / .0022) ** 2)
                k *= 1 - .40 * np.exp(-((d - w - .001) / .0028) ** 2)
                k *= 1 - .20 * np.exp(-(d / .003) ** 2)
        h += ribbed * .0011 * np.cos(2 * np.pi * along / .0064)
        k *= 1 - ribbed * .22 * (.5 - .5 * np.cos(2 * np.pi * along / .0064))
        # patches where bags and desks wear a sleeve through
        for on in patches(p, name, m):
            w = 1 - ease(on, -.0012, .0008)
            h += .0010 * w - .0007 * np.exp(-((on + .0045) / .0011) ** 2)
            k *= 1 - .35 * np.exp(-(np.maximum(on, 0) / .0022) ** 2) * (on > -.0008)
            twill = np.maximum(twill, w)
            h -= ribbed * w * .0011 * np.cos(2 * np.pi * along / .0064)
        for edge, curve in edges:
            if edge.split('_')[0] in ('side', 'shoulder', 'arm', 'capf', 'capb', 'underf', 'underb'):
                d, _ = near(curve)
                h += .0011 * np.exp(-(d / .0035) ** 2) - .0004 * np.exp(-((d - .008) / .003) ** 2)
                k *= 1 - .22 * np.exp(-((d - .0065) / .0025) ** 2)
    else:
        for edge, curve in edges:
            d, _ = near(curve)
            if edge in ('outer', 'inner', 'rise'):
                h += .0007 * np.exp(-(d / .0045) ** 4) - .0006 * np.exp(-((d - .0060) / .0014) ** 2)
                k *= 1 - .30 * np.exp(-((d - .0062) / .0018) ** 2)
            elif edge == 'hem':
                h -= .0006 * np.exp(-((d - .038) / .0014) ** 2)
        s = 1 if name.endswith('_r') else -1
        t = seated.TROUSERS
        wide = t['thigh'] if name.startswith('front') else t['back']
        d = np.abs(p[:, 0] * s - wide * .5)             # the crease she irons on Sundays
        h += .0016 * np.exp(-d / .0040) * ease(p[:, 1], .06, .22)
        k *= 1 + .10 * np.exp(-d / .003)
        if name.startswith('front'):                    # a slanted pocket
            u = p[:, 0] * s
            q0, q1 = np.array([.050, .012]), np.array([-.006, .165])
            a = np.stack([u, p[:, 1]], 1) - q0
            l = np.clip(a @ (q1 - q0) / ((q1 - q0) @ (q1 - q0)), 0, 1)
            d = np.linalg.norm(a - l[:, None] * (q1 - q0), axis=1)
            h += .0010 * np.exp(-(d / .004) ** 2) - .0014 * np.exp(-((d - .0055) / .0012) ** 2)
            k *= 1 - .55 * np.exp(-(d / .0022) ** 2)
    return h, k, twill


def patches(p, name, m):
    """distance to every patch on a panel, below 0 on it"""
    out = []
    if name == 'back' or name.startswith('front'):
        x = np.abs(p[:, 0])
        top = np.interp(x, [m['neck'], m['tip']], [-.018, m['drop']])
        low = .100 if name == 'back' else .082
        out.append(np.maximum(p[:, 1] - top - low - .012 * (x - .14) / .06, m['neck'] + .018 - x))
    if name.startswith('sleeve'):
        s = 1 if name.endswith('l') else -1
        q = np.stack([(p[:, 0] * -1 - .070) / .056, (p[:, 1] - .342) / .078], 1)       # the back half of the sleeve
        r = (np.abs(q) ** 2.6).sum(1) ** (1 / 2.6)
        out.append((r - 1) * .058)
        x, y = np.abs(p[:, 0]), p[:, 1]
        out.append(np.maximum(y - .075 - .02 * np.cos(x * 9), x - .098))
    return out


def lay_out(*cloths):
    """every panel on one sheet: four legs beside two sleeves, back and fronts under the legs"""
    atlas = finish.Atlas(SIDE, gap=5)
    box = {t + n: (c.uv[c.panel == i].min(0), c.uv[c.panel == i].max(0)) for t, c in cloths for i, n in enumerate(c.names)}
    room = lambda n: box[n][1] - box[n][0] + 2 * atlas.gap

    def row(names, x, y, across):
        for n in names:
            atlas.at[n] = np.array([x, y]) + atlas.gap - box[n][0]
            assert (hi := box[n][1] + atlas.at[n]).max() < SIDE, 'the sheet is full at ' + n
            x, y = (x + room(n)[0], y) if across else (x, y + room(n)[1])
        return x, y
    legs = ['trousers_' + n for n in ('back_l', 'back_r', 'front_l', 'front_r')]
    x, _ = row(legs, 0., 0., True)
    row(['cardigan_sleeve_l', 'cardigan_sleeve_r'], x, 0., False)
    row(['cardigan_' + n for n in ('back', 'front_l', 'front_r')], 0., max(room(n)[1] for n in legs), True)
    return atlas


class Thin:
    """a garment with few faces, and everything that belongs to its points"""

    def __init__(s, c, x, tag, atlas, target, tri=None):
        s.c, s.x, s.tag = c, x, tag
        s.f = finish.thin(c, x, target, tri)
        s.names = np.array([tag + n for n in c.names])
        s.n = finish.normals(x, c.part[s.f])[c.part]
        fine = finish.normals(x, c.face)[c.part]
        s.n = np.where(np.linalg.norm(s.n, axis=1, keepdims=True) < .5, fine, s.n)
        s.t, s.side = finish.runs(c.uv, x[c.part], s.f, s.n)
        s.uv = atlas.uv(s.names[c.panel], c.uv)
        s.use = np.unique(s.f)
        s.to = np.zeros(len(c.uv), int); s.to[s.use] = np.arange(len(s.use))


def write(path, atlas, garments):
    """the lost folds and all needlework"""
    n = atlas.pixels
    out, done = np.zeros((n, n, 4)), np.zeros((n, n), bool)
    out[..., 2] = 1
    yy, xx = np.mgrid[0:n, 0:n]
    q = (np.stack([xx, yy], -1) + .5) / n * atlas.side
    H = np.zeros((n, n))
    for g in garments:
        c = g.c
        fine, hit = finish.paint(g.uv, c.tri, finish.normals(g.x, c.face)[c.part], n)
        rough, over = finish.paint(g.uv, g.f, np.c_[g.n, g.t], n)
        both = hit & over
        Nc, Tc = unit(rough[..., :3]), rough[..., 3:]
        Tc = unit(Tc - Nc * (Tc * Nc).sum(-1, keepdims=True))
        slope = finish.slopes(unit(fine), Nc, Tc, g.side)
        out[both, :2] = slope[both]
        which = finish.paint(g.uv, c.tri, c.panel[:, None].astype(float), n)[0][..., 0]
        for i, name in enumerate(c.names):
            here = hit & (np.rint(which) == i)
            h, k, twill = needle(q[here] - atlas.at[g.tag + name], name, c.panels[name], g.tag == 'cardigan_')
            H[here], out[here, 2], out[here, 3] = h, k, twill
        done |= both
        print('folds', g.tag, np.abs(slope[both]).mean().round(3), flush=True)
    k = n / atlas.side
    H = finish.spread(H[..., None], done)[..., 0]
    out[..., 0] -= (np.roll(H, -1, 1) - np.roll(H, 1, 1)) * k * .5
    out[..., 1] -= (np.roll(H, 1, 0) - np.roll(H, -1, 0)) * k * .5
    out = finish.spread(out, done)
    img = np.dstack([np.clip(out[..., :2] / finish.STEEP * .5 + .5, 0, 1), np.clip(out[..., 2:], 0, 1)])
    Image.fromarray((img * 255 + .5).astype('uint8'), 'RGBA').save(path, optimize=True)
    print('sheet', done.mean().round(3), 'of it used', flush=True)


def share(c, x, j=seated.REST):
    """how much of every particle of the cardigan each bone carries"""
    w = np.zeros((c.n, len(BONES)))
    who, at = c.name[c.first], c.uv[c.first]
    up = ease(x[:, 1], .66, .74)
    w[:, 0], w[:, 1] = 1 - up, up
    for k in 'rl':
        i = np.flatnonzero((who == 'sleeve_' + k) & (at[:, 1] > .040))
        s, e, h = j['shoulder_' + k], j['elbow_' + k], j['wrist_' + k]
        past = (x[i] - e) @ unit(unit(e - s) + unit(h - e)) > 0
        w[i] = 0
        w[i, BONES.index('upper_' + k)] = ~past
        w[i, BONES.index('fore_' + k)] = past
    e = np.concatenate([c.face[:, [0, 1]], c.face[:, [1, 2]], c.face[:, [2, 0]]])
    a = coo_matrix((np.ones(2 * len(e)), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (c.n, c.n)).tocsr()
    a.data[:] = 1
    k = np.maximum(np.asarray(a.sum(1)).ravel(), 1)[:, None]
    for _ in range(round(44 * (.0125 / c.h) ** 2)):
        w = .35 * w + .65 * (a @ w) / k
    return w


def bones(j=seated.REST):
    """bone -> its place in the pose the cloth was hung in, none of them turned"""
    out = dict(seat=np.zeros(3), trunk=seated.WAIST)
    for k in 'rl':
        out['upper_' + k], out['fore_' + k], out['hand_' + k] = j['shoulder_' + k], j['elbow_' + k], j['wrist_' + k]
    return {b: out[b] for b in BONES}


def turned(p):
    """from the body's own axes to the game's: she faces -z there"""
    return np.asarray(p) * [-1, 1, -1]
