"""Water on the tiles of the south hall, and the boots that walked through it.

    python tools/station/hall_water.py [floor] [drops] [ripple] [prints]

Writes four maps to game/world/finishes:

    hall_water.png  1024x2048 over the floor (x -.89 to .89, z 4 to 8 m)
        R    how far the water has to come from the sill to arrive here
        G    the same from the nearest boot print, or from what dripped between
        B    worn wax: 0 polished, 1 scuffed through
        A    grime that water draws back from
    hall_drops.png  1024x1024, repeating every 50 cm
        R,G  slope of the drop, .5 is flat and the ends are one   B  height
        A    order in which drops appear, 1 where none ever does
    hall_ripple.png 1024x1024, repeating every 50 cm: a troubled skin of water
        R,G  slope, .5 is flat and the ends are four times the usual slope
        B    height, .5 is the middle and the ends three times the usual height
    hall_prints.png 1024x2048, four different prints, two left and two right
        R    mud left by the lugs   G  how far the sole covered the floor
        B,A  slope of the water that was pushed out around it

The film follows joints and hollows because the arrival maps are the cost of
the cheapest way in, not a picture of a puddle. Rain, flood and the visitor
move its edge while the shift is running.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
from scipy.interpolate import PchipInterpolator
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import dijkstra

OUT = Path(__file__).resolve().parents[2] / 'game/world/finishes'
WIDTH, LENGTH, TILE = 1.78, 4., .3048
SHEET = .27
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
        tread |= (u / .060)**2 + (v / .172)**2 < 1.
    # Whoever walked here dripped all the way, a little to either side.
    trail = np.array(list(steps()))
    trail = trail[np.argsort(trail[:, 1])]
    middle = np.interp(Z, trail[:, 1], ndimage.gaussian_filter1d(trail[:, 0], 1.1))
    tread |= (RNG.random((rows, columns)) < .030 * np.exp(-((X - middle) / .045)**2)) & (Z > 4.6)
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
    """Every pixel belongs to the drop that comes first there."""
    n, size, count = 1024, .5, 26000
    rng = np.random.default_rng(3)
    clump = noise((n, n), 46., 4, .6, True)
    slope, height, order = np.zeros((n, n, 2)), np.zeros((n, n)), np.ones((n, n))
    x, y = rng.random(count) * n, rng.random(count) * n
    radius = np.clip(rng.lognormal(np.log(.00105), .52, count), .00045, .0062) * n / size
    rank = np.clip(rng.random(count) - .17 * clump[y.astype(int), x.astype(int)], 0., .98)
    for i in np.argsort(-rank):
        r = radius[i]
        reach = int(r * 1.5) + 2
        ix, iy = np.arange(int(x[i]) - reach, int(x[i]) + reach + 1), np.arange(int(y[i]) - reach, int(y[i]) + reach + 1)
        dx, dy = (ix + .5 - x[i])[None], (iy + .5 - y[i])[:, None]
        # Drops that hang on to grit are never quite round.
        turn, long = rng.random() * 6.283, 1. + .28 * rng.random()
        u, v = (dx * np.cos(turn) + dy * np.sin(turn)) / r / long, (dy * np.cos(turn) - dx * np.sin(turn)) / r * long**.5
        angle = np.arctan2(v, u)
        q = np.hypot(u, v) / (1. + .09 * np.sin(2 * angle + rng.random() * 6.28) + .07 * np.sin(3 * angle + rng.random() * 6.28))
        inside = q < 1.
        # The water meets the wax at some forty degrees. Large drops lie flatter.
        steep = .74 * min(1., (.0016 * n / size / r)**.35)
        lean = steep * q / np.maximum(np.hypot(dx, dy), 1e-6)
        at = np.ix_(iy % n, ix % n)
        order[at] = np.where(inside, rank[i], order[at])
        height[at] = np.where(inside, (1. - q * q) * r * size / n * steep * .5, height[at])
        slope[at] = np.where(inside[..., None], -lean[..., None] * np.stack(np.broadcast_arrays(dx, dy), -1), slope[at])
    Image.fromarray(byte(np.concatenate([.5 + .5 * np.clip(slope, -1., 1.), np.clip(height / .0012, 0., 1.)[..., None], order[..., None]], -1)),
                    'RGBA').save(OUT / 'hall_drops.png', optimize=True)


def ripple():
    """Waves between two and fifty millimetres long, steeper the shorter they are."""
    n, size = 1024, .5
    k = np.fft.fftfreq(n, size / n)
    kx, ky = np.meshgrid(k, k)
    q = np.maximum(np.hypot(kx, ky), 1e-9)
    band = np.exp(-.7 * (q * .0022)**2) * (1. - np.exp(-.7 * (q * .05)**2)) * q**-1.2
    wave = np.fft.fft2(np.random.default_rng(11).standard_normal((n, n))) * band
    height, gx, gy = (np.fft.ifft2(wave * f).real for f in (1., 2j * np.pi * kx, 2j * np.pi * ky))
    usual = np.sqrt((gx**2 + gy**2).mean() / 2)
    Image.fromarray(byte(np.clip(np.stack([.5 + gx / usual / 8., .5 + gy / usual / 8., .5 + height / height.std() / 6.], -1), 0., 1.)),
                    'RGB').save(OUT / 'hall_ripple.png', optimize=True)


def sole(left, seed):
    """One boot, toe at the top, and the water that it pushed aside. 512x1024 px for 27 by 54 cm."""
    rng = np.random.default_rng(seed)
    w, h, big = 512, 1024, 3
    px = w / SHEET
    y, x = np.mgrid[:h, :w]
    x, y = (x + .5 - w / 2) / px, (y + .5 - h / 2) / px

    # Measured round a size 45 work boot.
    along = np.array([-.158, -.155, -.147, -.127, -.092, -.050, -.010, .022, .052, .082, .117, .141, .150, .154])
    inner = -np.array([.003, .015, .027, .042, .0495, .0485, .041, .036, .035, .0372, .0382, .032, .021, .003])
    outer = np.array([.009, .023, .035, .047, .0535, .0545, .049, .041, .037, .0382, .0392, .033, .022, .003])
    walk = np.linspace(along[0], along[-1], 260)
    ring = np.concatenate([np.stack([PchipInterpolator(along, outer)(walk), walk], 1),
                           np.stack([PchipInterpolator(along, inner)(walk), walk], 1)[::-1]])
    canvas = Image.new('L', (w * big, h * big))
    ImageDraw.Draw(canvas).polygon([((px * a + w / 2) * big, (px * b + h / 2) * big) for a, b in ring], fill=255)
    body = np.asarray(canvas.resize((w, h), Image.BOX), 'float64') / 255.
    within = ndimage.distance_transform_edt(body > .5) / px

    def channel(distance, wide):
        return np.clip((np.abs(distance) - wide * .5) * px + .5, 0., 1.)

    # Heavy lugs with channels between them that hold water: a line along the
    # ball and bowed ones across it, straight ones in the heel.
    ball, heel = y < .018, y > .060
    lugs = np.where(ball, channel(x - .004 - 1.4 * (y + .06)**2, .0062), 1.)
    for k in range(6):
        # The bars bow round the ball and open towards the edge, like a tyre.
        flare = .0068 + .055 * np.clip(.0165 - within, 0., 1.)
        lugs = np.where(ball, lugs * channel(y + (5.6 - .34 * k) * x * x + .137 - k * .0268 + .0062 * np.sign(x - .004), flare), lugs)
    for k in range(3):
        lugs = np.where(heel, lugs * channel(y - .0815 - k * .0255 + 2.2 * x * x, .0064 + .050 * np.clip(.0140 - within, 0., 1.)), lugs)
    lugs = np.where(heel, lugs * np.where(abs(y - .110) < .016, channel(x - .002, .0055), 1.), lugs)
    lugs = np.where(ball | heel, lugs, 0.) * body * np.clip(within / .0016, 0., 1.)

    # Weight goes through the ball and the outside of the heel.
    load = np.exp(-(((x - .005) / .060)**2 + ((y + .074) / .077)**2)**1.4) + 1.02 * np.exp(-(((x - .003) / .045)**2 + ((y - .112) / .048)**2)**1.3)
    load = np.clip(load * (1. + .20 * noise((h, w), 44., 4)), 0., 1.3)
    edge = ndimage.gaussian_filter(lugs, .9) - .46 + .10 * noise((h, w), 2.2, 2)
    mud = np.clip(edge * 4. + .5, 0., 1.) * np.clip(1.1 + .30 * noise((h, w), 7., 4, .7) + .6 * (load - .7), 0., 1.) * np.clip(load * 1.7, 0., 1.)
    whole = ndimage.gaussian_filter(body, 2.2) * np.clip(.55 + load * .6, 0., 1.)

    # It stands in short beads along the edge, where there was enough of it.
    out = ndimage.distance_transform_edt(body < .5) / px
    left_over = np.clip(1.5 * noise((h, w), 21., 3) - .55, 0., 1.)
    bead = np.exp(-((out - .0030) / .0036)**2) * (body < .5) * left_over
    gy, gx = np.gradient(ndimage.gaussian_filter(bead * 2.0, 1.6))
    out = np.stack([mud, whole, .5 - np.clip(gx * 2.2, -.5, .5), .5 - np.clip(gy * 2.2, -.5, .5)], -1)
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


MAPS = {'floor': (floor_map, 'hall_water'), 'drops': (drops, 'hall_drops'), 'ripple': (ripple, 'hall_ripple'), 'prints': (prints, 'hall_prints')}

if __name__ == '__main__':
    for part in sys.argv[1:] or MAPS:
        make, name = MAPS[part]
        make()
        print(name, Image.open(OUT / f'{name}.png').size, (OUT / f'{name}.png').stat().st_size // 1024, 'KB')
