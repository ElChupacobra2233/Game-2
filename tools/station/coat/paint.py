"""The sheet: rubbered cotton, amber, twelve winters old. Everything is measured on the flat pattern."""
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
from scipy.spatial import cKDTree
import cut, atlas, wear
from atlas import SIDE
N = 2048
PX = SIDE / N
lin = lambda c: np.where(np.asarray(c) <= .04045, np.asarray(c) / 12.92, ((np.asarray(c) + .055) / 1.055) ** 2.4)
srgb = lambda c: np.where(c <= .0031308, c * 12.92, 1.055 * np.maximum(c, 1e-9) ** (1 / 2.4) - .055)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)
_K = np.hypot(np.fft.fftfreq(N, PX)[:, None], np.fft.rfftfreq(N, PX)[None])


def band(size, seed, wide=.35, stretch=None):
    """noise whose features are about `size` metres across, spread one"""
    r = np.random.default_rng(seed)
    w = np.fft.rfft2(r.standard_normal((N, N)).astype('f4'))
    K = _K
    if stretch:
        K = np.hypot(np.fft.fftfreq(N, PX)[:, None] * stretch, np.fft.rfftfreq(N, PX)[None])
    f = 1 / (2 * size)
    e = np.exp(-.5 * (np.log(np.maximum(K, 1e-6) / f) / wide) ** 2)
    o = np.fft.irfft2(w * e, (N, N)).astype('f4')
    return (o - o.mean()) / o.std()


STEEP = .6


def cloud(size, seed, rough=1.25, fine=.0012, stretch=None):
    """dirt has no size of its own: noise of every size from `size` down to `fine`, the large ones strongest"""
    r = np.random.default_rng(seed)
    w = np.fft.rfft2(r.standard_normal((N, N)).astype('f4'))
    K = _K
    if stretch:
        K = np.hypot(np.fft.fftfreq(N, PX)[:, None] * stretch, np.fft.rfftfreq(N, PX)[None])
    f = 1 / (2 * size)
    e = (1 + (K / f) ** 2) ** (-.5 * (1 + rough)) * np.exp(-(K * fine) ** 2)
    e[0, 0] = 0
    o = np.fft.irfft2(w * e, (N, N)).astype('f4')
    return (o - o.mean()) / o.std()


class Sheet:
    def __init__(s):
        P = cut.panels()
        s.id = np.full((N, N), -1, np.int8)
        s.names = list(P)
        s.u = np.zeros((N, N), 'f4')
        s.v = np.zeros((N, N), 'f4')
        gy, gx = np.mgrid[0:N, 0:N].astype('f4')
        st = np.stack([(gx + .5) / N, (gy + .5) / N], -1)
        s.d = {}
        s.run = {}
        for i, n in enumerate(s.names):
            poly = atlas.sheet(n, np.concatenate([np.asarray(c)[:-1] for _, c in P[n]])) * N
            im = Image.new('L', (N, N), 0)
            ImageDraw.Draw(im).polygon([tuple(q) for q in poly - .5], fill=1, outline=1)
            m = np.asarray(im) > 0
            g = ndimage.binary_dilation(m, iterations=7) & (s.id < 0)
            s.id[g] = i
            q = atlas.pattern(n, st[g])
            s.u[g] = q[:, 0]
            s.v[g] = q[:, 1]
        for i, n in enumerate(s.names):
            m = s.id == i
            q = np.stack([s.u[m], s.v[m]], 1)
            a = 0.
            for key, c in P[n]:
                c = np.asarray(c, float)
                L = cut.arc(c)
                k = cut.sample(c, max(2, int(L[-1] / .0007)))
                d, j = cKDTree(k).query(q)
                s.d[(n, key)] = (m, d.astype('f4'), (j * L[-1] / (len(k) - 1)).astype('f4'))
        s.cloth = s.id >= 0

    def panel(s, *names):
        return np.isin(s.id, [s.names.index(n) for n in names if n in s.names])

    def edges(s, test):
        """distance to, and place along, the nearest edge that passes the test"""
        D = np.full((N, N), 9., 'f4')
        A = np.zeros((N, N), 'f4')
        for (n, key), (m, d, a) in s.d.items():
            if test(n, key):
                t = D[m]
                q = A[m]
                g = d < t
                t[g] = d[g]
                q[g] = a[g]
                D[m] = t
                A[m] = q
        return D, A
