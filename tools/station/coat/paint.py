"""The sheet: rubbered cotton, amber, twelve winters old. Everything is measured on the flat pattern."""
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
from scipy.spatial import cKDTree
import cut, atlas, folds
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
    zone = zone + 1.1 * elbow + np.where(leaf, .25, 0)
    H += zone * (.42 * n1 + .22 * n2) + (.5 + .5 * zone) * .105 * n3 + (.55 + .45 * zone) * .024 * n4
    cr = np.exp(-np.abs(band(.050, seed + 5, .5)) / .10) * step(-.2, 1., band(.09, seed + 6))
    cr2 = np.exp(-np.abs(band(.026, seed + 7, .5)) / .11) * step(.1, 1.1, band(.07, seed + 8))
    H += zone * (.26 * cr + .13 * cr2)
    ce = np.exp(-np.abs(band(.040, seed + 9, .4, stretch=.38)) / .10) * elbow
    H += .55 * ce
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
    H += g * (.17 * band(.0085, seed + 12, .30, stretch=4.) + .05 * n3)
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
    base = lin(np.array([218, 186, 128]) / 255)
    tone = 1 + .085 * band(.20, seed + 20) + .055 * band(.055, seed + 21) + .03 * n2
    A = base * np.clip(tone, .6, 1.4)[..., None]
    A = A * (1 + np.stack([.0 * n1, .035 * band(.12, seed + 22), .10 * band(.09, seed + 23)], -1))
    # the coating has gone pale where it was flexed for years
    pale = np.clip(.7 * np.exp(-do / .0028) * (do < 8) + .55 * cr * step(.3, 1.4, zone) + .75 * ce + .30 * cr2
            * step(.6, 1.6, zone), 0, 1) * step(-.6, .8, band(.018, seed + 24))
    A = A * (1 - .34 * pale[..., None]) + np.array([.55, .43, .225]) * .34 * pale[..., None]
    # road dirt climbs from the hem and the cuffs
    low = np.where(body, step(.44, 1.04, v * L_), np.where(arm, .9 * step(.30, .69, v), .18))
    patch = .5 + .28 * band(.11, seed + 30) + .20 * band(.035, seed + 31) + .12 * n3
    grime = np.clip(step(.25, .95, low * 1.05 + patch * .62 - .30), 0, 1) * np.where(low > .02, 1, .6)
    streak = band(.012, seed + 32, .35, stretch=9.)
    grime = np.clip(grime * (.80 + .22 * streak) + .16 * step(.6, 1.9, streak + .5 * big) * np.where(leaf, 0, 1), 0,
            1)
    gnear = np.exp(-ds / .006) * .34 + np.exp(-dc / .010) * .42 * (dc < 8) + np.exp(-dh / .009) * .42 * (
            dh < 8) + np.exp(-de / .007) * .20 * (de < 8) + np.exp(-df / .007) * .22 * (df < 8)
    grime = np.clip(grime + gnear * (.75 + .3 * n3), 0, 1)
    soil = np.array([.058, .040, .021])
    A = A * (1 - .62 * grime[..., None]) + soil * (.62 * grime)[..., None] * (.8 + .25 * patch[..., None])
    # stains with a tide line
    for k in range(46):
        x, y = r.uniform(0, SIDE, 2)
        q = r.uniform(.010, .045)
        m = slice(max(0, int((y - 2 * q) / PX)), int((y + 2 * q) / PX)), slice(max(0, int((x - 2 * q) / PX)),
                int((x + 2 * q) / PX))
        yy, xx = np.meshgrid(np.arange(m[0].start, min(N, m[0].stop)) * PX,
                np.arange(m[1].start, min(N, m[1].stop)) * PX, indexing='ij')
        m = (slice(m[0].start, m[0].start + yy.shape[0]), slice(m[1].start, m[1].start + xx.shape[1]))
        if yy.size == 0:
            continue
        d = np.hypot((xx - x), (yy - y) * r.uniform(.6, 1.)) * (1 + .10 * n1[m] + .07 * n2[m])
        a = r.uniform(.10, .30)
        f = a * step(q, q * .82, d) + .9 * a * np.exp(-((d - q * .93) / (.0011 + .03 * q)) ** 2)
        A[m] = A[m] * (1 - f[..., None]) + soil * 1.3 * f[..., None]
        # specks and splashes: grit thrown up from the road, thinning out upwards
    S = np.zeros((N, N), 'f4')
    cy, cx = np.nonzero(c)
    n = len(cy)
    for count, lo, hi, bias in ((5200, .00045, .0011, .35), (1500, .0009, .0022, .18), (120, .0016, .0030, .05)):
        j = r.integers(0, n, count * 4)
        keep = r.random(len(j)) < np.clip(bias + .95 * low[cy[j], cx[j]] ** 1.4 * (.65 + .5 * patch[cy[j], cx[j]]), 0,
                1)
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
            S[y0:y1, x0:x1] = np.maximum(S[y0:y1, x0:x1], np.clip(q - d + .5, 0, 1) * r.uniform(.45, 1))
    S *= c
    A = A * (1 - .80 * S[..., None]) + np.array([.020, .0135, .0075]) * (.80 * S)[..., None]
    # bare cotton at the worn edges
    worn = np.zeros((N, N), 'f4')
    for d, w in ((dc, .0030), (dh, .0026), (de, .0022), (df, .0024)):
        worn = np.maximum(worn, step(w, .0, d + .0012 * n3 + .0014 * n2) * (d < 8))
    worn = np.maximum(worn, .55 * fell * np.exp(-((ds - .0086) / .0009) ** 2) * step(.2, 1.2, band(.022, seed + 40)))
    A = A * (1 - .55 * worn[..., None]) + np.array([.155, .130, .092]) * (.55 * worn)[..., None]
    A = A * (1 - .30 * dent[..., None] * (1 - thread[..., None]))
    A = A * (1 - .75 * thread[..., None]) + np.array([.115, .085, .045]) * (.75 * thread)[..., None]
    # tape: grey glass beads in resin, rubbed and cracked
    rub = np.clip(.35 + .30 * band(.03, seed + 41) + .25 * n3 + .55 * step(.4, .0, (v - t0) / (t1 - t0)) * 0, 0, 1)
    T = np.array([.275, .258, .235]) * (1 - .45 * rub[..., None]) * (1 - .45 * grime[..., None]) * (
            1 - .6 * S[..., None])
    crack = np.exp(-np.abs(band(.014, seed + 42, .4)) / .06) * step(0, 1, band(.03, seed + 43))
    T = T * (1 - .35 * crack[..., None])
    A = A * (1 - tape[..., None]) + T * tape[..., None]
    A = A * (1 - .5 * tape[..., None] * thread[..., None])
    # ---- water: where it stands, and the tracks it leaves
    wet = np.where(body, .32 + .55 * step(.30, .02, v) + .45 * step(.62, 1.0, v * L_),
            np.where(arm, .32 + .45 * step(.22, .0, v) + .55 * step(.42, .69, v), .62))
    wet = np.clip(wet + .16 * band(.07, seed + 50) + .10 * n2, 0, 1)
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
    for key, e in (('flap', .0), ('tab', .0)):
        x, y, w, hh = finish.SPOT[key]
        a = slice(int((y - .004) / PX), int((y + hh + .004) / PX)), slice(int((x - .004) / PX),
                int((x + w + .004) / PX))
        gy, gx = np.mgrid[a[0], a[1]] * PX
        X = gx - x
        Y = gy - y
        ed = np.minimum(np.minimum(X, w - X), hh - Y)
        t = 1 + .08 * band(.05, seed + 60)[a] + .04 * n3[a]
        q = base * t[..., None]
        gr = np.clip(.42 + .25 * n2[a] + .2 * n1[a] + .35 * np.exp(-np.maximum(ed, 0) / .006), 0, 1) * .6
        q = q * (1 - gr[..., None]) + soil * gr[..., None]
        th, de_ = stitches(ed, X + Y, .0045)
        q = q * (1 - .3 * de_[..., None]) * (1 - .7 * th[..., None]) + np.array([.115, .085, .045]) * (.7 * th)[...,
                None]
        wo = step(.0022, .0, ed + .0012 * n3[a])
        q = q * (1 - .5 * wo[..., None]) + np.array([.155, .130, .092]) * (.5 * wo)[..., None]
        sp = np.zeros_like(X)
        for k in range(26):
            d = np.hypot(X - r.uniform(0, w), Y - r.uniform(0, hh))
            rr = r.uniform(.0005, .0015)
            sp = np.maximum(sp, step(rr, rr * .5, d))
        q = q * (1 - .75 * sp[..., None]) + np.array([.02, .0135, .0075]) * (.75 * sp)[..., None]
        A[a] = q
        H[a] = .20 * n2[a] + .10 * n3[a] - .22 * de_ + .16 * th
        rough[a] = .36 + .14 * gr
        wet[a] = .55
    return s, dict(H=H, F=folds.folds(s.id, u, v, s.names, PX, (band(.012, seed + 61), band(.035, seed + 62))), A=A,
            rough=rough, wet=wet, grime=grime, tape=tape, film=film)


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
    cav = cavity(m['H'], c) * (1 - .46 * np.clip((ndimage.gaussian_filter(F, .011 / PX) - F) / 1.1, 0, 1))
    A = np.dstack([srgb(np.clip(m['A'], 0, 1)), m['rough']])
    R = np.dstack([.5 + .5 * nx, .5 + .5 * ny, cav, m['wet']])
    A = bake.spread(A, ok)
    R = bake.spread(R, ok)
    rng = np.random.default_rng(1)
    d = lambda im, q: (np.clip(im * 255 + .5 + (rng.random(im.shape[:2])[..., None] - .5) * q, 0, 255)).astype(
            'uint8')
    Image.fromarray(d(A, .0), 'RGBA').save(out / 'coat_cloth.png', optimize=True)
    Image.fromarray(d(R, .9), 'RGBA').save(out / 'coat_relief.png', optimize=True)
    print('mean colour', (srgb(m['A'][c].mean(0)) * 255).round(1))
