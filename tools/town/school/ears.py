#!/usr/bin/env python3
"""Owen behind the door that was broken: on his knees with his back to whoever looks in, both hands
over his ears. The same boy in the same jacket as tools/town/people/make.py crouched(), hung anew.

	/tmp/venv/bin/python tools/town/school/ears.py [--quick]

Writes game/town/school/owen_ears.glb. The first time the cloth takes some minutes, after that it is
kept in build/people. --quick writes body and hands without the jacket to owen_ears_bare.glb, to be looked at and thrown away. place.gd puts him up.
"""
import sys
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parents[3]
sys.path[:0] = [str(ROOT/"tools/town/people"), str(ROOT/"tools/storm/figure")]
import bodies, cast, clothes, finish, flesh, make
from bodies import PEOPLE, STAND, cones, joints, unit
from finish import Part, join, slab
from flesh import blend, chain, cone


def fewer(v, f, share):
    """as flesh.fewer(), for whoever has no Blender"""
    import fast_simplification as fs
    v, f = fs.simplify(v.astype('f4'), f.astype('i4'), target_count=max(8, int(len(f) * share)))
    return v.astype(float), f.astype(int)


try: import bpy
except ImportError: flesh.fewer = fewer
SKIN = (.47, .33, .27)


def owen_ears():
    """as cast.owen_crouches(), with his head down and both hands pressed to the sides of his hood"""
    b = PEOPLE['owen']
    p = dict(STAND, pelvis=(-.005, .215, -.075), hips=(6., 3., 1.), loin=(8., 2., 2.), ribs=(9., 3., 2.), neck=(14., 2., 1.), head=(16., 3., 3.),
             thigh_l=(.20, -.53, .83), thigh_r=(-.20, -.53, .83), shin_l=(.04, .22, -.97), shin_r=(-.04, .22, -.97),
             toe_l=(.10, -1., .10), toe_r=(-.10, -1., .10), sole_l=(.05, -.12, -1.), sole_r=(-.05, -.12, -1.), shrug_l=(0., .008, .006), shrug_r=(0., .012, .006))
    j, f = joints(b, p)
    for s, k in ((1, 'l'), (-1, 'r')):
        # The heel of the hand under the ear, the fingers up over the crown and a little back.
        p['grip_' + k] = j['atlas'] + f['head'] @ np.array([s * .124, .004, .004 + s * .006]); p['pole_' + k] = (s * 1., -.30, .10)
        p['hand_' + k] = f['head'] @ unit(np.array([-s * .16, 1., -.22]))
    way = dict(p, pelvis=(0., .075 + b.thigh + .03, .09), hips=(0., 0., 0.), loin=(0., 0., 0.), ribs=(0., 0., 0.), neck=(0., 0., 0.), head=(0., 0., 0.), thigh_l=(.10, -1., 0.), thigh_r=(-.10, -1., 0.))
    for s, k in ((1, 'l'), (-1, 'r')):
        del way['grip_' + k], way['pole_' + k]
        way['arm_' + k] = unit(np.array([s * .95, -.20, .05])); way['fore_' + k] = unit(np.array([s * .62, .78, .05])); way['hand_' + k] = way['fore_' + k]
    return b, p, way


def hand(b, p, side, lie=.0):
    """a child's, flat on the side of the hood, the fingers a little apart. Its wrist is in the sleeve"""
    j, f = joints(b, p); s = 1 if side == 'l' else -1
    m = f['head']; w = j['wrist_' + side]; up = unit(p['hand_' + side]); out = unit(m @ np.array([s, 0, 0.])); out = unit(out - up * (out @ up)); back = np.cross(up, out) * s
    if back @ (m @ np.array([0, 0, -1.])) < 0: back = -back
    at = lambda u, o, k: w + up * (u + .052) + out * (o - .002) + back * (k + .42 * u + .012)		# The sleeve has slipped forward over it.
    def d(q):
        e = cone(q, at(-.008, 0, 0), at(.012, 0, 0), .0130, .0165)
        e = blend(e, cone(q, at(.018, .001, -.010), at(.040, .001, -.012), .0125, .0115), .012); e = blend(e, cone(q, at(.018, .001, .010), at(.038, .001, .012), .0125, .0110), .012)
        for i, (k, long, lean) in enumerate(((-.0185, .041, -.20), (-.0062, .046, -.05), (.0062, .043, .10), (.0180, .034, .27))):
            r = .0073 - .0005 * (i == 3)
            pts = [at(.040, .001, k), at(.040 + long * .5, -.0035, k + lean * long * .5), at(.040 + long, -.0150, k + lean * long * .95)]
            e = blend(e, chain(q, pts, (r + .0006, r, r - .0010), .002), .004)
        # The thumb lies forward, under the edge of the hood.
        return blend(e, chain(q, [at(.006, -.002, -.014), at(.022, -.006, -.034), at(.036, -.012, -.046)], (.0085, .0072, .0058), .003), .006)
    c = at(.04, 0, 0)
    q = make.shape(d, c - .11, c + .11, .0030, .9, SKIN, most=900)
    return q