SEAM = lambda n, k: k.split('_')[0] in ('shoulder', 'fshoulder', 'side', 'fside', 'arm', 'farm', 'capf', 'capb',
        'underf', 'underb', 'neck', 'fneck', 'cneckb', 'cneckf')
HEM = lambda n, k: k.startswith('hem')
CUFF = lambda n, k: k.startswith('cuff')
FACE = lambda n, k: k.startswith('lout') or k.startswith('lend') or k.startswith('cend')
EDGE = lambda n, k: k.startswith('edge')
FOLD = lambda n, k: k in ('cfold', 'lfold')


def stitches(d, a, at, w=.00042, pitch=.0036):
    """a row of thread at one distance from an edge"""
    p = (a / pitch) % 1.
    return np.exp(-((d - at) / w) ** 2) * step(.0, .12, p) * step(.80, .68, p), np.exp(-((d - at) / (w * 1.9)) ** 2)


def creased(s, seed=5):
    """the lines where the cloth was folded hard, millimetres"""
    F = np.zeros((N, N), 'f4')
    for i, n in enumerate(s.names):
        m = s.id == i
        q = np.stack([s.u[m], s.v[m]], 1).astype(float)
        q = q + .004 * np.stack([wear.noise(q, .05, seed * 100 + i * 7 + 8), wear.noise(q, .05, seed * 100 + i * 7 + 9)], 1)
        h = np.zeros(len(q))
        for a, b, bow, high in wear.marks(n, seed * 100 + i * 7 + 5):
            d = np.asarray(b, float) - a
            near = np.abs((q - a) @ d / (d @ d) - .5) < .56
            h[near] += wear.crease(q[near], a, b, bow, high, .0032, .011)
        F[m] = 1000 * h
    return F


def crushed(s, count=1700, seed=21):
    """Short creases from being bundled into lockers and truck cabs: height in millimetres, and how sharp they are."""
    r = np.random.default_rng(seed)
    F = np.zeros((N, N), 'f4')
    ridge = np.zeros((N, N), 'f4')
    cy, cx = np.nonzero(s.id >= 0)
    thick = band(.13, seed + 1)
    arm = [k for k, n in enumerate(s.names) if n.startswith('sleeve')]
    stiff = [k for k, n in enumerate(s.names) if n in ('leaf', 'collar')]
    made = 0
    while made < count:
        j = r.integers(0, len(cy))
        y, x = cy[j], cx[j]
        i = s.id[y, x]
        v = s.v[y, x]
        # most at the elbows and the seat, few where the cloth is doubled
        w = .24 + .22 * thick[y, x] + (.80 * np.exp(-((v - .35) / .09) ** 2) if i in arm else .15 * step(.35, .7, v))
        if i in stiff:
            w = .16
        if r.random() > w:
            continue
        made += 1
        long = .011 * 7. ** r.random()
        wide = r.uniform(.6, 1.2) * (.0016 + .055 * long)
        high = .035 * 4.2 ** r.random() * (1 if r.random() < .6 else -1)
        sharp = r.uniform(.0008, .0018)
        turn = r.uniform(-1.25, 1.25) + (np.pi / 2 if i not in arm and r.random() < .35 else 0)
        d = np.array([np.cos(turn), np.sin(turn)])
        R = int((long / 2 + 3.2 * wide) / PX) + 1
        y0, y1, x0, x1 = max(0, y - R), min(N, y + R + 1), max(0, x - R), min(N, x + R + 1)
        Y, X = np.mgrid[y0:y1, x0:x1]
        X = (X - x) * PX
        Y = (Y - y) * PX
        t = (X * d[0] + Y * d[1]) / long + .5
        o = -X * d[1] + Y * d[0] - r.uniform(-.12, .12) * long * 4 * t * (1 - t)
        e = np.clip(np.minimum(t, 1 - t) / .3 + .1, 0, 1)
        e = e * e * (3 - 2 * e) * (s.id[y0:y1, x0:x1] == i)
        F[y0:y1, x0:x1] += (1000 * high * wide * e * np.exp(-np.sqrt(o * o + sharp * sharp) / wide)).astype('f4')
        if high > .06:
            ridge[y0:y1, x0:x1] = np.maximum(ridge[y0:y1, x0:x1], high / .15 * e * np.exp(-(o / .0011) ** 2))
    return F, ridge


