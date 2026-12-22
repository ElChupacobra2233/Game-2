"""Whoever leans in behind the chair on CAM 03: bent from the hips, the hood beside the dispatcher's ear, looking over her
shoulder at what she writes, one hand on the top edge of her chair back.

The coat is the one of the figure in the lot. Axes as in body.py, the feet point along +z.
"""
import numpy as np

import body
import sew
import wardrobe as wd
from body import unit

STAND = dict(pelvis=(.010, .935, -.078), hips=(-4.3, 25.6, 1.), loin=(4., 11.9, .5), ribs=(13.9, 11.9, 1.), neck=(2.5, 7.7, 2.), head=(-9.1, -22., 5.),
             shrug_l=(.006, .020, .030), shrug_r=(-.004, .004, .022), arm_l=(.13, -.985, .09), fore_l=(.02, -.985, .17), arm_r=(-.15, -.985, .06), fore_r=(-.03, -.985, .15),
             foot_l=(.128, .105, .054), foot_r=(-.128, .105, .030), toe_l=(.10, 0., 1.), toe_r=(-.14, 0., 1.), knee_l=(.1, 0., 1.), knee_r=(-.1, 0., 1.))
SIZE, SHIFT = 1.05, np.array([0, -.020, -.120])         # somebody tall, half a step nearer than the feet of the drape
# Where game/watch/monitor.gd puts the coat when it has come close, and how wet.gdshader bends it there.
PLACE, YAW, PITCH = np.array([.569, .018, 1.231]), .552, .021


def world(p):
    """from the axes of the body to the room, at the end of the step"""
    q = np.atleast_2d(p) * [-1, 1, -1] * SIZE + SHIFT
    s = lambda a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((q[:, 1] - a) / (b - a), 0, 1))
    b, k = PITCH * s(.81, 1.343), s(1.113, 1.41)
    y, z = q[:, 1] - .936, q[:, 2] + .009
    q = np.stack([q[:, 0] - .022 * k, .936 + np.cos(b) * y - np.sin(b) * z - .044 * k, -.009 + np.sin(b) * y + np.cos(b) * z - .036 * k], 1)
    c, d = np.cos(YAW), np.sin(YAW)
    return np.stack([q[:, 0] * c + q[:, 2] * d, q[:, 1], -q[:, 0] * d + q[:, 2] * c], 1) + PLACE


def back(w):
    """from the room to the axes of the body"""
    w = np.asarray(w, float)
    p = np.array([0., 1., .3])
    for _ in range(40):
        J = np.stack([(world(p + e)[0] - world(p - e)[0]) / 2e-4 for e in np.eye(3) * 1e-4], 1)
        p = p + np.linalg.solve(J, w - world(p)[0])
    return p


# The hand, in the room: where the wrist is, which way the fingers and the back of the hand point. The chair has been
# drawn up to the desk, the top edge of its back is .95 high, .10 deep and rounded.
WRIST, ALONG, UP = np.array([.110, .992, 1.153]), unit([-.26, -.24, -.93]), np.array([.10, 1., -.12])
EDGE = np.array([[-.17, .925, 1.065], [-.06, .945, 1.085], [.06, .945, 1.085], [.17, .925, 1.065]])
ELBOW = (.62, -.52, .72)                                # which way the elbow points
GRIP = dict(index=(30, 44, 20, 5), middle=(32, 48, 24, 1), ring=(30, 46, 24, -4), little=(26, 40, 22, -11), thumb=dict(out=34, down=20, bend=(10, 16), roll=6))


# Long folds that his bent back pulls out of the armpits, down to the hem. Line on the pattern, height, half its width.
HUNG = {'back': [((.150, .30), (.115, 1.00), .017, .020), ((.215, .27), (.200, 1.06), .021, .023), ((.275, .30), (.290, 1.06), .018, .021), ((.070, .42), (.040, 1.04), .012, .022),
                 ((-.160, .30), (-.120, 1.00), .015, .021), ((-.235, .28), (-.215, 1.06), .018, .024), ((-.300, .32), (-.310, 1.05), .015, .021)],
        'front_l': [((.265, .27), (.330, 1.06), .018, .021), ((.195, .28), (.235, 1.04), .016, .021), ((.120, .34), (.135, 1.02), .012, .022)],
        'front_r': [((-.265, .27), (-.330, 1.06), .016, .022)],
        'sleeve_l': [((.030, .08), (.070, .30), .010, .013), ((-.040, .10), (.010, .31), -.009, .013), ((.060, .36), (.045, .57), .009, .012), ((-.010, .35), (-.020, .57), .009, .012), ((-.075, .36), (-.080, .56), .008, .012)]}
