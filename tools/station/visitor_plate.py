"""Model whoever waits at the south door and cast that shape onto the wet glass.

    python tools/station/visitor_plate.py                 # two or three minutes
    python tools/station/visitor_plate.py --only hand     # leave the other plate alone
    python tools/station/visitor_plate.py --clay FOLDER   # also photograph the model

Requires Blender's Python module and Mitsuba 3 (pip install bpy mitsuba).
Nothing here ships. The hand is the one that artists made and the operator has
too, CC0 1.0, see tools/desk/skin_model.py. The rest of the figure is modelled
here. No scan or photograph enters it. The outputs are

    game/world/finishes/visitor_body.png   light past the figure: near, soft, far. Rain on the coat
    game/world/finishes/visitor_hand.png   light past the hand: pressed, held off. Skin, water
    game/world/finishes/visitor_print.png  glass wiped clear, beads round it, drips. The arm at rest

A wet pane scatters what is behind it, so an edge blurs in proportion to its
distance. Every plate stores the share of light still getting through at a
given scatter. The hand is on the glass and stays sharp, the sleeve sinks
away from it and the head stands a forearm's length back. The print is what
the pads of that same hand touch, so it lies exactly under the palm.

Metres throughout. X runs to the right as seen from the hall, Y up from the
middle of the pane, Z away from the hall with the outer face at zero.
"""
import argparse
import sys
import time
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.optimize import least_squares

import bpy
import mitsuba as mi

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'desk'))
import skin_build, skin_hand, skin_lean, skin_model, skin_paint, skin_pose, skin_poses  # noqa: E401, E402

mi.set_variant('llvm_ad_rgb')
import drjit as dr  # noqa: E402  (the variant has to be chosen first)

OUTPUT = Path(__file__).resolve().parents[2] / 'game/world/finishes'
BODY = (1.2, 1.2), (0., -.18)       # width and height of the plate, then its middle
HAND = (.36, .48), (-.225, -.125)
AX, HEAD_Z = .049, .243             # a little to the right of the middle
PALM = np.array([-.226, -.0995, 0.])
ELBOW = np.array([-.302, -.398, .232])
SOFT = 144                          # rays through a soft edge
strands = np.random.default_rng(19971114)


# Shapes

def unit(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def fade(lo, hi, x):
    t = np.clip((x - lo) / (hi - lo), 0., 1.)
    return t * t * (3. - 2. * t)


def spline(points, n):
    """Catmull-Rom through the rows of points."""
    p = np.asarray(points, float)
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    t = np.linspace(0, len(p) - 3 - 1e-6, n)
    i = t.astype(int)
    f = (t - i)[:, None]
    a, b, c, d = p[i], p[i + 1], p[i + 2], p[i + 3]
    return .5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f**3)


def loft(rings):
    """Closed skin over a stack of rings."""
    k, n = rings.shape[:2]
    v = np.vstack([rings.reshape(-1, 3), rings[0].mean(0), rings[-1].mean(0)])
    i = np.arange(n)
    j = (i + 1) % n
    f = []
    for r in range(k - 1):
        a = r * n
        f += [np.stack([a + i, a + j, a + n + j], 1), np.stack([a + i, a + n + j, a + n + i], 1)]
    f += [np.stack([np.full(n, k * n), j, i], 1), np.stack([np.full(n, k * n + 1), (k - 1) * n + i, (k - 1) * n + j], 1)]
    return v, np.vstack(f)


def limb(table, n=48, sides=36, wide=(1., 0., 0.), power=2.):
    """Table rows: x, y, z, half width, half depth. The width follows 'wide'."""
    t = spline(table, n)
    c = t[:, :3]
    d = unit(np.gradient(c, axis=0))
    s = unit(np.asarray(wide) - d * (d @ np.asarray(wide))[:, None])
    u = np.cross(d, s)
    a = np.linspace(0, 2 * np.pi, sides, endpoint=False)
    ca, sa = np.cos(a), np.sin(a)
    q = 2 / power
    ca, sa = np.sign(ca) * abs(ca)**q, np.sign(sa) * abs(sa)**q
    r = c[:, None] + s[:, None] * (ca[None, :, None] * t[:, 3, None, None]) + u[:, None] * (sa[None, :, None] * t[:, 4, None, None])
    ends = []                       # both ends are rounded off
    for i, sign in ((0, -1), (-1, 1)):
        cap = []
        for h in np.linspace(.98, .12, 6) if sign < 0 else np.linspace(.12, .98, 6):
            cap.append(c[i] + (r[i] - c[i]) * np.sqrt(1 - h * h) + d[i] * sign * h * min(t[i, 3], t[i, 4]))
        ends.append(np.array(cap))
    return loft(np.concatenate([ends[0], r, ends[1]]))


def ball(c, r, turn=0., n=28):
    a = np.linspace(0, np.pi, n)[1:-1]
    b = np.linspace(0, 2 * np.pi, n, endpoint=False)
    x = np.sin(a)[:, None] * np.cos(b)
    y = np.sin(a)[:, None] * np.sin(b)
    z = np.cos(a)[:, None] * np.ones_like(b)
    p = np.stack([x * r[0], z * r[1], y * r[2]], -1)
    co, si = np.cos(turn), np.sin(turn)
    p = np.stack([p[..., 0] * co - p[..., 1] * si, p[..., 0] * si + p[..., 1] * co, p[..., 2]], -1)
    return loft(p + np.asarray(c))


def join(parts):
    v, f, k = [], [], 0
    for a, b in parts:
        v.append(a)
        f.append(b + k)
        k += len(a)
    return np.vstack(v), np.vstack(f)


