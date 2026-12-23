"""The six next door, and whoever stands behind the glass. They are shapes: under
a blanket, from behind, in a hat. Nobody here has a face, and none may get one.

python3 tools/town/hub/people.py [NAME ...]   writes game/town/hub/people.glb
Metres, feet at the origin, looking along +Z.
"""
import sys
from math import cos, pi, sin

import numpy as np
from scipy.spatial import cKDTree

from works import OUT, Mesh, Thing, export
import flesh
from flesh import ball, blend, carve, cone
from hall_shapes import curve, lathe, lumps, sheet, smooth, tube

SHARE, SPARE = .26, 420		# How much of a skin is kept, and how little is left alone.
V = lambda *a: np.array(a, float)


def lerp(a, b, t):
    return a+(b-a)*t


class Body:
    """Joints of somebody of height h. Every pose moves these."""
    def __init__(self, h=1.74, broad=1., seated=0., lean=0., bow=0., turn=0., feet=.10, knees=.11):
        s = h/1.74
        self.s, self.broad = s, broad
        hip = V(0, .92*s, 0) if not seated else V(0, seated+.105*s, -.02)
        up = V(sin(turn)*sin(lean), cos(lean), cos(turn)*sin(lean))
        self.hip, self.up = hip, up
        self.chest = hip+up*.36*s
        self.neck = hip+up*.53*s
        ahead = V(0, cos(lean+bow), sin(lean+bow))
        self.crown = self.neck+ahead*.165*s+V(0, 0, .012)
        self.ahead = ahead
        self.shoulders = [self.neck-up*.055*s+V(side*.152*s*broad, -.012*s, 0) for side in (-1, 1)]
        self.hips = [hip+V(side*.085*s, 0, 0) for side in (-1, 1)]
        if seated:
            self.knee = [V(side*knees, seated+.075*s, .43*s) for side in (-1, 1)]
            self.foot = [V(side*(knees+.01), .085*s, .43*s+.02) for side in (-1, 1)]
        else:
            self.knee = [V(side*(feet-.005), .50*s, .025) for side in (-1, 1)]
            self.foot = [V(side*feet, .085*s, 0.) for side in (-1, 1)]
        # Hands: folded in front unless somebody says otherwise.
        self.hand = [self.hip+V(side*.055*s, .06*s if not seated else .10*s, .17*s) for side in (-1, 1)]

    def elbow(self, k):
        a, b = self.shoulders[k], self.hand[k]
        mid, reach = (a+b)/2, .56*self.s
        d = np.linalg.norm(b-a)
        off = np.sqrt(max((reach/2)**2-(d/2)**2, .0004))
        way = V((-1, 1)[k]*.75, -.55, -.35)
        way = way-(b-a)*(way@(b-a))/max(d*d, 1e-6)
        return mid+way/np.linalg.norm(way)*off

    def trunk(self, p, fat=0.):
        s, w = self.s, self.broad
        d = cone(p, self.hip, self.chest, .125*s*w+fat, .140*s*w+fat, (V(0, 0, 1.), .82))
        d = blend(d, cone(p, self.chest, self.neck-self.up*.05*s, .140*s*w+fat, .085*s+fat, (V(0, 0, 1.), .82)), .08)
        d = blend(d, cone(p, self.shoulders[0], self.shoulders[1], .062*s+fat, .062*s+fat), .09)
        # The slope from the neck down to the shoulders.
        for q in self.shoulders: d = blend(d, cone(p, self.neck-self.up*.005*s, q, .052*s+fat, .056*s+fat), .05)
        return d

    def arms(self, p, fat=0., which=(0, 1)):
        d = None
        for k in which:
            e = self.elbow(k)
            q = blend(cone(p, self.shoulders[k], e, .056*self.s+fat, .046*self.s+fat), cone(p, e, self.hand[k], .046*self.s+fat, .034*self.s+fat), .03)
            d = q if d is None else np.minimum(d, q)
        return d

    def legs(self, p, fat=0.):
        d = None
        for k in (0, 1):
            q = blend(cone(p, self.hips[k], self.knee[k], .088*self.s+fat, .062*self.s+fat), cone(p, self.knee[k], self.foot[k]+V(0, .03, 0), .062*self.s+fat, .052*self.s+fat), .03)
            d = q if d is None else blend(d, q, .02)
        return d


