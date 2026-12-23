"""Whoever is out in the flood: python tools/storm/figures.py watcher mari waiting [--again]

Cuts, sews and drapes what they wear (tools/storm/figure), thins it, writes the
folds on one sheet and saves game/storm/figure_*.glb with figure_*_relief.png.
A drape takes minutes, so it is kept in build/figures until --again.
"""
import sys
import time
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage
from scipy.spatial import cKDTree

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE / 'figure'))
import body
import finish
import flesh
import mari
import sew
import wardrobe
import watcher
from body import unit

STORM = HERE.parents[1] / 'game/storm'
KEEP = sew.KEEP
COAT, LINING, COTTON, SKIN, PLASTIC, CORD, HAIR, RUBBER = range(8)


def kept(name, make, again):
    """a drape from the last time, or a new one"""
    path = KEEP / (name + '.npz')
    if path.exists() and not again:
        with np.load(path) as z:
            return z['h'][()], z['x']
    c, x = make()
    np.savez(path, h=c.h, x=x)
    return c.h, x


class Figure:
    """parts that end up in one surface"""

    def __init__(s, atlas):
        s.atlas, s.cols, s.faces, s.n = atlas, [[] for _ in range(7)], [], 0
        s.solid = []            # what throws shade: points and faces
        s.bones = []            # the share of every bone in every point

    def add(s, p, n, t, uv, tint, kind, f, side=1., shade=True, bone=None):
        k = len(p)
        s.bones.append(bone if np.ndim(bone) == 2 else np.eye(12)[np.full(k, bone or 0)])
        for col, v in zip(s.cols, (p, n, np.c_[t, np.full(k, side)], uv, np.broadcast_to(tint, (k, 3)), np.full(k, kind), np.arange(k) * 0 + len(s.faces))):
            col.append(np.array(v, float))
        s.faces.append(np.asarray(f, int) + s.n)
        s.n += k
        if shade:
            s.solid.append((p, np.asarray(f, int)))

    def shape(s, dist, lo, hi, step, share, tint, kind, keep=None, bone=None):
        """a part that is a distance: hands, a head, the receiver"""
        v, f, _ = flesh.skin(dist, lo, hi, step)
        v, f = flesh.fewer(v, f, share)
        if keep is not None:
            f = f[keep(v[f].mean(1))]
            use = np.unique(f); to = np.zeros(len(v), int); to[use] = np.arange(len(use))
            v, f = v[use], to[f]
        n = flesh.normal(dist, v, step * .4)
        t = unit(np.cross(n, np.where(np.abs(n[:, 1:2]) < .8, [[0, 1., 0]], [[1., 0, 0]])))
        s.add(v, n, t, np.broadcast_to(s.atlas.at_flat, (len(v), 2)), tint, kind, f, bone=bone)
        return len(f)

    def sheet(s, p, f, tint, kind, bone=None, hard=None):
        """a part that is a list of faces already"""
        n = finish.normals(p, f) if hard is None else hard
        t = unit(np.cross(n, np.where(np.abs(n[:, 1:2]) < .8, [[0, 1., 0]], [[1., 0, 0]])))
        s.add(p, n, t, np.broadcast_to(s.atlas.at_flat, (len(p), 2)), tint, kind, f, bone=bone)
        return len(f)

    def tube(s, line, radius, sides, tint, kind, patch, every):
        """a cord with a patch laid round it again and again"""
        l = np.r_[0, np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
        m = max(1, round(l[-1] / every))
        q = np.stack([np.interp(np.linspace(0, l[-1], 2 * m + 1), l, line[:, i]) for i in range(3)], 1)
        d = unit(np.gradient(q, axis=0))
        ref = unit(np.array([1., 0, .3]) - d * (d @ [1., 0, .3])[:, None])
        for _ in range(1):
            up = np.cross(d, ref)
        a = np.linspace(0, 2 * np.pi, sides + 1)
        lo, hi = patch
        for i in range(m):
            k = np.arange(2 * i, 2 * i + 3)
            way = np.cos(a)[None, :, None] * ref[k][:, None] + np.sin(a)[None, :, None] * up[k][:, None]
            turn = -np.sin(a)[None, :, None] * ref[k][:, None] + np.cos(a)[None, :, None] * up[k][:, None]
            p = q[k][:, None] + way * radius
            uv = np.stack([np.broadcast_to(lo[0] + (hi[0] - lo[0]) * a / (2 * np.pi), (3, sides + 1)), np.repeat((lo[1] + (hi[1] - lo[1]) * np.array([0, .5, 1.]))[:, None], sides + 1, 1)], -1)
            g = np.arange(3 * (sides + 1)).reshape(3, -1)
            f = np.concatenate([np.stack([g[:-1, :-1], g[:-1, 1:], g[1:, 1:]], -1).reshape(-1, 3), np.stack([g[:-1, :-1], g[1:, 1:], g[1:, :-1]], -1).reshape(-1, 3)])
            P, N = p.reshape(-1, 3), way.reshape(-1, 3)
            if (np.cross(P[f[0, 1]] - P[f[0, 0]], P[f[0, 2]] - P[f[0, 0]]) @ N[f[0, 0]]) < 0:
                f = f[:, ::-1]
            s.add(P, N, turn.reshape(-1, 3), uv.reshape(-1, 2), tint, kind, f, shade=False)

    def cloth(s, c, x, f, names, tint, kind, inner=None, off=.0022, on_sheet=True, share=None):
        """the thinned faces of a drape, and its inside where something can be seen of it"""
        use = np.unique(f); to = np.zeros(len(c.uv), int); to[use] = np.arange(len(use))
        g = to[f]
        P = x[c.part]
        N = finish.normals(x, c.face)[c.part]
        # normals of the thin mesh, so that light turns where its faces do
        q = finish.normals(x, c.part[f])[c.part]
        q = np.where(np.linalg.norm(q, axis=1, keepdims=True) < .5, N, q)
        T, side = finish.runs(c.uv, P, f, q)
        uv = s.atlas.uv(names, c.uv) if on_sheet else np.broadcast_to(s.atlas.at_flat, c.uv.shape)
        b = None if share is None else share[c.part]
        s.add(P[use], q[use], T[use], uv[use], tint, kind, g, side, bone=None if b is None else b[use])
        if inner is not None:
            i = np.flatnonzero(inner(f))
            u = np.unique(f[i]); to2 = np.zeros(len(c.uv), int); to2[u] = np.arange(len(u))
            s.add(P[u] - q[u] * off, -q[u], T[u], uv[u], tint, LINING, to2[f[i]][:, ::-1], -side, shade=False, bone=None if b is None else b[u])
        return q, T, side

    def done(s, path, name, behind, front, rays=160, origin=(0., 0., 0.), size=1., bones=None):
        p, n, t, uv, tint, kind, _ = (np.concatenate(c) for c in s.cols)
        f = np.concatenate(s.faces)
        shade = finish.Shade(s.solid)
        off = np.where(kind == LINING, .0012, .0024)[:, None]
        open_ = shade.open(p + n * off, n, rays, off=.0006)
        if behind is None:      # who moves has no side that is always turned to the lamp
            a, b = open_.copy(), open_.copy()
        else:
            a, b = shade.lamp(p + n * off, n, behind, 7.), shade.lamp(p + n * off, n, front, 5.)
        # neighbours of a surface agree
        for v in (open_, a, b):
            for _ in range(2):
                sum_, k = np.zeros(len(p)), np.zeros(len(p))
                for i, j in ((0, 1), (1, 2), (2, 0), (1, 0), (2, 1), (0, 2)):
                    np.add.at(sum_, f[:, i], v[f[:, j]]); np.add.at(k, f[:, i], 1)
                v[:] = .5 * v + .5 * sum_ / np.maximum(k, 1)
        uv2 = np.stack([kind + .001 + .98 * a, .001 + .98 * b], 1)
        p = (p - np.asarray(origin, float)) * size
        if bones:
            w = np.concatenate(s.bones)
            joint = np.argsort(-w, 1, kind='stable')[:, :4]
            w = np.take_along_axis(w, joint, 1)
            w = np.where(w < .02, 0, w); joint = np.where(w > 0, joint, 0)
            kb = finish.save_boned(path, name, p, n, t, uv, tint, open_, uv2, f, {k: (at * size, m) for k, (at, m) in bones.items()}, joint, w / w.sum(1, keepdims=True))
        else:
            kb = finish.save(path, name, p, n, t, uv, tint, open_, uv2, f)
        print(name, len(f), 'triangles', len(p), 'points', kb // 1024, 'kB', p.min(0).round(3), p.max(0).round(3), flush=True)
        return p, n, uv, kind, f, open_, a, b


def tailoring(c, atlas, panel_of, garment, trim, seed):
    """seams, hems, a placket, pocket flaps and the creases of old oilcloth. returns height in metres, cavity and wear on the sheet"""
    n, side = atlas.pixels, atlas.side
    shape = (n, n)
    H, cav, wear = np.zeros(shape), np.ones(shape), np.zeros(shape)
    yy, xx = np.mgrid[0:n, 0:n]
    q = (np.stack([xx, yy], -1) + .5) / n * side
    net = finish.ridges(shape, side, .16, seed) * np.clip(.5 + .5 * finish.cloud(shape, side, .30, seed + 5), 0, 1)
    fine = finish.ridges(shape, side, .055, seed + 9) * np.clip(.3 + .6 * finish.cloud(shape, side, .22, seed + 7), 0, 1)
    H += .0009 * net + .00035 * fine + .00030 * finish.cloud(shape, side, .05, seed + 3)
    wear += .42 * net + .10 * fine
    pocket = {}
    for name, edges in c.panels.items():
        key = garment + name
        if key not in atlas.at:
            continue
        off = atlas.at[key]
        inside = panel_of == key
        p = q[inside] - off

        def near(edge):
            return cKDTree(sew.sample(np.asarray(edge, float), 400)).query(p)[0]
        h, k, w = np.zeros(len(p)), np.ones(len(p)), np.zeros(len(p))
        for edge, curve in edges:
            d = near(curve)
            if edge in ('hem', 'hem_l', 'hem_r', 'cufff', 'cuffb'):
                h += .0011 * (1 - sew_step(d, .026, .030)) - .0010 * np.exp(-((d - .024) / .0016) ** 2)
                w += .35 * np.exp(-d / .004)
            elif edge in ('face',):
                h += .0011 * (1 - sew_step(d, .020, .024)) - .0010 * np.exp(-((d - .018) / .0016) ** 2)
                w += .30 * np.exp(-d / .004)
            elif edge == 'edge':
                h += .0010 * (1 - sew_step(d, .058, .062)) - .0011 * np.exp(-((d - .055) / .0016) ** 2) - .0011 * np.exp(-((d - .006) / .0014) ** 2)
                w += .35 * np.exp(-d / .004)
            elif edge.split('_')[0] in ('side', 'shoulder', 'arm', 'capf', 'capb', 'underf', 'underb', 'crown', 'neck', 'nape', 'fneck', 'front'):
                h += .0012 * np.exp(-(d / .0065) ** 4)
                k *= 1 - .35 * np.exp(-((d - .0085) / .0020) ** 2)
                w += .25 * np.exp(-(d / .004) ** 2)
        if name in ('front_l', 'front_r'):
            s = 1 if name == 'front_l' else -1
            x, y = p[:, 0] * s, p[:, 1]
            # a pocket under a flap, set a little on the slant
            u, v = x - trim['pocket'][0], y - trim['pocket'][1] + .10 * (x - trim['pocket'][0])
            box = np.maximum(np.abs(u) - .083, np.abs(v) - .034)
            h += .0034 * (1 - sew_step(box, -.0035, .0)) - .0009 * np.exp(-((box + .008) / .0014) ** 2) * (box < 0)
            k *= 1 - .75 * np.exp(-(np.maximum(v - .034, 0) / .006) ** 1) * (v > .034) * (np.abs(u) < .083)
            patch = np.maximum(np.abs(u) - .080, np.abs(v - .115) - .100)
            h += .0010 * (1 - sew_step(patch, -.003, 0)) * (box > 0) - .0008 * np.exp(-((patch + .006) / .0014) ** 2) * (box > 0) * (patch < 0)
            if s > 0:
                for at in np.linspace(*trim['snaps']):
                    r = np.hypot(x + .012, y - at)
                    h += .0022 * (1 - sew_step(r, .0055, .0080))
                    w += .9 * (1 - sew_step(r, .0060, .0080))
        for lo, hi, where in trim.get('bands', ()):             # tape that is sewn on
            if name.split('_')[0] in where:
                d = np.maximum(lo - p[:, 1], p[:, 1] - hi)
                h += .0007 * (1 - sew_step(d, -.001, .0)) - .0007 * np.exp(-((d + .004) / .0012) ** 2)
                k *= 1 - .25 * np.exp(-(np.maximum(d, 0) / .003) ** 2) * (d > 0)
        if name == 'back' and 'yoke' in trim:   # a flap over the shoulder blades that lets the air out
            d = p[:, 1] - trim['yoke'] - .010 * np.cos(p[:, 0] * 14)
            h += .0022 * (1 - sew_step(d, -.002, .001))
            k *= 1 - .55 * np.exp(-np.maximum(d, 0) / .007) * (d > 0)
        H[inside] += h; cav[inside] *= k; wear[inside] += w
    return H, cav, wear


CORD_PATCH, FLAT_PATCH = (.150, .192), (.020, .020)


def write_sheet(path, atlas, garment, c, x, f, q, T, side, trim, seed, cord=False):
    """the folds that were lost, and everything a needle has done. returns which panel lies where"""
    names = np.array([garment + n for n in c.names])
    n = atlas.pixels
    uv = atlas.uv(names[c.panel], c.uv)
    fine, hit = finish.paint(uv, c.tri, np.c_[finish.normals(x, c.face)[c.part]], n)
    rough, over = finish.paint(uv, f, np.c_[q, T], n)
    both = hit & over
    fine, Nc, Tc = unit(fine), unit(rough[..., :3]), rough[..., 3:]
    Tc = unit(Tc - Nc * (Tc * Nc).sum(-1, keepdims=True))
    slope = finish.slopes(fine, Nc, Tc, side)
    which, _ = finish.paint(uv, c.tri, c.panel[:, None].astype(float), n)
    panel_of = np.where(hit, names[np.clip(np.rint(which[..., 0]).astype(int), 0, len(names) - 1)], '')
    H, cav, wear = tailoring(c, atlas, panel_of, garment, trim, seed)
    k = n / atlas.side
    slope[..., 0] -= (np.roll(H, -1, 1) - np.roll(H, 1, 1)) * k * .5
    slope[..., 1] -= (np.roll(H, 1, 0) - np.roll(H, -1, 0)) * k * .5
    out = np.dstack([slope, cav, wear])
    out[~both] = 0, 0, 1, 0
    out = finish.spread(out, both)

    def patch(name, wide):
        return np.rint(atlas.at[name] / atlas.side * n).astype(int), np.rint(np.asarray(wide) / atlas.side * n).astype(int)
    if cord:
        lo, w = patch('cord', CORD_PATCH)
        g = 5
        out[lo[1] - g:lo[1] + w[1] + g, lo[0] - g:lo[0] + w[0] + g] = np.pad(coil(w), ((g, g), (g, g), (0, 0)), mode='wrap')
    lo, w = patch('flat', FLAT_PATCH)
    out[lo[1] - 6:lo[1] + w[1] + 6, lo[0] - 6:lo[0] + w[0] + 6] = 0, 0, 1, 0
    img = np.dstack([np.clip(out[..., :2] / finish.STEEP * .5 + .5, 0, 1), np.clip(out[..., 2:], 0, 1)])
    Image.fromarray((img * 255 + .5).astype('uint8'), 'RGBA').save(path, optimize=True)
    print('sheet', atlas.top.max().round(3), 'of', atlas.side, 'lost folds', np.abs(slope[both]).mean().round(3), flush=True)
    return panel_of, wear


def edges_of(c, kinds):
    """how far every particle is from the rims of the cloth"""
    return c.along(np.unique(np.concatenate([c.part[c.edges[k]] for k in c.edges if k[1] in kinds])))


RIMS = ('hem', 'hem_l', 'hem_r', 'cufff', 'cuffb', 'face', 'edge', 'throat')


def lay_out(side, c, garment, cord=False):
    atlas = finish.Atlas(side)
    boxes = {garment + n: (c.uv[c.panel == i].min(0), c.uv[c.panel == i].max(0)) for i, n in enumerate(c.names)}
    if cord:
        boxes['cord'] = np.zeros(2), np.array(CORD_PATCH)
    boxes['flat'] = np.zeros(2), np.array(FLAT_PATCH)
    atlas.lay(boxes)
    atlas.at_flat = (atlas.at['flat'] + .010) / atlas.side
    return atlas


def sew_step(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def coil(n, turns=8):
    """what the outside of a coiled cord looks like, once round and so many turns down"""
    v, u = np.mgrid[0:n[1], 0:n[0]]
    phase = ((v + .5) / n[1] * turns + (u + .5) / n[0]) % 1.
    t = (phase - .5) / .44
    z = np.sqrt(np.clip(1 - t * t, 0, 1))
    up = np.clip(-t / np.maximum(z, .25), -1.2, 1.2)
    return np.stack([0 * up, up, np.clip(.25 + .75 * z, 0, 1), 0 * up], -1)


def rain(done, hem, cuff, cord):
    """where drops bounce off the figure, where they leave it and where its cord goes under, for storm/watcher.gd"""
    p, n, uv, kind, f, open_, *_ = done
    rng = np.random.default_rng(23)
    face = f[(kind[f[:, 0]] == COAT) | (kind[f[:, 0]] == PLASTIC)]
    q, m, o = p[face].mean(1), unit(n[face].sum(1)), open_[face].mean(1)
    i = np.flatnonzero((m[:, 1] > .42) & (o > .55) & (q[:, 1] > 1.05))
    area = np.linalg.norm(np.cross(p[face[i, 1]] - p[face[i, 0]], p[face[i, 2]] - p[face[i, 0]]), axis=1) * m[i, 1]
    first = i[rng.choice(len(i), 400, p=area / area.sum())]
    keep = [first[0]]
    for _ in range(59):             # spread out, but not evenly
        d = np.linalg.norm(q[first][:, None] - q[keep][None], axis=2).min(1) * rng.uniform(.3, 1., len(first))
        keep.append(first[d.argmax()])
    tops = q[keep] + m[keep] * .006 + [0, .040, 0]          # the burst stands on the lower edge of its picture
    low = []
    for ring, count in ((hem, 22), (cuff, 3)):
        a = np.arctan2(ring[:, 0] - ring[:, 0].mean(), ring[:, 2] - ring[:, 2].mean())
        for k in range(count):      # drops gather where the cloth hangs lowest
            j = np.flatnonzero(np.abs(np.angle(np.exp(1j * (a - 2 * np.pi * (k + rng.uniform(-.3, .3)) / count)))) < np.pi / count * 1.4)
            if len(j):
                low.append(ring[j[ring[j, 1].argmin()]] - [0, .004, 0])
    elbow = q[(q[:, 0] > .10) & (q[:, 1] > 1.1)]
    low.append(elbow[elbow[:, 1].argmin()])
    red = p[kind == PLASTIC]
    low.append(red[red[:, 1].argmin()])
    rows = lambda a: ''.join('\t' + ','.join('%.3f' % v for v in r) + ',\n' for r in a)
    text = ('extends RefCounted\n## Written by tools/storm/figures.py. Where the rain strikes whoever stands in the\n## lot, and where it runs off them, x y z from between their feet.\n\n'
            'const TOPS: Array[float] = [\n%s]\nconst HEM: Array[float] = [\n%s]\nconst CORD := Vector3(%.3f,%.3f,%.3f)\n') % (rows(tops), rows(np.array(low)), *cord)
    (STORM / 'figure_rain.gd').write_text(text)


def make_watcher(again=False):
    t0 = time.time()
    say = lambda *a: print(round(time.time() - t0, 1), *a, flush=True)
    pose = watcher.pose()
    m = wardrobe.SLICKER
    h, x = kept('watcher_coat', lambda: watcher.drape((.024, .0125), say, wind=(2.4, 0., -.9), B=1.5e-5, wet=dict(cling=.02, reach=.004)), again)
    c = sew.Cloth(wardrobe.coat(m), wardrobe.coat_seams(m), float(h), density=.95)
    c.place(wardrobe.lay_coat(m, body.SPREAD))
    x = sew.untangle(c, x)
    say('coat', c.n, 'crossed', int(sew.crossings(c, x).sum()))
    # No old coat ends in a straight line. The raised arm hitches it up on one side, and it has dropped in front.
    j = body.joints(pose)[0]
    up = np.sign((j['wrist_l'] - j['wrist_r'])[0] * (j['wrist_l'] - j['wrist_r'])[1])
    turn = np.arctan2(x[:, 0] * up, -x[:, 2])
    x[:, 1] += sew_step(-x[:, 1], -1.05, -.50) * (.024 * np.sin(turn) - .012 * np.cos(turn) + .012 * np.sin(3 * turn + 2.1) + .007 * np.sin(7 * turn + .4))
    way = [body.SPREAD, pose]

    def legs():
        a = wardrobe.put_on_trousers(way, .024, say)
        return wardrobe.put_on_trousers(way, .0125, say, last=a)
    g, y = kept('watcher_legs', legs, again)
    d = sew.Cloth(wardrobe.trousers(wardrobe.TROUSERS), wardrobe.trouser_seams(wardrobe.TROUSERS), float(g), density=.45)
    d.place(wardrobe.lay_trousers(wardrobe.TROUSERS, body.SPREAD))
    low = d.tri[(y[d.part[d.tri]][..., 1].min(1) < .60) & (y[d.part[d.tri]][..., 1].max(1) > .06)]        # as high as the hem is hitched up
    j, fr = body.joints(pose)       # under the coat they keep close to the leg
    for k in 'lr':
        i = np.flatnonzero((np.abs(y - j['knee_' + k])[:, 0] < np.abs(y - j['knee_' + 'rl'['lr'.index(k)]])[:, 0]) & (y[:, 1] > .36) & (y[:, 1] < .60))
        t = (y[i, 1:2] - j['ankle_' + k][1]) / (j['knee_' + k][1] - j['ankle_' + k][1])
        mid = j['ankle_' + k] + (j['knee_' + k] - j['ankle_' + k]) * t
        y[i] = mid + (y[i] - mid) * (1 - .24 * sew_step(y[i, 1:2], .37, .47)) * [1, 0, 1] + (y[i] - mid) * [0, 1, 0]

    atlas = lay_out(1.86, c, 'coat_', True)
    names = np.array(['coat_' + n for n in c.names])[c.panel]
    f = finish.thin(c, x, 11900)
    e = finish.thin(d, y, 1900, low)
    say('thinned', len(f), len(e))
    fig = Figure(atlas)
    coat = (.435, .42, .33)
    edge = edges_of(c, RIMS)
    hood = np.isin(c.name, ['hood_l', 'hood_r', 'hood_m'])
    q, T, side = fig.cloth(c, x, f, names, coat, COAT, lambda f: (edge[c.part[f]].min(1) < .10) | hood[f].all(1))
    fig.cloth(d, y, e, None, (.17, .17, .17), COTTON, None, on_sheet=False)
    for dist, lo, hi, _m, _at in watcher.hands(pose):
        say('hand', fig.shape(dist, lo, hi, .003, .085, (.70, .55, .47), SKIN))
    r = watcher.held(pose)
    say('receiver', fig.shape(r, *r.box, .004, .24, (.78, .085, .060), PLASTIC))
    # Whatever is in the hood stays behind its edge and gives nothing back.
    skull = lambda q: flesh.cone(q, j['atlas'] + fr['head'] @ [0, .078, -.040], j['atlas'] + fr['head'] @ [0, .092, -.016], .082, .078)
    fig.shape(skull, j['atlas'] + [-.15, -.10, -.17], j['atlas'] + [.15, .22, .15], .014, .5, (.03, .03, .03), HAIR)
    scarf = lambda q: flesh.blend(flesh.cone(q, j['nape'] + [0, -.03, .012], j['atlas'] + [0, .0, -.010], .058, .055),
                                  flesh.cone(q, j['nape'] + [-.025, -.075, .030], j['nape'] + [.025, -.075, .030], .046, .046), .04)
    fig.shape(scarf, j['nape'] + [-.16, -.16, -.12], j['nape'] + [.16, .16, .16], .014, .4, (.03, .03, .03), HAIR)
    corner = atlas.at['cord'] / atlas.side, (atlas.at['cord'] + CORD_PATCH) / atlas.side
    fig.tube(watcher.cord(pose), .0060, 8, (.62, .075, .055), CORD, corner, .046)

    write_sheet(STORM / 'figure_watcher_relief.png', atlas, 'coat_', c, x, f, q, T, side, dict(pocket=(.185, .700), snaps=(.115, .80, 6)), 11, True)

    def local(place, yaw, lamp):
        a = np.array(lamp) - np.array(place) - [0, 1.3, 0]
        s, k = np.sin(-yaw), np.cos(-yaw)
        return unit([k * a[0] + s * a[2], a[1], -s * a[0] + k * a[2]])
    spots = (((-3.46, -.61, -9.89), .29), ((-1.91, -.61, -9.89), .178))
    behind = unit(sum(local(p, a, (-3.98, 5.262, -38.)) for p, a in spots))
    front = unit(sum(local(p, a, (-.46, 2.66, -2.02)) for p, a in spots))
    a, b = np.array(pose['foot_l']), np.array(pose['foot_r'])
    middle = (a + b) * [.5, 0, .5]
    say('feet', ((a - b) * .5).round(3), 'turned', np.arctan2(a[2] - b[2], a[0] - b[0]).round(3))
    done = fig.done(STORM / 'figure_watcher.glb', 'Watcher', behind, front, origin=middle)
    hems = np.unique(np.concatenate([c.part[c.edges[k]] for k in c.edges if k[1] in ('hem', 'hem_l', 'hem_r')]))
    cuff = np.unique(c.part[c.edges['sleeve_r', 'cufff']]), np.unique(c.part[c.edges['sleeve_r', 'cuffb']])
    line = watcher.cord(pose)
    rain(done, x[hems] - middle, x[np.concatenate(cuff)] - middle, line[np.argmax(line[:, 1] < watcher.WATER + .006)] - middle)
    np.savez(KEEP / 'watcher_done.npz', **dict(zip(('p', 'n', 'uv', 'kind', 'f', 'open', 'behind', 'front'), done)))
    say('done')


def dye(path, atlas, garment, panel_of, wear, base, trim, seed):
    """the colour of a garment that has been worn for years: tape, print and what does not wash out"""
    n, side = atlas.pixels, atlas.side
    yy, xx = np.mgrid[0:n, 0:n]
    q = (np.stack([xx, yy], -1) + .5) / n * side
    broad, fine = finish.cloud((n, n), side, .35, seed), finish.cloud((n, n), side, .06, seed + 1)
    img = np.ones((n, n, 3)) * base
    img *= (1 + .045 * broad + .025 * fine)[..., None]
    img = img * (1 - .22 * np.clip(wear, 0, 1))[..., None] + np.array([.86, .72, .58]) * (.22 * np.clip(wear, 0, 1))[..., None]
    for key in np.unique(panel_of):
        if not key:
            continue
        name = key[len(garment):]
        here = panel_of == key
        p = q[here] - atlas.at[key]
        col = img[here]
        b, f = broad[here], fine[here]
        for lo, hi, where in trim['bands']:
            if name.split('_')[0] in where:
                on = (1 - sew_step(np.maximum(lo - p[:, 1], p[:, 1] - hi), -.001, .001))[:, None]
                col = col * (1 - on) + np.array(trim['tape']) * (1 + .10 * b + .10 * f)[:, None] * on
        if name == 'back':
            text, at, high = trim['print']
            font = ImageFont.truetype(str(HERE.parents[1] / 'game/ui/fonts/BarlowCondensed-ExtraBold.ttf'), 200)
            x0, y0, x1, y1 = font.getbbox(text)
            card = Image.new('L', (x1 - x0 + 8, y1 - y0 + 8)); ImageDraw.Draw(card).text((4 - x0, 4 - y0), text, 255, font)
            ink = np.asarray(card, float) / 255
            k = (y1 - y0) / high
            u, v = card.width * .5 - p[:, 0] * k, (p[:, 1] - at) * k       # the panel is looked at from inside
            ink = ndimage.map_coordinates(ndimage.gaussian_filter(ink, 1.2), [v, u], order=1, cval=0.)
            left = ink * np.clip(1.5 - .75 * np.maximum(f + .5 * b, 0) - 1.4 * wear[here], 0, 1)
            col = col * (1 - left[:, None]) + np.array([.085, .085, .095]) * left[:, None]
        # hems and cuffs have been in everything
        end = p[:, 1] - (trim['long'] if name in ('back', 'front_l', 'front_r') else trim['sleeve'])
        grime = np.zeros(len(p)) if name.startswith('hood') else np.clip(np.exp(end / .11) * (.75 + .30 * b) + .12 * np.clip(b + .4 * f, 0, 2), 0, .9)
        col = col * (1 - .62 * grime[:, None]) + np.array([.17, .135, .10]) * (.45 * grime[:, None])
        img[here] = col
    img = finish.spread(img, panel_of != '')
    lo = np.rint(atlas.at['flat'] / side * n).astype(int)
    img[max(0, lo[1] - 8):lo[1] + 24, max(0, lo[0] - 8):lo[0] + 24] = 1
    im = Image.fromarray((np.clip(img, 0, 1) * 255 + .5).astype('uint8')).resize((n // 2, n // 2), Image.BOX)
    im.save(path, optimize=True)


def make_mari(again=False):
    t0 = time.time()
    say = lambda *a: print(round(time.time() - t0, 1), *a, flush=True)
    m = mari.JACKET
    h, x = kept('mari_jacket', lambda: mari.drape((.024, .0125), say), again)
    c = sew.Cloth(wardrobe.coat(m), wardrobe.coat_seams(m), float(h), density=.62)
    c.place(wardrobe.lay_coat(m, body.SPREAD))
    x = sew.untangle(c, x)
    say('jacket', c.n, 'crossed', int(sew.crossings(c, x).sum()))
    way, w = [body.SPREAD, mari.REST], mari.WADERS

    def legs():
        kw = dict(m=w, B=4e-5, wet=dict(cling=.012, reach=.004))
        return wardrobe.put_on_trousers(way, .0125, say, last=wardrobe.put_on_trousers(way, .024, say, **kw), **kw)
    g, y = kept('mari_legs', legs, again)
    d = sew.Cloth(wardrobe.trousers(w), wardrobe.trouser_seams(w), float(g), density=.45)
    d.place(wardrobe.lay_trousers(w, body.SPREAD))
    j, fr = body.joints(mari.REST)
    who = d.name[d.first]
    for k in 'lr':                  # under the jacket they keep close to the leg
        i = np.flatnonzero(np.char.endswith(who, k) & (y[:, 1] > .60))
        t = (y[i, 1:2] - j['knee_' + k][1]) / (j['hip_' + k][1] - j['knee_' + k][1])
        mid = j['knee_' + k] + (j['hip_' + k] - j['knee_' + k]) * t
        s = 1 - .26 * sew_step(y[i, 1:2], .66, .80)
        y[i] = mid + (y[i] - mid) * np.concatenate([s, np.ones_like(s), s], 1)
    low = d.tri[(y[d.part[d.tri]][..., 1].min(1) < .86) & (y[d.part[d.tri]][..., 1].max(1) > .03)]

    P, F, press = mari.hat()
    x, above = press(x)
    shown = c.tri[above[c.part[c.tri]].min(1) < .016]
    atlas = lay_out(1.62, c, 'jacket_')
    names = np.array(['jacket_' + n for n in c.names])[c.panel]
    f = finish.thin(c, x, 8600, shown)
    e = finish.thin(d, y, 2100, low)
    say('thinned', len(f), len(e))
    fig = Figure(atlas)
    edge = edges_of(c, RIMS)
    hood = np.char.startswith(c.name, 'hood')
    q, T, side = fig.cloth(c, x, f, names, (1., 1., 1.), COAT, lambda f: (edge[c.part[f]].min(1) < .10) | hood[f].all(1), share=mari.share(c, x))
    fig.cloth(d, y, e, None, (.215, .225, .205), COAT, None, on_sheet=False, share=mari.share_legs(d, y))
    fig.sheet(P, F, (.80, .735, .50), PLASTIC, bone=1)
    skull = lambda q: flesh.blend(flesh.cone(q, j['atlas'] + fr['head'] @ [0, .075, -.018], j['atlas'] + fr['head'] @ [0, .090, .022], .086, .076),
                                  flesh.cone(q, j['atlas'] + fr['head'] @ [0, .02, .036], j['atlas'] + fr['head'] @ [0, -.012, .050], .052, .034), .04)
    fig.shape(skull, j['atlas'] + [-.15, -.10, -.15], j['atlas'] + [.15, .22, .17], .014, .5, (.10, .09, .08), HAIR, bone=1)
    throat = lambda q: flesh.cone(q, j['nape'] + [0, -.05, .010], j['atlas'] + [0, .01, .012], .062, .055)
    fig.shape(throat, j['nape'] + [-.12, -.16, -.12], j['nape'] + [.12, .20, .14], .014, .5, (.10, .09, .08), HAIR, bone=0)
    for k in 'rl':
        glove, at, frame, _ = mari.hand(k)
        n = fig.shape(glove, at - .15, at + .15, .003, .042, (.42, .27, .17), COTTON, bone=mari.BONES.index('hand_' + k))
        shape, lo, hi = mari.boot(k)
        say('glove', n, 'boot', fig.shape(shape, lo, hi, .007, .055, (.115, .12, .125), RUBBER, bone=mari.BONES.index('shin_' + k)))
    B, G, place = mari.belt(c, x)
    fig.sheet(B, G, (.25, .175, .12), RUBBER, bone=0)
    for name, (dist, lo, hi, tint) in mari.tools(place).items():
        say(name, fig.shape(dist, lo, hi, .0045, .10, tint, RUBBER, bone=0))
    bands = ((.330, .378, ('back', 'front')), (.205, .250, ('sleeve',)))
    trim = dict(pocket=(.175, .610), snaps=(.10, .70, 7), bands=bands, yoke=.165, tape=(.63, .62, .53), print=('TELEPHONE', .212, .062), long=m['long'], sleeve=m['sleeve'])
    panel_of, wear = write_sheet(STORM / 'figure_mari_relief.png', atlas, 'jacket_', c, x, f, q, T, side, trim, 29)
    dye(STORM / 'figure_mari_dye.png', atlas, 'jacket_', panel_of, wear, np.array([.74, .405, .15]), trim, 31)
    done = fig.done(STORM / 'figure_mari.glb', 'Mari', None, None, size=mari.SIZE, bones=mari.frames())
    np.savez(KEEP / 'mari_done.npz', **dict(zip(('p', 'n', 'uv', 'kind', 'f', 'open', 'behind', 'front'), done)))
    say('done')


def make_waiting(again=False):
    """the coat alone, for a shape in the mist a road away"""
    m = wardrobe.COAT
    h, x = kept('waiting_coat', watcher.drape_waiting, again)
    c = sew.Cloth(wardrobe.coat(m), wardrobe.coat_seams(m), float(h), density=.95)
    c.place(wardrobe.lay_coat(m, body.SPREAD))
    fig = Figure(lay_out(1.86, c, 'coat_'))
    hood = lambda f: np.char.startswith(c.name[f[:, 0]].astype(str), 'hood')
    fig.cloth(c, x, finish.thin(c, x, 1500), None, (.40, .385, .30), COAT, hood, on_sheet=False)
    j, fr = body.joints(watcher.WAIT)
    skull = lambda q: flesh.cone(q, j['nape'] + [0, .02, .01], j['atlas'] + fr['head'] @ [0, .088, .006], .056, .076)
    fig.shape(skull, j['nape'] + [-.15, -.10, -.15], j['atlas'] + [.15, .22, .17], .024, .5, (.05, .05, .05), HAIR)
    fig.done(STORM / 'figure_waiting.glb', 'Waiting', None, None, rays=64)


if __name__ == '__main__':
    KEEP.mkdir(parents=True, exist_ok=True)
    for name in [a for a in sys.argv[1:] if a[0] != '-'] or ['watcher']:
        globals()['make_' + name]('--again' in sys.argv)
