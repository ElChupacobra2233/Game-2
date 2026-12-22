"""Original 76 mm die-cast school bus used as a dispatch marker.

Rebuild with python3 tools/map/bus.py. Model dimensions below are millimetres,
centred on the paper between the axles. +X is the bonnet, +Z the kerb side.
Reuses the project's offline hard-surface tools. Shading and colour are baked
into five glTF surfaces. No runtime dependencies or downloaded geometry.
"""
from pathlib import Path
from math import pi, sin, cos
import argparse
import sys
import random
import numpy as np
from PIL import Image, ImageDraw

from printshop import font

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
scrape = ("716554","Chrome")
brass = ("d4aa67","Chrome")
bead = "ffc03a"
resin = ("563d25","Gloss")
transfer = ("ffffff","Transfer")
side = m.rot_x(pi / 2)
end = m.rot_z(pi / 2)


def box(c, size, color, r=.055, steps=1, rot=m.I):
    if steps == 1 and r < .25:
        # Nobody sees a quarter of a millimetre rounded off, on any screen.
        return m.slab(c, size, color, rot)
    m.solid(c, size, color, r, rot=rot, segments=steps, fillets=steps)


def disk(c, radius, length, color, axis=side, r=.05, steps=10):
    if radius < .21:
        # A rivet: one face the size of its head is all that will ever show.
        out = np.sign(c[2])
        return m.quad((c[0], c[1], c[2] + out*length*.5), radius*1.8, radius*1.8, color, rot=m.rot_y(0. if out > 0 else pi))
    m.cylinder(c, radius, length, color, r, rot=axis, sides=steps, fillets=1)

def plate(x, y, z, w, h, color, rot=m.I):
    """Trim on the flank. Only its face shows."""
    m.quad((x, y, z), w, h, color, rot=m.rot_y(0. if z > 0 else pi) @ rot)


def decals(output):
    """Draw a tiny five-strip tampo print. Each section retains a clear margin."""
    im=Image.new("RGBA",(1024,512),(255,248,226,0))
    d=ImageDraw.Draw(im)
    ink="#211a13"
    d.text((512,70),"BELLWETHER  •  SD 04",font=font("narrow",107),fill=ink,anchor="mm")
    d.text((512,168),"S C H O O L   B U S",font=font("narrow",89),fill=ink,anchor="mm")
    d.text((512,282),"EMERGENCY     DOOR",font=font("narrow",92),fill=ink,anchor="mm")
    d.rounded_rectangle((8,369,637,494),radius=13,fill="#eee5ce",outline="#433e30",width=8)
    d.text((320,435),"BW   3 0 7",font=font("rubber",91),fill=ink,anchor="mm")
    d.text((743,454),"7",font=font("narrow",184),fill=ink,anchor="mm")
    d.regular_polygon((931,431,75),8,rotation=22.5,fill="#8d2015",outline="#e5d7aa",width=7)
    d.text((931,433),"STOP",font=font("narrow",49),fill="#f8edcf",anchor="mm")
    # Drop some of the screen ink where the casting has scuffed the plate.
    rng=np.random.default_rng(179)
    px=np.asarray(im).copy()
    px[:,:,3]=(px[:,:,3]*rng.uniform(.77,1.,(512,1024))).astype("uint8")
    px[rng.random((512,1024))<.025,3]=0
    Image.fromarray(px).save(output / "fleet.png",optimize=True)


def print_label(c,w,h,area,rot=m.I):
    uv=tuple(v/n for v,n in zip(area,(1024,512,1024,512)))
    m.quad(c,w,h,transfer,uv,rot=rot)