def folds(p, axis, count, seed, twist=.6):
    """Hanging pleats round an upright axis: sharp where the cloth is pushed out, wide between."""
    rng = np.random.default_rng(seed)
    a = np.arctan2(p[..., 0]-axis[0], p[..., 2]-axis[2])
    y = p[..., 1]
    n = sum(rng.uniform(.5, 1.)*np.sin(k*a+rng.uniform(0, 6.3)+twist*np.sin(y*rng.uniform(2, 5)+rng.uniform(0, 6))) for k in (count-3, count, count+4))/2.
    return 1-2*np.abs(np.sin(n*1.15))**.8


def skinned(shape, lo, hi, step, budget=None):
    v, f, n = flesh.skin(shape, lo, hi, step)
    whole = np.isfinite(v).all(1) & np.isfinite(n).all(1)
    f = f[whole[f].all(1)]
    v[~whole], n[~whole] = v[whole][0], V(0, 1, 0)
    if len(f) > SPARE:
        # Far fewer, and each keeps the normal that the full skin has there.
        import fast_simplification
        q, g = fast_simplification.simplify(v.astype("f4"), f.astype("i4"), target_reduction=1-max(SPARE, len(f)*SHARE)/len(f), agg=4)
        n = n[cKDTree(v).query(q)[1]]
        v, f = q.astype(float), g
    return Mesh(v, n, f, 1.)


def blanket(body, low, seed, wide=.05, hood=False, gap=True, lap=False):
    """A gray wool blanket round somebody's shoulders, held together in front."""
    s = body.s

    def shape(p):
        fat = .028
        d = blend(body.trunk(p, fat), body.arms(p, fat+.004), .17)
        # It hangs from the shoulders and the elbows, and widens on the way down.
        foot = V(body.hip[0], low, body.hip[2]+(.02 if not lap else .10))
        d = blend(d, cone(p, body.chest-V(0, .06, 0), foot, .165*s*body.broad, (.215+wide)*s*body.broad, (V(0, 0, 1.), .80)), .10)
        if lap:
            for k in (0, 1): d = blend(d, cone(p, body.hips[k], body.knee[k]+V(0, 0, .01), .115*s, .092*s), .07)
        if hood: d = blend(d, ball(p, body.crown+V(0, .0, -.012), V(.112, .142, .128)*s), .05)
        y = p[..., 1]
        down = np.clip((body.neck[1]-.06-y)/max(body.neck[1]-low, .1), 0, 1)
        d = d-(.004+.021*down**.8)*folds(p, body.hip, 6, seed)*np.clip(down*6, 0, 1)
        d = d-.0045*flesh.noise(p, .055, seed)-.0025*flesh.noise(p, .021, seed+1)
        # The two edges in front, one over the other.
        if gap:
            x = p[..., 0]-body.hip[0]-.035-.02*np.sin(y*7+seed)
            front = p[..., 2]-body.hip[2]
            d = d+.017*np.exp(-(x/.011)**2)*(front > .02)*np.clip(down*4, 0, 1)
        # A collar rolled out at the neck.
        r = np.linalg.norm(p-(body.neck+V(0, .012, -.004))*1., axis=-1)
        if not hood: d = carve(d, cone(p, body.neck-body.up*.03, body.crown, .050*s, .066*s), .02)
        hem = low+.020*flesh.noise(p*V(1, .2, 1), .16, seed+2)
        return np.maximum(d, hem-y)
    top = max(body.crown[1]+.17, body.neck[1]+.12)
    r = .40*s*body.broad+wide+(.0 if not lap else .05)
    z = body.hip[2]
    return skinned(shape, V(-r, low-.05, z-.36), V(r, top, z+(.40 if not lap else .66)), .0165)


