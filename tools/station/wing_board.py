"""Face of the tie-line board in the line room, one millimetre to the pixel.

Run with numpy, scipy and Pillow: python3 tools/station/wing_board.py
Writes to game/world/finishes:
  wing_board.png          2048 x 1164. Colour as the eye sees it, alpha is roughness.
  wing_board_relief.png   1024 x 584. Slopes in red and green, bare metal in blue,
                          alpha is the finish: 1 hammered enamel, .5 wrinkle, 0 plain.
  wing_hammer.png         256 square, 128 mm. The hammered enamel by itself: slopes,
                          tone of the flakes, and in alpha the grain of the wrinkle.
Everything is laid out in metres from the middle of the board, x to the right and
y up. wing_gear.py models plates, holders, keys and jacks over the same layout,
and world/patch_board.gd works them.
"""
from math import cos, pi, sin

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

from hall_papers import ROOT, border, noise, paper, rgb, smooth
from wing_letters import engrave, span

OUT = ROOT/"game/world/finishes"
ORIGINS = ("DAM", "SPUR", "GRANGE", "EAST", "DESK", "OLD")
RETURNS = ("SHERIFF", "FIRE", "TOWER", "MEDIC", "TAPE", "SHUNT")
COLORS = ("d7452a", "d79e31", "60ad74", "4f9fcb", "ddd2aa", "9a5377")
ROWS = [.255-.113*n for n in range(6)]
SOCKET, LAMP = .354, -.673
TEST, CUT, KEY = -.911, -.765, (.113, .066)
BACK, BACK_KEY = (.827, -.465), (.216, .086)
FIELD = (-.296, -.362, .298, .312)					# Wrinkled plate between the jacks.
WINDOW = (-.936, -.490, .616, -.412)				# Glass of the display line.
CHECK = (.084, .455, .624, .521)					# And of the one in the header.
PILOT = (.949, .486)
COUNTER = (.913, .094, .062)						# Middle, width and height of a FROM window.
CARDS = ((-.648, -.406), (.412, .836))
# Black laminate: left, foot, right, top and what is cut into it as text, x, y
# of the foot, height and anchor.
PLATES = {
    "name": (-.9950, .4240, -.5350, .5520, [("BELLWETHER", -.7650, .4655, .0450, "m")]),
    "title": (-.5150, .4240, .0580, .5520, [("EMERGENCY TIE LINES", -.2285, .4710, .0345, "m")]),
    "standby": (.6900, .4240, .9950, .5520, [("STANDBY DC", .9080, .4910, .0220, "r"), ("SWITCHBOARD • 02", .9080, .4560, .0142, "r")]),
    "test": (TEST-.0560, .3520, TEST+.0560, .3880, [("TEST", TEST, .3605, .0190, "m")]),
    "cut": (CUT-.0560, .3520, CUT+.0560, .3880, [("CUT", CUT, .3605, .0190, "m")]),
    "incoming": (-.6480, .3520, -.4060, .3880, [("INCOMING", -.5270, .3605, .0190, "m")]),
    "route": (-.2280, .3520, .2300, .3880, [("SELECT LINE ▸ ROUTE", 0, .3605, .0190, "m")]),
    "destination": (.4120, .3520, .8360, .3880, [("DESTINATION", .6240, .3605, .0190, "m")]),
    "from": (.8560, .3520, .9700, .3880, [("FROM", .9130, .3605, .0190, "m")]),
    "help": (-.9600, -.5550, .6400, -.5210, [("TEST TO LISTEN  /  CUT TO DISCONNECT  /  NEW ROUTES REPLACE EXISTING CONNECTIONS", -.1600, -.5468, .0168, "m")]),
    "release": (.7600, -.3995, .8940, -.3705, [("RELEASE", .8270, -.3925, .0150, "m")]),
}
# Two of them came later, with the colours the other way round.
PALE = ("help", "release")
SCREWS = [(a*1.030, b*.2885) for a in (-1, 1) for b in (-2, -1, 0, 1, 2)]+[(a*.515, b*.578) for b in (-1, 1) for a in (-1, 0, 1)]
# Figures of the counters lie under the glass of the display line, where nobody
# sees them: 0 to 9 and a dash.
FIGURES = (-.930, -.489, .0800, .0750)				# Left, foot, pitch, height.


