"""Joinery, windows, blind and ceiling of the dispatch room.

    python tools/station/room_shell.py

Needs NumPy and Mitsuba. Writes game/world/room_shell.glb, one mesh for each
stock, in the coordinates of the station. tools/station/hall_shapes.py bends and
cuts the pieces. Beside its normal each vertex carries:

    COLOR.r    how open the point is to the room, 0 deep in a joint
    COLOR.g    exposure, 1 on an open face and 0 on the arris that wears first
    COLOR.b    which way the grain or the brush runs: 0 X, .5 Z, 1 up
    COLOR.a    how tired the piece is here: damp, rust and flaking, 0 to 1
    UV         metres along the grain and across it
    UV2        what the point is made of, and the dust that lies on it

Kinds of coat for room_fitting.gdshader are listed in COATS.
"""
from __future__ import annotations

import json
import struct
from math import cos, pi, sin
from pathlib import Path

import numpy as np

from hall_shapes import Mesh, box, bump, join, lathe, lumps, section, sheet, smooth, strip, tube, fill

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'game/world/room_shell.glb'
LOW, HIGH = np.array([-3.7, 0., -1.7]), np.array([3.7, 2.85, 4.])
H = 2.85
DOOR = .846					# Half the clear width between the casings.
HEAD = 2.285
POSTS = [-2.105, -1.025, .05, 1.185]
SILL, LINTEL = .832, 2.17
CHASE = 1.956, .115, .642		# Middle, half width and depth of the cable chase.
STEP = 7.4 / 12, 5.7 / 10		# The ceiling grid.
TROFFERS = [(6, 4), (7, 4), (2, 7), (3, 7), (9, 7), (10, 7), (2, 1), (3, 1)]
VENTS = [(10, 2), (1, 5)]
COATS = {'sash': 0, 'putty': 1, 'slat': 2, 'tee': 3, 'cord': 4, 'moth': 5}

pieces = []


class Wall:
    """X runs along the wall, Z out of it. The same frames as in station.gd."""

    def __init__(self, at, yaw):
        self.at, self.yaw = at, yaw

    def place(self, mesh):
        return mesh.turn('y', self.yaw).move(*self.at)

    def way(self, axis):
        """The axis of the room that an axis of the wall lies along."""
        return {'x': 0, 'y': 1, 'z': 2}[axis] if self.yaw in (0, 180) else {'x': 2, 'y': 1, 'z': 0}[axis]


NORTH = Wall((0., 0., -1.7), 0)
WEST = Wall((-3.7, 0., .24), 90)
EAST = Wall((3.7, 0., 1.15), -90)
SOUTH = Wall((0., 0., 4.), 180)
FLAT = Wall((0., 0., 0.), 0)


def hash01(*seed):
    return np.random.default_rng([abs(int(s * 7919)) for s in seed]).random()


def cut(mesh, axis):
    """Lay the sheet over a piece of any shape, with its grain along one axis."""
    k = 'xyz'.index(axis)
    a, b = [i for i in range(3) if i != k]
    n = np.abs(mesh.n)
    v = np.where(n[:, a] > n[:, b], mesh.p[:, b], mesh.p[:, a] + .11)
    mesh.uv = np.column_stack([mesh.p[:, k], v])
    return mesh


def add(wall, stock, mesh, grain='x', kind=0, tired=0., dust=0., laid=False, seed=None):
    """Hand a piece over. Tired is a number or a function of the point on the wall."""
    if not laid: cut(mesh, grain)
    r = np.random.default_rng(len(pieces) * 131 + 7 if seed is None else seed)
    mesh.uv = mesh.uv + r.random(2) * (1.6, .4)
    worn = tired(mesh.p) if callable(tired) else np.full(len(mesh.p), float(tired))
    lies = dust(mesh.p) if callable(dust) else np.full(len(mesh.p), float(dust))
    pieces.append((stock, wall.place(mesh), {0: 0., 2: .5, 1: 1.}[wall.way(grain)], COATS[kind] if isinstance(kind, str) else kind, worn, lies))


def moulding(outline, x0, x1, r=.0012, ticks=(), caps='both', inner=.006, seg=1, mitre=(0, 0)):
    """A run along X with the sheet laid round its section by the length of it. At a
    mitred end X names the corner of the wall. The joint has opened and holds dirt."""
    q, n, e = section(outline, r, False, seg, inner)
    arc = np.concatenate([[0.], np.cumsum(np.hypot(*np.diff(q, axis=0).T))])
    ticks = [*ticks, *([x0 + .0035] if mitre[0] else []), *([x1 - .0035] if mitre[1] else [])]
    xs = np.array(sorted({x0, x1, *[t for t in ticks if x0 < t < x1]}))
    rows = np.stack([np.stack([np.full(len(q), x), q[:, 1], q[:, 0]], 1) for x in xs])
    rows[0, :, 0] -= mitre[0] * (q[:, 0] - .0002)
    rows[-1, :, 0] += mitre[1] * (q[:, 0] - .0002)
    if mitre[0]: rows[1, :, 0] -= q[:, 0]
    if mitre[1]: rows[-2, :, 0] += q[:, 0]
    normals = np.broadcast_to(np.stack([np.zeros(len(q)), n[:, 1], n[:, 0]], 1), rows.shape)
    mesh = strip(rows, normals, e)
    for end, k in enumerate(mitre):
        if k: mesh.tone[(0 if end == 0 else len(xs) - 1) * len(q):][:len(q)] *= .30
    mesh.uv = np.stack([np.repeat(xs, len(q)), np.tile(arc, len(xs))], 1)
    for x, side in ((x0, -1), (x1, 1)):
        if caps not in ('both', 'left' if side < 0 else 'right'): continue
        end = Mesh(np.stack([np.full(len(q), x), q[:, 1], q[:, 0]], 1), np.tile([side, 0, 0], (len(q), 1)), fill(q), .4)
        end.uv = q[:, ::-1] * 1.
        mesh = mesh + end
    return mesh


def upright(mesh):
    """Stand a moulding up: its run along X becomes a run along Y."""
    return Mesh(np.stack([-mesh.p[:, 1], mesh.p[:, 0], mesh.p[:, 2]], 1), np.stack([-mesh.n[:, 1], mesh.n[:, 0], mesh.n[:, 2]], 1), mesh.t, mesh.e, mesh.uv, mesh.tone)


def framed(outline, corners, r=.0015, seg=2, inner=.006, cuts=8):
    """Mitred sides of a frame in the XY plane, each with the way its grain runs.
    The section is (distance outwards, height towards the viewer)."""
    q, n, e = section(outline, r, False, seg, inner)
    arc = np.concatenate([[0.], np.cumsum(np.hypot(*np.diff(q, axis=0).T))])
    c = np.array(corners, float)
    out = lambda i: (lambda d: np.array([d[1], -d[0]]) / np.hypot(*d))(c[i + 1] - c[i])
    for i in range(len(c) - 1):
        here = out(i)
        ends = []
        for k, other in ((i, out(i - 1) if i > 0 else here), (i + 1, out(i + 1) if i < len(c) - 2 else here)):
            ends.append(np.column_stack([c[k] + q[:, :1] * (here + other) / (1 + here @ other), q[:, 1]]))
        t = np.linspace(0, 1, cuts + 1)
        rows = np.array([ends[0] * (1 - s) + ends[1] * s for s in t])
        mesh = strip(rows, np.broadcast_to(np.column_stack([n[:, :1] * here, n[:, 1]]), rows.shape), e)
        along = 'y' if abs(here[0]) > .7 else 'x'
        mesh.uv = np.stack([rows[..., 'xy'.index(along)].ravel(), np.tile(arc, len(t))], 1)
        yield mesh, along


