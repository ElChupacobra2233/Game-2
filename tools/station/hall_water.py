"""Water on the tiles of the south hall, and the boots that walked through it.

    python tools/station/hall_water.py

Writes three maps to game/world/finishes:

    hall_water.png  1024x2048 over the floor (x -.89 to .89, z 4 to 8 m)
        R    how far the water has to come from the sill to arrive here
        G    the same from the nearest boot print
        B    worn wax: 0 polished, 1 scuffed through
        A    grime that water draws back from
    hall_drops.png  1024x1024, repeating every 60 cm
        R,G  slope of the drop   B  height   A  order in which drops appear
    hall_prints.png 1024x2048, four different prints, two left and two right
        R    mud left by the lugs   G  water between and around them
        B,A  slope of the water

The film follows joints and hollows because the arrival maps are the cost of
the cheapest way in, not a picture of a puddle. Rain, flood and the visitor
move its edge while the shift is running.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import dijkstra

OUT = Path(__file__).resolve().parents[2] / 'game/world/finishes'
WIDTH, LENGTH, TILE = 1.78, 4., .3048
SHEET = .48
RNG = np.random.default_rng(141197)


def noise(shape, scale, octaves=4, gain=.5, wrap=False):
    """Band-limited noise around zero with unit deviation. Scale in pixels."""
    total = np.zeros(shape)
    for i in range(octaves):
        s = scale / 2**i
        if s < .7:
            break
        grain = ndimage.gaussian_filter(RNG.standard_normal(shape), s, mode='wrap' if wrap else 'reflect')
        total += gain**i * grain / grain.std()
    return total / total.std()


def byte(value):
    return np.clip(np.round(value * 255.), 0, 255).astype('uint8')


def steps():
    """Same trail as _trail() in station.gd."""
    for i in range(12):
        side = 1 if i % 2 == 0 else -1
        x = (.102 + .021 * np.sin(i * .847)) * side + .032 * np.sin(i * 1.339 + .091)
        z = 7.477 - i * .492 + .03 * np.sin(i * .847) + .012 * np.sin(i * 2.73)
        yield x, z, -side * .119 + .122 * np.sin(i * 1.31 + .679)


def arrival(rows, columns):
    """Cheapest path from the sill, and from the prints, to every cell.

    Costs are metres of easy floor."""
    z = 4. + (np.arange(rows) + .5) / rows * LENGTH
    x = -.89 + (np.arange(columns) + .5) / columns * WIDTH
    X, Z = np.meshgrid(x, z)
    cell = LENGTH / rows
    joint = np.minimum(np.abs((X / TILE + .5) % 1. - .5), np.abs((Z / TILE + .5) % 1. - .5)) * TILE
    hollow = noise((rows, columns), .16 / cell, 4, .62)
    tile = RNG.normal(0., .28, (40, 40))[np.floor(Z / TILE).astype(int), np.floor(X / TILE).astype(int) + 8]
    cost = np.exp(.62 * hollow + tile) * np.where(joint < .0045, .74, 1.) * (1. + 1.5 * np.clip(np.abs(X) / .89, 0., 1.)**2.6)
    index = np.arange(rows * columns).reshape(rows, columns)
    edges = []
    for dy, dx in ((0, 1), (1, 0), (1, 1), (1, -1)):
        a = index[:rows - dy, max(0, -dx):columns - max(0, dx)]
        b = index[dy:, max(0, dx):columns + min(0, dx)]
        length = np.hypot(dy, dx) * cell * .5 * (cost.ravel()[a] + cost.ravel()[b])
        edges.append((a.ravel(), b.ravel(), length.ravel()))
    a, b, w = (np.concatenate(v) for v in zip(*edges))
    graph = coo_matrix((w, (a, b)), shape=(rows * columns,) * 2).tocsr()
    # Rain blows in along the whole sill, most of it under the loose corner.
    sill = index[-3, np.abs(x) < .47]
    tread = np.zeros((rows, columns), bool)
    for px, pz, turn in steps():
        c, s = np.cos(turn), np.sin(turn)
        u, v = c * (X - px) - s * (Z - pz), s * (X - px) + c * (Z - pz)
        tread |= (u / .052)**2 + (v / .150)**2 < 1.
    return [dijkstra(graph, directed=False, indices=i, min_only=True).reshape(rows, columns) for i in (sill, index[tread])]


def floor_map():
    rows, columns = 2048, 1024
    enlarge = lambda m: ndimage.zoom(ndimage.gaussian_filter(m, .8), (rows / 640, columns / 288), order=3)
    entry, walked = (enlarge(m) for m in arrival(640, 288))
    # A thin film on wax pulls back into fingers and islands near its edge.
    fine = noise((rows, columns), 9., 4, .55) * .055 + noise((rows, columns), 34., 3, .5) * .05
    level = np.clip(entry / 4.6, 0., 1.)**.8 + fine * (.35 + .65 * np.clip(entry / 2.4, 0., 1.))
    around = np.clip(walked / .8, 0., 1.) + .06 + fine * .55
    x = np.linspace(-.89, .89, columns)[None]
    lane = np.exp(-(x / .30)**2)
    wear = np.clip(.42 * lane + .20 * noise((rows, columns), 60., 4) + .16 * noise((rows, columns), 3., 2), 0., 1.)
    # Grime: soft blotches with gritty edges, and a few heel scuffs.
    dirt = noise((rows, columns), 9., 5, .8) + .55 * noise((rows, columns), 90., 2)
    dirt = np.clip((dirt - 1.2) * .9, 0., 1.)
    scuffs = Image.new('L', (columns, rows), 0)
    pen = ImageDraw.Draw(scuffs)
    for _ in range(90):
        cx, cy, a, r = RNG.normal(.5, .16) * columns, RNG.uniform(0, rows), RNG.normal(1.57, .5), RNG.uniform(18, 95)
        bend = RNG.normal(0., .5)
        points = [(cx + r * t * np.cos(a + bend * t), cy + r * t * np.sin(a + bend * t)) for t in np.linspace(-.5, .5, 9)]
        pen.line(points, fill=int(RNG.uniform(70, 230)), width=int(RNG.integers(1, 5)))
    marks = ndimage.gaussian_filter(np.asarray(scuffs, 'float64') / 255., .8) * np.clip(.7 + .5 * noise((rows, columns), 2., 2), 0., 1.)
    Image.fromarray(byte(np.stack([np.clip(level, 0., 1.), np.clip(around, 0., 1.), wear, np.maximum(dirt, marks)], -1)), 'RGBA').save(OUT / 'hall_water.png', optimize=True)


def drops():
    n = 1024
    height, order = np.zeros((n, n)), np.ones((n, n))
    pixel = .6 / n
    count = 2600
    radius = np.clip(RNG.lognormal(np.log(.0014), .52, count), .0006, .0062) / pixel
    for r, cx, cy, rank in sorted(zip(radius, RNG.uniform(0, n, count), RNG.uniform(0, n, count), RNG.uniform(0, 1, count)), reverse=True):
        reach = int(np.ceil(r * 1.5)) + 1
        ys, xs = np.arange(int(cy) - reach, int(cy) + reach + 1), np.arange(int(cx) - reach, int(cx) + reach + 1)
        Y, X = np.meshgrid(ys - cy, xs - cx, indexing='ij')
        angle = np.arctan2(Y, X)
        a, b = RNG.uniform(0, 6.28, 2)
        edge = r * (1. + .10 * np.cos(2 * angle + a) + .06 * np.cos(3 * angle + b))
        q = np.hypot(X, Y) / edge
        dome = np.sqrt(np.clip(1. - q**2, 0., 1.)) * np.minimum(r, 9.) * .52
        iy, ix = np.ix_(ys % n, xs % n)
        over = dome > height[iy, ix]
        height[iy, ix] = np.where(over, dome, height[iy, ix])
        order[iy, ix] = np.where(over, rank, order[iy, ix])
    height = ndimage.gaussian_filter(height, .55, mode='wrap')
    gy, gx = np.gradient(np.pad(height, 1, mode='wrap'))
    gx, gy = gx[1:-1, 1:-1], gy[1:-1, 1:-1]
    order = np.where(height > .02, order, 1.)
    Image.fromarray(byte(np.stack([.5 - .5 * np.clip(gx / 1.4, -1, 1), .5 - .5 * np.clip(gy / 1.4, -1, 1),
                                   np.clip(height / 5., 0., 1.), order], -1)), 'RGBA').save(OUT / 'hall_drops.png', optimize=True)


def sole(left, seed):
    """One boot, heel down, with the water it threw. 512x1024 px for 24 by 48 cm."""
    rng = np.random.default_rng(seed)
    w, h = 512, 1024
    px = h / SHEET
    at = lambda x, y: (w / 2 + x * px, h / 2 + y * px)
    big = 3

    def outline(grow=0.):
        # Toe at the top. Measured round a size 45 work boot.
        side = [(-.004, -.153), (.021, -.150), (.040, -.134), (.050, -.107), (.052, -.077), (.047, -.044), (.038, -.012),
                (.033, .022), (.034, .058), (.038, .090), (.038, .118), (.030, .143), (.012, .154), (-.010, .154), (-.028, .143),
                (-.036, .118), (-.036, .088), (-.031, .056), (-.030, .022), (-.037, -.014), (-.046, -.046), (-.050, -.078), (-.045, -.112), (-.030, -.140)]
        p = np.array(side)
        k = np.arange(len(p) + 1)
        from scipy.interpolate import CubicSpline
        curve = CubicSpline(k, np.vstack([p, p[:1]]), bc_type='periodic')(np.linspace(0, len(p), 320))
        centre = np.array([0., 0.])
        away = curve - centre
        return curve + away / np.linalg.norm(away, axis=1)[:, None] * grow

    def fill(shapes):
        im = Image.new('L', (w * big, h * big), 0)
        d = ImageDraw.Draw(im)
        for s in shapes:
            d.polygon([(X * big, Y * big) for X, Y in (at(*q) for q in s)], fill=255)
        return np.asarray(im.resize((w, h), Image.BOX), 'float64') / 255.

    body = fill([outline()])
    inner = fill([outline(-.0115)])
    lugs = []

    def bar(x0, y0, x1, y1, thick, taper=1.):
        a, b = np.array([x0, y0]), np.array([x1, y1])
        n = np.array([-(b - a)[1], (b - a)[0]]) / np.linalg.norm(b - a) * thick * .5
        lugs.append([a - n, b - n * taper, b + n * taper, a + n])

    # Chevrons under the ball, square cleats along the edge, bars at the heel.
    for y in np.arange(-.127, -.018, .0262):
        bar(-.0030, y, -.0325, y + .0125, .0172, .92)
        bar(.0030, y, .0335, y + .0125, .0172, .92)
    for y in np.arange(.080, .138, .0235):
        bar(-.0235, y - .003, .0235, y + .003, .0158)
    centre = fill(lugs) * inner
    lugs = []
    ring = outline()
    walk = np.concatenate([[0.], np.cumsum(np.linalg.norm(np.diff(ring, axis=0), axis=1))])
    for s in np.arange(0., walk[-1], .0262):
        i = [min(int(np.searchsorted(walk, v)), len(ring) - 1) for v in (s, s + .0074, s + .0148, s + .0192)]
        if abs(ring[i[1]][1] - .028) < .029:
            continue
        outer = [ring[j] for j in i]
        lugs.append(outer + [p * [.74, .925] + [0., .0008] for p in reversed(outer)])
    edge = fill(lugs) * body * (1. - fill([outline(-.0135)]))
    waist = fill([[(-.017, .004), (.018, .002), (.020, .052), (-.018, .054)]]) * .55
    tread = np.clip(centre + edge + waist * (noise((h, w), 5., 3) > .2), 0., 1.)
    # Weight goes through the ball and the outside of the heel.
    Y, X = np.mgrid[:h, :w]
    x, y = (X - w / 2) / px, (Y - h / 2) / px
    load = np.exp(-(((x - .008) / .046)**2 + ((y + .082) / .060)**2)) + 1.05 * np.exp(-(((x - .008) / .036)**2 + ((y - .112) / .040)**2)) + .16
    load = np.clip(load * (1. + .22 * noise((h, w), 42., 3)), 0., 1.25)
    broken = np.clip(.86 + .42 * noise((h, w), 2.4, 3, .7) + .9 * (load - .35), 0., 1.)
    ragged = ndimage.gaussian_filter(tread, 1.1)
    mud = np.clip((ragged - .5 + .12 * noise((h, w), 2., 2)) * 5. + .5, 0., 1.) * broken * np.clip(load * 1.25, 0., 1.)
    # Water was squeezed out of the lugs and stands between and beside them.
    gap = np.clip(ndimage.gaussian_filter(fill([outline(.004)]), 2.5) - ragged, 0., 1.)
    ridge = np.clip(ndimage.gaussian_filter(ragged, 5.) * (1. - ragged) * 2.6, 0., 1.)
    beads = np.zeros((h, w))
    for _ in range(620):
        # Each step throws a ring of drops, long and thin the further they fly.
        base = ring[rng.integers(len(ring))]
        out = base / np.linalg.norm(base)
        fly = abs(rng.normal(0., .026)) + rng.exponential(.006)
        p = base + out * fly + rng.normal(0., .003, 2)
        cx, cy = at(*p)
        if not (6 < cx < w - 6 and 6 < cy < h - 6):
            continue
        r = np.clip(rng.lognormal(np.log(1.9), .55), .9, 7.5)
        reach = int(r * 3) + 2
        ys, xs = np.mgrid[max(0, int(cy) - reach):min(h, int(cy) + reach), max(0, int(cx) - reach):min(w, int(cx) + reach)]
        dx, dy = xs - cx, ys - cy
        along = dx * out[0] + dy * out[1]
        across = -dx * out[1] + dy * out[0]
        q = np.hypot(along / (1. + 16. * fly), across) / r
        part = beads[ys[0, 0]:ys[-1, 0] + 1, xs[0, 0]:xs[0, -1] + 1]
        np.maximum(part, np.sqrt(np.clip(1. - q * q, 0., 1.)) * min(1., r / 4.), out=part)
    pool = np.clip(1.15 + .55 * noise((h, w), 26., 3), 0., 1.)
    height = np.clip((.50 * gap + .34 * ridge) * pool + beads, 0., 1.)
    height = ndimage.gaussian_filter(height, 1.)
    gy, gx = np.gradient(height)
    out = np.stack([mud, height, .5 - np.clip(gx * 3.4, -.5, .5), .5 - np.clip(gy * 3.4, -.5, .5)], -1)
    if left:
        out = out[:, ::-1].copy()
        out[..., 2] = 1. - out[..., 2]
    return byte(out)


def prints():
    sheet = np.zeros((2048, 1024, 4), 'uint8')
    sheet[..., 2:] = 128
    for i in range(4):
        sheet[1024 * (i // 2):1024 * (i // 2 + 1), 512 * (i % 2):512 * (i % 2 + 1)] = sole(i % 2 == 0, 60 + i)
    Image.fromarray(sheet, 'RGBA').save(OUT / 'hall_prints.png', optimize=True)


if __name__ == '__main__':
    floor_map()
    drops()
    prints()
    for name in ('hall_water', 'hall_drops', 'hall_prints'):
        print(name, Image.open(OUT / f'{name}.png').size, (OUT / f'{name}.png').stat().st_size // 1024, 'KB')
