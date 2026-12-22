"""Whoever sits at the desk: a county cardigan over a uniform shirt, pressed trousers and lace-up shoes.

She looks along +z, +x is her left, the floor is at 0 and the pin of the chair at the origin. The operator and the
relief wear the same things. Shoulders, elbows and wrists are where game/world/relief.gd turns them.
"""
import numpy as np

import sew
import wardrobe as wd
from body import bow, unit
from sew import bezier, flip, line

UPPER, FORE = .293, .251
WAIST = np.array([0., .596, 0.])            # she turns about this
SHOULDER = np.array([.171, 1.064, .031])
NECK = np.array([0., 1.189, .057])          # and her head about this
HIP = np.array([.088, .572, -.006])
THIGH, SHIN = .410, .418
CUSHION = .466          # the vinyl under her weight


def arms(right, left, pole=(.64, -1., -.68)):
    """elbows of arms whose wrists are there. The relief's own rule for where an elbow goes"""
    j = {}
    for k, s, w in (('r', -1., right), ('l', 1., left)):
        a = SHOULDER * [s, 1, 1]
        j['shoulder_' + k], j['wrist_' + k] = a, np.asarray(w, float)
        j['elbow_' + k] = bow(a, j['wrist_' + k], UPPER, FORE, np.array(pole) * [s, 1, 1])
    return j


def out():
    """arms held out to both sides, to be dressed"""
    j = {}
    for k, s in (('r', -1.), ('l', 1.)):
        a = SHOULDER * [s, 1, 1]
        e = a + unit([s * .80, -.56, .06]) * UPPER
        j['shoulder_' + k], j['elbow_' + k], j['wrist_' + k] = a, e, e + unit([s * .74, -.62, .20]) * FORE
    return j


def between(a, b, t):
    """on the way from one place of the arms to another, no bone changes its length"""
    j = {}
    for k in 'rl':
        s, e, w = (n + '_' + k for n in ('shoulder', 'elbow', 'wrist'))
        u = unit(unit(a[e] - a[s]) * (1 - t) + unit(b[e] - b[s]) * t)
        v = unit(unit(a[w] - a[e]) * (1 - t) + unit(b[w] - b[e]) * t)
        j[s], j[e] = a[s], a[s] + u * UPPER
        j[w] = j[e] + v * FORE
    return j


# Hands on the front edge of the desk, a little nearer than when she types.
REST = arms((-.110, .845, .380), (.120, .845, .372))


def cones(j, pad=.006, down=0.):
    """a woman of about fifty: what is under the cloth, and how well each part holds it. down: her thighs are still out of the way"""
    rows, grip = [], []

    def put(a, b, ra, rb, g=1., extra=pad):
        rows.append([*a, *b, ra + extra, rb + extra]); grip.append(g)
    put((-.066, .582, -.012), (.066, .582, -.012), .122, .122)
    put((-.052, .665, -.006), (.052, .665, -.006), .112, .112)
    put((-.040, .735, .012), (.040, .735, .012), .110, .110)
    for s in (1, -1):
        put((s * .046, .775, .008), (s * .062, .955, .014), .100, .101)
        put((s * .070, .915, .066), (s * .072, .935, .074), .068, .064)
        put((s * .056, 1.000, .034), (s * .104, 1.052, .022), .074, .056)
        put((s * .058, .900, -.016), (s * .066, 1.030, -.022), .070, .064)
        put((s * .018, 1.108, .012), (s * .140, 1.082, .022), .050, .046, 1.3)
        put((s * .022, 1.140, .022), (s * .125, 1.094, .022), .040, .034, 1.3)
        put(HIP * [s, 1, 1] - [0, down, 0], (s * .100, .526 - down * 1.6, .400), .092, .068)
    put((0, 1.110, .030), (0, 1.235, .054), .056, .050)
    for k in 'rl':
        a, b, c = j['shoulder_' + k], j['elbow_' + k], j['wrist_' + k]
        crook = unit(unit(a - b) + unit(c - b) + 1e-6)
        bent = np.clip((unit(a - b) @ unit(c - b) + .1) / .8, 0, 1)
        b = b - crook * .008 * bent
        slack = 1 - .26 * bent
        put(a, a + (b - a) * .4, .054, .046 * (1 - .12 * bent))
        put(a + (b - a) * .4, b, .046 * (1 - .12 * bent), .038 * slack)
        put(b, b + (c - b) * .28, .038 * slack, .040 * (1 - .2 * bent))
        put(b + (c - b) * .28, c, .040 * (1 - .2 * bent), .026, 1., pad + .003)
        put(c, c + unit(c - b) * .085, .027, .034, .5)
    return np.array(rows), np.array(grip)


