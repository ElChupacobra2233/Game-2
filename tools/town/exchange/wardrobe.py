"""Twelve coats, cut, sewn, hung on their hooks and let go. And the raincoat of the station.

Every garment is a net of threads about two centimetres apart, with the lengths
of a real pattern: back, two fronts, set-in sleeves, collar, lapels. It starts
as it was worn, hangs from the loop in its neck, and falls. Then the twelve move
together to their places on the rail and lean on each other for a while.

The falls that hang in the game are kept in falls/*.npz.
	python tools/town/exchange/wardrobe.py fall   # computes them again (minutes, needs g++)
coats(shop) thins them, sews on what is too small to fall by itself, and hangs them
in a shop of tools/kit. raincoat(shop) takes the amber coat from tools/station/coat.
"""
from math import pi, sin, cos
from pathlib import Path
import ctypes
import subprocess
import sys
import tempfile
import numpy as np
from scipy.spatial import cKDTree

HERE = Path(__file__).resolve().parent
for where in (HERE.parents[1]/"kit", HERE.parents[1]/"station"):
    if str(where) not in sys.path: sys.path.append(str(where))
from shapes import Mesh, curve, dirt, join, lathe, lumps, tube  # noqa: E402

FALLS = HERE/"falls"
THREAD = .0215
GAP = .36
NAIL = (1.80, .084)		# The raincoat's. As far from the wall as the hook in the station.
STATION_FACES = 4200		# Of 20,200 in the station.
HOOK = (1.725, .082)		# Height of the hook's crotch and how far it stands from the wall.
KINDS = dict(stretch=0., shear=2e-5, bend=1/1300., far=1/330.)


def smooth(a, b, x):
    t = np.clip((np.asarray(x, float)-a)/(b-a), 0, 1)
    return t*t*(3-2*t)