class Face:
    """The sheet while it is painted."""
    def __init__(self):
        self.colour, self.rough = np.zeros((h, w, 3)), np.full((h, w), .5)
        self.depth, self.metal, self.kind = np.zeros((h, w)), np.zeros((h, w)), np.ones((h, w))


def lay(wide, high, across, down):
    """Clear the bench for a sheet of this size, in metres and in pixels."""
    global WIDE, HIGH, w, h, S, gx, gy, face
    WIDE, HIGH, w, h, S = wide, high, across, down, across/wide
    gx, gy = np.meshgrid((np.arange(w)+.5)/S-WIDE/2, HIGH/2-(np.arange(h)+.5)*HIGH/h)
    face = Face()


lay(2.121, 1.205, 2048, 1164)		# Inside the oak.


def window(x0, y0, x1, y1):
    """Slices of the sheet for a rectangle in metres, and its size in pixels."""
    a, b = round((x0+WIDE/2)*S), round((x1+WIDE/2)*S)
    c, d = round((HIGH/2-y1)*h/HIGH), round((HIGH/2-y0)*h/HIGH)
    return np.s_[c:d, a:b], b-a, d-c


def put(at, colour, rough, depth=0., metal=0., kind=0., cover=1.):
    k = np.broadcast_to(np.asarray(cover, float), face.rough[at].shape)
    face.colour[at] = face.colour[at]*(1-k[..., None])+colour*k[..., None]
    for key, value in (("rough", rough), ("metal", metal), ("kind", kind)):
        getattr(face, key)[at] = getattr(face, key)[at]*(1-k)+value*k
    face.depth[at] = face.depth[at]*(1-k)+depth


def strokes(count, where, long, wide, seed, aim=None):
    """Mask of short scratches. where() gives a point, aim() a direction."""
    r = np.random.default_rng(seed)
    page = Image.new("L", (w*2, h*2), 0)
    d = ImageDraw.Draw(page)
    for _ in range(count):
        x, y = where(r)
        a = aim(x, y, r) if aim else r.uniform(0, pi)
        size = r.uniform(*long)
        bow = r.normal(0, .12)*size
        pts = [((x+cos(a)*t*size-sin(a)*bow*t*t+WIDE/2)*S*2, (HIGH/2-(y+sin(a)*t*size+cos(a)*bow*t*t))*h/HIGH*2) for t in np.linspace(0, 1, 7)]
        d.line(pts, int(255*r.uniform(.25, 1.)), max(1, round(r.uniform(*wide)*S*2)))
    return np.asarray(page.resize((w, h), Image.BOX), float)/255


def far(cx, cy, hx=0., hy=0.):
    """Distance from a rectangle, in metres."""
    return np.hypot(np.maximum(abs(gx-cx)-hx, 0), np.maximum(abs(gy-cy)-hy, 0))


# --- Paint --------------------------------------------------------------

