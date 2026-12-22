"""What people wear out there, as cut on the table, and where each piece lies on a body with its arms out."""
import numpy as np

from body import joints, unit
from sew import arc, bezier, flip, line

COAT = dict(neck=.088, tip=.232, chest=.312, hem=.390, long=1.075, pit=.285, lap=.045, drop=.034, sleeve=.665, bicep=.222, wrist=.160, cap=.135,
            deep=.078, hood=(.222, .322, .062), ease=1.)
# The same coat after more winters: let out below the pit so that it falls in long folds, a hem that has caught on things,
# and a hood whose edge has a wire in it and does not reach over the brow any more.
SLICKER = dict(COAT, hem=.418, wave=.016, brim=.034)


def cut(c, l):
    """a curve in two, this far along"""
    d = arc(c)
    i = np.searchsorted(d, l)
    p = np.array([[np.interp(l, d, c[:, k]) for k in (0, 1)]])
    return np.concatenate([c[:i], p]), np.concatenate([p, c[i:]])


# Folds it has kept from locker and chair back: where they start and end on the panel, how far they stand out at the
# lower end, and half their width. They run from the pits and the shoulder blades to the hem.
FOLDS = {'back': [((-.045, .30), (-.065, 1.08), .026, .034), ((.045, .26), (.030, 1.08), -.024, .030), ((.130, .28), (.150, 1.08), .028, .036),
                  ((.215, .30), (.245, 1.08), -.024, .032), ((.285, .33), (.335, 1.08), .024, .034), ((-.130, .27), (-.155, 1.08), -.026, .034),
                  ((-.205, .30), (-.250, 1.08), .028, .036), ((-.285, .34), (-.340, 1.08), -.022, .032)],
         'front_l': [((.245, .31), (.300, 1.09), .026, .034), ((.170, .30), (.205, 1.09), -.022, .030), ((.100, .36), (.110, 1.09), .020, .032), ((.300, .33), (.375, 1.09), -.020, .028)],
         'front_r': [((-.255, .30), (-.310, 1.09), .028, .036), ((-.180, .32), (-.200, 1.09), -.024, .032), ((-.095, .40), (-.105, 1.09), .018, .030), ((-.305, .34), (-.380, 1.09), -.018, .028)],
         'sleeve_l': [((.060, .06), (.050, .62), .010, .020), ((-.050, .08), (-.045, .60), -.009, .018), ((.125, .12), (.095, .60), -.009, .018)],
         'sleeve_r': [((.050, .08), (.040, .62), .011, .020), ((-.060, .06), (-.050, .60), .009, .018), ((.000, .10), (-.004, .58), -.010, .018)]}


def folded(name, q, folds=FOLDS):
    """how far the folds of a panel stand out"""
    h = np.zeros(len(q))
    for a, b, high, wide in folds.get(name, ()):
        a, d = np.array(a), np.array(b) - np.array(a)
        l = np.hypot(*d)
        t = (q - a) @ d / l ** 2
        o = (q - a) @ np.array([-d[1], d[0]]) / l
        sleeve = name.startswith('sleeve')
        grow = np.clip(np.minimum(t, 1 - t) / .2 + .1, 0, 1) if sleeve else np.clip(t, 0, 1.1) ** .6
        h += high * grow * np.exp(-(o / wide) ** 2)
    return h


def uneven(c, high, seed):
    """a hem that hangs lower here than there. Its ends stay where the seams are"""
    d = arc(c)
    end = np.clip(np.minimum(d, d[-1] - d) / .05, 0, 1)
    w = .95 * np.sin(d / .071 + seed) + .40 * np.sin(d / .029 + 2.1 * seed) + .12 * np.sin(d / .0085 + 3.7 * seed)
    return c + np.stack([0 * d, high * w * end], 1)