class Garment:
    """The net: points as worn, threads with their lengths, faces, places on the pattern."""

    def __init__(self, name, **q):
        base = dict(long=1.04, chest=1.10, waist=1.10, hem=1.36, shoulder=.195, drop=.038, arm=.215, over=.045, lapel=4, brk=.62, style="lapel",
                    sleeve=.575, under=.425, top=.42, cuff=.285, collar=5, fall=.018, stand=.030, yaw=0., buttons=(), sewn=(), flaps=(), firm=1., thick=.0150, dart=0., belt=0., scarf=False, ahead=0., seed=1, hood=False, vent=False)
        base.update(q)
        self.name, self.q = name, type("Q", (), base)
        self.p, self.uv, self.part, self.a, self.b, self.rest, self.give, self.one = [], [], [], [], [], [], [], []
        self.faces = []
        self.cutting()

    def point(self, p, uv=(0, 0), part=0):
        self.p.append(np.array(p, float)); self.uv.append(uv); self.part.append(part)
        return len(self.p)-1

    def thread(self, i, j, rest, kind="stretch", firm=1., one=0):
        if i < 0 or j < 0 or i == j: return
        self.a.append(i); self.b.append(j); self.rest.append(rest); self.one.append(one)
        self.give.append(KINDS[kind]/firm if isinstance(kind, str) else kind)

    def width(self, y):
        """Girth of the body at a height over the hem."""
        q = self.q
        A = self.ya
        yw = A-.20
        if y > yw: return q.waist+(q.chest-q.waist)*smooth(yw, A, y)
        return q.waist+(q.hem-q.waist)*(1-y/yw)**1.05

    def cutting(self):
        q, h = self.q, THREAD
        K, ns, nn, g = q.lapel, 6, 3, 5
        m = round(q.arm/h)
        top = q.long
        self.ya = ya = top-q.drop-q.arm
        ra = round(ya/h)
        R = ra+m
        a0, a1 = K, K+ns
        a2 = a1+g; a3 = a2+ns; a4 = a3+2*nn; a5 = a4+ns; a6 = a5+g; a7 = a6+ns; a8 = a7+K
        self.cols = (a0, a1, a2, a3, a4, a5, a6, a7, a8)
        self.rows = (ra, R)
        neck, gw = .074, .105
        hk = h
        rb = ra-round((1-q.brk)*ra) if q.style == "lapel" else R+9
        self.rb = rb
        B = -np.ones((R+1, a8+1), int)
        mid = (a3+a4)/2

        def flat(r, c):
            """Signed way from the middle of the back (or of the front), and the height."""
            left = c > mid
            c = a8-c if left else c		# now 0 = front edge, a4-nn middle of the back
            t = max(0., (r-ra)/m)
            y = ya*min(r, ra)/ra
            f = self.width(y)/q.chest
            qb = q.chest/4-gw/2
            roll = K*hk-q.over if q.style == "lapel" else K*hk-q.over
            pinch = 1-q.dart*sin(pi*min(1, r/ra))**2 if r < ra else 1
            if c >= a2:		# back
                k = (c-a2)/(a3+nn-a2)
                low = qb*(1-k)*f*pinch
                edge = q.shoulder-.012*sin(pi*t) if t > 0 else qb
                kk = (c-a2)/ns
                high = edge+(neck-edge)*kk if c <= a3 else neck*(1-(c-a3)/nn)
                d = low if t == 0 else low+(high-low)*smooth(0, .8, t)
                h_top = top-q.drop*max(0, (d-neck)/(q.shoulder-neck)) if c <= a3 else top-.012*(1-(d/neck)**2)
                y = y if t == 0 else ya+(h_top-ya)*t
                return "back", d, y, left, t
            if c > a1:
                return "side", (c-a1)/g, y, left, t
            low_roll = roll
            if c >= a0:
                k = (c-a0)/ns
                low = (roll*1.+(qb-roll)*k)*f
                edge = q.shoulder-.020*sin(pi*t)
                high = neck+(edge-neck)*k
                d = low if t == 0 else low+(high-low)*smooth(0, .9, t)
                if t == 0 and r > rb: d += 0
                h_top = top-q.drop*max(0, (d-neck)/(q.shoulder-neck))
                y = y if t == 0 else ya+(h_top-ya)*t
                return "front", d, y, left, t
            k = a0-c
            base = roll*f if t == 0 else roll+(neck-roll)*smooth(0, .9, t)
            if q.style == "lapel":
                d = base-k*hk
                y = y if t == 0 else ya+(top-.016-.0165*k-ya)*t
            else:
                step = hk if t == 0 else hk+((neck+q.over)/K-hk)*smooth(0, .9, t)
                d = base-k*step
                y = y if t == 0 else ya+(top-q.dip*(k/K)**.8-ya)*t
            return "edge", d, y, left, t

        def worn(r, c, fold=True):
            kind, d, y, left, t = flat(r, c)
            f = self.width(min(y, ya))
            b = f/(2*pi)*.86; a = f/(2*pi)*1.14
            s = 1 if left else -1
            qb = q.chest/4-gw/2
            scale = self.width(min(y, ya))/q.chest
            half = f/2
            shut = 1-smooth(0, 1, t)**2
            if kind == "back":
                ang = 2*pi*d/f if t == 0 else None
                if t == 0: x, z = a*sin(ang), -b*cos(ang)
                else:
                    x = d; z = -b*max(0, 1-(d/(a*1.25))**2)**.5*(1-t**2.2)-.015*t
            elif kind == "side":
                ang = 2*pi*(qb+gw*(1-d))/q.chest
                x, z = a*sin(ang), -b*cos(ang)
            else:
                lay = .009 if not left else -.004		# right over left
                near = 1-smooth(.0, .10, d)
                if t == 0:
                    ang = pi-2*pi*d/f
                    x, z = a*sin(ang), -b*cos(ang)
                    z += lay*near
                else:
                    x = d; z = b*max(0, 1-(min(abs(d), a)/(a*1.25))**2)**.5*(1-.75*t**2.0)+lay*near
                k = a0-(a8-c if left else c)
                if fold and q.style == "lapel" and k > 0 and r > rb:
                    # Lapel: turned back over the front along a line from the top button to the neck.
                    line = K*(1-min(1, (r-rb)/(R-rb-1)))**1.15
                    if k > line:
                        w = (k-line)*hk
                        j = int(line)
                        low, high = (np.array(worn(r, a8-(a0-m_) if left else a0-m_, False)) if r < R or m_ else np.array([s*neck, top, .0]) for m_ in (j, min(K, j+1)))
                        rx, ry, rz = low+(high-low)*(line-j) if j < line else low
                        rx = abs(rx)
                        soft = smooth(rb, rb+3, r)
                        x = rx+w*(.97*soft); y = y-.30*w*(r-rb)/(R-rb)
                        z = rz+.010*soft-w*(.10+.35*(r-rb)/(R-rb))
            return s*x, y, z

        def uv(r, c):
            kind, d, y, left, t = flat(r, c)
            s = 1 if left else -1
            base = {"back": 0+s*d, "side": s*(q.chest/4+gw*(.5-d)), "front": s*(q.chest/2-d), "edge": s*(q.chest/2-d)}[kind]
            return base+1., y
        for r in range(R+1):
            for c in range(a8+1):
                if r > ra and (a1 < c < a2 or a5 < c < a6): continue
                if r == R and a0 <= c <= a1: continue	# sewn to the back below
                if r == R and a6 <= c <= a7: continue
                B[r, c] = self.point(worn(r, c), uv(r, c), 0)
        for j in range(ns+1):
            B[R, a0+j] = B[R, a3-j]
            B[R, a7-j] = B[R, a4+j]
        self.B = B
        W = np.zeros((R+1, a8+1, 2))
        for r in range(R+1):
            for c in range(a8+1):
                kind, d, y, left, t = flat(r, c)
                f = self.width(min(y, ya))/q.chest
                W[r, c] = (q.chest/4+gw*(.5-d))*f if kind == "side" else d if kind == "back" else q.chest/2*f-d, y
        across = lambda r, c: abs(W[r, c+1, 0]-W[r, c, 0]) if not (c+1 == mid or c == mid) else abs(W[r, int(mid)-1, 0])
        self.across = across
        firm = lambda r, c: q.firm*(1+2.2*smooth(ra-2, R, r)+1.2*(c < K+1 or c > a8-K-1))
        for r in range(R+1):
            for c in range(a8+1):
                i = B[r, c]
                if i < 0: continue
                if r == R and a0 <= c < a1 or r == R and a6 <= c < a7: pass
                elif c < a8 and B[r, c+1] >= 0 and not (r > ra and (c == a1 or c == a5)): self.thread(i, B[r, c+1], across(r, c)*(self.cinch(r)))
                if r < R and B[r+1, c] >= 0:
                    v = abs(W[r+1, c, 1]-W[r, c, 1])
                    self.thread(i, B[r+1, c], v)
                if r < R and c < a8 and min(B[r+1, c+1], B[r+1, c], B[r, c+1]) >= 0 and not (r >= ra and (a1 <= c < a2 or a5 <= c < a6)):
                    v = (abs(W[r+1, c, 1]-W[r, c, 1])+abs(W[r+1, c+1, 1]-W[r, c+1, 1]))/2
                    u = (across(r, c)+across(r+1, c))/2*self.cinch(r)
                    self.thread(i, B[r+1, c+1], np.hypot(u, v), "shear"); self.thread(B[r, c+1], B[r+1, c], np.hypot(u, v), "shear")
                    self.faces.append((i, B[r, c+1], B[r+1, c+1], B[r+1, c]))
                for n, kind in ((2, "bend"), (4, "far")):
                    if r+n <= R and all(B[r+k, c] >= 0 for k in range(n+1)):
                        l = sum(abs(W[r+k+1, c, 1]-W[r+k, c, 1]) for k in range(n))
                        self.thread(i, B[r+n, c], l, kind, firm(r, c))
                    if c+n <= a8 and all(B[r, c+k] >= 0 for k in range(n+1)) and not (r > ra and (c <= a1 < c+n or c <= a5 < c+n)) and not (r > rb and (c < a0 < c+n or c < a7 < c+n)):
                        l = sum(across(r, c+k) for k in range(n))*self.cinch(r)
                        self.thread(i, B[r, c+n], l, kind, firm(r, c))
        # The canvas in a lapel keeps it turned.
        if q.style == "lapel":
            for r in range(rb+2, R):
                for c0, s in ((a0, -1), (a7, 1)):
                    i, j = B[r, c0+s*2], B[r, c0-s*2]
                    self.thread(i, j, np.linalg.norm(self.p[i]-self.p[j]), 1/1500.)
        self.sleeves(m, g, ra, R)
        if q.hood: self.hooding()
        else: self.collaring()
        for r, gap in q.buttons:
            row = int(round(r*R))
            for up in (0, 1):
                i, j = B[row+up, 1], B[row+up, a8-1]
                self.thread(i, j, .012, 1e-5)
                self.thread(B[row+up, 2], B[row+up, a8], .014, 1e-5)
        if q.belt: self.belting()
        if q.scarf: self.scarfing()
        # The loop. It lies over the hook, so the coat keeps the side it was given.
        c = int(mid)
        n0 = self.p[B[R, c]]
        self.loop = [B[R, c-1], B[R, c+1]]
        self.hook = [self.point(n0+[k*.016, .030, -.004], part=9) for k in (-1, 1)]
        for h_, i in zip(self.hook, self.loop): self.thread(h_, i, .024, one=1)
        self.p = np.array(self.p); self.uv = np.array(self.uv); self.part = np.array(self.part)

    def cinch(self, r):
        q = self.q
        if not q.belt: return 1.
        at = q.belt/q.long*self.rows[1]
        return 1-.13*np.exp(-((r-at)/1.6)**2)

    def sleeves(self, m, g, ra, R):
        q = self.q
        a0, a1, a2, a3, a4, a5, a6, a7, a8 = self.cols
        n = 2*m+g
        rows = round(q.sleeve/THREAD*.96)
        self.arms = []
        for side, (cf, cb) in ((-1, (a1, a2)), (1, (a6, a5))):
            step = 1 if cb > cf else -1
            ring = [self.B[R, cf]]+[self.B[r, cf] for r in range(R-1, ra-1, -1)]+[self.B[ra, c] for c in range(cf+step, cb, step)]+[self.B[r, cb] for r in range(ra, R)]
            G = -np.ones((rows+1, n), int)
            G[0] = ring
            base = np.array([self.p[i] for i in ring])
            C0 = base.mean(0)+[0, .01, 0]
            D = np.array([side*.24, -.95, q.ahead]); D /= np.linalg.norm(D)
            up = np.array([side*.95, .24, 0]); up -= D*(up@D); up /= np.linalg.norm(up)
            fr = np.array([0, 0, 1.]); fr -= D*(fr@D); fr /= np.linalg.norm(fr)
            cap = (1+np.cos(2*pi*np.arange(n)/n))/2
            L = q.under+(q.sleeve-q.under)*cap
            along = (base-C0)@D
            end = (along+L).mean()
            girth = lambda k: q.top+(q.cuff-q.top)*(k/rows)**.8
            for k in range(1, rows+1):
                r0 = girth(k)/(2*pi)
                for i in range(n):
                    a = 2*pi*i/n
                    tube = C0+up*cos(a)*r0+fr*sin(a)*r0+D*(along[i]+(end-along[i])*k/rows)
                    start = base[i]+D*(L[i]*k/rows)
                    w = smooth(0, 6, k)
                    # Hang the tube from the armhole and let it round off.
                    G[k, i] = self.point(start*(1-w)+tube*w, (3+side*1.+girth(k)*(i/n-.5), q.sleeve-L[i]*k/rows), 1 if side < 0 else 2)
            for k in range(rows+1):
                for i in range(n):
                    j = (i+1) % n
                    if k: self.thread(G[k, i], G[k, j], girth(k)/n)
                    if k < rows:
                        v = L[i]/rows; u = girth(k+.5)/n
                        self.thread(G[k, i], G[k+1, i], v)
                        self.thread(G[k, i], G[k+1, j], np.hypot(u, (L[i]+L[j])/2/rows), "shear"); self.thread(G[k, j], G[k+1, i], np.hypot(u, (L[i]+L[j])/2/rows), "shear")
                        f = (G[k, i], G[k, j], G[k+1, j], G[k+1, i])
                        self.faces.append(f if side < 0 else f[::-1])
                    for s, kind in ((2, "bend"), (4, "far")):
                        if k+s <= rows: self.thread(G[k, i], G[k+s, i], s*L[i]/rows, kind, q.firm*(3.5+1.5*(k < 3)))
                    if k: self.thread(G[k, i], G[k, (i+3) % n], girth(k)/pi*sin(pi*3/n), "bend", q.firm*.8)
            self.arms.append(G)

    def rim(self):
        """Neck edge from the right front over the back to the left front."""
        a0, a1, a2, a3, a4, a5, a6, a7, a8 = self.cols
        R = self.rows[1]
        kg = 2 if self.q.style == "lapel" and a0 < 6 else 3 if self.q.style == "lapel" else a0-self.q.free
        return [self.B[R, c] for c in range(a0-kg, a0)]+[self.B[R, c] for c in range(a3, a4+1)]+[self.B[R, c] for c in range(a7+1, a7+kg+1)], kg

    def collaring(self):
        q = self.q
        rim, kg = self.rim()
        n = len(rim)
        P = np.array([self.p[i] for i in rim])
        Q = q.collar
        G = -np.ones((Q+1, n), int); G[0] = rim
        lapel = q.style == "lapel"
        for i in range(n):
            s = -1 if i < n/2 else 1
            into = max(0, kg-i, i-(n-1-kg))/max(1, kg)		# 0 round the neck, 1 at the end of the collar
            o = P[i]*[1, 0, 1]-[0, 0, .005]
            if lapel and into > 0: o = np.array([s*1., 0, .25])
            o /= np.linalg.norm(o)
            for k in range(1, Q+1):
                f = k/Q
                w = k*(q.stand*1.+q.fall*Q)/Q
                if q.style == "band":
                    d = np.array([0, k*.012, 0])+o*.004*k
                else:
                    # Up the stand, over, and down outside.
                    up = q.stand*sin(min(1, f/.42)*pi/2) if f < .42 else q.stand*cos((f-.42)/.58*pi*.5)-(q.fall*Q-.03)*(f-.42)/.58*.62
                    out = .004+.030*smooth(.22, 1, f)+.35*max(0, w-.05)*f
                    d = np.array([0, up, 0])+o*out
                    if lapel and into > 0:
                        flat_ = np.array([s*.62, .58, -.10])*w*.82+[0, 0, .010]
                        d = d*(1-into)+flat_*into
                    elif into > 0:
                        flat_ = np.array([s*.10, -.45, .55])*w*.9
                        d = d*(1-into)+(np.array([0, up*.6, 0])+o*out*1.2)*into
                G[k, i] = self.point(P[i]+d, (5+.02*i, .3+w), 3)
        self.collar = G
        X = lambda a, b: np.linalg.norm(self.p[a]-self.p[b])
        for k in range(Q+1):
            for i in range(n):
                if i < n-1 and k: self.thread(G[k, i], G[k, i+1], X(G[k, i], G[k, i+1]))
                if k < Q:
                    self.thread(G[k, i], G[k+1, i], max(.012, X(G[k, i], G[k+1, i])))
                    if i < n-1:
                        self.thread(G[k, i], G[k+1, i+1], X(G[k, i], G[k+1, i+1]), "shear"); self.thread(G[k, i+1], G[k+1, i], X(G[k, i+1], G[k+1, i]), "shear")
                        self.faces.append((G[k, i], G[k, i+1], G[k+1, i+1], G[k+1, i]))
                if k+2 <= Q: self.thread(G[k, i], G[k+2, i], X(G[k, i], G[k+2, i]), "bend", 3*q.firm)
                if k+3 <= Q: self.thread(G[k, i], G[k+3, i], X(G[k, i], G[k+3, i]), "bend", 2*q.firm)
                if i+2 < n: self.thread(G[k, i], G[k, i+2], X(G[k, i], G[k, i+2]), "bend", 2*q.firm)
        # Sewn to the coat under the turn.
        i0 = range(kg, n-kg)
        for i in i0 if Q > 1 else ():
            c = self.cols[3]+(i-kg)
            self.thread(G[2, i], self.B[self.rows[1]-1, c], X(G[2, i], self.B[self.rows[1]-1, c]), "bend", 2.)

    def hooding(self):
        q = self.q
        rim, kg = self.rim()
        n = len(rim)
        P = np.array([self.p[i] for i in rim])
        Q = 15
        G = -np.ones((Q+1, n), int); G[0] = rim
        for i in range(n):
            a = (i/(n-1)-.5)*2		# -1 right front, 0 back, 1 left front
            for k in range(1, Q+1):
                f = k/Q
                # A dome over a head: the back of it curves over to the crown.
                y = .31*sin(f*pi/2*(.98))
                r = 1-smooth(.35, 1.0, f)*.92
                x = (.118*sin(a*pi/2)*(1-.0*f))*r*(1 if f > .1 else .75+2.5*f)
                z = (-.120*cos(a*pi/2)*r+.09*abs(a)**2*(1) - .01)
                g = smooth(0, .25, f)
                p = np.array([x, P[i][1]+y, z])
                G[k, i] = self.point(P[i]*[1, 0, 1]*(1-g)+[0, P[i][1]+y, 0]+(p*[1, 0, 1])*g, (5+.03*i, .3+.45*f), 3)
        self.collar = G
        X = lambda a, b: np.linalg.norm(self.p[a]-self.p[b])
        for k in range(Q+1):
            for i in range(n):
                if i < n-1 and k: self.thread(G[k, i], G[k, i+1], max(.004, X(G[k, i], G[k, i+1])))
                if k < Q:
                    self.thread(G[k, i], G[k+1, i], max(.012, X(G[k, i], G[k+1, i])))
                    if i < n-1:
                        self.thread(G[k, i], G[k+1, i+1], X(G[k, i], G[k+1, i+1]), "shear"); self.thread(G[k, i+1], G[k+1, i], X(G[k, i+1], G[k+1, i]), "shear")
                        self.faces.append((G[k, i], G[k, i+1], G[k+1, i+1], G[k+1, i]))
                if k+2 <= Q: self.thread(G[k, i], G[k+2, i], X(G[k, i], G[k+2, i]), "bend", q.firm*.8)
                if i+2 < n: self.thread(G[k, i], G[k, i+2], X(G[k, i], G[k, i+2]), "bend", q.firm*.8)
        # Top seam from the crown to the forehead.
        for i in range(n//2): self.thread(G[Q, i], G[Q, n-1-i], .006)

    def ribbon(self, at, rows, wide, step, way, part, pleat=1., cols=3):
        """A strip of cloth that hangs from given points."""
        G = -np.ones((rows+1, cols), int)
        base = np.mean([self.p[i] for i in at], 0)
        way = np.array(way, float); side = np.cross(way, [0, 1, 0]); side /= np.linalg.norm(side)
        for k in range(rows+1):
            for i in range(cols):
                u = (i/(cols-1)-.5)*wide*pleat
                z = way*(.016+.010*(i % 2)*(pleat < 1)*2)
                G[k, i] = self.point(base+side*u+z+[0, -k*step, 0], (6+i*wide/(cols-1), k*step), part)
        for k in range(rows+1):
            for i in range(cols):
                if i < cols-1: self.thread(G[k, i], G[k, i+1], wide/(cols-1))
                if k < rows:
                    self.thread(G[k, i], G[k+1, i], step)
                    if i < cols-1:
                        self.thread(G[k, i], G[k+1, i+1], np.hypot(step, wide/(cols-1)), "shear"); self.thread(G[k, i+1], G[k+1, i], np.hypot(step, wide/(cols-1)), "shear")
                        self.faces.append((G[k, i], G[k, i+1], G[k+1, i+1], G[k+1, i]))
                if k+2 <= rows: self.thread(G[k, i], G[k+2, i], 2*step, "bend", 1. if part == 4 else .10)
                if i+2 < cols: self.thread(G[k, i], G[k, i+2], 2*wide/(cols-1), "bend", 1. if part == 4 else .05)
        for i in range(cols):
            for j in at: self.thread(G[0, i], j, max(.010, np.linalg.norm(self.p[G[0, i]]-self.p[j])*(.8)), 1e-6)
        return G

    def belting(self):
        r = int(round(self.q.belt/self.q.long*self.rows[1]))
        self.belt_row = r
        self.tails = [self.ribbon([self.B[r, 2], self.B[r+1, 2]], 13, .045, .021, (.10, 0, 1), 4, cols=3), self.ribbon([self.B[r, 3], self.B[r+1, 3]], 9, .045, .021, (-.35, 0, 1), 4, cols=3)]

    def scarfing(self):
        G = self.arms[self.q.scarf-1]
        n = G.shape[1]
        self.scarf = self.ribbon([G[-2, k] for k in (3, 8, 13, 18)], 10, .17, .019, (0, 0, .2), 5, pleat=.30, cols=9)


def solver():
    out = Path(tempfile.gettempdir())/"exchange_drape.so"
    source = HERE/"drape.cpp"
    if not out.exists() or out.stat().st_mtime < source.stat().st_mtime:
        subprocess.run(["g++", "-O3", "-march=native", "-ffast-math", "-shared", "-fPIC", str(source), "-o", str(out)], check=True)
    return ctypes.CDLL(str(out))


class Hanging:
    """Several garments in one room. Wall frame: x along the wall, y up, z into the room."""

    def __init__(self, garments, rub=.5):
        self.g, self.rub = garments, rub
        self.start = np.cumsum([0]+[len(g.p) for g in garments])
        self.x = np.concatenate([self.placed(g) for g in garments])
        self.v = np.zeros_like(self.x)
        self.worn = np.concatenate([g.p for g in garments])
        self.group = np.concatenate([np.full(len(g.p), k) for k, g in enumerate(garments)]).astype("i4")
        self.w = np.ones(len(self.x))
        self.thick = np.concatenate([np.full(len(g.p), g.q.thick) for g in garments])
        for g, s in zip(garments, self.start):
            self.thick[s:s+len(g.p)][g.part >= 4] = .009
        self.pins = np.array([s+h for g, s in zip(garments, self.start) for h in g.hook], "i4")
        self.w[self.pins] = 0
        self.thick[self.pins] = 0
        join = lambda k: np.concatenate([np.asarray(getattr(g, k), float) for g in garments])
        self.a = np.concatenate([np.array(g.a)+s for g, s in zip(garments, self.start)]).astype("i4")
        self.b = np.concatenate([np.array(g.b)+s for g, s in zip(garments, self.start)]).astype("i4")
        self.rest, self.give, self.one = join("rest"), join("give"), join("one").astype("i4")
        self.lib = solver()

    def placed(self, g):
        a = g.q.yaw*pi/180
        p = g.p-g.p[g.hook].mean(0)
        return np.stack([p[:, 0]*cos(a)+p[:, 2]*sin(a), p[:, 1], -p[:, 0]*sin(a)+p[:, 2]*cos(a)], 1)+[0, 0, .45]

    def put(self, at):
        for k, h in enumerate(at):
            s, e = self.start[k], self.start[k+1]
            self.x[s:e] += np.array(h)-self.x[self.pins[2*k:2*k+2]].mean(0)

    def run(self, seconds, to=None, sub=1/1000., g=9.8, drag=1.5, planes=((0, 0, 1, .006),)):
        here = self.x[self.pins].copy()
        if to is None: to = here
        else:
            middle = here.reshape(-1, 2, 3).mean(1, keepdims=True)
            to = (here.reshape(-1, 2, 3)-middle+np.array(to, float)[:, None]).reshape(-1, 3)
        P = lambda a: np.ascontiguousarray(a).ctypes.data_as(ctypes.c_void_p)
        pl = np.array(planes, float).ravel()
        d = ctypes.c_double
        self.lib.drape(len(self.x), P(self.x), P(self.v), P(self.w), P(self.group), P(self.worn), P(self.thick), len(self.a), P(self.a), P(self.b), P(self.rest), P(self.give), P(self.one),
                       len(self.pins), P(self.pins), P(here), P(to), int(seconds/sub), d(sub), d(g), d(drag), d(self.rub), P(pl), len(planes), 8)

    def of(self, k):
        return self.x[self.start[k]:self.start[k+1]]


# yaw 0 shows the front to the room, 180 the back. Every coat was hung up by somebody else.
COATS = [
    dict(name="coat_01", sewn=((.30,2,.013),(.39,2,.013),(.48,2,.013),(.57,2,.013)), flaps=((.375,.43,5,10,.0),(.375,.43,-5,-10,.0)), yaw=8., ahead=-.14, style="lapel", lapel=4, long=1.05, chest=1.10, waist=1.06, hem=1.34, buttons=((.48, 0),), firm=1.),
    dict(name="coat_02", sewn=((.80,2,.016),(.66,2,.016)), flaps=((.36,.40,5,9,.0),(.36,.40,-5,-9,.0)), yaw=168., style="round", lapel=4, free=2, dip=.075, long=1.00, chest=1.16, waist=1.30, hem=1.86, sleeve=.53, cuff=.36, top=.46, collar=6, fall=.016, firm=.8, buttons=()),
    dict(name="coat_03", sewn=((.34,1.6,.013),(.34,6,.013),(.44,1.6,.013),(.44,6,.013),(.54,1.6,.013),(.54,6,.013)), flaps=((.37,.415,8,13,.0),(.37,.415,-8,-13,.0),(.70,.725,-9,-12,.0)), yaw=-14., ahead=-.14, style="lapel", lapel=7, over=.085, brk=.66, long=1.06, chest=1.12, waist=1.06, hem=1.32, buttons=((.36, 0), (.50, 0)), firm=1.2),
    dict(name="coat_04", sewn=((.34,1.5,.012),(.34,5,.012),(.46,1.5,.012),(.46,5,.012),(.62,1.5,.012),(.62,5,.012)), flaps=((.36,.46,8,10,.0),(.36,.46,-8,-10,.0)), yaw=16., ahead=-.14, style="lapel", lapel=6, over=.07, brk=.70, long=1.08, chest=1.14, waist=1.08, hem=1.46, belt=.60, buttons=((.53, 0),), firm=.55, thick=.013),
    dict(name="coat_05", sewn=((.32,2,.012),(.41,2,.012),(.50,2,.012),(.575,23,.012),(.575,29,.012)), flaps=((.555,.60,22.5,29.5,.0),(.38,.42,5,9,.0),(.38,.42,-5,-9,.0)), yaw=190., style="lapel", lapel=4, long=1.02, chest=1.08, waist=1.00, hem=1.28, dart=.06, buttons=((.50, 0),), firm=1.),
    dict(name="coat_06", sewn=((.06,2,.0085),(.20,2,.0085),(.34,2,.0085),(.48,2,.0085),(.62,2,.0085),(.76,2,.0085)), flaps=((.08,.26,5,9,.0),(.08,.26,-5,-9,.0)), yaw=8., style="round", lapel=4, free=2, dip=.080, long=.62, chest=1.00, waist=.98, hem=.94, shoulder=.185, sleeve=.55, cuff=.20, top=.36, collar=1, fall=.010, stand=.004, firm=.22, buttons=((.30, 0),), thick=.012),
    dict(name="coat_07", sewn=((.35,2,.015),(.48,2,.015),(.61,2,.015),(.74,2,.015)), flaps=((.38,.42,6,10,.0),(.38,.42,-6,-10,.0)), yaw=-6., ahead=-.14, style="round", lapel=5, free=2, dip=.085, long=1.07, chest=1.14, waist=1.12, hem=1.40, collar=7, fall=.0165, stand=.034, buttons=((.45, 0), (.75, 0)), firm=1.1),
    dict(name="coat_08", sewn=((.52,24,.013),(.52,28,.013),(.32,2,.013),(.42,2,.013)), flaps=((.50,.54,22.5,29.5,.0),(.36,.48,5,10,.12),(.36,.48,-5,-10,.12)), yaw=205., style="lapel", lapel=4, long=1.10, chest=1.12, waist=1.10, hem=1.42, buttons=(), firm=.9, scarf=1),
    dict(name="coat_09", sewn=((.32,1.6,.014),(.32,5,.014),(.43,1.6,.014),(.43,5,.014)), flaps=((.34,.46,7,12,.12),(.34,.46,-7,-12,.12)), yaw=12., ahead=-.14, style="lapel", lapel=6, over=.075, brk=.60, long=1.03, chest=1.10, waist=1.04, hem=1.36, buttons=(), firm=1.),
    dict(name="coat_10", sewn=((.55,2,.015),(.68,2,.015),(.42,2,.015)), flaps=((.38,.42,5,9,.0),(.38,.42,-5,-9,.0)), yaw=176., style="round", lapel=4, free=2, dip=.070, long=1.04, chest=1.12, waist=1.14, hem=1.52, collar=5, buttons=((.55, 0),), firm=.9),
    dict(name="coat_11", sewn=((.33,2,.015),(.43,2,.015),(.53,2,.015)), flaps=((.32,.44,5,10,.0),(.32,.44,-5,-10,.0),(.43,.455,4.8,10.2,.0),(.43,.455,-4.8,-10.2,.0)), yaw=-10., ahead=-.14, style="lapel", lapel=4, long=1.01, chest=1.10, waist=1.08, hem=1.40, brk=.56, buttons=((.40, 0),), firm=.9),
    dict(name="coat_12", sewn=((.36,1.6,.013),(.36,6,.013),(.46,1.6,.013),(.46,6,.013),(.56,26,.013)), flaps=((.37,.41,8,13,.0),(.37,.41,-8,-13,.0)), yaw=155., style="lapel", lapel=7, over=.085, brk=.66, long=1.07, chest=1.14, waist=1.12, hem=1.50, buttons=((.45, 0),), firm=1.1),
]
def garment(spec):
    return Garment(**spec)


def fall():
    import time
    FALLS.mkdir(exist_ok=True)
    began = time.time()
    room = Hanging([garment(c) for c in COATS])
    n = len(COATS)
    rng = np.random.default_rng(65)
    # Far apart at first, and pushed together slowly from both ends, or they catch each other.
    wide = lambda out: [(GAP*(n-1)/2+1.15*(k-(n-1)/2), HOOK[0], out) for k in range(n)]
    room.put(wide(.42))
    room.rub = .05
    room.run(.6, drag=8.); room.run(1.4, drag=2.)
    room.run(1.4, wide(HOOK[1]), drag=2.)
    room.rub = .15
    room.run(4.5, [(GAP*k, HOOK[0], HOOK[1]) for k in range(n)], drag=3.)
    room.run(2.0, drag=1.5)
    room.rub = .4
    room.run(1.5, drag=9.)
    for k, c in enumerate(COATS): np.savez_compressed(FALLS/(c["name"]+".npz"), x=(room.of(k)-[GAP*k, 0, 0]).astype("f4"))
    print(f"{n} coats {time.time()-began:.0f} s")


# --- Sewing ---------------------------------------------------------------

def smoothed(x, faces, times=1, share=.35, hold=()):
    n = len(x)
    e = np.concatenate([faces[:, [k, (k+1) % 4]] for k in range(4)])
    e = np.concatenate([e, e[:, ::-1]])
    many = np.bincount(e[:, 0], minlength=n)
    for _ in range(times):
        mean = np.stack([np.bincount(e[:, 0], x[e[:, 1], k], n) for k in range(3)], 1)/np.maximum(many, 1)[:, None]
        new = x+(mean-x)*share*(many > 0)[:, None]
        new[list(hold)] = x[list(hold)]
        x = new
    return x


def normals(x, t):
    f = np.cross(x[t[:, 1]]-x[t[:, 0]], x[t[:, 2]]-x[t[:, 0]])
    n = np.stack([sum(np.bincount(t[:, c], f[:, k], len(x)) for c in range(3)) for k in range(3)], 1)
    return n/np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


class Sight:
    """Who can see what: eyes in the hall, and everything that hangs in between."""

    def __init__(self, soups, eyes):
        import mitsuba as mi
        mi.set_variant("llvm_ad_rgb")
        self.mi, self.eyes = mi, np.asarray(eyes, float)
        p, t, base = [], [], 0
        for a, b in soups: p.append(a); t.append(b+base); base += len(a)
        m = mi.Mesh("soup", sum(map(len, p)), sum(map(len, t)))
        q = mi.traverse(m); q["vertex_positions"] = np.concatenate(p).astype("f4").ravel(); q["faces"] = np.concatenate(t).astype("u4").ravel(); q.update()
        self.scene = mi.load_dict({"type": "scene", "m": m})

    def seen(self, at, out, clear=.004):
        """Which points with a side can be seen by any eye from that side."""
        mi, got = self.mi, np.zeros(len(at), bool)
        block = max(1, 1500000//max(1, len(at)))
        for start in range(0, len(self.eyes), block):
            eye = self.eyes[start:start+block]
            who, which = np.nonzero(((eye[None]-at[:, None])*out[:, None]).sum(2) > 0)
            keep = ~got[who]; who, which = who[keep], which[keep]
            if not len(who): continue
            o = at[who]+out[who]*clear
            d = eye[which]-o
            ray = mi.Ray3f(mi.Point3f(o.T.astype("f4")), mi.Vector3f(d.T.astype("f4")))
            ray.maxt = .999
            got[who[~np.array(self.scene.ray_test(ray))]] = True
        return got


def tri(faces):
    f = np.asarray(faces)
    return np.concatenate([f[:, [0, 1, 2]], f[:, [0, 2, 3]]])


CLOTH = .0042


def sew(g, x, sight, cloths, target, seed=1, dust=.75):
    """Thinned shells, hems and small things of one garment. cloths: stock for each part of the pattern."""
    from thin import thin
    q = g.q
    out = {}

    def add(stock, *meshes):
        for m in meshes:
            used, t_ = np.unique(m.t, return_inverse=True)
            out.setdefault(stock, []).append(Mesh(m.p[used], m.n[used], t_.reshape(-1, 3), m.e[used], m.uv[used], m.tone[used]))
    faces = np.array(g.faces)[:, ::-1]		# The right side of the cloth looks out.
    # Along the fronts the coat is faced with its own cloth, a hand wide.
    B = g.B; a8 = g.cols[8]; wide = q.lapel+6
    faced = np.zeros(len(x), bool)
    for c in (*range(wide), *range(B.shape[1]-wide, B.shape[1])): faced[B[:, c][B[:, c] >= 0]] = True
    x = smoothed(x, faces, 2, .30)
    t = tri(faces)
    n = normals(x, t)
    part = g.part[t].max(1)
    # Faces nobody can see from either side are not cut at all.
    raw = np.asarray(sight.of[g.name], float)
    face = lambda q, f: (q[f].mean(1), np.cross(q[f[:, 1]]-q[f[:, 0]], q[f[:, 2]]-q[f[:, 0]]))
    mid, fn = face(raw, t); fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-12)
    out_, in_ = sight.seen(mid, fn), sight.seen(mid, -fn)
    show = out_ | in_
    mid, fn = face(x, t); fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-12)
    fine = (cKDTree(mid), fn, out_, in_)
    for _ in range(2):
        near = np.zeros(len(x), bool); near[t[show]] = True
        show = near[t].any(1)
    edge = lambda f: np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
    def rims(f):
        e = edge(f); k = np.sort(e, 1); _, back, many = np.unique(k, axis=0, return_inverse=True, return_counts=True)
        return e[many[back.reshape(-1)] == 1]
    border = np.zeros(len(x), bool); border[rims(t)] = True
    t, part = t[show], part[show]
    label = np.zeros((len(x), 3)); 
    for k in range(3): label[:, k] = 0
    for a, b in ((0, 3), (1, 4), (2, 5)): label[np.unique(t[part == b]), a] = 1
    low, high = .0005, .03
    best = None
    for _ in range(9):
        r = (low*high)**.5
        got = thin(x, t, [(n, .55), (label, .5), (border.astype(float), 4.)], reach=r, turn=1.0)
        if len(got) > target: low = r
        else: high = r; best = got
    f = best if best is not None else got
    label_part = np.zeros(len(f), int)
    for a, b in ((0, 3), (1, 4), (2, 5)): label_part[label[f, a].min(1) > .5] = b
    fn = np.cross(x[f[:, 1]]-x[f[:, 0]], x[f[:, 2]]-x[f[:, 0]]); fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-12)
    front, back = np.zeros(len(f), bool), np.zeros(len(f), bool)
    # What was seen of the threads underneath is seen of the face that replaces them.
    tree, was, out_, in_ = fine
    for w in ((1/3,)*3, (.8, .1, .1), (.1, .8, .1), (.1, .1, .8), (.45, .45, .1), (.1, .45, .45), (.45, .1, .45)):
        at = (x[f]*np.array(w)[None, :, None]).sum(1)
        far, who = tree.query(at, 10)
        same = ((was[who]*fn[:, None]).sum(2) > .35) & (far < far[:, :1]+.012)
        front |= (same & out_[who]).any(1); back |= (same & in_[who]).sum(1) >= 3
    haze = lumps(seed*7+1, .11); drift = lumps(seed*7+2, .5)

    def settled(p, m):
        # What thirty-two years have let fall on it: 0 in the alpha is a gray shoulder.
        up = smooth(.22, .80, m[:, 1]+.10*haze(p))
        return 1-dust*up*np.clip(.8+.25*drift(p), 0, 1)
    old = lambda p: (1-.10*smooth(-.4, 1., drift(p)))
    for b in sorted(set(label_part)):
        stock, inner = cloths.get(b, cloths[0])
        pick = f[front & (label_part == b)]
        if len(pick): add(stock, Mesh(x, n, pick, settled(x, n), g.uv).shade(old))
        pick = f[back & (label_part == b)]
        if len(pick):
            thick = CLOTH if b not in (4, 5) else .0012
            own = faced[pick].all(1) if b == 0 else np.full(len(pick), b == 3 and not q.hood)
            for cloth, some in ((stock, pick[own]), (inner, pick[~own])):
                if len(some): add(cloth, Mesh(x-n*thick, -n, some[:, ::-1], settled(x, -n), g.uv).shade(old))
    # Cut edges have a thickness and are turned under.
    for a, b in rims(f):
        if not (border[a] and border[b]): continue
        k = f[((f == a).any(1)) & ((f == b).any(1))]
        if not len(k): continue
        i = np.flatnonzero(((f == a).any(1)) & ((f == b).any(1)))[0]
        if not (front[i] or back[i]): continue
        stock = cloths.get(label_part[i], cloths[0])[0]
        way = np.cross(x[b]-x[a], fn[i]); way /= max(np.linalg.norm(way), 1e-9)
        c = x[f[i]].mean(0)
        if way@(c-x[a]) > 0: way = -way
        T = CLOTH if label_part[i] not in (4, 5) else .0012
        ring = np.array([x[a], x[b], x[b]+way*T*.35-n[b]*T*.5, x[a]+way*T*.35-n[a]*T*.5, x[b]-n[b]*T, x[a]-n[a]*T])
        nn = np.array([n[a]*.6+way*.8, n[b]*.6+way*.8, way, way, way*.8-n[b]*.6, way*.8-n[a]*.6])
        nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)
        add(stock, Mesh(ring, nn, [(0, 1, 2), (0, 2, 3), (3, 2, 4), (3, 4, 5)], .8, g.uv[[a, b, b, a, b, a]]).shade(.93))
    g.fine = (x, n)
    trimmings(g, x, n, sight, add, cloths)
    return out


