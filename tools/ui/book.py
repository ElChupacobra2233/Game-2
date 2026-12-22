#!/usr/bin/env python3
"""The dispatcher's log, open on the blotter, as it lies in front of the chair.

The book is modelled and pictured once under each kind of light by itself.
game/ui/book.gdshader gives each its colour and strength of the moment.

    game/ui/book_lamp.png   the desk lamp, and in alpha the window side
    game/ui/book_room.png   the tubes and everything else from above

Whatever is written in it is drawn by the game. open_of() in
game/ui/book.gdshaderinc and in documents.gd says where a place of the flat
layout comes to lie on these leaves. It has to stay the same as seen() here,
and the rulings start at RULE and follow each other by PITCH.

    python tools/ui/book.py [--quick] [--leaf]        then import the project

    python tools/ui/book.py --file                    game/art/journal.png

The personnel file is a book of the same make. It is pictured from straight
above, filling the frame with its boards, because its pages are laid out flat.
"""
from pathlib import Path
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from scipy.ndimage import gaussian_filter

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT/"game/ui"
WORK = ROOT/"build/book"
QUICK = "--quick" in sys.argv
CROP = next((list(map(float, a[7:].split(","))) for a in sys.argv if a.startswith("--crop=")), None)

# The layout is 1050 by 552 pixels, its middle at (640, 318) of the screen.
W, H = 1050, 552
MIDDLE = np.array([640., 318.])
KX, KY = 2.807, 2.636           # pixels to a millimetre, across and down
RULE, PITCH = 70, 28
TILT, FAR = np.radians(20.), 1300.      # millimetres from the eye
LENS = KX*FAR
FRAME = np.array([1760, 960])   # what the pictures cover, round (640, 360)
SHARP = .5 if QUICK else 1.2    # pictured pixels to one of the layout
COVER = 3.                      # thickness of the boards
THICK = (8.5, 5.5)              # leaves to the left and to the right
LINES = 17
MARGINS = (35.5, 38.2, 553., 555.7)
FILE = "--file" in sys.argv
if FILE:
    KY = KX
    FRAME = np.array([1134, 632])
    MIDDLE = np.array([640., 360.])
    W, H = 1119, 620
    RULE, PITCH, LINES = 70.4, 29.6, 18
    TILT, FAR = 0., 2600.
    LENS = KX*FAR
    SHARP = .5 if QUICK else 2100/1134
    THICK = (5., 9.)
    MARGINS = (33.5, 36.4, 1079., 1081.9)
rng = np.random.default_rng(1965 if FILE else 1997)


def height(x):
    """How high the open leaf stands, x millimetres from the sewing."""
    u = np.abs(x)
    q = (u-24.)/21.
    return COVER+np.where(x < 0., *THICK)*(1.-np.exp(-u/7.))+5.2*np.exp(-q*q)


def seen(px, py):
    """From the flat layout, in pixels of the screen, to where it is seen."""
    x, y = (px-MIDDLE[0])/KX, (MIDDLE[1]-py)/KY
    z = height(x)
    depth = FAR+y*np.sin(TILT)-z*np.cos(TILT)
    return MIDDLE[0]+LENS*x/depth, MIDDLE[1]-LENS*(y*np.cos(TILT)+z*np.sin(TILT))/depth


def cloud(shape, size, wrap=True):
    z = gaussian_filter(rng.standard_normal(shape), size, mode="wrap" if wrap else "reflect")
    return (z/z.std()).astype(np.float32)


def linear(c):
    c = np.asarray(c, float)
    return np.where(c <= .04045, c/12.92, ((c+.055)/1.055)**2.4)


