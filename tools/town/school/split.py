#!/usr/bin/env python3
"""What the fire axe needs and leaves in the school (docs/town/HELD.md): its case, and the third
little door after one, two and three blows.

	/tmp/venv/bin/python tools/town/school/split.py      about 20 s. Needs pymeshlab beside the rest

Writes game/town/school/axe.glb and axe_case.webp, the painted face of the case. place.gd loads
them only for somebody who can have the axe at all. The door is cut out of the full board, at a
grid of 2.5 mm: wedges for the blade, cracks and missing veneer along the grain. What was the painted
face keeps the sheet of cupboard.py, everything else is new wood.
"""
from math import pi, sin, cos
import sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd
import things
from things import Fixture, GRAY, STEEL, CREAM, ROOT, box, lathe, tube, curve, screw, sheet, shop
from hall_shapes import Mesh, join, plate

WIDE, HIGH, THICK, FOOT = 1.16, .90, .019, .035
RED, PALE = (.30, .045, .032), (.86, .74, .55)

# The door. ---------------------------------------------------------------------

def line(rng, n, soft):
    x = nd.gaussian_filter1d(rng.standard_normal(n+200), soft)[100:-100]; return x/x.std()

def cut(f, U, Y, X, at, turn, long, wide, deep, seed):
    """A blade has gone in: a wedge that gets narrower with the depth. The fibres lie across it and tear unevenly."""
    r = np.random.default_rng(seed); a = turn*pi/180; ny = Y.shape[0]
    tear = np.repeat(r.standard_normal(ny//2+1), 2)[:ny]*.0022+line(r, ny, 2.)*.0014
    s = (U-at[0])*cos(a)+(Y-at[1])*sin(a); t = -(U-at[0])*sin(a)+(Y-at[1])*cos(a)+tear[:, None, None]*sin(a)
    w = wide*np.sqrt(np.clip(1-(s/long)**2, 0, 1))*(1-(THICK-X)/deep); w = np.where(np.abs(s) < long, w, -.004)
    return np.maximum(f, -(np.abs(t)-w)*.8)

def crack(f, U, Y, X, y, a, b, wide, seed):
    """Along the grain, from a to b, and a little lower on the back."""
    r = np.random.default_rng(seed); nu = U.shape[1]; way = line(r, nu, 34)*.0050+line(r, nu, 5)*.0010
    mid = y+way[None, :, None]+(X-THICK)*.35; share = np.clip((U-a)/(.45*(b-a)), 0, 1)*np.clip((b-U)/(.45*(b-a)), 0, 1)
    return np.maximum(f, -(np.abs(Y-mid)-(wide*np.sqrt(share)-.0004)))

def veneer(f, U, Y, X, at, long, high, deep, seed, back=False):
    """A sheet has come off with the splinters, every fibre with an end of its own."""
    r = np.random.default_rng(seed); ny = Y.shape[0]
    n = lambda: np.repeat(r.uniform(.45, 1.1, ny//2+1), 2)[:ny]*.6+.4*np.clip(.8+.25*line(r, ny, 5.), .3, 1.3)
    k = np.sqrt(np.clip(1-((Y-at[1])/high)**2, 0, 1)); lo, hi = at[0]-long*k*n()[:, None, None], at[0]+long*k*n()[:, None, None]
    inside = np.minimum(U-lo, hi-U)*.35; inside = np.where(k > 0, inside, -.01); depth = (X if back else THICK-X)
    return np.maximum(f, np.minimum(inside, deep-depth))

def splinter(r, at, way, long, wide):
    p = np.array(at); way = np.array(way)/np.linalg.norm(way); mid = p+way*long*.55+r.normal(0, .0016, 3)
    return tube([tuple(p-way*.006), tuple(mid), tuple(p+way*long)], wide, wide*.12, 4).shade(np.array(PALE)*r.uniform(.72, 1.05))

def door(stage):
    from skimage.measure import marching_cubes
    import pymeshlab
    du, dx, pad = .0025, .0019, 2; nu, ny, nx = int(WIDE/du)+1+2*pad, int(HIGH/du)+1+2*pad, int(round(THICK/dx))+1+2*pad
    y, u, x = [(np.arange(n)-pad)*d for n, d in ((ny, du), (nu, du), (nx, dx))]; Y, U, X = y[:, None, None]+FOOT, u[None, :, None], x[None, None, :]
    Y, U, X = np.broadcast_arrays(Y, U, X)
    f = np.maximum.reduce([-U, U-WIDE, FOOT-Y, Y-FOOT-HIGH, -X, X-THICK]).astype(float)
    first, second, third = (.655, .600), (.560, .520), (.615, .535)
    f = veneer(f, U, Y, X, first, .085, .032, .0022, 1); f = cut(f, U, Y, X, first, 66, .080, .0095, .016, 2); f = crack(f, U, Y, X, .592, .42, .95, .0011, 3)
    if stage > 1:
        f = veneer(f, U, Y, X, second, .150, .050, .0026, 4); f = veneer(f, U, Y, X, second, .19, .075, .0050, 5, True)
        f = cut(f, U, Y, X, second, 72, .105, .0150, .060, 6); f = crack(f, U, Y, X, .515, .12, 1.08, .0026, 7); f = crack(f, U, Y, X, .592, .30, 1.05, .0017, 3)
    if stage > 2:
        f = veneer(f, U, Y, X, third, .230, .085, .0036, 8); f = veneer(f, U, Y, X, third, .30, .12, .0070, 9, True)
        f = cut(f, U, Y, X, third, 80, .120, .055, .20, 10); f = cut(f, U, Y, X, (.70, .56), 58, .10, .020, .08, 11)
        f = crack(f, U, Y, X, .515, -.2, 1.40, .0042, 7); f = crack(f, U, Y, X, .40, .30, .92, .0016, 12)
    v, t, _, _ = marching_cubes(f, 0., spacing=(du, du, dx)); p = np.column_stack([v[:, 2]-pad*dx, v[:, 0]-pad*du+FOOT, -(v[:, 1]-pad*du)])
    ms = pymeshlab.MeshSet(); ms.add_mesh(pymeshlab.Mesh(p*[5., 1., 1.], t))		# Veneer is thin: five times as thick its edges survive.
    ms.meshing_merge_close_vertices(threshold=pymeshlab.PureValue(1e-6))
    ms.meshing_decimation_quadric_edge_collapse(targetfacenum=[0, 1500, 1900, 3300][stage], qualitythr=.05, planarquadric=True, planarweight=.0001, preservenormal=True, optimalplacement=True)
    p, t = ms.current_mesh().vertex_matrix()/[5., 1., 1.], ms.current_mesh().face_matrix()
    # What dropped off the board in one piece lies in the water.
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]]]); _, part = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (len(p), len(p))), False)
    size = np.bincount(part[t[:, 0]]); t = t[size[part[t[:, 0]]] > 60]
    a, b, c = p[t[:, 0]], p[t[:, 1]], p[t[:, 2]]; n = np.cross(b-a, c-a); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12); m = (a+b+c)/3
    if ((n*(m-[THICK/2, 0, 0]))[np.abs(m[:, 0]-THICK) < .0005][:, 0]).sum() < 0: n = -n
    near = lambda v, w: np.abs(v-w) < .0009
    face = near(m[:, 0], THICK) & (n[:, 0] > .97) | near(m[:, 0], 0) & (n[:, 0] < -.97) | (near(m[:, 1], FOOT) | near(m[:, 1], FOOT+HIGH)) & (np.abs(n[:, 1]) > .9) | (near(m[:, 2], 0) | near(m[:, 2], -WIDE)) & (np.abs(n[:, 2]) > .9)
    flat = lambda k: Mesh(np.stack([a[k], b[k], c[k]], 1).reshape(-1, 3), np.repeat(n[k], 3, 0), np.arange(k.sum()*3))
    d = Fixture(f"split_{stage}"); d.add("coat", flat(face))
    r = np.random.default_rng(50+stage); wood = flat(~face); g = np.random.default_rng(3).uniform(.74, 1.08, 400)
    wood = wood.shade(lambda q: (np.array(PALE)*g[(q[:, 1]*330).astype(int) % 400][:, None])*np.where(q[:, :1] > THICK-.006, .92, 1.06)); d.add("split", wood)
    many = [0, 9, 17, 22][stage]
    for i in range(many):
        c_, long, wide = [(first, .07, .008), (second, .09, .013), (third, .10, .045)][min(stage-1, i % stage)]; k = r.uniform(-.9, .9)*long; s = r.choice([-1, 1]); w = wide*(1-(k/long)**2)**.5
        y_ = c_[1]+k*.93; u_ = c_[0]+k*.35+s*w
        out = 1 if stage < 3 or i % 3 else -1		# Struck in from the front, broken out at the back.
        d.add("split", splinter(r, (THICK-.003 if out > 0 else .003, y_, -u_), (out*r.uniform(.25, .9), r.normal(0, .12), s*r.uniform(.5, 1.)), r.uniform(.016, .050), r.uniform(.0011, .0024)))
    d.add("paint", lathe([(.0, .03), (.014, .028), (.017, .018), (.009, .006), (.012, 0)], 16, axis="x").move(.019, .56, -WIDE+.06).shade(CREAM))
    for y_ in (.14, .80):
        leaf = [box(.002, .058, .03, .0006).move(.020, y_, -.016).shade(STEEL)]
        if stage < 3: leaf.append(lathe([(0, -.03), (.005, -.03), (.005, .03), (0, .03)], 10).move(.021, y_, .002).shade(STEEL))
        d.add("metal", *leaf)