def owen(quick):
    b, p, _ = cast.owen_ears(); j, f = joints(b, p); red = (.215, .062, .056); things = []
    if not quick:
        c = clothes.worn('owen', 'owen_ears', 'oilskin', **dict(clothes.JACKET[1], steps=34))
        coat = make.welded(c, 4600, red, .0030)
        r = j['ribs'] + f['ribs'] @ np.array([0, .02, -.10]) * b.k
        coat.breath = np.exp(-(((coat.p - r) / .15) ** 2).sum(1))[:, None] * (f['ribs'] @ np.array([0, .25, -1.])) * .0040		# He breathes flat.
        things.append(('Jacket', 'oilskin', join(coat, make.welts(c, ('hood_m', 'sleeve_l', 'sleeve_r'), .0030, np.array(red) * 1.25))))
    size = b.k * 1.16
    for side in 'lr':
        toe, down = unit(np.asarray(p['toe_' + side], float)), unit(np.asarray(p['sole_' + side], float)); toe = unit(toe - down * (toe @ down))
        q = make.shoe(np.zeros(3), (0, 0, 1), size, (.10, .13, .115), wide=1.10, high=1.12, shaft=.17, tread=.0042, step=.0046, share=.5, sole=(.50, .46, .36), most=1300)
        q = q.turned(np.stack([np.cross(-down, toe), -down, toe], 1), j['ankle_' + side] + down * .062 * size); q.p[:, 1] -= q.p[:, 1].min(); things.append(('Boot_' + side, 'boot', q))
    legs = []
    for side in 'lr':
        a, k, e = j['hip_' + side], j['knee_' + side], j['ankle_' + side]; r_ = b.k * b.limbs
        legs.append(make.shape(lambda q: blend(cone(q, a, k, .094 * r_, .070 * r_), cone(q, k, e + (k - e) * .25, .070 * r_, .062 * r_), .02) + .002 * np.sin(q[..., 2] * 120 + 4 * np.sin(q[..., 0] * 60)), np.minimum(np.minimum(a, k), e) - .10, np.maximum(np.maximum(a, k), e) + .10, .012, .4, (.20, .22, .30), most=420))
    things.append(('Trousers', 'weave', join(*legs)))
    d, lo, hi = make.neck_and_face(b, p); things.append(('Dark', 'skin', make.shape(lambda q: d(q) + .012, lo, hi, .016, .5, (.05, .04, .04))))
    things.append(('Hands', 'skin', join(hand(b, p, 'l'), hand(b, p, 'r'))))
    q = np.concatenate([t[2].p for t in things]); lo, hi = q.min(0), q.max(0); flat = min(1., .418 / (hi[2] - lo[2]))		# The cupboard is no deeper.
    for _, _, q in things:
        q.p = (q.p - [(lo[0] + hi[0]) / 2, min(lo[1], 0), (lo[2] + hi[2]) / 2]) * [1, 1, flat]; q.n = unit(q.n / [1, 1, flat]); q.breath = q.breath * [1, 1, flat]
    print('size', (hi - lo).round(3), 'made flatter', round(flat, 3))
    things.append(('Contact', 'contact', make.contact([t[2] for t in things], grow=.14, cell=.04)))
    print({n[0]: len(n[2].f) for n in things}, sum(len(n[2].f) for n in things))
    finish.OUT = ROOT/"game/town/school"
    finish.write('owen_ears_bare' if quick else 'owen_ears', things, ground=slab((0, -.05, 0), (.31, .05, .30)))


cast.owen_ears = owen_ears
if __name__ == "__main__": owen('--quick' in sys.argv)
