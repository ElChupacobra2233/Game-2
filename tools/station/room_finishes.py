"""Finishes for the shell of the dispatch room: what the sheets of the hall do not have.

    python tools/station/room_finishes.py               # every sheet
    python tools/station/room_finishes.py carpet tiles  # only these

Needs NumPy, SciPy and Pillow. Nothing is photographed or downloaded. The walls
wear the olive paint and the boards that hall_finishes.py makes; the sheets here
say what happened to them in this room. All go to game/world/finishes:

    room_paint.png     The four walls above the rail, north, south, west and east
                       from the top, 7.4 by 2.05 m each. R smoke, G dirt, B the
                       distance to a crack, .5 on it, A how loose the paint is.
    room_marks.png     Sixteen cells of 128 mm with what was left on the walls: holes,
                       tape, scuffs, fingers. The share of light each lets through.
    room_frame.png     Enamel on steel, 1.6 by .4 m, X along the brush. R tone,
                       G how weak the film is, B how far rust has got, A gloss.
    room_frame_relief  R slope along X, G slope towards the top, B height, A openness.
    room_tiles.png     One ceiling board, .6167 by .57 m. R tone, G holes, BA slopes.
    room_tiles_wear    The whole ceiling, 7.4 by 5.7 m. Grey: how much water came
                       through, alpha: dust.
    room_carpet.png    Loop pile, .52 by .52 m. R ply, G height, BA slopes.
    room_carpet_wear   The whole floor, 7.4 by 5.7 m. R crushed, G soil, B stains, A lint.
    room_blind.png     The lowest 42 cm of a spring blind, 1.12 m wide, hem at the bottom.
                       R thread, G water marks, B where the filling has cracked out and
                       light comes through, A height of the creases.
"""
from __future__ import annotations

import sys
import time

import numpy as np
from PIL import Image
from scipy import ndimage

from hall_finishes import F, OUT, Sheet, fade


def store(name, *layers, seed=5, half=False):
    """Write one map from layers between 0 and 1, dithered against banding. What
    has no sharp edges is kept at half the size it was drawn at."""
    r = np.random.default_rng(seed)
    maps = np.dstack([np.broadcast_to(np.asarray(k, dtype=F), layers[0].shape) for k in layers])
    if half:
        size = maps.shape[1] // 2, maps.shape[0] // 2
        maps = np.dstack([np.asarray(Image.fromarray(maps[..., k]).resize(size, Image.BOX)) for k in range(maps.shape[2])])
    step = 255. * maps + r.random(maps.shape, dtype=F)
    file = OUT / f'room_{name}.png'
    Image.fromarray(np.clip(step, 0, 255).astype('u1'), 'LA' if len(layers) == 2 else None).save(file, compress_level=9)
    mean = ' '.join(f'{v:.3f}' for v in maps.mean((0, 1)))
    print(f'{name:13} {maps.shape[1]}x{maps.shape[0]}  mean {mean}  {file.stat().st_size / 1e6:.1f} MB', flush=True)


def packed(s, height):
    nx, ny = s.slopes(height)
    return .5 + .5 * nx, .5 + .5 * ny


def ramp(field, low, high):
    """Spread a field over 0 to 1 by its own quantiles."""
    a, b = np.quantile(field[::3, ::3], (low, high))
    return np.clip((field - a) / (b - a), 0., 1.)


# --- Enamel ----------------------------------------------------------------

def frame():
    """Brushed on over steel, over red lead, over what the last man left on."""
    s = Sheet(1.6, .4, 2048, 512, 19610412)
    r = s.rng
    brush = s.noise(.010, .0011, .45, (70., 1.))
    height = brush * .0000085 + s.noise(.060, .012, 1.2, (4., 1.)) * .000055
    # Coats have run a little along the edges, and set.
    curtain = s.noise(.040, .008, 1.1, (1.3, 1.)) * fade(.3, 1.6, s.noise(.22, .05, 1.2))
    height += np.maximum(curtain, 0.) * .000050
    # Old flakes that were painted over leave a step in every later coat.
    plate, seam = s.cells(.0075, (1.2, .85), .0008)
    old = s.per_plate(plate, s.noise(.050, .008, 1.2)) + .25 * s.per_plate(plate)
    buried = s.soften((old > 1.02).astype(F), .0006)
    height -= buried * .000085
    # What will come off next: whole plates, decided by how well each one holds.
    small, joint = s.cells(.0038, (1.25, .8), .0005)
    hold = .62 * s.per_plate(small, s.noise(.036, .0050, 1.15)) + .30 * s.per_plate(plate, s.noise(.090, .02, 1.2)) + .16 * s.per_plate(small)
    hold += .10 * np.exp(-joint / .00035) * (hold > .2)
    weak = ramp(s.soften(hold, .00055), .02, .9985)
    rust = ramp(s.noise(.050, .0016, 1.15) + .35 * s.noise(.0045, .0016, .6), .01, .995)
    tone = ramp(.7 * s.noise(.30, .05, 1.3, (2.5, 1.)) + .30 * s.noise(.020, .004, 1., (3., 1.)) + .16 * brush, .005, .995)
    gloss = ramp(s.noise(.16, .02, 1.3, (2., 1.)) + .2 * brush, .01, .99)
    grain = s.noise(.0032, .0013, .5)
    height += rust**3 * grain * .000010
    nx, ny = packed(s, height)
    store('frame', tone, weak, rust, gloss)
    store('frame_relief', nx, ny, .5 + .5 * np.clip(height / .0003, -1., 1.), s.open(height, .0012, .004), half=True)