def panel():
    """Hammered enamel, and thirty-six years of hands on it."""
    cloud, fine, spots = noise(w, h, 420, 11), noise(w, h, 60, 12, 5), noise(w, h, 15, 13, 4)
    paint = rgb("646f62")*(1+.16*(cloud-.5)+.10*(fine-.5))[..., None]
    # Smoke and grease have browned it, most of all high up.
    brown = .20+.30*smooth(-.2, .6, gy)*cloud
    paint = paint*(1-brown[..., None])+paint*rgb("c3a57a")*1.18*brown[..., None]
    rough = .37+.10*(fine-.5)
    # Things that sit on the panel collect dirt all round, and dust on top.
    solid = np.full((h, w), 9.)
    for x0, y0, x1, y1, _ in PLATES.values(): solid = np.minimum(solid, far((x0+x1)/2, (y0+y1)/2, (x1-x0)/2, (y1-y0)/2))
    for y in ROWS:
        for x, hx, hy in ((TEST, .068, .044), (CUT, .068, .044), (sum(CARDS[0])/2, .124, .043), (sum(CARDS[1])/2, .215, .043), (COUNTER[0], .056, .041)): solid = np.minimum(solid, far(x, y, hx, hy))
        for x, r in ((-SOCKET, .030), (SOCKET, .030), (LAMP, .017)): solid = np.minimum(solid, np.maximum(np.hypot(gx-x, gy-y)-r, 0))
    for x0, y0, x1, y1 in (FIELD, (WINDOW[0]-.018, WINDOW[1]-.014, WINDOW[2]+.018, WINDOW[3]+.014), (CHECK[0]-.014, CHECK[1]-.014, CHECK[2]+.014, CHECK[3]+.014)): solid = np.minimum(solid, far((x0+x1)/2, (y0+y1)/2, (x1-x0)/2, (y1-y0)/2))
    solid = np.minimum(solid, far(*BACK, .125, .060))
    drift = noise(w, h, 130, 15, 5)
    grime = .62*np.exp(-solid/.0020)*(.35+fine)+.42*np.exp(-solid/.0075)*smooth(.45, .80, drift)*(.4+fine)
    grime += .40*np.exp(-np.minimum(WIDE/2-abs(gx), HIGH/2-abs(gy))/.007)*(.2+drift)
    paint = paint*(1-np.clip(grime, 0, .82))[..., None]+rgb("1b1711")*np.clip(grime, 0, .82)[..., None]
    rough = rough+.25*np.clip(grime, 0, 1)
    # Hands: beside the keys, round the jacks on the right, at the foot of the panel.
    held = np.zeros((h, w))
    for y in ROWS:
        for x in (TEST, CUT): held += .55*np.exp(-(far(x, y-.012, .055, .030)/.020)**2)
        held += 1.0*np.exp(-(np.hypot((gx-SOCKET+.012)/1.15, gy-y+.012)/.056)**2)+.45*np.exp(-(np.hypot(gx+SOCKET-.006, gy-y+.008)/.048)**2)
    held += .9*np.exp(-(far(BACK[0], BACK[1], .10, .045)/.030)**2)
    held = np.clip(held, 0, 1)*(.45+.75*noise(w, h, 90, 14))
    paint *= (1-.10*held)[..., None]
    rough -= .15*held
    # Worn through where fingers and plugs come back to: primer first, then steel.
    lost = held*.60+.22*(spots-.5)+.34*(fine-.5)+.20*(drift-.5)
    for x, y in SCREWS: lost += .42*np.exp(-(np.hypot(gx-x, gy-y)/.013)**2)
    lost += .50*np.exp(-np.minimum(WIDE/2-abs(gx), HIGH/2-abs(gy))/.010)*fine
    primer, steel = smooth(.60, .66, lost), smooth(.70, .77, lost)
    # Plugs that missed. Somebody was in a hurry, or it was dark.
    near = lambda r: (lambda c, a, d: (SOCKET+d*cos(a), c+d*sin(a)))(ROWS[r.integers(6)], r.normal(-2.3, .9), .031+abs(r.normal(0, .020)))
    def toward(x, y, r):
        row = min(ROWS, key=lambda v: abs(v-y))
        return np.arctan2(row-y, SOCKET-x)+r.normal(0, .55)
    hits = strokes(210, near, (.006, .030), (.0004, .0011), 21, toward)
    left = lambda r: (lambda c, a, d: (-SOCKET+d*cos(a), c+d*sin(a)))(ROWS[r.integers(6)], r.uniform(0, 2*pi), .031+abs(r.normal(0, .016)))
    hits = np.maximum(hits, strokes(60, left, (.005, .020), (.0004, .0009), 22))
    keys = lambda r: ((TEST, CUT)[r.integers(2)]+r.normal(0, .05), ROWS[r.integers(6)]-.050+r.normal(0, .004))
    hits = np.maximum(hits, .8*strokes(90, keys, (.006, .030), (.0004, .0009), 23, lambda x, y, r: r.normal(0, .35)))
    anywhere = lambda r: (r.uniform(-1.04, 1.04), r.uniform(-.58, .58))
    long_ = strokes(70, anywhere, (.02, .16), (.0004, .0008), 24, lambda x, y, r: r.normal(-.6, .8))
    fresh = np.clip(hits*1.25, 0, 1)
    thin = np.clip(.55*long_+.5*fresh, 0, 1)
    paint = paint*(1-.55*thin[..., None])+rgb("9aa294")*.92*.55*thin[..., None]
    paint = paint*(1-primer[..., None])+rgb("8a8066")*(.70+.5*spots)[..., None]*primer[..., None]
    metal = np.clip(np.maximum(steel, smooth(.62, .95, fresh)), 0, 1)
    rust = smooth(.50, .72, noise(w, h, 24, 31, 4))*metal
    iron = rgb("8b8a83")*(.62+.55*spots)[..., None]
    iron = iron*(1-.62*rust[..., None])+rgb("5b4029")*.62*rust[..., None]
    paint = paint*(1-metal[..., None])+iron*metal[..., None]
    rough = np.where(metal > 0, rough*(1-metal)+(.34+.3*rust)*metal, rough+.10*primer)
    # Dust that has run down with damp, and one long dribble that nobody wiped.
    run = smooth(.62, .92, noise(w, 1, 9, 41, 3))*np.ones((h, 1))
    run = run*smooth(.55, .85, noise(w, h, 200, 42))*.10
    x = .705+.0035*np.sin(gy*31)
    run += .30*np.exp(-((gx-x)/.0022)**2)*smooth(-.36, -.30, gy)*smooth(.33, .30, gy)*(.4+.8*fine)
    paint = paint*(1-run[..., None])+rgb("2b241a")*run[..., None]
    # Two plugged holes and the shadow of a plate that is gone.
    ghost = smooth(.0012, 0., far(-.080, -.5745+.0, .062, .0135))
    paint *= (1+.10*ghost)[..., None]
    face.colour[:], face.rough[:] = paint, np.clip(rough, .2, .9)
    face.metal[:] = np.clip(metal-.7*rust, 0, 1)
    # The sheet steel under it is not quite flat, and the lamp breaks up over it.
    wave = noise(w, h, 74, 51, 2)-.5+1.1*(noise(w, h, 210, 52, 2)-.5)
    face.depth[:] = .0022*wave-.00016*primer-.00010*steel-.00022*fresh-.00008*long_
    face.kind[:] = 1-np.clip(primer+metal, 0, 1)