def slivers():
    """Six pieces that swim, each at its own origin, and what stays on the post of the frame: two hinge leaves with their screws torn."""
    r = np.random.default_rng(90)
    for i in range(6):
        long, wide = r.uniform(.05, .17), r.uniform(.005, .016); pts = [(-long/2, 0), (-long*.2, -wide/2), (long*.35, -wide*.4), (long/2, wide*.1), (long*.1, wide/2), (-long*.4, wide*.3)]
        Fixture(f"sliver_{i}").add("split", plate([(float(a), float(b)) for a, b in pts], .0035).turn("x", -90).shade(np.array(PALE)*r.uniform(.7, .95)))
    f = Fixture("torn")
    for y in (.14, .80): f.add("metal", lathe([(0, -.03), (.005, -.03), (.005, .03), (0, .03)], 10).move(.002, y, .002).shade(STEEL), box(.002, .05, .022, .0006).turn("y", 38).move(.008, y, -.006).shade(STEEL))

# The case. ---------------------------------------------------------------------

W, H, D, HEAD, RIM = .36, 1.0, .135, .175, .032		# Metres. HEAD is the band with the words.
PX, PY = 768, 2048
HOLE = (-W/2+RIM, W/2-RIM, -H/2+RIM, H/2-HEAD)

def noise(s, seed, shape=(PY, PX)):
    x = nd.gaussian_filter(np.random.default_rng(seed).standard_normal(shape), s, mode="wrap"); return x/x.std()

