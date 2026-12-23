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
from sheets import Sheet, save, rgb, flat, felted, cover, fade
from PIL import Image, ImageDraw, ImageFont

FOLDER = ROOT/"game/town/relief"
SIDE = .44			# Of the folded square.
LAYERS = 2			# Sheets that go round the last fold: four at the open side.
THICK = .0115			# Of one of them, for the wool itself lies double.
HIGH = 2*LAYERS*THICK

WOOL = laid("res://town/relief/wool", (.62, .62), by="uv", sheen=.45, worn="5e5f5e", grit=.6)
CUP = part("d8d4c6", .13, 0., "plastic")


def _layer(k, seed):
    """One sheet of wool round the last fold: a soft thick ribbon, swept along X, and round
    wherever it ends."""
    rng = np.random.default_rng(seed)
    d, half = THICK, SIDE/2
    R = (2*LAYERS-1-2*k)*d/2
    low, high = k*d+d/2, (2*LAYERS-1-k)*d+d/2
    turn = half-LAYERS*d				# Where the round part begins.
    back0, back1 = -half+rng.uniform(0, .010), -half+rng.uniform(0, .010)
    n = 14 if k == 0 else 6
    bow = np.linspace(0, pi, 13)[1:-1]
    z = np.r_[np.linspace(back0, turn, n), turn+R*np.sin(bow), np.linspace(turn, back1, n)]
    y = np.r_[np.full(n, low), (low+high)/2-R*np.cos(bow), np.full(n, high)]
    line = np.stack([z, y], 1)
    way = np.gradient(line, axis=0); way /= np.linalg.norm(way, axis=1, keepdims=True)
    out = np.stack([way[:, 1], -way[:, 0]], 1)		# Away from the inside of the fold.
    t = d*.50
    length = np.r_[0, np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
    lip = [(np.cos(a), np.sin(a)) for a in np.linspace(0, pi, 7)[1:-1]]
    middle = np.concatenate([line, np.repeat(line[-1:], len(lip), 0), line[::-1], np.repeat(line[:1], len(lip), 0)])
    skin_ = np.concatenate([out*t, [way[-1]*s*t+out[-1]*c*t for c, s in lip], -out[::-1]*t, [-way[0]*s*t-out[0]*c*t for c, s in lip]])
    v = np.concatenate([length, length[-1]+np.arange(1, len(lip)+1)*.003, length[::-1]+.003, -np.arange(1, len(lip)+1)*.003])
    wide = half-rng.uniform(.0, .008)
    shift = rng.uniform(-.004, .004)
    # Across: a straight part and a quarter round at either end, where the sheet runs out.
    m = 15 if k == 0 else 6
    round_ = np.linspace(0, pi/2, 5)[1:]
    x = np.r_[-(wide-t)-t*np.sin(round_[::-1]), np.linspace(-(wide-t), wide-t, m), wide-t+t*np.sin(round_)]
    full = np.r_[np.cos(round_[::-1]), np.ones(m), np.cos(round_)]
    # Seen from above, the corners of the cloth are round as well.
    near = np.clip((np.abs(middle[:, 0])-(half-.028))/.028, 0, 1)
    pull = .011*(1-np.sqrt(np.clip(1-near**2, 0, 1)))*(middle[:, 0] < 0)
    p = np.zeros((len(middle), len(x), 3))
    for i, (at, f) in enumerate(zip(x, full)):
        q = middle+skin_*max(f, .02)
        p[:, i] = np.stack([at*(1-pull/half)+shift, q[:, 1], q[:, 0]], 1)
    uv = np.stack([np.broadcast_to(x[None]+.31, p.shape[:2]), np.broadcast_to(v[:, None], p.shape[:2])], -1)
    return outwards(grid(p, uv, closed=(True, False)))


def blanket(seed=65):
    """The folded wool, its foot on y = 0, the round fold towards +Z."""
    f, g = lumps(seed+20, .16), lumps(seed+21, .07)
    parts = []
    for k in range(LAYERS):
        m = _layer(k, seed+k)
        q, p = m.p.copy(), m.p
        up = np.clip(p[:, 1]/HIGH, 0, 1)
        rim = np.maximum(np.abs(p[:, 0]), np.maximum(0, -p[:, 2]))/(SIDE/2)
        over = p*[1, 0, 1]
        # It lies loosely, sinks towards its open sides, and the cup presses a hollow.
        q[:, 1] += up*(f(over)*.0036+g(over)*.0016)-up*np.clip(rim-.45, 0, 1)**2*.034
        q[:, 1] -= up**2*.0040*np.exp(-((p[:, 0]-.02)**2+(p[:, 2]+.01)**2)/.055**2)
        q[:, 0] += f(p*[0, 7, 1]+7*(k+1))*.0042*up
        q[:, 2] += g(p*[1, 7, 0]+3*(k+1))*.0034*np.clip(rim, 0, 1)
        parts.append(m.like(q, m.n))
    # One smooth skin for each sheet, its seams included.
    return join([soft_normals(m, crease=80) for m in parts])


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
    V runs along the path of the outer layer. The top of the folded square shows .49 to .62
    and 0 to .28, and the stamp lies there, near the round fold."""
    s = Sheet(.62, .62, 1536, 1536, 19650120)
    c, height, h = felted(s, flat(s, '6a6b69'), 368)
    # The stripes are woven in: dark blue gone gray, along the fold.
    v = .62-s.y
    for middle, wide in ((.165, .034), (.215, .010)):
        band = fade(wide/2+.0007, wide/2-.0007, np.abs(v-middle+.0004*s.noise(.02, .002, .5)))
        c = cover(c, c * np.array([.11, .125, .17]), np.broadcast_to(band, s.shape) * .96)
    # The stamp, half washed out: ink sits on the ribs and leaves the hollows free.
    size = 1536
    im = Image.new('L', (size*2, size*2), 0)
    d = ImageDraw.Draw(im)
    k = 2*size/.62
    font = lambda mm: ImageFont.truetype(str(ROOT/"game/ui/fonts/BarlowCondensed-ExtraBold.ttf"), int(mm*.001*k/.72))
    for text, y, mm in (("BELLWETHER COUNTY", .040, 17.), ("RELIEF", .066, 17.), ("1965", .092, 17.)):
        d.text((.425*k, y*k), text, font=font(mm), fill=255, anchor="mm")
    ink = np.asarray(im.resize((size, size), Image.LANCZOS), np.float32)/255
    ink = s.bend(ink, .00022*s.noise(.006, .0015, .6), .00022*s.noise(.006, .0015, .6))
    keep = np.clip(.62+.55*(h-.45)+.20*s.noise(.03, .0025, 1.), 0, 1)
    c = cover(c, rgb('121317'), ink*keep*.95)
    save(FOLDER/"wool", s, c, np.full(s.shape, .97, np.float32), height, np.clip(.86 + .14 * h, 0, 1))


if __name__ == "__main__":
    wool()
    shop = Shop("relief")
    put(shop, moves=True)
    shop.export("relief")