def cloth(body, part, seed, low=None, fat=.012, wrinkle=.006, step=.016):
    s = body.s
    if part == "legs":
        def shape(p):
            d = body.legs(p, fat)
            y = p[..., 1]
            d = d-wrinkle*flesh.noise(p*V(1, 2.2, 1), .06, seed)*np.clip(1.4-y, 0, 1)
            return np.maximum(d, .055*s-y)
        q = np.array(body.knee+body.foot+body.hips)
        return skinned(shape, q.min(0)-.17, q.max(0)+.17, step)
    if part == "coat":
        low = low if low is not None else body.hip[1]-.18

        def shape(p):
            d = blend(body.trunk(p, fat+.012), body.arms(p, fat+.006), .035)
            d = blend(d, cone(p, body.hip+V(0, .05, 0), V(body.hip[0], low-.03, body.hip[2]+.01), .150*s*body.broad, .190*s*body.broad, (V(0, 0, 1.), .78)), .07)
            y = p[..., 1]
            down = np.clip((body.chest[1]-y)/.7, 0, 1)
            d = d-.012*down*folds(p, body.hip, 7, seed)-wrinkle*flesh.noise(p*V(1, 1.7, 1), .055, seed)
            d = blend(d, cone(p, body.neck-body.up*.035, body.neck+body.up*.030, .075*s, .078*s), .03)
            return np.maximum(d, low+.008*np.sin(p[..., 0]*9)-y)
        q = np.array([*body.shoulders, *body.hand, body.elbow(0), body.elbow(1), body.hip, body.neck])
        lo, hi = q.min(0)-.20, q.max(0)+.16
        lo[1] = low-.03
        return skinned(shape, lo, hi, step)


def boots(body, seed, out=(8, 9)):
    parts = []
    for k in (0, 1):
        f = body.foot[k]
        side = (-1, 1)[k]
        a = side*np.radians(out[k])
        way = V(sin(a), 0, cos(a))
        s = body.s

        def shape(p):
            d = cone(p, f+V(0, -.030, 0)-way*.045*s, f+V(0, -.045, 0)+way*.135*s, .046*s, .036*s)
            d = blend(d, cone(p, f+V(0, -.02, 0), f+V(0, .075, 0), .050*s, .050*s), .04)
            return np.maximum(d, .004-p[..., 1])
        parts.append(skinned(shape, f+V(-.16, -.10, -.16), f+V(.16, .16, .24), .014))
    return parts


def head(body, hair, skin, seed, style="short", tail=0.):
    """Back of a head. The front is a smooth dark hollow nobody is meant to see."""
    s, c = body.s, body.crown
    up = body.ahead/np.linalg.norm(body.ahead)
    fro = np.cross(V(1, 0, 0), up)

    def skull(p, r=0.):
        d = ball(p, c, V(.080, .112, .098)*s+r, np.stack([V(1, 0, 0), up, fro], 1))
        return blend(d, cone(p, body.neck-body.up*.03, c-up*.04*s, .052*s+r*.5, .050*s+r*.5), .03)

    def ears(p):
        d = skull(p)
        for side in (-1, 1): d = blend(d, ball(p, c+V(side*.076*s, 0, 0)-up*.012*s-fro*.004, V(.008, .030, .018)*s), .010)
        return d

    def cap(p):
        q = p-c
        y, z = q@up, q@fro
        d = skull(p, .0105*s if style != "bald" else .006)
        if style == "bun": d = blend(d, ball(p, c-fro*.098*s+up*.030*s, V(.040, .036, .034)*s), .010)
        if style == "curls": d = d-.010-.007*flesh.noise(p, .022, seed)
        if style == "tuft": d = d-.006*flesh.noise(p*V(1, .5, 1), .016, seed)-.012*np.exp(-((q[..., 0]/.03)**2+((z+.02)/.03)**2))*(y > .05)
        d = d-.0022*flesh.noise(p*V(1, .35, 1), .010, seed+3)
        # Hairline: low at the nape, high in front.
        line = (z-.050*s)+.55*(-y-.02*s) if style != "bald" else (y-.02*s)*.8+z*.3
        nape = -(y+.105*s)
        return np.maximum(np.maximum(d, line), nape)
    lo, hi = c-.20*s, c+.20*s
    lo[1] = body.neck[1]-.06
    return [(skin, skinned(ears, lo, hi, .0125)), (hair, skinned(cap, lo, hi, .0095))]