def front():
    """The face of the case as forty years, wet coats and mop handles have left it."""
    import prints
    y, x = np.mgrid[0:PY, 0:PX]; X, Y = (x+.5)/PX*W-W/2, H/2-(y+.5)/PY*H
    a = np.ones((PY, PX, 3))*RED*(1+.07*noise(60, 1)+.035*noise(1.2, 2)+.05*nd.gaussian_filter1d(noise(1.4, 3), 60, axis=0)*3)[..., None]
    a *= 1+(.16*np.clip(noise(90, 4), 0, 2))[..., None]*np.array([1., 1.7, 1.5])		# Faded where the sun of the hall door got to it.
    im = Image.new("L", (PX, PY)); from PIL import ImageDraw; d = ImageDraw.Draw(im); big, small = prints.font("bold", 196), prints.font("bold", 62)
    d.text((PX/2, 132), "FIRE AXE", font=big, fill=255, anchor="mm"); d.text((PX/2, 282), "BREAK GLASS IN CASE OF FIRE", font=small, fill=255, anchor="mm")
    text = nd.gaussian_filter(np.asarray(im)/255., .9)*np.clip(1.08-.55*np.clip(noise(3., 5)+.9*noise(22, 6)-1.55, 0, 1.4), 0, 1)
    a = a*(1-text[..., None]*.95)+np.array((.74, .69, .56))*text[..., None]*.95
    inner = np.maximum(np.maximum(HOLE[0]-X, X-HOLE[1]), np.maximum(HOLE[2]-Y, Y-HOLE[3])); outer = np.minimum(np.minimum(X+W/2, W/2-X), np.minimum(Y+H/2, H/2-Y)); edge = np.minimum(np.abs(inner), outer)
    n = .5+.17*(.7*noise(9, 7)+.5*noise(3, 8)); worn = -.02+.55*np.exp(-edge/.0022)+.16*np.exp(-edge/.012)+.30*np.exp(-np.hypot(X-HOLE[1]-.012, Y-.08)/.035)+.20*np.exp(-np.hypot(X-.09, Y+H/2)/.05)
    gone = np.clip((n-1+worn)/.03+.5, 0, 1); bare = np.clip((n-1+worn-.07)/.03+.5, 0, 1); rust = np.array((.145, .062, .030))*(1+.35*noise(2.2, 9))[..., None]
    a = a*(1-gone[..., None])+np.array((.30, .285, .25))*gone[..., None]; a = a*(1-bare[..., None])+rust*bare[..., None]
    a *= (1-.45*np.clip(nd.gaussian_filter(gone, 2.4)-gone, 0, 1))[..., None]
    # Water has stood on the lower edge of the hole and run from the screws.
    for sx, sy, long in ((-.166, .484, .10), (.166, .484, .16), (-.166, -.484, .02), (.166, -.484, .02), (-.150, HOLE[2], .03), (.06, HOLE[2], .03), (.155, .08, .09)):
        run = np.exp(-((X-sx-.0012*noise(30, 11)[:, :1])/.0028)**2)*np.clip((sy-Y)/.004, 0, 1)*np.exp(-np.clip(sy-Y, 0, 9)/long); a = a*(1-.65*run[..., None])+np.array((.13, .055, .024))*.65*run[..., None]
    r = np.random.default_rng(12); im = Image.new("L", (PX, PY)); d = ImageDraw.Draw(im)
    for _ in range(46):
        px, py, w = r.uniform(0, PX), r.uniform(0, PY), r.normal(0, .5); l = r.exponential(60)+10; d.line([(px, py), (px+l*cos(w), py+l*sin(w))], fill=int(r.uniform(50, 170)), width=int(r.integers(1, 3)))
    m = np.asarray(im)[..., None]/255.; a = a*(1-m*.5)+np.array((.42, .25, .20))*m*.5
    dirt = np.clip(.10+.10*noise(120, 13)+.25*np.exp(-(Y+H/2)/.10)+.25*np.exp(-np.abs(inner)/.006), 0, .6); a = a*(1-dirt[..., None]*.6)+np.array((.060, .050, .036))*dirt[..., None]*.6
    Image.fromarray((np.clip(a, 0, 1)*255+.5).astype("u1")).save(ROOT/"game/town/school/axe_case.webp", quality=92, method=4)

