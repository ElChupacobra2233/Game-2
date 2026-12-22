"""Whoever leans in behind the chair on CAM 03: bent from the hips, head down beside the dispatcher's ear, both arms hanging.

The coat is the one of the figure in the lot. Axes as in body.py, the feet point along +z.
"""
import numpy as np

import body
import sew
import wardrobe as wd

LISTEN = dict(pelvis=(.010, .935, -.078), hips=(-3., 19., 1.), loin=(0., 11., .5), ribs=(2., 12., 1.), neck=(3., 9., 2.), head=(5., 6., 4.),
              shrug_l=(-.004, .012, .022), shrug_r=(-.004, .004, .022), arm_l=(.13, -.985, .09), fore_l=(.02, -.985, .17), arm_r=(-.15, -.985, .06), fore_r=(-.03, -.985, .15),
              foot_l=(.128, .105, .054), foot_r=(-.128, .105, .030), toe_l=(.10, 0., 1.), toe_r=(-.14, 0., 1.), knee_l=(.1, 0., 1.), knee_r=(-.1, 0., 1.))


def drape(sizes=(.024, .0125), say=print, B=3.2e-5, wet=dict(cling=.012, reach=.004)):
    m = wd.COAT
    way = [body.SPREAD, LISTEN]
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
        a, g = body.cones(way[1])
        if last is None:
            a, g = body.cones(way[0])
            x, v, f = sew.wear(c, base, body=a, grip=g, frames=30, gravity=0, damp=20, visc=.3, shrink=.3, **kw)
            x, v, f = sew.wear(c, x, v, f, body=a, grip=g, frames=30, damp=3, **kw)
            for i in range(14):
                a, b = (body.cones(body.between(*way, k / 14))[0] for k in (i, i + 1))
                x, v, f = sew.wear(c, x, v, f, body=a, then=b, grip=g, frames=9, damp=2.5, **kw)
            x, v, f = sew.wear(c, x, v, f, body=b, grip=g, frames=80, damp=1.5, **wet, **kw)
            a = b
        else:
            x = c.carry(*last)
            x, v, f = sew.wear(c, x, None, None, body=a, grip=g, frames=14, damp=10, visc=.3, thick=.5 * h, **kw)
            x, v, f = sew.wear(c, x, v, f, body=a, grip=g, frames=60, damp=1.5, **wet, **kw)
        x, v, f = sew.wear(c, x, v, f, body=a, grip=g, frames=14, damp=25, visc=.4, **wet, **kw)
        say('listener', h, c.n, np.quantile(sew.stretch(c, x), [.01, .5, .99]).round(3), 'speed', np.linalg.norm(v, axis=1).mean().round(4), 'crossed', int(sew.crossings(c, x).sum()), x.min(0).round(3), x.max(0).round(3))
        last = c, x
    return c, x