def roof():
    # Single bent panel with a rolled gutter, riveted seams, two roof vents
    # and service hatch. The arc carries the task light over the crown.
    def crown(z):
        return 24.18-.013*z*z-.000108*z**4
    def rollover(x):
        return .435*max(0,abs(x+6)-29.75)**2
    x=np.r_[-37.55,-37.42,-37.06,-36.5,-35.78,-34.,-5.,23.78,24.5,25.06,25.42,25.55]
    z=np.linspace(9.55,-9.55,17)
    pts=np.array([[(i,crown(j)-rollover(i),j) for j in z] for i in x])
    nx,nz=np.gradient(pts,axis=(0,1))
    normals=m.unit(np.cross(nx,nz))
    m.surface(pts,normals,m.joins(len(x),len(z),False),cream)
    for i in (-37.35,25.35):
        ext=m.rot_y(pi/2 if i>0 else -pi/2)
        box((i,21.56,0),(.59,2.23,16.35),yellow,.26)
        print_label((i+(.34 if i>0 else -.34),21.6,0),11.65,1.85,(0,113,1024,224),ext)
    for s in (-1,1):
        z=9.51*s
        m.rope([(-37.,21.31,z),(-36.47,21.75,z),(24.47,21.75,z),(25.,21.31,z)],.225,bead,sides=5)
        for j in (5.1,7.12):
            y=crown(j)
            m.rope([(-36.+rollover(-36.),y-.1,j*s),(-35.3,y,j*s),(23.3,y,j*s),(24.,y-.1,j*s)],.146,bead,sides=5)
        for j in np.arange(-35.1,23.,1.78):
            disk((j,21.18,9.53*s),.093,.16,brass,steps=6)
    for i in (-31.2,-23.25,-14.1,-2.5,7.1,17.7):
        pts=[(i,crown(z),z) for z in np.linspace(-9.47,9.47,10)]
        m.rope(pts,.141,yellow,sides=5)
        m.rope([(a+.18,b-.063,c) for a,b,c in pts],.083,lip,sides=4)
    # Hatch has a shadow gasket, steel retaining lip and fine ventilation rows.
    for x in (-27.4,11.65):
        box((x,24.02,0),(4.78,.42,6.14),lip,.17)
        box((x,24.24,0),(4.51,.48,5.97),yellow,.20)
        for t in (-1,1):
            box((x+1.76*t,24.51,0),(.4,.21,5.45),bead,.08)
        for t in np.linspace(-1.35,1.35,5):
            box((x+t,24.51,0),(.27,.14,4.5),lip,.066,rot=m.rot_z(-.28))
    # Old motor-pool inventory stencil on the rolled crown.
    print_label((-8.35,24.198,0),7.9,8.35,(653,348,827,512),m.rot_x(-pi/2))
    rng = random.Random(71)
    for _ in range(54):
        i = rng.uniform(-35.7, 23.9)
        j = rng.choice((-1,1))*rng.uniform(7.03,9.45)
        tangent=.026*j+.000432*j**3
        m.quad((i,crown(j)+.034,j),rng.uniform(.62,2.17),rng.uniform(.26,.77),
               rng.choice((rim,scrape,lip,brass)),rot=m.rot_x(-pi/2+np.arctan(tangent)))


def shell():
    # Rolled roof, inset skirt, curved engine cowling and running boards.
    box((-3.5, 4.5, 0), (65, 2.8, 13.6), rubber, .7)
    box((-6, 8.55, 0), (62.5, 10.1, 18.8), yellow, 1.15, 3)
    box((-6, 17, 0), (61.6, 8.8, 18.3), gold, .7)
    box((-6, 17.1, 0), (61.95, 7.9, 18.53), glass, .75)
    box((-6, 21.42, 0), (62.6, 2.34, 19.14), yellow, .86, 4)
    roof()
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
    for ref in (-1,1):
        for x in np.arange(26.4,33.8,.87):
            box((x,12.49,6.996*ref),(.38,1.7,.132),black,.04,rot=m.rot_z(.19))
        m.arc((29.3,4.36,9.75*ref),4.99,(.0,pi),.258,bead,steps=22)
        m.arc((-22.,4.36,9.47*ref),5.,(.0,pi),.32,gold,steps=22)
        m.arc((-22.,4.36,9.52*ref),4.78,(.0,pi),.27,black,steps=22)