def case():
    """Looks towards +Z, its back on the wall, the middle of its face at the origin. Red inside as well, but duller."""
    f = Fixture("axe_case"); c, i = np.array(RED)*1.35, np.array(RED)*.95; t = .0016
    f.add("back", box(W, H, t, .0004).move(0, 0, .001).shade(i), *[box(t, H, D, .0004).move(s*(W/2-t/2), 0, D/2).shade(c) for s in (-1, 1)], *[box(W, t, D, .0004).move(0, s*(H/2-t/2), D/2).shade(c) for s in (-1, 1)])
    # A door of folded sheet, let in by a hair.
    x0, x1, y0, y1 = HOLE; e = .0012
    strips = [(-W/2+e, W/2-e, y1, H/2-e), (-W/2+e, W/2-e, -H/2+e, y0), (-W/2+e, x0, y0, y1), (x1, W/2-e, y0, y1)]
    for a, b, lo, hi in strips:
        uv = ((a+W/2)/W, (H/2-hi)/H, (b-a)/W, (hi-lo)/H); f.add("case", sheet(lambda u, v: (a+(b-a)*u, lo+(hi-lo)*v, D+.0055), 1, 1, uv, back=False))
    f.add("paint", *[box(.0014, y1-y0, .014, .0003).move(x+s*.0007, (y0+y1)/2, D-.0015).shade(c) for x, s in ((x0, -1), (x1, 1))], *[box(x1-x0, .0014, .014, .0003).move(0, y+s*.0007, D-.0015).shade(c) for y, s in ((y0, -1), (y1, 1))],
          *[box(.0014, H-2*e, .006, .0003).move(s*(W/2-e-.0007), 0, D+.0026).shade(c) for s in (-1, 1)], *[box(W-2*e, .0014, .006, .0003).move(0, s*(H/2-e-.0007), D+.0026).shade(c) for s in (-1, 1)])
    f.add("rubber", *[box(.004, y1-y0, .003, .0006).move(x, (y0+y1)/2, D-.003).shade((.05, .048, .042)) for x in (x0+.002, x1-.002)], *[box(x1-x0, .004, .003, .0006).move(0, y, D-.003).shade((.05, .048, .042)) for y in (y0+.002, y1-.002)])
    for sx in (-1, 1):
        for sy in (-1, 1): f.add("metal", join(screw(.0052, 30*sx+20*sy)).move(sx*.166, sy*.484, D+.0055).shade((.33, .29, .24)))
    for y in (-.34, .30): f.add("metal", lathe([(0, -.035), (.0055, -.035), (.0055, .035), (0, .035)], 12).move(-W/2-.002, y, D-.004).shade((.36, .30, .25)))
    f.add("metal", lathe([(0, 0), (.0125, 0), (.0125, .004), (.010, .007), (0, .007)], 18, axis="z").move(HOLE[1]+.014, .08, D+.0055).shade(STEEL), box(.0016, .009, .0012, .0002).move(HOLE[1]+.014, .08, D+.0127).shade((.03, .03, .03)))
    # What it hangs in: a fork under the head, a spring clip round the handle.
    for s in (-1, 1): f.add("metal", tube(curve([(s*.030, .255, .002), (s*.030, .250, .080), (s*.030, .272, .100)], 3), .0042, n=5, caps=True).shade((.42, .40, .36)))
    f.add("metal", tube(curve([(-.030, -.235, .040), (-.024, -.235, .078), (-.016, -.235, .060), (-.018, -.235, .012), (.018, -.235, .012), (.016, -.235, .060), (.024, -.235, .078), (.030, -.235, .040)], 2), .0024, n=4).shade((.42, .40, .36)))
    # A ring under it for the chain.
    f.add("metal", tube([(.105+.009*cos(q), -H/2-.008+.009*sin(q), D-.03) for q in np.linspace(0, 2*pi, 9)], .0018, n=4).shade((.40, .38, .34)))
    # The little hammer, down along its chain. Origin: the ring.
    h = Fixture("axe_hammer"); link = lambda y, turn: tube([(.0042*cos(q), .0072*sin(q), 0) for q in np.linspace(0, 2*pi, 7)], .0012, n=3).turn("y", turn).move(0, y, 0).shade((.44, .42, .38))
    many = 14; h.add("metal", *[link(-.010-k*.0112, 90*(k % 2)) for k in range(many)]); y = -.010-many*.0112
    h.add("metal", tube([(0, y, 0), (0, y-.115, 0)], .0036, .0032, 8, caps=True).shade((.40, .37, .33)), lathe([(0, -.030), (.0040, -.030), (.0062, -.022), (.0062, .012), (.0095, .016), (.0095, .028), (0, .029)], 14, axis="x").move(0, y-.118, 0).shade((.36, .33, .30)))
    h.add("paint", lathe([(0, -.004), (.0068, -.004), (.0076, .020), (.0064, .052), (0, .052)], 12).move(0, y-.056, 0).shade((.20, .03, .024)))