def at_place(g, x, n, r, c):
    """Point and normal on the body of the coat, by row and column of its threads."""
    B = g.B
    r0, c0 = int(np.floor(r)), int(np.floor(c))
    u, v = r-r0, c-c0
    ids = [B[r0, c0], B[min(r0+1, B.shape[0]-1), c0], B[r0, min(c0+1, B.shape[1]-1)], B[min(r0+1, B.shape[0]-1), min(c0+1, B.shape[1]-1)]]
    if min(ids) < 0: return None
    w = [(1-u)*(1-v), u*(1-v), (1-u)*v, u*v]
    p = sum(a*x[i] for a, i in zip(w, ids)); m = sum(a*n[i] for a, i in zip(w, ids))
    return p, m/np.linalg.norm(m)


def seat(mesh, p, m, up=(0, 1, 0)):
    """Set a small thing that faces +Z onto the cloth."""
    z = m; xx = np.cross(up, z); xx /= max(np.linalg.norm(xx), 1e-9); y = np.cross(z, xx)
    M = np.stack([xx, y, z], 1)
    return mesh.like(mesh.p@M.T+p, mesh.n@M.T)


def patch(g, x, n, rows, cols, lift=.0045, thick=.0042, cuts=(2, 4), round_=.0):
    """A flap or a pocket: cloth that lies on the cloth and follows it."""
    nu, nv = cuts
    P, N, UV = [], [], []
    for a in np.linspace(0, 1, nu+1):
        for b in np.linspace(0, 1, nv+1):
            dip = round_*(1-a)*(abs(2*b-1)**4)
            got = at_place(g, x, n, rows[0]+(rows[1]-rows[0])*(a+dip*(1-a)), cols[0]+(cols[1]-cols[0])*b)
            if got is None: return None
            P.append(got[0]); N.append(got[1]); UV.append((2+.022*(cols[0]+(cols[1]-cols[0])*b), .022*(rows[0]+(rows[1]-rows[0])*a)))
    P, N, UV = map(np.array, (P, N, UV))
    edge = np.zeros((nu+1, nv+1), bool); edge[[0, -1]] = True; edge[:, [0, -1]] = True
    top = P+N*(lift+.0012*(~edge.ravel()))[:, None]
    i = np.arange(len(P)).reshape(nu+1, nv+1)
    q4 = np.stack([i[:-1, :-1], i[:-1, 1:], i[1:, 1:], i[1:, :-1]], -1).reshape(-1, 4)
    m = Mesh(top, N, tri(q4), 1., UV)
    loop = [*i[0, :], *i[1:, -1], *i[-1, :-1][::-1], *i[1:-1, 0][::-1]]
    parts = [m]
    for a, b in zip(loop, loop[1:]+loop[:1]):
        way = np.cross(top[b]-top[a], N[a]); way /= max(np.linalg.norm(way), 1e-9)
        if way@(top[a]-top.mean(0)) < 0: way = -way
        ring = np.array([top[a], top[b], P[b]+way*.0008-N[b]*.001, P[a]+way*.0008-N[a]*.001])
        parts.append(Mesh(ring, [way*.7+N[a]*.7, way*.7+N[b]*.7, way, way], [(0, 1, 2), (0, 2, 3)], 1., UV[[a, b, b, a]]).shade(.80))
    return join(parts)