# --- Ceiling ---------------------------------------------------------------

def tiles():
    """Felted mineral wool, sized white, pricked with pins and torn into fissures."""
    s = Sheet(.6167, .57, 1024, 1024, 19610930)
    r = s.rng
    height = s.noise(.10, .020, 1.2) * .00010 + s.noise(.012, .0024, .6) * .000060 + s.noise(.0032, .0015, .3) * .000022
    hole = np.zeros(s.shape, dtype=F)
    # Fissures: the wool was still wet when the roller pulled it, all one way.
    for _ in range(620):
        x, y = r.random() * .6167, r.random() * .57
        long, wide = .0035 * 6.5**r.random(), .0011 * 2.6**r.random()
        lean = .22 * r.standard_normal()
        t = np.linspace(-.5, .5, 9)
        sway = long * (.10 * r.standard_normal() * np.cos(3.1 * t + r.uniform(0, 6)) + .045 * r.standard_normal() * np.sin(9. * t + r.uniform(0, 6)))
        path = np.stack([x + t * long * np.cos(lean) - sway * np.sin(lean), y + t * long * np.sin(lean) + sway * np.cos(lean)], 1)
        s.mark(hole, path, wide, r.uniform(.6, 1.), .30)
        if r.random() < .35: s.mark(hole, path[r.integers(2, 7)] + [[0, 0], [.18 * long * r.standard_normal(), .16 * long * r.standard_normal()]], wide * .8, .9, .3)
    # A few are torn wide open. They are what one sees of a board from the desk.
    for _ in range(105):
        x, y = r.random() * .6167, r.random() * .57
        long, wide, lean = r.uniform(.012, .034), r.uniform(.0026, .0046), .20 * r.standard_normal()
        t = np.linspace(-.5, .5, 11)
        sway = long * (.09 * r.standard_normal() * np.cos(3.1 * t + r.uniform(0, 6)) + .05 * r.standard_normal() * np.sin(11. * t + r.uniform(0, 6)))
        path = np.stack([x + t * long * np.cos(lean) - sway * np.sin(lean), y + t * long * np.sin(lean) + sway * np.cos(lean)], 1)
        s.mark(hole, path, .55 * wide, 1., .25)
        s.mark(hole, path[2:9], wide, 1., .25)
        if r.random() < .6:
            k = r.integers(3, 8)
            s.mark(hole, path[k] + np.outer([0., .5, 1.], [.20 * long * r.standard_normal(), .22 * long * r.standard_normal()]), .5 * wide, 1., .3)
    ragged = s.noise(.004, .0014, .6)
    hole = np.clip(hole * (1. + .30 * ragged), 0., 1.)
    pins = np.zeros(s.shape, dtype=F)
    for _ in range(3400):
        x, y, size = r.random() * .6167, r.random() * .57, r.uniform(.0008, .0017)
        s.mark(pins, [(x, y), (x + 1e-5, y)], size, r.uniform(.5, 1.), .3, False)
    deep = np.maximum(hole, .85 * pins)
    lip = np.maximum(s.soften(deep, .0011) - deep, 0.)
    height += lip * .00012 - deep * .0011
    tone = ramp(.55 * s.noise(.30, .06, 1.3) + .35 * s.noise(.016, .003, .9) + .25 * s.noise(.0035, .0013, .3) - 1.1 * lip, .003, .997)
    nx, ny = packed(s, height)
    store('tiles', tone, deep, nx, ny)


# --- Carpet ----------------------------------------------------------------

def carpet():
    """Level loops, ten rows to the inch, of undyed yarn with grey and brown plies."""
    s = Sheet(.52, .52, 1024, 1024, 19840611)
    r = s.rng
    rows, stitches = 200, 164
    a, b = .52 / rows, .52 / stitches
    # Along a row the same yarn comes up again and again, turned a little each time.
    turn = np.cumsum(r.normal(2.3, 1.15, (rows, stitches)), 1) + r.uniform(0, 6.3, (rows, 1))
    turn += np.linspace(0, 1, stitches)[None, :] * (np.round(turn[:, -1:] / (2 * np.pi)) * 2 * np.pi - turn[:, -1:])
    ply = .5 + .5 * np.sin(turn)
    ply = np.clip(.16 + .50 * ply**1.5 + .17 * r.standard_normal((rows, stitches)), 0., 1.).astype(F)
    tall = np.clip(1. + .11 * r.standard_normal((rows, stitches)), .6, 1.3).astype(F)
    shift_x, shift_y = (.17 * r.standard_normal((rows, stitches)).astype(F) for _ in range(2))
    sway = .30 * s.line(.52, .05, 1, 1.)[0][:, None] * a
    u = (s.x + sway) / a
    v = np.broadcast_to(s.y / b, s.shape)
    i, j = np.floor(u).astype(int), np.floor(v).astype(int)
    height, yarn, twist = np.zeros(s.shape, dtype=F), np.zeros(s.shape, dtype=F), np.zeros(s.shape, dtype=F)
    for di in (-1, 0, 1):
        for dj in (-1, 0, 1):
            ci, cj = (i + di) % rows, (j + dj) % stitches
            # Every second row is stitched half a step on.
            x = (u - (i + di) - .5 - shift_x[ci, cj]) / .66
            y = (v - (j + dj) - .5 - .5 * (ci % 2) - shift_y[ci, cj] + (.5 * (ci % 2) > .4) * 0.) / .74
            dome = tall[ci, cj] * np.sqrt(np.clip(1. - x * x - y * y, 0., 1.))
            up = dome > height
            height = np.where(up, dome, height)
            yarn = np.where(up, ply[ci, cj], yarn)
            twist = np.where(up, np.sin(5.5 * x + 3.2 * y + turn[ci, cj].astype(F)), twist)
    fuzz = s.noise(.0030, .0011, .3)
    field = np.clip(yarn + .07 * twist + .05 * fuzz, 0., 1.)
    relief = height * .00115 + twist * .000045 + fuzz * .00003
    nx, ny = packed(s, s.soften(relief, .00045))
    store('carpet', field, np.clip(height / 1.12, 0., 1.), nx, ny)


