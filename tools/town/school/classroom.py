#!/usr/bin/env python3
"""The second sheet of paper things: what hangs in the kindergarten, the hall and the office.

	/tmp/venv/bin/python tools/town/school/classroom.py       8 s

Writes game/town/school/class.png, 2048 x 1024, with the same pens as prints.py.
Sixteen children were asked to paint their house. In five of the pictures somebody
in a yellow coat stands beside it, and none of those children sat together.
"""
from math import cos, pi, sin
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from prints import FISH, NAMES, ROOT, Page, cloud, oval, wobble

OUT = ROOT/"game/town/school/class.png"; WIDE, TALL = 2048, 1024; SIZE = np.array([WIDE, TALL])
CELLS = {f"letter_{i}": (157*(i % 13), 184*(i//13), 151, 178) for i in range(26)}
for i in range(16): CELLS[f"paint_{i}"] = (256*(i % 8), 372+190*(i//8), 250, 184)
CELLS |= {"board": (0, 756, 900, 262), "helpers": (908, 756, 280, 262), "clock": (1196, 756, 262, 262), "cork": (1466, 756, 300, 262), "map": (1774, 756, 268, 262)}
COATED = {1, 4, 9, 11, 14}

def letter(i):
    p = Page(151, 178, (.82, .80, .71), 900+i); c = chr(65+i)
    p.ink(p.line([(0, 6), (151, 6)], 9), FISH[i % 7], .85); p.text((75, 84), c+c.lower(), "bold", 92, (.10, .11, .15)); 
    for y in (128, 150): p.ink(p.line([(12, y), (139, y)], 1.3), (.45, .30, .28), .5)
    for x in (9, 142): p.ink(p.shape(oval(x, 14, 3, 3)), (.3, .28, .24))
    return p

def painting(i):
    r = np.random.default_rng(60+i); p = Page(250, 184, [(.80, .78, .70), (.70, .74, .78), (.80, .74, .62)][i % 3], 950+i)
    ground = 138+r.uniform(-8, 8)
    p.crayon(p.shape(wobble([(0, ground), *[(x, ground+3*sin(x*.05+i)) for x in range(20, 250, 20)], (250, ground), (250, 184), (0, 184)], 1., i)), [(.24, .42, .20), (.20, .36, .55), (.42, .30, .18)][i % 3], i, .7)
    if i % 4: p.crayon(p.shape(oval(r.uniform(180, 225), 32, 19, 18)), (.86, .66, .14), 2, .9)
    else:
        for k in range(26): x, y = r.uniform(0, 250), r.uniform(0, 110); p.ink(p.line([(x, y), (x-3, y+15)], 2), (.20, .32, .52), .7)
    x, w, h = r.uniform(40, 100), r.uniform(58, 86), r.uniform(48, 66); wall, roof = FISH[(i*3+1) % 7], FISH[(i*2+4) % 7]
    p.crayon(p.shape(wobble([(x, ground+4), (x, ground-h), (x+w, ground-h), (x+w, ground+4)], 1.2, i+3)), wall, i+1, .8)
    p.crayon(p.shape(wobble([(x-9, ground-h), (x+w/2, ground-h-34), (x+w+9, ground-h)], 1.2, i+5)), roof, i+2, .95)
    p.ink(p.shape([(x+w*.40, ground+4), (x+w*.40, ground-26), (x+w*.62, ground-26), (x+w*.62, ground+4)]), (.16, .11, .08), .9)
    for k in (.12, .72): p.ink(p.shape([(x+w*k, ground-h+12), (x+w*k+13, ground-h+12), (x+w*k+13, ground-h+26), (x+w*k, ground-h+26)]), (.84, .74, .34) if i in COATED and k > .5 else (.55, .66, .74), .9)
    at = r.uniform(12, 24) if x > 62 else x+w+22
    for k in range(1+i % 4):		# The family, as small as they feel.
        a, tall = at+k*17, 22+7*((k+i) % 3)
        if a > 236: break
        c = FISH[(i+k*2) % 7]; p.crayon(p.shape([(a-5, ground+8), (a+5, ground+8), (a+3, ground+8-tall*.65), (a-3, ground+8-tall*.65)]), c, k, 1.); p.ink(p.shape(oval(a, ground+8-tall*.8, 5, 5.5)), (.62, .46, .36), .9)
    if i in COATED:
        a = 226. if i % 2 else (14. if x > 40 else 232.); top = ground-86-6*(i % 3)
        m = p.shape(wobble([(a-9, ground+12), (a-10, top+26), (a-6, top+4), (a, top-2), (a+6, top+4), (a+10, top+26), (a+9, ground+12)], .9, i)); p.crayon(m, (.84, .66, .10), i, 1.)
        p.ink(p.shape(oval(a, top+13, 4.5, 6)), (.06, .06, .07), .95)
    p.text((r.uniform(60, 190), 172), NAMES[(i*7+2) % 48], "hand", 23, (.10, .10, .13), tilt=r.uniform(-4, 4))
    for q in ((6, 6), (244, 6)): p.ink(p.shape(oval(*q, 2.6, 2.6)), (.55, .12, .10))
    return p

def board():
    w, h = 900, 262; p = Page(w, h, (.085, .125, .105), 71); chalk = (.72, .73, .68)
    dust = np.clip(.5+.5*cloud(w, h, 26., 72)+.35*nd.gaussian_filter1d(cloud(w, h, 1.5, 73), 26, axis=1), 0, 2); p.a += (dust*.028)[..., None]
    def write(at, words, size, tilt=0., share=.8):
        q = Page(w, h, (0, 0, 0), 74); q.text(at, words, "hand", size, (1, 1, 1), "lm", 1., tilt); m = q.a[..., 0]*np.clip(.72+.35*cloud(w, h, .9, 75), 0, 1); p.ink(m, chalk, share)
    write((40, 52), "Today is Friday.", 46); write((40, 112), "The weather is rainy.", 46); write((40, 172), "14 of us are here.", 46)
    # Fourteen strokes, tied in fives, and one that was rubbed out with a thumb.
    for k in range(14): p.ink(p.line([(520+k*17+(k//5)*16, 150), (517+k*17+(k//5)*16, 192)] if k % 5 != 4 else [(520+(k-4)*17+(k//5)*16-9, 186), (520+(k-1)*17+(k//5)*16+12, 154)], 3.2), chalk, .75)
    p.ink(nd.gaussian_filter(p.shape(oval(826, 171, 24, 28)), 7), (.42, .44, .41), .40); p.ink(p.line([(822, 151), (819, 192)], 3.2), chalk, .22)
    write((520, 60), "Hh   house   home", 44); p.ink(p.line([(515, 94), (850, 92)], 2.), chalk, .5)
    write((40, 232), "Coats on. Hold hands.", 34, share=.55)
    return p

def helpers():
    p = Page(280, 262, (.78, .72, .52), 81); p.text((140, 26), "HELPERS", "bold", 30, (.12, .12, .15))
    for i, (job, who) in enumerate((("Fish", "Wendy"), ("Rabbit", "Owen"), ("Lights", "Todd"), ("Line leader", "Gail"), ("Door", ""))):
        y = 66+i*39; p.text((18, y), job, "sans", 19, (.16, .15, .16), "lm"); 
        if who: p.ink(p.shape([(150, y-15), (264, y-14), (263, y+15), (149, y+14)]), (.84, .82, .74)); p.text((206, y), who, "hand", 27, FISH[i])
        else: p.ink(p.shape([(150, y-15), (264, y-14), (263, y+15), (149, y+14)]), (.70, .64, .45), .8)
    return p

def clock():
    p = Page(262, 262); c = 131
    p.ink(p.shape(oval(c, c, 128, 128)), (.06, .06, .06), 1., True); p.ink(p.shape(oval(c, c, 117, 117)), (.80, .78, .69))
    for k in range(60):
        a = k*pi/30; p.ink(p.line([(c+(100 if k % 5 == 0 else 106)*sin(a), c-(100 if k % 5 == 0 else 106)*cos(a)), (c+112*sin(a), c-112*cos(a))], 4 if k % 5 == 0 else 1.4), (.07, .07, .07))
    for k in range(1, 13): p.text((c+82*sin(k*pi/6), c-82*cos(k*pi/6)), str(k), "sans", 26, (.07, .07, .07))
    p.text((c, 170), "STANDARD ELECTRIC", "sans", 8, (.2, .2, .2))
    for hours, length, wide in ((10+52/60, 58, 8), (52/5, 92, 5)):	# 10:52, like every paper of this night.
        a = hours*pi/6; p.ink(p.line([(c-16*sin(a), c+16*cos(a)), (c+length*sin(a), c-length*cos(a))], wide), (.05, .05, .05), 1.)
    p.ink(p.shape(oval(c, c, 7, 7)), (.05, .05, .05)); return p

def cork():
    p = Page(300, 262, (.50, .36, .21), 91); g = cloud(300, 262, 1.6, 92); p.a *= (1+.16*g)[..., None]; p.a *= (1-.25*np.clip(cloud(300, 262, 2.2, 93)-1.6, 0, 1))[..., None]; return p

def fire_map():
    p = Page(268, 262, (.80, .78, .71), 95); ink = (.13, .14, .18); p.text((134, 24), "WAY OUT", "bold", 27, (.50, .07, .05))
    for a, b, c, d in ((20, 108, 248, 128), (20, 128, 40, 190), (8, 190, 72, 240), (110, 128, 136, 166), (160, 128, 204, 166), (20, 66, 52, 108), (56, 66, 92, 108), (96, 66, 132, 108), (136, 66, 172, 108), (176, 66, 212, 108)): p.ink(p.line([(a, b), (c, b), (c, d), (a, d), (a, b)], 1.8), ink, .85)
    p.ink(p.line([(42, 214), (30, 206), (30, 119), (122, 119), (122, 176)], 4), (.60, .10, .07), .85); p.ink(p.shape([(113, 170), (131, 170), (122, 186)]), (.60, .10, .07)); p.text((40, 222), "K", "bold", 20, ink); p.text((184, 200), "Buses load\nat the front.", "sans", 14, ink); return p

def main():
    pages = {f"letter_{i}": letter(i) for i in range(26)} | {f"paint_{i}": painting(i) for i in range(16)} | {"board": board(), "helpers": helpers(), "clock": clock(), "cork": cork(), "map": fire_map()}
    out = np.zeros((TALL, WIDE, 4))
    for name, (x, y, w, h) in CELLS.items():
        p = pages[name]; assert (p.w, p.h) == (w, h) and x+w <= WIDE and y+h <= TALL, name
        out[y:y+h, x:x+w, :3] = p.a; out[y:y+h, x:x+w, 3] = p.alpha
    hole = out[..., 3] < .5; i = nd.distance_transform_edt(hole, return_distances=False, return_indices=True); out[..., :3] = out[..., :3][i[0], i[1]]
    Image.fromarray((out.clip(0, 1)*255+.5).astype("u1")).save(OUT, optimize=True); print(OUT.relative_to(ROOT), OUT.stat().st_size)

if __name__ == "__main__": main()