def laminate(x0, y0, x1, y1, lines, seed, ground="1a1a18", core="cdbf9b", rough=.40):
    """Black sheet with a cream core, cut by a pantograph and screwed down."""
    at, n, m = window(x0, y0, x1, y1)
    cut = engrave(n, m, [(text, (x-x0)*S, (y1-y)*h/HIGH, size*S, max(1.5, size*S*.155), anchor) for text, x, y, size, anchor in lines], .2, seed)
    cloud, fine = noise(n, m, 90, seed), noise(n, m, 14, seed+1, 4)
    page = np.ones((m, n, 3))*rgb(ground)*(1+.5*(cloud-.5))[..., None]
    r = np.random.default_rng(seed)
    hair = nd.gaussian_filter(r.standard_normal((m, n)), (.45, 16))
    hair = smooth(2., 4., hair/hair.std())
    page += .10*hair[..., None]
    paint = rgb(core)*(.80+.34*(fine-.5))[..., None]*(1-.20*smooth(.56, .80, cloud))[..., None]
    page = page*(1-cut[..., None])+paint*cut[..., None]
    edge = border(n, m)
    rim = smooth(2.4, .9, edge)
    page = page*(1-rim[..., None])+rgb(core)*.58*(.5+.7*fine)[..., None]*rim[..., None]
    film = .05+.12*smooth(.45, .8, noise(n, m, 50, seed+5))+.20*np.exp(-np.mgrid[0:m, 0:n][0]/5.)
    page = page*(1-film[..., None])+rgb("75694f")*.62*film[..., None]
    for cx in (.0085, x1-x0-.0085):
        for cy in ((.0085, y1-y0-.0085) if y1-y0 > .06 else ((y1-y0)/2,)):
            q = np.hypot(np.arange(n)[None]-cx*S, np.arange(m)[:, None]-cy*S)
            page *= (1-.55*np.exp(-(np.maximum(q-3.4, 0)/2.2)**2))[..., None]
    put(at, np.clip(page, 0, 1), np.clip(rough+.10*(cloud-.5)+.35*film+.30*cut+.2*hair, .2, .9), -.0006*cut)


