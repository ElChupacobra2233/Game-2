"""Original 76 mm die-cast school bus used as a dispatch marker.

Rebuild with python3 tools/map/bus.py. Model dimensions below are millimetres,
centred on the paper between the axles. +X is the bonnet, +Z the kerb side.
Reuses the project's offline hard-surface tools. Shading and colour are baked
into four glTF surfaces. No runtime dependencies or downloaded geometry.
"""
from pathlib import Path
from math import pi
import sys
import random
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "desk"))
import model as m

yellow = "efaa29"
gold = "d18a22"
cream = "ffc848"
lip = "a15a14"
rubber = ("221d1a", "Rubber")
tyre = ("302a27", "Rubber")
black = "181917"
glass = ("102431", "Gloss")
glint = ("34515d", "Gloss")
red = ("982116", "Gloss")
amber = ("eb8026", "Gloss")
nickel = ("c6bfb3", "Chrome")
rim = ("a99a81", "Chrome")
side = m.rot_x(pi / 2)
end = m.rot_z(pi / 2)


def box(c, size, color, r=.055, steps=1, rot=m.I):
    m.solid(c, size, color, r, rot=rot, segments=steps, fillets=steps)


def disk(c, radius, length, color, axis=side, r=.05, steps=10):
    m.cylinder(c, radius, length, color, r, rot=axis, sides=steps, fillets=1)


def shell():
    # Rolled roof, inset skirt, curved engine cowling and running boards.
    box((-3.5, 4.5, 0), (65, 2.8, 13.6), rubber, .7)
    box((-6, 10.3, 0), (62.5, 13.3, 18.8), yellow, 1.15, 2)
    box((-6, 17, 0), (61.6, 8.8, 18.3), gold, .7)
    box((-6, 17.1, 0), (61.95, 7.9, 18.53), glass, .75)
    box((-6, 21.48, 0), (62.2, 2.4, 18.9), yellow, .86, 2)
    box((-6.1, 22.6, 0), (62.4, 2, 18.94), cream, .83, 2)
    box((-6, 23.16, 0), (61.1, 1.8, 16.9), cream, .76, 2)
    for z in (-4.7, 4.7):
        box((-6, 24.04, z), (57.1, .35, .67), cream, .14)
    for x in (-21, 0, 14):
        box((x, 24.03, 0), (.38, .32, 15), yellow, .1)
    # Fleet number on roof with an angled diagonal.
    box((-8.3, 24.08, -2.26), (4.45, .15, .88), black)
    box((-7.44, 24.08, .12), (.92, .15, 5.3), black, rot=m.rot_y(-.44))
    box((29.2, 8.9, 0), (13.9, 9.8, 13.4), yellow, 1.5, 2)
    box((29.35, 13.3, 0), (13.3, 2.37, 13.95), cream, 1., 2)
    box((30.7, 14.4, 0), (8.8, .52, 5.6), yellow, .23)
    box((36.2, 9.6, 0), (.8, 8.9, 9.7), rim, .28)
    box((36.68, 9.7, 0), (.21, 7.8, 8.85), rubber, .07)
    for y in np.arange(6.1, 13.4, 1.07):
        box((36.9, y, 0), (.36, .39, 8.9), nickel)
    for x in (-37.4, 37.05):
        box((x, 4.24, 0), (2.05, 2.54, 19.95), black, .52)
        box((x, 4.5, 0), (2.15, .36, 19.98), rim)


