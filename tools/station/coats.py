"""Three rubbered slickers on the vestibule rail, one amber and two almost black.

All are cut from one flat pattern in metres (coat/cut.py), sewn, worn until
the elbows crease, hung from the collar loop and left to settle against the
wall, the dado rail and one another. The folds of the elbows and the long ones
below the collar are pressed into the drape, which is then thinned, hemmed and
fitted with snaps, flaps, cuffs, loop and hanging drops. What every point sees
of the room, the desk lamp, the glass and the lantern goes into the vertices.

Run python tools/station/coats.py for everything, which takes about a quarter
of an hour, or name the parts: drape, models, sheet, look. Drapes are kept in
build/coats. Needs numpy, scipy, pillow, mitsuba and g++.
"""
import argparse
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
WORLD = ROOT / 'game/world'
FONTS = ROOT / 'game/ui/fonts'
KEEP = ROOT / 'build/coats'
sys.path.insert(0, str(HERE / 'coat'))

# Where each coat hangs, and how it was let go: the turn and tilt of the body,
# how far arms and elbows are bent, the stiffness and the creases of its wear.
RAIL = 1.655
HANGS = {'coat_amber': 5.78, 'coat_dark_a': 6.38, 'coat_dark_b': 6.66}
WORN = dict(roll=5., forward=(48., 62.), elbow=(80., 55.), arm=20., r=.055, fold=2.7, collar=97., B=2.e-4)
POSES = {
    'coat_amber': dict(theta=32.38, roll=7.46, forward=(21.93, 48.22), elbow=(48.72, 33.15), arm=21.36, r=.05,
                       fold=2.71, collar=99.53, B=2.03e-4, wseed=82, crumple=1.14),
    'coat_dark_a': dict(WORN, theta=45., wseed=82, crumple=1.3),
    'coat_dark_b': dict(WORN, theta=52., roll=8., wseed=58, crumple=1.3),
}
# Folds kept from wear, pressed in after a coat has come to rest.
KEPT = {
    'coat_amber': dict(seed=1, deep=dict(sleeve_l=1.1, sleeve_r=.55, front_l=1., front_r=1.)),
    'coat_dark_a': dict(seed=2, deep=dict(sleeve_l=.7, sleeve_r=.75, front_l=1., front_r=1.)),
    'coat_dark_b': dict(seed=3, deep=dict(sleeve_l=.8, sleeve_r=.65, front_l=1., front_r=1.)),
}


def settled(name):
    from hang import Coat
    kept = np.load(KEEP / (name + '.npz'))
    return Coat(float(kept['h'])), kept['x']


def creased():
    """all three as they hang on the rail"""
    import tidy
    from press import press
    from settle import CARD, HOOK
    cloth = {}
    for name, z in HANGS.items():
        coat, x = settled(name)
        cloth[name] = coat, x + [0, 0, z - HOOK[2]]
    for name, (coat, x) in cloth.items():
        near = [(p, c.face) for k, (c, p) in cloth.items() if k != name]
        x = press(coat, x, near=near, card=CARD if name == 'coat_amber' else None, **KEPT[name])
        cloth[name] = coat, tidy.untangle(coat, x)
    return cloth


def drape(names):
    import settle
    from hang import Coat
    for name in names:
        pose = POSES[name]
        size = .0165
        coat, x, v, angle = settle.hang_up(pose, h=size, thick=.72 * size, frames=(46, 40, 64, 48, 12), card=settle.CARD,
                                           limit=-.605)
        extra = {}
        if name == 'coat_dark_b':
            # Hung a hand further along, then pushed up against its neighbour.
            # Every drape is computed on the hook of the first coat.
            _, other = settled('coat_dark_a')
            other = other - [0, 0, HANGS[name] - HANGS['coat_dark_a']]
            hook = np.array(settle.HOOK)
            aside = np.array([0, 0, .34])
            x, v, angle = settle.lean(coat, x + aside, np.zeros_like(x), angle, pose['B'], hook + aside, hook, other)
            other = other[other[:, 2] > x[:, 2].min() - .06]
            extra = dict(card=None, solid=other, solid_r=np.full(len(other), .008))
        coat, x = settle.finer(pose, coat, x, keep=(.75, .35), **extra)
        np.savez(KEEP / (name + '.npz'), x=x, h=coat.h)
        print(name, 'settled')


def models(names):
    import bake
    import garment
    import glb
    import hook
    from settle import HOOK
    cloth = creased()
    for name in names:
        coat, x = cloth[name]
        _, _, _, made = garment.garment(dict(x=x, h=coat.h), Hk=(*HOOK[:2], HANGS[name]))
        near = [(p, c.face) for k, (c, p) in cloth.items() if k != name]
        front, lining = bake.vertices(bake.world([(made['p'], made['f'])] + near), made)
        size = glb.write(WORLD / (name + '.glb'), 'Amber' if name == 'coat_amber' else 'Dark',
                         made['p'] - [-.89, RAIL, HANGS[name]], made['n'], made['t'], made['uv'], front, made['f'],
                         lining[:, [0, 2]])
        print(name, size, 'bytes', len(made['f']), 'triangles', made['p'].min(0).round(3), made['p'].max(0).round(3))
    hook.write(WORLD / 'coat_hook.glb')


def sheet():
    import beads
    import letters
    import paint
    paint.write(WORLD / 'finishes')
    beads.write(WORLD / 'finishes')
    letters.write(WORLD / 'finishes', FONTS)


def look(names):
    import clay
    from settle import HOOK
    cloth = creased()
    for name in names:
        coat, x = cloth[name]
        x = x - [0, 0, HANGS[name] - HOOK[2]]
        clay.shot([(x, coat.face, (.42, .26, .03))], str(KEEP / (name + '.png')), cams=('art', 'front', 'door'), h=900,
                  spp=24)


if __name__ == '__main__':
    options = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    options.add_argument('parts', nargs='*', help='drape, models, sheet or look; everything when left out')
    options.add_argument('--only', nargs='+', choices=list(HANGS), default=list(HANGS))
    asked = options.parse_args()
    parts = asked.parts or ['drape', 'models', 'sheet']
    KEEP.mkdir(parents=True, exist_ok=True)
    if 'drape' in parts:
        drape(asked.only)
    if 'models' in parts:
        models(asked.only)
    if 'sheet' in parts:
        sheet()
    if 'look' in parts:
        look(asked.only)
