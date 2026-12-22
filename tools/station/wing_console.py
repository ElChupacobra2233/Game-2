"""Spillway console of the line room: the sheet on its sloping face, and the model.

Run with numpy, scipy, Pillow and mitsuba: python3 tools/station/wing_console.py
Writes
  game/world/finishes/wing_console.png         2048 x 1176. Colour as the eye sees it,
                                               alpha is roughness.
  game/world/finishes/wing_console_relief.png  1024 x 588. Slopes in red and green, bare
                                               metal in blue, and in alpha how much of
                                               the lamps behind the face comes through.
  game/desk/spillway.glb                       one node per stock of each part, named
                                               part__stock, in the frame of the console
The face is laid out in metres from its middle, x to the right and y up. Those are
the places by which game/desk/telemetry.gd finds the keys and the rows of routes.
Parts that move stand in a frame of their own on that face, +Z towards the operator.
"""
from math import cos, degrees, pi, sin

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

import hall_set as shop
import wing_board as art
from hall_papers import SANS, TYPE, border, font, noise, paper, rgb, smooth
from hall_set import ROOT, Fixture, rubs
from hall_shapes import Mesh, box, bump, curve, dirt, join, lathe, lumps, mitred, plate, rounded, run, tube
from wing_board import bezel, far, keycap, laminate, put, strokes, window
from wing_letters import engrave, span
from wing_set import sheltered

MODEL = ROOT/"game/desk/spillway.glb"
WIDE, HIGH = 1.426, 1.426*1176/2048
ORIGIN, TILT = (0, 1.148, .151), -.286
FACE = (.6970, .3930)								# Half of what lies inside the rim.
ROUTES = ("HOLD", "NORTH", "MILL", "SOUTH")
AREAS = ("PRESSURE RISES", "RIDGE CUT", "PACKING SPUR", "EAST BANK CAMP")
ROWS = [.164-.072*i for i in range(4)]
KEYS = [(-.511+.250*i, -.211, .185, .071) for i in range(4)]+[(.510, -.212, .159, .067), (.541, .321, .163, .050)]
DIAL = (-.469, .106, .1340)							# Middle and half width of the printed disc.
METER, PIVOT = (-.125, .150, .245, .106), (-.125, .0409)
GLASS = ((-.411, -.074, .165, .043), (-.125, .056, .191, .043), (0, -.313, 1.248, .055))
WATCH, SPILL = (-.2515, -.0385, .0015, .0025), (-.2515, -.0885, .0015, -.0475)
HAZARD = (.3905, -.2680, .6315, -.1220)
OCHRE = "c39a45"
# Black laminate, with what is cut into it as text, x, y of the foot, height,
# anchor and, if it is not cream, the colour it is filled with.
PLATES = {
    "name": (-.6500, .2880, -.2180, .3640, [("BELLWETHER", -.6330, .3110, .0290, "l"), ("HYDRO", -.2350, .3110, .0290, "r", OCHRE)]),
    "panel": (-.2060, .2880, .0230, .3640, [("SPILL CONTROL", -.1900, .3310, .0170, "l"), ("PANEL 04", -.1900, .3030, .0130, "l")]),
    "lamps": (.0350, .2880, .3990, .3640, [("LINE", .0880, .2950, .0132, "m"), ("BATTERY", .2160, .2950, .0132, "m"), ("ALARM", .3440, .2950, .0132, "m")]),
    "head": (-.6300, -.0900, -.5080, -.0580, [("HEAD  m", -.5690, -.0820, .0160, "m", OCHRE)]),
    "change": (-.2620, .2260, .0120, .2540, [("CHANGE  /  m PER MIN", -.1250, .2332, .0136, "m", OCHRE)]),
    "flow": (.0520, -.1000, .6390, .2580, [("FLOW ROUTING", .0680, .2205, .0200, "l", OCHRE), ("WHITE = ACTIVE", .6220, .2235, .0120, "r")]),
    "bank": (-.6340, -.2690, .3660, -.1210, [(str(j+1), KEYS[j][0]-.0860, -.1535, .0160, "m", OCHRE) for j in range(4)]),
}
SCREWS = [(s*.6800, y) for s in (-1, 1) for y in (-.1250, .1250, .3760)]+[(x, .3780) for x in (-.3400, 0, .3400)]
# Pilots: name, place and size of the cap. world/wing_pilots.gdshader counts them.
PILOTS = [("Mains", .088, .333, 1.), ("Battery", .216, .333, 1.), ("Alarm", .344, .333, 1.), ("Ready", .436, .321, .78)]
PILOTS += [("Route"+str(i), .149, ROWS[i], 1.) for i in range(4)]+[("Route"+str(i), KEYS[i][0], -.146, .78) for i in range(4)]
ORDER = ["Mains", "Battery", "Alarm", "Ready", "Route0", "Route1", "Route2", "Route3", "Selected"]
# Labels of the doors lie on the sheet under the glass of the long display,
# where nobody sees them: left edge, width and text.
LABELS = {"tag": (-.6150, .3210, "DISCONNECT BEFORE SERVICE", "9c875a", "1b1a17"), "standby": (-.2850, .2670, "BATT.  /  24 V  DC", "a59a7e", "1b1a17"),
          "service": (-.0100, .2210, "B.H.D.  /  REMOTE 04", "1c1c1a", "cdbf9b")}


# --- Sheet --------------------------------------------------------------

def tone_of(at, much):
    """How much light the lamps behind the face send through here."""
    art.face.kind[at] = much