def remesh(parts, voxel, smooth, factor=.5):
    """One skin over overlapping parts, then its joins smoothed."""
    v, f = join(parts)
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    m = bpy.data.meshes.new('part')
    m.from_pydata(v.tolist(), [], f.tolist())
    m.update()
    o = bpy.data.objects.new('part', m)
    bpy.context.collection.objects.link(o)
    r = o.modifiers.new('skin', 'REMESH')
    r.mode, r.voxel_size = 'VOXEL', voxel
    s = o.modifiers.new('soft', 'SMOOTH')
    s.iterations, s.factor = smooth, factor
    e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    e.calc_loop_triangles()
    v = np.empty(len(e.vertices) * 3, 'f4')
    n = np.empty(len(e.vertices) * 3, 'f4')
    f = np.empty(len(e.loop_triangles) * 3, 'i4')
    e.vertices.foreach_get('co', v)
    e.vertices.foreach_get('normal', n)
    e.loop_triangles.foreach_get('vertices', f)
    return v.reshape(-1, 3).astype(float), f.reshape(-1, 3), n.reshape(-1, 3).astype(float)


def noise(p, scale, seed):
    """Smooth noise at the points p, about -1 to 1."""
    g = gaussian_filter(np.random.default_rng(seed).standard_normal((24, 24, 24)), .8, mode='wrap')
    return map_coordinates(g / g.std(), ((np.asarray(p) / scale + 100.) % 24).T, order=3, mode='grid-wrap')


# The body

def head():
    # Distance below the vertex, half width, half depth, middle of the ring.
    t = np.array([[.0, .010, .012, .010], [.004, .028, .034, .010], [.014, .050, .063, .009], [.030, .0650, .083, .008],
        [.050, .0738, .0945, .006], [.070, .0775, .0985, .004], [.090, .0778, .0985, .002], [.110, .0755, .0965, .0],
        [.130, .0722, .093, -.003], [.150, .0695, .088, -.007], [.170, .0665, .083, -.011], [.190, .0610, .077, -.017],
        [.208, .0530, .069, -.024], [.222, .0420, .057, -.031], [.232, .0270, .040, -.037], [.236, .012, .020, -.040]])
    t[:, 1] *= 1.055
    t[:, 2] *= 1.03
    s = spline(t, 60)
    a = np.linspace(0, 2 * np.pi, 72, endpoint=False)
    q = 2 / 2.25
    ca, sa = np.sign(np.cos(a)) * abs(np.cos(a))**q, np.sign(np.sin(a)) * abs(np.sin(a))**q
    parts = [loft(np.stack([AX + s[:, 1, None] * ca, np.repeat(.249 - s[:, 0, None], 72, 1), HEAD_Z + s[:, 3, None] + s[:, 2, None] * sa], -1))]
    for side in (-1, 1):
        # Helix, lobe and the bowl between them, standing off the skull.
        base = np.array([AX + side * .0775, .249 - .137, HEAD_Z + .012])
        out, up = unit([side * .80, .10, .42]), unit([side * .10, 1., .14])
        rim = [[*(base + up * u + out * o), w, w * 1.15] for u, o, w in ((-.030, .004, .0040), (-.024, .012, .0055),
            (-.010, .0155, .0050), (.006, .0200, .0046), (.020, .0222, .0045), (.029, .0195, .0045), (.034, .0125, .0044), (.031, .004, .0042))]
        parts.append(limb(rim, 28, 14, wide=up))
        parts.append(ball(base + out * .008, (.012, .027, .007), turn=-side * .16, n=20))
        for u, o, w in ((.002, .013, .0058), (.016, .014, .0062), (-.012, .010, .0055), (.024, .011, .0055), (-.022, .007, .005)):
            parts.append(ball(base + up * u + out * o, (w * 1.1, w * 1.25, w * .8), n=12))
    return parts


def neck():
    return [limb([[AX, .080, HEAD_Z + .012, .0735, .070], [AX, .030, .262, .0785, .073], [AX, -.02, .270, .0850, .077], [AX, -.085, .276, .096, .084]], 24, 40)]


def trunk():
    t = np.array([[-.020, .070, .066, .276], [-.045, .112, .080, .279], [-.075, .155, .098, .280], [-.105, .186, .112, .281],
        [-.140, .202, .124, .283], [-.19, .205, .134, .284], [-.25, .202, .142, .284], [-.31, .192, .143, .284], [-.38, .183, .143, .284],
        [-.46, .180, .145, .284], [-.58, .184, .150, .284], [-.72, .194, .156, .284], [-.88, .204, .162, .284], [-1.05, .212, .166, .284]])
    s = spline(t, 60)
    a = np.linspace(0, 2 * np.pi, 80, endpoint=False)
    q = 2 / 2.6
    ca, sa = np.sign(np.cos(a)) * abs(np.cos(a))**q, np.sign(np.sin(a)) * abs(np.sin(a))**q
    parts = [loft(np.stack([AX - .004 + s[:, 1, None] * ca, np.repeat(s[:, 0, None], 80, 1), s[:, 3, None] + s[:, 2, None] * sa], -1))]
    for side, lift in ((-1, .010), (1, 0.)):
        # Trapezius, yoke and the padded end of the shoulder.
        parts.append(limb([[AX + side * .040, -.002 + lift * .3, .277, .036, .044], [AX + side * .090, -.040 + lift * .6, .280, .048, .058],
            [AX + side * .145, -.072 + lift, .278, .060, .072], [AX + side * .190, -.104 + lift, .271, .068, .080],
            [AX + side * .217, -.150 + lift, .265, .066, .078]], 30, 36, wide=(0, 1, 0)))
    return parts