def knocked(mesh, x0, x1, lip, seed, much=1.8):
    """Thirty-six years of chairs and crates: the line is never quite straight, and dented."""
    r = np.random.default_rng(seed)
    f = lumps(seed + 5, .55)
    q = mesh.p.copy()
    out = smooth(.010, .024, q[:, 2])
    q[:, 2] += out * .0011 * f(q * [1, .2, .2])
    e = mesh.e.copy()
    for _ in range(round(much * (x1 - x0))):
        x, w, deep = r.uniform(x0 + .03, x1 - .03), r.uniform(.004, .011), r.uniform(.0010, .0026)
        near = np.exp(-((mesh.p[:, 0] - x) / w)**2) * np.exp(-((mesh.p[:, 1] - lip) / .011)**2) * smooth(.014, .021, mesh.p[:, 2])
        q[:, 2] -= deep * near
        q[:, 1] -= .5 * deep * near
        e *= 1 - .7 * np.exp(-((mesh.p[:, 0] - x) / (1.3 * w))**2) * np.exp(-((mesh.p[:, 1] - lip) / .012)**2)
    return Mesh(q, mesh.n, mesh.t, e, mesh.uv, mesh.tone)


# --- Fir -------------------------------------------------------------------

BOARD = [(0, 0), (.0330, 0), (.0330, .1040, .0020), (.0300, .1085, .0015), (.0232, .1130, .0020), (.0228, .1225, .0015), (.0185, .1330, .0022), (0, .1350)]
SHOE = [(.0325, 0), (.0470, 0), (.0463, .0062), (.0432, .0114), (.0385, .0146), (.0325, .0158)]
CAP = [(0, -.0640), (.0255, -.0640, .0012), (.0255, -.0600), (.0295, -.0550), (.0302, -.0420, .0020), (.0262, -.0360, .0015), (.0268, -.0295, .0015),
       (.0345, -.0250, .0020), (.0425, -.0200), (.0462, -.0135), (.0452, -.0075), (.0405, -.0028), (.0180, 0, .0015), (0, 0)]
CROWN = [(0, -.0800), (.0070, -.0800, .0010), (.0070, -.0700, .0010), (.0120, -.0660, .0012), (.0165, -.0560), (.0235, -.0400), (.0330, -.0270), (.0400, -.0220, .0010), (.0400, -.0170, .0010), (.0470, -.0130, .0012), (.0470, 0)]
CASING = [(0, -.0010), (0, .0500, .0022), (.0105, .0500, .0012), (.0105, .0600, .0024), (.0235, .0600, .0012), (.0262, .0668, .0016),
          (.0310, .0702, .0024), (.0362, .0702, .0024), (.0408, .0664, .0012), (.0935, .0656, .0010), (.0955, .0722, .0026), (.1075, .0722, .0032), (.1075, 0)]


def joinery():
    """Skirting, quarter round, cap rail and the moulding under the ceiling."""
    side = DOOR + .1075
    chase, half, deep = CHASE
    runs = [(NORTH, [(-3.7, chase - half), (chase + half, 3.7)], None, 1, (0, 0)), (WEST, [(-3.76, 1.94)], .868, 2, (0, 0)), (EAST, [(-2.85, 2.85)], .868, 3, (0, 0)),
            (SOUTH, [(-3.7, -side), (side, 3.7)], .868, 4, (0, 0)),
            (Wall((chase - half, 0., -1.7 + deep * .5), -90), [(-deep * .5, deep * .5)], .862, 5, (0, 1)),
            (Wall((chase + half, 0., -1.7 + deep * .5), 90), [(-deep * .5, deep * .5)], .862, 6, (1, 0)),
            (Wall((chase, 0., -1.7 + deep), 0), [(-half, half)], .862, 7, (1, 1))]
    for wall, spans, top, seed, mitre in runs:
        for x0, x1 in spans:
            ticks = np.arange(x0, x1, .40)[1:]
            hits = np.random.default_rng(seed * 17).uniform(x0, x1, round(1.1 * (x1 - x0)))
            ticks = np.concatenate([ticks, *[[h - .008, h, h + .008] for h in hits]])
            low = lambda p: .25 + .5 * smooth(.09, .0, p[:, 1])
            add(wall, 'fir', knocked(moulding(BOARD, x0, x1, .0015, ticks, '', mitre=mitre), x0, x1, .106, seed), tired=low, laid=True, dust=.5)
            add(wall, 'fir', moulding(SHOE, x0, x1, .0015, np.arange(x0, x1, .4)[1:], '', mitre=mitre), tired=.7, laid=True, dust=.5)
            if top: add(wall, 'fir', knocked(moulding([(a, b + top, *c) for a, b, *c in CAP], x0, x1, .0012, ticks, '' if any(mitre) else 'both', mitre=mitre), x0, x1, top - .018, seed + 40), tired=.2, laid=True, dust=.35)
        full = [(-3.7, 3.7)] if wall is SOUTH else spans
        for x0, x1 in full:
            add(wall, 'fir', moulding([(a, b + H, *c) for a, b, *c in CROWN], x0, x1, .0010, np.arange(x0, x1, .5)[1:], '', mitre=mitre), laid=True, tired=.1)
    # The rail on the window wall runs into the ends of the sill.
    for x0, x1 in ((-3.7, -2.1915), (1.2715, chase - half), (chase + half, 3.7)):
        add(NORTH, 'fir', knocked(moulding([(a, b + .808, *c) for a, b, *c in CAP], x0, x1, .0012, np.arange(x0, x1, .2)[1:], ''), x0, x1, .790, 50), tired=.2, laid=True, dust=.4)


def doorway():
    """Casing and lining of the opening to the hall. What runs along the walls of the
    hall ends against the back of it."""
    line = [(DOOR, 0.), (DOOR, HEAD), (-DOOR, HEAD), (-DOOR, 0.)]
    wander = lumps(61, .9)
    low = lambda p: .10 + .55 * smooth(.35, .0, p[:, 1]) + .35 * bump(p * [1, .45, 0], (DOOR + .02, 1.12 * .45, 0), .20)
    for mesh, along in framed(CASING, line, .0022, 2, .0070, 14):
        q = mesh.p.copy()
        q[:, 2] += .0009 * wander(q)
        add(SOUTH, 'fir', Mesh(q, mesh.n, mesh.t, mesh.e, mesh.uv, mesh.tone), along, tired=low, dust=.4, laid=True)
    for s in (-1, 1):
        # A post as deep as the skirting, the boards and the rail that die into it.
        add(SOUTH, 'fir', box(.0520, HEAD, .0560, .0025, cut=(0, 12, 0), skip='Yy').move(s * (DOOR + .0260 - .0004), HEAD * .5, -.0270), 'y', tired=low, dust=.3)
        add(SOUTH, 'fir', box(.0130, HEAD - .02, .0400, .0018, cut=(0, 8, 0), skip='Yy').move(s * (DOOR + .0130), HEAD * .5, .0290 - .058), 'y', tired=low, dust=.3)
    add(SOUTH, 'fir', box(2 * DOOR + .11, .0230, .2120, .0025, cut=(10, 0, 0)).move(0, HEAD + .0112, -.0560), 'x', tired=.1)
    # A saddle of drawn aluminium holds the edge of the carpet down.
    ribs = [(-.0430, 0), (-.0430, .0020, .0008), (-.0290, .0068, .0010)]
    for k in range(5): ribs += [(-.0200 + .0100 * k - .0018, .0072, .0004), (-.0200 + .0100 * k, .0058, .0004), (-.0200 + .0100 * k + .0018, .0072, .0004)]
    ribs += [(.0290, .0068, .0010), (.0430, .0020, .0008), (.0430, 0)]
    trod = lumps(62, .23)

    def worn(m):
        q = m.p.copy()
        q[:, 1] -= smooth(.002, .006, q[:, 1]) * .0009 * (1 + trod(q)) * np.exp(-((q[:, 0] + .05) / .36)**2)
        return Mesh(q, m.n, m.t, m.e, m.uv, m.tone)
    add(SOUTH, 'saddle', worn(moulding(ribs[::-1], -DOOR, DOOR, .0004, np.linspace(-DOOR, DOOR, 13)[1:-1], '', .02)), laid=True, tired=.3)
    for x in (-.70, -.35, .02, .36, .71):
        for z in (-.0355, .0355): add(SOUTH, 'saddle', screw(.0042, 77 * x + z).turn('x', -90).move(x, .0044, z), tired=.5)


