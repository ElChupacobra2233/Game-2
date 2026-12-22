"""One finished coat: thinned cloth, hems, flaps, snaps, wire loop, drops; then what each point can see."""
import time
import numpy as np
import cut
from hang import Coat
from finish import *
from settle import HOOK


def garment(k, target=20500, Hk=HOOK, verbose=True, brass=2):
    z = np.load(k + '.npz') if isinstance(k, str) else k
    c = Coat(float(z['h']))
    t = time.time()
    S = Surface(c, z['x'])
    B = Build()
    F = cloth(B, S, target)
    cloth_faces = len(B.f[0])
    if verbose:
        print('thinned', len(c.tri), '->', len(F), f'{time.time()-t:.1f}s')
    hems(B, S, F)
    n0 = sum(map(len, B.f))
    for i, y in enumerate(np.linspace(.135, .725, 6)):
        snap(B, S, 'front_l', (.0, y), key='brass' if i == brass else 'steel')
        snap(B, S, 'front_r', (.0, y), r=.0052, h=.0034)
    for sg, n in ((1, 'front_l'), (-1, 'front_r')):
        g = flap(B, S, n, (sg * .165, .545), .165, .066, 'flap')
        for u in (-.055, .055):
            q, o = g(u, .050)
            snap(B, S, n, q, off=o)
    for sg, n in ((1, 'sleeve_l'), (-1, 'sleeve_r')):
        g = flap(B, S, n, (.035, cut.SLEEVE - .046), .095, .028, 'tab', nu=8, nv=3, lift=(.0022, .0024), r=.008)
        q, o = g(-.035, .014)
        snap(B, S, n, q, off=o)
        # two snaps near each front corner of the collar
    A = arclen()
    O = cut.BOW + cut.LEAF
    for sg in (1, -1):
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
