"""Lettering, stains, wire and leaves outside the sheriff's office on one sheet.

Run with numpy, scipy and Pillow: build/venv/bin/python tools/town/cells/outside_prints.py
Writes game/town/cells/outside_prints.png. Colour is what the eye sees, alpha is
how much of what lies behind is covered. outside.py lays its prints out over the
same CELLS, given in pixels as left, top, width, height.
"""
import sys
from math import cos, pi, sin
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

sys.path.insert(0, str(Path(__file__).resolve().parents[2]/"station"))
from hall_papers import BOLD, ROOT, SANS, TYPE, border, font, noise, rgb, smooth

OUT = ROOT/"game/town/cells/outside_prints.png"
SIZE = (2048, 1024)
CELLS = {
    "hours": (0, 0, 512, 512), "bell": (520, 0, 256, 128), "mail": (784, 0, 256, 96), "battery": (784, 104, 256, 152),
    "pull": (520, 136, 256, 120), "wire": (520, 264, 248, 248), "deputies": (0, 520, 1024, 128),
    "reel": (1048, 0, 512, 512), "tag": (1568, 0, 480, 288),
    "run_a": (0, 656, 200, 360), "run_b": (208, 656, 200, 360), "rust": (416, 656, 200, 360),
    "foot": (624, 656, 1016, 176), "moss": (624, 840, 640, 176),
    "blade_a": (1272, 840, 40, 176), "blade_b": (1320, 840, 40, 176), "blade_c": (1368, 840, 40, 176), "leaf": (1416, 840, 120, 176),
    "drip": (1648, 544, 200, 472), "bare": (1048, 520, 512, 128), "oil": (1856, 544, 184, 184),
}


def letters(w, h, lines, zoom=3, wander=0., seed=0):
    """Mask of centred lines: (text, middle y, size, font, extra space between letters)."""
    page = Image.new("L", (w*zoom, h*zoom), 0)
    d = ImageDraw.Draw(page)
    rng = np.random.default_rng(seed)
    for text, y, size, name, gap, *x in lines:
        f = font(name, int(size*zoom))
        wide = [d.textlength(c, f)+gap*zoom for c in text]
        at = (x[0] if x else w/2)*zoom-(sum(wide)-gap*zoom)/2
        top, foot = d.textbbox((0, 0), "H", f)[1::2]
        for c, step in zip(text, wide):
            d.text((at+rng.normal(0, wander)*zoom, y*zoom-(top+foot)/2+rng.normal(0, wander)*zoom), c, 255, f)
            at += step
    return np.asarray(page.resize((w, h), Image.BOX), float)/255


def enamel(w, h, ground, ink, mask, seed, rule=9, screws=()):
    """Stove enamel after thirty winters: chipped at rim and screws, streaked, dulled."""
    page = np.ones((h, w, 3))*rgb(ground)
    page *= (.90+.20*noise(w, h, 150, seed)-.08*noise(w, h, 12, seed+1))[..., None]
    rim = border(w, h)
    m = np.maximum(mask, ((rim > rule) & (rim < rule+4))*.95)
    m = m*(1-.5*smooth(.62, .85, noise(w, h, 26, seed+2)))
    page = page*(1-m[..., None])+rgb(ink)*m[..., None]
    y, x = np.mgrid[0:h, 0:w]
    hurt = .86*noise(w, h, 22, seed+3)+.34*np.exp(-rim/4.)
    for sx, sy in screws:
        far = np.hypot(x-sx*w, y-sy*h)
        hurt += .42*np.exp(-(far/13)**2)
        run = np.exp(-((x-sx*w-3*np.sin(y/31))/5.)**2)*(y > sy*h)*np.exp(-(y-sy*h)/(.30*h))
        page *= (1-.62*run[..., None]*np.array([.45, .8, 1.]))
    loss = smooth(.90, .95, hurt)
    halo = nd.gaussian_filter(loss, 4)
    page *= 1-np.clip(1.1*halo, 0, .75)[..., None]*np.array([.25, .6, .85])
    page = page*(1-loss[..., None])+(rgb("3b2316")*(.6+.8*noise(w, h, 7, seed+4))[..., None])*loss[..., None]
    streak = nd.gaussian_filter(np.random.default_rng(seed+5).standard_normal((h, w)), (60, 2.2))
    page *= (1-.16*smooth(.2, 2., streak/streak.std())*np.linspace(1, .3, h)[:, None])[..., None]
    page *= (1-.35*np.exp(-rim/7))[..., None]
    return np.clip(page, 0, 1), np.ones((h, w))


def stencil(mask, colour, seed, strong=.92, grain=9):
    """Sprayed through a sheet of brass on rough wood: soft rim, missing where it was wet."""
    h, w = mask.shape
    m = nd.gaussian_filter(mask, .8)
    m *= 1-.55*smooth(.56, .80, noise(w, h, 40, seed))
    m *= 1-.45*smooth(.45, .75, noise(w, h, grain, seed+1))
    lines = nd.gaussian_filter(np.random.default_rng(seed+2).standard_normal((h, w)), (.8, 34))
    m *= 1-.6*smooth(.9, 2.2, lines/lines.std())
    return np.ones((h, w, 3))*rgb(colour), np.clip(m*strong, 0, 1)