def designation(x0, x1, y, number, name, seed, chip=None):
    """Card in its holder: lettered with a pen along a template, under celluloid."""
    y0, y1 = y-.040, y+.040
    at, n, m = window(x0, y0, x1, y1)
    page = paper(n, m, ("cfc9b8", "c8c2b0", "d3cdbd")[seed % 3], seed, .36, 1+seed % 2)
    tall = .0290 if chip else .0330
    pen = [(name, .067*S if chip else .098*S, m*.5+tall*S/2, tall*S, tall*.152*S)]
    if chip: pass
    else: pen.append((number, .0140*S, m*.5+.0120*S, .0240*S, .0036*S))
    lines = engrave(n, m, pen, .15, seed)
    dry = 1-.35*smooth(.52, .8, noise(n, m, 26, seed+3, 4))
    page = page*(1-(lines*dry)[..., None]*.93)+rgb("1d1a18")*(lines*dry)[..., None]*.93
    v, u = np.mgrid[0:m, 0:n]
    if chip:
        # A square of the colour of the cord, enamelled in the shop.
        a, b = .0050*S, .0560*S
        inside = smooth(0, 1.2, np.minimum(np.minimum(u-a, b-u), np.minimum(v-.0065*S, m-.0065*S-v)))
        worn = smooth(.76, .82, noise(n, m, 16, seed+7, 5)+.16*np.exp(-np.minimum(np.minimum(u-a, b-u), np.minimum(v-.0065*S, m-.0065*S-v))/3.))
        tone = rgb(chip)
        tone = (tone*.80+tone@np.array([.3, .5, .2])*.20)*.84
        tint = tone*(.86+.30*(noise(n, m, 40, seed+8)-.5))[..., None]
        figure = engrave(n, m, [(number, (a+b)/2, m*.5+.0165*S, .0330*S, .0056*S, "m")], 0, seed)
        dark = rgb("191614") if tone@np.array([.3, .59, .11]) > .50 else rgb("d8ccaa")
        tint = tint*(1-figure[..., None])+dark*figure[..., None]
        tint = tint*(1-worn[..., None]*.8)+rgb("a4987a")*worn[..., None]*.8
        page = page*(1-inside[..., None])+tint*inside[..., None]
        page *= (1-.35*np.exp(-(np.maximum(abs(u-b), 0)/1.2)**2))[..., None]
    else:
        page *= (1-.55*smooth(1.6, .6, abs(u-.0830*S))*(v > .012*S)*(v < m-.012*S))[..., None]
    # The celluloid has gone dull, has been wiped with a sleeve and has lifted at an end.
    r = np.random.default_rng(seed+50)
    wiped = nd.gaussian_filter(r.standard_normal((m, n)), (.6, 22))
    wiped = smooth(1.6, 3.4, wiped/wiped.std())
    page = page*np.array([.98, .96, .89])
    haze = .05+.10*smooth(.4, .8, noise(n, m, 70, seed+9))+.10*wiped
    edge = np.minimum(np.minimum(u, n-1-u), np.minimum(v, m-1-v)).astype(float)
    haze += .25*np.exp(-edge/3.)
    page = page*(1-haze[..., None])+rgb("857a62")*.80*haze[..., None]
    page *= (1-.35*np.exp(-edge/1.6))[..., None]
    prints = smooth(.62, .74, noise(n, m, 34, seed+12, 3))
    put(at, np.clip(page, 0, 1), np.clip(.54+.10*haze-.06*prints+.12*wiped, .1, .8))


def keycap(x, y, wide, high, text, size, seed, ground, letters, worn, stroke=.17):
    """Moulded cap. A finger has been on the middle of it since 1961."""
    at, n, m = window(x-wide/2, y-high/2, x+wide/2, y+high/2)
    v, u = np.mgrid[0:m, 0:n]
    q = np.hypot((u-n*(.5+.03*sin(seed)))/(.42*n), (v-m*.56)/(.46*m))+.18*(noise(n, m, 50, seed)-.5)
    middle = smooth(1.25, .45, q)
    fine = noise(n, m, 12, seed+1, 4)
    base = rgb(ground)*(1+.10*(noise(n, m, 60, seed+2)-.5))[..., None]
    grime = (1-middle)*(.20+.22*(noise(n, m, 26, seed+3, 5)-.3))+.34*np.exp(-border(n, m)/3.2)
    page = base*(1-grime[..., None])+rgb("2a2219")*grime[..., None]
    cut = engrave(n, m, [(text, n/2, m/2+size*S/2, size*S, size*S*stroke, "m")], .1, seed)
    held = cut*(1-worn*middle*smooth(.40, .75, noise(n, m, 18, seed+5, 4)))
    page = page*(1-held[..., None])+rgb(letters)*(.85+.3*(fine-.5))[..., None]*held[..., None]
    put(at, np.clip(page, 0, 1), np.clip(.40-.17*middle+.30*grime+.18*cut, .16, .9), -.0004*cut)