def leaves(k=2):
    """Both open pages, flat, k dots to a pixel of the layout."""
    w, h = W*k, H*k
    y, x = np.mgrid[:h, :w].astype(np.float32)/k
    tone = np.ones((h, w), np.float32)
    tone += .010*cloud((h, w), 60*k)+.012*cloud((h, w), 9*k)+.010*cloud((h, w), .8)
    # Every hand that turned a leaf took it by the lower outer corner.
    edge = np.minimum(np.minimum(x-8, W-8-x), np.minimum(y-6, H-6-y))
    dirt = .16*np.exp(-np.maximum(edge, 0)/13.)*(1+.4*cloud((h, w), 16*k))
    for cx, cy, r, a in [(34, 520, 70, .16), (1012, 512, 84, .21), (1000, 60, 60, .06), (300, 500, 150, .03), (760, 520, 170, .035)]:
        dirt += a*np.exp(-((x-cx*W/1050)**2+(y-cy*H/552)**2)/r**2)*(1+.35*cloud((h, w), 7*k))
    page = np.array([.735, .690, .560], np.float32)*np.clip(tone, .8, 1.1)[..., None]
    page *= 1-np.clip(dirt, 0, .6)[..., None]*np.array([.62, .80, 1.05], np.float32)

    def print_on(layer, colour, share):
        nonlocal page
        a = np.asarray(layer, np.float32)[..., None]/255*share
        page = page*(1-a)+page*np.asarray(colour, np.float32)*a
    # The other side shows through, and the leaf before has left its ink.
    hand = ImageFont.truetype(str(ROOT/"game/desk/DeskPencil.ttf"), 27*k)
    through = Image.new("L", (w, h))
    d = ImageDraw.Draw(through)
    letters = list("aeionrstlmuhdpwgcbfyk")
    for left in (48, W-484):
        for n in range(1, LINES):
            if rng.random() < .16: continue
            words = " ".join("".join(rng.choice(letters, rng.integers(2, 8))) for _ in range(rng.integers(2, 7)))
            d.text(((left+rng.integers(0, 22))*k, (RULE+PITCH*n-22)*k+rng.integers(-3, 4)), words[:32], font=hand, fill=255)
    through = through.transpose(Image.Transpose.FLIP_LEFT_RIGHT).filter(ImageFilter.GaussianBlur(1.7*k))
    print_on(through, (.62, .70, .86), .12 if FILE else .30)
    # Ledger rulings from a ruling pen, a little faded and never quite even.
    rules = Image.new("L", (w*2, h*2))
    d = ImageDraw.Draw(rules)
    for left, right in ((12, W/2-1), (W/2+1, W-12)):
        for n in range(LINES):
            for off in ((0, 2.6) if n == 0 else (0,)):
                at = RULE+PITCH*n+off
                wave = np.cumsum(rng.normal(0, .02, 60))
                pts = [((left+(right-left)*i/59.)*k*2, (at+wave[i]-wave.mean())*k*2) for i in range(60)]
                d.line(pts, fill=int(rng.uniform(165, 225)), width=max(1, round(1.05*k*2*rng.uniform(.75, 1.05))))
    rules = rules.resize((w, h), Image.Resampling.LANCZOS)
    a = np.asarray(rules, np.float32)*(1+.22*cloud((h, w), 6*k)+.10*cloud((h, w), 1.2))
    print_on(np.clip(a, 0, 255), (.40, .56, .64), .74)
    margin = Image.new("L", (w*2, h*2))
    d = ImageDraw.Draw(margin)
    for at in MARGINS:
        d.line([(at*k*2, 0), ((at+rng.uniform(-.4, .4))*k*2, h*2)], fill=205, width=k*2)
    print_on(margin.resize((w, h), Image.Resampling.LANCZOS), (.72, .30, .26), .62)
    # A cup that stood on it, some drops, foxing.
    cx, cy = (W-84, 74) if FILE else (944, 470)
    ring = np.hypot(x-cx+2*np.sin(y/17), (y-cy)*1.02)-49
    a = np.exp(-(ring/1.5)**2)*(.35+.65*(cloud((h, w), 20*k) > -.2))*(x > cx-44)+.12*(ring < 0)
    print_on(np.clip(gaussian_filter(a, .5*k), 0, 1)*255, (.60, .45, .30), .50)
    spots = np.zeros((h, w), np.float32)
    for _ in range(34):
        cx, cy, r = rng.uniform(10, W-10), rng.uniform(8, H-8), rng.uniform(.6, 2.6)
        spots += rng.uniform(.15, .6)*np.exp(-((x-cx)**2+(y-cy)**2)/r**2)
    print_on(np.clip(spots, 0, 1)*255, (.62, .42, .24), .8)
    return np.clip(page, 0, 1)