WAYS = [
    # Width, weight and the line that feet take, in metres of the station.
    (.30, 1.00, [(.05, 1.25), (.00, 2.1), (.02, 3.0), (.00, 4.05)]),
    (.24, .62, [(.00, 3.7), (-.75, 3.25), (-1.75, 2.75), (-2.35, 2.55)]),
    (.22, .50, [(-.35, 1.6), (-1.3, 1.2), (-2.6, .75), (-3.0, .3)]),
    (.24, .55, [(.10, 2.9), (1.0, 2.75), (2.1, 2.55), (2.9, 2.55)]),
    (.24, .46, [(.75, 1.15), (1.8, .85), (2.75, .45)]),
    (.22, .40, [(2.2, 2.5), (2.65, 1.6), (2.7, .5)]),
]


def wear():
    """The floor of the room as 1984 to 1997 have left it."""
    s = Sheet(7.4, 5.7, 1024, 789, 19971114, (False, False))
    r = s.rng
    X, Z = s.x - 3.7, s.y - 1.7

    def along(line, bend):
        p = np.array(line, float)
        far = np.full(s.shape, 9., dtype=F)
        for a, b in zip(p[:-1], p[1:]):
            d = b - a
            t = np.clip(((X - a[0]) * d[0] + (Z - a[1]) * d[1]) / (d @ d), 0., 1.)
            far = np.minimum(far, np.hypot(X - a[0] - t * d[0], Z - a[1] - t * d[1]))
        return far + bend
    wander = .075 * s.noise(1.1, .30, 1.3)
    crush = np.zeros(s.shape, dtype=F)
    for wide, weight, line in WAYS:
        crush = 1. - (1. - crush) * (1. - weight * .92 * np.exp(-(along(line, wander) / wide)**2))
    # The casters have gone round and round in front of the desk.
    ring = np.hypot(X - .02, (Z - .98) / .92) + .05 * s.noise(.5, .12, 1.2)
    caster = np.exp(-(np.maximum(ring - .36, 0.) / .24)**2)
    crush = np.maximum(crush, .97 * caster)
    steps = s.noise(.34, .10, 1.1)
    crush = np.clip(crush * (1. + .16 * steps) + .06 + .05 * s.noise(.8, .2, 1.3), 0., 1.)
    # Soil goes with the feet, and comes in at the doorway.
    mouth = np.exp(-(np.maximum(4. - Z, 0.) / .80)**1.4) * np.exp(-(X / .95)**4)
    soil = .16 + .34 * crush**1.3 + .42 * mouth + .055 * s.noise(.9, .16, 1.3) + .05 * s.noise(.09, .02, .8)
    # Nobody cleans along the skirting.
    edge = np.minimum(np.minimum(X + 3.7, 3.7 - X), np.minimum(Z + 1.7, 4. - Z))
    soil += .30 * np.exp(-edge / .045) + .10 * np.exp(-edge / .25)
    soil = np.maximum(soil, .56 * caster + .10 * s.noise(.2, .04))
    stain = np.zeros(s.shape, dtype=F)
    ragged = s.noise(.10, .016, 1.1)
    for x, z, size, dark, rim in ((.93, .98, .115, .55, .5), (-.62, 1.48, .060, .45, .3), (-2.05, 2.86, .20, .60, .7), (-1.62, 2.98, .055, .5, .4), (1.55, 2.20, .15, .32, .6), (-2.75, 2.62, .40, .50, .8),
                                  (.32, 3.05, .045, .5, .2), (2.35, 1.35, .10, .28, .5), (-1.1, .35, .13, .30, .5), (.60, 1.72, .030, .6, .1), (.66, 1.80, .020, .6, .1), (.51, 1.66, .016, .5, .1)):
        far = np.hypot(X - x, (Z - z) * r.uniform(.85, 1.2)) + size * .16 * ragged
        inside = 1. - fade(size * .90, size * 1.04, far)
        tide = np.exp(-((far - size * .95) / (.05 * size + .004))**2)
        stain = np.maximum(stain, dark * ((1. - rim) * inside + rim * (.45 * inside + .75 * tide)))
    # Chair legs and cabinets that stood elsewhere have left their feet in the pile.
    for x, z in ((1.42, 1.02), (1.42, 1.50), (1.95, 1.02), (1.95, 1.50), (-1.52, 1.90), (-1.52, 2.32), (-1.10, 1.90), (-1.10, 2.32)):
        crush = np.maximum(crush, .9 * (1. - fade(.020, .030, np.maximum(abs(X - x), abs(Z - z)))))
    lint = np.clip(.35 + .22 * s.noise(.8, .2) + .35 * np.exp(-edge / .3) - .5 * crush + .3 * np.exp(-(np.hypot(X, Z - .2) / .9)**2), 0., 1.)
    store('carpet_wear', np.clip(crush, 0, 1), np.clip(soil, 0, 1), np.clip(stain, 0, 1), lint, half=True)