def screw(r=.0042, slot=0., dome=.0011):
    """Slotted head seen from +Z. The slot is a real one."""
    head = lathe([(r, 0.), (r * .84, dome * .85), (0, dome * 1.12)], 10, 0., axis='z').kept(.35)
    c = sheet(lambda u, v: ((u - .5) * r * 1.72, (v - .5) * r * .30, 0 * u + dome * 1.16), 1, 1, back=False)
    c.tone = c.tone * .12
    return (head + c).turn('z', slot * 57.)


# --- Windows ---------------------------------------------------------------

def bars(wall, posts, low, high, face, bead, deep, seed):
    """Steel sash of one bank: posts and rails of one section, with a glazing bead
    screwed down on a bed of putty. Face, bead: half widths of rib and opening."""
    z0, z1, z2 = .0040, .0225, deep			# Glass, bead and the face of the rib.
    mid = (low + high) * .5

    def rot(p):
        """Water stands along the lower bead and in the corners."""
        up = p[:, 1] - low
        near = np.min([np.abs(p[:, 0] - x) for x in posts], 0)
        return np.clip(.10 + .85 * np.exp(-np.maximum(up, 0) / .085) * (.45 + .55 * np.exp(-near / .16)) + .25 * np.exp(-np.maximum(high - up - low, 0) / .05), 0, 1)
    dusty = lambda p: 1.
    ticks = [.02, .04, .07, .11, .17, .26, .40, .62, .90, 1.2]
    for k, x in enumerate(posts):
        first, last = k == 0, k == len(posts) - 1
        rib = [(-face, z1 - .004), (-face, z2, .0030), (face, z2, .0030), (face, z1 - .004)]
        t = [low + face + v for v in ticks] + [high - face - v for v in ticks[:6]]
        add(wall, 'sash', upright(moulding([(z, -a, *c) for a, z, *c in rib][::-1], low - .001, high + .001, .003, t, '', .005, 2)).move(x), 'y', 'sash', rot, dusty, True)
        for s in (-1, 1):
            if (first and s < 0) or (last and s > 0):
                # The flange that is bedded on the plaster, and the paint that bridges it.
                lip = [(s * (face - .001), .0145), (s * (bead + .004), .0145, .0020), (s * (bead + .006), .0020)]
            else:
                lip = [(s * (face - .001), z1), (s * (bead - .0105), z1, .0016), (s * (bead - .0100), z0 + .0120, .0008)]
                fillet = [(s * (bead - .0104), z0 + .0125), (s * (bead - .0070), z0 + .0095), (s * (bead - .0012), z0 + .0012), (s * bead, z0 - .0004)]
                add(wall, 'sash', upright(moulding(order([(z, -a, *c) for a, z, *c in fillet], s), low + bead - .001, high - bead + .001, 0., t, '', .02)).move(x), 'y', 'putty', rot, dusty, True)
                for h in np.arange(low + bead + .06, high - bead, .235):
                    add(wall, 'sash', screw(.0036, k * 3 + h * 9).move(x + s * (face + (bead - face) * .36), h, z1), 'y', 'sash', rot)
            add(wall, 'sash', upright(moulding(order([(z, -a, *c) for a, z, *c in lip], s), low - .001, high + .001, .0015, t, '', .004)).move(x), 'y', 'sash', rot, dusty, True)
        # Rebate behind the bead, seen through the glass from the side.
    for y, s in ((low, 1), (high, -1)):
        for a, b in zip(posts, posts[1:]):
            x0, x1 = a + face - .001, b - face + .001
            t = [x0 + v for v in ticks[:7]] + [x1 - v for v in ticks[:7]] + [(x0 + x1) * .5]
            rib = [(z1 - .004, s * face), (z2, s * face, .0030), (z2, -s * face, .0030), (0., -s * face)]
            add(wall, 'sash', moulding(order([(z, y + v, *c) for z, v, *c in rib], -s), x0, x1, .003, t, '', .005, 2), 'x', 'sash', rot, dusty, True)
            lip = [(z1, s * (face - .001)), (z1, s * (bead - .0105), .0016), (z0 + .0120, s * (bead - .0100), .0008)]
            add(wall, 'sash', moulding(order([(z, y + v, *c) for z, v, *c in lip], -s), a + bead - .012, b - bead + .012, .0015, t, '', .004), 'x', 'sash', rot, dusty, True)
            fillet = [(z0 + .0125, s * (bead - .0104)), (z0 + .0095, s * (bead - .0070)), (z0 + .0012, s * (bead - .0012)), (z0 - .0004, s * bead)]
            add(wall, 'sash', moulding(order([(z, y + v, *c) for z, v, *c in fillet], -s), a + bead - .001, b - bead + .001, 0., t, '', .02), 'x', 'putty', rot, dusty, True)
            for x in np.arange(a + bead + .05, b - bead, .26):
                add(wall, 'sash', screw(.0036, x * 7).move(x, y + s * (face + (bead - face) * .36), z1), 'x', 'sash', rot)
    return mid


def order(points, side):
    """An outline is cut with its open side on the right. Turn it round if need be."""
    return points if side > 0 else points[::-1]