def hat(body, kind="deputy"):
    """Felt with a broad brim, or a lineman's cap."""
    c, s = body.crown, body.s
    tilt = np.degrees(np.arctan2(body.ahead[2], body.ahead[1]))
    if kind == "deputy":
        crown = lathe([(.176, .004), (.178, .009), (.150, .002, .004), (.112, .002, .004), (.101, .020, .006), (.094, .085, .02), (.070, .108, .02), (.018, .098, .01), (0, .097)], 34, .003)
        crown = crown.warp(lambda p: np.stack([p[:, 0]*.90, p[:, 1]+.10*np.maximum(0, abs(p[:, 0])-.10)*1.6-.03*np.maximum(0, abs(p[:, 2])-.12)*2, p[:, 2]*1.10], 1))
        under = lathe([(.110, 0), (.176, .0015)], 34, .0002)
        return [("felt", crown), ("felt", Mesh(crown.p*V(.995, .9, .995)-V(0, .003, 0), -crown.n, crown.t, crown.e, None, crown.tone*.6))], (tilt, c+body.ahead*.030*s)
    body_ = lathe([(.099, -.02), (.106, .010, .01), (.106, .058, .02), (.082, .098, .02), (0, .110)], 26, .004).warp(lambda p: p*V(.93, 1, 1.12))
    peak = sheet(lambda u, v: ((u-.5)*.15, -.012-.018*v-.020*(2*u-1)**2, .080+.065*v*(1-(2*u-1)**2*.55)), 10, 4, None, thick=.004, back=True)
    return [("cap", body_), ("cap", peak)], (tilt, c+body.ahead*.022*s)


def wear(t, body, kind):
    parts, (tilt, at) = hat(body, kind)
    for s, m in parts: t.add(s, m.turn("x", tilt).move(*at))


def fingers(t, wrist, tip, skin="skin_old", s=1., curl=.02):
    """A hand seen from behind or above, closed round something thin."""
    wrist, tip = np.array(wrist, float), np.array(tip, float)
    way = (tip-wrist)/np.linalg.norm(tip-wrist)
    side = np.cross(way, V(0, 1, 0)); side /= max(np.linalg.norm(side), 1e-6)
    down = np.cross(side, way)
    if down[1] > 0: down = -down
    palm = wrist+way*.055*s

    def shape(p):
        d = cone(p, wrist-way*.03, palm, .026*s, .036*s, (down, .52))
        for i in range(4):
            a = palm+side*(i-1.5)*.0185*s+way*.022*s
            b = a+way*.034*s+down*.008*s
            c = b+way*.012*s+down*curl
            d = blend(d, blend(cone(p, a, b, .0098*s, .0088*s), cone(p, b, c, .0088*s, .0074*s), .004), .010)
        a = palm-side*.028*s-way*.012*s
        return blend(d, cone(p, a, a+way*.038*s-side*.010*s+down*.012*s, .0115*s, .0085*s), .010)
    t.add(skin, skinned(shape, wrist-.11, wrist+way*.09+.11, .0062))