# --- Ceiling, as a whole ---------------------------------------------------

def leaks():
    """Where water has come through and dried, and what the air has blown along the boards."""
    s = Sheet(7.4, 5.7, 1024, 789, 19970202, (False, False))
    r = s.rng
    X, Z = s.x - 3.7, s.y - 1.7
    sx, sz = 7.4 / 12, 5.7 / 10
    i, j = np.floor((X + 3.7) / sx).astype(int), np.floor((Z + 1.7) / sz).astype(int)
    # Every board soaks from its own side, so a ring stops at the tee.
    own = r.uniform(-.13, .13, (12, 10)).astype(F)[np.broadcast_to(i, s.shape), np.broadcast_to(j, s.shape)]
    # A front that creeps through felt is smooth. It bulges where the wool is loose.
    ragged = .058 * s.noise(.55, .17, 1.9) + .032 * s.noise(.17, .060, 1.9) + .006 * s.noise(.035, .012, 1.2)
    water = np.zeros(s.shape, dtype=F)
    for x, z, wide, much in ((-2.80, 2.64, .62, 1.), (-2.52, 3.05, .30, .75), (-.62, 1.32, .27, .62), (1.45, -.36, .33, .66), (-3.42, -1.38, .30, .6), (2.20, 3.62, .40, .7), (.42, 3.28, .20, .56)):
        far = np.hypot(X - x, (Z - z) * r.uniform(.85, 1.2)) / wide
        water = np.maximum(water, np.clip(much * (1.18 - .62 * far) + ragged + .8 * own * (far < 2.), 0., 1.) * (far < 2.4))
    # Single drops that fell from a joist or a pipe above, away from the big leaks.
    for x, z, wide in ((-1.62, .52, .030), (-1.50, .66, .017), (.78, 2.30, .024), (.55, 2.06, .036), (-.16, 1.92, .015), (2.52, 1.62, .028), (3.02, .84, .019), (-2.02, 3.52, .033), (-.38, 3.06, .021)):
        far = np.hypot(X - x, Z - z) / wide
        water = np.maximum(water, (.58 - .28 * far + .2 * ragged) * (far < 2.))
    # Air leaks round every board and leaves its dust there, most of all by the registers.
    u, v = (X + 3.7) / sx - i, (Z + 1.7) / sz - j
    edge = np.minimum(np.minimum(u, 1. - u) * sx, np.minimum(v, 1. - v) * sz)
    soot = .16 + .10 * s.noise(1.4, .3, 1.3) + .15 * np.exp(-edge / .030) * fade(-.8, 1.2, s.noise(.7, .12, 1.2))
    soot = soot + r.uniform(-.07, .07, (12, 10)).astype(F)[np.broadcast_to(i, s.shape), np.broadcast_to(j, s.shape)]
    for x, z in ((2.775, -.275), (-2.775, 1.435)):
        away = np.maximum(abs(X - x) / (.5 * sx), abs(Z - z) / (.5 * sz))
        angle = np.arctan2(Z - z, X - x)
        comb = np.interp(angle + .10 * s.noise(.5, .12, 1.3), np.linspace(-np.pi, np.pi, 721), ndimage.gaussian_filter1d(r.standard_normal(721), 5., mode='wrap') * 2.6).astype(F)
        soot += .50 * np.exp(-np.maximum(away - 1., 0.) / .50) * np.clip(.80 + .20 * comb + .12 * s.noise(.3, .06, 1.2), .1, 1.4)
    # Two smokers sat at this desk for years.
    soot += .20 * np.exp(-((X - .1) / 1.1)**2 - ((Z - .5) / .9)**2)
    store('tiles_wear', water, np.clip(soot, 0., 1.))


# --- Walls -----------------------------------------------------------------