def fascia():
    """Light grey enamel. It was bright once. Smoke, damp and sleeves have been at it."""
    w, h, S, gx, gy = art.w, art.h, art.S, art.gx, art.gy
    cloud, fine, spots = noise(w, h, 520, 811), noise(w, h, 70, 812, 5), noise(w, h, 17, 813, 4)
    drift = noise(w, h, 170, 815, 5)
    paint = rgb("8d8c7e")*(1+.13*(cloud-.5)+.07*(fine-.5))[..., None]
    brown = .12+.42*smooth(-.15, .45, gy)*cloud
    paint = paint*(1-brown[..., None])+paint*rgb("c9a878")*1.16*brown[..., None]
    rough = .46+.10*(fine-.5)
    solid = np.full((h, w), 9.)
    blocks = [v[:4] for v in PLATES.values()]+[WATCH, SPILL, HAZARD, (METER[0]-.137, METER[1]-.0685, METER[0]+.137, METER[1]+.0685)]
    blocks += [(x-a/2-.012, y-b/2-.012, x+a/2+.012, y+b/2+.012) for x, y, a, b in (*GLASS, KEYS[5])]
    for x0, y0, x1, y1 in blocks: solid = np.minimum(solid, far((x0+x1)/2, (y0+y1)/2, (x1-x0)/2, (y1-y0)/2))
    solid = np.minimum(solid, np.maximum(np.hypot(gx-DIAL[0], gy-DIAL[1])-.1530, 0))
    edge = np.minimum(FACE[0]-abs(gx), FACE[1]-abs(gy))
    solid = np.minimum(solid, np.maximum(edge, 0))
    grime = .72*np.exp(-solid/.0016)*(.4+fine)+.46*np.exp(-solid/.0080)*smooth(.42, .78, drift)*(.4+fine)
    # Dirt gathers above whatever stands out, and streaks down from it.
    over = np.zeros((h, w))
    for x0, y0, x1, y1 in blocks: over = np.maximum(over, np.exp(-np.maximum(gy-y1, 0)/.0065)*(gy > y1)*smooth(.004, -.004, far((x0+x1)/2, gy, (x1-x0)/2, 1.)))
    grime += .34*over*(.3+drift)
    comb = smooth(.50, .85, noise(w, 1, 12, 841, 3))*np.ones((h, 1))
    streak = comb*smooth(.50, .8, noise(w, h, 210, 842))*smooth(.045, .0, solid)*.26
    grime = np.clip(grime+streak, 0, .85)
    paint = paint*(1-grime[..., None])+rgb("231d14")*grime[..., None]
    rough = rough+.26*grime
    # Where hands come: under the keys, round the last one, on the lower rim.
    held = 1.05*np.exp(-(far(-.136, -.272, .47, .010)/.030)**2)+1.1*np.exp(-(far(HAZARD[0]/2+HAZARD[2]/2, -.200, .135, .080)/.030)**2)
    held += .8*np.exp(-(far(KEYS[5][0], KEYS[5][1], .090, .030)/.026)**2)+.55*smooth(-.350, -.392, gy)*(.2+drift)+.55*np.exp(-(np.hypot(gx+.690, gy+.12)/.07)**2)
    held = np.clip(held, 0, 1)*(.40+.85*noise(w, h, 110, 814))
    paint *= (1-.12*held)[..., None]
    rough -= .15*held
    lost = held*.56+.24*(spots-.5)+.36*(fine-.5)+.22*(drift-.5)
    for x, y in SCREWS: lost += .40*np.exp(-(np.hypot(gx-x, gy-y)/.012)**2)
    lost += .34*np.exp(-np.maximum(edge, 0)/.005)*fine
    primer, steel = smooth(.57, .63, lost), smooth(.68, .75, lost)
    r_ = lambda a, b: lambda r: (r.uniform(-a, a), r.uniform(-b, b))
    fresh = strokes(150, lambda r: (KEYS[r.integers(4)][0]+r.normal(0, .07), -.262+r.normal(0, .010)), (.006, .034), (.0003, .0008), 821, lambda x, y, r: r.normal(0, .5))
    fresh = np.maximum(fresh, strokes(60, lambda r: (.51+r.normal(0, .10), -.275+r.normal(0, .03)), (.005, .030), (.0003, .0008), 822))
    long_ = strokes(90, r_(.69, .38), (.02, .15), (.0003, .0006), 824, lambda x, y, r: r.normal(-.5, .9))
    fresh = np.clip(fresh*1.2, 0, 1)
    thin = np.clip(.5*long_+.5*fresh, 0, 1)
    paint = paint*(1-.5*thin[..., None])+rgb("5d5a4d")*.5*thin[..., None]
    paint = paint*(1-primer[..., None])+rgb("5a4a3a")*(.7+.5*spots)[..., None]*primer[..., None]
    metal = np.clip(np.maximum(steel, .8*smooth(.7, 1., fresh)), 0, 1)
    rust = smooth(.44, .66, noise(w, h, 26, 831, 4))*metal
    iron = rgb("85847d")*(.62+.55*spots)[..., None]
    iron = iron*(1-.72*rust[..., None])+rgb("5b3d26")*.72*rust[..., None]
    paint = paint*(1-metal[..., None])+iron*metal[..., None]
    rough = np.where(metal > 0, rough*(1-metal)+(.34+.32*rust)*metal, rough+.10*primer)
    # Rust has bled out of the chips, and one long drop has dried on its way down.
    bleed = nd.uniform_filter1d(rust, 25, axis=0, origin=12)
    paint = paint*(1-.25*np.clip(bleed*2, 0, 1)[..., None]*np.array([.3, .6, .8]))
    x = -.6625+.0030*np.sin(gy*29)
    drop = .26*np.exp(-((gx-x)/.0018)**2)*smooth(-.31, -.26, gy)*smooth(.34, .30, gy)*(.4+.8*fine)
    paint = paint*(1-drop[..., None])+rgb("33281b")*drop[..., None]
    # Strips of tape have been pulled off here more than once.
    for cx, cy, a, b, much in ((.268, -.1100+.0, .0, .0, 0), (-.5690, -.1080, .046, .0085, .55), (.0405, .0600, .0050, .040, .4)):
        if not much: continue
        inside = smooth(.0006, 0., far(cx, cy, a, b))*(.55+.6*noise(w, h, 40, 850, 4))
        paint = paint*(1-.30*much*inside[..., None])+rgb("a08d66")*.30*much*inside[..., None]
    art.face.colour[:], art.face.rough[:] = paint, np.clip(rough, .2, .92)
    art.face.metal[:] = np.clip(metal-.7*rust, 0, 1)
    art.face.depth[:] = -.00014*primer-.00010*steel-.00016*fresh-.00006*long_
    art.face.kind[:] = 0