OUT = .035                                              # how far the wrist has come out of the forearm of body.py
COAT = dict(wd.SLICKER, sleeve=.605)                    # his arms are too long for it


def pose():
    a = back(WRIST)
    turned = lambda v: unit(back(WRIST + np.asarray(v, float) * .01) - a)
    p, w = dict(STAND), a
    for _ in range(4):
        p = body.reach(p, 'l', w, turned(unit(ELBOW)), 0.)
        w = a - p['fore_l'] * OUT
    return dict(p, hand_l=turned(ALONG))


def hold():
    """the bare hand: its frame (thumb, fingers, back of the hand) and the wrist"""
    a = back(WRIST)
    turned = lambda v: unit(back(WRIST + np.asarray(v, float) * .01) - a)
    y = turned(ALONG)
    z = turned(unit(UP))
    z = unit(z - y * (y @ z))
    return np.stack([-np.cross(y, z), y, z], 1), a


def shape(p, size):
    """the body, the wire in the hood and, once he is there, the back of the chair"""
    c, g = body.cones(p)
    w = body.brim(p, .45 + .55 * size)
    e = np.array([back(q) for q in EDGE])
    e = np.c_[e[:-1], e[1:], np.full((len(e) - 1, 2), .050 * size + 1e-4)] - np.array([0, .045, 0, 0, .045, 0, 0, 0])
    return np.concatenate([c, w, e]), np.r_[g, np.full(len(w), .8), np.full(len(e), .6)]


def drape(sizes=(.024, .0125), say=print, B=1.7e-5, wet=dict(cling=.012, reach=.004)):
    m = COAT
    way = [dict(body.SPREAD, hand_l=unit([.7, -.7, .14])), pose()]
    last = None
    for h in sizes:
        c = sew.Cloth(wd.coat(m), wd.coat_seams(m), h, density=.95, heavy=dict(hood_l=1.1, hood_r=1.1))
        for n in ('front_l', 'front_r'):
            c.doubled(n, 'edge', .075, 2.6), c.doubled(n, 'hem', .035, 2.2)
        c.doubled('back', 'hem_l', .035, 2.2), c.doubled('back', 'hem_r', .035, 2.2)
        for n in ('sleeve_l', 'sleeve_r'):
            c.doubled(n, 'cufff', .040, 2.4), c.doubled(n, 'cuffb', .040, 2.4)
        for n in ('hood_l', 'hood_r', 'hood_m'):
            c.doubled(n, 'face', .5, 2.4), c.doubled(n, 'face', .030, 5.)
        base = c.place(wd.lay_coat(m, body.SPREAD))
        kw = dict(ties=wd.snaps(c, m, np.linspace(.11, .72, 9), gap=.75 * h), B=B, drag=1.1)
        kept = sew.pressed(c, lambda n, q: 1.7 * wd.folded(n, q))
        a, g = shape(way[1], 1.)
        if last is None:
            a, g = shape(way[0], .02)
            x, v, f = sew.wear(c, base, None, kept, body=a, grip=g, frames=30, gravity=0, damp=20, visc=.3, shrink=.3, **kw)
            x, v, f = sew.wear(c, x, v, f, body=a, grip=g, frames=30, damp=3, **kw)
            for i in range(16):
                a, b = (shape(body.between(*way, k / 16), max(.02, 2 * k / 16 - 1))[0] for k in (i, i + 1))
                x, v, f = sew.wear(c, x, v, f, body=a, then=b, grip=g, frames=9, damp=2.5, **kw)
            x, v, f = sew.wear(c, x, v, f, body=b, grip=g, frames=80, damp=1.5, **wet, **kw)
            a = b
        else:
            x = c.carry(*last)
            x, v, f = sew.wear(c, x, None, kept, body=a, grip=g, frames=14, damp=10, visc=.3, thick=.5 * h, **kw)
            x, v, f = sew.wear(c, x, v, f, body=a, grip=g, frames=60, damp=1.5, **wet, **kw)
            x = sew.pushed(c, x, lambda n, q: wd.folded(n, q, HUNG))
            f = sew.angles(c, x)
            x, v, f = sew.wear(c, x, None, f, body=a, grip=g, frames=26, damp=4, **{**kw, 'B': 6 * B}, **wet)
            kw['B'] = 6 * B
        x, v, f = sew.wear(c, x, v, f, body=a, grip=g, frames=14, damp=25, visc=.4, **wet, **kw)
        say('listener', h, c.n, np.quantile(sew.stretch(c, x), [.01, .5, .99]).round(3), 'speed', np.linalg.norm(v, axis=1).mean().round(4), 'crossed', int(sew.crossings(c, x).sum()), x.min(0).round(3), x.max(0).round(3))
        last = c, x
    return c, x