def button(r=.0125, sides=8):
    a = np.arange(sides)*2*pi/sides
    ring = lambda rr, z: np.stack([rr*np.cos(a), rr*np.sin(a), 0*a+z], 1)
    P = np.concatenate([ring(r*.96, .0005), ring(r, .0030), ring(r*.80, .0044), [[0, 0, .0034]]])
    N = np.concatenate([ring(.9, -.2), ring(.8, .6), ring(.0, 1.), [[0, 0, 1.]]])
    N /= np.linalg.norm(N, axis=1, keepdims=True)
    t = []
    for k in range(sides):
        j = (k+1) % sides
        t += [(k, j, sides+j), (k, sides+j, sides+k), (sides+k, sides+j, 2*sides+j), (sides+k, 2*sides+j, 2*sides+k), (2*sides+k, 2*sides+j, 3*sides)]
    return Mesh(P, N, t, np.r_[np.full(sides, .6), np.full(sides, .2), np.full(sides+1, 1.)])


def trimmings(g, x, n, sight, add, cloths):
    q = g.q
    a0, a1, a2, a3, a4, a5, a6, a7, a8 = g.cols
    ra, R = g.rows
    wool = cloths[0][0]
    visible = lambda got: got is not None and sight.seen(got[0][None]+got[1][None]*.004, got[1][None])[0]
    horn = cloths.get("button", "bakelite")

    def put(r, c, size=.0125, up=(0, 1, 0), lift=.0008):
        got = at_place(g, x, n, r, c)
        if visible(got): add(horn, seat(button(size), got[0]+got[1]*lift, got[1], up))
    for r, c, size in q.sewn: put(r*R, c if c >= 0 else a8+c, size)
    for r0, r1, c0, c1, rnd in q.flaps:
        cc = (c0, c1) if c0 >= 0 else (a8+c1, a8+c0)
        spot = at_place(g, x, n, (r0+r1)/2*R, sum(cc)/2)
        ends = [at_place(g, x, n, (r0+r1)/2*R, c) for c in cc]
        if visible(spot) or any(map(visible, ends)):
            m = patch(g, x, n, (r0*R, r1*R), cc, round_=rnd, cuts=(1, 4))
            if m is not None: add(wool, m)
    if q.belt:
        r = g.belt_row
        for c in range(0, a8-1, 2):
            got = [at_place(g, x, n, r+.5, c+k) for k in (0, 1, 2)]
            if not any(map(visible, got)): continue
            m = patch(g, x, n, (r-.55, r+1.55), (c, c+2), lift=.006, cuts=(2, 2))
            if m is not None: add(wool, m)
    # The loop goes over the hook.
    i, j = g.loop
    top = g.home+[0, .004, 0]
    path = curve([x[i], x[i]*.45+top*.55+[-.001, 0, 0], top, x[j]*.45+top*.55, x[j]], 2)
    add(cloths.get("loop", wool), tube(path, .0016, n=4, e=1.))