def hanging(side):
    """An arm that hangs a little away from the body."""
    x, y, z = AX + side * .187, -.130, .268
    def row(t):
        return [[x + side * a, *rest] for a, *rest in t]
    return [limb([[x, y, z, .066, .074]] + row([[.032, -.21, .268, .066, .072], [.052, -.30, .270, .0615, .066], [.062, -.39, .268, .058, .062],
            [.062, -.47, .255, .055, .058], [.050, -.60, .228, .052, .053], [.040, -.70, .205, .047, .049]]), 52, 40),
        limb(row([[.050, -.66, .214, .036, .032], [.044, -.75, .200, .043, .033], [.034, -.83, .190, .041, .031], [.028, -.89, .186, .026, .022]]), 24, 28)]


def upper():
    """The arm that is up, from the shoulder to the elbow."""
    s = np.array([AX - .183, -.122, .268])
    return [limb([[*s, .066, .074], [*(s + (ELBOW - s) * .3 + [-.012, 0, 0]), .068, .073], [*(s + (ELBOW - s) * .7 + [-.010, 0, 0]), .067, .069], [*ELBOW, .067, .066]], 36, 40),
        ball(ELBOW + [-.004, -.010, .006], (.068, .064, .067))]


def collar():
    """A coat collar turned up against the rain and left open at the throat."""
    out = []
    for fold in (0, 1):
        rings = []
        for t in np.linspace(-2.5, 2.5, 56):        # zero is the nape
            f = abs(t) / 2.5
            way = np.array([np.sin(t), 0, np.cos(t)])
            c = np.array([AX, -.012 - .062 * f**2.2, .270 - .008 * f]) + way * [.0950 + .008 * f, 0, .090 + .016 * f * f]
            up, high = unit(np.array([0, 1., 0]) + way * (.26 + .20 * f)), .040 - .010 * f**3
            if fold:
                c = c + way * (.015 + .006 * f) + np.array([0, -.010, 0])
                up, high = unit(np.array([0, 1., 0]) - way * (.34 + .50 * f)), .041 + .014 * f**2
            p = np.linspace(0, 2 * np.pi, 24, endpoint=False)
            taper = np.sqrt(np.clip(1 - (max(0, f - .93) / .075)**2, .02, 1))
            rings.append(c + up * (np.cos(p) * high * taper)[:, None] + unit(way - up * (way @ up)) * (np.sin(p) * .0062 * taper)[:, None])
        out.append(loft(np.array(rings)))
    return out


def cloth(v, n):
    """Wet canvas: broad drapes, creases that run with the sleeve, a crumpled elbow."""
    w = .0044 * noise(v * [1., .50, 1.], .058, 1) + .0026 * noise(v * [1., .7, 1.], .026, 2)
    w += .0030 * np.tanh(2.4 * noise(v * [1.25, .34, 1.], .034, 3))
    arm = np.clip((abs(v[:, 0] - AX) - .165) / .03, 0, 1) * np.clip((-.17 - v[:, 1]) / .05, 0, 1)
    w += .0036 * arm * np.tanh(2.6 * noise(v * [.42, 1.5, .6], .030, 4))
    # The seam of the yoke lies across the shoulders.
    w -= .0012 * np.exp(-((abs(v[:, 0] - AX) - .205) / .010)**2) * np.clip((v[:, 1] + .22) / .03, 0, 1)
    return v + n * w[:, None]


def hair(v, n):
    """Clumps of short wet hair over the scalp."""
    q = v - [AX, 0, HEAD_Z]
    y = v[:, 1]
    # Down to the nape behind, above the ears at the side, off the face.
    back = np.clip((v[:, 2] - HEAD_Z) / .08, -1, 1)
    line = .165 - .045 * np.clip(back, 0, 1) + .022 * np.clip(-back, 0, 1)
    keep = np.flatnonzero((y > line) & (abs(q[:, 0]) < .092))
    a = np.linspace(0, 2 * np.pi, 6, endpoint=False)
    parts = []
    for i in strands.choice(keep, 5200):
        p, m = v[i], n[i]
        comb = np.array([.35 * np.sign(q[i, 0]) * abs(q[i, 0]) / .07, -.35, -.55 + .9 * max(0, back[i])])
        flat = comb - m * (comb @ m)
        d = unit(m * (.62 + .25 * strands.random()) + .45 * flat + strands.normal(0, .22, 3))
        length = strands.uniform(.0065, .0135) * (1.12 if y[i] > .2 else .86)
        w = strands.uniform(.0009, .0021)
        s = unit(np.cross(d, [.3, .2, .9]))
        ring = np.cos(a)[:, None] * s + np.sin(a)[:, None] * np.cross(d, s)
        bend = unit(d + .5 * flat)
        parts.append(loft(np.array([p - m * .002 + ring * w, p + d * length * .5 + ring * w * .85,
            p + d * length * .5 + bend * length * .4 + ring * w * .45, p + d * length * .5 + bend * length * .62 + ring * w * .08])))
    return parts


