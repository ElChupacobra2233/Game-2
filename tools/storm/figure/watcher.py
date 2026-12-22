"""Whoever stands in the lot: the pose, the coat that has been rained on all night, and the handset."""
import numpy as np

import body
import flesh
import sew
import wardrobe as wd
from body import unit

# The weight is on the right leg and the hip above it is out. The left shoulder
# is up, because the receiver is, and the head leans to it.
REST = dict(pelvis=(-.042, .960, -.006), hips=(-15., 2., 6.5), loin=(0., 1., -6.), ribs=(3., 10., -4.5), neck=(4., 12., 3.), head=(4., -23., 7.),
            shrug_l=(.0, .018, .010), shrug_r=(.002, -.010, .010), arm_l=(.6, -.7, .35), fore_l=(-.4, .85, .2), arm_r=(-.235, -.97, .03), fore_r=(-.045, -.955, .29),
            foot_l=(.172, .105, .075), foot_r=(-.088, .105, -.030), toe_l=(.46, 0., 1.), toe_r=(-.42, 0., 1.), knee_l=(.36, 0., 1.), knee_r=(-.36, 0., 1.))
EAR, MOUTH = np.array([.115, .054, .016]), np.array([.066, -.050, .128])     # the two caps, from the atlas and in the turn of the head
GRIP = np.array([.124, -.002, .072])
POLE = (.52, -.78, .36)


def pose():
    j, f = body.joints(REST)
    p = body.reach(REST, 'l', j['atlas'] + f['head'] @ GRIP, POLE)
    for _ in range(4):              # the arm goes where the hand is
        (_, _, _, m, at), (_, _, _, n, _) = hands(p)
        p = dict(body.reach(p, 'l', at, POLE, 0.), hand_l=m[:, 1], hand_r=n[:, 1])
    return p


def halfway():
    a = pose()
    return dict(body.between(dict(body.SPREAD, hand_l=(.7, -.7, .14), hand_r=(-.7, -.7, .14)), a, .5), hand_l=unit([.05, .30, .95]), fore_l=unit([.10, .10, .95]), arm_l=unit([.52, -.80, .30]), arm_r=unit([-.45, -.88, .02]), fore_r=unit([-.40, -.86, .22]))


def handset(p, size=1.):
    """what the cloth feels of it"""
    j, f = body.joints(p)
    h, r = j['atlas'], f['head']
    ax, side = unit(MOUTH - EAR), unit([.80, .10, .05])
    e, m = h + r @ EAR, h + r @ MOUTH
    g = r @ side
    rows = [[*(e + g * .014), *(e + g * .024), .022, .020], [*(m + g * .012), *(m + g * .024), .020, .020], [*(e + g * .026), *(m + g * .026), .015, .015]]
    out = np.array(rows)
    out[:, 6:] *= size
    return out


LEFT = dict(index=(46, 58, 30, 8), middle=(50, 62, 34, 3), ring=(54, 62, 36, -3), little=(56, 60, 34, -9), thumb=dict(out=4, down=50, bend=(22, 34), roll=22))
RIGHT = dict(index=(16, 26, 14, 4), middle=(22, 32, 18, 1), ring=(26, 36, 20, -2), little=(30, 38, 22, -6), thumb=dict(out=8, down=30, bend=(14, 22), roll=12))


def held(p):
    """the receiver where the cloth felt it"""
    j, f = body.joints(p)
    h, r = j['atlas'], f['head']
    e, m = h + r @ (EAR + [-.004, 0, 0]), h + r @ (MOUTH + [.004, 0, 0])
    return flesh.receiver(e, m, r @ [-.93, .02, -.10])