# The cardigan: a back, two fronts that button under a deep opening, set-in sleeves, ribbed hem and cuffs.

CARDIGAN = dict(neck=.078, tip=.208, chest=.284, hem=.286, long=.690, pit=.246, lap=.018, drop=.036, deep=.250, sleeve=.540, bicep=.196, wrist=.120, cap=.120)
RIB = .062              # how deep the hem is ribbed
BUTTONS = np.linspace(.272, .652, 5)


def cardigan(m=CARDIGAN):
    P = {}
    N, S, U, H = (m['neck'], -.018), (m['tip'], m['drop']), (m['chest'], m['pit']), (m['hem'], m['long'])
    neck = bezier((0, 0), (.046, 0), N)
    shoulder = line(N, S)
    arm = bezier(S, (m['tip'] - .012, .13), (m['tip'] + .006, m['pit'] - .030), U)
    side = bezier(U, (m['chest'] + .004, .60 * m['long']), H)
    hem = line((0, m['long']), H)
    P['back'] = [('neck_l', neck), ('shoulder_l', shoulder), ('arm_l', arm), ('side_l', side), ('hem_l', hem[::-1]), ('hem_r', flip(hem)),
                 ('side_r', flip(side)[::-1]), ('arm_r', flip(arm)[::-1]), ('shoulder_r', flip(shoulder)[::-1]), ('neck_r', flip(neck)[::-1])]
    C = (-m['lap'], m['deep'])
    farm = bezier(S, (m['tip'] - .024, .12), (m['tip'] - .004, m['pit'] - .030), U)
    lap = [('fneck', bezier(N, (m['neck'] - .006, .085), (.030, .170), C)), ('edge', line(C, (-m['lap'], m['long'] + .006))), ('hem', line((-m['lap'], m['long'] + .006), H)),
           ('side', side[::-1]), ('arm', farm[::-1]), ('shoulder', shoulder[::-1])]
    P['front_l'] = lap
    P['front_r'] = [(k, flip(c)) for k, c in lap]
    s = np.linspace(0, m['bicep'], 64)
    cap = np.stack([s, m['cap'] * np.sin(np.pi * s / (2 * m['bicep'])) ** 2], 1)
    under = bezier((m['bicep'], m['cap']), (m['bicep'] - .018, .36), (m['wrist'], m['sleeve']))
    cuff = line((m['wrist'], m['sleeve']), (0, m['sleeve']))
    for k in 'lr':
        P['sleeve_' + k] = [('capf', cap), ('underf', under), ('cufff', cuff), ('cuffb', flip(cuff)[::-1]), ('underb', flip(under)[::-1]), ('capb', flip(cap)[::-1])]
    return P


def cardigan_seams():
    s = []
    for k in 'lr':
        l = k == 'l'
        f, v = 'front_' + k, 'sleeve_' + k
        s += [(('back', 'shoulder_' + k), (f, 'shoulder'), l), (('back', 'side_' + k), (f, 'side'), l), (('back', 'arm_' + k), (v, 'capb'), l),
              ((f, 'arm'), (v, 'capf'), True), ((v, 'underf'), (v, 'underb'), True)]
    return s


