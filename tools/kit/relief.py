"""The gray wool blanket, folded square, with a white cup upside down on it.

It is the sign of the whole night and looks the same wherever it turns up. In a model:

    import relief
    relief.put(shop, at=(1.2, .52, 2.1), yaw=8)         # stands still, gets traced light
    relief.put(shop, at=..., moves=True)                # nodes "relief_blanket", "relief_cup"

The wool lies on `at`. For places without the kit there is game/town/relief/relief.glb
with the same two things, and wool.webp with wool_relief.webp for them.

    python tools/kit/relief.py            # writes sheet and model
"""
from shop import *
from sheets import Sheet, save, rgb, flat, weave, cover, fade, unit
from PIL import Image, ImageDraw, ImageFont

FOLDER = ROOT/"game/town/relief"
SIDE = .44			# Of the folded square.
LAYERS = 4			# Sheets that go round the last fold: eight at the open side.
THICK = .0068
HIGH = 2*LAYERS*THICK

WOOL = laid("res://town/relief/wool", (.62, .62), by="uv", sheen=.45, worn="5e5f5e", grit=.6)
CUP = part("d8d4c6", .13, 0., "plastic")


def _layer(k, seed):
    """One sheet of wool round the last fold: a ribbon with a thickness, swept along X."""
    rng = np.random.default_rng(seed)
    d, half = THICK, SIDE/2
    R = (2*LAYERS-1-2*k)*d/2
    low, high = k*d+d/2, (2*LAYERS-1-k)*d+d/2
    turn = half-LAYERS*d				# Where the round part begins.
    back0, back1 = -half+rng.uniform(0, .009), -half+rng.uniform(0, .009)
    n = 22 if k == 0 else 7
    z = np.r_[np.linspace(back0, turn, n), turn+R*np.sin(np.linspace(0, pi, 15)[1:-1]), np.linspace(turn, back1, n)]
    y = np.r_[np.full(n, low), (low+high)/2-R*np.cos(np.linspace(0, pi, 15)[1:-1]), np.full(n, high)]
    line = np.stack([z, y], 1)
    way = np.gradient(line, axis=0); way /= np.linalg.norm(way, axis=1, keepdims=True)
    out = np.stack([way[:, 1], -way[:, 0]], 1)		# Away from the inside of the fold.
    t = d*.47
    length = np.r_[0, np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
    # Both faces, and a round lip at the two ends.
    lip = [(a, t*np.cos(a), t*np.sin(a)) for a in np.linspace(0, pi, 5)[1:-1]]
    ring = [line+out*t]
    v = [length]
    ring.append(np.array([line[-1]+way[-1]*s+out[-1]*c for _, c, s in lip])); v.append(np.full(3, length[-1])+[.002, .004, .006])
    ring.append((line-out*t)[::-1]); v.append(length[::-1]+.003)
    ring.append(np.array([line[0]-way[0]*s-out[0]*c for _, c, s in lip])); v.append(np.zeros(3)-[.002, .004, .006])
    ring, v = np.concatenate(ring), np.concatenate(v)
    wide = half-rng.uniform(.0, .006)
    shift = rng.uniform(-.004, .004)
    m = 22 if k == 0 else 6
    x = np.linspace(-1, 1, m)
    p = np.zeros((len(ring), m, 3))
    edge = 1-np.clip((np.abs(x)-.965)/.035, 0, 1)**2*.32		# The hem is thinner and rounds off.
    middle = np.concatenate([line, np.repeat(line[-1:], 3, 0), line[::-1], np.repeat(line[:1], 3, 0)])
    for i, s in enumerate(x):
        q = middle+(ring-middle)*edge[i]
        p[:, i] = np.stack([np.full(len(ring), s*wide+shift), q[:, 1], q[:, 0]], 1)
    uv = np.stack([np.broadcast_to(x[None]*wide+.31, p.shape[:2]), np.broadcast_to(v[:, None], p.shape[:2])], -1)
    skin = grid(p, uv, closed=(True, False))
    # Side faces: fill the ribbon from face to face.
    sides = []
    count = len(line)
    for s, i in ((-1, 0), (1, m-1)):
        a, b = p[:count, i], p[count+3:2*count+3, i][::-1]
        rows = np.stack([a, (a+b)/2+[s*.0016, 0, 0], b], 1)
        g = grid(rows, np.stack([np.stack([rows[..., 2]+.31, rows[..., 1]], -1)], 0)[0])
        g.n[:] = np.where(np.abs(g.n[:, :1]) > 0, [[s, 0, 0]], g.n)
        g = Mesh(g.p, np.tile([float(s), 0, 0], (len(g.p), 1)), g.t, g.e, g.uv)
        sides.append(g)
    return skin, join(sides)


def blanket(seed=65):
    """The folded wool, its foot on y = 0, the round fold towards +Z."""
    parts = []
    for k in range(LAYERS):
        skin, sides = _layer(k, seed+k)
        parts += [skin, sides]
    m = join(parts)
    f, g = lumps(seed+20, .16), lumps(seed+21, .06)

    def settle(p):
        q = p.copy()
        up = np.clip(p[:, 1]/HIGH, 0, 1)
        rim = np.maximum(np.abs(p[:, 0]), np.abs(p[:, 2]))/(SIDE/2)
        flat_ = p*[1, 0, 1]
        q[:, 1] += up*(f(flat_)*.0032+g(flat_)*.0011)-up*np.clip(rim-.55, 0, 1)**2*.030
        # The cup presses a little hollow.
        q[:, 1] -= up**2*.0035*np.exp(-((p[:, 0]-.02)**2+(p[:, 2]+.01)**2)/.055**2)
        q[:, 0] += f(p*[0, 6, 1]+7)*.0030*up
        q[:, 2] += g(p*[1, 6, 0]+3)*.0020
        return q
    m = m.like(settle(m.p), m.n)
    s = soft_normals(m, crease=70)
    return s


def cup():
    """A heavy white cup of the kind that cafes buy by the gross, upside down on y = 0."""
    out = [(.0400, 0, .0012), (.0418, .0016, .0012), (.0412, .0100), (.0406, .0300), (.0396, .0480), (.0372, .0600), (.0325, .0680), (.0262, .0716),
           (.0258, .0760, .0010), (.0232, .0762, .0010), (.0226, .0728, .0008), (0, .0722)]
    inside = [(.0400, 0, .0012), (.0372, .0020), (.0366, .0300), (.0350, .0500), (.0270, .0640), (0, .0660)]
    body = lathe(out, 40, .0012, 1)
    dark = lathe(inside, 24, .001, 1)
    dark = Mesh(dark.p, -dark.n, dark.t[:, ::-1], dark.e, dark.uv, dark.tone).shade(.75)
    a = np.linspace(-1.25, 1.25, 13)
    path = np.stack([.0385+.0255*np.cos(a)-.0045, .0330-.0215*np.sin(a), 0*a], 1)
    path[0, 0] = path[-1, 0] = .0370
    handle = tube(path, .0062, .0040, 10, up=(0, 0, 1))
    m = join([body, handle, dark])
    chip = lumps(8, .02)
    m.tone = m.tone*(1-.05*np.clip(chip(m.p), 0, 1))[:, None]
    return m


def put(shop, at=(0, 0, 0), yaw=0., moves=False, states=None, with_cup=True, turn=35.):
    """Lay blanket and cup into a model. turn: where the handle of the cup points."""
    shop.stock("relief_wool", WOOL); shop.stock("relief_cup", CUP)
    a = shop.fixture("relief_blanket", at, yaw, moves=moves, states=states, corner=.09)
    a.add("relief_wool", blanket())
    if with_cup:
        c, s = cos(yaw*pi/180), sin(yaw*pi/180)
        x, z = .02, -.01
        b = shop.fixture("relief_cup", (at[0]+c*x+s*z, at[1]+HIGH-.0046, at[2]-s*x+c*z), yaw+turn, moves=moves, states=states, corner=.02)
        b.add("relief_cup", cup())
    return a


def wool():
    """The sheet of the outer wool, 62 cm: twill, nap, two woven stripes and the stamp.
    V runs along the path of the outer layer, so the stamp comes to lie on its top."""
    s = Sheet(.62, .62, 1536, 1536, 19650120)
    h, tone, top = weave(s, (272, 272), twill=3)
    nap = s.noise(.004, .0012, .5)
    hair = s.scratches(1500, (.004, .022), (.00035, .0006), .7, 1.6, bow=.35)
    c = flat(s, '6a6b69') * (1. + .11 * tone + .10 * nap + .08 * s.noise(.2, .02, 1.4))[..., None]
    # The stripes are woven in: dark blue gone gray, along the fold.
    v = .62-s.y
    for middle, wide in ((.165, .034), (.215, .010)):
        band = fade(wide/2+.0012, wide/2-.0012, np.abs(v-middle+.0009*s.noise(.02, .002, .5)))
        c = cover(c, rgb('23262e') * (1. + .12 * tone + .08 * nap)[..., None], np.broadcast_to(band, s.shape) * .93)
    # The stamp, through a stencil, on one corner, half washed out.
    size = 1536
    im = Image.new('L', (size*2, size*2), 0)
    d = ImageDraw.Draw(im)
    k = 2*size/.62
    font = lambda mm: ImageFont.truetype(str(ROOT/"game/ui/fonts/BarlowCondensed-ExtraBold.ttf"), int(mm*.001*k/.72))
    x0, y0 = .405, .62-.405
    for text, up, mm in (("BELLWETHER COUNTY", 0., 15.), ("RELIEF", .0205, 15.), ("1965", .041, 15.)):
        d.text((x0*k, (y0+up)*k), text, font=font(mm), fill=255, anchor="mm")
    # Bridges of the stencil.
    w = .0011*k
    ink = np.asarray(im.resize((size, size), Image.LANCZOS), np.float32)/255
    ink = s.bend(ink, .0005*s.noise(.01, .002, .8), .0005*s.noise(.01, .002, .8))
    keep = np.clip(.72+.34*s.noise(.03, .0012, .8)-.25*(1-h), 0, 1)
    c = cover(c, rgb('16171a'), ink*keep*.88)
    c = c * (.70 + .30 * h)[..., None]
    c = cover(c, rgb('a3a29b'), hair * .42)
    save(FOLDER/"wool", s, np.maximum(c, .002), np.full(s.shape, .97, np.float32), (h * .00022 + nap * .00013 + hair * .00018).astype(np.float32), np.clip(.62 + .38 * h, 0, 1))


if __name__ == "__main__":
    wool()
    shop = Shop("relief")
    put(shop, moves=True)
    shop.export("relief")
