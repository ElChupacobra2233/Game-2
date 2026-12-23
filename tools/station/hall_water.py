"""Water on the tiles of the south hall, and the boots that walked through it.

    python tools/station/hall_water.py [floor] [drops] [ripple] [prints]

Writes four maps to game/world/finishes:

    hall_water.png  1024x2048 over the floor (x -.89 to .89, z 4 to 8 m)
        R    how far the water has to come from the sill to arrive here: 1.02 m
        G    metres to the edge of the wet lane that the boots left, .5 is the
             edge, less is under water, and the ends are 25 cm away
        B    drops that hang in groups round the water and along the joints
        A    metres to the edge of the nearest sole, .5 is the edge, more is
             under the boot, and the ends are 16 mm away
    hall_drops.png  1024x1024, repeating every 50 cm
        R,G  slope of the drop, .5 is flat and the ends are one   B  height
        A    order in which drops appear, 1 where none ever does
    hall_ripple.png 512x512, repeating every 50 cm: water that has come to rest
        R,G  slope, .5 is flat and the ends are four times the usual slope
        B    the ragged edge of a film, .5 is the middle, ends three deviations
        A    grime, in the same way
    hall_prints.png 1024x2048, four different prints, two left and two right
        R    mud left by the lugs   G  metres to the edge of the sole as above
        B    water that stayed behind or came back   A  beads round the edge
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
from scipy.interpolate import PchipInterpolator

OUT = Path(__file__).resolve().parents[2] / 'game/world/finishes'
WIDTH, LENGTH, TILE = 1.78, 4., .3048
DEEP, BESIDE, RIM = 1.02, .25, .016
# One print fills a sheet of this size, as in _trail() of station.gd.
SHEET = np.array([.31, .62])
PUSHED = 1.06
RNG = np.random.default_rng(141197)


def fade(a, b, t):
    q = np.clip((t - a) / (b - a), 0., 1.)
    return q * q * (3. - 2. * q)


def noise(shape, scale, octaves=4, gain=.5, wrap=False, rng=None):
    """Band-limited noise around zero with unit deviation. Scale in pixels."""
    rng = rng or RNG
    total = np.zeros(shape)
    for i in range(octaves):
        s = scale / 2**i
        if s < .7:
            break
        k = 1 if wrap else max(1, int(s // 3))
        grain = ndimage.gaussian_filter(rng.standard_normal([n // k + 3 * (k > 1) for n in shape]), s / k, mode='wrap' if wrap else 'reflect')
        if k > 1:
            grain = ndimage.zoom(grain, k, order=3)[:shape[0], :shape[1]]
        total += gain**i * grain / grain.std()
    return total / total.std()


def byte(value):
    return np.clip(np.round(value * 255.), 0, 255).astype('uint8')


def steps():
    """Same trail as _trail() in station.gd: place, turn and which sheet."""
    for i in range(12):
        side = 1 if i % 2 == 0 else -1
        x = (.102 + .021 * np.sin(i * .847)) * side + .032 * np.sin(i * 1.339 + .091)
        z = 7.477 - i * .492 + .03 * np.sin(i * .847) + .012 * np.sin(i * 2.73)
        yield x, z, -side * .119 + .122 * np.sin(i * 1.31 + .679), (i >> 1) % 2 * 2 + (side > 0)


def floor_map():
    """Not a picture of a puddle: each level says how high the water must stand
    to cover a place, so that rain, flood and the visitor can move its edge."""
    rows, columns = 2048, 1024
    cell = LENGTH / rows
    z = 4. + (np.arange(rows) + .5) * cell
    x = -.89 + (np.arange(columns) + .5) * WIDTH / columns
    X, Z = np.meshgrid(x, z)
    grain = lambda size, *more: noise((rows, columns), size / cell, *more)
    broad, middle, fine, slow = grain(.13, 5, .62), grain(.045, 3, .6), grain(.014, 3, .75), grain(.40, 2)
    joint = np.minimum(np.abs((X / TILE + .5) % 1. - .5), np.abs((Z / TILE + .5) % 1. - .5)) * TILE
    # A thin film on wax pulls back into fingers and islands near its edge, and
    # runs ahead where the joints lead it.
    ragged = .060 * broad + .013 * middle + .0045 * fine + .020 * np.exp(-(joint / .005)**2)
    # Old wax and grease that it runs round.
    grease = fade(1.15, 1.85, .55 * middle + .80 * fine + .35 * broad)

    # From the sill, longest in the middle where the leaf is chewed.
    entry = 7.935 - Z + .34 * np.clip(np.abs(X - .02) - .36, 0., 1.)**1.3 - .10 * slow - 1.15 * ragged
    entry = np.maximum(entry, entry + .15 * grease)

    # What dripped ran together, and boots dragged it on into one long wet lane.
    trail = np.array(sorted((b, a) for a, b, *_ in steps()))
    lane = np.interp(z, trail[:, 0], ndimage.gaussian_filter1d(trail[:, 1], 1.1))
    lane += .045 * noise((rows, 1), .10 / cell, 1)[:, 0]
    width = np.interp(z, [4., 4.6, 5.6, 6.6, 7.3, 7.9], [.03, .06, .125, .165, .185, .24])
    walked = np.abs(X - lane[:, None]) - width[:, None] - .95 * ragged

    # Every boot sets down some water of its own.
    sheet = np.asarray(Image.open(OUT / 'hall_prints.png'), 'float64')[..., 1] / 255.
    under = np.zeros((rows, columns))
    for i, (px, pz, turn, kind) in enumerate(steps()):
        c, s = np.cos(turn), np.sin(turn)
        u, v = (c * (X - px) - s * (Z - pz)) / SHEET[0] + .5, (s * (X - px) + c * (Z - pz)) / SHEET[1] + .5
        q = (u > .01) & (u < .99) & (v > .01) & (v < .99)
        at = np.stack([(v[q] + kind // 2) * 1024. - .5, (u[q] + kind % 2) * 512. - .5])
        under[q] = np.maximum(under[q], ndimage.map_coordinates(sheet, at, order=1, mode='nearest'))
        a, b = c * (X - px) - s * (Z - pz), s * (X - px) + c * (Z - pz)
        round_it = np.hypot(np.maximum(np.abs(a) - .012, 0.), np.maximum(np.abs(b + .004) - .118, 0.)) - .050
        walked = np.minimum(walked, round_it - .030 * (1. - i / 18.) - .30 * ragged)
    walked = np.maximum(walked, -.030 + .060 * grease)

    # Drops hang in groups: along joints, beside the lane, and where it dripped. In the
    # lane itself the water has taken them.
    clump = np.clip(.35 + .75 * grain(.055, 4, .65) + .35 * grain(.25, 2), 0., 3.)
    along = np.exp(-(joint / .0035)**2) * np.clip(.2 + .9 * grain(.05, 3), 0., 2.)
    across = np.exp(-((np.abs((Z / TILE + .5) % 1. - .5) * TILE - .0015) / .0024)**2) * np.clip(.15 + .9 * grain(.07, 3), 0., 2.)
    away, dry = np.clip(walked, 0., 9.), fade(-.012, .003, walked)
    near = dry * (np.exp(-away / .040) + .055 * np.exp(-away / .11)) + .02 * np.exp(-np.clip(entry - .45, 0., 9.) / .14)
    # A joint that runs across the hall holds a row of them far beyond the lane.
    chance = clump**2. * (.0007 + near) * (1. + 7. * along) + 1.6 * across * dry * np.exp(-away / .13)
    chance = np.cumsum(chance.ravel())
    beads = np.zeros((rows, columns))
    for k in np.searchsorted(chance, RNG.random(9500) * chance[-1]):
        j, i = divmod(int(k), columns)
        wide, tall = np.clip(RNG.lognormal(np.log(.0027), .50), .0013, .0105), np.clip(RNG.lognormal(np.log(.0016), .28), .0010, .0030)
        reach, turn = int(wide / cell * 1.7) + 2, RNG.normal(0., .22)
        at = np.ix_(np.arange(max(0, j - reach), min(rows, j + reach + 1)), np.arange(max(0, i - reach), min(columns, i + reach + 1)))
        dx, dz = X[at] - X[j, i], Z[at] - Z[j, i]
        p, q = dx * np.cos(turn) + dz * np.sin(turn), dz * np.cos(turn) - dx * np.sin(turn)
        beads[at] = np.maximum(beads[at], (.10 + .90 * RNG.random()**5) * np.exp(-((p / wide)**2 + (q / tall)**2) * 1.6))
    out = np.stack([entry / DEEP, .5 + .5 * walked / BESIDE, beads, under], -1)
    Image.fromarray(byte(out), 'RGBA').save(OUT / 'hall_water.png', optimize=True)


def drops():
    """Every pixel belongs to the drop that comes first there."""
    n, size, count = 1024, .5, 38000
    rng = np.random.default_rng(3)
    clump = noise((n, n), 46., 4, .6, True)
    slope, height, order = np.zeros((n, n, 2)), np.zeros((n, n)), np.ones((n, n))
    x, y = rng.random(count) * n, rng.random(count) * n
    radius = np.clip(rng.lognormal(np.log(.00085), .36, count), .00045, .0026) * n / size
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
    """Waves between eight and eighty millimetres long. A film as thin as this has no shorter ones."""
    n, size, rng = 512, .5, np.random.default_rng(11)
    k = np.fft.fftfreq(n, size / n)
    kx, ky = np.meshgrid(k, k)
    q = np.maximum(np.hypot(kx, ky), 1e-9)
    # Water that crept in lies in long shallow swells across the hall.
    band = np.exp(-.7 * (q * .015)**2) * (1. - np.exp(-.7 * (q * .12)**2)) * q**-2.3 * (.8 + .4 * (ky / q)**2)
    wave = np.fft.fft2(rng.standard_normal((n, n))) * band
    gx, gy = (np.fft.ifft2(wave * f).real for f in (2j * np.pi * kx, 2j * np.pi * ky))
    usual = np.sqrt((gx**2 + gy**2).mean() / 2)
    edge = noise((n, n), 12., 2, .45, True, rng)
    dirt = noise((n, n), 17., 5, .8, True, rng)
    Image.fromarray(byte(np.stack([.5 + gx / usual / 8., .5 + gy / usual / 8., .5 + edge / 6., .5 + dirt / 6.], -1)),
                    'RGBA').save(OUT / 'hall_ripple.png', optimize=True)


def outline(shape, along, inner, outer):
    """Metres to the edge of a sole, more than nought within."""
    h, w = shape
    walk = np.linspace(along[0], along[-1], 400)
    ring = np.concatenate([np.stack([PchipInterpolator(along, outer)(walk), walk], 1), np.stack([PchipInterpolator(along, inner)(walk), walk], 1)[::-1]])
    canvas = Image.new('L', (w * 2, h * 2))
    scale = 2. * w / SHEET[0]
    ImageDraw.Draw(canvas).polygon([(scale * (a * PUSHED + SHEET[0] / 2), scale * (b * PUSHED + SHEET[1] / 2)) for a, b in ring], fill=255)
    body = np.asarray(canvas) > 127
    away = (ndimage.distance_transform_edt(body) - ndimage.distance_transform_edt(~body)) / scale
    return away.reshape(h, 2, w, 2).mean((1, 3))


def sole(left, seed, slip=0., filled=0., weight=1., arch=0.):
    """One boot, toe at the top, and the water that it pushed aside. Slip is how
    far the toe slid before it held, filled how much has run back since, and
    arch how much of the water under the instep closed again."""
    rng = np.random.default_rng(seed)
    w, h = 512, 1024
    px = w / SHEET[0]
    y, x = np.mgrid[:h, :w]
    x, y = (x + .5 - w / 2) / px, (y + .5 - h / 2) / px
    grain = lambda size, *more: noise((h, w), size, *more, rng=rng)

    # Measured round a rubber boot, size 46, worn over two pairs of socks. The
    # water gives way a little further than the rubber reaches. Under the arch
    # only the outer edge comes down.
    x, y = x / PUSHED, y / PUSHED
    along = np.array([-.172, -.169, -.160, -.139, -.103, -.060, -.020, .012, .040, .066, .100, .131, .154, .165, .168])
    whole = outline((h, w), along, -np.array([.003, .017, .031, .048, .0575, .0575, .0480, .0360, .0320, .0365, .0425, .0435, .0350, .0210, .003]),
                    np.array([.007, .026, .041, .055, .0630, .0615, .0545, .0465, .0420, .0430, .0465, .0460, .0365, .0220, .003]))
    ball = np.minimum(whole, .004 + 3.1 * x * x - y - .20 * (x + .01))
    heel = np.minimum(whole, y - .061 - 1.6 * x * x)
    tread = np.maximum(ball, heel)
    whole = whole + (.0010 * grain(9., 3, .6) - .0042 * fade(.55, 1.9, grain(34., 3))) * (np.abs(whole) < .012)

    # Bars stand across the sole and point to the toe. Every other one is cut in
    # the middle, the rest are notched from the side. A horseshoe runs round the
    # heel with short bars in it. Rubber gives, and half of it is worn away, so no
    # bar is straight and no channel as wide as the next.
    u, v = x - .003 + .0013 * grain(40., 3), y + .0019 * grain(52., 3)
    worn = .0011 * grain(16., 3, .6)
    pitch = .0262
    lift = (v + .1705 + .42 * np.hypot(u, .014)) / pitch
    bar, within = np.floor(lift), (lift % 1. - .5) * pitch
    middle = np.abs(u - .0035 * np.sin(bar * 2.7) - .30 * within) - .0022
    side = np.maximum(np.abs(within + .002) - .0019, .0145 + .004 * np.sin(bar * 1.9) - whole)
    lug = np.minimum(pitch * .5 - np.abs(within) - .0029, np.where(bar % 2 > .5, middle, side)) + worn
    shoe = np.minimum(.0125 - whole, np.abs(np.abs(np.arctan2(v - .112, u)) % .9 - .45) * np.hypot(u, v - .112) - .0018)
    step = .0112 - np.abs(((v - .0665 + .9 * u * u) / .0224) % 1. - .5) * .0224 - .0026
    lug = np.where(y > .036, np.maximum(shoe, np.minimum(step, whole - .0165)) + worn, lug)
    lug = fade(-.0006, .0012, lug) * fade(.0008, .0026, tread)
    # Not every lug picked up the same mud, and some came down on wax.
    each = np.sin(np.where(y > .036, np.floor((v + .3) / .0224) * 5.3, bar * 3.1) + np.where(u > 0., 1.7, 0.) * (bar % 2) + seed)
    row = np.abs(np.abs(u) - .022)

    # Weight goes through the ball and the outside of the heel.
    load = np.exp(-(((x - .008) / .080)**2 + ((y + .084) / .094)**2)**1.7) + 1.05 * np.exp(-(((x - .006) / .060)**2 + ((y - .114) / .058)**2)**1.6)
    load = np.clip(weight * load * (1. + .20 * grain(40., 4)), 0., 1.25)
    smear = np.zeros((h, w))
    if slip:
        # It came down, slid, and stood. The last place it stood in is the
        # clearest, and the way there is drawn in streaks across the channels.
        n = int(slip * px)
        shifts = range(3, n, 3)
        run = sum(ndimage.shift(lug, (-s, s * .12), order=1) for s in shifts) / len(shifts)
        streaks = ndimage.gaussian_filter(rng.standard_normal((h, w)), (.012 * px, .0009 * px))
        smear = fade(.030, -.045, y) * run * np.clip(.50 + .26 * streaks / streaks.std(), 0., .95)
        whole = np.maximum(whole, ndimage.shift(whole, (-n, n * .12), order=1, mode='nearest'))
    mud = np.clip((ndimage.gaussian_filter(lug, .9) - .45 + .10 * grain(2.2, 2)) * 4. + .5, 0., 1.)
    # Mud is squeezed out from under a lug and lies thickest along its edge.
    border = np.clip(ndimage.gaussian_filter(lug, 1.) - ndimage.gaussian_filter(lug, 7.), 0., 1.)
    mud *= np.clip(.60 + .8 * border + .16 * grain(6., 4, .7) + .7 * (load - .8) + .16 * each, .06, 1.) * np.clip(load * 2.2, 0., 1.)
    mud *= .08 + .92 * fade(-1.55, -.75, grain(30., 4, .6) + .28 * grain(3., 2))
    mud = np.maximum(mud, smear * np.clip(load * 1.6, 0., 1.))
    lug = np.maximum(lug, smear)

    # Water stays in the channels and under the arch, and creeps back from the side.
    chain = np.exp(-(row / .0050)**2) * (y < .012)
    held = grain(24., 4, .6) + .80 * chain + .75 * arch * fade(-.002, -.012, tread) - .45
    water = np.clip(1. - 1.15 * lug, 0., 1.) * fade(.0, .9, held) * fade(.0006, .0024, whole)
    if filled:
        front = x * .45 + (y + .03) * .95 + .026 * grain(44., 4, .6)
        back = fade(-.005, .005, front - (.150 - .30 * filled))
        mud *= 1. - .72 * back
        whole = np.where(back > .5, np.minimum(whole, -.004), whole)
        water = np.maximum(water * (1. - back), 0.)
    # Under the arch the rubber only brushed the water.
    brushed = fade(.0, -.010, tread) * (whole > 0.)
    whole = np.where(brushed > 0., np.minimum(whole, .0110 - .0115 * arch * brushed * (1. + .9 * grain(17., 3, .6))), whole)

    # Pushed out, it stands in beads along the edge and lies in spray beyond.
    x, y = x * PUSHED, y * PUSHED
    beads = np.zeros((h, w))
    for luck in rng.random(5200):
        cx, cy = rng.uniform(-.095, .095), rng.uniform(-.205, .200)
        far = -whole[int((cy / SHEET[1] + .5) * h), int((cx / SHEET[0] + .5) * w)]
        if far < -.0008 or rng.random() > np.exp(-max(far, 0.) / .0050) * (1. if luck < .45 else .22):
            continue
        wide, tall = np.clip(rng.lognormal(np.log(.0021), .45), .0010, .0064), np.clip(rng.lognormal(np.log(.0012), .25), .0008, .0021)
        j, i, reach = int((cy / SHEET[1] + .5) * h), int((cx / SHEET[0] + .5) * w), int(wide * px * 1.5) + 2
        at = np.ix_(np.arange(max(0, j - reach), min(h, j + reach + 1)), np.arange(max(0, i - reach), min(w, i + reach + 1)))
        turn = rng.normal(0., .35)
        u, v = x[at] - cx, y[at] - cy
        u, v = u * np.cos(turn) + v * np.sin(turn), v * np.cos(turn) - u * np.sin(turn)
        beads[at] = np.maximum(beads[at], np.exp(-((u / wide)**2 + (v / tall)**2) * 2.) * (.25 + .75 * rng.random()**2))
    out = np.stack([mud, .5 + .5 * whole / RIM, water, beads], -1)
    return byte(out[:, ::-1] if left else out)


def prints():
    # A clean one, one that slipped, the deepest, and one that filled up again.
    kinds = [dict(weight=1.05, arch=.2), dict(slip=.024, arch=.4), dict(weight=1.15, arch=.2), dict(filled=.40, weight=1.05)]
    sheet = np.concatenate([np.concatenate([sole(i % 2 == 0, 60 + i, **kinds[i]) for i in pair], 1) for pair in ((0, 1), (2, 3))])
    Image.fromarray(sheet, 'RGBA').save(OUT / 'hall_prints.png', optimize=True)


# The floor map takes the outline of the soles from the sheet of prints.
MAPS = {'prints': (prints, 'hall_prints'), 'floor': (floor_map, 'hall_water'), 'drops': (drops, 'hall_drops'), 'ripple': (ripple, 'hall_ripple')}

if __name__ == '__main__':
    for part in sys.argv[1:] or MAPS:
        make, name = MAPS[part]
        make()
        print(name, Image.open(OUT / f'{name}.png').size, (OUT / f'{name}.png').stat().st_size // 1024, 'KB')