def blotter(n=1536):
    """Green blotting paper with the ink of thirty-six years, 480 mm across."""
    y, x = np.mgrid[:n, :n].astype(np.float32)/n*480.
    felt = 1+.09*cloud((n, n), 1.)+.07*cloud((n, n), 3.)+.10*cloud((n, n), 40)
    c = np.array([.062, .074, .046], np.float32)*felt[..., None]
    fade = np.clip(cloud((n, n), 90)*.5, -1, 1)
    c *= (1+.18*fade)[..., None]
    marks = Image.new("L", (n, n))
    d = ImageDraw.Draw(marks)
    hand = ImageFont.truetype(str(ROOT/"game/desk/DeskPencil.ttf"), 40)
    for _ in range(46):
        word = "".join(rng.choice(list("aeionrstlmuhd"), rng.integers(3, 9)))
        tile = Image.new("L", (360, 70))
        ImageDraw.Draw(tile).text((4, 6), word, font=hand, fill=int(rng.uniform(60, 190)))
        tile = tile.transpose(Image.Transpose.FLIP_LEFT_RIGHT).rotate(rng.uniform(-16, 16), expand=True)
        marks.paste(255, (int(rng.uniform(0, n-200)), int(rng.uniform(0, n-90))), tile)
    for _ in range(60):
        cx, cy, r = rng.uniform(0, n), rng.uniform(0, n), abs(rng.normal(0, 5))+1.5
        d.ellipse((cx-r, cy-r*rng.uniform(.7, 1.2), cx+r, cy+r), fill=int(rng.uniform(90, 230)))
    ink = np.asarray(marks.filter(ImageFilter.GaussianBlur(1.6)), np.float32)[..., None]/255
    c = c*(1-ink*.72*np.array([.95, .9, .55], np.float32))
    ring = np.exp(-((np.hypot(x-52, y-330)-41)/1.1)**2)*(cloud((n, n), 30) > -.5)
    c *= 1-.45*gaussian_filter(ring, 1.)[..., None]
    wear = np.clip(cloud((n, n), 22)-1.1, 0, 1)*.35
    c = c*(1-wear[..., None])+wear[..., None]*np.array([.115, .120, .085], np.float32)
    return np.clip(c, 0, 1), felt


def oak(n=1024):
    y, x = np.mgrid[:n, :n].astype(np.float32)/n
    warp = cloud((n, n), (60, 200))*.02
    grain = gaussian_filter(rng.standard_normal((n, n)), (1.1, 60), mode="wrap")
    grain /= grain.std()
    rings = np.sin((y+warp)*150+cloud((n, n), (20, 240))*1.4)
    v = 1+.16*grain+.13*rings
    pores = np.clip(gaussian_filter(rng.standard_normal((n, n)), (.7, 9), mode="wrap")*6-.9, 0, 1)
    c = np.array([.190, .098, .044], np.float32)*v[..., None]*(1-.55*pores[..., None])
    return np.clip(c, 0, 1), grain


def cloth(n=512):
    y, x = np.mgrid[:n, :n]
    weave = .5*np.sin(x*2*np.pi/6)*np.cos(y*np.pi/3)+.5*np.sin(y*2*np.pi/6)
    v = 1+.16*weave+.12*cloud((n, n), 1.)+.10*cloud((n, n), 30)
    return np.clip(np.array([.040, .052, .036], np.float32)*v[..., None], 0, 1), weave