def paint(seed=11):
    s = Sheet()
    r = np.random.default_rng(seed)
    u, v = s.u, s.v
    body = s.panel('back', 'front_l', 'front_r')
    arm = s.panel('sleeve_l', 'sleeve_r')
    leaf = s.panel('leaf', 'collar')
    c = s.cloth
    ds, as_ = s.edges(SEAM)
    dh, ah = s.edges(HEM)
    dc, ac = s.edges(CUFF)
    df, af = s.edges(FACE)
    de, ae = s.edges(EDGE)
    do, _ = s.edges(FOLD)
    dany = np.minimum.reduce([ds, dh, dc, df, de])
    # millimetres
    L_ = .96 / cut.LENGTH
    H = np.zeros((N, N), 'f4')
    n1, n2, n3, n4 = band(.060, seed), band(.024, seed + 1), band(.010, seed + 2), band(.0040, seed + 3)
    big = band(.16, seed + 4)
    # crushed coating: soft dents, and fine creases where it was folded hard
    zone = np.clip(.55 + .45 * big, .12, 1.5)
    elbow = np.where(arm, np.exp(-((v - .35) / .075) ** 2), 0.)
    zone = zone + 1.1 * elbow + np.where(leaf, .85, 0)
    soft = zone * (.20 * n1 + .13 * n2) + (.5 + .5 * zone) * .095 * n3 + (.55 + .45 * zone) * .018 * n4
    H += soft
    crush, ridge = crushed(s)
    H += crush
    # tight ruffles across the folds, a finger wide: they cut the long glint of a ridge into a string of short ones
    ruffle = step(-.7, 1.5, cloud(.075, seed + 14, .9)) * np.where(arm, 1., np.where(leaf, 1.5, .75))
    ruffle = (.020 + .160 * ruffle) * band(.024, seed + 15, .32, stretch=.30)
    H += ruffle
    # seams: one side felled over the other, two rows of thread, cloth drawn up between them
    fell = np.where(body, 1., 0.)
    H += fell * .75 * step(.0095, .0082, ds) * step(.0004, .0014, ds) + (1 - fell) * -.25 * step(.003, 0, ds)
    H += .34 * np.exp(-ds / .009) * np.sin(as_ * 2 * np.pi / .0115 + 3 * n2) * step(.0, .004, ds)
    hw = np.where(arm, .0, .021)
    H += .55 * step(hw + .0010, hw, dh) * (dh < 8)
    H += .24 * np.exp(-np.abs(dh - hw) / .007) * np.sin(ah * 2 * np.pi / .013 + 2 * n2)
    H += .55 * step(.0385, .0370, dc) * (dc < 8) + .40 * step(.0165, .0155, df) * (df < 8) + .50 * step(.071, .0695,
            de) * (de < 8)
    # the elastic thread above the cuffs
    g = np.where(arm, np.exp(-((v - (cut.SLEEVE - .050)) / .012) ** 2) + .45
            * np.exp(-((v - (cut.SLEEVE - .062)) / .02) ** 2), 0)
    H += g * (.42 * band(.0085, seed + 12, .30, stretch=4.) + .08 * n3)
    # reflective tape, sewn on
    t0, t1 = cut.SLEEVE - .128, cut.SLEEVE - .078
    tape = np.where(arm, step(t0 - .0004, t0 + .0004, v) * step(t1 + .0004, t1 - .0004, v), 0.)
    H = H * (1 - .55 * tape) + .35 * tape
    thread = np.zeros((N, N), 'f4')
    dent = np.zeros((N, N), 'f4')
    for d, a, at in ((ds, as_, .0022), (ds, as_, .0075), (dh, ah, .0185), (dc, ac, .0345), (df, af, .0142),
            (df, af, .0034), (de, ae, .0665), (de, ae, .0042)):
        on = (fell if d is ds else 1.)
        q, w = stitches(d, a, at)
        thread = np.maximum(thread, q * on)
        dent = np.maximum(dent, w * on)
    for at in (t0 + .0024, t1 - .0024):
        q, w = stitches(np.where(arm, np.abs(v - at), 9.), u + 1., 0.)
        thread = np.maximum(thread, q)
        dent = np.maximum(dent, w)
    H += -.22 * dent + .16 * thread
    # ---- colour, linear
    base = lin(np.array([206, 175, 117]) / 255)
    # one half of an arm has seen more sun and more shoulders than the other
    tone = 1 + .15 * cloud(.24, seed + 20) + .06 * cloud(.07, seed + 21)
    A = base * np.clip(tone, .6, 1.4)[..., None]
    A = A * (1 + np.stack([.0 * n1, .022 * cloud(.13, seed + 22), .05 * cloud(.10, seed + 23)], -1))
    # the coating has gone pale where it was flexed for years
    pale = np.clip(.7 * np.exp(-do / .0028) * (do < 8) + .75 * ridge, 0, 1) * step(-.6, .8, band(.018, seed + 24))
    A = A * (1 - .34 * pale[..., None]) + np.array([.55, .43, .225]) * .34 * pale[..., None]
    # road dirt climbs from the hem and the cuffs
    low = np.where(body, step(.44, 1.04, v * L_), np.where(arm, .24 + .66 * step(.26, .69, v), .34))
    # every hand takes the coat by its collar, and the fold there has lain against thirty winters of necks
    neck = np.abs(np.hypot(u, cut.BOW - v) - cut.BOW)
    held = np.where(leaf, .35 + .65 * step(.065, .004, neck), 0.) * np.clip(.85 + .30 * cloud(.055, seed + 64, 1.1), .3, 1.4)
    fine = band(.0062, seed + 37)
    patch = .5 + .31 * cloud(.15, seed + 30)
    # it settles in the valleys of old creases and is wiped off their ridges
    dip = np.clip((ndimage.gaussian_filter(crush, .006 / PX) - crush) / .16, -1, 1.6)
    speck = cloud(.012, seed + 38, 1.0)
    grime = np.clip(step(.25, 1.05, low * 1.05 + patch * .62 - .34), 0, 1) * np.where(low > .02, 1, .6)
    # run down by many rains, never evenly
    streak = .9 * cloud(.030, seed + 32, 1.1, stretch=7.) + .3 * band(.010, seed + 33, .6, stretch=11.)
    grime = np.clip(grime * (.86 + .16 * streak) + .15 * step(.7, 2.1, streak + .6 * big) * np.where(leaf, 0, 1), 0, 1)
    gnear = np.exp(-ds / .006) * .34 + np.exp(-dc / .010) * .42 * (dc < 8) + np.exp(-dh / .009) * .42 * (
            dh < 8) + np.exp(-de / .007) * .20 * (de < 8) + np.exp(-df / .007) * .22 * (df < 8)
    grime = np.clip(grime * (1 + .16 * speck + .34 * dip) + .10 * np.clip(dip, 0, 1) + gnear * (.75 + .24 * speck), 0, 1)
    soil = np.array([.058, .040, .021])
    # a dull film of dried road water under the darker dirt
    dust = np.clip(step(.10, .85, low + .36 * cloud(.10, seed + 36, 1.1) + .05 * dip - .12), 0, 1) * np.where(leaf, .7, 1.)
    A = A * (1 - .46 * dust[..., None]) + np.array([.245, .165, .098]) * (.46 * dust)[..., None]
    A = A * (1 - .50 * grime[..., None]) + soil * (.50 * grime)[..., None] * (.8 + .25 * patch[..., None])
    # Thirty winters of hands, exhaust and drizzle: a greasy mottle everywhere, and a grey film that is thickest on the
    # lower arms and thinner on the collar.
    grey = np.clip(step(.2, 1.7, cloud(.075, seed + 60, 1.0) + 1.1 * low + .35 * n3), 0, 1) * np.where(leaf, .8, 1.)
    A = A * (1 - .34 * grey[..., None]) + np.array([.205, .165, .130]) * (.34 * grey)[..., None]
    greasy = np.clip(.10 + .55 * band(.0085, seed + 61) + .45 * band(.019, seed + 62) + .30 * cloud(.05, seed + 63), 0, 1.5)
    greasy *= np.where(leaf, .17, .19) * (.6 + .8 * low)
    A = A * (1 - greasy[..., None]) + soil * greasy[..., None]
    A = A * (1 - .46 * held[..., None]) + np.array([.115, .066, .026]) * (.46 * held)[..., None]
    # stains with a tide line
    for k in range(64):
        x, y = r.uniform(0, SIDE, 2)
        q = .012 * 3.6 ** r.random()
        m = slice(max(0, int((y - 2 * q) / PX)), int((y + 2 * q) / PX)), slice(max(0, int((x - 2 * q) / PX)),
                int((x + 2 * q) / PX))
        yy, xx = np.meshgrid(np.arange(m[0].start, min(N, m[0].stop)) * PX,
                np.arange(m[1].start, min(N, m[1].stop)) * PX, indexing='ij')
        m = (slice(m[0].start, m[0].start + yy.shape[0]), slice(m[1].start, m[1].start + xx.shape[1]))
        if yy.size == 0:
            continue
        d = np.hypot((xx - x), (yy - y) * r.uniform(.6, 1.)) * (1 + .27 * patch[m] - .13 + .06 * speck[m])
        a = r.uniform(.06, .24)
        f = a * step(q * 1.02, q * .70, d) + .8 * a * np.exp(-((d - q * .93) / (.0012 + .05 * q)) ** 2) * step(-.6, .8, speck[m])
        A[m] = A[m] * (1 - f[..., None]) + soil * 1.3 * f[..., None]
        # specks and splashes: grit thrown up from the road, thinning out upwards
    S = np.zeros((N, N), 'f4')
    cy, cx = np.nonzero(c)
    n = len(cy)
    burst = step(-.3, 2.1, 1.1 * cloud(.11, seed + 34, .9))
    # little of it gets as high as the collar
    high = np.where(leaf, .6, 1.)
    for count, lo, hi, bias in ((21000, .0003, .0007, .34), (4600, .0006, .0014, .24), (2800, .0012, .0036, .32)):
        j = r.integers(0, n, count * 6)
        keep = r.random(len(j)) < np.clip((bias + .95 * low[cy[j], cx[j]] ** 1.4) * (.20 + 1.4 * burst[cy[j], cx[j]])
                * high[cy[j], cx[j]], 0, 1)
        j = j[keep][:count]
        for y, x in zip(cy[j], cx[j]):
            q = lo * (hi / lo) ** r.random() / PX
            e = 1 + r.random() * .9
            w = int(np.ceil(q * e + 1.5))
            y0, y1, x0, x1 = max(0, y - w), min(N, y + w + 1), max(0, x - w), min(N, x + w + 1)
            Y, X = np.mgrid[y0:y1, x0:x1]
            an = r.uniform(0, np.pi)
            X = X - x + r.uniform(-.5, .5)
            Y = Y - y + r.uniform(-.5, .5)
            p = X * np.cos(an) + Y * np.sin(an)
            o = -X * np.sin(an) + Y * np.cos(an)
            d = np.hypot(p / e, o)
            f = np.arctan2(o, p)
            d = d * (1 + .20 * np.sin(2 * f + an * 3) + .11 * np.sin(3 * f + an * 7) + .05 * np.sin(7 * f + an * 5))
            if hi < .003:
                f = np.clip(q - d + .5, 0, 1) * r.uniform(.25, 1.)
            else:
                # a large drop has been wiped or has dried from the middle outwards
                f = np.clip((q - d) / 1.7 + .5, 0, 1) * r.uniform(.12, .68) + r.uniform(.05, .30) * np.exp(
                        -((d - .84 * q) / (.45 + .10 * q)) ** 2)
            S[y0:y1, x0:x1] = np.maximum(S[y0:y1, x0:x1], f)
    S *= c
    A = A * (1 - .80 * S[..., None]) + np.array([.020, .0135, .0075]) * (.80 * S)[..., None]
    # free edges are black with years of hands and road; here and there bare cotton looks out of them
    worn = np.zeros((N, N), 'f4')
    edge = np.zeros((N, N), 'f4')
    for d, w in ((dc, .0030), (dh, .0026), (de, .0022), (df, .0024)):
        worn = np.maximum(worn, step(w, .0, d + .0012 * n3 + .0014 * n2) * (d < 8))
        edge = np.maximum(edge, step(.0042, .0012, d) * (d < 8))
    A = A * (1 - .62 * edge[..., None])
    worn = worn * step(.5, 1.5, band(.030, seed + 44))
    worn = np.maximum(worn, .55 * fell * np.exp(-((ds - .0086) / .0009) ** 2) * step(.2, 1.2, band(.022, seed + 40)))
    A = A * (1 - .55 * worn[..., None]) + np.array([.120, .098, .066]) * (.55 * worn)[..., None]
    A = A * (1 - .22 * dent[..., None] * (1 - thread[..., None]))
    A = A * (1 - .6 * thread[..., None]) + np.array([.115, .085, .045]) * (.6 * thread)[..., None]
    # tape: grey glass beads in resin, rubbed and cracked
    rub = np.clip(.35 + .30 * band(.03, seed + 41) + .25 * n3 + .55 * step(.4, .0, (v - t0) / (t1 - t0)) * 0, 0, 1)
    T = np.array([.355, .290, .235]) * (1 - .34 * rub[..., None]) * (1 - .42 * grime[..., None]) * (
            1 - .6 * S[..., None])
    crack = np.exp(-np.abs(band(.014, seed + 42, .4)) / .06) * step(0, 1, band(.03, seed + 43))
    T = T * (1 - .35 * crack[..., None])
    A = A * (1 - tape[..., None]) + T * tape[..., None]
    A = A * (1 - .5 * tape[..., None] * thread[..., None])
    # ---- water: where it stands, and the tracks it leaves
    wet = np.where(body, .32 + .55 * step(.30, .02, v) + .45 * step(.62, 1.0, v * L_),
            np.where(arm, .32 + .45 * step(.22, .0, v) + .55 * step(.42, .69, v), .74))
    wet = np.clip(wet + .17 * cloud(.09, seed + 50, 1.1), 0, 1)
    # the rubber has gone from the edges, and water does not cling to them; here and there it still does
    bare = edge * step(-1.0, .2, band(.026, seed + 46))
    wet = wet * (1 - .94 * bare)
    W = np.zeros((N, N), 'f4')
    pn = s.id
    for k in range(110):
        j = r.integers(0, n)
        y, x = cy[j], float(cx[j])
        if s.names[pn[y, int(x)]] in ('leaf', 'collar'):
            continue
        L = int(r.uniform(.05, .34) / PX)
        w = r.uniform(.0008, .0019) / PX
        ph = r.uniform(0, 6.28, 3)
        i0 = pn[y, int(x)]
        for i in range(L):
            x += .30 * np.sin(i * .021 + ph[0]) + .18 * np.sin(i * .057 + ph[1]) + r.normal() * .10
            yy = y + i
            xi = int(round(x))
            if yy >= N or xi < 3 or xi >= N - 4 or pn[yy, xi] != i0:
                break
            ww = w * (.62 + .38 * np.sin(i * .05 + ph[2]) ** 2) * (1 if i > 4 else i / 4)
            if i > L - 7:
                ww = w * 1.55 * np.sqrt(max(0, 1 - ((i - L + 3.5) / 3.6) ** 2))
            a = np.arange(xi - 4, xi + 5)
            W[yy, xi - 4:xi + 5] = np.maximum(W[yy, xi - 4:xi + 5],
                    np.sqrt(np.clip(1 - ((a - x) / max(ww, .05)) ** 2, 0, 1)) * min(ww, 3))
    W = ndimage.gaussian_filter(W, .5)
    H += W * .13
    film = np.clip(W * 1.4, 0, 1)
    A = A * (1 - .10 * wet[..., None] * grime[..., None])
    rough = .44 + .05 * n2 * .5 + .16 * grime * (
            1 - .5 * wet) + .10 * pale + .12 * S + .16 * worn - .16 * wet + .03 * n3
    rough = rough + .22 * bare
    rough = np.where(tape > .5, .42 + .12 * rub, rough)
    rough = rough * (1 - film) + .10 * film
    rough = np.clip(rough, .09, .78)
    # ---- loose parts have plain patches of their own
    import finish

    def put(key, col, ro, h=0., pad=.004):
        x, y, w, hh = finish.SPOT[key]
        a = slice(int((y - pad) / PX), int((y + hh + pad) / PX)), slice(int((x - pad) / PX), int((x + w + pad) / PX))
        A[a] = np.asarray(col) * (1 + .06 * n3[a][..., None] + .05 * n2[a][..., None])
        rough[a] = ro
        H[a] = h * n3[a] * .02
        wet[a] = .35
        grime[a] = 0
        return a
    put('steel', (.30, .295, .28), .30)
    put('brass', (.52, .34, .115), .26)
    put('cord', (.30, .27, .20), .62)
    put('water', (.022, .025, .026), .05)
    put('dark', (.020, .018, .016), .40)
    a = put('tape', (.026, .024, .022), .85)
    H[a] = .16 * fine[a] + .10 * r.standard_normal(H[a].shape)
    wet[a] = .15
    for key, e in (('flap', .0), ('tab', .0), ('patch', .0)):
        x, y, w, hh = finish.SPOT[key]
        a = slice(int((y - .004) / PX), int((y + hh + .004) / PX)), slice(int((x - .004) / PX),
                int((x + w + .004) / PX))
        gy, gx = np.mgrid[a[0], a[1]] * PX
        X = gx - x
        Y = gy - y
        ed = np.minimum(np.minimum(X, w - X), hh - Y)
        t = 1 + .07 * cloud(.06, seed + 60)[a]
        q = base * t[..., None]
        gr = np.clip(.30 + .15 * cloud(.05, seed + 61)[a] + .05 * speck[a] + .45 * np.exp(-np.maximum(ed, 0) / .004), 0, 1) * .6
        q = q * (1 - gr[..., None]) + soil * gr[..., None]
        th, de_ = stitches(ed, X + Y, .0045)
        q = q * (1 - .3 * de_[..., None]) * (1 - .7 * th[..., None]) + np.array([.115, .085, .045]) * (.7 * th)[...,
                None]
        wo = step(.0022, .0, ed + .0012 * n3[a])
        q = q * (1 - .5 * wo[..., None]) + np.array([.155, .130, .092]) * (.5 * wo)[..., None]
        sp = np.zeros_like(X)
        for k in range(int(9000 * w * hh)):
            d = np.hypot(X - r.uniform(0, w), (Y - r.uniform(0, hh)) * r.uniform(.6, 1.))
            rr = .0004 * 4. ** r.random()
            sp = np.maximum(sp, step(rr, rr * .5, d) * r.uniform(.3, 1))
        q = q * (1 - .75 * sp[..., None]) + np.array([.02, .0135, .0075]) * (.75 * sp)[..., None]
        A[a] = q
        soft[a] = .10 * n2[a] + .08 * n3[a]
        H[a] = soft[a] + .5 * crush[int(.9 / PX):, int(.1 / PX):][:gx.shape[0], :gx.shape[1]] - .22 * de_ + .16 * th
        rough[a] = .36 + .14 * gr
        wet[a] = .55
    return s, dict(H=H, F=.6 * creased(s), crush=crush, ruffle=ruffle, soft=soft,
            A=A, rough=rough, wet=wet, grime=grime, tape=tape, film=film)