# --- Into the shop ------------------------------------------------------------

WEST_WALL = -1.03
FIRST = -.75			# z of the first hook. The others follow to the north.
NAIL_AT = (WEST_WALL+NAIL[1], NAIL[0], -.42)
# Colour, how rough, sheet, metres of one repeat, pale rim. Cloth of 1965, dyed for winter.
WOOLS = {
    "wool_camel": ("a07a4e", 1., "blanket", .32, .40), "wool_teal": ("2b4549", 1., "blanket", .34, .40), "wool_navy": ("20283b", 1., "blanket", .30, .35),
    "gabardine": ("9c8a66", .85, "bedlinen", .30, .12), "wool_plum": ("492a31", 1., "blanket", .30, .40), "wool_black": ("201e1e", 1., "blanket", .30, .35),
    "fur": ("4a3322", 1., "chenille", .30, .75), "tweed": ("6d6351", 1., "upholstery", .26, .35), "scarf": ("b7a27c", .6, "bedlinen", .22, .30),
    "wool_green": ("37422e", 1., "blanket", .33, .40), "wool_grey": ("606267", 1., "blanket", .30, .40), "check": ("76563a", 1., "upholstery", .34, .35),
    "wool_char": ("34333a", 1., "blanket", .30, .40), "cardigan": ("88847a", 1., "knit", .20, .45), "lining": ("57473a", .55, "bedlinen", .35, .15),
    "slicker": ("c9961c", .24, "bedlinen", .80, 0.), "slicker_in": ("8f8259", .8, "bedlinen", .40, .10), "corduroy": ("4c3622", 1., "chenille", .12, .45),
}
CLOTHS = {
    "coat_01": {0: ("wool_camel", "lining")}, "coat_02": {0: ("wool_teal", "lining")}, "coat_03": {0: ("wool_navy", "lining"), "button": "brass"},
    "coat_04": {0: ("gabardine", "lining")}, "coat_05": {0: ("wool_plum", "lining")}, "coat_06": {0: ("cardigan", "cardigan"), "button": "porcelain"},
    "coat_07": {0: ("wool_black", "lining"), 3: ("fur", "fur")}, "coat_08": {0: ("tweed", "lining"), 5: ("scarf", "scarf")}, "coat_09": {0: ("wool_green", "lining")},
    "coat_10": {0: ("wool_grey", "lining")}, "coat_11": {0: ("check", "lining")}, "coat_12": {0: ("wool_char", "lining")},
}
FACES = dict(coat_06=640)