def windows():
    bars(NORTH, POSTS, SILL + .0045, LINTEL, .0215, .0400, .0700, 1)
    bars(WEST, [-1.51, 0., 1.51], .93 + .0205, 2.45, .0205, .0345, .0880, 2)
    # Outside the panes a strip of zinc throws the rain off.
    for wall, x0, x1, y in ((NORTH, -2.12, 1.20, .8560), (WEST, -1.525, 1.525, .9560)):
        slope = [(-.0060, y), (-.1420, y - .0205), (-.1440, y - .0260)]
        add(wall, 'sash', moulding(slope[::-1], x0, x1, .0010, np.arange(x0, x1, .5)[1:], '', .004), 'x', 'tee', .75, 0., True)
    # Window boards of two planks, proud of the rail, with their front edge rounded.
    for wall, x0, x1, y, front, drop, seed in ((NORTH, -2.1915, 1.2715, .8080, .1700, .0280, 71), (WEST, -1.595, 1.595, .9160, .2280, .0330, 72)):
        nose = [(-.0100, y - drop), (front - .010, y - drop, .0040), (front - .0015, y - drop * .72), (front, y - drop * .42), (front - .0025, y - .0050), (front - .0090, y, .0020), (.0600, y), (-.0100, y)]
        t = np.linspace(x0, x1, 16)[1:-1]
        wet = lambda p: np.clip(.15 + .75 * smooth(.115, .055, p[:, 2]), 0, 1)
        add(wall, 'fir', moulding(nose, x0, x1, .0030, t, 'both', .012, 2), 'x', 1, wet, 1., True)
        apron = [(0, y - drop - .072), (.0190, y - drop - .072, .0030), (.0190, y - drop - .014, .0020), (.0260, y - drop - .010), (.0330, y - drop - .001), (0, y - drop - .001)]
        add(wall, 'fir', moulding(apron, x0 + .03, x1 - .03, .0020, t, 'both', .006), 'x', 0, .2, .3, True)


# Cell of the sheet, place on the wall in metres of the station, turn and size.
MARKS = {
    'south': [((0, 3), -1.160, 1.245, 0, 1.), ((1, 3), -1.255, 1.370, 25, .9), ((1, 3), 1.020, 1.170, -12, 1.1), ((0, 1), -1.085, 1.730, 3, 1.), ((1, 1), -1.335, 1.722, 178, 1.),
              ((3, 1), -1.340, 1.425, 8, .9), ((1, 0), 1.215, 1.950, 0, 1.), ((0, 0), 1.330, 1.560, 0, 1.), ((0, 2), 1.190, 1.030, 2, 1.), ((2, 2), -1.450, .985, -2, 1.), ((2, 3), -2.690, 1.165, 0, 1.), ((0, 0), -1.250, 1.905, 0, .9)],
    'west': [((0, 0), 2.360, 1.955, 0, 1.), ((1, 0), 3.300, 1.930, 0, 1.), ((3, 0), 2.820, 1.360, 0, 1.), ((2, 1), 2.570, 1.640, 6, 1.), ((0, 1), 2.165, 1.655, 184, 1.), ((2, 0), 3.560, 1.480, 0, 1.),
             ((3, 3), 1.950, 1.180, 88, 1.), ((3, 3), 1.953, 1.590, 92, 1.), ((3, 3), 1.949, 2.010, 90, 1.), ((3, 3), 1.952, 2.420, 89, 1.), ((2, 2), 2.130, 1.010, 1, 1.)],
    'north': [((1, 0), -2.950, 1.810, 0, 1.), ((0, 0), 2.720, 1.870, 0, 1.), ((2, 0), 3.270, 1.640, 0, 1.), ((1, 1), 2.505, 1.905, 172, 1.), ((0, 1), 2.955, 1.900, -4, 1.), ((0, 2), 2.480, .985, -1, 1.), ((3, 0), -2.560, 1.330, 0, .9)],
    'east': [((0, 0), 3.320, 1.745, 0, 1.), ((3, 0), 1.765, 1.330, 0, .9), ((1, 3), 2.995, 1.110, 10, 1.), ((2, 2), 3.420, 1.030, 0, 1.)],
}


def marks():
    """Nail holes, tape, scuffs and fingers, on quads half a millimetre before the paint."""
    local = {'south': (SOUTH, lambda a: -a), 'west': (WEST, lambda a: .24 - a), 'north': (NORTH, lambda a: a), 'east': (EAST, lambda a: a - 1.15)}
    for name, found in MARKS.items():
        wall, along = local[name]
        for (i, j), a, y, turn, size in found:
            wide = 2 if j == 2 else 1
            h, w = .064 * size, .064 * size * wide
            corners = np.array([(-w, -h), (w, -h), (w, h), (-w, h)])
            c, k = cos(turn * pi / 180), sin(turn * pi / 180)
            q = corners @ np.array([[c, k], [-k, c]])
            p = np.column_stack([along(a) + q[:, 0], y + q[:, 1], np.full(4, .0036)])
            m = Mesh(p, np.tile([0., 0., 1.], (4, 1)), np.array([[0, 1, 2], [0, 2, 3]]), 1.)
            m.uv = np.array([(i, j + 1), (i + wide, j + 1), (i + wide, j), (i, j)]) / 4.
            pieces.append(('marks', wall.place(facing(m, 1)), 0., 0., np.zeros(4), np.zeros(4)))


def cambered(span, wide, crown, nx, thick=.0004, sag=None, twist=None):
    """One slat: curved across, hanging between its cords. Two skins."""
    v = np.linspace(-1, 1, 5)
    x = np.asarray(nx, float)
    out = []
    for face in (1, -1):
        rows = []
        for a in x:
            z = v * wide * .5
            y = crown * (1 - v * v) + (thick * .5 * face)
            if sag is not None: y = y + sag(a, z)
            rows.append(np.stack([np.full(5, a), y, z], 1))
        rows = np.array(rows)
        n = np.broadcast_to(np.stack([np.zeros(5), np.ones(5), 4 * crown * v / wide], 1) * face, rows.shape).copy()
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        m = strip(rows, n, np.broadcast_to([0., 1., 1., 1., 0.], rows.shape[:2]))
        m.uv = np.stack([rows[..., 0].ravel(), np.tile(v * wide * .5 + .03 * (1 + face), len(x))], 1)
        out.append(m)
    return join(out)