def runs(w, h, colour, seed, count, strong, wide=(2., 9.), top=.12):
    """Dirt that water has carried down a wall."""
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:h, 0:w]
    a = np.zeros((h, w))
    for _ in range(count):
        at, r, far = rng.uniform(.12, .88)*w, rng.uniform(*wide), rng.uniform(.25, 1.)*h
        line = at+r*.8*np.sin(y/rng.uniform(40, 90)+rng.uniform(0, 6))
        a = np.maximum(a, np.exp(-((x-line)/r)**2)*smooth(0, .05*h, y)*np.clip(1-y/far, 0, 1)**.8*rng.uniform(.4, 1.))
    a = np.maximum(a, .8*np.exp(-(y/(top*h))**2))
    a *= smooth(0, .16*w, np.minimum(x, w-x))*(.45+.9*noise(w, h, 24, seed+1))
    return np.ones((h, w, 3))*rgb(colour)*(.7+.6*noise(w, h, 16, seed+2))[..., None], np.clip(a*strong, 0, .93)


def build():
    W, H = SIZE
    colour, alpha = np.zeros((H, W, 3)), np.zeros((H, W))

    def put(name, made):
        x, y, w, h = CELLS[name]
        colour[y:y+h, x:x+w], alpha[y:y+h, x:x+w] = made
    size = lambda name: CELLS[name][2:]
    corners = ((.055, .055), (.945, .055), (.055, .945), (.945, .945))
    ends = ((.06, .5), (.94, .5))
    w, h = size("hours")
    put("hours", enamel(w, h, "dcdccf", "1a2436", letters(w, h, [
        ("BELLWETHER COUNTY", 62, 50, BOLD, 2.4), ("SHERIFF'S OFFICE", 116, 58, BOLD, 2.2), ("HOURS", 190, 44, BOLD, 6),
        ("MONDAY TO FRIDAY   8:00 - 5:00", 240, 31, SANS, .4), ("SATURDAY   9:00 - NOON", 282, 31, SANS, .4),
        ("AT ALL OTHER TIMES", 350, 36, BOLD, 2.), ("RING NIGHT BELL", 398, 52, BOLD, 2.6), ("EMERGENCY  DIAL 911", 456, 36, BOLD, 2.)]), 10, 12, corners))
    w, h = size("bell")
    put("bell", enamel(w, h, "dcdccf", "1a2436", letters(w, h, [("NIGHT BELL", 66, 50, BOLD, 1.)]), 20, 8, ends))
    w, h = size("battery")
    put("battery", enamel(w, h, "c9b45c", "1c1a16", letters(w, h, [("EMERGENCY LAMP", 38, 34, BOLD, 1.), ("12 VOLT BATTERY", 76, 34, BOLD, 1.), ("TEST FIRST OF EVERY MONTH", 116, 19, BOLD, .6)]), 30, 6))
    for name, text, tall, seed in (("mail", "LETTERS", 66, 41), ("pull", "PULL", 84, 42)):
        w, h = size(name)
        m = letters(w, h, [(text, h/2, tall, BOLD, 6)])
        lit = np.clip(np.roll(m, 2, 0)-m, 0, 1)
        put(name, (np.ones((h, w, 3))*rgb("17130c")*(1-lit[..., None])+rgb("d8c890")*lit[..., None], np.clip(m*(.55+.5*noise(w, h, 30, seed))+lit*.5, 0, 1)))
    w, h = size("deputies")
    put("deputies", stencil(letters(w, h, [("DEPUTIES ONLY", h/2, 126, BOLD, 9)], wander=.8, seed=5), "15171a", 50, .95, 14))
    # Drawn wire, twisted into diamonds and cast into the glass.
    w, h = size("wire")
    page = Image.new("L", (w*4, h*4), 0); d = ImageDraw.Draw(page)
    pitch = w*4/8
    for i in range(-1, 9):
        for j in range(-1, 9):
            at = lambda a, b: ((i+a)*pitch, (j+b)*pitch)
            for a, b in (((0, .3), (.5, 0)), ((.5, 0), (1, .3)), ((0, .3), (0, .7)), ((0, .7), (.5, 1)), ((.5, 1), (1, .7))): d.line([at(*a), at(*b)], 255, 3)
    m = np.asarray(page.resize((w, h), Image.BOX), float)/255
    put("wire", (np.ones((h, w, 3))*rgb("34352f"), np.clip(m*1.5, 0, .9)))
    # Flange of the reel: lettering round the hub, upright, over the joints of the boards.
    w, h = size("reel")
    m = letters(w, h, [("BELLWETHER COUNTY", 78, 40, BOLD, 1.5), ("TELEPHONE CABLE", 134, 50, BOLD, 2.),
                       ("LEAD TAGS", 236, 28, BOLD, 1., 96), ("MUST STAY ON", 268, 28, BOLD, 1., 96), ("50 PAIR", 236, 34, BOLD, 1., 420), ("900 FT.", 270, 34, BOLD, 1., 420),
                       ("ROLL THIS WAY", 386, 44, BOLD, 2.)], wander=.6, seed=6)
    page = Image.new("L", (w, h), 0); d = ImageDraw.Draw(page)
    d.polygon([(160, 434), (320, 434), (320, 420), (360, 442), (320, 464), (320, 450), (160, 450)], fill=255)
    put("reel", stencil(np.maximum(m, np.asarray(page, float)/255), "1b1c1e", 60, .9))
    # Steel figures driven into lead by hand, black with thirty years of thumbs.
    w, h = size("tag")
    m = letters(w, h, [("0009", 122, 178, BOLD, 13), ("BELL. CO. TEL.", 238, 44, BOLD, 5)], wander=1.8, seed=9)
    m = nd.gaussian_filter(m, 1.2)
    lit = np.clip(np.roll(m, 4, 0)+np.roll(m, 3, 1)-2.4*m, 0, 1)
    page = np.ones((h, w, 3))*rgb("0b0b0c")*(1-lit[..., None])+rgb("c3c6c8")*lit[..., None]
    grime = .30*smooth(.5, .8, noise(w, h, 60, 91))
    put("tag", (page, np.clip(m*.97+lit*.75+grime, 0, 1)))
    put("run_a", runs(*size("run_a"), "15140f", 80, 13, .85)); put("run_b", runs(*size("run_b"), "1b1a12", 81, 9, .75, (3., 14.), .07))
    put("rust", runs(*size("rust"), "55290f", 82, 7, .9, (2., 6.), .05)); put("drip", runs(*size("drip"), "20251a", 83, 16, .8, (4., 16.), .10))
    # Mud that the rain has thrown up at the foot of the walls.
    w, h = size("foot")
    y = np.linspace(1, 0, h)[:, None]
    a = smooth(.30, .75, noise(w, h, 70, 84)*.75+.28-.85*y+.25*noise(w, h, 9, 85))+smooth(.80, .9, noise(w, h, 7, 86, 2))*np.exp(-y*2.4)*.7
    put("foot", (np.ones((h, w, 3))*rgb("2b2519")*(.7+.6*noise(w, h, 20, 87))[..., None], np.clip(a*np.clip(1.15-y, 0, 1), 0, .9)*smooth(0, .03, 1-y)))
    w, h = size("moss")
    a = smooth(.52, .72, noise(w, h, 64, 88)+.25*(1-np.abs(np.linspace(-1, 1, h))[:, None])-.12+.22*(noise(w, h, 6, 89, 2)-.5))
    a *= smooth(0, 30, border(w, h))
    put("moss", (np.ones((h, w, 3))*rgb("2f3a1a")*(.5+1.*noise(w, h, 8, 90))[..., None], a*.92))
    for name, low, high, seed in (("blade_a", "3c3a1c", "6f7434", 100), ("blade_b", "4c3c22", "a08a55", 101), ("blade_c", "2c3318", "515c2a", 102), ("leaf", "2a3016", "5b5f2c", 103)):
        w, h = size(name)
        t = np.linspace(1, 0, h)[:, None, None]
        page = rgb(low)*(1-t)+rgb(high)*t
        put(name, (page*(.72+.56*noise(w, h, 14, seed))[..., None]*(1-.35*np.exp(-((np.arange(w)-w/2)/2.5)**2))[None, :, None], np.ones((h, w))))
    w, h = size("bare")
    a = smooth(.50, .62, noise(w, h, 46, 110)+.30*np.exp(-border(w, h)/16)-.05)
    put("bare", (rgb("4a2f1c")*(.5+1.*noise(w, h, 10, 111))[..., None], a*.93))
    w, h = size("oil")
    y, x = np.mgrid[-1:1:h*1j, -1:1:w*1j]
    a = smooth(1., .35, np.hypot(x, y)+.7*(noise(w, h, 50, 112)-.5))
    put("oil", (np.ones((h, w, 3))*rgb("3a3936"), a*.8))
    # Colour runs on under the clear parts, so that no fringe shows when it is seen from far.
    near = nd.distance_transform_edt(alpha < .02, return_distances=False, return_indices=True)
    colour = np.where((alpha < .02)[..., None], colour[near[0], near[1]], colour)
    Image.fromarray((np.dstack([colour, alpha]).clip(0, 1)*255+.5).astype("u1"), "RGBA").save(OUT, optimize=True)
    print(OUT.relative_to(ROOT), OUT.stat().st_size)


if __name__ == "__main__": build()