def coat(m):
    """back, two fronts that lap, two sleeves and, if asked for, a hood in two halves"""
    P = {}
    N, S, U = (m['neck'], -.020), (m['tip'], m['drop']), (m['chest'], m['pit'])
    H = (m['hem'], m['long'] - .014)
    neck = bezier((0, 0), (.052, 0), N)
    shoulder = line(N, S)
    arm = bezier(S, (m['tip'] - .014, .15), (m['tip'] + .004, m['pit'] - .035), U)
    side = bezier(U, (m['chest'] + .002, .55 * m['long']), H)
    hem = bezier((0, m['long']), (.2, m['long'] + .002), H)
    nape = m['hood'][2] * .55 if m.get('hood') else .030
    mid, neck = cut(neck, nape)
    worn = m.get('wave', 0)
    P['back'] = [('nape_l', mid), ('neck_l', neck), ('shoulder_l', shoulder), ('arm_l', arm), ('side_l', side), ('hem_l', uneven(hem, worn, 1.)[::-1]), ('hem_r', flip(uneven(hem, worn, 2.3))),
                 ('side_r', flip(side)[::-1]), ('arm_r', flip(arm)[::-1]), ('shoulder_r', flip(shoulder)[::-1]), ('neck_r', flip(neck)[::-1]), ('nape_r', flip(mid)[::-1])]
    C = (0, m['deep'])
    fneck = bezier(N, (m['neck'] - .004, .048), (.045, m['deep'] - .002), C)
    farm = bezier(S, (m['tip'] - .026, .14), (m['tip'] - .006, m['pit'] - .035), U)
    fside = bezier(U, (m['chest'] + .000, .55 * m['long']), H)
    fhem = bezier((-m['lap'], m['long'] + .010), (.15, m['long'] + .010), H)
    lap = [('fneck', fneck), ('lapt', line(C, (-m['lap'], m['deep']))), ('edge', line((-m['lap'], m['deep']), (-m['lap'], m['long'] + .010))), ('hem', fhem),
           ('side', fside[::-1]), ('arm', farm[::-1]), ('shoulder', shoulder[::-1])]
    P['front_l'] = [(k, uneven(c, worn, 4.1) if k == 'hem' else c) for k, c in lap]
    P['front_r'] = [(k, flip(uneven(c, worn, 5.2) if k == 'hem' else c)) for k, c in lap]
    s = np.linspace(0, m['bicep'], 64)
    cap = np.stack([s, m['cap'] * np.sin(np.pi * s / (2 * m['bicep'])) ** 2], 1)
    under = bezier((m['bicep'], m['cap']), (m['bicep'] - .035, .36), (m['wrist'], m['sleeve']))
    cuff = line((m['wrist'], m['sleeve']), (0, m['sleeve']))
    for k in 'lr':
        P['sleeve_' + k] = [('capf', cap), ('underf', under), ('cufff', cuff), ('cuffb', flip(cuff)[::-1]), ('underb', flip(under)[::-1]), ('capb', flip(cap)[::-1])]
    if m.get('hood'):
        w, t, g = m['hood']         # depth, height and half the strip that runs over the crown
        ln, lf = arc(neck)[-1], arc(fneck)[-1]
        b = m.get('brim', 0.)
        back = (lf + ln, .008)
        crown = np.concatenate([bezier(back, (w + .030, -.10), (w + .034, -.22), (w - .035, -t + .040)), bezier((w - .035, -t + .040), (w - .085, -t - .008), (.070 + b, -t - .004), (-.036 + b, -t + .016))[1:]])
        face = bezier((-.036 + b, -t + .016), (-.026 + b, -.22), (-.010 + .8 * b, -.09), (-.030, .0))
        half = [('front', line((0, 0), (lf, .006))), ('nape', line((lf, .006), back)), ('crown', crown), ('face', face), ('throat', line((-.030, .0), (0, 0)))]
        P['hood_l'] = half
        P['hood_r'] = [(k, flip(c)) for k, c in half]
        l = arc(crown)[-1]
        strip = bezier((g * .55, 0), (g * 1.05, l * .3), (g * 1.10, l * .7), (g * .92, l))
        P['hood_m'] = [('nape_l', line((0, 0), (g * .55, 0))), ('crown_l', strip), ('face', line((g * .92, l), (-g * .92, l))), ('crown_r', flip(strip)[::-1]), ('nape_r', line((-g * .55, 0), (0, 0)))]
    return P