def paint():
    """Smoke, shoulders, heaters and thirty-six years of taking pictures down."""
    walls = []
    for k, long in enumerate((7.4, 7.4, 5.7, 5.7)):
        s = Sheet(7.4, 2.05, 1024, 256, 1997 + k, (False, False))
        r = s.rng
        along, up = s.x - (3.7 if k < 2 else 1.7), 2.85 - s.y
        ones = np.ones(s.shape, dtype=F)
        cloud = s.noise(2.2, .60, 1.5, (1., 1.2))
        streak = s.noise(.10, .016, .9, (1., 34.)) * fade(-.8, 1.2, s.noise(.8, .2, 1.2, (1., 2.5)))
        smoke = .24 + .56 * fade(1.35, 2.90, up + .10 * cloud) + .06 * cloud + .06 * streak * fade(1.3, 2.6, up)
        smoke += .24 * np.exp(-(2.85 - up) / .10)
        dirt = .10 + .045 * s.noise(1.6, .40, 1.4) + .022 * s.noise(.11, .018, .9, (1., 22.))
        # Shoulders and chair backs, at the heights where they come.
        band = np.exp(-((up - 1.36) / .16)**2) + .6 * np.exp(-((up - 1.00) / .07)**2)
        dirt += .20 * band * fade(-.6, 1.6, s.noise(1.1, .22, 1.3, (.7, 2.2))) + .26 * np.exp(-(up - .86) / .030)
        loose = np.zeros(s.shape, dtype=F)
        side = np.full(s.shape, 9., dtype=F)
        for kind, x, y, *rest in SPOTS[k]:
            if kind == 'plume':
                # Warm air climbs from the grille in tongues, one from each run of louvres. It
                # drops its dust where it slows down: thick at the foot, combed out at the top.
                wide, tall = rest
                comb = s.noise(.085, .022, 1.1, (1., 11.))
                lean = .040 * s.noise(.9, .24, 1.3)
                body = np.zeros(s.shape, dtype=F)
                for a, b, c in ((-.66, .37, .70), (-.02, .47, 1.), (.63, .33, .56)):
                    rise = np.clip((up - y) / (tall * c), 0., 1.3)
                    off = np.abs(along - x - a * wide + lean * (.2 + rise)) / (b * wide * (1.05 - .38 * rise))
                    tongue = (1. - fade(.52, 1.06, off + .06 * comb)) * (1. - fade(.18, 1.04, rise + .09 * comb))
                    body = np.maximum(body, tongue)
                foot = np.exp(-np.clip(up - y, 0., 9.) / .10) * (1. - fade(.94, 1.06, np.abs(along - x) / (1.06 * wide) + .02 * comb))
                dirt += (.52 * body * (1. + .22 * comb) + .22 * foot) * (up > y - .05)
            if kind == 'ghost':
                wide, tall, clean = rest
                q = np.maximum(abs(along - x) - wide * .5, abs(up - y) - tall * .5)
                inside = 1. - fade(-.004, .008, q)
                rim = np.exp(-(q / .012)**2) * (.45 + .55 * (up > y))
                smoke = smoke * (1. - clean * inside) + .06 * rim
                dirt = dirt * (1. - .7 * clean * inside) + .16 * rim
            if kind == 'hands':
                wide, tall, much = rest
                spot = np.exp(-((along - x) / wide)**2 - ((up - y) / tall)**2)
                dirt += much * spot * (.6 + .4 * fade(-1., 1., s.noise(.10, .025, 1.1)))
            if kind == 'damp':
                wide, tall, much = rest
                far = np.abs(along - x) / wide + np.clip((2.85 - up) / tall, 0., 9.)**1.4 + .16 * s.noise(.35, .03, 1.2, (1., 2.2))
                inside = 1. - fade(.90, 1.0, far)
                tide = np.exp(-((far - .97) / .035)**2)
                smoke += much * (.35 * inside + .60 * tide)
                loose = np.maximum(loose, .60 * inside * much * fade(-.9, .9, s.noise(.22, .05, 1.2)))
            if kind == 'run':
                size, much = rest
                walk = .010 * s.line(.6, .08, 1, 1.3)[0][:, None]
                t = np.clip((y - up) / size, 0., 1.)
                trail = np.exp(-((along - x - walk) / (.012 * (1.2 - .5 * t)))**2) * (up < y) * (1. - t)**.7
                dirt += much * trail
                smoke += .4 * much * trail
            if kind == 'loose':
                size, much = rest
                loose = np.maximum(loose, much * np.exp(-((along - x)**2 + (up - y)**2) / size**2))
            if kind == 'crack':
                heading, size = rest
                at, open_ = settle(s, r, along, up, (x, y), heading, size)
                near = np.abs(at) < np.abs(side)
                side = np.where(near, at, side)
                loose = np.maximum(loose, open_)
        # Elsewhere it has come off where chairs and boxes knock against it: a few places
        # to a wall, a large loss with crumbs round it, and sound paint for metres between.
        for _ in range(6 if k < 2 else 5):
            x0, y0 = r.uniform(.25, long - .25) + float(along[0, 0]), .88 + 1.25 * r.beta(1.2, 2.6)
            for n in range(r.integers(2, 8)):
                x, y = x0 + (.17 * r.standard_normal() if n else 0.), y0 + (.12 * r.standard_normal() if n else 0.)
                size = r.uniform(.030, .062) if n == 0 else r.uniform(.009, .024)
                loose = np.maximum(loose, r.uniform(.55, .92) * np.exp(-((along - x)**2 + (up - y)**2) / size**2))
        layers = [smoke, dirt, .5 + .5 * np.clip(side / REACH, -1., 1.), loose]
        if k > 1:
            layers = [np.where(s.x <= long + .05, f, f[:, [int(long / s.dx)]]) for f in (g * ones for g in layers)]
        walls.append([np.clip(f * ones, 0., 1.) for f in layers])
    store('paint', *[np.concatenate([w[c] for w in walls]) for c in range(4)])


REACH = .030	# Metres from a crack at which its distance runs out of range.


