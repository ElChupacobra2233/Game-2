"""Finishes for the shell of the line room: painted block, asphalt tile, the
concrete slab, the veneer of its door, and the wear that belongs to one place.

    python tools/station/wing_finishes.py               # every sheet
    python tools/station/wing_finishes.py blocks wear   # only these

Needs NumPy, SciPy and Pillow, and hall_finishes.py for its tools. Nothing is
photographed or downloaded. Each sheet is built in metres and in the order the
real one was. All of them go to game/world/finishes:

    wing_blocks.png        2.4 x 1.2 m of hollow block, painted many times
        R  tone of the paint, .5 is neutral       G  dirt in pores and joints
        B  how soon a flake lets go, to the 6th    A  roughness
    wing_blocks_relief.png
        R, G  slope towards +u and up, .5 flat    B  depth of a joint
        A  how open the point is
    wing_tiles.png         8 x 8 nine inch asphalt tiles
        R  marbling, .5 is the body               G  wax and dirt that stayed
        B  joint, crack or broken corner          A  roughness of the bare tile
    wing_tiles_relief.png  as above, B  dust that settles there
    wing_slab.png          2.4 x 2.4 m of concrete poured on boards
        R, G  slope                               B  tone, .5 is neutral
        A  how open the point is
    wing_leaf.png          both faces of the door, 2 x .9 m wide and 2.12 m high
        RGB  colour, as display values            A  roughness
    wing_leaf_relief.png   R, G  slope   B  1 where the varnish is whole   A  open
    wing_wear.png          every plane once, in the charts of wing_light.py
        R  grime, soot and dust                   G  water: tide mark, salt, leak rings
        B  how much it is knocked or walked on    A  signed distance to a crack
"""
from __future__ import annotations

import sys
import time

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

import wing_plan as plan
from hall_finishes import F, OUT, Sheet, crack, display, domes, fade, fill, lerp, linear, runs, shard, tint, weep, trickle


def save(name, maps, seed=5):
    """Four channels from 0 to 1. A dither keeps slow changes from banding."""
    r = np.random.default_rng(seed)
    out = np.dstack([np.clip(m, 0., 1.).astype(F) for m in maps])
    Image.fromarray(np.clip(255. * out + r.random(out.shape, dtype=F), 0, 255).astype('u1')).save(OUT / f'wing_{name}.png', compress_level=9)
    print(f'  wing_{name}.png  {out.shape[1]}x{out.shape[0]}  mean {np.round(out.mean((0, 1)), 3)}  {(OUT / f"wing_{name}.png").stat().st_size / 1e6:.1f} MB', flush=True)


