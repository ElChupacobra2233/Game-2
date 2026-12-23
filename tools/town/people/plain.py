"""Plain shapes of everybody, right in size and pose, until the cloth has been hung.

    python tools/town/people/plain.py [name ...]
"""
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parents[1] / 'storm/figure')]
import flesh
import bodies
import cast
from bodies import cones, laid
from glb import Model, ROOT

OUT = ROOT / 'game/town/people'


def skin(c, k=.10, more=.02, step=.024, share=.35, above=None):
    """one smooth hide over all cones"""
    lo = np.minimum(c[:, :3] - c[:, 6:7], c[:, 3:6] - c[:, 7:8]).min(0) - .08
    hi = np.maximum(c[:, :3] + c[:, 6:7], c[:, 3:6] + c[:, 7:8]).max(0) + .08

    def dist(p):
        d = None
        for r in c:
            e = flesh.cone(p, r[:3], r[3:6], r[6] + more, r[7] + more)
            d = e if d is None else flesh.blend(d, e, k)
        if above is not None:
            d = np.maximum(d, above - p[..., 1])
        return d
    v, f, n = flesh.skin(dist, lo, hi, step)
    v, f = flesh.fewer(v, f, share)
    return v, flesh.normal(dist, v, .006), f


def box(at, half):
    s = np.array([[x, y, z] for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)], float)
    p, n, f = [], [], []
    for i in range(3):
        for d in (-1, 1):
            q = s[s[:, i] == d]; m = np.zeros(3); m[i] = d
            k = len(p) * 4
            t = np.array([[0, 1, 3], [0, 3, 2]])
            if np.cross(q[1] - q[0], q[3] - q[0]) @ m < 0:
                t = t[:, ::-1]
            p.append(q * half + at); n.append(np.tile(m, (4, 1))); f.append(t + k)
    return np.concatenate(p), np.concatenate(n), np.concatenate(f)


def grid(P):
    g = np.arange(P.shape[0] * P.shape[1]).reshape(P.shape[:2])
    f = np.concatenate([np.stack([g[:-1, :-1], g[:-1, 1:], g[1:, 1:]], -1).reshape(-1, 3), np.stack([g[:-1, :-1], g[1:, 1:], g[1:, :-1]], -1).reshape(-1, 3)])
    return P.reshape(-1, 3), None, f


GRAY, KNIT, COAT, GOWN = (.98, .98, .98), (.98, .98, .98), (.20, .205, .21), (.66, .65, .62)      # wool and knit have a sheet of their own


def write(name, *parts):
    m = Model()
    for node, stuff, tint, (p, n, f), *at in parts:
        m.add(node, stuff, p, n, f, tint=tint, at=at[0] if at else (0, 0, 0))
    m.write(OUT / (name + '.glb'))


def everybody(want):
    go = lambda n: not want or n in want
    for who in cast.LIES:
        n = 'lying_' + who
        if go(n):
            b, p = cast.lies(who)
            write(n, ('Blanket', 'wool', GRAY, skin(laid(b, p)[0], .12, .022, above=.0)))
    for who in cast.SITS:
        for on in ('bench', 'wall'):
            n = 'seated_%s_%s' % (who, on)
            if go(n):
                b, p, seat = cast.seated(who, on)
                c, _ = cones(b, p)
                c[:, [1, 4]] -= seat
                write(n, ('Blanket', 'wool', GRAY, skin(c, .13, .024, above=-seat + (.04 if seat else 0.))))
    for n, pose, tint, stuff in (('standing_sol', cast.sol_stands, COAT, 'coat'), ('standing_lyle', cast.lyle_stands, COAT, 'coat'), ('outline_ora', cast.ora_stands, KNIT, 'knit'), ('bars_dell', cast.dell_stands, (.20, .21, .23), 'cotton')):
        if go(n):
            b, p = pose()
            write(n, ('Coat', stuff, tint, skin(cones(b, p, pad=.022)[0], .05, .012)))
    for n, seat in (('cardigan_bed', .45), ('cardigan_desk', .47)):
        if go(n):
            b = bodies.PEOPLE['woman']
            p = bodies.sitting(b, seat, lean=16. if 'bed' in n else 4., bent=16., drop=20., hands='lap')
            c, _ = cones(b, p)
            c[:, [1, 4]] -= seat
            write(n, ('Cardigan', 'knit', KNIT, skin(c, .05, .010)))
    if go('gap'):
        x, y = np.meshgrid(np.linspace(-.085, .085, 13), np.linspace(-.02, 2.06, 130))
        z = .030 * np.sin(x * 38 + 2.2 * np.sin(y * 3.1)) * (.6 + .4 * np.sin(y * 2.3)) - .02
        write('gap', ('Wool', 'wool', GRAY, grid(np.stack([x, y, z], -1))))
    if go('hem_alice'):
        a, y = np.meshgrid(np.linspace(0, 2 * np.pi, 73), np.linspace(.055, 1.0, 14))
        r = .150 + .055 * (1 - y) + .016 * np.sin(a * 9 + y * 2) * (1.05 - y)
        shoe = lambda s: skin(np.array([[s * .062, .036, -.045, s * .070, .034, .110, .036, .042], [s * .062, .045, -.040, s * .062, .055, -.020, .034, .032]]), .02, 0., .010, .5, above=0.)
        write('hem_alice', ('Gown', 'cotton', GOWN, grid(np.stack([np.sin(a) * r * 1.15, y, np.cos(a) * r * .85], -1))), ('Slipper_l', 'felt', (.42, .20, .22), shoe(1)), ('Slipper_r', 'felt', (.42, .20, .22), shoe(-1)))
    if go('wall_phone'):
        black = (.055, .055, .058)
        t = np.linspace(-.10, .10, 9)
        c = np.array([[*(0, a, .030 - .012 * (1 - (a / .1) ** 2)), *(0, b, .030 - .012 * (1 - (b / .1) ** 2)), .017, .017] for a, b in zip(t, t[1:])] + [[0, .10, .026, 0, .10, .004, .026, .025], [0, -.10, .026, 0, -.10, .004, .026, .025]])
        write('wall_phone', ('Body', 'plastic', black, box((0, 0, .045), (.105, .135, .045))), ('Dial', 'plastic', (.35, .35, .34), box((0, -.02, .094), (.050, .050, .005))), ('Hook', 'steel', (.5, .5, .5), box((0, .118, .100), (.035, .014, .022))),
              ('Receiver', 'plastic', black, skin(c, .010, 0., .006, .6)))


if __name__ == '__main__':
    everybody(sys.argv[1:])
