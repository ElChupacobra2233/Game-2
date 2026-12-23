#!/usr/bin/env python3
"""The ground in front of the school and the letters over its doors.

	/tmp/venv/bin/python tools/town/school/yard.py       4 s

yard_stuff, yard_lie, yard_light .png: see tools/town/air/README.md, "A ground of
your own". name.png: the letters over the doors.
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd

ROOT = Path(__file__).resolve().parents[3]; OUT = ROOT/"game/town/school"
sys.path[:0] = [str(ROOT/"tools/town/school"), str(ROOT/"tools/kit")]
X0, X1, Z0, Z1 = -44., 64., -34., 50.		# as YARD in plan.gd
S = 8
W, H = int((X1-X0)*S), int((Z1-Z0)*S)
x, z = np.meshgrid(X0+(np.arange(W)+.5)/S, Z0+(np.arange(H)+.5)/S)

def cloud(metres, seed):
    a = nd.gaussian_filter(np.random.default_rng(seed).standard_normal((H, W)), metres*S, mode="wrap"); return (a-a.mean())/a.std()
def step(a, b, v): t = np.clip((v-a)/(b-a), 0, 1); return t*t*(3-2*t)
def patch(x0, x1, z0, z1, soft=.25, torn=.10):
    """1 inside of a rectangle, with an edge that has crumbled."""
    e = np.minimum(np.minimum(x-x0, x1-x), np.minimum(z-z0, z1-z))+torn*(cloud(.3, 5)+cloud(1.1, 6)); return step(-soft, soft, e)

def ground():
    road = patch(-99, 99, 24.1, 30.9); lot = patch(1., 27., 9.6, 24.6, .3); lane = patch(17.6, 21.6, -5, 12, .3); drive = np.maximum(np.maximum(road, lot), lane)
    path = np.maximum.reduce([patch(-1.9, .9, 5.4, 10.2, .06, .012), patch(-7.9, 18.2, 7.9, 9.5, .06, .012), patch(16.3, 18.1, -1.2, 9.5, .06, .012)])
    shoulder = np.maximum(patch(-99, 99, 22.6, 32.4, .5), patch(16.3, 23., -7, 13, .5))
    beds = np.maximum(patch(-8, 16.3, 5.4, 7.9, .1), patch(-8, -6.6, 5.4, 14, .2))
    gravel = shoulder*(1-drive)*(1-path); grass = (1-drive)*(1-path)*(1-.85*shoulder)
    worn = np.clip(.16*cloud(1.6, 11)+.12, 0, 1)*grass
    mud = np.clip(beds*(1-path)*.75+worn+.9*step(.8, 1.6, cloud(2.4, 12))*grass, 0, 1); grass = grass*(1-.8*mud)
    cracks = np.clip(.45+.22*cloud(1.2, 13), 0, 1)*drive*(1-.6*road)
    stuff = np.dstack([cracks, gravel, mud, grass])
    # Water stands in the lot where it has sunk, in the wheel tracks and along the walk.
    pool = .43+.030*cloud(2.8, 14)+.018*cloud(.8, 15)
    track = np.exp(-((np.abs(z-19.2)-.8)/.28)**2)*patch(2, 26, 15, 23)+np.exp(-((np.abs(np.abs(z-27.5)-1.7)-.75)/.3)**2)*road
    pool += .045*track+.05*patch(6, 14, 11, 16, 2.2)+.045*patch(-4, 3, 10, 14, 1.6)+.05*beds
    pool = np.where(path > .5, np.minimum(pool, .40), pool)
    leaves = np.clip(.30+.22*cloud(1.4, 17)+.35*np.exp(-((z-24.)/.7)**2)+.3*beds, 0, 1)*(1-.7*road)
    lie = np.dstack([pool, np.clip(track, 0, 1), leaves, path])
    # Open sky, less of it under the wall. No lamp of the rooms lands out here, the street lamp always does.
    wall = np.hypot(np.maximum(np.maximum(-15.4-x, x-16.3), 0), np.maximum(np.maximum(-3.1-z, z-5.5), 0)); wing = np.hypot(np.maximum(np.maximum(-15.4-x, x+8), 0), np.maximum(np.maximum(5.5-z, z-13.6), 0))
    sky = 1-.5*np.exp(-np.minimum(wall, wing)/1.3)
    light = np.dstack([sky, 0*sky, 0*sky, 0*sky])
    for name, a in (("stuff", stuff), ("lie", lie), ("light", light)):
        Image.fromarray((np.clip(a, 0, 1)*255+.5).astype("u1"), "RGBA").save(OUT/f"yard_{name}.png", optimize=True)

def name():
    f = ImageFont.truetype(str(ROOT/"game/ui/fonts/BarlowCondensed-ExtraBold.ttf"), 128); m = Image.new("L", (2048, 192)); d = ImageDraw.Draw(m)
    words = "BELLWETHER  ELEMENTARY  SCHOOL"; wide = sum(d.textlength(c, f)+10 for c in words); at = 1024-wide/2
    for c in words: d.text((at, 96), c, 255, f, anchor="lm"); at += d.textlength(c, f)+10
    a = np.asarray(m.resize((1024, 96), Image.LANCZOS))/255.; r = np.random.default_rng(3)
    # Bronze that has run green down the stone.
    run = nd.gaussian_filter1d(a, 1.2, axis=1); down = np.zeros_like(a)
    for y in range(1, 96): down[y] = np.maximum(run[y], down[y-1]*.972)
    grain = nd.gaussian_filter(r.standard_normal((96, 1024)), 1.); shade = nd.shift(a, (3, 2), order=1)*(1-a)
    stone = np.array([.47, .45, .40])*(1+.05*grain[..., None])*(1-.45*shade[..., None]); stone = stone*(1-.30*down[..., None]*np.array([1., .55, .7]))
    lit = np.clip(a-nd.shift(a, (2, 1.5), order=1), 0, 1); bronze = np.array([.155, .125, .080])+lit[..., None]*.20
    Image.fromarray((np.clip(stone*(1-a[..., None])+bronze*a[..., None], 0, 1)*255).astype("u1")).save(OUT/"name.png", optimize=True)

if __name__ == "__main__":
    for make in (ground, name):
        if len(sys.argv) < 2 or make.__name__ in sys.argv[1:]: make()