def relief(s, name, height, third, cavity, steep=1., every=1):
    """Slopes average well, so a smooth thing can do with every other texel."""
    nx, ny = s.slopes(height * steep)
    maps = [.5 + .5 * nx, .5 + .5 * ny, third, cavity]
    if every > 1: maps = [np.reshape(m, (m.shape[0] // every, every, m.shape[1] // every, every)).mean((1, 3)) for m in maps]
    save(name, maps, 6)


# --- Painted block ----------------------------------------------------------

BLOCK, COURSE, JOINT = .40, .20, .0100


def layout(s):
    """The bond: a number for each block, and metres from its nearest edge."""
    k = np.floor(s.y / COURSE).astype(int)
    row = k % 6
    shifted = s.x + .5 * BLOCK * (row % 2)
    i = np.floor(shifted / BLOCK).astype(int) % 6
    u = (shifted / BLOCK - np.floor(shifted / BLOCK)) * BLOCK - .5 * BLOCK
    v = (s.y / COURSE - k) * COURSE - .5 * COURSE
    u, v = np.broadcast_arrays(u, v)
    return row * 6 + i, u.astype(F), v.astype(F)


def blocks():
    s = Sheet(2.4, 1.2, 2048, 1024, 19610904)
    r = s.rng
    number, u, v = layout(s)
    per = lambda low, high: r.uniform(low, high, 36).astype(F)[number]

    # The blocks were laid fast. Each one stands a little proud or back, leans,
    # and has lost bits of its arrises in the lorry.
    ragged = .0009 * s.noise(.060, .012, 1.2) + .00035 * s.noise(.012, .004, .8)
    far = np.minimum(.5 * BLOCK - .5 * JOINT - np.abs(u), .5 * COURSE - .5 * JOINT - np.abs(v)) + ragged
    corner = np.hypot(np.maximum(0., np.abs(u) - .5 * BLOCK + .016), np.maximum(0., np.abs(v) - .5 * COURSE + .016))
    far -= np.maximum(0., corner - .012) * .9
    face = fade(-.0026, .0036, far)
    plane = per(-.00080, .00080) + per(-.0042, .0042) * u + per(-.0065, .0065) * v
    # Open-textured concrete: grains of basalt pumice, and holes between them.
    coarse = s.noise(.0085, .0034, .35)
    pits = fade(.95, 2.2, s.noise(.0110, .0040, .2)) + .7 * fade(1.2, 2.4, s.noise(.0056, .0028, .2))
    stone = .00024 * coarse - .00150 * pits * fade(-1.4, .9, s.noise(.11, .02, 1.)) + .00026 * s.noise(.12, .02, 1.)
    # Struck joints, half full of paint by now.
    bed = -.0031 + .0004 * s.noise(.08, .014, 1.1) + .00016 * s.noise(.007, .003, .4)
    bed += .0011 * fade(.0, .0045, -(v + .5 * COURSE - .0045)) * (np.abs(v) > .5 * COURSE - .012)
    raw = lerp(bed, plane + stone, face)

    # Six or seven coats. Every one filled the holes a little more and rounded
    # off what stood out, and they lie thickest in the joints.
    height = raw.copy()
    for coat, radius in ((.00020, .0011), (.00022, .0014), (.00026, .0019)):
        smooth = s.soften(height, radius)
        height = np.maximum(height, smooth - coat * 1.4) * .60 + smooth * .40
    drowned = np.clip((height - raw) / .0010, 0., 1.)
    # Brush: a hand wide, laid on across and drawn off at any angle.
    sweep = s.noise(.20, .05, 1.2)
    lean = .30 * s.noise(.30, .10, 1.3)
    hair = np.where(sweep > .25, s.bend(s.noise(.0034, .0021, .2, (22., 1.)), 0., lean * .02), s.bend(s.noise(.0034, .0021, .2, (1., 18.)), lean * .02, 0.))
    height += hair * .000030 * (.5 + .5 * face)
    # Heavy coats ran out of the joints and stopped half way down the block.
    sag = np.zeros(s.shape, dtype=F)
    for _ in range(46):
        x, k = r.random() * 2.4, r.integers(0, 6)
        y = k * COURSE + r.uniform(-.004, .020)
        size = .010 * 8.**r.random()
        t = np.linspace(0., 1., 7)
        path = np.stack([x + .0008 * np.cumsum(r.standard_normal(7)), y + t * size], 1)
        wide = r.uniform(.0030, .0062)
        s.mark(sag, path, wide, r.uniform(.45, .9), .6)
        s.mark(sag, path[-2:] + [0., .002], wide * 1.5, 1., .6, False)
    sag = s.soften(sag, .0011)
    height += sag * .00042

    # Tone: the film is thin on what stands out and thick in what lies back.
    tone = .5 + .020 * s.noise(.60, .10, 1.2) + .013 * hair * (.6 + .4 * np.sign(sweep)) + per(-.008, .008) + .010 * s.noise(.030, .006, .9)
    tone += .030 * np.clip(drowned, 0., 1.) - .020 * fade(.6, 2.2, coarse)
    # Somebody touched it up with a tin that did not match.
    for x, y, w, h, shift in ((.55, .33, .16, .12, .050), (1.86, .72, .21, .09, -.045), (1.22, 1.05, .10, .15, .035)):
        lip = .010 * s.noise(.10, .02, 1.)
        near = np.minimum(w - np.abs((s.x - x + 3.6) % 2.4 - 1.2), h - np.abs((s.y - y + 1.8) % 1.2 - .6)) + lip
        inside = fade(-.006, .008, near)
        tone += shift * inside
        height += .00005 * inside

    # Pores that no coat has closed are full of soot, and dust lies on the ledges.
    hollow = np.maximum(0., s.soften(height, .0030) - height)
    pore = fade(.00007, .00042, hollow) * fade(-.001, .006, far)
    under = np.roll(height, int(.0030 / s.dy), 0) - height
    seam = (1. - fade(-.0015, .0035, far)) * fade(-.9, 1.7, s.noise(.16, .016, 1.1))
    dirt = np.maximum(.72 * pore, np.maximum(.34 * fade(.0004, .0016, under), .30 * seam))
    dirt *= .55 + .45 * fade(-1., 1., s.noise(.25, .03, 1.1))

    # What will flake first: plates of paint near an arris or a hole.
    plate, _ = s.cells(.0105, (1.15, .9), .0011)
    small, _ = s.cells(.0050, (1., 1.), .0006)
    ease = .50 * np.exp(-np.maximum(far, 0.) / .010) * face + .16 * s.noise(.16, .02, 1.2) + .12 * s.noise(.040, .008, 1.)
    rank = .62 * s.per_plate(plate, ease + .20 * s.noise(.030, .004, 1.)) + .38 * s.per_plate(small, ease + .22 * s.noise(.014, .003, 1.))
    order = np.argsort(rank, axis=None)
    flake = np.empty(rank.size, dtype=F)
    flake[order] = np.linspace(0., 1., rank.size, dtype=F)
    flake = flake.reshape(rank.shape)
    flake *= .35 + .65 * fade(-.002, .003, far)
    # Only the first of them ever go. Give those most of the steps there are.
    flake = s.soften(flake, .0009)**6

    rough = .57 + .035 * s.noise(.35, .05, 1.2) + .020 * hair + .16 * dirt - .05 * drowned
    cavity = s.open(height, .0016, .0050) * (1. - .20 * dirt)
    save('blocks', [tone, dirt, flake, rough])
    relief(s, 'blocks_relief', height, 1. - face, cavity)
    return s


# --- Asphalt tile -------------------------------------------------------------

INCH9 = .2286


def tiles():
    size = 8 * INCH9
    s = Sheet(size, size, 1024, 1024, 19610911)
    r = s.rng
    i, j = np.floor(s.x / INCH9).astype(int), np.floor(s.y / INCH9).astype(int)
    number = np.broadcast_to(j * 8 + i, s.shape)
    u, v = np.broadcast_arrays(((s.x / INCH9) % 1. - .5) * INCH9, ((s.y / INCH9) % 1. - .5) * INCH9)
    per = lambda low, high: r.uniform(low, high, 64).astype(F)[number]
    turned = np.broadcast_to((i + j) % 2 == 0, s.shape)

    # The body was rolled with chips of another colour, which drew out into
    # streaks. Every other tile was laid the other way round.
    a = s.noise(.052, .0040, 1.1, (.30, 1.9)) + .6 * s.noise(.016, .0030, .8, (.25, 1.6))
    b = s.noise(.052, .0040, 1.1, (1.9, .30)) + .6 * s.noise(.016, .0030, .8, (1.6, .25))
    vein = np.where(turned, a, b) / 1.17
    marble = .5 + .16 * fade(.9, 2.2, vein) - .13 * fade(.8, 2.1, -vein) + .012 * s.noise(.006, .0035, .4)
    marble += per(-.040, .040)

    # Thirty-six years: the tiles have shrunk, and some have lifted or cracked.
    gap = per(.0001, .0011)
    ragged = .00035 * s.noise(.020, .0035, 1.)
    edge = .5 * INCH9 - np.maximum(np.abs(u), np.abs(v)) - gap + ragged
    joint = 1. - fade(.0, .0019, edge)
    split = np.zeros(s.shape, dtype=F)
    lost = np.zeros(s.shape, dtype=F)
    for _ in range(9):
        k = r.integers(0, 64)
        cx, cy = (k % 8 + .5) * INCH9, (k // 8 + .5) * INCH9
        side = r.integers(0, 4)
        along = r.uniform(-.7, .7) * .5 * INCH9
        start = [(cx + along, cy - .5 * INCH9), (cx + .5 * INCH9, cy + along), (cx + along, cy + .5 * INCH9), (cx - .5 * INCH9, cy + along)][side]
        piece = np.zeros(s.shape, dtype=F)
        crack(s, piece, start, (1.57, 3.14, -1.57, 0.)[side] + r.uniform(-.5, .5), INCH9 * r.uniform(.6, 1.2), .0011, .055, .7)
        split = np.maximum(split, piece * (number == k))
    for _ in range(13):
        k = r.integers(0, 64)
        sx, sy = r.choice([-1., 1.], 2)
        x, y = (k % 8 + .5 + .5 * sx) * INCH9, (k // 8 + .5 + .5 * sy) * INCH9
        size_ = .006 * 3.4**r.random()
        shape = np.zeros(s.shape, dtype=F)
        shard(s, shape, x - .25 * sx * size_, y - .25 * sy * size_, 1.8 * size_, 1.5 * size_)
        lost = np.maximum(lost, shape * (number == k))
    broken = np.maximum(np.maximum(joint, split), lost)

    # Old wax yellows and holds on where nobody treads: along joints, in dips.
    height = per(-.00022, .00022) + per(-.0024, .0024) * u + per(-.0024, .0024) * v
    curl = np.exp(-np.maximum(edge, 0.) / .012) * per(0., .00030)
    height += curl + .000045 * s.noise(.030, .008, 1.) + .000014 * s.noise(.0070, .0036, .3)
    scuff = s.scratches(420, (.010, .11), (.0011, .0030), .5, 1.6, None, .10, .5)
    scuff *= fade(-1., .6, s.noise(.02, .005, .8))
    height -= .000020 * scuff
    height = lerp(height, np.full(s.shape, -.0011, dtype=F), np.clip(broken, 0., 1.))
    height -= .0008 * lost
    height = s.soften(height, .0009)
    wax = np.clip(.45 * np.exp(-np.maximum(edge, 0.) / .010) + .26 + .20 * s.noise(.12, .012, 1.2) + .10 * s.noise(.018, .004, .9) - .35 * scuff, 0., 1.)
    rough = .60 + .05 * s.noise(.10, .012, 1.) + .13 * scuff + per(-.03, .03)
    dust = np.clip(.55 * broken + .30 * fade(-.4, 1.8, s.noise(.060, .008, 1.)) + .10 * scuff, 0., 1.)
    cavity = s.open(height, .0022, .006) * (1. - .55 * joint) * (1. - .6 * split)
    save('tiles', [marble + .035 * scuff, wax, broken, rough])
    relief(s, 'tiles_relief', height, dust, cavity)


# --- Concrete slab --------------------------------------------------------------

def slab():
    """Poured in one go on rough boards, struck after a week and never touched again."""
    s = Sheet(2.4, 2.4, 1024, 1024, 19610822)
    r = s.rng
    count = 14
    widths = r.uniform(.125, .215, count)
    edges = np.concatenate([[0.], np.cumsum(widths) * 2.4 / widths.sum()])
    wobble = .0014 * s.line(.8, .10, count + 1, 1.2, 'x')
    wobble[-1] = wobble[0]
    y = s.y + 0. * s.x
    which = np.zeros(s.shape, dtype=int)
    near = np.full(s.shape, 9., dtype=F)
    for k in range(count + 1):
        line = edges[k] + wobble[k][None, :]
        which += (y > line).astype(int)
        near = np.minimum(near, np.abs(y - line))
        if k in (0, count): near = np.minimum(near, np.abs(y - line - 2.4)); near = np.minimum(near, np.abs(y - line + 2.4))
    board = (which - 1) % count
    per = lambda low, high: r.uniform(low, high, count).astype(F)[board]
    middle = (.5 * (edges[1:] + edges[:-1])).astype(F)[board]
    # The boards had steps between them and stood a little askew. The cement
    # skin took that over, and of the grain only what a rough saw had raised.
    height = per(-.0018, .0018) + per(-.012, .012) * ((y - middle + 3.6) % 2.4 - 1.2)
    butt = r.uniform(0., 2.4, count).astype(F)[board]
    along = np.abs((s.x - butt + 3.6) % 2.4 - 1.2)
    height += np.where((s.x - butt) % 2.4 < 1.2, 1., -1.) * per(-.0007, .0007)
    sawn = (r.random(count)**2.5).astype(F)[board] * fade(-.4, 1.4, s.noise(.22, .05, 1.2))
    grain = s.noise(.020, .0052, .9, (9., 1.))
    height += .00011 * sawn * grain + .00030 * s.noise(.10, .02, 1.2) + .00007 * s.noise(.012, .005, .4)
    # Slurry pressed out between the boards. Most of the fins were knocked off
    # with the boards and took some of the edge along.
    ragged = near + .0011 * s.noise(.030, .010, .8)
    stands = np.clip(.15 + .75 * s.noise(.26, .06, 1.2), 0., 1.3)
    fin = np.exp(-(ragged / .0030)**2) * stands + .7 * np.exp(-(along / .0030)**2) * np.clip(.9 * s.noise(.12, .04, 1.1), 0., 1.2)
    torn = np.exp(-((ragged - .0020) / .0055)**2) * np.clip(-.1 + .9 * s.noise(.19, .05, 1.1), 0., 1.3) * (1. - np.clip(stands, 0., 1.))
    height += .0023 * fin - .0016 * torn
    # Air that could not get out: holes with a sharp rim.
    places = [(r.random() * 2.4, r.random() * 2.4, .0016 * 4.4**(r.random()**1.9)) for _ in range(760)]
    for x, y0, spread, n in ((1.02, 1.71, .11, 46), (.35, .62, .13, 50), (2.05, 1.12, .09, 34)):
        places += [((x + spread * r.standard_normal()) % 2.4, (y0 + .6 * spread * r.standard_normal()) % 2.4, .0017 * 3.2**r.random()) for _ in range(n)]
    hole, _ = domes(s, [(x, y0, q, q) for x, y0, q in places])
    height -= np.minimum(hole * .8, .0036)
    # Honeycomb along a seam or two where the slurry had run out: gravel, with
    # paste left on some of it.
    bare, stones = np.zeros(s.shape, dtype=F), []
    drift = s.noise(.075, .014, 1.1)
    for x, k, wide, long in ((.66, 8, .034, 3.4), (1.92, 3, .042, 2.6), (1.36, 11, .024, 4.4)):
        y0 = edges[k] + .4 * wide
        q = np.hypot(((s.x - x + 3.6) % 2.4 - 1.2) / long, (s.y - y0 + 3.6) % 2.4 - 1.2) / wide
        bare = np.maximum(bare, fade(.90, .35, q + .42 * drift))
        for _ in range(int(9000. * wide * wide * long)):
            u, v = r.uniform(-1.6, 1.6, 2)
            stones.append(((x + wide * long * u) % 2.4, (y0 + wide * v) % 2.4, .0028 * 3.2**(r.random()**1.4)))
    gravel, _ = domes(s, [(x, y0, q, .75 * q) for x, y0, q in stones])
    height = lerp(height, np.maximum(gravel * .8 - .0046, -.0040 + .0022 * fade(-.2, 1.2, drift)), bare)
    # Tone: the skin dried in clouds that care nothing for the boards. A board
    # that drank more left a darker print.
    tone = .5 + per(-.030, .030) + .036 * s.noise(.42, .06, 1.5) + .024 * s.noise(.11, .018, 1.2) + .013 * s.noise(.022, .006, .7)
    tone += .008 * sawn * grain + .035 * np.clip(fin, 0., 1.) - .030 * np.clip(torn, 0., 1.)
    tone -= .19 * fade(.0002, .0020, hole)
    tone -= .040 * fade(.35, 1.5, s.noise(.30, .035, 1.1)) * np.exp(-near / .030)
    tone = lerp(tone, .475 + .045 * s.noise(.014, .006, .4) - .17 * fade(.0016, .0002, gravel), bare)
    # Lime that bled out along the seams and hangs there in a crust.
    crust = np.exp(-near / .012) * fade(.55, 1.9, s.noise(.26, .025, 1.1))
    tone += .115 * crust
    height += .0006 * crust * s.noise(.010, .004, .5)
    cavity = s.open(height, .0030, .010)
    nx, ny = s.slopes(height)
    save('slab', [.5 + .5 * nx, .5 + .5 * ny, tone, cavity])


# --- Door -------------------------------------------------------------------------

LEAF = .895, 2.118


def veneer(s, x0, seed):
    """Flat cut birch, two leaves of it matched at the middle."""
    r = np.random.default_rng(seed)
    x = s.x - x0 - .5 * LEAF[0]
    lean = .010 * s.line(1.2, .3, 1, 1.4)[0][:, None]
    q = np.abs(x + .012 + lean)			# Distance from the match line: both sides mirror.
    wave = s.noise(.30, .07, 1.5, (1., 3.2))
    # A cathedral: rings of the log, cut through on the flat.
    rise = (s.y - 1.35) * .115 + .020 * wave
    rings = np.sqrt((q * 1.15 + .010)**2 + rise**2)
    phase = rings * 190. + .85 * s.noise(.10, .016, 1.1, (1., 5.5)) + .5 * wave
    late = .5 + .5 * np.sin(phase * 2. * np.pi * .34)
    late = late**3.2
    fibre = s.noise(.0060, .0021, .4, (1., 34.))
    fleck = fade(1.5, 2.8, s.noise(.0060, .0022, .2, (1., 9.)))
    cloud = s.noise(.30, .05, 1.2, (1., 2.4))
    return late, fibre, fleck, cloud


def leaf():
    w, h = LEAF
    s = Sheet(2. * w, h, 2048, 1024, 19610930, (False, False))
    r = s.rng
    up = h - s.y
    seen = np.zeros(s.shape + (3,), dtype=F)
    height, gloss, whole = (np.zeros(s.shape, dtype=F) for _ in range(3))
    for side in (0, 1):
        x0 = side * w
        half = (s.x >= x0) & (s.x < x0 + w)
        mask = np.broadcast_to(half, s.shape)
        x = s.x - x0
        lock = (.0700 if side == 0 else w - .0700)	# The knob is on the left as seen from the hall.
        out = 1. if side == 0 else -1.
        late, fibre, fleck, cloud = veneer(s, x0, 71 + side)
        # Birch under orange shellac under two coats of brown varnish.
        wood = tint((.150, .078, .030)) * (1. + .15 * cloud + .10 * fibre)[..., None]
        wood = lerp(wood, wood * tint((.60, .52, .46)), (.62 * late)[..., None])
        wood *= (1. - .30 * fleck)[..., None]
        coat = .40 + .035 * cloud + .02 * fibre
        lie = -.000030 * fleck - .000010 * fibre + .000016 * late
        full = np.ones(s.shape, dtype=F)

        # Varnish has crazed and gone blind where the damp reaches it.
        far = np.minimum(np.minimum(x, w - x), np.minimum(s.y, h - s.y))
        damp = 1. - fade(.0, .30, up + .05 * s.noise(.20, .03, 1.1))
        coat += .20 * damp
        wood = lerp(wood, wood * tint((.62, .60, .60)), (.55 * damp)[..., None])
        # Hands: the plate side at hand height, dark and polished, then through.
        hand = np.exp(-((x - lock - out * .030) / .085)**2 - ((up - 1.045) / .19)**2)
        push = np.exp(-((x - lock - out * .045) / .070)**2 - ((up - 1.36) / .13)**2)
        hand = np.clip((hand + .75 * push) * (1. + .30 * s.noise(.05, .008, 1.)), 0., 1.3)
        wood *= (1. - .52 * np.clip(hand, 0., 1.))[..., None]
        coat -= .10 * hand
        # Bare wood in the middle of that, grey with sweat.
        thin = hand + .07 * s.noise(.045, .012, 1.1, (1., 9.)) + .09 * fibre - .10 * late
        bare = fade(.68, 1.26, thin) * .62
        # Feet and trolleys: scuffs up to the knee, black from rubber heels.
        low = np.exp(-(np.maximum(0., up - .16) / .17)**2)
        kicks = s.scratches(230, (.02, .20), (.0011, .0036), .05, .55, .02 + .98 * low * mask, .10, .45)
        heel = s.scratches(70, (.02, .13), (.004, .013), .10, .5, .01 + .99 * np.exp(-((up - .24) / .11)**2) * mask, .22, .7)
        gouge = s.scratches(26, (.03, .22), (.0014, .0034), .05, .3, .05 + .95 * np.exp(-((up - .86) / .12)**2) * mask, .04, .3)
        fine = s.scratches(110, (.02, .20), (.0006, .0012), 1.2, .9, None, .05, .3)
        chip = np.zeros(s.shape, dtype=F)
        # Splinters off the lock edge and the foot, along the grain.
        for _ in range(34):
            at_foot = r.random() < .5
            cx = x0 + (r.uniform(.03, w - .03) if at_foot else (r.uniform(.0, .010) if side == 0 else w - r.uniform(.0, .010)))
            cy = h - r.uniform(.0, .016) if at_foot else r.uniform(.15, h - .1)
            shard(s, chip, cx, cy, r.uniform(.003, .010), r.uniform(.015, .075) * (1.4 if at_foot else 1.))
        # A hasp was moved once. Its holes were filled and touched in.
        plug = np.zeros(s.shape, dtype=F)
        for px, py in ((lock + out * .012, 1.235), (lock + out * .012, 1.275), (lock + out * .075, 1.255)):
            plug = np.maximum(plug, 1. - fade(.0036, .0046, np.hypot(x - px, up - py)))
        # Tape has been here and has taken the shine with it.
        for tx, ty, tw, th in ((.45, 1.78, .10, .014), (.33, 1.42, .013, .05), (.60, 1.415, .012, .045)):
            t = fade(-.002, .002, np.minimum(tw - np.abs(x - tx), th - np.abs(up - ty)) + .0015 * s.noise(.01, .003, .8))
            wood = lerp(wood, wood * tint((1.18, 1.12, 1.0)) + tint((.012, .010, .007)), (.55 * t)[..., None])
            coat += .16 * t
        worn = np.clip(np.maximum(np.maximum(bare, .8 * kicks), np.maximum(chip, gouge)), 0., 1.)
        pale = tint((.225, .150, .082)) * (1. + .16 * fibre - .25 * late)[..., None]
        grey = tint((.110, .086, .060)) * (1. + .16 * fibre)[..., None]
        wood = lerp(wood, lerp(pale, grey, np.clip(.75 * bare + .55 * damp, 0., 1.)[..., None]), worn[..., None])
        wood = lerp(wood, np.broadcast_to(tint((.013, .012, .011)), wood.shape), np.clip(.80 * heel * fade(-1.2, .5, s.noise(.010, .003, .8)), 0., 1.)[..., None])
        wood = lerp(wood, np.broadcast_to(tint((.085, .055, .030)), wood.shape), (.9 * plug)[..., None])
        wood *= (1. - .25 * fine)[..., None]
        # Dirt creeps in from the edges and under the plate, dust lies above.
        soot = .34 * np.exp(-far / .022) + .16 * fade(1.5, 2.1, up) + .10 * fade(-.3, 1.7, s.noise(.35, .06, 1.1))
        frame = np.minimum(.2745 + .012 - np.abs(x - .5 * w), .0445 + .012 - np.abs(up - 1.627))
        if side == 0: soot += .28 * fade(-.010, .012, frame)
        vent = np.maximum(np.abs(x - .5 * w) - .305, np.abs(up - .418) - .176)
        soot += .36 * np.exp(-np.maximum(vent, 0.) / .012)
        streak = s.noise(.040, .006, 1.1, (1., 22.))
        soot += .10 * fade(.4, 1.8, streak) * fade(.0, 1.2, 1.6 - up)
        rose = np.hypot(x - lock, up - 1.)
        soot += .40 * np.exp(-np.maximum(rose - .033, 0.) / .010)
        wood = lerp(wood, np.broadcast_to(tint((.022, .018, .013)), wood.shape), np.clip(soot, 0., .88)[..., None])
        coat = coat + .12 * np.clip(soot, 0., 1.)
        coat = lerp(coat, .66, worn)
        coat = lerp(coat, .52, np.clip(heel, 0., 1.))
        lie = lie - .000050 * kicks - .00010 * gouge - .00045 * chip - .000020 * fine - .00006 * bare - .00005 * plug
        lie += .00055 * s.noise(.55, .20, 1.5) * .6
        for field, value in ((seen, wood), (height, lie), (gloss, coat), (whole, 1. - worn)):
            field[mask] = np.broadcast_to(value, field.shape)[mask] if field.ndim == 2 else np.broadcast_to(value, field.shape)[mask]
    cavity = s.open(height, .0016, .0045)
    save('leaf', [*np.moveaxis(display(seen), -1, 0), gloss])
    relief(s, 'leaf_relief', height, whole, cavity, every=2)


# --- Wear that belongs to one place ---------------------------------------------

def charts():
    """The six planes as (offset, size) in pixels, laid out like the light on them."""
    import wing_light as light
    out = light.office.layout if hasattr(light.office, 'layout') else None
    return light, out


def scale():
    """Read the charts back from the constants that the shaders use."""
    import re
    text = (OUT.parent / 'wing_scale.gdshaderinc').read_text()
    vec = lambda name: np.array([float(v) for v in re.search(name + r' = vec\d\(([^)]*)\)', text)[1].split(',')])
    fit = np.tile(vec('WING_WEAR'), 2)
    return {k: vec('WING_' + k.upper()) * fit for k in ('north', 'east', 'south', 'west', 'floor', 'ceiling')}


SHEET = 992, 1232
SPAN = {'north': (plan.EAST - plan.SILL, plan.HEIGHT), 'south': (plan.EAST - plan.SILL, plan.HEIGHT),
        'east': (plan.SOUTH - plan.NORTH, plan.HEIGHT), 'west': (plan.SOUTH - plan.NORTH, plan.HEIGHT),
        'floor': (plan.EAST - plan.SILL, plan.SOUTH - plan.NORTH), 'ceiling': (plan.EAST - plan.SILL, plan.SOUTH - plan.NORTH)}
FROM = {'north': plan.SILL, 'south': plan.SILL, 'east': plan.NORTH, 'west': plan.NORTH, 'floor': plan.SILL, 'ceiling': plan.SILL}


def stair(s, points, fork=.0):
    """Signed distance to a crack that climbs through the bed and head joints.
    It opens in the middle and closes towards both ends."""
    p = np.asarray(points, 'f8')
    best = np.full(s.shape, .06, dtype=F)
    total = np.hypot(*np.diff(p, axis=0).T).sum()
    done = 0.
    x, y = s.x + 0. * s.y, s.y + 0. * s.x
    for a, b in zip(p[:-1], p[1:]):
        d = b - a
        size = max(np.hypot(*d), 1e-9)
        q = np.clip(((x - a[0]) * d[0] + (y - a[1]) * d[1]) / size**2, 0., 1.)
        away = np.hypot(x - a[0] - q * d[0], y - a[1] - q * d[1])
        sign = np.where((x - a[0]) * d[1] - (y - a[1]) * d[0] > 0., 1., -1.)
        t = (done + q * size) / total
        shut = .0052 * np.maximum(0., np.maximum(1. - t / .12, 1. - (1. - t) / .25))
        value = away + shut
        better = value < np.abs(best)
        best = np.where(better, sign * value, best)
        done += size
    return best


def climb(x, y, steps, way, foot=.0, head=.0):
    """Corner points of a stair through the bond, in metres from the floor. It
    starts at the upright joint next to x in the course on top of y, and runs on
    from both ends for a little: up the block below and into the bed above."""
    course = int(round(y / COURSE))
    y = course * COURSE
    shift = .5 * BLOCK * (course % 2 == 0)
    x = round((x - shift) / BLOCK) * BLOCK + shift
    out = [(x - way * .3 * foot, y - foot), (x, y)] if foot else [(x, y)]
    for k in range(steps):
        out.append((x, y + COURSE))
        y += COURSE
        out.append((x + way * .5 * BLOCK, y))
        x += way * .5 * BLOCK
    if head: out[-1] = (out[-2][0] + way * head, y)
    return out


def plane(name, seed):
    w, h = SPAN[name]
    return Sheet(w, h, int(round(w * 128)), int(round(h * 128)), seed, (False, False))


def walls(name, seed):
    s = plane(name, seed)
    r = s.rng
    x = s.x + FROM[name] + 0. * s.y
    up = plan.HEIGHT - s.y + 0. * s.x
    left = np.minimum(x - (plan.WEST if name in ('north', 'south') else plan.NORTH), (plan.EAST if name in ('north', 'south') else plan.SOUTH) - x)
    # Soot under the slab and over the lamps, dust in the corners.
    grime = .34 * fade(2.05, 2.85, up + .10 * s.noise(.60, .10, 1.2)) + .30 * np.exp(-np.maximum(left, 0.) / .16) + .07 * fade(-.4, 1.8, s.noise(1.1, .30, 1.3))
    grime += .26 * (1. - fade(.0, .42, up + .06 * s.noise(.3, .05, 1.)))
    grime += .10 * np.exp(-((up - .905) / .022)**2) * fade(-1., 1., s.noise(.25, .03, 1.))
    streak = s.noise(.070, .022, 1.1, (1., 24.))
    grime += .14 * fade(.5, 2.0, streak) * fade(2.75, 1.2, up)
    # Ground water has been up here more than once and has left its edge. Below
    # it the wall stays damp in places, and that is where the salt comes out.
    level = .25 + .055 * s.line(1.9, .30, 1, 1.4, 'x')[0][None, :] + .006 * s.noise(.16, .04, 1.)
    wet = {'north': .60, 'south': 1., 'east': .85, 'west': .65}[name]
    below = fade(.012, -.010, up - level)
    edge = np.exp(-((up - level) / .013)**2) * .30 + .18 * np.exp(-((up - .6 * level) / .012)**2)
    place = fade(-.3, 1.9, s.noise(.42, .10, 1.2) + .7 * np.exp(-((up - level + .06) / .07)**2) - .3)
    water = np.clip(wet * (edge + below * (.16 + .84 * place)), 0., 1.)
    knocked = .20 + .28 * np.exp(-((up - .33) / .20)**2) + .16 * np.exp(-((up - .92) / .14)**2) + .25 * np.exp(-np.maximum(left, 0.) / .05) + .10 * s.noise(.6, .12, 1.2)
    knocked += .30 * water
    split = np.full(s.shape, .06, dtype=F)

    def cut(points):
        nonlocal split
        path = [(px - FROM[name], plan.HEIGHT - py) for px, py in points]
        new = stair(s, path)
        split = np.where(np.abs(new) < np.abs(split), new, split)
    if name == 'west':
        # Hands feel for the switch, sleeves brush the frame.
        for cx, cy, a, b, much in ((4.930, 1.215, .085, .115, .75), (4.930, 1.05, .10, .17, .35), (5.02, 1.35, .10, .22, .28)):
            grime += much * np.exp(-((x - cx) / a)**2 - ((up - cy) / b)**2) * (1. + .3 * s.noise(.04, .008, 1.))
        door = np.maximum(np.abs(x - 5.63) - .4985, up - 2.199)
        grime += .42 * np.exp(-np.maximum(door, 0.) / .035) * fade(.1, .5, up) + .22 * np.exp(-np.maximum(door, 0.) / .12) * np.exp(-((up - 1.2) / .35)**2)
        knocked += .40 * np.exp(-np.maximum(door, 0.) / .03)
        # From both corners of the opening up to the slab, as in every such wall.
        cut([(5.150, 2.2)] + climb(4.9, 2.2, 2, -1, head=.12))
        cut([(6.110, 2.2)] + climb(6.4, 2.2, 3, 1, head=.10))
        cut(climb(7.3, .4, 4, 1, .05, .13))
    if name == 'south':
        cut(climb(1.6, 1.0, 6, 1, .04, .10))
        cut(climb(4.4, .2, 5, -1, head=.12))
        # Pipes sweat behind the batteries.
        grime += .20 * np.exp(-((up - .75) / .25)**2) * np.exp(-((x - 2.6) / 1.1)**2)
    if name == 'north':
        cut(climb(3.0, 1.8, 4, 1, .06, .12))
        cut(climb(1.2, .2, 3, 1, head=.08))
    if name == 'east':
        cut(climb(7.3, 1.2, 3, 1, .03, .10))
        # Heat of the lamps over the board has drawn soot up the wall.
        grime += .34 * np.exp(-((x - 6.01) / .85)**4) * fade(1.95, 2.35, up) * (1. + .2 * s.noise(.10, .02, 1.))
    # Bundles and boxes stood against it, and their ghosts are cleaner.
    for _ in range(3):
        cx, cy, a, b = r.uniform(1.4, 4.4) + (3. if name in ('east', 'west') else 0.), r.uniform(1.1, 2.0), r.uniform(.08, .22), r.uniform(.06, .16)
        inside = np.minimum(a - np.abs(x - cx), b - np.abs(up - cy))
        grime -= .10 * fade(-.006, .006, inside)
    return grime, water, knocked, split


def ground():
    s = plane('floor', 811)
    x, z = s.x + plan.SILL + 0. * s.y, s.y + plan.NORTH + 0. * s.x
    # From the door to the board and to the console, and along both.
    def trodden(a, b, wide):
        a, b = np.array(a), np.array(b)
        d = b - a
        q = np.clip(((x - a[0]) * d[0] + (z - a[1]) * d[1]) / max(d @ d, 1e-9), 0., 1.)
        return np.exp(-(np.hypot(x - a[0] - q * d[0], z - a[1] - q * d[1]) / wide)**2)
    path = np.zeros(s.shape, dtype=F)
    for a, b, wide, much in (((.9, 5.63), (1.9, 5.60), .30, 1.), ((1.9, 5.60), (3.4, 5.9), .36, .95), ((1.7, 5.55), (2.2, 5.2), .36, .9), ((3.65, 5.1), (3.65, 7.0), .36, .8), ((3.3, 6.2), (2.7, 7.0), .32, .62), ((2.9, 5.5), (3.5, 5.0), .30, .5)):
        path = np.maximum(path, much * trodden(a, b, wide))
    path = np.clip(path * (1. + .20 * s.noise(.32, .07, 1.1)), 0., 1.)
    wall = np.minimum(np.minimum(np.where(np.abs(z - 5.63) < .46, 9., x - plan.WEST), plan.EAST - x), np.minimum(z - plan.NORTH, plan.SOUTH - z))
    wall = np.maximum(wall, 0.)
    grime = .62 * np.exp(-wall / .055) + .30 * np.exp(-wall / .28) + .16 * fade(-.2, 1.7, s.noise(.6, .10, 1.1)) - .10 * path
    # What stands here keeps its dust. Racks, console, batteries, cabinet.
    for x0, x1, z0, z1 in ((4.35, 4.75, 5.0, 7.05), (1.62, 2.74, 4.10, 4.80), (1.9, 3.6, 7.4, 7.97), (3.35, 4.45, 4.15, 4.75)):
        d = np.hypot(np.maximum(np.maximum(x0 - x, x - x1), 0.), np.maximum(np.maximum(z0 - z, z - z1), 0.))
        grime += .46 * np.exp(-d / .045) + .14 * np.exp(-d / .16)
    # Under the leak in the slab the wax has gone white.
    ring = np.hypot((x - 2.05) / 1.15, z - 6.72) + .030 * s.noise(.22, .07, 1.1)
    water = .34 * np.exp(-((ring - .24) / .012)**2) + .16 * np.exp(-((ring - .17) / .014)**2) + .26 * (1. - fade(.19, .25, ring)) * fade(-.8, 1.2, s.noise(.16, .05, 1.))
    # The slab under the tiles has cracked right across, and the tiles followed.
    line = [(2.95, 0.)]
    r = s.rng
    while line[-1][1] < s.size[1]: line.append((line[-1][0] - .030 + .030 * r.standard_normal(), line[-1][1] + r.uniform(.05, .11)))
    split = stair(s, line)
    return grime, water, path, split


def overhead():
    s = plane('ceiling', 821)
    r = s.rng
    x, z = s.x + plan.SILL + 0. * s.y, s.y + plan.NORTH + 0. * s.x
    edge = np.minimum(np.minimum(x - plan.WEST, plan.EAST - x), np.minimum(z - plan.NORTH, plan.SOUTH - z))
    grime = .30 * np.exp(-np.maximum(edge, 0.) / .22) + .22 * fade(-.3, 1.7, s.noise(.8, .14, 1.2))
    for b in (4.72, 5.98, 7.24): grime += .22 * np.exp(-np.abs(z - b) / .11)
    grime += .55 * np.exp(-((x - 2.65) / .75)**4 - ((z - 5.223) / .16)**2) + .40 * np.exp(-((x - 4.15) / .28)**2 - ((z - 6.01) / .9)**4)
    # The roof drain above leaked for a winter. Each time the ring dried further out.
    water = np.zeros(s.shape, dtype=F)
    for cx, cz, size in ((2.02, 6.70, .34), (1.62, 6.52, .17), (2.38, 6.93, .13), (3.35, 4.44, .20)):
        q = np.hypot((x - cx) / 1.25, z - cz) / size + .13 * s.noise(.34, .10, 1.2) + .04 * s.noise(.12, .035, 1.)
        for at_, much in ((1., .95), (.80, .55), (.58, .45), (.33, .30)):
            water = np.maximum(water, much * np.exp(-((q - at_) / .030)**2) * (q > at_ - .001) + much * np.exp(-((q - at_) / .13)**2) * .55 * (q <= at_))
        water = np.maximum(water, .20 * (1. - fade(.9, 1.0, q)))
    split = stair(s, [(x_ - plan.SILL, z_ - plan.NORTH) for x_, z_ in ((1.06, 6.35), (1.42, 6.48), (1.70, 6.61), (2.04, 6.72), (2.33, 6.80), (2.71, 6.98), (3.02, 7.05))])
    more = stair(s, [(x_ - plan.SILL, z_ - plan.NORTH) for x_, z_ in ((3.0, 4.16), (3.18, 4.33), (3.36, 4.42), (3.71, 4.55), (3.95, 4.69))])
    split = np.where(np.abs(more) < np.abs(split), more, split)
    knocked = np.clip(.25 + .2 * s.noise(.5, .10, 1.1) + .6 * water, 0., 1.)
    return grime, water, knocked, split


def wear():
    size = SHEET
    sheet = np.zeros((size[1], size[0], 4), dtype=F)
    where = scale()
    for index, name in enumerate(('north', 'east', 'south', 'west', 'floor', 'ceiling')):
        maps = ground() if name == 'floor' else overhead() if name == 'ceiling' else walls(name, 800 + index)
        x, y, w, h = where[name] * [size[0], size[1], size[0], size[1]]
        x, y, w, h = (int(round(v)) for v in (x, y, w, h))
        maps = [np.clip(m, 0., 1.) for m in maps[:3]] + [np.clip(.5 + maps[3] / .06, 0., 1.)]
        cut = np.dstack([np.asarray(Image.fromarray(m.astype(F)).resize((w, h), Image.BILINEAR)) for m in maps])
        big = np.pad(cut, ((2, 2), (2, 2), (0, 0)), mode='edge')
        y0, x0 = max(0, y - 2), max(0, x - 2)
        y1, x1 = min(size[1], y + h + 2), min(size[0], x + w + 2)
        sheet[y0:y1, x0:x1] = big[y0 - y + 2:y1 - y + 2, x0 - x + 2:x1 - x + 2]
    save('wear', np.moveaxis(sheet, -1, 0))


SHEETS = {'blocks': blocks, 'tiles': tiles, 'slab': slab, 'leaf': leaf, 'wear': wear}

if __name__ == '__main__':
    for key in sys.argv[1:] or SHEETS:
        start = time.time()
        SHEETS[key]()
        print(f'{key} {time.time() - start:.0f} s', flush=True)