def lines(at, n, m, drawn, tint, much=.9):
    """Thin rules cut into a plate, given from corner to corner in pixels."""
    zoom = 4
    mask = Image.new("L", (n*zoom, m*zoom), 0)
    d = ImageDraw.Draw(mask)
    for x0, y0, x1, y1, wide in drawn: d.line((x0*zoom, y0*zoom, x1*zoom, y1*zoom), 255, max(1, round(wide*zoom)))
    k = np.asarray(mask.resize((n, m), Image.BOX), float)/255*much
    art.face.colour[at] = art.face.colour[at]*(1-k[..., None])+rgb(tint)*k[..., None]
    art.face.depth[at] -= .0003*k


def filled(at, n, m, cut, colour, seed):
    """Letters in a paint of their own."""
    tone = rgb(colour)*(.84+.30*(noise(n, m, 14, seed, 4)-.5))[..., None]*(1-.22*smooth(.55, .8, noise(n, m, 80, seed+1)))[..., None]
    art.face.colour[at] = art.face.colour[at]*(1-cut[..., None])+tone*cut[..., None]
    art.face.rough[at] = art.face.rough[at]*(1-cut)+.62*cut
    art.face.depth[at] -= .0006*cut


def plates():
    S, k = art.S, art.h/art.HIGH
    for i, (name, (x0, y0, x1, y1, cuts)) in enumerate(PLATES.items()):
        laminate(x0, y0, x1, y1, [c[:5] for c in cuts if len(c) == 5], 900+17*i)
        at, n, m = window(x0, y0, x1, y1)
        inked = [c for c in cuts if len(c) == 6]
        if inked:
            cut = engrave(n, m, [(t, (x-x0)*S, (y1-y)*k, size*S, size*S*.155, anchor) for t, x, y, size, anchor, _ in inked], .2, 930+i)
            filled(at, n, m, cut, inked[0][5], 940+i)
        if name == "flow":
            at_ = lambda x, y: ((x-x0)*S, (y1-y)*k)
            rules = [(*at_(.068, .2060), *at_(.623, .2060), 1.5)]+[(*at_(.076, y-.0360), *at_(.623, y-.0360), .9) for y in ROWS[:3]]
            rules += [(*at_(.3255, y-.0195), *at_(.3255, y+.0195), 1.2) for y in ROWS]
            lines(at, n, m, rules, "8f8468", .75)
            words = []
            for j, y in enumerate(ROWS):
                words += [("0"+str(j+1), *at_(.0780, y-.0092), .0184*S, .0027*S, "l"), (ROUTES[j], *at_(.1945, y-.0094), .0188*S, .0030*S, "l"), (AREAS[j], *at_(.3440, y-.0080), .0160*S, .0024*S, "l")]
            filled(at, n, m, engrave(n, m, words, .2, 951), "cdbf9b", 952)
        if name == "bank":
            at_ = lambda x, y: ((x-x0)*S, (y1-y)*k)
            lines(at, n, m, [(*at_(KEYS[j][0]-.125, -.1300), *at_(KEYS[j][0]-.125, -.2600), 1.) for j in (1, 2, 3)], "8f8468", .6)
        tone_of(at, 1.)


def tin(page):
    """The stains of a sheet of paper without its fibres."""
    return .22*page+.78*nd.gaussian_filter(page, (1.3, 1.3, 0))