def coat_seams(m):
    s = []
    for k in 'lr':
        l = k == 'l'
        f, v = 'front_' + k, 'sleeve_' + k
        s += [(('back', 'shoulder_' + k), (f, 'shoulder'), l), (('back', 'side_' + k), (f, 'side'), l), (('back', 'arm_' + k), (v, 'capb'), l),
              ((f, 'arm'), (v, 'capf'), True), ((v, 'underf'), (v, 'underb'), True)]
        if m.get('hood'):
            s += [((f, 'fneck'), ('hood_' + k, 'front'), True), (('back', 'neck_' + k), ('hood_' + k, 'nape'), l), (('hood_' + k, 'crown'), ('hood_m', 'crown_' + k), not l), (('back', 'nape_' + k), ('hood_m', 'nape_' + k), False)]
    return s


def lay_coat(m, pose, over=.006, j=None, panels=None):
    """panel -> its place in space and the way out. j: joints of somebody who has none of the poses of body.py"""
    j = joints(pose)[0] if j is None else j
    nape = j['nape'] + np.array([0, .020, -.045])
    P = dict(coat(m) if panels is None else panels)
    side = dict(P['back'])['side_l']

    def half(y):                    # half the back at this height
        return np.interp(y, side[:, 1], side[:, 0], left=m['chest'], right=m['hem'])

    def trunk(q, front, s):
        x, y = q[:, 0], q[:, 1]
        w = half(y)
        a = np.clip(x / w, -1.2, 1.2) * np.pi / 2
        # an oval of the right girth, flattened towards the shoulders
        flat = np.clip((y - .0) / .24, 0, 1) ** .7
        rx = w * 2 / np.pi * 1.16
        rz = w * 2 / np.pi * .82 * (.10 + .90 * flat)
        rx = rx * flat + (1 - flat) * w * 1.0
        px = rx * np.sin(a) * flat + x * (1 - flat)
        pz = rz * np.cos(a)
        c = nape + [0, 0, .045]
        if front:
            z = c[2] + pz + (over if s > 0 else 0) * (x * s < m['chest'] * .5) + .012
            return np.stack([c[0] + px, nape[1] - y, z], 1), np.stack([np.sin(a), 0 * a, np.cos(a)], 1)
        return np.stack([c[0] + px, nape[1] - y, c[2] - pz], 1), np.stack([np.sin(a), 0 * a, -np.cos(a)], 1)

    def sleeve(k):
        s = 1 if k == 'l' else -1
        a, b, c = j['shoulder_' + k], j['elbow_' + k], j['wrist_' + k]
        l1, l2 = np.linalg.norm(b - a), np.linalg.norm(c - b)

        def go(q):
            x, y = q[:, 0], q[:, 1]
            w = np.interp(y, [0, m['cap'], m['sleeve']], [m['bicep'], m['bicep'], m['wrist']])
            t = x / w * np.pi
            at = (y - .020)[:, None]
            d = unit(unit(b - a) + (unit(c - b) - unit(b - a)) * np.clip((at - l1 + .06) / .12, 0, 1))
            mid = np.where(at < l1, a + unit(b - a) * at, b + unit(c - b) * (at - l1))
            up = unit(np.array([0, 1., 0]) - d * d[:, 1:2])
            fwd = np.cross(d, up) * s
            way = np.cos(t)[:, None] * up + np.sin(t)[:, None] * fwd
            return mid + way * (w / np.pi)[:, None], way
        return go

    def hood(s):
        def go(q):
            x, y = q[:, 0] * s, q[:, 1]
            t = m['hood'][1]
            bulge = np.sqrt(np.clip(np.sin(np.pi * np.clip(-y / t, 0, 1) ** .8) * .75 + .25 * (y > -t * .6), 0, 1))
            z = nape[2] + .172 - x
            return np.stack([nape[0] + s * (.030 + .082 * bulge), nape[1] + .015 - y, z], 1), np.stack([np.full(len(x), s * 1.), 0 * x, 0 * x], 1)
        return go

    def strip(q):
        way = dict(P['hood_l'])['crown']
        d = arc(way)
        x, y = np.interp(q[:, 1], d, way[:, 0]), np.interp(q[:, 1], d, way[:, 1])
        k = np.gradient(np.interp(np.linspace(0, d[-1], 200), d, way[:, 0])), np.gradient(np.interp(np.linspace(0, d[-1], 200), d, way[:, 1]))
        tx, ty = (np.interp(q[:, 1], np.linspace(0, d[-1], 200), c) for c in k)
        n = unit(np.stack([0 * x, -tx * -1, ty * -1], 1))
        return np.stack([nape[0] + q[:, 0], nape[1] + .015 - y, nape[2] + .172 - x], 1), np.where(n[:, 1:2] < -.5, -n, n)
    where = {'back': lambda q: trunk(q, False, 0), 'front_l': lambda q: trunk(q, True, 1), 'front_r': lambda q: trunk(q, True, -1),
             'sleeve_l': sleeve('l'), 'sleeve_r': sleeve('r')}
    if m.get('hood'):
        where.update(hood_l=hood(1), hood_r=hood(-1), hood_m=strip)
    return where


