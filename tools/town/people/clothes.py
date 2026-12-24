"""What they wear: patterns cut to somebody's own girth, put on with the arms out, and carried into the pose.

Patterns of coat, trousers and cardigan are those of tools/storm/figure. Everything is kept by hang.kept().
"""
import numpy as np

import hang
import seated as chair
import sew
import wardrobe as wd
from bodies import PEOPLE, STAND, between, cones, joints, standing, unit
from hang import kept, tell, wear
from scipy.spatial import ConvexHull
from sew import bezier, flip, line

ARM = .293 + .251               # of the woman for whom the cardigan was cut


def plain_pose(b, p):
    """the same pose without places for the hands, so that it can be reached step by step"""
    j, _ = joints(b, p)
    q = {k: v for k, v in p.items() if not k.startswith(('grip_', 'pole_', 'thigh_', 'shin_'))}
    for s in 'lr':
        q['arm_' + s] = unit(j['elbow_' + s] - j['shoulder_' + s])
        q['fore_' + s] = unit(j['wrist_' + s] - j['elbow_' + s])
    return q


def out(b, p, wide=.74):
    """the same legs and trunk upright, both arms held out"""
    q = plain_pose(b, p)
    for s, k in ((1, 'l'), (-1, 'r')):
        q['arm_' + k] = unit([s * wide, -.62, .06]); q['fore_' + k] = unit([s * wide * .9, -.66, .20])
    return q


def girth(b, p, y, pad=.012):
    """round the trunk at this height"""
    c, _ = cones(b, p, pad=pad, hands=False, shoes=False)
    j, _ = joints(b, p)
    pts = []
    a = np.linspace(0, 2 * np.pi, 48)
    for r in c:
        mid = (r[:3] + r[3:6]) / 2
        near = min(np.linalg.norm(mid - (j['shoulder_' + s] + j['elbow_' + s]) / 2) for s in 'lr') < .10 or min(np.linalg.norm(mid - (j['wrist_' + s] + j['elbow_' + s]) / 2) for s in 'lr') < .12
        if near:
            continue
        for t in np.linspace(0, 1, 7):
            m, R = r[:3] + (r[3:6] - r[:3]) * t, r[6] + (r[7] - r[6]) * t
            d = abs(m[1] - y)
            if d < R:
                pts.append(m[[0, 2]] + np.sqrt(R * R - d * d) * np.stack([np.cos(a), np.sin(a)], 1))
    q = np.concatenate(pts)
    h = q[ConvexHull(q).vertices]
    return np.linalg.norm(h - np.roll(h, -1, 0), axis=1).sum()


def carry_on(name, cut, b, way, sizes, say, steps=14, wet=None, frames=9, body=None, floor=-99., rest=64, **kw):
    """way: poses from arms out to the last. cut(h) gives cloth, place, ties and pins(x, pose, pose) or None"""
    body = body or (lambda p: cones(b, p))
    last = None
    wet = wet or {}
    for h in sizes:
        c, x, ties, pins = cut(h)
        k = dict(dict(rub=.40, slip=.6, drag=1.2, floor=floor), **kw)
        if ties is not None:
            k['ties'] = ties
        hold = (lambda x, p, q: dict(pins=pins(x, p, q))) if pins else (lambda x, p, q: {})
        if last is None:
            a, g = body(way[0])
            x, v, f = wear(c, x, body=a, grip=g, frames=34, gravity=0, damp=20, visc=.3, shrink=.35, **hold(x, way[0], way[0]), **k)
            x, v, f = wear(c, x, v, f, body=a, grip=g, frames=26, damp=3, **hold(x, way[0], way[0]), **k)
            for p, q in zip(way, way[1:]):
                for i in range(steps):
                    s, t = between(p, q, i / steps), between(p, q, (i + 1) / steps)
                    x, v, f = wear(c, x, v, f, body=body(s)[0], then=body(t)[0], grip=g, frames=frames, damp=2.5, **hold(x, s, t), **k)
            a, g = body(way[-1])
            x, v, f = wear(c, x, v, f, body=a, grip=g, frames=rest, damp=1.5, **hold(x, way[-1], way[-1]), **wet, **k)
        else:
            x = c.carry(*last)
            a, g = body(way[-1])
            x, v, f = wear(c, x, body=a, grip=g, frames=14, damp=10, visc=.3, thick=.5 * h, **hold(x, way[-1], way[-1]), **k)
            x, v, f = wear(c, x, v, f, body=a, grip=g, frames=56, damp=1.5, **hold(x, way[-1], way[-1]), **wet, **k)
        x, v, f = wear(c, x, v, f, body=a, grip=g, frames=14, damp=25, visc=.4, **hold(x, way[-1], way[-1]), **wet, **k)
        say(name, c, x, v)
        last = c, x
    return c, x