def build():
    import bpy
    from mathutils import Vector
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    c = scene.cycles
    c.device, c.samples, c.use_denoising, c.max_bounces, c.seed = "CPU", 24 if QUICK else 30, True, 6, 1997
    scene.render.threads_mode, scene.render.threads = "FIXED", 2
    size = (FRAME*SHARP).round().astype(int)
    scene.render.resolution_x, scene.render.resolution_y = int(size[0]), int(size[1])
    if CROP:            # left, top, right and bottom of the layout, to look closer
        a = (np.array(CROP).reshape(2, 2)-[640, 360])/FRAME+.5
        scene.render.use_border = scene.render.use_crop_to_border = True
        scene.render.border_min_x, scene.render.border_max_x = a[:, 0]
        scene.render.border_min_y, scene.render.border_max_y = 1-a[1, 1], 1-a[0, 1]
    scene.view_settings.view_transform = "Raw"
    scene.render.image_settings.file_format = "OPEN_EXR"

    def sheet(name, a):
        a = np.asarray(a, np.float32)
        if a.ndim == 2: a = np.repeat(a[..., None], 3, 2)
        im = bpy.data.images.new(name, a.shape[1], a.shape[0], alpha=False, float_buffer=True)
        im.colorspace_settings.name = "Non-Color"
        full = np.ones((*a.shape[:2], 4), np.float32)
        full[..., :3] = a[::-1]
        im.pixels.foreach_set(full.ravel())
        return im

    def material(name, colour, rough=.8, bump=None, depth=.05, gloss=.3, sheen=0.):
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        t = m.node_tree
        s = t.nodes["Principled BSDF"]

        def read(im):
            n = t.nodes.new("ShaderNodeTexImage")
            n.image = im
            return n.outputs[0]
        if isinstance(colour, tuple): s.inputs["Base Color"].default_value = (*colour, 1.)
        else: t.links.new(read(colour), s.inputs["Base Color"])
        s.inputs["Roughness"].default_value = rough
        s.inputs["Specular IOR Level"].default_value = gloss
        s.inputs["Sheen Weight"].default_value = sheen
        if bump:
            b = t.nodes.new("ShaderNodeBump")
            b.inputs["Distance"].default_value = depth
            t.links.new(read(bump), b.inputs["Height"])
            t.links.new(b.outputs[0], s.inputs["Normal"])
        return m

    def solid(name, p, faces, uv, mat, smooth=True):
        m = bpy.data.meshes.new(name)
        m.from_pydata((np.asarray(p)/10.).tolist(), [], [list(map(int, f)) for f in faces])
        m.uv_layers.new(name="flat")
        idx = np.empty(len(m.loops), np.int32)
        m.loops.foreach_get("vertex_index", idx)
        m.uv_layers["flat"].data.foreach_set("uv", np.asarray(uv, np.float32)[idx].ravel())
        m.polygons.foreach_set("use_smooth", np.full(len(m.polygons), smooth))
        m.materials.append(mat)
        o = bpy.data.objects.new(name, m)
        scene.collection.objects.link(o)
        return o

    def net(rows, cols):
        i = np.arange(rows*cols).reshape(rows, cols)
        return np.stack([i[:-1, :-1], i[:-1, 1:], i[1:, 1:], i[1:, :-1]], -1).reshape(-1, 4)

    page = leaves()
    tooth = cloud((1024, 1024), 1.2)*.5+cloud((1024, 1024), 4)*.35
    paper = material("Paper", sheet("page", page), .86, None, gloss=.22)
    stack = material("Leaves", (.56, .49, .36), .9, gloss=.15)
    old = material("Old leaves", (.43, .35, .235), .9, gloss=.15)
    bottom, top = -(H-14)/2/KY, (H-14)/2/KY
    reach = (W/2-8)/KX

    def leaf(side, drop, wide, low, high, mat, name, ripple, fine=1):
        """One leaf as it lies on those below it."""
        cols, rows = 110//fine, 46//fine
        u = reach*wide*np.linspace(0, 1, cols)**1.35
        y = np.linspace(low, high, rows)
        uu, yy = np.meshgrid(u, y)
        x = side*uu
        z = height(x)-COVER
        z = COVER+z*(1-drop)+ripple(uu/reach, yy)*np.clip(uu/40, 0, 1)
        uv = np.stack([(x*KX+W/2)/W, (yy*KY+H/2)/H], -1)
        p = np.stack([x, yy, z], -1)
        if side > 0 and drop == 0.:
            # The corner that is taken to turn it.
            d = np.clip(((uu-reach*wide+16)+(low+20-yy))/22., 0, None)
            p[..., 2] += 3.4*d**1.6
            p[..., 0] -= .9*d**2
            p[..., 1] += .8*d**2
        f = net(rows, cols)
        return solid(name, p.reshape(-1, 3), f if side > 0 else f[:, ::-1], uv.reshape(-1, 2), mat)

    def waves(a, b, c_, d):
        return lambda s, y: a*(.45*np.sin(4.1*s+b+y/61.)+.35*np.sin(7.3*s-y/38.+c_)*s+.5*np.sin(y/29.+d)*s**3)
    for side in (-1, 1):
        leaf(side, 0., 1., bottom, top, paper, "Leaf", waves(.55, 1.+side, .4, 2.*side))
        count = 9 if side < 0 else 7
        for i in range(1, count+1):
            t = i/(count+.6)
            leaf(side, t, 1.+.0022*i+rng.uniform(-.0035, .0035), bottom-rng.uniform(-.5, .8)-.10*i, top+rng.uniform(-.4, .7), stack if i % 3 else old, f"Under{side}{i}", waves(.5*(1-t), 1.+side+.1*i, .4, 2.*side), 2)
    # The boards in bottle-green buckram.
    colour, weave = cloth()
    board = material("Buckram", sheet("cloth", colour), .62, sheet("weave", weave*.5+.5), .02, gloss=.35)
    bw, bh, r = reach+5.5, top+4.6, 4.
    ring = [(sx*(bw-r)+r*np.cos(a), sy*(bh-r)+r*np.sin(a)) for sx, sy, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)) for a in np.radians(np.linspace(a0, a0+90, 8))]
    ring = np.array(ring)
    n = len(ring)
    levels = [(0., .985), (.4, 1.), (COVER-.7, 1.), (COVER, .996)]
    p = np.concatenate([np.column_stack([ring*s, np.full(n, z)]) for z, s in levels])
    f = [[k*n+i, k*n+(i+1) % n, (k+1)*n+(i+1) % n, (k+1)*n+i] for k in range(len(levels)-1) for i in range(n)]
    f.append(list(range((len(levels)-1)*n, len(levels)*n)))
    solid("Boards", p, f, p[:, :2]/60., board, False)
    # Four turns of waxed thread, sewn by hand and pulled about since.
    thread = material("Thread", (.66, .57, .41), .7, gloss=.3)
    for a, b, lift, sway in ((86., 47., 2.6, .7), (33., 7., 2.0, -.8), (-9., -50., 3.1, .5), (-68., -92., 1.9, .9)):
        t = np.linspace(0, 1, 40)
        line = np.stack([sway*np.sin(np.pi*t)+.16*np.sin(19*t), a+(b-a)*t, height(np.zeros(40))+.35+lift*np.sin(np.pi*t)**.7-1.8*np.exp(-t*26)-1.8*np.exp(-(1-t)*26)], -1)
        for phase in (0., np.pi):
            curve = bpy.data.curves.new("Thread", "CURVE")
            curve.dimensions, curve.bevel_depth, curve.bevel_resolution = "3D", .042, 3
            s = curve.splines.new("POLY")
            s.points.add(39)
            w_ = 34*t+phase
            q = line+np.stack([.24*np.cos(w_), 0*t, .24*np.sin(w_)], -1)
            for i in range(40): s.points[i].co = (*q[i]/10., 1.)
            curve.materials.append(thread)
            scene.collection.objects.link(bpy.data.objects.new("Thread", curve))
    # What it lies on: the pad, bound in leather on the right, and the desk.
    colour, felt = blotter()
    pad = material("Blotter", sheet("felt", colour), .95, sheet("nap", felt*.5), .03, gloss=.08, sheen=.12)
    x0, x1, y0, y1 = -224., 209., -190., 178.
    solid("Pad", [[x0, y0, 0], [x1, y0, 0], [x1, y1, 0], [x0, y1, 0]], [[0, 1, 2, 3]], np.array([[x0, y0], [x1, y0], [x1, y1], [x0, y1]])/480.+.5, pad, False)
    hide = cloud((512, 512), 2.2)*.5+cloud((512, 512), 7)*.4
    leather = material("Leather", (.052, .024, .015), .46, sheet("hide", hide*.25+.5), .05, gloss=.5)
    prof = np.array([[x1-20, .0], [x1-19.4, .9], [x1-17, 1.3], [x1-1.5, 1.2], [x1, .3], [x1+.3, -2.4]])
    y = np.array([y0, y1])
    p = np.array([[a, b, z] for b in y for a, z in prof])
    solid("Binding", p, net(2, len(prof)), p[:, :2]/70., leather)
    p = p*[-1., 1., 1.]+[x0+x1, 0., 0.]
    solid("Binding", p, net(2, len(prof))[:, ::-1], p[:, :2]/70.+.4, leather)
    wood, grain = oak()
    desk = material("Oak", sheet("oak", wood), .42, sheet("pores", grain*.15+.5), .02, gloss=.5)
    solid("Desk", [[-600, -500, -2.4], [600, -500, -2.4], [600, 500, -2.4], [-600, 500, -2.4]], [[0, 1, 2, 3]], np.array([[0, 0], [2.4, 0], [2.4, 2], [0, 2]]), desk, False)

    eye = bpy.data.cameras.new("Eye")
    eye.lens, eye.sensor_width, eye.sensor_fit = 36.*LENS/FRAME[0], 36., "HORIZONTAL"
    eye.shift_x, eye.shift_y = 0., -(360.-MIDDLE[1])/FRAME[0]
    eye.clip_end = 1000.
    o = bpy.data.objects.new("Eye", eye)
    o.location = (0, -FAR*np.sin(TILT)/10., FAR*np.cos(TILT)/10.)
    o.rotation_euler = (TILT, 0, 0)
    scene.collection.objects.link(o)
    scene.camera = o

    def area(name, place, aim, size, power, tall=None):
        l = bpy.data.lights.new(name, "AREA")
        l.shape, l.size, l.energy = ("RECTANGLE" if tall else "DISK"), size, power
        if tall: l.size_y = tall
        o = bpy.data.objects.new(name, l)
        o.location = place
        o.rotation_euler = (Vector(aim)-Vector(place)).to_track_quat("-Z", "Y").to_euler()
        scene.collection.objects.link(o)
        return o
    lamps = {"lamp": area("lamp", (22., 15., 23.), (4., 0., 0.), 9., 9000.), "pane": area("pane", (-62., 22., 30.), (0., 0., 0.), 40., 40000., 30.)}
    world = bpy.data.worlds.new("Room")
    scene.world = world
    world.use_nodes = True
    back = world.node_tree.nodes["Background"].inputs
    WORK.mkdir(parents=True, exist_ok=True)
    out = {}
    for light in ("lamp", "room") if FILE else ("lamp", "room", "pane"):
        for k, o in lamps.items(): o.hide_render = k != light
        back["Color"].default_value = (1, 1, 1, 1) if light == "room" else (0, 0, 0, 1)
        scene.render.filepath = str(WORK/f"{light}.exr")
        bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(scene.render.filepath, check_existing=False)
        im.colorspace_settings.name = "Non-Color"
        a = np.empty(im.size[0]*im.size[1]*4, np.float32)
        im.pixels.foreach_get(a)
        out[light] = a.reshape(im.size[1], im.size[0], 4)[::-1, :, :3].copy()
        print("lit", light, out[light].shape, flush=True)
    if not FILE: np.savez(WORK/"passes.npz", **out)
    return out