def cloth_stocks(shop):
    from stock import laid, linear, means
    known = means()
    for name, (hexa, rough, sheet, size, sheen) in WOOLS.items():
        want = linear(hexa)/np.maximum(np.asarray(known.get(sheet, [.25, .23, .2])), 1e-3)
        tint = np.where(want <= .0031308, want*12.92, 1.055*np.maximum(want, 1e-9)**(1/2.4)-.055)
        shop.stock(name, laid(sheet, (size, size), tint=tint, rough=rough, by="uv", sheen=sheen, worn="8d877a", wet=.85 if name == "slicker" else 0.))


def eyes():
    rng = np.random.default_rng(5)
    out = [(x, y, z) for x in (-.70, -.35, .2, .9, 1.7) for z in np.arange(-.45, -5.1, -.42) for y in (1.51, .95)]
    out += [(x, 1.51, z) for x in (.1, .4, .7) for z in (.4, 1.5)]
    return np.array(out)+rng.normal(0, .03, (len(out), 3))*[.4, 1, 1]


def to_wall(p, z):
    """From the room into the frame of a hook at z."""
    return np.stack([-(p[:, 2]-z), p[:, 1], p[:, 0]-WEST_WALL], 1)


def coats(shop, only=None):
    """Twelve things coat_01 .. coat_12, origin at the hook."""
    cloth_stocks(shop)
    everyone = [(garment(c), np.load(FALLS/(c["name"]+".npz"))["x"].astype(float)+[GAP*k, 0, 0]) for k, c in enumerate(COATS)]
    sight = Sight([(x, tri(g.faces)) for g, x in everyone], to_wall(eyes(), FIRST))
    sight.of = {g.name: x for g, x in everyone}
    for k, (g, x) in enumerate(everyone):
        if only and g.name not in only: continue
        g.home = np.array([GAP*k, *HOOK])
        fx = shop.fixture(g.name, (WEST_WALL+HOOK[1], HOOK[0], FIRST-GAP*k), 90, corner=.40)
        for stock, parts in sew(g, x, sight, CLOTHS[g.name], FACES.get(g.name, 850), seed=k).items():
            fx.add(stock, *[m.move(*-g.home) for m in parts])