def lying(name, h, hair, skin, style, seed, side=1, curl=.0):
    """Somebody asleep on a cot, head at -X, blanket up to the ears. The cot's canvas is at 0."""
    t = Thing(name, .07, rays=96)
    s = h/1.74
    x0, long = -.78, min(1.55, h*(.90-.24*curl))
    head_ = V(x0+.10, .095, .015*side)

    def tall(x, z):
        """How high somebody lies under it."""
        u = np.clip((x-x0-.20)/max(long-.20, .1), -.2, 1.2)
        width = np.interp(u, [-.2, 0, .12, .30, .50, .72, .93, 1.0, 1.2], [.02, .13, .205, .175, .185, .125, .085, .02, .001])*s
        high = np.interp(u, [-.2, 0, .12, .30, .50, .72, .90, .97, 1.2], [.06, .16, .235, .185, .200, .135, .125, .15, .0])*s
        off = np.interp(u, [0, .3, .55, .8, 1.], [0, .01, .07*curl*2, -.02, .02])*side
        q = np.clip(1-((z-off)/np.maximum(width, .001))**2, 0, 1)
        return 1.12*high*q**.42
    n, m = 92, 64
    half, drop = .285, .15
    gx = np.linspace(x0+.13, .850, n)
    arc = np.linspace(-(half+drop), half+drop, m)
    X = np.repeat(gx[:, None], m, 1)
    Z = np.clip(np.repeat(arc[None], n, 0), -half, half)
    H = tall(X, Z)
    from scipy.ndimage import gaussian_filter
    pad = np.pad(H, 8, mode="edge")
    soft = np.maximum(gaussian_filter(pad, (2.2, 2.6))[8:-8, 8:-8], H*.93)
    over = np.maximum(abs(arc)-half, 0)[None]
    slow, fine = lumps(seed, .34), lumps(seed+1, .10)
    P = np.stack([X, soft+.010, Z], -1)
    pull = np.sin((X*2.6+Z*5+1.4*slow(P))*4.2)
    grad = np.hypot(*np.gradient(soft))
    P[..., 1] += (.0075*np.abs(pull)**1.5*np.clip(grad*60, .15, 1)+.0050*fine(P))*np.clip(1-over/.03, 0, 1)
    edge = np.sign(arc)[None]*np.ones((n, 1))
    wander = lumps(seed+2, .17)
    ripple = .026*wander(np.stack([X, 0*X, edge*.2], -1))+.006*np.sin(X*39+3*wander(np.stack([X, 0*X, edge], -1)))
    over = over*(.70+.30*lumps(seed+3, .8)(np.stack([X, 0*X, edge], -1)))
    P[..., 1] -= over*1.0
    P[..., 2] += edge*(np.clip(over/.03, 0, 1)*(.016+ripple*np.clip(over/.12, 0, 1)))
    # The upper hem is turned back over itself.
    roll = np.clip(1-(X-gx[0])/.055, 0, 1)
    P[..., 1] += .016*np.sin(roll*pi*.75)*(over < .001)+.004
    dx, dz = np.gradient(P, axis=0), np.gradient(P, axis=1)
    N = np.cross(dz, dx); N /= np.maximum(np.linalg.norm(N, axis=-1, keepdims=True), 1e-9)
    N[N[..., 1] < -.3] *= -1
    i = np.arange(n*m).reshape(n, m)
    q = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 4)
    top = Mesh(P, N, np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]]), 1.)
    t.add("wool", top)
    b = Body(h)
    c = V(x0+.055, .118*s+.03, .02*side)
    # The head on its side, crown towards -X, its back to whoever comes in.
    b.crown = V(0, 0, 0); b.ahead = V(0, 1., 0); b.neck = V(0, -.165*s, -.012)
    b.up = V(0, 1., 0)
    for stock, m_ in head(b, hair, skin, seed, style): t.add(stock, m_.turn("x", -90 if side > 0 else 90).turn("z", 0).turn("y", 0).like(*_laid(m_, side)).move(*c))
    return t


def _laid(m, side):
    """Crown to -X, face to -Z or +Z, away from the door."""
    # Upright: X across, Y crown, Z ahead. Lying: Y -> -X, Z -> away, X -> up.
    r = np.array([[0, -1, 0], [1, 0, 0], [0, 0, 1.]]) if side > 0 else np.array([[0, -1, 0], [-1, 0, 0], [0, 0, -1.]])
    return m.p@r.T, m.n@r.T


def owen_asleep():
    return lying("owen_asleep", 1.30, "hair_brown", "skin", "tuft", 5, side=1, curl=1.)


def alice():
    """In the chair by the heater, telephone cord in her lap that goes nowhere."""
    t = Thing("alice", .10, floor=0.)
    b = Body(1.58, .96, seated=.46, lean=.10, bow=.38, knees=.085)
    b.hand = [V(-.060, .66, .27), V(.075, .665, .28)]
    t.add("wool", blanket(b, .30, 3, .03, lap=True))
    t.add("dress", cloth(b, "legs", 4))
    for m in boots(b, 1): t.add("slipper", m)
    for s, m in head(b, "hair_white", "skin_old", 7, "bun"): t.add(s, m)
    for k in (0, 1): fingers(t, b.hand[k]+V(0, 0, .03), b.hand[k]+V((.05, -.05)[k], -.01, .10), s=.88)
    # The cord: coiled where it leaves her hands, a bare end on the floor.
    n = 34*10
    s = np.linspace(0, 1, n)
    line = curve([(-.02, .665, .385), (.09, .60, .42), (.175, .40, .40), (.20, .16, .33), (.23, .010, .26), (.33, .0085, .16), (.42, .0085, .24), (.36, .0085, .37)], 12)
    at = np.stack([np.interp(s, np.linspace(0, 1, len(line)), line[:, i]) for i in range(3)], 1)
    a = s*2*pi*52
    t.add("ivory_dark", tube(at+np.stack([.0072*np.cos(a), .0072*np.abs(np.sin(a))*0+.0072*np.sin(a)*np.where(at[:, 1] < .03, 0, 1)+.0072*np.where(at[:, 1] < .03, np.maximum(np.sin(a), -.6), 0), .0072*np.sin(a)*np.where(at[:, 1] < .03, 0, 1)], 1), .0017, n=4))
    end = at[-1]
    for i in range(4): t.add(f"wire_{i}", tube(curve([end, end+V(.012, .002, .012+.004*i), end+V(.020-.012*i, .000, .030)], 3), .0008, n=4))
    return t