def blind():
    """Glazed holland after thirty-six summers over a radiator, and two leaks."""
    s = Sheet(1.12, .42, 2048, 768, 71, (False, False))
    r = s.rng
    thread = .55 * s.noise(.09, .0011, .55, (12., 1.)) + .45 * s.noise(.09, .0011, .55, (1., 12.))
    tone = .5 + .055 * thread + .075 * s.noise(.6, .05, 1.1)
    # Water stood in the cloth three times. It carries the dirt to its edge, so
    # each mark is a thin line on the outside and next to nothing within.
    water = np.zeros(s.shape, dtype=F)
    for depth, wild, much in ((.205, .024, 1.), (.150, .017, .55), (.262, .030, .34)):
        front = depth + wild * s.line(.7, .0014, 1, 1.05, 'x')[0]
        inside = s.y < front[None, :]
        inward, outward = s.reach(~inside), s.reach(inside)
        here = np.clip(.62 + .42 * s.noise(.5, .07, 1.), 0., 1.) * much
        line = np.where(inside, np.exp(-inward / .0021), np.exp(-(outward / .0007)**2))
        water += here * (.62 * line + np.where(inside, .26 * np.exp(-inward / .030) + .06, 0.))
    # Every turn on the roll breaks the filling along the same few lines.
    thin = np.zeros(s.shape, dtype=F)
    for turn in np.arange(.03, .42, .052):
        for _ in range(26):
            start, length = r.uniform(-.05, 1.1), min(.16, r.lognormal(np.log(.021), .8))
            x = np.linspace(start, start + length, 14)
            y = turn + r.normal(0., .0065) + .0007 * np.cumsum(r.normal(0., .5, 14)) + .004 * (x - .56)
            s.mark(thin, np.stack([x, y], -1), r.uniform(.0005, .0011), r.uniform(.12, .75))
    for _ in range(46):
        j, i = r.integers(4, s.shape[0] - 4), r.integers(4, s.shape[1] - 4)
        thin[j:j + 2, i:i + 2] = np.maximum(thin[j:j + 2, i:i + 2], r.uniform(.3, 1.))
    # Creases of the roll, two folds from the time it was pulled down crooked.
    height = .00022 * s.noise(.2, .03, 1.2)
    for turn, deep in ((.046, .0003), (.119, .00045), (.187, .0003), (.243, .0005), (.318, .00035), (.371, .0004)):
        way = turn + .006 * (s.x - .56) + .0011 * s.line(.6, .03, 1, 1., 'x')
        height = height + deep * np.exp(-((s.y - way) / .0023)**2) * np.clip(.7 + .5 * s.noise(.4, .08, 1.), 0., 1.3)
    for a, b, deep in (((.02, .09), (.41, .40), .0006), ((1.10, .12), (.79, .41), .00045)):
        a, b = np.array(a), np.array(b)
        n = np.array([a[1] - b[1], b[0] - a[0]]) / np.hypot(*(b - a))
        far = (s.x - a[0]) * n[0] + (s.y - a[1]) * n[1] + .0042 * s.noise(.7, .09, 1.2)
        height = height + deep * np.exp(-(far / .0036)**2) * np.clip(.35 + .5 * s.noise(.3, .06, 1.), 0., 1.)
    store('blind', np.clip(tone, 0., 1.), np.clip(water, 0., 1.), np.clip(s.soften(thin, .00045), 0., 1.),
          np.clip(.5 + height / .004, 0., 1.), half=True)


def settle(s, r, along, up, start, heading, size):
    """The house has settled and the plaster has parted at the corner of an opening.
    Gives the distance to the crack, one side of it negative, and how loose the
    paint is beside it. It runs dead before the crack does."""
    n = 46
    lean = np.zeros(n)
    for i in range(1, n): lean[i] = .80 * lean[i - 1] + .16 * r.standard_normal()
    jog = np.where(r.random(n) < .22, r.choice([-1., 1.], n) * r.uniform(.4, .9, n), 0.)
    a = heading + lean + jog
    path = np.concatenate([[start], start + np.cumsum(np.stack([np.cos(a), np.sin(a)], 1) * size / n, 0)])
    best, sign, share = (np.full(s.shape, v, dtype=F) for v in (9., 1., 0.))
    total = len(path) - 1
    for k in range(total):
        p, q = path[k], path[k + 1]
        if k == total - 1: q = q + (q - p) * 60.
        if k == 0: p = p - (q - p) * 20.
        d = q - p
        t = np.clip(((along - p[0]) * d[0] + (up - p[1]) * d[1]) / (d @ d), 0., 1.)
        ex, ey = along - p[0] - t * d[0], up - p[1] - t * d[1]
        far = np.hypot(ex, ey)
        near = far < best
        best = np.where(near, far, best)
        sign = np.where(near, np.where(d[0] * ey - d[1] * ex > 0., 1., -1.), sign)
        share = np.where(near, (k + t) / total, share)
    alive = (1. - fade(.55, 1., share)) * (np.hypot(along - start[0], up - start[1]) < 1.15 * size)
    beside = .40 * alive * np.exp(-(best / .055)**2) + .30 * alive * np.exp(-(best / .020)**2) * fade(.6, 1.7, s.noise(.16, .04, 1.2))
    return best * sign, beside


