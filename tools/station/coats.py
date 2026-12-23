"""Three rubbered slickers on the vestibule rail, one amber and two almost black.

All are cut from one flat pattern in metres (coat/cut.py) and sewn. Each is
laid out as it was worn, held by the wire loop in its neck and let go: nobody
is inside, so the shoulders fall, the collar folds over the hook like a tent
and the sleeves hang in front. The fall is computed in coarse cloth and again
in cloth of half the grain. Then the coat is put in order as somebody would do
it by hand, folds from years in a locker are pressed in, and it falls on under
its own weight. The amber coat, which is seen from closest, gets the finest
grain. The results are thinned, hemmed and fitted with snaps, flaps, cuffs,
loop and hanging drops. What every point sees of the room, the desk lamp, the
glass and the lantern goes into the vertices.

The amber coat hung last night on somebody. Its arms were at his sides when he
hung it up, so they hang straight, open at the cuffs, with a soft place where
an elbow was. Its snaps are closed, one fold of the collar lies over the other
like the front of a hood, and it has turned on its loop until one shoulder
stands out from the wall. The dark ones have been there for years.

Cloth never falls the same way twice when anything about it changes, so the
three falls that hang in the game are stored in coat/falls. Run python
tools/station/coats.py to build models and sheet from them. Other parts: drape
computes new falls into build/coats, which then come first and take about half
an hour, look shows them in clay, and keep moves them to coat/falls. The models
in the game are built after that, from the stored falls. When the sheet has
changed, run relief.py too: the slicker over the dispatcher's chair is dyed from
it. Needs numpy, scipy, pillow, mitsuba and g++.
"""
import argparse
import sys
import time
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
WORLD = ROOT / 'game/world'
FONTS = ROOT / 'game/ui/fonts'
KEEP = ROOT / 'build/coats'
FALLS = HERE / 'coat/falls'
sys.path.insert(0, str(HERE / 'coat'))

RAIL, MIDDLE = 1.655, 6.045
# Where each coat hangs, the wear of its cloth, and how it was let go: the turn
# and tilt of the body, how far the arms point forward and the elbows are bent,
# folds that the elbows have kept, a cuff that was led somewhere by hand.
WORN = dict(half=.006, fold=2.5, collar=.6)
LAID = dict(r=.055, collar=95., rs=.045, open_=(55., 55.), arm=8.)
# What was done to it after that, step by step (coat/dress.py): kinked is an arm that dried bent, soft one that was only
# worn.
KINKED = [('elbow', 'l', .11, .335, .09, .024, .012, .006, (.86, -.51)), ('rest', 16), ('calm',), ('arm', 'r', 38.),
          ('packed', 1., 14.), ('dry', 3.), ('rest', 40), ('folds', 1.), ('rest', 5, 20.), ('rest', 14), ('dry', .4),
          ('edges', ((.04, -.08), (0., -.035), (0., .01)), .5, 1.33, 34), ('kept', .7), ('leaf', 'r', .45, 8.),
          ('rest', 24), ('calm',)]
SOFT = [('elbow', 'l', .11, .335, .045, .028, .018, .010, (.86, -.51), .075, .095, 3., .011), ('rest', 16), ('calm',),
        ('packed', .8, 8.), ('dry', 3.), ('rest', 40), ('folds', .9, 31, 'l'), ('folds', .8, 32, 'r'), ('cuffs',),
        ('rest', 5, 20.), ('rest', 14), ('dry', .4), ('kept', .7), ('rest', 16), ('calm',)]
# What hangs for years falls in long folds.
LONG = [('dried', 7., 6., 3.), ('ridges', 'r', (-.62, -.50, .017, .013), (-.16, -.10, -.015, .014), (.30, .26, .017, .013),
        (.74, .66, -.013, .014)), ('ridges', 'l', (-.45, -.40, .015, .013), (.05, .10, -.013, .014), (.50, .45, .015, .013)),
        ('fluted', 1., 'back'), ('fluted', .85, 'leaf'), ('cuffs',), ('rest', 8, 6.), ('parted', 2), ('rest', 8), ('calm', 5)]