def relief(H):
    """slope of the surface, millimetres per texel to a normal; first number along the sheet's u, second along its v"""
    gx = ndimage.sobel(H, 1) / 8 / (PX * 1000)
    gy = ndimage.sobel(H, 0) / 8 / (PX * 1000)
    z = 1 / np.sqrt(1 + gx * gx + gy * gy)
    return -gx * z, -gy * z


def cavity(H, c):
    o = np.ones_like(H)
    for q, k in ((.0022, .9), (.006, .5), (.016, .22)):
        b = ndimage.gaussian_filter(H, q / PX)
        o -= k * np.clip(b - H, 0, None)
    return np.clip(o, .25, 1)


def write(out):
    import bake
    s, m = paint()
    c = s.cloth
    free = np.zeros((N, N), bool)
    fx = [int(q / PX) for q in atlas.PLACES['_free']]
    free[fx[1]:fx[3], fx[0]:fx[2]] = True
    ok = c | free
    quiet = np.where(c, 1 - .75 * m['tape'], 0.)
    F = m['F'] * quiet
    nx, ny = relief(m['H'] + F)
    # shallow dents show by their slope alone: they are too open to hold a shadow
    cav = cavity(m['H'] - .85 * m['soft'] - .7 * m['crush'] - m['ruffle'], c)
    cav *= 1 - .25 * np.clip((ndimage.gaussian_filter(F, .011 / PX) - F) / 1.1, 0, 1)
    A = np.dstack([srgb(np.clip(m['A'], 0, 1)), m['rough']])
    # nothing here is steeper than STEEP, and the lamp shows every step between two slopes
    slope = lambda n: .5 + .5 * np.clip(n / STEEP, -1, 1)
    R = np.dstack([slope(nx), slope(ny), cav, m['wet']])
    A = bake.spread(A, ok)
    R = bake.spread(R, ok)
    rng = np.random.default_rng(1)
    d = lambda im, q: (np.clip(im * 255 + .5 + (rng.random(im.shape[:2])[..., None] - .5) * q, 0, 255)).astype(
            'uint8')
    Image.fromarray(d(A, .0), 'RGBA').save(out / 'coat_cloth.png', optimize=True)
    Image.fromarray(d(R, .9), 'RGBA').save(out / 'coat_relief.png', optimize=True)
    print('mean colour', (srgb(m['A'][c].mean(0)) * 255).round(1))