def ora():
    """She sets out cups, upside down, one for everybody and one more."""
    t = Thing("ora", .10, floor=0.)
    b = Body(1.66, 1.06, lean=.30, bow=.30, feet=.085)
    b.hand = [V(-.12, .835, .43), V(.14, .845, .39)]
    t.add("coat", cloth(b, "coat", 8, low=.70))
    t.add("dress", cloth(b, "legs", 9, fat=.002))
    for m in boots(b, 2): t.add("boot", m)
    for s, m in head(b, "hair_grey", "skin_old", 9, "curls"): t.add(s, m)
    for k in (0, 1): fingers(t, b.hand[k], b.hand[k]+V((.02, -.02)[k], -.04, .09), s=.95)
    return t


def sol():
    """Standing. He has not sat down since he came in."""
    t = Thing("sol", .10, floor=0.)
    b = Body(1.83, 1.10, lean=.03, bow=.13, feet=.115)
    t.add("wool", blanket(b, .62, 12, .02))
    t.add("denim", cloth(b, "legs", 13))
    for m in boots(b, 3): t.add("boot", m)
    for s, m in head(b, "hair_black", "skin", 14, "short"): t.add(s, m)
    wear(t, b, "cap")
    return t


def dell():
    """Chair against the wall, facing the door. The hat is all that can be seen of him."""
    t = Thing("dell", .10, floor=0.)
    b = Body(1.80, 1.12, seated=.46, lean=.42, bow=.60, knees=.17)
    b.hand = [V(-.055, .56, .50), V(.050, .555, .515)]
    t.add("coat", cloth(b, "coat", 21, low=.42))
    t.add("drab", cloth(b, "legs", 22))
    for m in boots(b, 4, (14, 12)): t.add("boot", m)
    for s, m in head(b, "hair_grey", "skin", 23, "short"): t.add(s, m)
    wear(t, b, "deputy")
    for k in (0, 1): fingers(t, b.hand[k]-V(0, .0, .02), b.hand[k]+V((.045, -.05)[k], -.035, .06), "skin", 1.05)
    return t


def lyle():
    """On the edge of a bed, his back to everybody, looking at the board of lines."""
    t = Thing("lyle", .10, floor=0.)
    b = Body(1.70, 1.0, seated=.36, lean=.20, bow=.24, knees=.12)
    b.hand = [V(-.12, .50, .36), V(.12, .50, .36)]
    t.add("wool", blanket(b, .26, 31, .05, lap=False))
    t.add("tan", cloth(b, "legs", 32))
    for m in boots(b, 5): t.add("boot", m)
    for s, m in head(b, "hair_white", "skin_old", 33, "bald"): t.add(s, m)
    wear(t, b, "cap")
    return t


def owen():
    """Awake, blanket over his head, feet off the floor."""
    t = Thing("owen", .09, floor=0.)
    b = Body(1.30, .98, seated=.36, lean=.12, bow=.30, knees=.075)
    b.foot = [V(side*.08, .20, .34) for side in (-1, 1)]
    t.add("wool", blanket(b, .30, 41, .03, hood=True))
    t.add("denim", cloth(b, "legs", 42))
    for m in boots(b, 6): t.add("boot", m)
    return t


def everybody():
    return [owen_asleep(), owen(), alice(), ora(), sol(), dell(), lyle()]


if __name__ == "__main__":
    made = [globals()[n]() for n in sys.argv[1:]] if len(sys.argv) > 1 else everybody()
    export(made, OUT/"people.glb" if len(sys.argv) < 2 else OUT.parents[2]/"build/hub/people_test.glb", "tools/town/hub/people.py")