COATS = {
    'coat_amber': dict(z=5.78, cloth=dict(WORN, B=3e-5, crumple=1.4, wseed=5, tape=.05), tucks=(0., 0.), kept=(.6, .35),
                       pose=dict(LAID, theta=88., roll=6., forward=(60., 50.), elbow=(38., 14.)),
                       finer=dict(B=2.6e-5, cling=.8, hug=.5, crumple=1.8, tape=.05), tidied=SOFT, turned=[
                           ('parted', 2), ('spin', 30.), ('leaf', 'r', 1., 7.), ('leaf', 'l', .5, 5.), ('rest', 20),
                           ('elbow', 'l', .11, .335, .05, .036, .024, .014, (.60, -.80), .075, .095, 3., .012),
                           ('rest', 12), ('folds', .6, 41, 'l'), ('folds', .5, 42, 'r'), ('cuffs',), ('rest', 8),
                           ('parted', 2), ('calm', 5), ('swing', 60.), ('parted', 2), ('leaf', 'l', 1.8, 3.),
                           ('leaf', 'r', 1.4, 8.), ('shut',), ('rest', 16), ('parted', 2), ('calm', 5),
                           ('dried', 6., 5., 2.), ('snapped',), ('lapped',), ('fluted', 1., 'leaf'), ('rest', 10),
                           ('corner', 'r', (.040, .012, -.020), 12), ('rest', 12), ('parted', 2), ('calm', 5)], grains=2,
                       finest=dict(B=2.2e-5, cling=1., crumple=1.9, firm=4., collar=6., tuck=.05, gap=.012, tape=.05),
                       last=[('cuffs',), ('rest', 10), ('parted', 2, 4), ('calm', 4)]),
    'coat_dark_a': dict(z=6.38, cloth=dict(WORN, B=4e-5, crumple=1.6, wseed=5), tucks=(.09,),
                        pose=dict(LAID, theta=88., roll=6., forward=(80., 60.), elbow=(70., 8.)),
                        hands=[('r', (-.68, .66, 5.66), .05)], finer=dict(B=2.6e-5, cling=.8, hug=.5, crumple=1.8),
                        tidied=KINKED, turned=[
                            ('parted', 3), ('spin', 52.), ('leaf', 'l', 2.2, 2.5), ('leaf', 'r', 1.2, 14.), ('shut',),
                            ('folds', 1.2, 61, 'r'), ('folds', 1.1, 62, 'l'), ('rest', 14), ('parted', 2),
                            ('calm', 5), *LONG], grains=1),
    'coat_dark_b': dict(z=6.66, cloth=dict(WORN, B=3e-5, crumple=1.3, wseed=22, cling=.4), tucks=(.02, .08),
                        pose=dict(LAID, theta=80., roll=-6., forward=(70., 80.), elbow=(20., 60.)),
                        finer=dict(B=2.6e-5, cling=.8, hug=.5, crumple=1.5),
                        tidied=[('dry', 3.), ('rest', 12), ('folds', 1., 47, 'l'), ('folds', 1., 48, 'r'), ('firm', 3.),
                                ('leaf', 'r', .9, 8.), ('leaf', 'l', 1.5, 4.), ('dry', .4), ('rest', 16), ('calm',)],
                        turned=[('parted', 3), ('spin', 14.), ('leaf', 'r', 1.4, 14.), ('leaf', 'l', 1.8, 3.), ('shut',),
                                ('rest', 12), ('corner', 'r', (.03, .07, -.04), 12), ('parted', 2), ('calm', 5),
                                ('slide', 'coat_dark_a', -.18, 18), ('rest', 6), ('parted', 1), ('calm', 5), *LONG],
                        grains=1),
}
GRAIN = .024
# How many triangles each coat may use before its hems and fittings.
FACES = dict(coat_amber=20200, coat_dark_a=11500, coat_dark_b=11500)
# Upper arm of the amber coat: the lettering hangs above a pocket for tickets.
POCKET = ('sleeve_r', .070, .232)


def settled(name):
    """the drape of one coat, on its own hook"""
    import cut
    from drop import HOOK
    from hang import Coat, halved
    grains = COATS[name]['grains']
    made = cut.mesh(GRAIN, 7)
    for _ in range(grains):
        made = halved(made)[0]
    new = KEEP / f'{name}_{grains}.npy'
    if new.exists():
        x = np.load(new)
    else:
        kept = np.load(FALLS / (name + '.npz'))
        x = kept['low'] + kept['x'] * kept['step']
    return Coat(GRAIN / 2 ** grains, M=made), x + [0, 0, COATS[name]['z'] - HOOK[2]]


def let_go(name):
    """laid out, dropped, and dropped once more in finer cloth"""
    import dress
    import drop
    q = COATS[name]
    coat = drop.Cloth(GRAIN, **q['cloth'])
    tucks = q['tucks']
    coat.stick(sum([coat.tuck(side, deep) for side, deep in zip('lr', tucks)], []))
    x = drop.hang(coat, q['pose'], led=[drop.held(coat, *hand) for hand in q.get('hands', ())], kept=q.get('kept', (0., 0.)))[0]
    coat, x = drop.finer(coat, x, 0, tucks, **q['finer'])
    hands = dress.Hands(coat, x)
    ordered(hands, name, q['tidied'])
    return hands