# What stands or stood against each wall: north and south by X, west and east by Z.
SPOTS = [
    [('plume', -2.62, .84, .52, 1.30), ('plume', 2.79, .84, .56, 1.40), ('run', -2.150, 2.19, 1.25, .40), ('run', -2.190, 2.21, .70, .25), ('run', 1.232, 2.19, 1.2, .36), ('run', 1.265, 2.16, .55, .22),
     ('ghost', 2.72, 1.72, .42, .34, .55), ('ghost', -2.95, 1.62, .30, .42, .50), ('loose', -2.16, .92, .10, .85), ('loose', 1.25, .95, .09, .8), ('loose', 1.24, 2.19, .07, .75), ('damp', -3.55, 0., .50, .55, .55),
     ('crack', -2.15, 2.20, 2.35, .85), ('crack', 1.23, 2.20, .85, .80), ('crack', -2.15, .95, 3.75, .5)],
    [('hands', -1.20, 1.28, .10, .13, .30), ('hands', -1.02, 1.16, .06, .26, .26), ('hands', 1.02, 1.14, .06, .28, .24), ('loose', -1.0, .98, .09, .85), ('loose', 1.0, 1.42, .07, .8), ('loose', -1.06, 1.31, .035, .8), ('loose', -1.55, .90, .06, .8),
     ('ghost', -3.15, 1.78, .46, .36, .55), ('ghost', 1.62, 1.95, .62, .40, .35), ('hands', -2.2, .98, .7, .06, .18),
     ('crack', -.95, 2.38, 2.45, 1.25), ('crack', .95, 2.38, .62, 1.1), ('crack', -2.75, .92, 1.35, .75)],
    [('damp', 2.78, 0., .70, .75, .80), ('ghost', 2.36, 1.74, .41, .52, .60), ('ghost', 3.30, 1.86, .26, .20, .45), ('run', -1.33, 2.47, 1.3, .36), ('run', 1.80, 2.47, 1.35, .42), ('run', 1.845, 2.45, .8, .25),
     ('loose', 1.80, .96, .10, .85), ('loose', -1.33, .97, .08, .8), ('loose', 1.80, 2.48, .08, .8), ('loose', 3.05, 1.18, .05, .8), ('crack', 1.80, 2.46, .75, .6), ('crack', 1.80, .95, -.25, .9)],
    [('ghost', -1.12, 1.62, .36, .46, .55), ('ghost', 1.86, 2.10, .30, .22, .45), ('hands', 2.64, 1.02, .34, .10, .22), ('hands', 3.55, 1.25, .20, .20, .18), ('loose', 3.4, .98, .09, .85), ('loose', -1.4, .95, .08, .8), ('damp', -1.55, 0., .35, .40, .45),
     ('crack', 1.95, 2.84, -1.35, 1.5), ('crack', -.95, 2.84, -1.75, .9), ('crack', 3.45, .90, 1.9, .8)],
]


# --- Marks -----------------------------------------------------------------