def blinds():
    """Aluminium slats in two drops, drawn up to different heights. What is not let
    down lies in a stack on the bottom rail."""
    span = 1.51
    r = np.random.default_rng(1961)
    for i, count in ((0, 5), (1, 12)):
        x = span * (i + .5) - 1.51
        long = span - .041
        put = lambda m: m.move(x, 2.42, .143)
        foot = -.046 - .039 * count
        tired = lambda p: .25 + .3 * smooth(.6, .75, abs(p[:, 0] - x))
        head = [(-.028, -.018), (-.028, .040, .003), (.028, .040, .003), (.028, -.018, .002)]
        shell = moulding([(z, y) + tuple(c) for z, y, *c in head][::-1], -span * .5 + .006, span * .5 - .006, .002, (), 'both', .005)
        add(WEST, 'sash', put(shell), 'x', 'slat', .2, 1., True)
        stacked = 24 if i else 31
        pile = stacked * .0022
        shown = [n for n in range(count) if -.050 - .039 * n > foot + pile + .012]
        for n in shown + [-k - 1 for k in range(stacked)]:
            loose = n >= 0
            y = -.050 - .039 * n if loose else foot + .009 + .0022 * (-n - 1)
            lean = -.41 + .055 * r.standard_normal() if loose else .015 * r.standard_normal()
            roll = (.0035 * r.standard_normal() + (.010 if i == 0 and n > 2 else 0.)) if loose else .0008 * r.standard_normal()
            kinks = [(r.uniform(-.6, .6), r.uniform(.004, .016) * r.choice([-1., 1.]), r.uniform(.010, .030)) for _ in range(r.choice([0, 0, 1, 2], p=[.45, .2, .25, .1]))] if loose else []
            if loose and (i, n) in ((1, 4), (1, 5), (0, 2)): kinks.append(((-.42, .021, .028), (-.40, .015, .034), (.35, -.019, .022))[[(1, 4), (1, 5), (0, 2)].index((i, n))])
            ticks = np.linspace(-long * .5, long * .5, 9 if loose else 4)
            for k, _, w in kinks: ticks = np.concatenate([ticks, [k - 2 * w, k - w, k - .4 * w, k, k + .4 * w, k + w, k + 2 * w]])
            ticks = np.unique(np.clip(ticks, -long * .5, long * .5))
            droop = r.uniform(.0004, .0016) if loose else 0.

            def sag(a, z, kinks=kinks, droop=droop):
                out = -droop * np.cos(3 * pi * a / long)
                for k, d, w in kinks: out = out + d * np.exp(-abs((a - k) / w)**1.5) * np.clip(.25 + z / .050, 0, 1.2)
                return out
            m = cambered(long, .0495, .0042 if loose else .0012, ticks, sag=sag).turn('x', lean * 57.3).turn('z', roll * 57.3)
            if loose: m = m.move(0, 0, .0012 * r.standard_normal())
            m = m.move(r.uniform(-.003, .003) if loose else r.uniform(-.005, .005), y, 0 if loose else r.uniform(-.0016, .0016))
            add(WEST, 'sash', put(m), 'x', 'slat', tired, 1., True)
        rail = [(-.0270, foot - .0085), (.0270, foot - .0085, .0030), (.0270, foot + .0060, .0040), (-.0270, foot + .0060, .0040), (-.0270, foot - .0085)]
        add(WEST, 'sash', put(moulding(rail, -span * .5 + .0175, span * .5 - .0175, .0025, (), 'both', .005)), 'x', 'slat', .35, 1., True)
        # Ladder cords in front and behind, a rung under every slat, and the lift cord.
        for s in (-1, 0, 1):
            cx = s * span * .315
            for z in (-.0262, .0262):
                line = [(cx + .0012 * r.standard_normal(), t, z + (.0008 * r.standard_normal() if 0 < k < 7 else 0)) for k, t in enumerate(np.linspace(-.018, foot, 8))]
                add(WEST, 'sash', put(tube(line, .0011, n=5)), 'y', 'cord', .4)
            for n in shown:
                y = -.0535 - .039 * n
                add(WEST, 'sash', put(tube([(cx, y + .0105, -.0262), (cx, y - .0105, .0262)], .0006, n=4)), 'y', 'cord', .4)
        # Pull cords hang from the lock of the head rail and end in a wooden tassel.
        px = span * .423
        long_cord = [(px, -.018, .024), (px + .001, -.22, .029), (px - .002, -.52, .0285), (px + .001, -.86, .028)]
        add(WEST, 'sash', put(tube(long_cord, .0014, n=6)), 'y', 'cord', .5)
        short = [(px + .009, -.018, .024), (px + .0085, -.25, .0275), (px + .011, -.55, .029), (px + .0095, -.775, .028)]
        add(WEST, 'sash', put(tube(short, .0014, n=6)), 'y', 'cord', .5)
        for cx, y in ((px + .001, -.86), (px + .0095, -.775)):
            tassel = lathe([(0, -.040), (.0072, -.040, .001), (.0088, -.030), (.0070, -.012), (.0040, -.002), (0, .001)], 12, .0006)
            add(WEST, 'fir', put(tassel.move(cx, y, .028)), 'y', 0, .4)


# --- What lies about -------------------------------------------------------

def flat(outline, x, z, y, turn=0., tilt=0.):
    """A scrap no thicker than paper, seen from above."""
    q = np.asarray(outline, float)
    tri = fill(q)
    p = np.column_stack([q[:, 0], np.zeros(len(q)), -q[:, 1]])
    m = Mesh(p, np.tile([0., 1., 0.], (len(p), 1)), tri, .6)
    return m.turn('x', tilt).turn('y', turn).move(x, y, z)


def moth(x, y, z, turn, size=1., sprung=14.):
    """It came to the lamp and found the glass. The wings lie over the body like a
    roof, one of them sprung loose. Gives the mesh, and how pale each point is."""
    r = np.random.default_rng(round(turn))
    parts, pale = [], []

    def take(m, tone):
        parts.append(m)
        pale.append(np.broadcast_to(np.asarray(tone, float), len(m.p)))
    u, v = np.meshgrid(np.linspace(0, 1, 17), np.linspace(0, 1, 9), indexing='ij')
    rag = r.normal(0, .035, v.shape)
    curve = lambda a, b, c, t: a * (1 - t)**2 + 2 * b * t * (1 - t) + c * t**2
    for s in (-1, 1):
        inner = .0006 + .0004 * u, .0032 - .0132 * u
        front = curve(.0020, .0062, .0066, u), curve(.0046, .0010, -.0080, u)
        px, pz = inner[0] * (1 - v) + front[0] * v, inner[1] * (1 - v) + front[1] * v
        pz = pz - .0013 * np.sin(pi * v) * smooth(.6, 1., u)
        top, low = .0047 - .0019 * u, .0011 - .0005 * u
        py = low + (top - low) * (1 - v**1.8)
        if s < 0:
            # Swung out about its root and lifted a little, so that the hind wing shows.
            t = sprung * pi / 180
            px, pz = px * cos(t) - (pz - .003) * sin(t), px * sin(t) + (pz - .003) * cos(t) + .003
            py = py + .05 * px + .0004
        grid = np.stack([s * px, py, pz], -1)
        n = np.cross(np.gradient(grid, axis=0), np.gradient(grid, axis=1))
        n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-12)
        n = np.where(n[..., 1:2] < 0, -n, n)
        line = lambda at, wide, wave: np.exp(-((u + wave * np.sin(9. * v + s) + rag * .4 - at) / wide)**2)
        tone = .42 + rag - .30 * line(.27, .035, .03) + .20 * line(.34, .03, .03) - .34 * line(.64, .04, .05) + .30 * line(.71, .03, .05) - .22 * smooth(.86, .96, u) * (np.sin(30. * v) > 0)
        tone = tone + .26 * np.exp(-((u - .49) / .055)**2 - ((v - .60) / .12)**2) - .10 * smooth(.9, 1., v)
        m = strip(grid, n, np.ones(u.shape))
        take(m, tone.ravel())
        if s < 0:
            hind = np.array([(.0008, .0012), (.0040, -.0012), (.0076, -.0040), (.0074, -.0078), (.0046, -.0098), (.0014, -.0090)]) * (-1., 1.)
            take(Mesh(np.column_stack([hind[:, 0], .0016 + .06 * abs(hind[:, 0]), hind[:, 1]]), np.tile([0., 1., 0.], (6, 1)), [(0, k, k + 1) for k in range(1, 5)], .8), [.55, .66, .74, .50, .46, .60])
    fur = lathe([(0, .0002), (.0017, .0008), (.0026, .0030), (.0023, .0054), (.0012, .0068), (0, .0071)], 9, .0006, axis='z').move(0, .0029, 0)
    q = fur.p + r.normal(0, .00016, fur.p.shape)
    take(Mesh(q, fur.n + r.normal(0, .30, fur.n.shape), fur.t, fur.e, fur.uv, fur.tone), .40 + .16 * r.standard_normal(len(q)))
    head = lathe([(0, .0064), (.0011, .0070), (.0013, .0079), (.0006, .0087), (0, .0088)], 7, .0003, axis='z').move(0, .0024, 0)
    take(head, .12)
    for s in (-1, 1):
        take(tube([(s * .0007, .0030, .0084), (s * .0034, .0032, .0078), (s * .0062, .0017, .0046), (s * .0074, .0007, .0004)], .00015, n=4), .18)
        take(tube([(s * .0020, .0012, .0040), (s * .0056, .0026, .0058 + s * .0009), (s * .0086, .0003, .0062 + s * .0014)], .00020, n=4), .10)
    m = join(parts)
    m.n = m.n / np.maximum(np.linalg.norm(m.n, axis=1, keepdims=True), 1e-9)
    m = Mesh(m.p * size, m.n, m.t, m.e, m.uv, m.tone).turn('y', turn).move(x, y, z)
    return cut(m, 'x'), np.clip(np.concatenate(pale), 0, 1)