def pack(c, x):
    return dict(x=x[c.part], uv=c.uv, f=c.tri, panel=c.name, part=c.part)


def knitted(b, p, h, long=.66, ease=1.07, sleeve=1., buttons=True):
    """a cardigan cut for somebody"""
    k = b.k
    up = standing(b)
    j, _ = joints(b, up)
    nape = j['nape'][1] + .020
    arm = (b.upper + b.fore) / ARM
    chest = max(girth(b, up, y, .024) for y in np.linspace(j['ribs'][1] - .02, j['ribs'][1] + .12 * k, 4)) / 4 * ease
    seat = max(girth(b, up, y, .026) for y in np.linspace(nape - long + .02, j['loin'][1] + .05, 6)) / 4 * ease
    half = np.abs(j['shoulder_l'][0])
    print('cut: chest %.3f hem %.3f half shoulder %.3f' % (chest, seat, half))
    m = dict(chair.CARDIGAN, neck=.076, tip=half + .034, chest=chest, hem=seat, long=long, pit=.240 * k + .030, deep=.225, sleeve=chair.CARDIGAN['sleeve'] * arm * sleeve + .01,
             bicep=.196 * max(b.limbs, .9) * k ** .5, wrist=.118, cap=.112)
    P = chair.cardigan(m)
    c = sew.Cloth(P, chair.cardigan_seams(), h, density=.50)
    for n in ('front_l', 'front_r'):
        c.doubled(n, 'edge', .034, 2.2), c.doubled(n, 'fneck', .026, 2.6), c.doubled(n, 'hem', .055, 1.6)
    for n in ('neck_l', 'neck_r'):
        c.doubled('back', n, .028, 3.)
    for n in ('hem_l', 'hem_r'):
        c.doubled('back', n, .055, 1.6)
    c.gather(('back', 'front_l', 'front_r'), long - .055, long + .02, .97)
    for n in ('sleeve_l', 'sleeve_r'):
        c.doubled(n, 'cufff', .050, 1.8), c.doubled(n, 'cuffb', .050, 1.8)
        c.gather((n,), m['sleeve'] - .052, m['sleeve'] + .01, .82)
    x = c.place(wd.lay_coat(m, None, j=joints(b, p)[0], panels=P))
    c.ply[c.at('front_l', [(0, .3)])] = c.ply.max()
    ties = None
    if buttons:
        ys = np.linspace(m['deep'] + .02, long - .05, 5)
        a, d = (c.at(n, [(0, y) for y in ys]) for n in ('front_l', 'front_r'))
        ties = np.stack([a, d], 1), np.full(len(a), .8 * h)
    return c, x, ties, None