def broken(f, points, move=lambda m: m):
    """A piece of the pane: what one looks through, and the edges, in which all the light of a pane is."""
    q = np.array(points); r = np.random.default_rng(int(abs(q.sum())*1e6) % 9999); own = np.random.default_rng(int(abs(q).sum()*1e6) % 9973).uniform(.02, .98, 3)
    # Its colour is no colour: which way it hangs askew, and how dusty it is (pane.gdshader).
    f.add("shard", move(plate(points, .003)).shade(own))
    for i in range(len(q)):
        u, v = q[i], q[(i+1) % len(q)]
        if np.linalg.norm(v-u) < .004: continue
        f.add("rim", move(tube([(*u, .0015), (*v, .0015)], r.uniform(.0005, .0012), r.uniform(.0005, .0012), 3)).shade(np.ones(3)*r.uniform(.25, 1.)))

def panes():
    x0, x1, y0, y1 = HOLE; z = D-.003
    Fixture("pane").add("clear", sheet(lambda u, v: (x0+(x1-x0)*u, y0+(y1-y0)*v, z), 1, 1, back=False))
    # Broken: the cracks run from where the little hammer came through to the frame, and what still stands
    # in the putty points back there. Big pieces hold in the corners, whole stretches are empty.
    r = np.random.default_rng(35); f = Fixture("teeth"); hit = np.array((.015, -.10)); many = 26
    turns = np.sort((np.arange(many)+r.uniform(-.42, .42, many))/many*2*pi)
    def rim(a):
        """Where a crack in this direction meets the frame."""
        d = np.array((cos(a), sin(a))); far = min((x1-hit[0])/d[0] if d[0] > 1e-6 else (x0-hit[0])/d[0] if d[0] < -1e-6 else 9, (y1-hit[1])/d[1] if d[1] > 1e-6 else (y0-hit[1])/d[1] if d[1] < -1e-6 else 9)
        return d, far
    corners = [np.array(c) for c in ((x1, y1), (x0, y1), (x0, y0), (x1, y0))]
    for k in range(many):
        a, b = turns[k], turns[(k+1) % many]+(2*pi if k == many-1 else 0); (da, fa), (db, fb) = rim(a), rim(b)
        inside = [c for c in corners if a < (np.arctan2(*(c-hit)[::-1]) % (2*pi)) < b or a < (np.arctan2(*(c-hit)[::-1]) % (2*pi))+2*pi < b]
        if not inside and r.random() < .38: continue
        long = r.uniform(.02, .11, 2)*(1.5 if inside else 1.); m = r.uniform(.25, .75); dm, fm = rim(a+(b-a)*m); tip = max(.02, fm-max(long)*r.uniform(.7, 2.1))
        broken(f, [tuple(map(float, q)) for q in [hit+da*fa, *inside, hit+db*fb, hit+db*max(.03, fb-long[1]), hit+dm*tip, hit+da*max(.03, fa-long[0])]], lambda m: m.move(0, 0, z-.0015))
    for i in range(9):		# What falls.
        w, h = r.uniform(.02, .075), r.uniform(.03, .13); broken(Fixture(f"shard_{i}"), [(-w/2, -h/2), (w*.4, -h*.38), (w/2, h*.2), (-w*.1, h/2)], lambda m: m.move(0, 0, -.0015))
    f = Fixture("crumbs")		# What has stayed on the floor of the case.
    for i in range(8):
        w = r.uniform(.008, .030); at, way = (r.uniform(x0+.03, x1-.03), -H/2+.005+.002*i, r.uniform(.03, D-.03)), r.uniform(0, 360); broken(f, [(-w/2, -w*.4), (w/2, -w*.2), (w*.1, w*.6)], lambda m: m.turn("x", -90).turn("y", way).move(*at))

if __name__ == "__main__":
    shop.fixtures.clear()
    for stage in (1, 2, 3): door(stage)
    slivers(); things.shelter(48, .045)
    done = dict(shop.fixtures); shop.fixtures.clear(); case(); things.shelter(72, .30); done.update(shop.fixtures); shop.fixtures.update(done); panes()
    front(); shop.export(ROOT/"game/town/school/axe.glb", "tools/town/school/split.py")