def knit(h):
    """the cardigan as one cloth, not worn yet, and where it lies to be put on"""
    m = CARDIGAN
    P = cardigan(m)
    c = sew.Cloth(P, cardigan_seams(), h, density=.52)
    for n in ('front_l', 'front_r'):
        c.doubled(n, 'edge', .034, 2.2), c.doubled(n, 'fneck', .026, 2.6), c.doubled(n, 'hem', RIB, 1.6)
    for k in ('neck_l', 'neck_r'):
        c.doubled('back', k, .028, 3.)
    for k in ('hem_l', 'hem_r'):
        c.doubled('back', k, RIB, 1.6)
    c.gather(('back', 'front_l', 'front_r'), m['long'] - RIB, m['long'] + .02, .92)
    for n in ('sleeve_l', 'sleeve_r'):
        c.doubled(n, 'cufff', .060, 1.8), c.doubled(n, 'cuffb', .060, 1.8)
        c.gather((n,), m['sleeve'] - .062, m['sleeve'] + .01, .80)
    j = dict(out(), nape=np.array([0, 1.128, .022]))
    x = c.place(wd.lay_coat(m, None, j=j, panels=P))
    c.ply[c.at('front_l', [(0, .3)])] = c.ply.max()
    a, b = (c.at(n, [(0, y) for y in BUTTONS]) for n in ('front_l', 'front_r'))
    return c, x, (np.stack([a, b], 1), np.full(len(a), .8 * h))


def drape_cardigan(sizes=(.024, .0125), say=print, B=2.2e-5, to=REST):
    last, start = None, out()
    for h in sizes:
        c, x, ties = knit(h)
        kw = dict(ties=ties, B=B, drag=1.2, rub=.40, slip=.6)
        if last is None:
            a, g = cones(start, down=.34)
            x, v, f = sew.wear(c, x, body=a, grip=g, frames=30, gravity=0, damp=20, visc=.3, shrink=.3, **kw)
            x, v, f = sew.wear(c, x, v, f, body=a, grip=g, frames=30, damp=3, **kw)
            for i in range(8):          # she sits down
                x, v, f = sew.wear(c, x, v, f, body=cones(start, down=.34 * (1 - i / 8))[0], then=cones(start, down=.34 * (1 - (i + 1) / 8))[0], grip=g, frames=9, damp=2.5, **kw)
            for i in range(12):
                x, v, f = sew.wear(c, x, v, f, body=cones(between(start, to, i / 12))[0], then=cones(between(start, to, (i + 1) / 12))[0], grip=g, frames=9, damp=2.5, **kw)
            x, v, f = sew.wear(c, x, v, f, body=cones(to)[0], grip=g, frames=70, damp=1.5, **kw)
        else:
            x = c.carry(*last)
            a, g = cones(to)
            x, v, f = sew.wear(c, x, None, None, body=a, grip=g, frames=14, damp=10, visc=.3, thick=.5 * h, **kw)
            x, v, f = sew.wear(c, x, v, f, body=a, grip=g, frames=60, damp=1.5, **kw)
        x, v, f = sew.wear(c, x, v, f, body=cones(to)[0], grip=g, frames=14, damp=25, visc=.4, **kw)
        say('cardigan', h, c.n, np.quantile(sew.stretch(c, x), [.01, .5, .99]).round(3), 'speed', np.linalg.norm(v, axis=1).mean().round(4), 'crossed', int(sew.crossings(c, x).sum()), x.min(0).round(3), x.max(0).round(3))
        last = c, x
    return c, x


# County trousers with a pressed crease. She stands up to put them on and sits down in them.

TROUSERS = dict(wd.TROUSERS, waist=.210, hip=.266, crotch=.282, seat=.062, fork=.052, thigh=.300, back=.345, knee=.136, hem=.114, long=1.030)       # cut wide: a thigh spreads on a chair
ANKLE = dict(r=np.array([-.112, .098, .352]), l=np.array([.120, .098, .428]))


def legs(t):
    """joints on the way down: 0 stands, 1 sits"""
    ease = t * t * (3 - 2 * t)
    j = dict(pelvis=np.array([0, .946, 0]) * (1 - ease) + np.array([0, .588, -.012]) * ease)
    for k, s in (('r', -1.), ('l', 1.)):
        j['hip_' + k] = j['pelvis'] + (HIP - [0, .588, -.012]) * [s, 1, 1]
        j['ankle_' + k] = np.array([s * .098, .098, -.010]) * (1 - ease) + ANKLE[k] * ease
        j['knee_' + k] = bow(j['hip_' + k], j['ankle_' + k], THIGH, SHIN, [s * .12, .25 * t, 1.])
    return j


