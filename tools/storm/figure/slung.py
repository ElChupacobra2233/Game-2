"""Kit's amber slicker over the back of the relief's chair, thrown there wet with nobody in it.

Cut from the pattern of the coats in the hall (tools/station/coat/cut.py). One corner of the chair holds it, the other
shoulder has slid off, so its folds run down from that corner. Axes as in seated.py: whoever sits there looks along +z.
The chair is the one in game/world/task_chair.glb.
"""
import sys
from pathlib import Path

import numpy as np

import sew
import wardrobe as wd
from body import unit
from sew import arc

sys.path.append(str(Path(__file__).resolve().parents[2] / 'station/coat'))
import cut  # noqa: E402

SIZE = dict(neck=cut.NECK, tip=cut.SHOULDER, chest=cut.CHEST, hem=cut.HEM, long=cut.LENGTH, pit=cut.ARMPIT, lap=cut.LAP, sleeve=cut.SLEEVE,
            bicep=cut.BICEP, wrist=cut.WRIST, cap=cut.CAP)
NAPE = np.array([.012, .992, -.268])
SHOULDER = np.array([.196, .926, -.268])
ARM = .310, .280
# Where it has slid to when it is let go: towards her left, and that shoulder down over the corner.
SLID = dict(nape=(.040, -.022, -.004), r=(.022, -.004, -.004), l=(.074, -.078, .010))
# The folds that it hangs in, as in wardrobe.py. All of them set out from the corner that holds it.
FOLDS = {'back': [((-.205, .03), (-.235, .87), .026, .024), ((-.150, .04), (-.118, .87), .034, .030), ((-.085, .03), (.010, .87), .017, .020),
                  ((-.022, .02), (.118, .87), .036, .036), ((.105, .05), (.250, .87), .022, .040), ((.185, .08), (.330, .87), .015, .024)],
         'sleeve_r': [((.055, .06), (.040, .66), .014, .024), ((-.060, .05), (-.045, .66), .012, .022)],
         'sleeve_l': [((.050, .06), (.040, .66), .012, .024), ((-.070, .05), (-.055, .66), .012, .022)]}


def arms(t):
    """joints of the arms that put it there: 0 stretched out, 1 let go of"""
    t = t * t * (3 - 2 * t)
    j = dict(nape=NAPE + t * np.array(SLID['nape']))
    for k, s in (('r', -1.), ('l', 1.)):
        a = SHOULDER * [s, 1, 1] + t * np.array(SLID[k])
        e = a + unit(np.array([s * .95, -.31, .0]) * (1 - t) + np.array([s * .20, -1., -.05 + .03 * s]) * t) * ARM[0]
        j['shoulder_' + k], j['elbow_' + k] = a, e
        j['wrist_' + k] = e + unit(np.array([s * .95, -.31, .04]) * (1 - t) + np.array([s * .02, -1., .05 - .06 * s]) * t) * ARM[1]
    return j


def cones(j, arm=1., near=1.):
    """the pad and its post, the seat, the back of whoever sits there, and arms that grow thin and are gone. near: the pad
    comes up into the coat from below, seat and sitter come from the front, so that every layer stays on its side"""
    rows, grip = [], []
    up, z = np.array([0, -.24 * (1 - near), 0]), .22 * (1 - near)

    def put(a, b, ra, rb, g=1.):
        rows.append([*a, *b, ra, rb]); grip.append(g)
    for y, w, r in ((.904, .152, .054), (.855, .180, .055), (.800, .188, .055), (.745, .190, .055), (.690, .182, .052)):
        for s in (1, -1):
            put(up + [0, y, -.292], up + [s * w, y, -.264], r, r - .006, 1.6)
            put(up + [0, y, -.262], up + [s * (w + .003), y, -.236], r - .002, r - .005, 1.6)
    for s in (1, -1):
        put(up + [0, .914, -.302], up + [s * .150, .910, -.288], .045, .042, 1.6)
    put(up + [0, .650, -.290], up + [0, .400, -.270], .042, .040)
    for s in (1, -1):
        put((0, .455, -.168 + z), (s * .200, .455, -.158 + z), .056, .052)
    for y, w, r in ((.590, .070, .128), (.700, .060, .120), (.810, .055, .114), (.930, .060, .108), (1.040, .080, .085)):
        put((-w, y, -.004 + z), (w, y, -.004 + z), r, r)
    for k in 'rl':
        a, b, c = j['shoulder_' + k], j['elbow_' + k], j['wrist_' + k]
        put(a, b, .046 * arm, .040 * arm, .6), put(b, c, .040 * arm, .032 * arm, .6)
    return np.array(rows), np.array(grip)