def panels():
    for s in (-1, 1):
        for x in (-36, -29.6, -23.2, -16.8, -10.4, -4, 2.4, 8.8, 15.2, 23.1):
            box((x, 17.22, s*9.2), (.87, 7.8, .65), yellow, .15)
        for y in (6.24, 10.65, 12.96):
            box((-9, y, s*9.44), (55.1, .93, .64), black, .18)
        box((-6, 17, s*9.3), (60.2, .49, .3), rim)
        box((-6, 20.32, s*9.43), (60.9, .49, .38), black)
        box((-6, 21.04, s*9.53), (61.8, .46, .39), cream)
        for x in (-33, -26.5, -20, -13.6, -7.2, -.8, 5.6, 12):
            box((x, 19.6, s*9.28), (5.4, .78, .15), glint)
        for x in (-33, -3, 12, 22):
            disk((x, 21.91, s*9.5), .46, .5, amber)
        # Raised marker plates and steel rub rails.
        box((-34, 9.07, 9.45*s), (4.6, .62, .24), lip)
        box((22.7, 11.6, s*9.51), (1.8, .78, .29), amber)
        box((30.3, 7.04, s*7.54), (11.71, 5.95, 4.55), gold, 1.2, 2)
        box((30.2, 9.03, s*7.54), (12.65, 2.74, 5.02), yellow, .88)
        disk((35.78, 8.64, s*7.2), 1.56, 1.4, rim, end)
        disk((36.58, 8.64, s*7.2), 1.22, .48, ("f5ead3","Gloss"), end)
        box((25.12, 17.9, s*4.18), (.5, 6.15, 7.1), glint, .2)
        for x in (-37.16, 25.16):
            disk((x, 21.63, s*7.04), .89, .74, red, end)
            disk((x, 21.63, s*4.98), .83, .72, amber, end)
        for y in (7.21, 10.1):
            disk((-37.24, y, s*7.46), 1.08, .55, red, end)
        box((-37.1, 17.68, s*6.05), (.47, 5.66, 4.25), glass, .16)
        box((-37.44, 12.3, s*4.39), (.57, 16.46, .6), lip)
        m.rope([(24.28, 18.2, 8.97*s), (24.7, 18.87, 11.94*s), (25.56, 17.46, 12.6*s)], .31, rim, sides=5)
        box((25.5, 16.37, 12.52*s), (1.02, 3.45, 1.52), black, .34)
    # Passenger door. The upper glazing sits taller than the rear windows.
    box((19.21, 12.47, 9.5), (7.42, 16.74, .6), black, .11)
    for x in (17.49, 20.9):
        box((x, 12.75, 9.89), (2.76, 14.23, .42), glint)
        box((x, 13.8, 10.12), (2.88, .78, .28), black)
    box((19.17, 4.2, 9.86), (8.42, .82, 1.34), rim)
    box((-37.61, 12.6, 0), (.48, 15.75, 8.24), gold)
    box((-37.87, 17.42, 0), (.43, 5.32, 6.92), glint)
    box((-37.94, 11.48, 0), (.56, .85, 8.46), black)
    box((-38.02, 9.31, 2), (.65, .43, 2.1), nickel)
    box((-37.9, 6.65, 0), (.44, 1.53, 3.16), ("eee2c7","Gloss"))
    box((-37.58, 21.91, 0), (.64, 1.12, 7.53), black)
    # Almost invisible roof chips in the corners touched by dispatchers.
    rng = random.Random(7)
    for _ in range(37):
        x = rng.uniform(-34.4, 22.9)
        z = rng.choice((-1, 1)) * rng.uniform(5.76, 7.68)
        m.quad((x, 24.09, z), rng.uniform(.13, .85), rng.uniform(.09, .49), rng.choice((rim, lip, gold)), rot=m.rot_x(-pi/2))


def wheels():
    for x in (-22., 29.3):
        for s in (-1, 1):
            disk((x, 4.31, 8.43*s), 4.47, 3.74, rubber, r=.8, steps=18)
            disk((x, 4.31, 10.1*s), 3.99, 1.44, tyre, r=.55, steps=18)
            disk((x, 4.31, 10.81*s), 2.76, .39, black, steps=14)
            disk((x, 4.31, 11.04*s), 2.23, .49, rim, steps=13)
            disk((x, 4.31, 11.31*s), 1.64, .32, rubber, steps=12)
            disk((x, 4.31, 11.5*s), .92, .66, nickel, r=.23, steps=10)


if __name__ == '__main__':
    shell()
    panels()
    wheels()
    for group in m.objects["Stationery"].values():
        for verts, *_ in group:
            verts *= .001
    m.write(m.ROOT / 'game/art/bus7.glb')