def facing(m, way):
    """Wind every triangle so that it is seen from the side its normals point to."""
    a, b, c = (m.p[m.t[:, k]] for k in range(3))
    n = np.cross(b - a, c - a)
    wrong = (n * m.n[m.t[:, 0]]).sum(1) * way < 0
    t = m.t.copy()
    t[wrong] = t[wrong][:, ::-1]
    return Mesh(m.p, m.n, t, m.e, m.uv, m.tone)


def litter():
    """Insects on the window boards. On the carpet what falls off a desk: staples,
    a paper clip, the dots from the hole punch, a rubber band."""
    r = np.random.default_rng(1114)
    for x, y, z, turn, size, sprung in ((-.335, .8081, -1.5905, 152, 1., 16.), (-3.512, .9161, .56, 40, .82, 41.)):
        mesh, pale = moth(x, y, z, turn, size, sprung)
        add(FLAT, 'sash', mesh, 'x', 'moth', lambda p: pale, .15)
    for x, y, z in ((-1.31, .8088, -1.607), (-1.255, .8088, -1.588), (.41, .8088, -1.611), (.93, .8088, -1.602), (-3.575, .9168, -.34), (-3.560, .9168, -.31), (-3.59, .9168, 1.21), (-3.566, .9168, 1.36)):
        fly = lathe([(0, -.0030), (.0010, -.0024), (.0015, -.0002), (.0012, .0018), (.0008, .0026), (0, .0034)], 6, .0003, axis='z').move(0, .0013, 0)
        add(FLAT, 'sash', fly.turn('y', r.uniform(0, 360)).move(x, y, z), 'x', 'moth', .10, 0.)
    spots = [(.62, .74), (.70, .86), (-.33, .80), (.24, 1.63), (.92, 1.31), (-.74, 1.10), (1.30, 1.92), (-.18, 2.02), (.47, 2.36)]
    for x, z in spots[:6]:
        a = r.uniform(0, 2 * pi)
        wide, leg = .0060, .0044
        path = [np.array(p) for p in ((-wide, .0006, leg), (-wide, .0008, 0.), (wide, .0010, 0.), (wide * 1.05, .0008, leg * r.uniform(.4, 1.)))]
        add(FLAT, 'steel', tube(path, .00034, n=4).turn('y', a * 57.3).move(x, .0024, z))
    for x, z, a in ((.83, 1.12, 34.), (-.52, .70, 118.)):
        clip = [(0, 0), (.0215, 0), (.0252, .0018), (.0252, .0056), (.0215, .0074), (-.0020, .0074), (-.0052, .0058), (-.0052, .0030), (-.0020, .0014), (.0170, .0014), (.0192, .0028), (.0192, .0048), (.0170, .0060), (.0030, .0060)]
        path = [np.array([u - .010, .0006 + .0010 * (k > 8), v - .0037]) for k, (u, v) in enumerate(clip)]
        add(FLAT, 'steel', tube(path, .00042, n=5).turn('y', a).move(x, .0024, z))
    for k in range(17):
        x, z = (1.02 + .17 * r.standard_normal(), 1.58 + .15 * r.standard_normal()) if k < 11 else (r.uniform(-.9, 1.4), r.uniform(.8, 2.6))
        dot = [(.0029 * cos(2 * pi * i / 10), .0029 * sin(2 * pi * i / 10)) for i in range(10)]
        add(FLAT, 'ivory', facing(flat(dot, x, z, .0034, 0., r.uniform(-9, 9)), 1))
    ring = [np.array([.021 * cos(t) * (1. + .25 * sin(2 * t + .4)), .0008, .015 * sin(t) * (1. + .3 * cos(3 * t))]) for t in np.linspace(0, 2 * pi, 27)]
    add(FLAT, 'khaki', tube(ring, .00062, n=5).turn('y', 63).move(-1.02, .0026, 1.82))


# --- Ceiling ---------------------------------------------------------------

def ceiling():
    """Mineral boards loose in steel tees. Damp has bowed them, each its own way."""
    r = np.random.default_rng(61122)
    sx, sz = STEP
    at = lambda i, j: (-3.7 + sx * (i + .5), -1.7 + sz * (j + .5))
    for i in range(12):
        for j in range(10):
            if (i, j) in TROFFERS or (i, j) in VENTS: continue
            x, z = at(i, j)
            wide, deep = sx - .009, sz - .009
            wet = {(1, 7): 1., (1, 8): .55, (2, 8): .35, (0, 7): .4, (5, 5): .35, (8, 2): .5, (6, 1): .3, (4, 8): .3, (9, 5): .3}.get((i, j), 0.)
            bow = r.uniform(.0003, .0022) + .0105 * wet * r.uniform(.8, 1.1)
            tilt = r.normal(0, .0016, 2)
            lift = 0.
            hang = (i, j) == (7, 7)
            # Near the tees the light falls off within a finger's breadth.
            u = np.array([-1., -.958, -.62, 0., .62, .958, 1.] if wet or hang else [-1., -.958, 0., .958, 1.])
            a, b = np.meshgrid(u, u, indexing='ij')
            y = H + .0014 - bow * (1 - a**2) * (1 - b**2) + tilt[0] * a + tilt[1] * b
            if hang: y = y - .0190 * smooth(-1., 1., a) * smooth(-.2, 1., b) - .004
            y = np.minimum(y, H + .0065) if not hang else y
            px, pz = x + a * wide * .5, z + b * deep * .5
            grid = np.stack([px, y, pz], -1)
            if (i, j) in ((5, 7), (8, 4)):
                # A corner went when somebody pushed the board up with a ladder.
                broken(r, x, z, wide, deep, -1 if (i, j) == (5, 7) else 1, bow)
                continue
            h = 1e-3
            n = np.cross(np.gradient(grid, axis=1), np.gradient(grid, axis=0))
            n /= np.linalg.norm(n, axis=-1, keepdims=True)
            n = np.where(n[..., 1:2] > 0, -n, n)
            e = np.ones(a.shape)
            e[[0, -1]] = 0; e[:, [0, -1]] = 0
            m = strip(grid, n, e)
            board(m, x, z, i, j, r, wet)
            rim(grid, i, j, wet)
    tees(r)
    diffusers()


def board(mesh, x, z, i, j, r, wet):
    """Every board is cut from another part of the sheet, and half of them are turned."""
    turn = 1 if (i * 7 + j * 3) % 2 else -1
    cu, cv = ((i * 5 + j * 2) % 4) * .30835, ((i + j * 3) % 4) * .285
    mesh.uv = np.stack([turn * (mesh.p[:, 0] - x) + cu + .15 + .31 * hash01(i, j, 1), turn * (mesh.p[:, 2] - z) + cv + .14 + .29 * hash01(i, j, 2)], 1)
    pieces.append(('fibre', mesh, 0. if turn > 0 else 1., hash01(i, j, 3), np.full(len(mesh.p), wet), np.zeros(len(mesh.p))))