# Which cord has hung where, and for how long: from the origin, to the return.
HUNG = ((0, 0, 1.), (1, 2, .85), (3, 3, .80), (4, 4, .42), (2, 1, .34), (5, 5, .55), (0, 2, .22))


def hang(src, dst):
    """The lowest cords rest on the plate. This is where one of them lies, on the
    curve that patch_board.gd hangs it from."""
    a, b = np.array([-SOCKET, ROWS[src]]), np.array([SOCKET, ROWS[dst]])
    bow = np.array([.057, -.158-.013*src])
    t = np.linspace(0, 1, 60)[:, None]
    while bow[1] < -.040 and ((1-t)**3*a+3*(1-t)**2*t*(a+bow)+3*(1-t)*t*t*(b+bow*[-1, 1])+t**3*b)[:, 1].min() < -.392: bow[1] += .006
    return (1-t)**3*a+3*(1-t)**2*t*(a+bow)+3*(1-t)*t*t*(b+bow*[-1, 1])+t**3*b


def rubbing(n, m):
    """Where cords have swung against the plate for thirty-six years: bundles of
    broken arcs, dense where they touch and thin above and below."""
    x0, y0, x1, y1 = FIELD
    r = np.random.default_rng(407)
    zoom = 3
    total = np.zeros((m, n))
    for src, dst, much in HUNG:
        line = hang(src, dst)
        page = Image.new("L", (n*zoom, m*zoom), 0)
        d = ImageDraw.Draw(page)
        for _ in range(int(44*much)+10):
            # A plug that is let go of swings, and its cord goes up at both ends.
            off = r.normal(0, .0060)+abs(r.normal(0, .0060))*(r.random() < .3)
            tip = r.normal(0, .010)
            t = np.linspace(-.5, .5, len(line))
            way = line+np.stack([0*t, off+tip*t+.020*off/.006*t*t*.25], 1)
            a = r.integers(0, len(line)-14); b = min(len(line), a+int(abs(r.normal(20, 13)))+5)
            pts = [((x-x0)*S*zoom, (y1-y)*S*zoom) for x, y in way[a:b]]
            d.line(pts, int(255*r.uniform(.10, .62)), max(1, round(r.uniform(.0004, .0016)*S*zoom)), joint="curve")
        total = np.maximum(total, total*.6+much*np.asarray(page.resize((n, m), Image.BOX), float)/255)
    return np.clip(total, 0, 1)


def field():
    """Wrinkle enamel between the jacks, with a line engraved for every pair."""
    x0, y0, x1, y1 = FIELD
    at, n, m = window(*FIELD)
    cloud, fine = noise(n, m, 160, 401), noise(n, m, 10, 402, 4)
    page = np.ones((m, n, 3))*rgb("23231f")*(1+.45*(cloud-.5)+.35*(fine-.5))[..., None]
    zoom = 4
    mask = Image.new("L", (n*zoom, m*zoom), 0)
    d = ImageDraw.Draw(mask)
    for y in ROWS:
        v = (y1-y)*S*zoom
        a, b = (-.254-x0)*S*zoom, (.254-x0)*S*zoom
        d.line((a, v, b, v), 255, round(.0017*S*zoom))
        for c in (a, b): d.ellipse((c-.0052*S*zoom, v-.0052*S*zoom, c+.0052*S*zoom, v+.0052*S*zoom), fill=255)
    cut = np.asarray(mask.resize((n, m), Image.BOX), float)/255
    fade = 1-.45*smooth(.45, .75, noise(n, m, 60, 403, 4))
    page = page*(1-cut[..., None])+rgb("9b8f70")*(cut*fade)[..., None]+page*(cut*(1-fade))[..., None]
    dust = .10+.16*smooth(.40, .8, noise(n, m, 90, 406))
    page = page*(1-dust[..., None])+rgb("6b6557")*.62*dust[..., None]
    # The cords hang against it. They have taken the tops off the wrinkles.
    v, u = np.mgrid[0:m, 0:n]
    arcs = rubbing(n, m)*(.62+.6*noise(n, m, 36, 408, 4))
    polish = np.clip(1.25*nd.gaussian_filter(arcs, 5.)+.55*arcs, 0, 1)
    page = page*(1-.62*arcs[..., None])+rgb("8c8674")*(.8+.4*fine)[..., None]*.62*arcs[..., None]
    edge = border(n, m)
    bare = smooth(.55, .8, np.exp(-edge/3.)+.45*(fine-.5))
    page = page*(1-bare[..., None])+rgb("8b8a80")*.8*bare[..., None]
    put(at, np.clip(page, 0, 1), np.clip(.62-.24*polish+.15*dust-.2*bare, .25, .9), -.0004*cut, bare*.8, .5*(1-bare)*(1-cut)*(1-.55*polish))