def station_coat(target=STATION_FACES):
    """The amber coat of the station's own hall (tools/station/coats.py), as it fell there, in the frame of
    a hook: along the wall, up, out into the room. It is the same coat: when it is gone from here it hangs there."""
    for where in (HERE.parents[1]/"station/coat", HERE.parents[1]/"station"):
        if str(where) not in sys.path: sys.path.append(str(where))
    import coats as rail
    import finish
    import tidy
    from drop import HOOK as THERE
    from garment import arclen
    import cut
    cloth, x = rail.settled("coat_amber")
    at = np.array([THERE[0], THERE[1], rail.COATS["coat_amber"]["z"]])
    x = tidy.untangle(cloth, x, quiet=True)
    face, made = finish.Surface(cloth, x), finish.Build()
    finish.dome.__defaults__ = 1.25, 8		# Snaps with eight sides for twelve.
    kept = finish.cloth(made, face, target)
    finish.hems(made, face, kept)
    for sg, side in ((1, "front_l"), (-1, "front_r")):
        lie = finish.flap(made, face, side, (sg*.185, .53), .165, .066, "flap", nu=6, nv=3, turn=sg*.10)
        for u in (-.055, .055):
            q, off = lie(u, .050)
            finish.snap(made, face, side, q, off=off)
    for y in np.linspace(.135, .74, 6): finish.snap(made, face, "front_l", (0., y))
    for sg, side in ((1, "sleeve_l"), (-1, "sleeve_r")):
        lie = finish.flap(made, face, side, (.035, cut.SLEEVE-.046), .095, .028, "tab", nu=4, nv=2, lift=(.0022, .0024), r=.008)
        q, off = lie(-.035, .014)
        finish.snap(made, face, side, q, off=off)
        reach = cut.BOW+cut.LEAF-.018
        a = sg*(arclen()-.022/reach)
        finish.snap(made, face, "leaf", (reach*np.sin(a), cut.BOW-reach*np.cos(a)), r=.0060, h=.0022)
    finish.hanger(made, face, at)
    out = made.done()
    turned = lambda v: np.stack([-v[:, 2], v[:, 1], v[:, 0]], 1)
    whole = turned(x-at)+[0, NAIL[0], NAIL[1]], cloth.face
    return whole, turned(out["p"]-at)+[0, NAIL[0], NAIL[1]], turned(out["n"]), out["uv"]*1.73, out["f"], out["kind"]