def skirt(b, p, h, top=.045, hem=.36, flare=1.35, density=.24, wide=1.03, full=1., waves=11):
    """a front and a back from the waist down, held at the waist. full: how much wider it is than what it is
    gathered to, in so many waves"""
    j, _ = joints(b, standing(b))
    waist = j['loin'][1] + top
    w = girth(b, standing(b), waist) / 4 * wide
    w = max(w, girth(b, standing(b), j['pelvis'][1]) / 4 * .98)
    long = waist - hem
    H = w * flare
    side = bezier((w, 0), (w * 1.05, long * .35), (H, long))
    half = [('waist', line((-w, 0), (w, 0))), ('side_l', side), ('hem', bezier((H, long), (0, long + .012), (-H, long))), ('side_r', flip(side)[::-1])]
    P = {'back': half, 'front': half}
    c = sew.Cloth(P, [(('back', 'side_l'), ('front', 'side_l'), False), (('back', 'side_r'), ('front', 'side_r'), False)], h, density=density)
    for n in P:
        c.doubled(n, 'hem', .030, 2.2), c.doubled(n, 'waist', .030, 5.)
    mid = joints(b, p)[0]['loin']

    def place(front):
        def go(q):
            r = np.interp(q[:, 1], side[:, 1], side[:, 0])
            a = q[:, 0] / r * np.pi / 2
            s = 1 if front else -1
            rx, rz = r * 2 / np.pi * 1.10, r * 2 / np.pi * .92
            if full > 1:
                ripple = np.sqrt(2 * (full ** 2 - 1)) / waves
                g = (1 + ripple * np.sin(waves * (a if front else np.pi - a) + 1.1 * np.sin(2 * a))) / full
                rx, rz = rx * g, rz * g
            way = np.stack([np.sin(a), 0 * a, s * np.cos(a)], 1)
            return np.stack([mid[0] + rx * np.sin(a), waist - q[:, 1], mid[2] + s * rz * np.cos(a)], 1), way
        return go
    x = c.place({'back': place(False), 'front': place(True)})
    belt = np.unique(np.concatenate([c.part[c.edges[n, 'waist']] for n in P]))

    def pins(x, p, q):
        a, d = joints(b, p), joints(b, q)
        go = lambda j_, f_: (x[belt] - a[0]['pelvis']) @ a[1]['pelvis'] @ f_['pelvis'].T + j_['pelvis']
        return belt, go(*a), go(*d)
    return c, x, None, pins


def oilskin(b, p, h, long=1.075, hood=True, ease=1.16, wide=1.25, sleeve=1., shut='', density=.62, tight=1., brim=0.):
    """the county's rain coat, cut for somebody"""
    k = b.k
    up = standing(b)
    j, _ = joints(b, up)
    chest = max(girth(b, up, y, .022) for y in np.linspace(j['loin'][1], j['ribs'][1] + .12 * k, 5)) / 4 * ease
    half = np.abs(j['shoulder_l'][0])
    print('cut: chest %.3f half shoulder %.3f' % (chest, half))
    q = min(1., k) ** .75                   # a child's
    least = .29 * q
    m = dict(wd.COAT, neck=.088 * q, tip=half + .056 * q, chest=max(chest, least), hem=max(chest, least) * wide, long=long, pit=.270 * k + .02, sleeve=.665 * (b.upper + b.fore) / (.300 + .258) * sleeve, bicep=.222 * max(b.limbs, .9) * q,
             wrist=.160 * q, cap=.135 * q, deep=.078 * q, lap=.045 * q, drop=.034 * q, hood=tuple(np.array(wd.COAT['hood']) * (b.head * 1.03 if q < 1 else 1.) * [tight, tight, tight ** 2]) if hood else None, wave=.010 * q, brim=brim)
    P = wd.coat(m)
    c = sew.Cloth(P, wd.coat_seams(m), h, density=density)
    for n in ('front_l', 'front_r'):
        c.doubled(n, 'edge', .040, 2.4), c.doubled(n, 'hem', .030, 2.2)
    for n in ('hem_l', 'hem_r'):
        c.doubled('back', n, .030, 2.2)
    for n in ('sleeve_l', 'sleeve_r'):
        c.doubled(n, 'cufff', .035, 2.4), c.doubled(n, 'cuffb', .035, 2.4)
    if hood:
        for n in ('hood_l', 'hood_r'):
            c.doubled(n, 'face', .025, 3.)
        c.doubled('hood_m', 'face', .025, 3.)
    x = c.place(wd.lay_coat(m, None, j=joints(b, p)[0], panels=P))
    ties = wd.snaps(c, m, np.linspace(.12, long * .72, 6))
    held = []
    for k_ in shut:                         # a cuff whose end he holds in his fist, from the inside
        n = 'sleeve_' + k_
        w = np.linspace(-(m['wrist'] - .008), m['wrist'] - .008, 21)
        a = np.array(c.at(n, [(q, m['sleeve'] - .010) for q in w]))
        held.append((k_, a, np.linspace(-np.pi, np.pi, 21)))
    if not held:
        return c, x, ties, None

    def there(q):
        """where the cuffs are in a pose"""
        j_, _ = joints(b, q)
        out_ = []
        for k_, a, w in held:
            d = unit(np.asarray(q.get('hand_' + k_, j_['wrist_' + k_] - j_['elbow_' + k_]), float))
            u = unit(np.cross(d, [.3, .2, 1.])); v = np.cross(d, u)
            r = .017 + .007 * np.sin(5 * w)
            out_.append(j_['wrist_' + k_] + d * .128 * b.k + (r * np.cos(w))[:, None] * u + (r * np.sin(w))[:, None] * v + d * (.006 * np.sin(3 * w))[:, None])
        return np.concatenate(out_)
    i = np.concatenate([a for _, a, _ in held])
    return c, x, ties, lambda x_, p_, q_: (i, x_[i] if p_ is q_ else there(p_), there(q_))