TROUSERS = dict(waist=.235, hip=.262, crotch=.268, seat=.052, fork=.050, thigh=.172, back=.202, knee=.128, hem=.116, long=1.045, slack=.012)


def trousers(m):
    """two legs, each with a front and a back. x runs from the outer seam at 0 to the inner one, y down from the waist"""
    P = {}
    C, L, K = m['crotch'], m['long'], m['crotch'] + .345
    for piece, wide, fork, rise in (('front', m['thigh'], m['fork'], 0.), ('back', m['back'], m['fork'] * 1.9, m['seat'])):
        top = m['hip'] * .5 * (.98 if piece == 'front' else 1.03)
        knee, hem = m['knee'] - (.006 if piece == 'front' else -.006), m['hem'] - (.006 if piece == 'front' else -.006)
        mid = wide * .5
        outer = bezier((mid - top + .010, 0), (mid - wide * .56, C * .7), (mid - wide * .52, C + .10), (mid - knee, K))
        outer = np.concatenate([outer, line((mid - knee, K), (mid - hem, L))[1:]])
        inner = np.concatenate([line((mid + hem, L), (mid + knee, K)), bezier((mid + knee, K), (mid + wide * .60, C + .16), (mid + top + fork * .92, C + .05), (mid + top + fork, C))[1:]])
        rise_ = bezier((mid + top + fork, C), (mid + top + fork * .35, C - .004), (mid + top - .002, C - .055), (mid + top - .022 - rise * .3, -rise))
        half = [('waist', line((mid + top - .022 - rise * .3, -rise), (mid - top + .010, 0))), ('outer', outer), ('hem', line((mid - hem, L), (mid + hem, L))), ('inner', inner), ('rise', rise_)]
        P[piece + '_l'] = [(k, flip(c)) for k, c in half]
        P[piece + '_r'] = half
    return P


def trouser_seams(m):
    s = []
    for k in 'lr':
        s += [(('front_' + k, 'outer'), ('back_' + k, 'outer'), False), (('front_' + k, 'inner'), ('back_' + k, 'inner'), False)]
    return s + [(('front_l', 'rise'), ('front_r', 'rise'), False), (('back_l', 'rise'), ('back_r', 'rise'), False)]


def lay_trousers(m, pose, j=None):
    """each leg round its own bones, both together round the hips"""
    j = joints(pose)[0] if j is None else j
    P = dict(trousers(m))
    waist = j['pelvis'] + [0, .105, 0]

    def leg(piece, k):
        s = 1 if k == 'l' else -1
        e = dict(P[piece + '_r'])
        front = piece == 'front'
        ring = [e['outer'], e['inner'][::-1]]
        a, b, c = j['hip_' + k], j['knee_' + k], j['ankle_' + k]

        def go(q):
            x, y = q[:, 0] * -s, q[:, 1]
            lo = np.interp(y, ring[0][:, 1], ring[0][:, 0])
            hi = np.where(y < m['crotch'], np.interp(y, e['rise'][::-1][:, 1], e['rise'][::-1][:, 0]), np.interp(y, ring[1][:, 1], ring[1][:, 0]))
            t = np.clip((x - lo) / np.maximum(hi - lo, .02), 0, 1)          # 0 outside, 1 inside
            w = hi - lo
            h = waist[1] - y
            at = np.stack([np.interp(h, [c[1], b[1], a[1]], [q_[i] for q_ in (c, b, a)]) for i in range(3)], 1)
            low = np.clip((y - m['crotch'] + .10) / .14, 0, 1)
            r = w / np.pi * 1.12
            ang = np.pi * (t - .5)                          # from the outer seam over the front to the inner one
            leg_x, leg_z = -np.sin(ang) * r * s, np.cos(ang) * r * (1 if front else -1)
            # higher up both legs make one oval, open towards the middle
            R = np.pi * .5 * (1 - t)
            hip_x, hip_z = np.sin(R) * .182 * s, np.cos(R) * .128 * (1 if front else -1)
            px = (at[:, 0] + leg_x) * low + (waist[0] + hip_x) * (1 - low)
            pz = (at[:, 2] + leg_z) * low + (waist[2] - .006 + hip_z) * (1 - low)
            out = np.stack([leg_x * low + hip_x * (1 - low), 0 * h, leg_z * low + hip_z * (1 - low)], 1)
            return np.stack([px, h, pz], 1), unit(out)
        return go
    return {p + '_' + k: leg(p, k) for p in ('front', 'back') for k in 'lr'}