def raincoat(shop):
    """The yellow one, a thing of its own that can be taken away, its nail and its puddle."""
    cloth_stocks(shop)
    home = np.array([0, *NAIL])
    whole, p, n, uv, f, kind = station_coat()
    sight = Sight([whole], to_wall(eyes(), NAIL_AT[2]))
    mid, way = p[f].mean(1), np.cross(p[f[:, 1]]-p[f[:, 0]], p[f[:, 2]]-p[f[:, 0]])
    way /= np.maximum(np.linalg.norm(way, axis=1, keepdims=True), 1e-12)
    flip = (way*n[f].sum(1)).sum(1) < 0
    f = np.where(flip[:, None], f[:, ::-1], f); way[flip] *= -1
    small = kind[f[:, 0]] > 0
    # Seen from one of the corners is seen, or the thinned cloth has holes along its folds.
    look = lambda sign: np.any([sight.seen(mid*.4+p[f[:, k]]*.6, sign*way, .007) for k in range(3)]+[sight.seen(mid, sign*way, .007)], axis=0)
    front, back = look(1), look(-1) & ~small
    soaked, stain = lumps(771, .16), lumps(772, .05)
    # Water has sunk to the hem, and every fold keeps its dirt.
    tone = 1-.24*smooth(1.30, .80, p[:, 1]+.10*soaked(p))-.07*np.clip(stain(p), 0, 1)
    fx = shop.fixture("raincoat", NAIL_AT, 90, moves=True, casts=False, corner=.40)

    def add(stock, some, side=1, back=0.):
        used, t = np.unique(some, return_inverse=True)
        t = t.reshape(-1, 3)[:, ::side]
        fx.add(stock, Mesh(p[used]-n[used]*back, n[used]*side, t, 1., uv[used], tone[used][:, None]).move(*-home))
    add("slicker", f[front & ~small])
    add("slicker_in", f[back], -1, .0012)
    add("steel", f[front & small])
    nail = shop.fixture("coat_nail", (WEST_WALL, NAIL[0], NAIL_AT[2]), 90)
    nail.add("iron", tube([(0, -.012, 0), (0, -.004, NAIL[1]*.7), (0, .006, NAIL[1]+.012)], .0026, n=6, caps=True), lathe([(0, 0), (.0056, 0, 0), (.0050, .0018, 0), (0, .0020)][::-1], 8, 0, axis="z").move(0, .006, NAIL[1]+.012))
    puddle(shop)


def wear(p, n):
    """For wear() of the plan: (grime, damp, worn) for points near the west wall. Dust lies
    where cloth looks up, and the yellow coat is wet."""
    p, n = np.atleast_2d(p), np.atleast_2d(n)
    out = np.zeros((len(p), 3))
    near = (p[:, 0] < -.50) & (p[:, 1] > .45) & (p[:, 1] < 1.80)
    old = near & (p[:, 2] < -.62)
    a, b = lumps(7, .11), lumps(8, .5)
    out[old, 2] = (.62*smooth(.20, .85, n[:, 1]+.12*a(p))*np.clip(.85+.25*b(p), 0, 1))[old]
    out[old, 0] = (.22*smooth(1.0, .55, p[:, 1]))[old]
    wet = near & (p[:, 2] > -.60) & (p[:, 2] < -.19)
    out[wet, 1] = (.55+.35*smooth(1.6, .7, p[:, 1])+.2*a(p))[wet]
    return np.clip(out, 0, 1)


def puddle(shop):
    """What ran off it. It lies against the wall and follows the boards to the sill of the doors."""
    from stock import laid
    fx = shop.fixture("puddle", corner=.3)
    line = curve([(-.90, 0, -.47), (-.80, 0, -.50), (-.66, 0, -.55), (-.50, 0, -.60), (-.36, 0, -.70), (-.27, 0, -.86), (-.24, 0, -1.02)], 5)
    n = len(line)
    way = np.gradient(line, axis=0); way /= np.linalg.norm(way, axis=1, keepdims=True)
    side = np.cross(way, [0, 1, 0])
    s = np.linspace(0, 1, n)
    wide = np.interp(s, [0, .10, .25, .42, .55, .66, .80, .93, 1], [.05, .17, .21, .13, .065, .085, .060, .040, .001])
    a, b = lumps(81, .13), lumps(82, .11)
    rows = []
    for u in (-1, -.93, -.5, 0, .5, .93, 1):
        w = wide*(1+.28*(a(line*1.) if u > 0 else b(line*1.)))
        p = line+side*(u*w)[:, None]
        p[:, 0] = np.maximum(p[:, 0], WEST_WALL+.016)
        p[:, 1] = .0004 if abs(u) == 1 else .0016
        rows.append(p)
    rows = np.array(rows)
    slope = np.array([-1, -.35, 0, 0, 0, .35, 1])
    nn = np.array([side*k*.5+[0, 1, 0] for k in slope]); nn /= np.linalg.norm(nn, axis=2, keepdims=True)
    from shapes import strip
    fx.add("water", strip(rows, nn, 1.))
    drops = [(-.62, -.36, .012), (-.95, -.86, .016), (-.44, -.47, .009), (-.70, -.74, .014), (-.18, -1.10, .010), (-.14, -.93, .007)]
    for k, (x, z, r) in enumerate(drops):
        t = np.arange(8)*2*pi/8
        ring = np.stack([x+r*np.cos(t)*(1+.2*np.sin(3*t+k)), 0*t+.0004, z+r*1.2*np.sin(t)], 1)
        fx.add("water", Mesh(np.concatenate([ring, [[x, .0016, z]]]), np.concatenate([np.stack([np.cos(t)*.5, 0*t+.8, np.sin(t)*.5], 1), [[0, 1, 0]]]), [(8, j, (j+1) % 8) for j in range(8)], 1.))


if __name__ == "__main__":
    if "fall" in sys.argv: fall()