def slacks(b, p, h, ease=1.):
    """trousers, held at the waist"""
    k = b.k
    up = standing(b)
    j, _ = joints(b, up)
    hip = girth(b, up, j['pelvis'][1] - .02) / 4 * 1.06 * ease
    leg = b.thigh + b.shin
    m = dict(wd.TROUSERS, waist=hip * .93, hip=hip, crotch=.262 * k + .02 * (b.seat - 1), thigh=.172 * hip / .262, back=.202 * hip / .262, knee=.128 * b.limbs ** .5 * k ** .5, hem=.116 * k ** .3, long=(leg + b.foot * .75) + .105 * k)
    c = sew.Cloth(wd.trousers(m), wd.trouser_seams(m), h, density=.42)
    for s in 'lr':
        for q in ('front_', 'back_'):
            c.doubled(q + s, 'hem', .030, 2.6), c.doubled(q + s, 'outer', .012, 1.8), c.doubled(q + s, 'waist', .040, 6.)
    x = c.place(wd.lay_trousers(m, None, j=joints(b, p)[0]))
    belt = np.unique(np.concatenate([c.part[c.edges[n + '_' + s, 'waist']] for n in ('front', 'back') for s in 'lr']))

    def pins(x, p, q):
        a, d = joints(b, p), joints(b, q)
        go = lambda j_, f_: (x[belt] - a[0]['pelvis']) @ a[1]['pelvis'] @ f_['pelvis'].T + j_['pelvis']
        return belt, go(*a), go(*d)
    return c, x, None, pins


CUTS = dict(knitted=knitted, skirt=skirt, oilskin=oilskin, slacks=slacks)


def _made_of(who, pose, what, *a, **kw):
    import cast
    import inspect
    return inspect.getsource(CUTS[what]) + inspect.getsource(getattr(cast, pose)) + inspect.getsource(carry_on) + inspect.getsource(cones) + inspect.getsource(girth) + repr(vars(PEOPLE[who]))