def figure():
    """Head, hair, coat, the arm that hangs later and the arm that is up."""
    hv, hf, hn = remesh(head() + neck(), .0022, 7)
    hv = hv + hn * (.0008 * noise(hv, .02, 7))[:, None]
    cv, cf = join(hair(hv, hn))
    pivot = np.array([AX, -.02, .262])
    lean = np.radians(-2.6)

    def pose(v):
        # The head is not quite upright.
        k = np.clip((v[:, 1] + .02) / .10, 0, 1)[:, None]
        q = v - pivot
        turned = np.stack([q[:, 0] * np.cos(lean) - q[:, 1] * np.sin(lean), q[:, 0] * np.sin(lean) + q[:, 1] * np.cos(lean), q[:, 2]], 1) + pivot
        return v * (1 - k) + turned * k

    def sew(parts):
        v, f, n = remesh(parts, .0032, 9, .55)
        return cloth(v, n), f

    kv, kf, kn = remesh(collar(), .0022, 3)
    kv = kv + kn * (.0012 * noise(kv, .018, 9))[:, None]
    coat = join([sew(trunk() + hanging(1)), (kv, kf)])
    return {'head': (pose(hv), hf), 'hair': (pose(cv), cf), 'coat': coat, 'rest': sew(hanging(-1)), 'arm': sew(upper())}


# The hand. An artist's, the same that the operator has (tools/desk), broader.
# Millimetres until it is laid on the pane: x to the finger tips, y out of the
# back, z to the little finger.

LONG = 190. / 182. / 1000.          # a grown man's hand, from there to metres
BREADTH = .085                      # and broader than the operator's by this
TILT = np.radians(5.)               # the fingers lean a little towards the body
CENTRE = np.array([54., 0., -1.])   # what lies where the shader looks for the palm
# Spread towards the little finger and twist. Nobody spreads the four evenly.
SPREAD = ((-7., -2.), (.6, 0.), (4.4, 2.), (12.5, 4.))
THUMB = -1., -14.                   # out to the side, round its own length
# How far each pad would sink into the pane if it did not give, in millimetres.
DEEP = {'tip': 2.9, 'middle': 1.8, 'root': 1.1, 'knuckle': 1.6, 'ball': 3.0, 'edge': 2.7, 'heel': 2.8}


def pads(p, n):
    """Points on the pads that carry the weight, by the name of each pad."""
    who, s, y, z = skin_lean.nearest(p)
    q = p / skin_hand.SCALE
    low = n[:, 1] < -.2

    def around(x, side, r):
        return low & (np.hypot(q[:, 0] - x, q[:, 2] - side) < r)

    out = {}
    for i, d in enumerate(skin_hand.DIGITS):
        _, a, b, end = d.joints
        own = (who == i) & (y < 0) & (abs(z) < 6)
        out['tip', i] = own & (s > b + .38 * (end - b)) & (s < b + .72 * (end - b))
        out['middle', i] = own & (s > a + .35 * (b - a)) & (s < a + .75 * (b - a))
        if i < 4:
            out['root', i] = own & (s > .55 * a) & (s < .8 * a)
            out['knuckle', i] = around(d.root[0] - 2, d.root[2], 6)
    out['ball', 4], out['edge', 3] = around(34, -22, 8), around(36, 24, 8)
    out['heel', 3], out['heel', 4] = around(12, 14, 6), around(14, -12, 6)
    return out


def posed(u):
    """Slope of the palm both ways, its height and arch, three joints a finger."""
    basis = skin_pose.turn((0, 0, 1), np.radians(u[0])) @ skin_pose.turn((1, 0, 0), np.radians(u[1]))
    fingers = [(a, *way, b, c) for way, (a, b, c) in zip(SPREAD, u[4:16].reshape(4, 3))]
    return skin_pose.Pose(fingers, (THUMB[0], u[16], THUMB[1], u[17], u[18]), u[3], basis, (0, u[2], 0))


