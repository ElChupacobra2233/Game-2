"""One finished coat: thinned cloth, hems, flaps, snaps, wire loop, drops; then what each point can see."""
import time
import numpy as np
import cut
from finish import *


def garment(c, x, Hk, target=20500, verbose=True, pocket=None, turned=()):
    t = time.time()
    S = Surface(c, x)
    B = Build()
    F = cloth(B, S, target)
    cloth_faces = len(B.f[0])
    if verbose:
        print('thinned', len(c.tri), '->', len(F), f'{time.time()-t:.1f}s')
    hems(B, S, F)
    n0 = sum(map(len, B.f))
    for i, y in enumerate(np.linspace(.135, .74, 6)):
        snap(B, S, 'front_l', (.0, y))
        snap(B, S, 'front_r', (.0, y), r=.0052, h=.0034)
    for sg, n in ((1, 'front_l'), (-1, 'front_r')):
        g = flap(B, S, n, (sg * .185, .53), .165, .066, 'flap', turn=sg * .10)
        for u in (-.055, .055):
            q, o = g(u, .050)
            snap(B, S, n, q, off=o)
    if pocket:
        # a ticket pocket on the upper arm. Its snap was lost once and replaced from another box.
        n, u, v = pocket
        flap(B, S, n, (u, v + .010), .100, .084, 'patch', nu=8, nv=6, lift=(.0012, .0020), th=.0014, r=.012)
        g = flap(B, S, n, (u, v), .110, .046, 'flap', nu=10, nv=4, lift=(.0030, .0062), r=.012)
        q, o = g(.0, .032)
        snap(B, S, n, q, off=o, key='brass', r=.0072)
    for sg, n in ((1, 'sleeve_l'), (-1, 'sleeve_r')):
        g = flap(B, S, n, (.035, cut.SLEEVE - .046), .095, .028, 'tab', nu=8, nv=3, lift=(.0022, .0024), r=.008)
        q, o = g(-.035, .014)
        snap(B, S, n, q, off=o)
        # the black tape that the tab closes on
        flap(B, S, n, (.108, cut.SLEEVE - .043), .046, .022, 'tape', nu=5, nv=2, lift=(.0010, .0013), th=.0010, r=.002)
    # two snaps near each front corner of the collar, unless the corner is turned in
    A = arclen()
    O = cut.BOW + cut.LEAF
    for sg in [k for k in (1, -1) if k not in turned]:
        for r, back in ((O - .018, .022), (O - .018, .075)):
            a = sg * (A - back / r)
            snap(B, S, 'leaf', (r * np.sin(a), cut.BOW - r * np.cos(a)), r=.0060, h=.0022,
                    key='dark' if back < .05 else 'steel')
    hanger(B, S, Hk)
    drops(B, S, F)
    G = B.done()
    G['cloth'] = cloth_faces
    if verbose:
        print('triangles', len(G['f']), 'vertices', len(G['p']), 'without parts', n0, f'{time.time()-t:.1f}s',
                'bounds', G['p'].min(0).round(3), G['p'].max(0).round(3))
    return c, S, F, G


def arclen():
    P = cut.panels()
    return cut.arc(np.asarray(dict(P['leaf'])['lfold']))[-1] / 2 / cut.BOW