def cloth(h):
    """sewn, and where it lies before it falls. Placing it turns every panel right side out"""
    c = sew.Cloth(cut.panels(), [(a, b, f != g) for (a, f), (b, g) in cut.seams()], h, density=.80)
    for k in 'lr':
        c.doubled('front_' + k, 'edge_' + k, .035, 2.5), c.doubled('front_' + k, 'hem_f' + k, .030, 2.)
        c.doubled('sleeve_' + k, 'cufff_' + k, .030, 2.), c.doubled('sleeve_' + k, 'cuffb_' + k, .030, 2.)
    return c, c.place(lay(arms(0.)))


def lay(j):
    """trunk and sleeves as with any coat, the collar round the neckline with its leaf already turned down"""
    P = cut.panels()
    where = wd.lay_coat(SIZE, None, j=j, panels=P)
    back, front = dict(P['back'])['neck_l'], dict(P['front_l'])['fneck_l']
    turn = arc(back)[-1], arc(back)[-1] + arc(front)[-1]

    def rim(s):                     # the neckline, so far from the nape
        a, side = np.abs(s), np.where(s < 0, -1., 1.)
        q = np.stack([np.interp(a, arc(back), back[:, i]) for i in (0, 1)], 1)
        r = np.stack([np.interp(a - turn[0], arc(front), front[:, i]) for i in (0, 1)], 1)
        p = np.where((a < turn[0])[:, None], where['back'](q)[0], where['front_l'](r)[0])
        p[:, 0] = NAPE[0] + (p[:, 0] - NAPE[0]) * side
        way = p - NAPE - [0, 0, .045]
        way[:, 1] = 0
        return p + np.where(a > turn[0], .004 * side, 0)[:, None] * [0, 0, 1.], unit(way + [0, 0, 1e-4])

    def stand(q):
        p, way = rim(q[:, 0])
        return p - q[:, 1:2] * [0, 1., 0], way

    def leaf(q):
        r = np.hypot(q[:, 0], cut.BOW - q[:, 1])
        s = np.arctan2(q[:, 0], cut.BOW - q[:, 1]) / (turn[1] / cut.BOW) * turn[1]
        p, way = rim(s)
        d = (r - cut.BOW)[:, None]
        return p + [0, cut.STAND, 0] + way * (.006 + .62 * d) - d * [0, .78, 0], way
    return dict(where, collar=stand, leaf=leaf)


def drape(sizes=(.024, .0125), say=print, B=2.0e-5, wet=dict(cling=.010, reach=.004)):
    last = None
    for h in sizes:
        c, x = cloth(h)
        kw = dict(B=B, drag=1.0, rub=.42, slip=.6, floor=.02)
        kept = sew.pressed(c, lambda n, q: 1.5 * wd.folded(n, q, FOLDS))
        end = arms(1.)
        if last is None:
            a, g = cones(arms(0.), near=0.)
            x, v, f = sew.wear(c, x, None, kept, body=a, grip=g, frames=30, gravity=0, damp=20, visc=.3, shrink=.2, **kw)
            x, v, f = sew.wear(c, x, v, f, body=a, grip=g, frames=30, damp=3, **kw)
            for i in range(12):
                s, t = i / 12, (i + 1) / 12
                x, v, f = sew.wear(c, x, v, f, body=cones(arms(s), near=s)[0], then=cones(arms(t), near=t)[0], grip=g, frames=9, damp=2.5, **kw)
            x, v, f = sew.wear(c, x, v, f, body=cones(end)[0], then=cones(end, .12)[0], grip=g, frames=36, damp=2.5, **kw)
            x, v, f = sew.wear(c, x, v, f, body=cones(end, .12)[0], grip=g, frames=130, damp=1.2, **wet, **kw)
        else:
            x = c.carry(*last)
            a, g = cones(end, .12)
            x, v, f = sew.wear(c, x, None, kept, body=a, grip=g, frames=14, damp=10, visc=.3, thick=.5 * h, **kw)
            x, v, f = sew.wear(c, x, v, f, body=a, grip=g, frames=50, damp=1.5, **wet, **kw)
        # The folds stand up out of the cloth, and the wet rubber takes them as its shape.
        a, g = cones(end, .12)
        x = sew.pushed(c, x, lambda n, q: wd.folded(n, q, FOLDS))
        f = sew.angles(c, x)
        x, v, f = sew.wear(c, x, None, f, body=a, grip=g, frames=30, damp=4, **{**kw, 'B': 6 * B}, **wet)
        x, v, f = sew.wear(c, x, v, f, body=a, grip=g, frames=14, damp=25, visc=.4, **{**kw, 'B': 6 * B}, **wet)
        say('slicker', h, c.n, np.quantile(sew.stretch(c, x), [.01, .5, .99]).round(3), 'speed', np.linalg.norm(v, axis=1).mean().round(4), 'crossed', int(sew.crossings(c, x).sum()), x.min(0).round(3), x.max(0).round(3))
        x = sew.untangle(c, x, 16)
        last = c, x
    return c, x
