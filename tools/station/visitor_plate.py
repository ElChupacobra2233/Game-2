"""Model whoever waits at the south door and cast that shape onto the wet glass.

    python tools/station/visitor_plate.py                 # two or three minutes
    python tools/station/visitor_plate.py --only hand     # leave the other plate alone
    python tools/station/visitor_plate.py --clay FOLDER   # also photograph the model

Requires Blender's Python module and Mitsuba 3 (pip install bpy mitsuba).
Nothing here ships. No scan or photograph enters the figure. The outputs are

    game/world/finishes/visitor_body.png   light past the figure: near, soft, far. Rain on the coat
    game/world/finishes/visitor_hand.png   light past the hand: pressed, held off. Skin, water
    game/world/finishes/visitor_print.png  glass wiped clear, beads round it, drips. The arm at rest

A wet pane scatters what is behind it, so an edge blurs in proportion to its
distance. Every plate stores the share of light still getting through at a
given scatter. The hand is on the glass and stays sharp, the sleeve sinks
away from it and the head stands a forearm's length back.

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
from scipy.sparse import coo_matrix, diags

import bpy
import mitsuba as mi

mi.set_variant('llvm_ad_rgb')
import drjit as dr  # noqa: E402  (the variant has to be chosen first)

OUTPUT = Path(__file__).resolve().parents[2] / 'game/world/finishes'
BODY = (1.2, 1.2), (0., -.18)       # width and height of the plate, then its middle
HAND = (.36, .48), (-.225, -.125)
AX, HEAD_Z = .049, .243             # a little to the right of the middle
UNIT = .0117                        # a large hand
BROAD, SHORT, WEB = 1.12, .90, 3.75 # with a wide palm. Fingers part at WEB
PALM = np.array([-.226, -.0995, 0.])
ELBOW = np.array([-.302, -.398, .232])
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


# The hand, in units of 11.7 mm from the middle of the palm
# x, y, height of the bone over the glass, half width, half thickness

DIGITS = {
    'index': [[2.35, .2, 1.35, 1.18, 1.2], [2.92, 2.4, 1.22, 1.12, 1.14], [3.43, 4.45, 1.12, 1.02, 1.03], [3.93, 6.45, 1.09, 1.045, 1.01],
        [4.29, 7.95, .95, .925, .90], [4.57, 9.15, .90, .935, .87], [4.80, 10.25, .80, .955, .81], [4.96, 11.10, .80, .86, .67]],
    'middle': [[.55, .6, 1.35, 1.18, 1.2], [.72, 3.0, 1.22, 1.15, 1.17], [.86, 5.25, 1.12, 1.04, 1.06], [.99, 7.55, 1.11, 1.075, 1.03],
        [1.08, 9.2, .96, .945, .92], [1.17, 10.6, .91, .955, .88], [1.27, 11.8, .81, .975, .82], [1.34, 12.70, .81, .88, .68]],
    'ring': [[-1.10, .4, 1.35, 1.12, 1.15], [-1.36, 2.6, 1.20, 1.07, 1.11], [-1.66, 4.65, 1.08, .97, 1.00], [-1.93, 6.70, 1.06, 1.005, .98],
        [-2.13, 8.25, .92, .885, .87], [-2.31, 9.55, .88, .895, .83], [-2.46, 10.65, .78, .915, .78], [-2.58, 11.50, .78, .825, .64]],
    'little': [[-2.45, -.2, 1.25, 1.05, 1.05], [-3.20, 1.45, 1.10, .98, 1.01], [-3.98, 2.95, .97, .86, .88], [-4.62, 4.34, .95, .875, .85],
        [-5.02, 5.46, .83, .77, .76], [-5.35, 6.45, .79, .785, .73], [-5.64, 7.33, .70, .805, .69], [-5.86, 8.05, .70, .72, .56]],
    'thumb': [[2.2, -4.0, 1.75, 1.75, 1.55], [3.6, -3.25, 1.60, 1.62, 1.45], [5.05, -2.52, 1.38, 1.38, 1.30], [6.25, -1.93, 1.22, 1.16, 1.15],
        [7.25, -1.42, 1.17, 1.22, 1.12], [8.15, -.92, 1.02, 1.18, 1.00], [8.92, -.40, .90, 1.11, .87], [9.46, .06, .88, .94, .70]]}

# Creases across every joint: two ends, width, depth.
JOINTS = [
    ((3.35, 3.75), (4.45, 3.45), .10, .07), ((-.2, 4.45), (1.9, 4.45), .10, .07), ((-2.65, 3.75), (-.55, 3.95), .10, .07), ((-4.75, 2.40), (-2.9, 3.05), .10, .07),
    ((2.95, 6.85), (4.9, 6.35), .10, .085), ((3.02, 6.50), (4.82, 6.02), .08, .05), ((-.05, 7.75), (2.05, 7.70), .10, .085), ((-.05, 7.38), (2.0, 7.33), .08, .05),
    ((-2.88, 6.65), (-.92, 6.90), .10, .085), ((-2.80, 6.30), (-.88, 6.55), .08, .05), ((-5.40, 4.20), (-3.86, 4.72), .09, .075),
    ((3.75, 9.3), (5.5, 8.95), .08, .06), ((.25, 10.7), (2.15, 10.62), .08, .06), ((-3.18, 9.48), (-1.44, 9.70), .08, .06), ((-6.10, 6.28), (-4.62, 6.70), .08, .055),
    ((6.85, -.25), (7.72, -2.42), .10, .08), ((4.75, -1.25), (5.55, -3.55), .10, .05)]
# Heart, head and life lines and the one that runs up the middle.
LINES = [
    ([(-3.9, 1.1), (-2.2, 1.35), (-.4, 1.75), (1.0, 2.75), (1.7, 3.4)], .12, .10), ([(3.55, 1.15), (1.9, .85), (.2, .25), (-1.5, -.6), (-2.9, -1.6)], .12, .09),
    ([(3.55, 1.05), (2.0, .15), (.95, -1.3), (.55, -3.1), (.75, -4.9)], .13, .11), ([(-.35, -4.3), (-.1, -2.4), (.35, -.6)], .09, .05)]


def broad(p):
    """The table describes a slender hand. This one is wide, with short fingers."""
    y = p[:, 1]
    return np.c_[p[:, 0] * BROAD, np.where(y > WEB, WEB + (y - WEB) * SHORT, y), p[:, 2]]


def table(v):
    """From metres on the glass back to the units of the table."""
    p = (v - PALM) / UNIT
    y = p[:, 1]
    return np.c_[p[:, 0] / BROAD, np.where(y > WEB, WEB + (y - WEB) / SHORT, y), p[:, 2]]


def hand():
    parts = []
    for name, t in DIGITS.items():
        t = np.array(t, float)
        t[:, 3:] *= 1.03
        parts.append(limb(t, 70, 36, wide=(1, 0, 0) if name != 'thumb' else (.62, -.78, 0), power=2.25))
    # Metacarpals, then the heel of the hand and the two mounds.
    for a, b, r in (((1.9, -3.6, 1.7), (2.65, 1.5, 1.55), 1.35), ((.6, -3.8, 1.75), (.70, 2.1, 1.6), 1.4),
            ((-.7, -3.8, 1.7), (-1.25, 1.7, 1.55), 1.35), ((-1.9, -3.6, 1.6), (-2.75, .9, 1.4), 1.25)):
        a, b = np.array(a), np.array(b)
        parts.append(limb([[*a, r, r * .95], [*(a * .5 + b * .5), r, r * .92], [*b, r, r * .95]], 24, 30))
    parts.append(ball((2.75, -2.60, 1.62), (1.80, 3.05, 1.62), turn=-.74))
    parts.append(ball((3.65, -1.85, 1.5), (1.45, 2.5, 1.4), turn=-.96))
    parts.append(ball((-2.45, -2.3, 1.50), (1.42, 3.35, 1.50), turn=.10))
    parts.append(ball((-.2, -4.6, 1.75), (2.6, 1.7, 1.5)))
    for x, y, r in ((2.75, 2.55, 1.05), (.72, 3.0, 1.08), (-1.34, 2.62, 1.02), (-3.04, 1.42, .95)):     # pads under the knuckles
        parts.append(ball((x, y, 1.05), (r, r * .95, 1.02), n=20))
    for x, y, r in ((1.92, 3.72, .62), (-.28, 3.85, .60), (-2.26, 2.95, .58)):                          # webs
        parts.append(ball((x, y, 1.25), (r, .75, .72), n=16))
    for k in np.linspace(0, 1, 7):
        p = np.array([3.55, .85, 1.45]) * (1 - k) + np.array([5.2, -1.80, 1.35]) * k
        parts.append(ball(p - [.45, .55, 0], (1.05, 1.05, .70), n=16))
    return [(broad(v) * UNIT + PALM, f) for v, f in parts]


def at_wrist(x, y, z):
    return np.array([x, y, z]) * UNIT + PALM


def forearm():
    w = at_wrist(.1, -6.3, 2.35)
    return [limb([[*at_wrist(.05, -3.9, 1.85), .0350, .0165], [*at_wrist(.05, -5.2, 2.05), .0365, .0185], [*w, .0355, .0205],
        [*(w + (ELBOW - w) * .14), .0360, .0235], [*(w + (ELBOW - w) * .34), .0400, .030]], 30, 40, power=2.2)]


def sleeve():
    w = at_wrist(.1, -6.3, 2.35)
    k = np.array([.120, .135, .165, .205, .27, .40, .57, .78, 1., 1.08])
    rx = np.array([.0420, .0452, .0470, .0480, .0503, .0560, .0622, .0680, .0700, .064])
    rz = rx * np.array([.86, .86, .86, .87, .89, .92, .96, .99, 1., 1.])
    return [limb(np.c_[np.array([w + (ELBOW - w) * q for q in k]), rx, rz], 60, 48, power=2.1)]


def relax(v, f, weight, times):
    """Even out the joins, each vertex by its own weight."""
    e = np.vstack([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
    e = np.vstack([e, e[:, ::-1]])
    a = coo_matrix((np.ones(len(e), 'f4'), (e[:, 0], e[:, 1])), shape=(len(v), len(v))).tocsr()
    a.data[:] = 1
    a = diags(1 / np.maximum(np.asarray(a.sum(1)).ravel(), 1)) @ a
    v = v.astype('f4')
    w = weight.astype('f4')[:, None]
    for _ in range(times):
        v += w * (a @ v - v)
    return v.astype(float)


def normals(v, f):
    a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]
    m = np.cross(b - a, c - a)
    n = np.zeros_like(v)
    for k in range(3):
        np.add.at(n, f[:, k], m)
    return unit(n)


def creased(v, n):
    p = table(v)
    xy = p[:, :2]

    def beside(a, b):
        a, b = np.array(a, float), np.array(b, float)
        k = np.clip(((xy - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1)
        return k, np.linalg.norm(xy - a - k[:, None] * (b - a), axis=1)

    w = np.zeros(len(v))
    for a, b, width, depth in JOINTS:
        k, off = beside(a, b)
        w -= depth * np.exp(-(off / width)**2) * np.sin(np.clip(k, .02, .98) * np.pi)**.3
    for points, width, depth in LINES:
        q = spline(np.array(points, float), 15)
        g = np.zeros(len(v))
        for a, b in zip(q, q[1:]):
            g = np.maximum(g, np.exp(-(beside(a, b)[1] / width)**2))
        w -= depth * g
    w = w * np.clip(-n[:, 2], 0, 1)**.6 + .035 * noise(p, 1.1, 21) + .014 * noise(p, .42, 22)
    return v + n * (w * UNIT)[:, None]


def pressed():
    """The bare hand against the glass, and the sleeve behind it."""
    v, f, _ = remesh(hand() + forearm(), .00075, 6, .55)
    p = table(v)
    # The palm, the webs and the wrist are one skin. Fingers keep their joints.
    web = np.exp(-((p[:, 0] - 4.5) / 1.6)**2 - ((p[:, 1] - .1) / 2.0)**2)
    slit = np.exp(-((p[:, 1] - 3.75 + .22 * np.minimum(p[:, 0] + .6, 0)**2 * .35) / .85)**2) * (abs(p[:, 0] + .3) < 3.6)
    whole = (1 - fade(1.2, 3.4, p[:, 1])) * (1 - fade(4.6, 6.4, p[:, 0]))
    v = relax(v, f, np.clip(.10 + .60 * whole + .85 * web + .62 * slit, 0, .92), 170)
    v = creased(v, normals(v, f))
    v[:, 2] -= .0016 + .0011 * fade(-3.4, -1.4, -p[:, 1]) * (1 - fade(3.4, 5.2, -p[:, 1]))
    v[:, 2] = np.maximum(v[:, 2], 0)            # flesh spreads where the glass stops it
    sv, sf, sn = remesh(sleeve(), .0016, 4)
    sv = sv + sn * (.0016 * noise(sv * [1, .6, 1], .022, 31) + .0010 * noise(sv, .010, 32))[:, None]
    return (v, f), (sv, sf)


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


def palm(skin, cloth):
    w, h = 960, 1280
    bare = stage([skin])
    alone = past(bare, w, h, HAND, .05, 64)
    on = alone * np.minimum(1, gaussian_filter(past(stage([cloth]), w, h, HAND, .13, 144), 1.6))
    away = stage([(v + [0, 0, .040], f) for v, f in (skin, cloth)])
    off = gaussian_filter(past(away, w, h, HAND, .17, 144), 1.5)
    px, py = lattice(w, h, HAND)
    hit = bare.ray_intersect(mi.Ray3f(mi.Point3f(mi.Float(px.ravel().astype('f4')), mi.Float(py.ravel().astype('f4')), mi.Float(-.001)), mi.Vector3f(0, 0, 1)))
    gap = np.minimum(np.nan_to_num(np.array(hit.t), posinf=.3).reshape(h, w) - .001, .3)
    # Skin that touches, and the wedge of water that creeps in round it.
    press = np.clip(.62 * gaussian_filter((gap < .00025).astype(float), 1.1) + .38 * np.exp(-gap / .0011), 0, 1)
    # Water running down the pane is held up where it meets skin from above.
    rng = np.random.default_rng(5)

    def field(size):
        g = gaussian_filter(rng.standard_normal((h, w)), size)
        return g / g.std()

    def facing_up(soft, gain, power):
        gy, gx = np.gradient(gaussian_filter((alone < .5).astype(float), soft))
        return np.clip(gy * gain, 0, 1) * np.clip(gy / np.maximum(np.hypot(gx, gy), 1e-4), 0, 1)**power

    blot, bead = field(13), field((4., 6.))
    dam = facing_up(1.4, 7., 2) * np.clip(.10 + .55 * blot + .42 * bead, 0, 1.3)
    # The web of the thumb holds the most and the end of it a little. Beads
    # stand in it, so it is never one clean line.
    u, v = (px - PALM[0]) / UNIT, (py - PALM[1]) / UNIT
    bowl = np.maximum(np.exp(-(((u - 5.9) / 1.15)**2 + ((v + .4) / 1.5)**2)), .42 * np.exp(-(((u - 10.5) / .9)**2 + ((v - 1.) / 1.)**2)))
    dam = np.maximum(dam * np.clip(.75 + .5 * field(3.), 0, 1.5) * (1 - .8 * fade(5.6, 7.6, u)), facing_up(2.0, 10., 3) * bowl * np.clip(.75 + .42 * field((2.6, 3.4)) + .25 * bead, .10, 1.5))
    pack('visitor_hand', on, off, press, gaussian_filter(dam, .6) * (v > -7.2))
    return gap, on


def left_behind(gap, on, rest):
    """Glass wiped clear, a ridge of beads and the water that runs from it."""
    h, w = gap.shape
    rng = np.random.default_rng(12)

    def field(size):
        g = gaussian_filter(rng.standard_normal((h, w)), size)
        return g / g.std()

    ragged = gap + .0005 * field(5) + .0006 * field(16)
    clear = gaussian_filter(1 - fade(.0004, .0030, ragged), 1.)
    # The hand is drawn away downwards, so the heel and the thumb smear.
    smear = clear.copy()
    first = np.clip(field(2), -1, 1)
    for k in range(1, 40):
        smear = np.maximum(smear, np.roll(clear, k, 0) * (1 - k / 40)**1.4 * (.55 + .25 * (first if k == 1 else 0)))
    clear = np.maximum(clear, smear * .55)
    edge = gaussian_filter(clear, 1.2) - gaussian_filter(clear, 4.5)
    ridge = np.clip(-edge * 7, 0, 1) * np.clip(.45 + .5 * field(2.4), 0, 1) * fade(.15, .55, gaussian_filter(on, 3.))
    # Drops let go of the heel, the thumb and the edge of the palm in turn.
    drip, when = np.zeros((h, w)), np.ones((h, w))
    span, middle = HAND
    for x, y, length, start, wide in ((-3.2, -4.45, .150, .10, 1.5), (1.45, -4.95, .205, .02, 1.9), (3.8, -4.3, .095, .30, 1.3),
            (-5.4, -1.20, .060, .42, 1.1), (8.3, -1.95, .075, .24, 1.2), (-1.4, -4.70, .052, .55, 1.1), (-5.6, 4.10, .040, .50, .9)):
        u, v = (x * UNIT + PALM[0] - middle[0]) / span[0] * w + w / 2, (middle[1] - PALM[1] - y * UNIT) / span[1] * h + h / 2
        rows = int(length / span[1] * h)
        mm = w / (span[0] * 1000)
        walk = np.cumsum(gaussian_filter(rng.standard_normal((rows, 1)), (9, 0))[:, 0]) * .35
        for j in range(rows):
            row = int(v + j)
            if row >= h:
                break
            c = u + walk[j]
            q = wide * mm * (.62 + .38 * np.exp(-((rows - j) / (6 * mm))**2))
            i = np.arange(int(c - q * 2 - 2), int(c + q * 2 + 3))
            i = i[(i >= 0) & (i < w)]
            g = np.exp(-((i - c) / q)**4)
            when[row, i[g > drip[row, i]]] = start + .42 * j / rows
            drip[row, i] = np.maximum(drip[row, i], g)
    arm = larger(gaussian_filter(past(stage([rest]), w // 2, h // 2, HAND, .075, 96), 1.5), w, h)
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
    skin, cloth = pressed()
    if options.clay:
        clay(options.clay, shape, skin, cloth)
    if options.only != 'hand':
        body(shape)
    if options.only != 'body':
        gap, on = palm(skin, join([cloth, shape['arm']]))
        left_behind(gap, on, shape['rest'])
    print(f'{time.time() - began:.0f} s')
    sys.exit(0)