def main():
    if "--leaf" in sys.argv:
        WORK.mkdir(parents=True, exist_ok=True)
        Image.fromarray((np.clip(leaves(), 0, 1)**(1/2.2)*255).astype(np.uint8)).save(WORK/"leaf.png")
        return
    got = build()
    if CROP:
        look = got["lamp"]*np.array([.17, .133, .085])*.62+got["room"]*np.array([.045, .045, .036])*.5
        Image.fromarray((np.clip(look*2.5, 0, 1)**(1/2.2)*255).astype(np.uint8)).save(WORK/"crop.png")
        return
    # Each light in shares of what it does to white paper in the middle of the
    # right-hand page, so that the game can turn them up and down by themselves.
    cx, cy = seen(np.array([905.]), MIDDLE[1:])
    at = ((np.array([cx[0], cy[0]])-[640, 360]+FRAME/2)*SHARP).astype(int)
    k = int(30*SHARP)
    white = np.array([.735, .690, .560])*.96
    for light, a in got.items():
        level = np.median((a[at[1]-k:at[1]+k, at[0]-k:at[0]+k]/white).reshape(-1, 3))
        a /= level
        print(light, "level", level)
    enc = lambda a: (np.clip(a, 0, 1)**(1/2.2)*255+.5).astype(np.uint8)
    if FILE:
        # The title burns one lamp of its own over it, see casebook.gd.
        look = Image.fromarray(enc((got["lamp"]*.36+got["room"]*.50)*np.array([1.05, 1., .92])), "RGB")
        look.resize((2100, 1174), Image.Resampling.LANCZOS).save((WORK if QUICK else ROOT/"game/art")/"journal.png", optimize=True)
        return
    lamp, room, pane = got["lamp"]*.5, got["room"], got["pane"].mean(2)/np.maximum(got["room"].mean(2), 1e-4)
    # The window side only as strength. Its colour is that of the book.
    first = np.dstack([enc(lamp), (np.clip(pane/2.4, 0, 1)**.5*255+.5).astype(np.uint8)])
    where = WORK if QUICK else OUT
    Image.fromarray(first, "RGBA").save(where/"book_lamp.png", optimize=True)
    Image.fromarray(enc(room), "RGB").save(where/"book_room.png", optimize=True)
    look = lamp*2*np.array([.17, .133, .085])*1.0+room*np.array([.045, .045, .036])
    Image.fromarray(enc(look)).save(WORK/"look.png")
    look = got["pane"]*np.array([.06, .078, .098])+room*np.array([.005, .007, .0105])
    Image.fromarray(enc(look)).save(WORK/"look_dark.png")
    print("saved", where)


if __name__ == "__main__":
    main()