def panels():
    for s in (-1, 1):
        for x in (-36, -29.6, -23.2, -16.8, -10.4, -4, 2.4, 8.8, 15.2, 23.1):
            box((x, 17.22, s*9.2), (.87, 7.8, .65), yellow, .15)
        for y in (6.24, 10.65, 12.96):
            box((-9, y, s*9.44), (55.1, .93, .64), black, .18)
            plate(-9, y+.31, s*9.771, 55.1, .09, scrape)
        print_label((-1.31,8.43,9.469*s),30.38,3.41,(0,0,1024,111),m.rot_y(0 if s==1 else pi))
        print_label((-32.16,8.33,9.469*s),4.3,3.25,(648,347,833,512),m.rot_y(0 if s==1 else pi))
        for x in (-33,-26.4,-20,-13.6,-7.2,-.8,5.6,12):
            box((x,19.89,9.39*s),(5.52,.37,.31),black,.09)
            plate(x,14.2,9.334*s,5.38,.83,resin)
        for x in (-34.1,-30.8,-29.7,-16.,-14.,-1.,0.,10.25,13.8):
            plate(x,11.76,9.56*s,.112,1.38,gold)
            plate(x,5.17,9.56*s,.112,1.2,gold)
        box((-6, 17, s*9.3), (60.2, .49, .3), rim)
        box((-6, 20.32, s*9.43), (60.9, .49, .38), black)
        box((-6, 21.04, s*9.53), (61.8, .46, .39), cream)
        for x in (-33, -26.5, -20, -13.6, -7.2, -.8, 5.6, 12):
            plate(x, 19.6, s*9.355, 5.4, .78, glint)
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
        for x in (-37.72, 25.72):
            disk((x, 21.63, s*7.04), .89, .74, red, end)
            disk((x, 21.63, s*4.98), .83, .72, amber, end)
        for y in (7.21, 10.1):
            disk((-37.33, y, s*7.46), 1.19, .41, rim, end)
            disk((-37.59, y, s*7.46), .91, .36, red, end)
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
    print_label((-38.01,6.65,0),4.62,1.53,(0,357,644,510),m.rot_y(-pi/2))
    print_label((-38.01,13.27,0),7.86,1.53,(0,224,1024,341),m.rot_y(-pi/2))
    for y in (5.4,11.24,18.75):
        box((-37.92,y,-4.08),(.58,1.27,.51),nickel,.16)
    disk((14.12,10.39,-10.11),3.07,.68,black,side,.25,8)
    print_label((14.12,10.39,-10.5),6.19,6.19,(850,349,1013,512),m.rot_y(pi))


def wheels():
    for x in (-22., 29.3):
        for s in (-1, 1):
            disk((x, 4.31, 8.43*s), 4.38, 3.74, rubber, r=.8, steps=30)
            disk((x, 4.31, 10.1*s), 3.99, 1.44, tyre, r=.55, steps=24)
            disk((x, 4.31, 10.81*s), 2.76, .39, black, steps=14)
            disk((x, 4.31, 11.04*s), 2.23, .49, rim, steps=13)
            disk((x, 4.31, 11.31*s), 1.64, .32, rubber, steps=12)
            disk((x, 4.31, 11.5*s), .92, .66, nickel, r=.23, steps=10)
            m.arc((x,4.31,11.07*s),2.35,(0.,2*pi),.154,rim,steps=20,sides=5)
            m.arc((x,4.31,10.83*s),3.15,(0.,2*pi),.098,rubber,steps=20,sides=5)
            for a in np.arange(0,2*pi,pi*.33333334):
                disk((x+1.27*cos(a),4.31+1.27*sin(a),11.52*s),.205,.33,rim,r=.06,steps=6)
                disk((x+1.91*cos(a+.45),4.31+1.91*sin(a+.45),11.31*s),.182,.13,black,r=.04,steps=5)
            for a in np.arange(0,2*pi,pi/13.):
                m.quad((x+4.40*cos(a),4.31+4.40*sin(a),8.5*s),2.46,.76,tyre,rot=m.rot_z(a)@m.rot_y(pi/2))


if __name__ == '__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output",type=Path,default=m.ROOT / "game/art")
    args=parser.parse_args()
    args.output.mkdir(parents=True,exist_ok=True)
    decals(args.output)
    m.fine = .1
    shell()
    panels()
    wheels()
    for group in m.objects["Stationery"].values():
        for verts, *_ in group:
            verts *= .001
    m.write(args.output / "bus7.glb")