def rim(grid, i, j, wet):
    """The sawn edge of a board, 15 mm of raw fibre that shows where it hangs."""
    for line in (grid[0], grid[-1], grid[:, 0], grid[:, -1]):
        mid = grid.reshape(-1, 3).mean(0)
        out = line.mean(0) - mid
        out[1] = 0
        out /= np.linalg.norm(out)
        rows = np.stack([line, line + [0, .015, 0]])
        m = strip(rows, np.broadcast_to(out, rows.shape), .5)
        m.uv = np.stack([rows[..., 0].ravel() + rows[..., 2].ravel(), rows[..., 1].ravel()], 1)
        pieces.append(('fibre', m, 0., hash01(i, j, 3), np.full(len(m.p), wet), np.ones(len(m.p))))


def broken(r, x, z, wide, deep, s, bow):
    """A board without one corner. The break is ragged and shows the core."""
    a, b = wide * .5, deep * .5
    t = np.linspace(0, 1, 11)
    line = np.stack([a - .165 * (1 - t), b - .125 * t], 1)
    line[1:-1] += r.normal(0, .0045, (9, 2))
    face = np.concatenate([[(-a, -b), (a, -b)], line[::-1], [(-a, b)]])
    face = face * (s, 1.)
    if s < 0: face = face[::-1]
    y = lambda p: H + .0014 - bow * (1 - (p[:, 0] / a)**2) * (1 - (p[:, 1] / b)**2)
    tri = fill(face)
    p = np.stack([face[:, 0] + x, y(face), face[:, 1] + z], 1)
    m = Mesh(p, np.tile([0., -1., 0.], (len(p), 1)), tri, .6)
    m.open = .86		# All its points lie on the rim, and the rim is not the board.
    board(m, x, z, 5, 7 if s < 0 else 4, r, 0.)
    edge = line * (s, 1.)
    q = np.stack([edge[:, 0] + x, y(edge), edge[:, 1] + z], 1)
    back = q + np.stack([-s * r.uniform(.001, .007, 11), np.full(11, .0150), -r.uniform(.001, .007, 11)], 1)
    rows = np.stack([q, back])
    n = np.broadcast_to(np.array([s * .7, -.35, .6]) / np.linalg.norm([.7, .35, .6]), rows.shape)
    m = strip(rows, n, .5)
    m.uv = np.stack([rows[..., 0].ravel() + rows[..., 2].ravel(), rows[..., 1].ravel()], 1)
    pieces.append(('fibre', m, 0., .5, np.zeros(len(m.p)), np.ones(len(m.p))))


def tees(r):
    """Main runners every 61 cm, cross tees between them, an angle along the walls."""
    sx, sz = STEP
    gone = {(6, 4), (2, 7), (9, 7), (2, 1)}		# No tee crosses a troffer.
    y0, half = H - .0026, .0121
    leak = np.array([-2.80, 2.62])

    def rusty(p):
        far = np.hypot(p[:, 0] - leak[0], p[:, 2] - leak[1])
        return np.clip(.16 + .84 * np.exp(-(far / .75)**2) + .25 * smooth(3.2, 3.7, np.maximum(abs(p[:, 0]), abs(p[:, 2] - 1.15) + .85)), 0, 1)

    def bar(x0, z0, x1, z1, seed):
        along = 'x' if abs(x1 - x0) > abs(z1 - z0) else 'z'
        long = max(abs(x1 - x0), abs(z1 - z0))
        g = [(-half, .0026), (-half, 0, .0006), (half, 0, .0006), (half, .0026)]
        n = max(1, int(long / .34))
        m = moulding([(a, b, *c) for a, b, *c in g], -long / 2, long / 2, .0006, np.linspace(-long / 2, long / 2, n + 1)[1:-1], '', .004)
        # The face looks down: the section is (across, height).
        f = lumps(seed, .8)
        p = m.p.copy()
        p[:, 1] += .0007 * f(p)
        # The sheet is rolled over at its edges. They are finer than a pixel, and shaded as walls of
        # their own they would break into dots.
        n = np.where(abs(m.n[:, 1:2]) < .8, m.n * .35 + [0., -1., 0.], m.n)
        m = Mesh(p, n / np.linalg.norm(n, axis=1, keepdims=True), m.t, m.e, m.uv, m.tone)
        if along == 'z': m = m.turn('y', 90)
        add(FLAT, 'sash', m.move((x0 + x1) / 2, y0, (z0 + z1) / 2), along, 'tee', rusty, 0., True)
        pieces[-1][1].least = .5
    for i in range(1, 12):
        cuts = [j for j in range(10) if (i - 1, j) in gone]
        z = -1.7
        for j in cuts + [None]:
            end = 4. if j is None else -1.7 + sz * j + half
            bar(-3.7 + sx * i, z, -3.7 + sx * i, end, i)
            if j is not None: z = -1.7 + sz * (j + 1) - half
    for j in range(1, 10):
        for i in range(12): bar(-3.7 + sx * i + half, -1.7 + sz * j, -3.7 + sx * (i + 1) - half, -1.7 + sz * j, 20 + i * 11 + j)


def diffusers():
    """Two registers of three steel cones each, square, one inside the other."""
    sx, sz = STEP
    for i, j in VENTS:
        x, z = -3.7 + sx * (i + .5), -1.7 + sz * (j + .5)
        for k, (a, drop) in enumerate(((1., .010), (.66, .020), (.34, .026))):
            w, d = sx * .5 * a - .012, sz * .5 * a - .012
            line = [(w, -d), (w, d), (-w, d), (-w, -d), (w, -d)]
            cone = [(-.070, .030), (-.0350, .004), (-.0040, -drop * .45, .001), (0., -drop * .45, .001), (0., -drop * .45 + .006)] if a < 1. else \
                [(-.050, .030), (-.0320, .004), (-.0040, -.0050, .001), (.0060, -.0050, .001), (.0060, .0030)]
            for m, along in framed([(p, -h, *c) for p, h, *c in cone], line, .0012, 1, .004, 2):
                p = np.stack([m.p[:, 0], -m.p[:, 2], m.p[:, 1]], 1)
                n = np.stack([m.n[:, 0], -m.n[:, 2], m.n[:, 1]], 1)
                q = Mesh(p, n, m.t, m.e, m.uv, m.tone).move(x, H - .0030, z)
                add(FLAT, 'sash', q, {'x': 'x', 'y': 'z'}[along], 'tee', .3, 0., True)
        add(FLAT, 'sash', box(sx * .34 - .070, .0010, sz * .34 - .070, .0004).move(x, H - .0030 + .004 - .0005, z), 'x', 'tee', .3)


# --- Shelter and export ----------------------------------------------------