def settle(p, n):
    """Bend the straight hand until every pad bears on the pane as it should."""
    where = pads(p, n)
    at = np.flatnonzero(np.any(list(where.values()), axis=0))
    skin = skin_pose.Skin(p[at])
    sets = [np.flatnonzero(m[at]) for m in where.values()]
    want = -np.array([DEEP[k] for k, _ in where])
    easy = np.concatenate([[-8, 0, 20, 2], np.tile([-4, 4, -3], 4), [16, 7, 12]]).astype(float)
    stiff = np.concatenate([[0, 0, 0, .5], np.tile([.03, .10, .10], 4), [.03, .08, .12]])

    def lowest(v):
        return np.sort(v)[:max(3, len(v) // 5)].mean()

    def miss(u):
        y = skin.bend(posed(u))[:, 1]
        return np.r_[[lowest(y[m]) for m in sets] - want, stiff * (u - easy)]

    return least_squares(miss, easy, x_scale=np.maximum(abs(easy), 4), max_nfev=60).x


def on_pane(p):
    """From the hand to the pane. Seen from the hall the thumb is on the right."""
    x, y, z = (p - CENTRE * skin_hand.SCALE * [1, 0, 1]).T * LONG
    c, s = np.cos(TILT), np.sin(TILT)
    return np.stack([x * s - z * c, x * c + z * s, y], 1) + PALM


def pressed():
    """The bare hand against the glass, and the sleeve behind it. For every
    point also where it was at rest and how hard it bears on the pane."""
    if not (skin_lean.CACHE / 'lean.npz').exists():
        skin_model.build()
    rest = skin_model.rest()
    p, f, n = rest['p'].astype(float), rest['f'], rest['n'].astype(float)
    pose = posed(settle(p, n))
    skin = skin_pose.Skin(p)
    skin.part = skin_build.webbing(p, f)
    q = skin.p
    # A lean hand becomes a man's: broader, and thicker in the fingers.
    who, s, y, z = skin_lean.nearest(p)
    side = np.stack([d.b for d in skin_hand.DIGITS])[who]
    fingers = fade(4., 30., s) * (who < 4)
    q[:, 2] += BREADTH * (q[:, 2] * (1 - skin.thumb) - 20.5 * skin.thumb)
    pad = np.clip(-y / 6, 0, 1)                 # flesh that has nowhere else to go
    q += side * (z * (.02 * fingers + .07 * skin.thumb * fade(30., 50., s) + .07 * pad * (fingers + (who == 4) * fade(48., 60., s))))[:, None]
    # The hollow of the palm, open towards the wrist.
    under = np.clip(-n[:, 1], 0, 1)
    q[:, 1] += under * (3.6 * np.exp(-((q[:, 0] - 52) / 17)**2 - ((q[:, 2] - 1) / 11)**2) + 2.6 * np.exp(-((q[:, 0] - 22) / 20)**2 - ((q[:, 2] - .5) / 5.5)**2))
    v = skin_build.eased(skin.bend(pose), p, f, own=.5)
    # The wrist bends back, for the elbow is most of a forearm off the pane.
    joint = pose.basis @ skin_poses.CUFF + pose.origin
    wrist = on_pane(joint[None])[0]
    x, y, z = unit(ELBOW - wrist)
    c, s = np.cos(TILT), np.sin(TILT)
    back, way = -pose.basis[:, 0], np.array([x * s + y * c, z, y * s - x * c])
    axis = np.cross(back, way)
    share = 1 - fade(-20., 14., p[:, 0] / skin_hand.SCALE)
    v = np.einsum('nij,nj->ni', skin_pose.turn(axis, np.arctan2(np.linalg.norm(axis), back @ way) * share), v - joint) + joint
    push = np.maximum(-v[:, 1], 0) * (share < .5)
    flesh = skin_build.Flesh(f, len(p), reach=3.4)
    v = skin_build.yield_to(v, skin_pose.normals(v, f), flesh, lambda a: a[:, 1], skin_build.by_nails(p), swell=.35, rounds=3)
    v[:, 1] = np.maximum(v[:, 1], 0)            # flesh spreads where the glass stops it
    sv, sf, sn = remesh(sleeve(wrist), .0016, 4)
    sv = sv + sn * (.0016 * noise(sv * [1, .6, 1], .022, 31) + .0010 * noise(sv, .010, 32))[:, None]
    return {'skin': (on_pane(v), f[:, ::-1]), 'rest': p, 'way': n, 'push': push}, (sv, sf)


def sleeve(w):
    k = np.array([.085, .11, .145, .195, .27, .40, .57, .78, 1., 1.08])
    rx = np.array([.0415, .0450, .0470, .0480, .0503, .0560, .0622, .0680, .0700, .064])
    rz = rx * np.array([.86, .86, .86, .87, .89, .92, .96, .99, 1., 1.])
    return [limb(np.c_[np.array([w + (ELBOW - w) * q for q in k]), rx, rz], 60, 48, power=2.1)]


# Light

def mesh(shape, bsdf=None):
    v, f = shape
    props = mi.Properties()
    if bsdf:
        props['bsdf'] = mi.load_dict(bsdf)
    m = mi.Mesh('part', len(v), len(f), has_vertex_normals=False, props=props)
    p = mi.traverse(m)
    p['vertex_positions'] = mi.Float(v.astype('f4').ravel())
    p['faces'] = mi.UInt32(f.astype('u4').ravel())
    p.update()
    return m


def stage(shapes):
    return mi.load_dict({'type': 'scene', **{f'part{i}': mesh(s) for i, s in enumerate(shapes)}})


def lattice(w, h, plate):
    """Where every texel lies on the glass."""
    span, middle = plate
    y, x = np.mgrid[:h, :w]
    return middle[0] + ((x + .5) / w - .5) * span[0], middle[1] - ((y + .5) / h - .5) * span[1]


def past(scene, w, h, plate, scatter, n):
    """Share of the light that still gets through. Scatter is the tangent of
    the spread in the wet pane, sampled in rings and turned for every texel."""
    px, py = (a.ravel().astype('f4') for a in lattice(w, h, plate))
    count = len(px)
    k = np.arange(n) + .5
    turn = np.random.default_rng(3).random(count).astype('f4') * 6.2831853
    ct, st = np.cos(turn), np.sin(turn)
    radius = np.sqrt(-2 * np.log(1 - k / n))
    angle = k * 2.399963 + np.random.default_rng(3).random() * 6.28
    out = np.zeros(count)
    start = mi.Point3f(mi.Float(px), mi.Float(py), mi.Float(np.full(count, -1e-4, 'f4')))
    for a, b in np.stack([radius * np.cos(angle), radius * np.sin(angle)], 1).astype('f4') * scatter:
        way = dr.normalize(mi.Vector3f(mi.Float(a * ct - b * st), mi.Float(a * st + b * ct), mi.Float(np.ones(count, 'f4'))))
        out += 1. - np.array(scene.ray_test(mi.Ray3f(start, way)))
    return (out / n).reshape(h, w)


def larger(a, w, h):
    return np.asarray(Image.fromarray(a.astype('f4')).resize((w, h), Image.BICUBIC))


def pack(name, *channels):
    rgba = np.dstack([np.clip(255 * c + .5, 0, 255).astype('u1') for c in channels])
    Image.fromarray(rgba).save(OUTPUT / f'{name}.png', compress_level=7)
    print(f'{name} {rgba.shape[1]}x{rgba.shape[0]}, {(OUTPUT / f"{name}.png").stat().st_size // 1024} kB')


def body(figure):
    n = 1024
    scene = stage([figure['head'], figure['hair'], figure['coat']])
    near, soft = past(scene, n, n, BODY, .016, 64), past(scene, n, n, BODY, .065, 96)
    far = larger(gaussian_filter(past(scene, 512, 512, BODY, .155, 144), 2), n, n)
    # The bulkhead over the step and the sky beyond reach only the top of the
    # wet coat and the ends of the hair. Nothing lights a face.
    span, middle = BODY
    look = mi.ScalarTransform4f().look_at
    black = {'type': 'rgb', 'value': 0.}
    wet = {'type': 'roughplastic', 'distribution': 'ggx', 'alpha': .22, 'diffuse_reflectance': {'type': 'rgb', 'value': .012}}
    parts = {'coat': mesh(figure['coat'], wet), 'head': mesh(figure['head'], {'type': 'diffuse', 'reflectance': black}),
        'hair': mesh(figure['hair'], {'type': 'roughplastic', 'alpha': .35, 'diffuse_reflectance': black})}
    sheen = np.array(mi.render(mi.load_dict({'type': 'scene', 'integrator': {'type': 'path', 'max_depth': 3}, **parts,
        'lamp': {'type': 'rectangle', 'to_world': look([.05, 1.02, 1.75], [.05, .1, .3], [0, 0, 1]).scale([.30, .10, 1]),
            'emitter': {'type': 'area', 'radiance': {'type': 'rgb', 'value': 26.}}},
        'sky': {'type': 'rectangle', 'to_world': look([.1, 2.2, 3.6], [0, .2, .3], [0, 1, 0]).scale([3., 1.6, 1]),
            'emitter': {'type': 'area', 'radiance': {'type': 'rgb', 'value': 1.1}}},
        'sensor': {'type': 'orthographic', 'to_world': look([middle[0], middle[1], -1.], [middle[0], middle[1], 1.], [0, 1, 0]).scale([span[0] / 2, span[1] / 2, 1]),
            'film': {'type': 'hdrfilm', 'width': n, 'height': n, 'pixel_format': 'luminance'}, 'sampler': {'type': 'independent', 'sample_count': 96}}})))
    inside = near < .5
    sheen = np.where(inside, np.minimum(sheen.reshape(n, n)[:, ::-1], .45), 0)
    rng = np.random.default_rng(31)

    def field(*size):
        g = gaussian_filter(rng.standard_normal((n, n)), size if len(size) > 1 else size[0])
        return g / g.std()

    wetness = np.clip(1 + .75 * field(1.1) + .35 * field(3.), .1, 3.)
    y = np.mgrid[:n, :n][0] / n
    below = .20 + .80 * fade(.35, .44, y)               # hair sheds what the canvas holds
    sheen = np.minimum(gaussian_filter(sheen * wetness, .9) * 1.3 + gaussian_filter(sheen, 7) * 1.3, .30) * below
    # Rain breaks on whatever faces up and hangs over it as a fine mist.
    gy, gx = np.gradient(gaussian_filter((~inside).astype(float), 2.5))
    top = np.clip(-gy * 5, 0, 1) * np.clip(-gy / np.maximum(np.hypot(gx, gy), 1e-4), 0, 1)
    top *= below * (y < .62)
    mist = sum(np.roll(top, -k, 0) * np.exp(-k / 11.) for k in range(34))
    spit = np.clip(field(1.0) - 1.5, 0, 2.2) * 1.9
    mist = mist * (.040 * np.clip(1 + .30 * field(12., 7.), 0, 2) + .085 * gaussian_filter(spit, .5) * np.clip(1 + .8 * field(14.), .1, 3))
    # Drops standing on the shoulders carry the sky down over the edge.
    ledge = sum(np.roll(top, k, 0) * np.exp(-k / 21.) for k in range(72))
    stand = np.clip(field(1.3, 1.1) - 1.25, 0, 2.4)
    stand = np.maximum(stand, .7 * np.clip(field(2., 1.6) - 1.6, 0, 2.))
    stand = .030 + .42 * gaussian_filter(stand, .5) * np.clip(1 + .6 * field(11.), .1, 3)
    pack('visitor_body', near, soft, far, sheen + mist + np.where(inside, gaussian_filter(np.minimum(ledge, 3.), 2.) * stand, 0))


def bearing(hand, scene, w, h):
    """For every texel the skin right behind it: which point of the hand at
    rest it is, how far it stays off the glass and how hard it bears, in mm."""
    px, py = (a.ravel().astype('f4') for a in lattice(w, h, HAND))
    hit = scene.ray_intersect_preliminary(mi.Ray3f(mi.Point3f(mi.Float(px), mi.Float(py), mi.Float(np.full(w * h, -.001, 'f4'))), mi.Vector3f(0, 0, 1)))
    t = np.array(hit.t)
    on = np.flatnonzero(np.isfinite(t))
    uv = np.array(hit.prim_uv).reshape(2, -1).T[on]
    corner, share = hand['skin'][1][np.array(hit.prim_index)[on]], np.c_[1 - uv.sum(1), uv]
    gap, push = np.full(w * h, 300.), np.zeros(w * h)
    gap[on] = (t[on] - .001) * 1000
    push[on] = (hand['push'][corner] * share).sum(1)
    place, lines = np.full((w * h, 3), np.nan), np.zeros(w * h)
    place[on] = (hand['rest'][corner] * share[..., None]).sum(1)
    # The same creases and lines as in the operator's own palm.
    near = on[gap[on] < 9]
    way = unit((hand['way'][corner] * share[..., None]).sum(1)[gap[on] < 9])
    lines[near] = skin_paint.relief(skin_paint.Place(place[near], way))
    return tuple(a.reshape(h, w, *a.shape[1:]) for a in (gap, push, lines, place))


def palm(hand, cloth):
    w, h = 960, 1280
    skin = hand['skin']
    bare = stage([skin])
    alone = past(bare, w, h, HAND, .05, 64)
    # What stands off the glass is soft enough for half the texels.
    on = alone * np.minimum(1, larger(gaussian_filter(past(stage([cloth]), w // 2, h // 2, HAND, .13, SOFT), 1.), w, h))
    away = stage([(v + [0, 0, .040], f) for v, f in (skin, cloth)])
    off = np.clip(larger(gaussian_filter(past(away, w // 2, h // 2, HAND, .17, SOFT), 1.), w, h), 0, 1)
    gap, push, lines, place = bearing(hand, bare, w, h)
    # Skin that touches is pressed pale, most in the middle of a pad. Round it
    # creeps a wedge of water. The creases stay off the glass.
    air = gap + np.maximum(-lines, 0) * (1 - .45 * fade(0, 2.5, push))
    touch = fade(.34, .12, air) * (.62 + .38 * fade(0, 1.6, push))
    press = np.clip(.74 * gaussian_filter(touch, .8) + .26 * np.exp(-gap / 1.1), 0, 1)
    # Water running down the pane is held up where it meets skin from above.
    rng = np.random.default_rng(5)

    def field(size):
        g = gaussian_filter(rng.standard_normal((h, w)), size)
        return g / g.std()

    solid = alone < .5

    def facing_up(soft, gain, power):
        gy, gx = np.gradient(gaussian_filter(solid.astype(float), soft))
        return np.clip(gy * gain, 0, 1) * np.clip(gy / np.maximum(np.hypot(gx, gy), 1e-4), 0, 1)**power

    blot, bead = field(13), field((4., 6.))
    dam = facing_up(1.4, 7., 2) * np.clip(.10 + .55 * blot + .42 * bead, 0, 1.3)
    # The web of the thumb holds the most and the end of it a little. Beads
    # stand in it, so it is never one clean line.
    top = np.where(solid.any(0), solid.argmax(0), -1)
    end = np.flatnonzero(solid.any(0)).max()
    first = np.flatnonzero(top[:end - 60] == top[end - 260:end - 60].max())[-1] if end > 260 else end
    x, y = np.arange(w)[None], np.arange(h)[:, None]
    bowl = np.maximum(np.exp(-((x - first) / 42.)**2 - ((y - top[first]) / 46.)**2), .42 * np.exp(-((x - end + 34) / 30.)**2 - ((y - top[end - 34]) / 30.)**2))
    dam = np.maximum(dam * np.clip(.75 + .5 * field(3.), 0, 1.5) * (1 - .8 * fade(first - 20, first + 50, x)), facing_up(2.0, 10., 3) * bowl * np.clip(.75 + .42 * field((2.6, 3.4)) + .25 * bead, .10, 1.5))
    pack('visitor_hand', on, off, press, gaussian_filter(dam, .6) * (y < 795))
    return gap, push, lines, place, on


def left_behind(gap, push, lines, place, on, rest):
    """Glass wiped clear, a ridge of beads and the water that runs from it."""
    h, w = gap.shape
    rng = np.random.default_rng(12)

    def field(size):
        g = gaussian_filter(rng.standard_normal((h, w)), size)
        return g / g.std()

    who, s, _, _ = skin_lean.nearest(np.nan_to_num(place, nan=-900.))
    q = np.nan_to_num(place, nan=-900.) / skin_hand.SCALE
    # A pad wipes where it bears and a little further, as far as the film is
    # deep. Its rim is ragged, and all along the first bone of a finger, where
    # it hardly bears, the film closes again in spots. Creases keep their water.
    crease = np.maximum(-lines, 0)
    clear = fade(-.75, .15, push - gap + .30 * field(5) + .26 * field(15))
    clear *= 1 - .88 * fade(.13, .36, crease)
    clear *= 1 - .30 * np.clip((crease - .012) / .07, 0, 1) * (gap < 1)         # the finest lines, only close to
    clear *= np.clip(.95 + .07 * field(2.2) + .05 * field(24), 0, 1)
    clear = gaussian_filter(clear, .7)
    # One finger slipped a centimetre before the hand came away.
    slid, mm = np.where((who == 2) & (s > 38), clear, 0), w / (HAND[0][0] * 1000)
    grain = np.clip(1 + .22 * gaussian_filter(rng.standard_normal(w), 1.6)[None] / .4, .45, 1.1)
    far = int(10.5 * mm)
    for k in range(1, far):
        clear = np.maximum(clear, np.roll(slid, k, 0) * (1 - .38 * k / far) * np.where(k > .55 * far, grain, 1))
    # It is drawn away downwards, so the heel smears.
    heel = np.where((q[..., 0] < 44) & (who < 9), clear, 0)
    smear = np.zeros_like(clear)
    for k in range(1, 34):
        smear = np.maximum(smear, np.roll(heel, k, 0) * (1 - k / 34)**1.5)
    clear = np.maximum(clear, smear * .55 * np.clip(.75 + .4 * gaussian_filter(rng.standard_normal(w), 2.2)[None] / .33, .2, 1.2))
    clear = np.clip(clear, 0, 1)
    # What it pushed aside stands round it in beads, most where water comes
    # down on the print from above. None is left on the pads: from across the
    # hall the print shows only as dark skin marks inside a bright edge.
    whole = gaussian_filter(clear, 2.)
    edge = gaussian_filter(clear, 1.2) - gaussian_filter(clear, 8.)
    gy, gx = np.gradient(whole)
    above = np.clip(gy / np.maximum(np.hypot(gx, gy), 1e-4), 0, 1)
    ridge = np.clip(-edge * 7, 0, 1) * np.clip(.44 + .30 * above + .5 * field(2.8), 0, 1) * (.35 + .65 * fade(.15, .55, gaussian_filter(on, 3.))) * (1 - fade(.15, .50, whole))
    # Drops let go of the lowest edge of each pad in turn.
    drip, when = np.zeros((h, w)), np.ones((h, w))
    wiped = gaussian_filter(clear, 2) > .45
    for spot, length, start, wide in (((q[..., 0] < 34) & (q[..., 2] > 9), .150, .10, 1.5), ((q[..., 0] < 46) & (q[..., 2] < -9), .205, .02, 1.9),
            ((who == 4) & (s > 84), .075, .24, 1.2), ((q[..., 0] < 60) & (q[..., 2] > 27) & (who > 2), .060, .42, 1.1),
            ((who == 3) & (s > 50), .040, .50, .9), ((who == 2) & (s > 60), .046, .36, 1.0), ((q[..., 0] < 30) & (abs(q[..., 2]) < 9), .085, .33, 1.2)):
        rows_, cols = np.nonzero(spot & wiped)
        if not len(rows_):
            continue
        v = rows_.max()
        u = float(np.median(cols[rows_ > v - 3]))
        rows = int(length * 1000 * mm)
        # It runs straight, sticks, and goes on a little to one side.
        walk = np.cumsum(gaussian_filter(rng.standard_normal(rows), 9)) * .30 + np.cumsum((rng.random(rows) < .006) * rng.normal(0, 3., rows))
        walk = gaussian_filter(walk, 3)
        swell = 1 + .22 * gaussian_filter(rng.standard_normal(rows), 7) / .2
        broken = gaussian_filter(rng.standard_normal(rows), 5) / .24 + 2.4 * np.linspace(-.35, 1, rows) + .9 * (wide > 1.3)
        for j in range(rows):
            row = v - 2 + j
            if row >= h:
                break
            if broken[j] < -1.0 and j > 12:
                continue
            c = u + walk[j]
            left = rows - j                     # to the round end of it
            r = wide * mm * (.58 * np.clip(swell[j], .6, 1.4) + .36 * np.exp(-(left / (4.5 * mm))**2)) * np.sqrt(1 - max(0, 1 - left / (wide * mm))**2)
            i = np.arange(int(c - r * 2 - 2), int(c + r * 2 + 3))
            i = i[(i >= 0) & (i < w)]
            g = np.exp(-((i - c) / r)**4)
            when[row, i[g > drip[row, i]]] = start + .42 * j / rows
            drip[row, i] = np.maximum(drip[row, i], g)
    arm = larger(gaussian_filter(past(stage([rest]), w // 2, h // 2, HAND, .075, SOFT * 2 // 3), 1.5), w, h)
    pack('visitor_print', clear, ridge, np.where(drip > .02, 1 - when, 0), arm)


def clay(folder, figure, skin, cloth):
    """Photograph the model from the hall, from the side and close to the hand."""
    folder.mkdir(parents=True, exist_ok=True)
    grey = {k: {'type': 'diffuse', 'reflectance': {'type': 'rgb', 'value': v}} for k, v in (('skin', [.55, .42, .35]), ('cloth', [.34, .36, .38]), ('hair', [.14, .12, .11]))}
    parts = [mesh(figure[k], grey[g]) for k, g in (('head', 'skin'), ('hair', 'hair'), ('coat', 'cloth'), ('arm', 'cloth'))] + [mesh(skin, grey['skin']), mesh(cloth, grey['cloth'])]
    for name, eye, at, fov in (('front', [0, -.02, -2.2], [0, -.02, 0], 20), ('side', [-1.2, .25, -1.2], [.02, -.02, .20], 32), ('hand', [-.226, -.08, -.9], [-.226, -.08, 0], 24)):
        view = mi.render(mi.load_dict({'type': 'scene', 'integrator': {'type': 'path', 'max_depth': 3}, **{f'part{i}': m for i, m in enumerate(parts)},
            'sky': {'type': 'constant', 'radiance': {'type': 'rgb', 'value': .35}},
            'key': {'type': 'directional', 'direction': [.6, -1., .9], 'irradiance': {'type': 'rgb', 'value': 1.9}},
            'sensor': {'type': 'perspective', 'fov': fov, 'to_world': mi.ScalarTransform4f().look_at(eye, at, [0, 1, 0]),
                'film': {'type': 'hdrfilm', 'width': 800, 'height': 800, 'pixel_format': 'rgb'}, 'sampler': {'type': 'independent', 'sample_count': 24}}}))
        Image.fromarray((np.clip(np.array(view), 0, 1)**(1 / 2.2) * 255).astype('u1')[:, ::-1]).save(folder / f'{name}.png')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument('--clay', type=Path, help='folder for plain pictures of the model')
    parser.add_argument('--only', choices=('body', 'hand'), help='cast one of the two')
    options = parser.parse_args()
    began = time.time()
    shape = figure()
    hand, cloth = pressed()
    if options.clay:
        clay(options.clay, shape, hand['skin'], cloth)
    if options.only != 'hand':
        body(shape)
    if options.only != 'body':
        left_behind(*palm(hand, join([cloth, shape['arm']])), shape['rest'])
    print(f'{time.time() - began:.0f} s')
    sys.exit(0)