def hands(p):
    """distance to the left hand round the receiver and to the right one that hangs, each with its box"""
    j, f = body.joints(p)
    s = held(p)
    way = unit(j['wrist_l'] - j['elbow_l'])
    up = unit(np.cross(s.out, s.along))
    up = up if up[1] > 0 else -up
    y = unit(way * .62 + up * .62 - s.out * .06)
    z = unit(s.out - y * (s.out @ y))
    left = np.stack([np.cross(y, z), y, z], 1)
    left[:, 0] *= -1                            # a right hand seen in a mirror
    middle = (j['atlas'] + f['head'] @ EAR + j['atlas'] + f['head'] @ MOUTH) * .5 + s.out * .030
    at = middle + left @ -np.array([-.002, .088, -.0325])
    out = [(LEFT, left, at)]
    y = unit(unit(p['fore_r']) + [.03, 0, -.10])
    z = unit(np.array([-.94, 0, .34]) - y * (np.array([-.94, 0, .34]) @ y))
    out.append((RIGHT, np.stack([np.cross(y, z), y, z], 1), j['wrist_r'] + y * .014))
    done = []
    for grip, m, at in out:
        hand = flesh.hand(grip, slim=1.02)
        lo, hi = hand.box
        c = np.array([[x, y, z] for x in (lo[0], hi[0]) for y in (lo[1], hi[1]) for z in (lo[2], hi[2])]) @ m.T + at
        done.append((lambda q, hand=hand, m=m, at=at: hand((q - at) @ m), c.min(0), c.max(0), m, at))
    return done


WATER = .20                      # where the cord comes to lie, above the asphalt. game/storm/oilskin.gdshader lifts it with the flood


def cord(p, away=(1.42, .62), slack=1.12, turns=72):
    """It hangs down in front of the coat and runs out along the water. The flood has hold of its far end"""
    a = held(p).tail
    far, high = np.hypot(*away), a[1] - WATER
    # the lowest place of the chain is where it lies down
    s = np.linspace(0, 1, 4 * turns + 1)
    y = (np.cosh(slack * (1 - s)) - 1) / (np.cosh(slack) - 1)
    q = np.stack([a[0] + away[0] * s, WATER + high * y, a[2] + away[1] * s], 1)
    l = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]
    return np.stack([np.interp(np.linspace(0, l[-1], turns + 1), l, q[:, i]) for i in range(3)], 1)


def shape(p, size):
    c, g = body.cones(p)
    h, w = handset(p, size), body.brim(p, .45 + .55 * size)
    return np.concatenate([c, h, w]), np.r_[g, np.full(len(h), .4), np.full(len(w), .8)]