def shelter(rays=128, reach=.13):
    """Share of the near surroundings each point can see, among everything it stands by."""
    import drjit as dr
    import mitsuba as mi
    mi.set_variant('llvm_ad_rgb')
    (x0, y0, z0), (x1, y1, z1) = LOW, HIGH
    chase, half, deep = CHASE
    slab = lambda a, b: box(*(np.subtract(b, a)), .0005).move(*(np.add(a, b) / 2))
    walls = [slab((x0 - .1, -.1, z0 - .2), (x1 + .1, 0., 4.8)), slab((x0, y1 + .05, z0), (x1, y1 + .1, 4.8)),
             slab((x1, 0, z0), (x1 + .1, y1, z1)), slab((chase - half, 0, z0), (chase + half, y1, z0 + deep)),
             slab((.89, 0, 4.), (x1, y1, 4.1)), slab((x0, 0, 4.), (-.89, y1, 4.1)), slab((-.89, 2.31, 4.), (.89, y1, 4.1)),
             slab((.89, 0, 4.1), (.95, y1, 4.8)), slab((-.95, 0, 4.1), (-.89, y1, 4.8)),
             slab((x0, 0, z0 - .1), (x1, SILL, z0)), slab((x0, LINTEL, z0 - .1), (x1, y1, z0)), slab((x0, 0, z0 - .1), (POSTS[0], y1, z0)), slab((POSTS[3], 0, z0 - .1), (x1, y1, z0)),
             slab((x0 - .1, 0, z0), (x0, .93, z1)), slab((x0 - .1, 2.45, z0), (x0, y1, z1)), slab((x0 - .1, 0, z0), (x0, y1, -1.27)), slab((x0 - .1, 0, 1.75), (x0, y1, z1)),
             # The panes. From here the night outside is as good as a wall.
             slab((POSTS[0], SILL, z0 - .02), (POSTS[3], LINTEL, z0 - .001)), slab((x0 - .02, .93, -1.27), (x0 - .001, 2.45, 1.75))]
    meshes = [m for _, m, *_ in pieces]
    P, T, base = [], [], 0
    for m in meshes + walls:
        P.append(m.p); T.append(m.t + base); base += len(m.p)
    P, T = np.concatenate(P), np.concatenate(T)
    mesh = mi.Mesh('set', len(P), len(T))
    params = mi.traverse(mesh)
    params['vertex_positions'] = P.astype('f4').ravel()
    params['faces'] = T.astype('u4').ravel()
    params.update()
    scene = mi.load_dict({'type': 'scene', 'set': mesh})
    rng = np.random.default_rng(9)
    u, v = rng.random((2, rays))
    u = (np.arange(rays) + u) / rays
    v = (np.arange(rays) * .6180339887 + v * .2) % 1
    local = np.stack([np.sqrt(u) * np.cos(2 * pi * v), np.sqrt(u) * np.sin(2 * pi * v), np.sqrt(1 - u)], 1)
    points, normals = np.concatenate([m.p for m in meshes]), np.concatenate([m.n for m in meshes])
    side = np.where(abs(normals[:, 1:2]) < .9, [[0., 1., 0.]], [[1., 0., 0.]])
    tx = np.cross(side, normals)
    tx /= np.maximum(np.linalg.norm(tx, axis=1, keepdims=True), 1e-9)
    ty = np.cross(normals, tx)
    seen = np.zeros(len(points))
    block = 20000
    for s in range(0, len(points), block):
        o = points[s:s + block] + normals[s:s + block] * .0009
        spin = rng.random(len(o)) * 2 * pi
        c, k = np.cos(spin)[:, None], np.sin(spin)[:, None]
        lx, ly = local[None, :, 0] * c - local[None, :, 1] * k, local[None, :, 0] * k + local[None, :, 1] * c
        d = lx[..., None] * tx[s:s + block, None] + ly[..., None] * ty[s:s + block, None] + local[None, :, 2, None] * normals[s:s + block, None]
        o = np.repeat(o[:, None], rays, 1).reshape(-1, 3)
        d = d.reshape(-1, 3)
        hit = scene.ray_intersect_preliminary(mi.Ray3f(mi.Point3f(o.T.astype('f4')), mi.Vector3f(d.T.astype('f4'))))
        t = np.array(dr.select(hit.is_valid(), hit.t, 1e6)).reshape(-1, rays)
        seen[s:s + block] = np.clip(t / reach, 0, 1).mean(1)
    start = 0
    for m in meshes:
        a = seen[start:start + len(m.p)]
        start += len(m.p)
        # Light also creeps round corners, so nothing goes fully dark.
        least = getattr(m, 'least', .06)
        m.tone = m.tone * np.clip(least + (1.03 - least) * a, 0, 1)[:, None] if not hasattr(m, 'open') else np.full_like(m.tone, m.open)


def export():
    nodes, meshes, accessors, views, blob = [], [], [], [], bytearray()

    def put(data, kind, component, target, extra=None):
        while len(blob) % 4: blob.append(0)
        views.append({'buffer': 0, 'byteOffset': len(blob), 'byteLength': data.nbytes, 'target': target})
        blob.extend(data.tobytes())
        accessors.append({'bufferView': len(views) - 1, 'componentType': component, 'count': len(data), 'type': kind, **(extra or {})})
        return len(accessors) - 1
    total = 0
    for stock in dict.fromkeys(p[0] for p in pieces):
        group = [p for p in pieces if p[0] == stock]
        m = join([p[1] for p in group])
        total += len(m.t)
        p = m.p.astype('<f4')
        flat = lambda k: np.concatenate([np.broadcast_to(np.asarray(g[k], float), len(g[1].p)) for g in group])
        colour = np.clip(np.column_stack([m.tone[:, 0], m.e, flat(2), flat(4)]) * 255 + .5, 0, 255).astype('u1')
        attributes = {'POSITION': put(p, 'VEC3', 5126, 34962, {'min': p.min(0).tolist(), 'max': p.max(0).tolist()}),
                      'NORMAL': put(m.n.astype('<f4'), 'VEC3', 5126, 34962),
                      'COLOR_0': put(colour, 'VEC4', 5121, 34962, {'normalized': True}),
                      'TEXCOORD_0': put(m.uv.astype('<f4'), 'VEC2', 5126, 34962),
                      'TEXCOORD_1': put(np.column_stack([flat(3), flat(5)]).astype('<f4'), 'VEC2', 5126, 34962)}
        index = put(m.t.astype('<u4').ravel(), 'SCALAR', 5125, 34963)
        meshes.append({'name': f'shell__{stock}', 'primitives': [{'attributes': attributes, 'indices': index}]})
        nodes.append({'name': f'shell__{stock}', 'mesh': len(meshes) - 1})
        print(f'{stock:10s} {len(m.t):6d} triangles {len(p):6d} points')
    while len(blob) % 4: blob.append(0)
    head = json.dumps({'asset': {'version': '2.0', 'generator': 'tools/station/room_shell.py'}, 'scene': 0, 'scenes': [{'nodes': list(range(len(nodes)))}],
                       'nodes': nodes, 'meshes': meshes, 'accessors': accessors, 'bufferViews': views, 'buffers': [{'byteLength': len(blob)}]}, separators=(',', ':')).encode()
    head += b' ' * (-len(head) % 4)
    OUT.write_bytes(struct.pack('<III', 0x46546C67, 2, 28 + len(head) + len(blob)) + struct.pack('<II', len(head), 0x4E4F534A) + head + struct.pack('<II', len(blob), 0x004E4942) + bytes(blob))
    print(f'{OUT.relative_to(ROOT)}  {total} triangles  {OUT.stat().st_size} bytes')


if __name__ == '__main__':
    for make in (joinery, doorway, windows, blinds, litter, marks, ceiling): make()
    shelter()
    export()