def ordered(hands, name, steps):
    import drop
    for what, *how in steps:
        if what == 'slide':
            # Every drape is computed on the hook of the first coat.
            other, at = settled(how[0])
            start = COATS[how[0]]['z'] - COATS[name]['z']
            how = [(at - [0, 0, COATS[how[0]]['z'] - drop.HOOK[2]], other.face), start + how[1], start, how[2]]
        getattr(hands, what)(*how)
        print(name, what, 'crossing', drop.crossings(hands.C.c, hands.x).sum(), flush=True)


def drape(names):
    import dress
    for name in names:
        q, start = COATS[name], time.time()
        hands = let_go(name)
        ordered(hands, name, q['turned'])
        np.save(KEEP / f'{name}_1.npy', hands.x)
        if q['grains'] == 2:
            hands = dress.finest(hands, **q['finest'])
            ordered(hands, name, q['last'])
            np.save(KEEP / f'{name}_2.npy', hands.x)
        print(name, f'{time.time()-start:.0f} s', flush=True)


def keep(names):
    """to a sixtieth of a millimetre; the models are then built from this and not from the finer drape"""
    FALLS.mkdir(exist_ok=True)
    for name in names:
        new = KEEP / f'{name}_{COATS[name]["grains"]}.npy'
        x = np.load(new)
        low, step = x.min(0), np.ptp(x, 0) / 65535
        np.savez_compressed(FALLS / (name + '.npz'), x=((x - low) / step + .5).astype(np.uint16), low=low, step=step)
        new.unlink()


def hung():
    """all three as they hang on the rail"""
    import roll
    import tidy
    cloth = {}
    for name in COATS:
        coat, x = settled(name)
        x = tidy.untangle(coat, x)
        cloth[name] = roll.up(coat, x, COATS[name]['rolled']) if 'rolled' in COATS[name] else (coat, x)
    return cloth


def models(names):
    import bake
    import garment
    import glb
    import hook
    from drop import HOOK
    cloth = hung()
    for name in names:
        coat, x = cloth[name]
        z = COATS[name]['z']
        made = garment.garment(coat, x, (*HOOK[:2], z), FACES[name], pocket=POCKET if name == 'coat_amber' else None,
                               turned=(1,) if 'rolled' in COATS[name] else ())[3]
        near = [(p, c.face) for k, (c, p) in cloth.items() if k != name]
        # Snaps, loop and drops are much smaller than the cloth that a vertex stands for: they shade nothing.
        cloth_only = made['f'][made['kind'][made['f'][:, 0]] == 0]
        front, lining = bake.vertices(bake.world([(made['p'], cloth_only)] + near), made)
        # Drops that let go of the hem carry their number and the way down.
        for k in range(2, made['kind'].max() + 1):
            drop = made['kind'] == k
            lining[drop] = k, 0, made['p'][drop, 1].mean(), 0
        size = glb.write(WORLD / (name + '.glb'), 'Amber' if name == 'coat_amber' else 'Dark', made['p'] - [-.89, RAIL, z],
                         made['n'], made['t'], made['uv'], front, made['f'], lining[:, [0, 2]])
        print(name, size, 'bytes', len(made['f']), 'triangles', made['p'].min(0).round(3), made['p'].max(0).round(3))
    # The hooks stand on a plank, and the coats hang under them.
    plank = bake.box((-.871, RAIL + .008, MIDDLE), (.038, .122, 1.65))
    near = [(p, c.face) for c, p in cloth.values()]

    def see(p, n, f):
        p = p + [-.89, RAIL, MIDDLE]
        return bake.look(bake.world([(p, f)] + near, [plank]), p, n, 64, 16)
    hook.write(WORLD / 'coat_hook.glb', see)


def sheet():
    import beads
    import letters
    import paint
    paint.write(WORLD / 'finishes')
    beads.write(WORLD / 'finishes')
    letters.write(WORLD / 'finishes', FONTS)


def look():
    import clay
    cloth = settled
    parts = []
    for name in COATS:
        coat, x = cloth(name)
        parts.append((x, coat.face, (.42, .26, .03) if name == 'coat_amber' else (.05, .053, .034)))
    clay.shot(parts, str(KEEP / 'clay.png'))


if __name__ == '__main__':
    options = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    options.add_argument('parts', nargs='*', help='models, sheet, drape, look or keep; the first two when left out')
    options.add_argument('--only', nargs='+', choices=list(COATS), default=list(COATS))
    asked = options.parse_args()
    parts = asked.parts or ['models', 'sheet']
    KEEP.mkdir(parents=True, exist_ok=True)
    if 'drape' in parts:
        drape(asked.only)
    if 'keep' in parts:
        keep(asked.only)
    if 'models' in parts:
        models(asked.only)
    if 'sheet' in parts:
        sheet()
    if 'look' in parts:
        look()