def dial():
    """Printed tin under glass. The lacquer has gone the colour of tea."""
    cx, cy, r = DIAL
    at, n, m = window(cx-r, cy-r, cx+r, cy+r)
    zoom, q = 4, art.S*4
    page = tin(paper(n, m, "d3caa8", 961, .30, 1))
    v, u = np.mgrid[0:m, 0:n]
    out = np.hypot(u-n/2+.5, v-m/2+.5)/art.S
    page *= (1-.32*smooth(.085, .134, out)*(.6+.6*noise(n, m, 60, 963)))[..., None]*np.array([1., .985, .95])
    mask = {k: Image.new("L", (n*zoom, m*zoom), 0) for k in ("ink", "green", "amber", "red", "grey")}
    pen = {k: ImageDraw.Draw(v) for k, v in mask.items()}
    c = n*zoom/2, m*zoom/2

    def polar(value, far_):
        a = (135+(value-7)*54)*pi/180
        return c[0]+far_*q*cos(a), c[1]+far_*q*sin(a)
    for a, b, key in ((7., 10.5, "green"), (10.5, 11.2, "amber"), (11.2, 12., "red")):
        s = .1190*q
        pen[key].arc((c[0]-s, c[1]-s, c[0]+s, c[1]+s), 135+(a-7)*54, 135+(b-7)*54, 255, round(.0068*q))
    for j in range(51):
        value, major = 7+.1*j, j % 10 == 0
        pen["ink"].line((polar(value, .1108), polar(value, .0930 if major else .0990 if j % 5 == 0 else .1042)), 255, round((.0030 if major else .0014)*q))
        if major: pen["ink"].text(polar(value, .0760), str(int(value)), 255, font(SANS, round(.0268*q)), "mm")
    s = .1236*q
    pen["ink"].ellipse((c[0]-s, c[1]-s, c[0]+s, c[1]+s), outline=255, width=round(.0008*q))
    for y, text, face_, size, key in ((-.0400, "HEAD", SANS, .0190, "ink"), (.0360, "metres", TYPE, .0140, "ink"), (.0800, "B.H.D.", SANS, .0104, "grey"), (.0940, "TYPE  61", TYPE, .0092, "grey")):
        pen[key].text((c[0], c[1]+y*q), text, 255, font(face_, round(size*q)), "mm")
    worn = 1-.30*smooth(.5, .8, noise(n, m, 22, 964, 4))
    for key, tint in (("green", "5a7a62"), ("amber", "b57f2c"), ("red", "8c3a28"), ("grey", "5b5a4c"), ("ink", "1c1b18")):
        k = nd.gaussian_filter(np.asarray(mask[key].resize((n, m), Image.BOX), float)/255, .35)*worn
        page = page*(1-k[..., None]*.94)+rgb(tint)*k[..., None]*.94
    inside = smooth(.1340, .1330, out)
    haze = .05+.12*smooth(.45, .8, noise(n, m, 90, 965))+.30*smooth(.060, .134, (v-m/2)/art.S)*smooth(.118, .133, out)
    page = page*(1-haze[..., None])+rgb("8d7f60")*.8*haze[..., None]
    put(at, np.clip(page, 0, 1), .09+.30*haze, 0., 0., .88, inside)