def bezel(x0, y0, x1, y1, t, seed, tint="1b1b19", rough=.42):
    """Frame of black bakelite or painted steel round a window."""
    at, n, m = window(x0-t, y0-t, x1+t, y1+t)
    edge = border(n, m)
    fine = noise(n, m, 16, seed, 4)
    page = np.ones((m, n, 3))*rgb(tint)*(1+.4*(noise(n, m, 70, seed+1)-.5))[..., None]
    lip = smooth(.42, .85, np.exp(-abs(edge-t*S)/1.6)*.9+.5*(fine-.5))+smooth(.5, .9, np.exp(-edge/1.6)+.4*(fine-.5))*.6
    page = page*(1-.5*lip[..., None])+rgb("77736a")*.5*lip[..., None]
    dust = .22*np.exp(-np.mgrid[0:m, 0:n][0]/6.)+.10*smooth(.5, .8, noise(n, m, 40, seed+2))
    page = page*(1-dust[..., None])+rgb("75694f")*.62*dust[..., None]
    page = np.where((edge > t*S)[..., None], rgb("0b0b0a"), page)
    put(at, np.clip(page, 0, 1), np.clip(rough+.2*dust, .1, .9), 0., .25*lip)


def figures():
    """Drums of the counters: cream figures on black."""
    x0, y0, pitch, high = FIGURES
    for k, text in enumerate("0123456789-"):
        at, n, m = window(x0+k*pitch, y0, x0+(k+1)*pitch, y0+high)
        page = np.ones((m, n, 3))*rgb("171614")*(1+.5*(noise(n, m, 30, 600+k)-.5))[..., None]
        size = .0440*S
        cut = engrave(n, m, [(text, n/2, m/2+size/2, size, size*.165, "m")], 0, 610+k)
        page = page*(1-cut[..., None])+rgb("ddcda2")*(.86+.25*(noise(n, m, 14, 620+k, 4)-.5))[..., None]*cut[..., None]
        put(at, np.clip(page, 0, 1), .5)


def hammer():
    """Hammered enamel: round, shallow dimples with a soft rim, no two of one size,
    that touch and run into one another. Slopes are a share of .62."""
    n = 256
    r = np.random.default_rng(77)
    pts, count = np.zeros((2400, 3)), 0
    for q in r.uniform((0, 0, 5.2), (n, n, 7.6), (26000, 3)):
        off = abs(pts[:count, :2]-q[:2])
        if (np.hypot(*np.minimum(off, n-off).T) > .48*(pts[:count, 2]+q[2])).all(): pts[count] = q; count += 1
    y, x = np.mgrid[0:n, 0:n]
    deep, tone = np.zeros((n, n)), np.zeros((n, n))
    for px, py, size in pts[:count]:
        dx, dy = abs(x-px), abs(y-py)
        d = np.hypot(np.minimum(dx, n-dx), np.minimum(dy, n-dy))/(.56*size)
        bowl = np.exp(-d**2*1.25)
        deep += bowl*size*r.uniform(.75, 1.1); tone += bowl*r.uniform(-1, 1)
    deep = nd.gaussian_filter(deep, .5, mode="wrap")
    ly, lx = (nd.sobel(deep, axis=k, mode="wrap")/8 for k in (0, 1))
    # Mean slope of the walls of a dimple is about one in eight.
    k = .5*.135/.62/np.sqrt((lx**2+ly**2).mean())
    lx, ly = -lx*k, -ly*k
    tone = .5+.16*tone+.10*(nd.gaussian_filter(r.standard_normal((n, n)), .7, mode="wrap")/.4)*.5
    # Wrinkle: a net of fine folds.
    a, b = (nd.gaussian_filter(r.standard_normal((n, n)), s, mode="wrap") for s in (1.5, 4.))
    fold = 1-abs(a/a.std()+.4*b/b.std())
    fold = np.clip(.5+.35*fold, 0, 1)
    sheet = np.stack([.5-lx, .5+ly, np.clip(tone, 0, 1), fold], -1)
    Image.fromarray((np.clip(sheet, 0, 1)*255+.5).astype("u1"), "RGBA").save(OUT/"wing_hammer.png", optimize=True)