def drape(sizes=(.024, .0125), say=print, wind=(1.1, 0., -.4), look=None, B=3.2e-5, wet=dict(cling=.012, reach=.004)):
    m = wd.SLICKER
    P, S = wd.coat(m), wd.coat_seams(m)
    way = [dict(body.SPREAD, hand_l=unit([.7, -.7, .14]), hand_r=unit([-.7, -.7, .14])), halfway(), pose()]
    last = None
    for h in sizes:
        c = sew.Cloth(P, S, h, density=.95, heavy=dict(hood_l=1.1, hood_r=1.1))
        for n in ('front_l', 'front_r'):
            c.doubled(n, 'edge', .075, 2.6)
            c.doubled(n, 'hem', .035, 2.2)
        c.doubled('back', 'hem_l', .035, 2.2), c.doubled('back', 'hem_r', .035, 2.2)
        for n in ('sleeve_l', 'sleeve_r'):
            c.doubled(n, 'cufff', .040, 2.4), c.doubled(n, 'cuffb', .040, 2.4)
        for n in ('hood_l', 'hood_r', 'hood_m'):
            c.doubled(n, 'face', .5, 2.4)
            c.doubled(n, 'face', .030, 5.)
        base = c.place(wd.lay_coat(m, body.SPREAD))
        c.ply[c.at('front_l', [(0, .3)])] = c.ply.max()
        ties = wd.snaps(c, m, np.linspace(.11, .72, 9), gap=.75 * h)
        kw = dict(ties=ties, B=B, wind=wind, drag=1.1)
        kept = sew.pressed(c, lambda n, q: 1.9 * wd.folded(n, q))
        if last is None:
            a, g = shape(way[0], .05)
            x, v, f = sew.wear(c, base, None, kept, body=a, grip=g, frames=30, gravity=0, damp=20, visc=.3, shrink=.3, **dict(kw, wind=(0, 0, 0)))
            x, v, f = sew.wear(c, x, v, f, body=a, grip=g, frames=30, damp=3, **kw)
            say('worn', c.n, np.quantile(sew.stretch(c, x), [.01, .99]).round(3))
            for p, q, s0, s1, n in ((way[0], way[1], .05, .05, 6), (way[1], way[2], .05, 1., 10)):
                for i in range(n):
                    a, _ = shape(body.between(p, q, i / n), s0 + (s1 - s0) * i / n)
                    b, _ = shape(body.between(p, q, (i + 1) / n), s0 + (s1 - s0) * (i + 1) / n)
                    x, v, f = sew.wear(c, x, v, f, body=a, then=b, grip=g, frames=9, damp=2.5, **kw)
                    if look: look(c, x, b)
            a, _ = shape(way[2], 1.)
            x, v, f = sew.wear(c, x, v, f, body=a, grip=g, frames=70, damp=1.5, **wet, **kw)
        else:
            x = c.carry(*last)
            a, g = shape(way[2], 1.)
            x, v, f = sew.wear(c, x, None, kept, body=a, grip=g, frames=14, damp=10, visc=.3, thick=.5 * h, **kw)
            x, v, f = sew.wear(c, x, v, f, body=a, grip=g, frames=60, damp=1.5, **wet, **kw)
        x, v, f = sew.wear(c, x, v, f, body=a, grip=g, frames=14, damp=25, visc=.4, **wet, **kw)
        say('drape', h, c.n, 'stretch', np.quantile(sew.stretch(c, x), [.01, .5, .99]).round(3), 'speed', np.linalg.norm(v, axis=1).mean().round(4), 'crossed', int(sew.crossings(c, x).sum()),
            x.min(0).round(3), x.max(0).round(3))
        last = c, x
    return c, x


# The same coat on somebody who only stands there, for a shape in the mist a
# road away. Both arms hang, so there is nothing in them.
WAIT = dict(REST, head=(-14., 6., 2.), shrug_l=(.0, -.006, .010), arm_l=(.22, -.97, .05), fore_l=(.05, -.95, .30))


def drape_waiting(h=.024, say=print, wind=(1.6, 0., .6), B=2.4e-5):
    m = wd.COAT
    way = [body.SPREAD, WAIT]
    c = sew.Cloth(wd.coat(m), wd.coat_seams(m), h, density=.95, heavy=dict(hood_l=1.1, hood_r=1.1))
    base = c.place(wd.lay_coat(m, body.SPREAD))
    kw = dict(ties=wd.snaps(c, m, np.linspace(.11, .72, 9), gap=.75 * h), B=B, wind=wind, drag=1.1)
    a, g = body.cones(way[0])
    x, v, f = sew.wear(c, base, body=a, grip=g, frames=30, gravity=0, damp=20, visc=.3, shrink=.3, **dict(kw, wind=(0, 0, 0)))
    for i in range(10):
        x, v, f = sew.wear(c, x, v, f, body=body.cones(body.between(*way, i / 10))[0], then=body.cones(body.between(*way, (i + 1) / 10))[0], grip=g, frames=9, damp=2.5, **kw)
    a, _ = body.cones(way[1])
    x, v, f = sew.wear(c, x, v, f, body=a, grip=g, frames=60, damp=1.5, cling=.02, reach=.004, **kw)
    x, v, f = sew.wear(c, x, v, f, body=a, grip=g, frames=14, damp=25, visc=.4, **kw)
    say('waiting', h, c.n, np.quantile(sew.stretch(c, x), [.01, .5, .99]).round(3), 'crossed', int(sew.crossings(c, x).sum()))
    return c, x