@lambda make: kept(make, _made_of)
def worn(who, pose, what, sizes=(.024, .0125), cut=(), wet=(), steps=14, B=3e-5, pad=.012, say=tell, **kw):
    """who in a pose of cast.py puts something on"""
    import cast
    b, p, *first = getattr(cast, pose)()
    way = [out(b, p), plain_pose(b, p)]
    if first:           # somebody whose legs are given by the way they go
        way = [first[0], dict(hang.plain(b, p), hand_l=p['hand_l'], hand_r=p['hand_r'])]
    make = lambda h: CUTS[what](b, way[0], h, **dict(cut))
    body = lambda q: cones(b, q, pad=pad)
    c, x = carry_on('%s %s' % (pose, what), make, b, way, sizes, say, steps=steps, wet=dict(wet), B=B, body=body, floor=.002, **kw)
    return pack(c, x)


# What has been cut for whom
JACKET = ('owen', 'owen_crouches', 'oilskin'), dict(cut=(('long', .62), ('hood', True), ('ease', 1.30), ('wide', 1.26), ('sleeve', 1.14), ('density', .42), ('tight', .90), ('brim', -.026)), steps=18, pad=.012, B=1.7e-5)
LYLE_COAT = ('lyle', 'lyle_stands', 'oilskin'), dict(cut=(('long', 1.05), ('hood', False), ('ease', 1.24), ('wide', 1.42), ('sleeve', 1.19), ('shut', 'l'), ('density', .62)), steps=14, pad=.022, B=4.2e-5)
SOL_COAT = ('sol', 'sol_stands', 'oilskin'), dict(cut=(('long', 1.20), ('hood', False), ('ease', 1.20), ('wide', 1.36), ('sleeve', 1.17), ('shut', 'lr'), ('density', .60)), steps=14, pad=.020, B=3.4e-5)
DELL_COAT = ('dell', 'dell_stands', 'oilskin'), dict(cut=(('long', .92), ('hood', False), ('ease', 1.13), ('wide', 1.08), ('sleeve', 1.13), ('shut', 'lr'), ('density', .50)), steps=18, pad=.020, B=3e-5)


# The woman in the cardigan. The patterns, the body and the chair are those of tools/storm/figure/seated.py:
# she looks along +z, the floor is at 0, the cushion at chair.CUSHION and the hip nearly over the origin.
LEAN = dict(bed=13., desk=5.)


def tipped(q, how, back=False):
    """bent forward about the waist"""
    a = np.radians(LEAN[how])
    m = np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]])
    return (np.asarray(q, float) - chair.WAIST) @ (m if back else m.T) + chair.WAIST


# where her wrists are once she is bent
WRISTS = dict(bed=((-.085, .665, .285), (.185, .672, .500)), desk=((-.075, .690, .262), (.060, .690, .268)))


def her_arms(how):
    r, l = (tipped(np.array(w), how, True) for w in WRISTS[how])
    return chair.arms(r, l)


def her_arm_at(at=(.16, .455, -3.77), his=(.25, .55, -4.85)):
    """her left forearm in the measures of whoever lies there: where the chair stands and where his hip is, both turned
    by PI (room six). For hang.asleep(beside=)"""
    j = her_arms('bed')
    e, w = (tipped(j[k], 'bed') - [0, chair.CUSHION, 0] for k in ('elbow_l', 'wrist_l'))
    go = lambda q: np.array([his[0] - at[0] + q[0], at[1] - his[1] + q[1], q[2] - at[2] + his[2]])
    e, w = go(e), go(w)
    hand = w + [.012, -.052, .120]
    return tuple(tuple(float(round(v, 4)) for v in r) for r in ([*(w + (e - w) * .80), *w, .046, .040], [*w, *hand, .036, .044]))


def _hers(how):
    import inspect
    return inspect.getsource(chair) + repr(WRISTS[how]) + repr(LEAN[how])


@lambda make: kept(make, _hers)
def woman(how):
    """her cardigan, bent with her"""
    c, x = chair.drape_cardigan(to=her_arms(how))
    d = pack(c, x)
    d['x'] = tipped(d['x'], how)
    return d


@lambda make: kept(make, lambda: '1')
def womans_trousers():
    return pack(*chair.drape_trousers(steps=14))