def store(name, half):
    """Colour and roughness at full size, slopes, bare metal and finish at half."""
    ly, lx = np.gradient(nd.gaussian_filter(face.depth, .6), HIGH/h, WIDE/w)
    colour = np.concatenate([np.clip(face.colour, 0, 1), np.clip(face.rough, 0, 1)[..., None]], -1)
    Image.fromarray((colour*255+.5).astype("u1"), "RGBA").save(OUT/f"{name}.png", optimize=True)
    # Slopes lean away from the higher side. A row further down is lower on the board.
    relief = np.stack([np.clip(.5-.5*lx, 0, 1), np.clip(.5+.5*ly, 0, 1), np.clip(face.metal, 0, 1), np.clip(face.kind, 0, 1)], -1)
    small = np.stack([np.asarray(Image.fromarray(relief[..., k].astype("f4")).resize(half, Image.BOX)) for k in range(4)], -1)
    Image.fromarray((small*255+.5).astype("u1"), "RGBA").save(OUT/f"{name}_relief.png", optimize=True)


def build():
    panel()
    field()
    for k, (name, (x0, y0, x1, y1, lines)) in enumerate(PLATES.items()):
        # The three that hang close under the lamp shone in everybody's eyes until
        # somebody took steel wool to them.
        laminate(x0, y0, x1, y1, lines, 200+13*k, *(("bcae89", "1b1a17") if name in PALE else ()), rough={"name": .72, "title": .80, "route": .76}.get(name, .42))
    bezel(*WINDOW, .016, 301)
    bezel(*CHECK, .012, 311)
    face.rough[window(*CHECK)[0]] = .10
    for i, y in enumerate(ROWS):
        designation(*CARDS[0], y, str(i+1), ORIGINS[i], 500+7*i, COLORS[i])
        designation(*CARDS[1], y, "0"+str(i+1), RETURNS[i], 560+7*i)
        for x, seed in ((TEST, 0), (CUT, 40)): bezel(x-KEY[0]/2-.0015, y-KEY[1]/2-.0015, x+KEY[0]/2+.0015, y+KEY[1]/2+.0015, .0085, 320+seed+i)
        keycap(TEST, y, *KEY, "TEST", .0255, 700+9*i, "c6c0af", "1c1a17", .45)
        keycap(CUT, y, *KEY, "CUT", .0270, 760+9*i, "24221f", "cfc7b0", .40)
        x, wide, high = COUNTER
        bezel(x-wide/2, y-high/2, x+wide/2, y+high/2, .0085, 360+i)
    bezel(BACK[0]-BACK_KEY[0]/2-.0015, BACK[1]-BACK_KEY[1]/2-.0015, BACK[0]+BACK_KEY[0]/2+.0015, BACK[1]+BACK_KEY[1]/2+.0015, .0100, 390)
    keycap(*BACK, *BACK_KEY, "STEP BACK", .0250, 820, "98927c", "1a1916", .34)
    figures()
    store("wing_board", (1024, 584))
    hammer()
    for name in ("wing_board", "wing_board_relief", "wing_hammer"):
        print(f"{name}.png  {(OUT/(name+'.png')).stat().st_size/1e6:.2f} MB")


if __name__ == "__main__":
    build()