def meter():
    cx, cy, wide, high = METER
    at, n, m = window(cx-wide/2, cy-high/2, cx+wide/2, cy+high/2)
    zoom, q = 4, art.S*4
    page = tin(paper(n, m, "d6cdab", 971, .22, 1))
    c = (PIVOT[0]-cx+wide/2)*q, (cy+high/2-PIVOT[1])*q
    mask = {k: Image.new("L", (n*zoom, m*zoom), 0) for k in ("ink", "green", "red")}
    pen = {k: ImageDraw.Draw(v) for k, v in mask.items()}

    def at_(value, far_):
        a = (-90+value*82)*pi/180
        return c[0]+far_*q*cos(a), c[1]+far_*q*sin(a)
    s = .1500*q
    pen["green"].arc((c[0]-s, c[1]-s, c[0]+s, c[1]+s), 229, 270, 255, round(.0038*q))
    pen["red"].arc((c[0]-s, c[1]-s, c[0]+s, c[1]+s), 270, 311, 255, round(.0038*q))
    for j in range(21):
        value = -.5+.05*j
        pen["red" if value > .19 else "ink"].line((at_(value, .1455), at_(value, .1238 if j % 5 == 0 else .1335)), 255, round((.0026 if j % 5 == 0 else .0013)*q))
        if j % 5 == 0: pen["ink"].text(at_(value, .1090), ("−.5", "−.25", "0", "+.25", "+.5")[j//5], 255, font(SANS, round(.0168*q)), "mm")
    worn = 1-.25*smooth(.5, .8, noise(n, m, 22, 974, 4))
    for key, tint in (("green", "5a7a62"), ("red", "8c3a28"), ("ink", "1c1b18")):
        k = nd.gaussian_filter(np.asarray(mask[key].resize((n, m), Image.BOX), float)/255, .35)*worn
        page = page*(1-k[..., None]*.94)+rgb(tint)*k[..., None]*.94
    v = np.mgrid[0:m, 0:n][0]/m
    haze = .04+.12*smooth(.45, .8, noise(n, m, 70, 975))+.22*np.exp(-(1-v)*m/7.)
    page = page*(1-haze[..., None])+rgb("8d7f60")*.8*haze[..., None]
    put(at, np.clip(page, 0, 1), .09+.30*haze, 0., 0., .88)


def tag(x0, y0, x1, y1, left, right, ground, letters, seed, much):
    """Small enamelled plate, chipped where a screwdriver has been."""
    S, k = art.S, art.h/art.HIGH
    at, n, m = window(x0, y0, x1, y1)
    fine, cloud = noise(n, m, 16, seed, 4), noise(n, m, 90, seed+1)
    page = np.ones((m, n, 3))*rgb(ground)*(1+.22*(cloud-.5)+.10*(fine-.5))[..., None]
    size = .0168
    cut = engrave(n, m, [(left, (x1-x0)*.42*S, m/2+size*S/2, size*S, size*S*.17, "r"), (right, (x1-x0)*.52*S, m/2+size*S/2, size*S, size*S*.17, "l")], .2, seed+2)
    page = page*(1-.95*cut[..., None])+rgb(letters)*(.9+.2*(fine-.5))[..., None]*.95*cut[..., None]
    edge = border(n, m)
    soot = .30*np.exp(-edge/2.4)+.20*smooth(.5, .8, noise(n, m, 40, seed+3, 5))
    page = page*(1-soot[..., None])+rgb("241d14")*soot[..., None]
    chip = smooth(.62, .74, .52*np.exp(-edge/2.2)+.75*fine*fine+.10*cloud)
    page = page*(1-chip[..., None])+rgb("4a3f33")*chip[..., None]
    put(at, np.clip(page, 0, 1), np.clip(.30+.4*soot+.3*chip, .2, .9), -.0002*chip, .25*chip, much*(1-chip))


def hazard():
    """Ochre plate round the last key, striped by hand and scuffed since."""
    S = art.S
    x0, y0, x1, y1 = HAZARD
    at, n, m = window(x0, y0, x1, y1)
    fine, cloud = noise(n, m, 15, 981, 4), noise(n, m, 120, 982)
    v, u = np.mgrid[0:m, 0:n].astype(float)
    edge = border(n, m)
    page = np.ones((m, n, 3))*rgb("b0842f")*(1+.24*(cloud-.5)+.12*(fine-.5))[..., None]
    bow = 1.6*(noise(n, m, 50, 983)-.5)
    stripe = smooth(-.8, .8, abs(((u+v+4*bow) % (.0300*S))-.0150*S)-.0076*S)
    band = smooth(.0145*S+.7, .0145*S-.7, edge+bow)
    black = stripe*band
    page = page*(1-.93*black[..., None])+rgb("1d1b18")*.93*black[..., None]
    size = .0160*S
    cut = engrave(n, m, [("TRANSFER", (KEYS[4][0]-x0)*S, (y1+.1600)*art.h/art.HIGH, size, size*.17, "m")], .2, 984)
    page = page*(1-.94*cut[..., None])+rgb("1b1916")*.94*cut[..., None]
    # Fingers have found this key in the dark by its edges.
    x, y = x0+u/S, y1-v/S
    near = np.exp(-(np.hypot(np.maximum(abs(x-KEYS[4][0])-.090, 0), np.maximum(abs(y-KEYS[4][1])-.040, 0))/.018)**2)
    lost = .44*near*(.5+noise(n, m, 60, 985))+.45*np.exp(-edge/3.)+.62*(fine-.5)+.30*(cloud-.5)
    primer, steel = smooth(.40, .47, lost), smooth(.50, .57, lost)
    page = page*(1-primer[..., None])+rgb("6b5a45")*(.7+.5*fine)[..., None]*primer[..., None]
    page = page*(1-steel[..., None])+rgb("83827b")*(.6+.6*fine)[..., None]*steel[..., None]
    soot = .20+.32*smooth(.40, .8, noise(n, m, 45, 986, 5))
    page = page*(1-soot[..., None])+rgb("2b2318")*soot[..., None]
    put(at, np.clip(page, 0, 1), np.clip(.46+.3*soot-.12*steel-.14*near, .22, .9), -.00015*primer, .8*steel, .32*(1-primer))


def labels():
    S = art.S
    y0, y1 = GLASS[2][1]-.0230, GLASS[2][1]+.0230
    for k, (x0, wide, text, ground, letters) in enumerate(LABELS.values()):
        size = min(.0150, (wide-.030)/span(text))
        laminate(x0, y0, x0+wide, y1, [(text, x0+wide/2, (y0+y1)/2-size/2, size, "m")], 990+7*k, ground, letters)


def paint():
    art.lay(WIDE, HIGH, 2048, 1176)
    fascia()
    plates()
    dial()
    meter()
    tag(*WATCH, "10.5 m", "WATCH", "a97e30", "1a1815", 1001, .42)
    tag(*SPILL, "11.2 m", "SPILL", "6a3024", "d2c4a0", 1011, 1.)
    hazard()
    for k, (x, y, a, b) in enumerate(GLASS): bezel(x-a/2, y-b/2, x+a/2, y+b/2, .0105, 1021+7*k)
    for i, (x, y, a, b) in enumerate(KEYS): bezel(x-a/2-.0015, y-b/2-.0015, x+a/2+.0015, y+b/2+.0015, .0080, 1041+7*i)
    looks = [("HOLD", .0245, "c9bd98", "1c1a17", .30), ("NORTH", .0245, "c5b993", "1c1a17", .42), ("MILL", .0245, "cbbf9b", "1c1a17", .22), ("SOUTH", .0245, "c7bb95", "1c1a17", .36),
             ("SET", .0290, "4b2a23", "d6c8a4", .34), ("BACK", .0200, "25231f", "d3c6a2", .30)]
    for i, ((x, y, a, b), (text, size, ground, letters, worn)) in enumerate(zip(KEYS, looks)):
        keycap(x, y, a, b, text, size, 1101+9*i, ground, letters, worn)
        tone_of(window(x-a/2, y-b/2, x+a/2, y+b/2)[0], 1.)
    labels()
    art.store("wing_console", (1024, 588))
    for name in ("wing_console", "wing_console_relief"): print(f"{name}.png  {(art.OUT/(name+'.png')).stat().st_size/1e6:.2f} MB")


# --- Model --------------------------------------------------------------

def slope(mesh):
    """From the frame of the face into the frame of the console."""
    return mesh.turn("x", degrees(TILT)).move(*ORIGIN)


def quad(x0, y0, x1, y1, z):
    return Mesh([[x0, y0, z], [x1, y0, z], [x1, y1, z], [x0, y1, z]], np.tile([0, 0, 1.], (4, 1)), [(0, 1, 2), (0, 2, 3)])


def model():
    from wing_gear import cap, disc, jewel_seat, laid, nut, outwards, slit, slot, stud, surround_
    fx = Fixture("housing")
    put_ = lambda stock, *ms: fx.add(stock, *[slope(m) for m in ms])
    lay = lambda *ms: put_("console", *[laid(m) for m in ms])
    lay(quad(-FACE[0], -FACE[1], FACE[0], FACE[1], 0))
    slab = lambda x0, y0, x1, y1, t: plate([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], t, .0009)
    for k, (x0, y0, x1, y1, _) in enumerate(PLATES.values()):
        lay(slab(x0, y0, x1, y1, .0030))
        for a in (x0+.0085, x1-.0085):
            for b in ((y0+.0085, y1-.0085) if y1-y0 > .06 else ((y0+y1)/2,)):
                put_("tin", stud(.0032, .0012, 7).move(a, b, .0030)); put_("seal", slot(.0030, .0041, 700*a+300*b+40*k).move(a, b, 0))
    for x0, y0, x1, y1 in (WATCH, SPILL):
        lay(slab(x0, y0, x1, y1, .0016))
        for a in (x0+.0080, x1-.0080): put_("tin", stud(.0032, .0012, 7).move(a, (y0+y1)/2, .0016)); put_("seal", slot(.0030, .0027, 900*a).move(a, (y0+y1)/2, 0))
    lay(slab(*HAZARD, .0024))
    for a in (HAZARD[0]+.0080, HAZARD[2]-.0080):
        for b in (HAZARD[1]+.0080, HAZARD[3]-.0080): put_("tin", stud(.0036, .0014, 7).move(a, b, .0024)); put_("seal", slot(.0034, .0038, 900*a+300*b).move(a, b, 0))
    gauge(put_, lay, lathe, outwards)
    rim = lambda t, high: [(0, .0004), (0, high*.80), (t*.18, high), (t*.82, high), (t, high*.72), (t, 0)]
    # The meter: a moulded case, its window, and a cover over the works below it.
    cx, cy, a, b = METER
    lay(quad(cx-a/2, cy-b/2, cx+a/2, cy+b/2, .0060))
    put_("bakelite", mitred([(0, .0050), (0, .0215, .0010), (.0030, .0240, .0010), (.0100, .0240, .0030), (.0155, .0170, .002), (.0155, 0)],
         [(cx-a/2, cy-b/2), (cx+a/2, cy-b/2), (cx+a/2, cy+b/2), (cx-a/2, cy+b/2)], r=.0010).kept(.3), box(a, .0125, .0130, .0020).move(cx, cy-b/2+.0058, .0130).kept(.35))
    put_("tin", stud(.0040, .0014, 9).move(cx, cy-b/2+.0058, .0195)); put_("seal", slot(.0038, .0210, 24).move(cx, cy-b/2+.0058, 0))
    for x, y, a, b in GLASS:
        lay(surround_(x-a/2, y-b/2, x+a/2, y+b/2, rim(.0105, .0105)))
        put_("enamel_black", quad(x-a/2, y-b/2, x+a/2, y+b/2, .0012))
    for i, (x, y, a, b) in enumerate(KEYS): lay(surround_(x-a/2-.0015, y-b/2-.0015, x+a/2+.0015, y+b/2+.0015, rim(.0080, .0150)))
    # Fins keep a sleeve from pressing two keys at once.
    def fin(x, high, long_, seed):
        side = plate([(-long_/2, 0), (long_/2, 0), (long_/2, high*.55), (long_/2-high*.45, high), (-long_/2+high*.45, high), (-long_/2, high*.55)], .0025, .0012, .004)
        return rubs((side+side.turn("y", 180)).move(0, 0, .0017).turn("x", 90).turn("z", 90), seed, .03).move(x, 0, 0)
    for i in range(4):
        for s in (-1, 1): put_("rack", fin(KEYS[i][0]+s*.1080, .0440, .1040, 1201+2*i+s).move(0, -.2100, .0030).kept(.55).shade(.86))
    for s in (-1, 1): put_("steel", fin(KEYS[4][0]+s*.0920, .0560, .0980, 1211+s).move(0, KEYS[4][1]+.0010, .0024).kept(.5).handled(.72))
    for name, x, y, k in PILOTS: put_("tin", jewel_seat(k).move(x, y, .0026 if name != "Ready" else 0))
    for k, (x, y) in enumerate(SCREWS):
        put_("tin", lathe([(.0100, .0002, 0), (.0094, .0018, 0), (.0068, .0024, 0), (.0066, .0036, 0), (.0032, .0050, 0), (0, .0053)], 11, 0., axis="z").kept(.3).move(x, y, 0))
        put_("seal", slot(.0064, .0055, 47*k+k*k*13).move(x, y, 0))
    # Rolled rim, and the pan behind the face.
    lip = [(-.0004, -.0100), (-.0004, .0040, .0016), (.0030, .0062, .0016), (.0130, .0062, .0040), (.0160, .0030, .0030), (.0160, -.0300)]
    u, v = FACE
    put_("desk", rubs(mitred(lip, [(-u, -v), (u, -v), (u, v), (-u, v)], cuts=8), 1221, .13).shade(dirt(1222, .20, .28)))
    put_("desk", box(1.4240, .8150, .1560, .0040, 1, (5, 4, 0), .006, "Z").move(0, 0, -.1060).shade(dirt(1223, .30, .30)))
    cabinet(fx, disc, nut, slit, slot, stud, run)
    lens = lambda k: lathe([(.0118*k, .0010, 0), (.0118*k, .0085, 0), (.0092*k, .0142, 0), (.0046*k, .0172, 0), (0, .0176)], 14, 0., axis="z")
    number = lambda name, m: Mesh(m.p, m.n, m.t, m.e, m.uv, np.array([ORDER.index(name)*16/255, 0, 0]))
    for name, x, y, k in PILOTS: put_("pilots", number(name, lens(k)).move(x, y, .0026 if name != "Ready" else 0))
    moving = []

    def part(name, at, *things):
        """A part that telemetry.gd moves. It is lit where it stands and kept in its own frame."""
        home = Fixture(name)
        for stock, m in things:
            home.add(stock, slope(m.move(*at)))
            moving.append((home, stock, len(home.parts[stock])-1, m))
    for i, (x, y, a, b) in enumerate(KEYS):
        part(f"key_{i}", (x, y, .0200), ("console", laid(cap(x, y, a, b, .0060, .0520 if i < 5 else .0480, .0085)).move(-x, -y, -.0200)))
    blade = lambda out, thick: plate(out, thick, .0004, .002)
    part("needle_head", (DIAL[0], DIAL[1], .0165), ("enamel_black", blade([(-.0033, -.034), (.0033, -.034), (.0026, .060), (.0011, .1090), (0, .1130), (-.0011, .1090), (-.0026, .060)], .0010).kept(.7)),
         ("enamel_black", blade(rounded(.0150, .0240, .004, 2, 0, -.0330), .0016).kept(.5)))
    part("needle_trend", (PIVOT[0], PIVOT[1], .0105), ("enamel_black", blade([(-.0010, .0600), (.0010, .0600), (.0006, .1470), (-.0006, .1470)], .0008).kept(.7)))
    part("sled", (KEYS[0][0], -.146, .0030), *[("pilots", number("Selected", box(.0190, .0062, .0050, .0012).move(s*.0290, 0, .0040))) for s in (-1, 1)],
         *[("enamel_black", box(.0230, .0100, .0040, .0010).move(s*.0290, 0, .0012).kept(.4)) for s in (-1, 1)])
    # What the lamp sheets and the sheet of the face know already needs no shelter.
    flat = {name: {k: f.parts.pop(k) for k in ("console", "pilots") if k in f.parts} for name, f in shop.fixtures.items()}
    sheltered([box(3., .10, 3., .001).move(0, -.05, 0), box(3., 3., .10, .001).move(0, 1.4, -.414)])
    for name, parts in flat.items(): shop.fixtures[name].parts.update(parts)
    for home, stock, k, own in moving:
        lit = home.parts[stock][k]
        home.parts[stock][k] = Mesh(own.p, own.n, own.t, own.e, own.uv, lit.tone)
    shop.export(MODEL, "tools/station/wing_console.py")


def gauge(put_, lay, lathe, outwards):
    """Twelve inches of cast iron with a brass ring, screwed on from the front."""
    x, y, r = DIAL
    a = np.arange(41)[:-1]*2*pi/40
    p = np.column_stack([x+r*np.cos(a), y+r*np.sin(a), np.full(40, .0100)])
    lay(Mesh(np.vstack([p, [x, y, .0100]]), np.tile([0, 0, 1.], (41, 1)), [(k, (k+1) % 40, 40) for k in range(40)]))
    ring = lambda line, n=48: lathe(line, n, 0., axis="z").move(x, y, 0)
    put_("enamel_black", outwards(ring([(.1550, .0002, 0), (.1550, .0060, 0), (.1520, .0085, 0), (.1470, .0095, 0), (.1470, .0240, 0), (.1440, .0270, 0)])).kept(.35).shade(dirt(1231, .06, .3)))
    put_("chrome", ring([(.1445, .0262, 0), (.1430, .0300, 0), (.1400, .0318, 0), (.1360, .0312, 0), (.1335, .0290, 0), (.1330, .0270, 0)]).kept(.2).shade(dirt(1232, .05, .5)))
    put_("enamel_black", ring([(.1332, .0275, 0), (.1338, .0098, 0)]))
    for k in range(3):
        b = pi/2+k*2*pi/3+.12
        put_("tin", lathe([(.0052, 0, 0), (.0048, .0022, 0), (0, .0034)], 8, 0., axis="z").kept(.3).move(x+.1512*cos(b), y+.1512*sin(b), .0084))
    # Hub over the needle, with the slot by which it was set.
    put_("brass", lathe([(.0125, .0175, 0), (.0125, .0225, 0), (.0100, .0245, 0), (0, .0250)], 16, 0., axis="z").kept(.3).handled(.5).move(x, y, 0))
    put_("seal", Mesh(*[[[-.0085, -.0010, 0], [.0085, -.0010, 0], [.0085, .0010, 0], [-.0085, .0010, 0]], np.tile([0, 0, 1.], (4, 1)), [(0, 1, 2), (0, 2, 3)]]).turn("z", 38).move(x, y, .0252))


def cabinet(fx, disc, nut, slit, slot, stud, run):
    """The body: a welded box with two doors, a lip under the face and a high back."""
    wave, rubbed = lumps(1241, .52), lumps(1242, .16)

    def beaten(p):
        q = p.copy()
        side = smooth(0, .08, .27-abs(p[:, 2]))*smooth(0, .12, .354-abs(p[:, 1]))
        q[:, 0] += np.sign(p[:, 0])*(.0014*wave(p)*side-.0050*bump(p, (-.681, -.16, .12), .07)-.0036*bump(p, (.681, -.10, .05), .06))
        return q
    body = box(1.3620, .7080, .5400, .0060, 1, ([-.6, 0, .6], 7, 5), .0070).warp(beaten)
    knees = smooth(.05, .22, body.p[:, 2]+.05*rubbed(body.p))*smooth(.25, .05, body.p[:, 1])
    body.e = body.e*(1-.5*knees*smooth(-.2, .8, rubbed(body.p+5.)))
    fx.add("desk", body.move(0, .4330, 0).shade(dirt(1243, .36, .30, .36, .05)))
    fx.add("rack", box(1.2440, .0790, .4900, .0040).move(0, .0395, 0).shade(.45))
    # The lip in front of the face, bright where forearms lie.
    line = [(-.2850, .7340), (.2900, .7340, .006), (.3020, .7430, .006), (.3020, .7830, .008), (.2930, .7930, .008), (-.2850, .7930)]
    ledge = run(line, -.7080, .7080, .0040, 1, True, np.linspace(-.6, .6, 9), inner=.008)
    worn = smooth(.27, .295, ledge.p[:, 2])*smooth(.775, .790, ledge.p[:, 1])*smooth(.62, .30, abs(ledge.p[:, 0]+.05))
    ledge.e = ledge.e*(1-.55*worn*smooth(-.7, .5, rubbed(ledge.p)))
    fx.add("desk", rubs(ledge, 1251, .2).shade(dirt(1252, .3, .25)))
    # High back, with cheeks that stand out and breathe.
    fx.add("desk", box(1.3320, .6600, .2850, .0060, 1, (3, 3, 0)).move(0, 1.1200, -.1290).shade(dirt(1253, .4, .30)))
    hood = [(0, .0150), (.0060, .0126), (.0092, .0070), (.0080, .0014, .0010), (.0064, .0010), (0, .0066)]
    for s in (-1, 1):
        cheek = box(.6000, .2600, .0140, .0040, skip="Z").turn("z", 90)
        fx.add("desk", cheek.turn("y", 90*s).move(s*.6720, 1.1200, -.1290).shade(dirt(1255+s, .3, .3)))
        for k in range(9):
            place = lambda m: m.turn("y", 90*s).move(s*.6790, 1.0050+.0290*k, -.1290)
            fx.add("desk", place(run(hood, -.0900, .0900, .0008, 1, inner=.003, caps="")).shade(.86)); fx.add("void", place(slit(.1780, .0066, 0, .0002, .0010)))
        # Armoured cable from the wall, up behind the body.
        way = curve([(s*.6050, 1.3130, -.2490), (s*.6430, 1.3180, -.2970), (s*.6800, 1.0170, -.3240), (s*.6990, .5380, -.3240), (s*.6690, .1400, -.3220), (s*.5700, .0210, -.3560)], 3)
        fx.add("lead", tube(way, .0125, n=8, e=.9).shade(dirt(1257+s, .06, .4)))
    for i, s in enumerate((-1, 1)):
        ripple, ding = lumps(1261+i, .34), (((-.14, -.17, 0), .045, .0040), ((.17, -.20, 0), .040, .0036))[i]

        def press(p, ripple=ripple, ding=ding):
            q = p.copy()
            q[:, 2] += (.0012*ripple(p)-ding[2]*bump(p*[1, 1, 0], ding[0], ding[1]))*(p[:, 2] > 0)
            return q
        leaf = box(.6180, .5760, .0200, .0046, 1, (8, 7, 0), .0060, "Z").warp(press)
        toe = lumps(1265+i, .13)
        leaf.e = leaf.e*(1-.45*smooth(-.12, -.27, leaf.p[:, 1])*smooth(-.1, .8, toe(leaf.p)))
        parts = [("desk", rubs(leaf, 1267+i, .2).shade(dirt(1269+i, .33, .24, -.10, -.28)))]
        at = .0102
        for col in (-1, 1):
            for k in range(9):
                v = -.2060+.0290*k
                parts += [("desk", run(hood, -.1180, .1180, .0008, 1, inner=.003, caps="").move(col*.1420, v, at-.0008).shade(.86)), ("void", slit(.2340, .0068, col*.1420, v+.0002, at+.0006))]
        # Quarter-turn catch, worn bright round its rim, beside the gap.
        cx = -.2520*s
        parts += [("steel", lathe([(.0230, 0, 0), (.0225, .0026, 0), (.0170, .0034, 0), (.0160, .0110, 0), (.0140, .0122, 0), (0, .0124)], 16, 0., axis="z").kept(.35).handled(.6).move(cx, .1350, at)),
                  ("seal", slot(.0125, at+.0128, 90 if i else 74).move(cx, .1350, 0))]
        for name, x, y, a, b in ((("tag", .0120, .1180, .3210, .0460),) if i == 0 else (("standby", -.0120, .1220, .2670, .0460), ("service", -.0070, .0640+.0, .2210, .0360))):
            x0, wide = LABELS[name][:2]
            low, high = GLASS[2][1]-.0230, GLASS[2][1]+.0230
            m = plate([(x-a/2, y-b/2), (x+a/2, y-b/2), (x+a/2, y+b/2), (x-a/2, y+b/2)], .0018, .0005).move(0, 0, at)
            u, v = (m.p[:, 0]-x)/a+.5, (m.p[:, 1]-y)/b+.5
            m.uv = np.stack([(x0+wide*u)/art.WIDE+.5, .5-(low+(high-low)*v)/art.HIGH], 1)
            parts.append(("console", m))
            for w in (x-a/2+.0075, x+a/2-.0075): parts.append(("steel", stud(.0032, .0012, 6).move(w, y, at+.0018)))
        lean, out = ((.10, 0), (-.16, .0024))[i]
        for stock, m in parts: fx.add(stock, m.turn("z", lean).move(s*.3130, .4150, .2790+out))
        for v in (.2590, .5740): fx.add("steel", lathe([(0, -.0420, 0), (.0066, -.0410, 0), (.0066, .0410, 0), (0, .0420, 0)], 8, 0.).kept(.35).move(s*.6290, v, .2830))
    # A grease pencil, left on the lip where the face begins.
    lead = lathe([(0, -.0560, 0), (.0044, -.0555, 0), (.0044, .0400, 0), (.0018, .0520, 0), (0, .0530, 0)], 8, 0., axis="x")
    fx.add("stick", lead.turn("y", 8).move(-.2260, .7976, .2830).shade([.055, .050, .045]))
    fx.add("stick", lathe([(.0045, -.0300, 0), (.0045, .0060, 0)], 8, 0., axis="x").turn("y", 8).move(-.2260, .7976, .2830).shade([.55, .42, .14]))


if __name__ == "__main__":
    import sys
    if "model" not in sys.argv: paint()
    else: art.lay(WIDE, HIGH, 2048, 1176)
    if "sheet" not in sys.argv: model()