def snaps(c, m, heights, gap=.004):
    """both fronts held together along the middle, and the hood under the chin"""
    a = c.at('front_l', [(0, y) for y in heights])
    b = c.at('front_r', [(0, y) for y in heights])
    if m.get('hood'):
        for y in (-.010, -.040, -.070):
            a = np.r_[a, c.at('hood_l', [(-.006, y)])]
            b = np.r_[b, c.at('hood_r', [(.006, y)])]
    return np.stack([a, b], 1), np.full(len(a), gap)


def put_on_trousers(way, h, say=print, m=TROUSERS, density=.45, B=2.4e-5, wet=dict(cling=.03, reach=.006), frames=9, steps=8, last=None, **kw):
    """pull them on over a body that grows into them, then go through the poses. returns the cloth and its place"""
    import sew
    from body import between, cones
    c = sew.Cloth(trousers(m), trouser_seams(m), h, density=density)
    for k in 'lr':
        for q in ('front_', 'back_'):
            c.doubled(q + k, 'hem', .030, 2.6), c.doubled(q + k, 'outer', .012, 1.8), c.doubled(q + k, 'waist', .040, 6.)
    x = c.place(lay_trousers(m, way[0]))
    belt = np.unique(np.concatenate([c.part[c.edges[p + '_' + k, 'waist']] for p in ('front', 'back') for k in 'lr']))

    def held(x, p, q):              # the belt goes where the hips go
        a, b = joints(p), joints(q)
        go = lambda j, f: (x[belt] - a[0]['pelvis']) @ a[1]['pelvis'] @ f['pelvis'].T + j['pelvis']
        return belt, go(*a), go(*b)
    kw = dict(dict(B=B, drag=.8), **kw)
    if last is None:
        a, g = cones(way[0])
        thin = a.copy(); thin[:, 6:] *= .35
        x, v, f = sew.wear(c, x, body=thin, then=a, grip=g, frames=40, gravity=0, damp=20, visc=.3, shrink=.2, pins=held(x, way[0], way[0]), **kw)
        x, v, f = sew.wear(c, x, v, f, body=a, grip=g, frames=30, damp=3, pins=held(x, way[0], way[0]), **kw)
        for p, q in zip(way, way[1:]):
            for i in range(steps):
                s, t = between(p, q, i / steps), between(p, q, (i + 1) / steps)
                x, v, f = sew.wear(c, x, v, f, body=cones(s)[0], then=cones(t)[0], grip=g, frames=frames, damp=2.5, pins=held(x, s, t), **kw)
        x, v, f = sew.wear(c, x, v, f, body=cones(way[-1])[0], grip=g, frames=60, damp=1.5, pins=held(x, way[-1], way[-1]), **wet, **kw)
    else:
        x = c.carry(*last)
        a, g = cones(way[-1])
        x, v, f = sew.wear(c, x, None, None, body=a, grip=g, frames=14, damp=10, visc=.3, thick=.5 * h, pins=held(x, way[-1], way[-1]), **kw)
        x, v, f = sew.wear(c, x, v, f, body=a, grip=g, frames=50, damp=1.5, pins=held(x, way[-1], way[-1]), **wet, **kw)
    x, v, f = sew.wear(c, x, v, f, body=cones(way[-1])[0], grip=g, frames=12, damp=25, visc=.4, pins=held(x, way[-1], way[-1]), **wet, **kw)
    say('trousers', h, c.n, np.quantile(sew.stretch(c, x), [.01, .5, .99]).round(3), 'speed', np.linalg.norm(v, axis=1).mean().round(4), 'crossed', int(sew.crossings(c, x).sum()))
    return c, x