def leg_cones(t, pad=.004):
    j = legs(t)
    rows, grip = [], []

    def put(a, b, ra, rb, g=1.):
        rows.append([*a, *b, ra + pad, rb + pad]); grip.append(g)
    p = j['pelvis']
    put(p + [-.068, -.002, .0], p + [.068, -.002, .0], .118, .118)
    put(p + [-.052, .082, .006], p + [.052, .082, .006], .108, .108)
    for k in 'rl':
        a, b, c = j['hip_' + k], j['knee_' + k], j['ankle_' + k]
        put(a, a + (b - a) * .5, .090, .078)
        put(a + (b - a) * .5, b - (b - a) * .04, .078, .060)
        put(b + (c - b) * .02, b + (c - b) * .30 + [0, 0, -.012], .056, .056)
        put(b + (c - b) * .30 + [0, 0, -.012], c, .056, .038)
        put(c + [0, -.040, -.028], c + [0, -.060, .110], .044, .036, .6)          # shoes
    way = t * t * (3 - 2 * t) - 1       # the chair stands behind her, and her feet stay where they are
    for a in np.linspace(-.20, .20, 8):
        put((a, CUSHION - .040, .400 * way - .21), (a, CUSHION - .040, .400 * way + .205), .036, .036, 1.6)
    return np.array(rows), np.array(grip)


def cloth_trousers(h):
    m = TROUSERS
    c = sew.Cloth(wd.trousers(m), wd.trouser_seams(m), h, density=.34)
    for k in 'lr':
        for q in ('front_', 'back_'):
            c.doubled(q + k, 'hem', .030, 2.4), c.doubled(q + k, 'outer', .012, 1.8), c.doubled(q + k, 'waist', .040, 6.)
    x = c.place(wd.lay_trousers(m, None, j=legs(0.)))
    return c, x, np.unique(np.concatenate([c.part[c.edges[p + '_' + k, 'waist']] for p in ('front', 'back') for k in 'lr']))


def drape_trousers(sizes=(.024, .0125), say=print, B=1.2e-5, steps=20):
    last = None
    for h in sizes:
        c, x, belt = cloth_trousers(h)
        kw = dict(B=B, drag=1., rub=.35, slip=.55)
        held = lambda x, s, t: (belt, x[belt], x[belt] + legs(t)['pelvis'] - legs(s)['pelvis'])
        if last is None:
            a, g = leg_cones(0.)
            thin = a.copy(); thin[:, 6:] *= .35
            x, v, f = sew.wear(c, x, body=thin, then=a, grip=g, frames=40, gravity=0, damp=20, visc=.3, shrink=.2, pins=held(x, 0., 0.), **kw)
            x, v, f = sew.wear(c, x, v, f, body=a, grip=g, frames=30, damp=3, pins=held(x, 0., 0.), **kw)
            for i in range(steps):
                s, t = i / steps, (i + 1) / steps
                x, v, f = sew.wear(c, x, v, f, body=leg_cones(s)[0], then=leg_cones(t)[0], grip=g, frames=8, damp=2.5, pins=held(x, s, t), **kw)
            x, v, f = sew.wear(c, x, v, f, body=leg_cones(1.)[0], grip=g, frames=60, damp=1.5, pins=held(x, 1., 1.), **kw)
        else:
            x = c.carry(*last)
            a, g = leg_cones(1.)
            x, v, f = sew.wear(c, x, None, None, body=a, grip=g, frames=14, damp=10, visc=.3, thick=.5 * h, pins=held(x, 1., 1.), **kw)
            x, v, f = sew.wear(c, x, v, f, body=a, grip=g, frames=50, damp=1.5, pins=held(x, 1., 1.), **kw)
        x, v, f = sew.wear(c, x, v, f, body=leg_cones(1.)[0], grip=g, frames=12, damp=25, visc=.4, pins=held(x, 1., 1.), **kw)
        say('trousers', h, c.n, np.quantile(sew.stretch(c, x), [.01, .5, .99]).round(3), 'speed', np.linalg.norm(v, axis=1).mean().round(4), 'crossed', int(sew.crossings(c, x).sum()), x.min(0).round(3), x.max(0).round(3))
        last = c, x
    return c, x