def marks():
    """What pictures, tape, chairs and hands have left on the paint. Sixteen cells of
    128 mm. Each holds how much light the mark lets through."""
    s = Sheet(.512, .512, 1024, 1024, 19971114, (False, False))
    r = s.rng
    clear = np.ones((*s.shape, 3), dtype=F)
    fine, coarse, wide = s.noise(.004, .0011, .7), s.noise(.020, .004, 1.1), s.noise(.055, .012, 1.2)
    tint = lambda *c: np.array(c, dtype=F)

    def soak(amount, colour):
        clear[...] *= 1. - np.clip(amount, 0., 1.)[..., None] * (1. - tint(*colour))

    def cell(i, j):
        """Coordinates round the middle of a cell in millimetres, Y down, and its own window."""
        x, y = (s.x - (i + .5) * .128) * 1e3, (s.y - (j + .5) * .128) * 1e3
        return x, y, ((abs(x) < 63.) & (abs(y) < 63.)).astype(F)

    dirt, soot = (.50, .45, .38), (.10, .085, .07)
    # Holes: two of nails, one of a plug, one of a screw that has rusted.
    for i, (size, run) in enumerate(((1.25, 0.), (1.05, 34.), (3.4, 0.), (1.8, 48.))):
        x, y, on = cell(i, 0)
        y = y + 20.
        far = np.hypot(x, y) * (1. + .07 * coarse)
        soak(on * .55 * np.exp(-(far / (2.6 * size + 1.5))**2), dirt)
        soak(on * .30 * np.exp(-(far / 13.)**2) * (1. + .3 * wide), dirt)
        soak(on * (1. - fade(size - .3, size + .35, far)), soot)
        rim = np.exp(-((far - size - .8) / .55)**2) * (y > 0)
        soak(on * .35 * rim, (.45, .42, .38))
        if i == 2:
            for a in (.5, 2.3, 4.4):
                along, off = x * np.cos(a) + y * np.sin(a), -x * np.sin(a) + y * np.cos(a) + 1.1 * coarse
                soak(on * .8 * np.exp(-(off / .30)**2) * fade(2.5, 4., along) * (1. - fade(9., 19., along)), soot)
        if run:
            t = np.clip(y / run, 0., 1.)
            width = 1.3 * (1. - .55 * t) + .15 * coarse
            trail = np.exp(-np.abs((x + 1.0 * np.sin(y * .09)) / width)**2.4) * (y > 0) * (1. - t)**.8
            soak(on * .62 * trail, (.62, .36, .18) if i == 3 else dirt)
    # Clear tape that nobody has scratched off. It has yellowed, and its edges hold dirt.
    for i, (long, tall, turn) in enumerate(((46., 19., .10), (30., 19., -.16), (58., 25., .04), (24., 25., 1.45))):
        x, y, on = cell(i, 1)
        u, v = x * np.cos(turn) + y * np.sin(turn), -x * np.sin(turn) + y * np.cos(turn)
        torn = long * .5 + 1.6 * coarse + .9 * fine
        # One end was cut by the teeth of the dispenser.
        teeth = long * .5 - .8 * np.abs(((v / 1.6) % 1.) - .5) * 2.
        inside = np.minimum(np.where(u > 0, torn, teeth) - np.abs(u), tall * .5 - np.abs(v))
        body = fade(-.15, .25, inside)
        loose = fade(.3, .9, wide + .4 * coarse)
        soak(on * body * (.62 - .34 * loose), (.80, .60, .32))
        soak(on * .55 * np.exp(-((inside - .1) / .55)**2), (.36, .29, .20))
        soak(on * body * .25 * fade(.6, 1.3, coarse), (.55, .46, .34))
    # Backs of chairs and corners of boxes.
    for i, (long, count) in enumerate(((112., 5), (96., 4))):
        x, y = (s.x - (2 * i + 1) * .128) * 1e3, (s.y - 2.5 * .128) * 1e3
        on = ((abs(x) < 126.) & (abs(y) < 62.)).astype(F)
        for _ in range(count):
            at, off, lean, bend = r.uniform(-18, 18), r.uniform(-26, 26), r.uniform(-.10, .10), r.uniform(-.0012, .0012)
            half, thick = long * r.uniform(.35, 1.), r.uniform(.8, 3.2)
            v = y - off - lean * (x - at) - bend * (x - at)**2
            t = np.abs(x - at) / half
            rub = np.exp(-np.abs(v / thick)**2.2) * np.clip(1. - t, 0., 1.)**.5 * fade(-.4, .9, .7 * s.noise(.012, .0014, .7, (6., 1.)) + .6 * wide)
            soak(on * .75 * rub, (.13, .12, .11))
        soak(on * .20 * np.exp(-(x / 70.)**2 - (y / 26.)**2) * (1. + .4 * wide), dirt)
    # Fingers, always in the same place.
    for i in range(2):
        x, y, on = cell(i, 3)
        soak(on * .30 * np.exp(-(x / 30.)**2 - (y / 34.)**2) * (1. + .5 * wide), (.62, .53, .40))
        for _ in range(9 + 3 * i):
            a, b, turn = r.normal(0, 15.), r.normal(0, 18.), r.normal(.2 if i else -.2, .35)
            u, v = (x - a) * np.cos(turn) + (y - b) * np.sin(turn), -(x - a) * np.sin(turn) + (y - b) * np.cos(turn)
            far = (u / 5.6)**2 + (v / (8.5 + 5. * r.random()))**2
            soak(on * r.uniform(.12, .34) * np.exp(-far**1.7) * (1. + .25 * coarse), (.55, .46, .34))
    # Coffee, and the shadow of a clip that held a cable.
    x, y, on = cell(2, 3)
    for a, top, run, thick in ((-14., -44., 78., 1.9), (3., -38., 34., 1.3), (19., -46., 56., 1.6)):
        t = np.clip((y - top) / run, 0., 1.)
        far = np.abs(x - a - 1.2 * np.sin(y * .05 + a)) / (thick * (.75 + .25 * t) + .12 * coarse)
        body = (1. - fade(.8, 1.15, far)) * fade(top - 1., top + 1., y) * (1. - fade(top + run - 1., top + run + 1., y))
        edge = np.exp(-((far - .9) / .22)**2) * fade(top - 1., top + 1., y) * (1. - fade(top + run - 1., top + run + 1.5, y))
        bead = np.exp(-((x - a - 1.2 * np.sin((top + run) * .05 + a))**2 + (y - top - run)**2) / (thick * 1.5)**2)
        soak(on * np.clip(.30 * body + .55 * edge + .55 * bead, 0., 1.), (.40, .24, .12))
    x, y, on = cell(3, 3)
    q = np.maximum(np.abs(x) - 11., np.abs(y) - 5.)
    soak(on * .55 * np.exp(-((q - .6) / .8)**2), dirt)
    for a in (-7., 7.): soak(on * (1. - fade(1.0, 1.7, np.hypot(x - a, y))), soot)
    clear[:] = np.clip(clear, 0., 1.)
    border = np.minimum(np.minimum(s.x, .512 - s.x), np.minimum(s.y, .512 - s.y))
    clear[border < .001] = 1.
    # Kept at half size, and clean where nothing is: the shader leaves those texels out.
    clear = clear.reshape(512, 2, 512, 2, 3).mean((1, 3))
    file = OUT / 'room_marks.png'
    Image.fromarray(np.clip(clear * 255. + .5, 0, 255).astype('u1')).save(file, compress_level=9)
    print(f"{'marks':13} {clear.shape[1]}x{clear.shape[0]}  {file.stat().st_size / 1e6:.1f} MB", flush=True)


ALL = {'frame': frame, 'tiles': tiles, 'leaks': leaks, 'carpet': carpet, 'wear': wear, 'paint': paint, 'marks': marks, 'blind': blind}


if __name__ == '__main__':
    for name in sys.argv[1:] or ALL:
        start = time.time()
        ALL[name]()
        print(f'  {time.time() - start:.1f} s', flush=True)
