#!/usr/bin/env python3
"""The front of the county's video receiver, close enough to press its keys.

It is the set on the cart (tools/look/watch.py) with a row of five keys on the
chin. The front is modelled and pictured once under each kind of light by
itself. game/ui/feed.gdshader gives each its strength of the moment and puts
the camera's picture into the tube.

    game/ui/receiver.png    red    the desk lamp, and what the glass returns of it
                            green  a tube that is white all over, on its frame;
                                   on the glass itself the dust
                            blue   everything else in the room

All three are square roots of the light. Below the front, from KEYS on, lies
the row of keys once more, every one of them pressed.

    python tools/look/receiver.py [--quick] [--lab]    then import the project
"""
from pathlib import Path
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from scipy.ndimage import gaussian_filter

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT/"game/ui"
WORK = ROOT/"build/receiver"
QUICK = "--quick" in sys.argv

# Places are those of the 1280 by 720 page. Two of them are a millimetre.
MIDDLE = np.array([640., 314.])         # of the glass
GLASS = np.array([389., 290.])          # half of what the seal leaves free
AREA = np.array([-92., -44., 1464., 900.])      # what the texture covers
SEEN = 820.                             # and how much of its height is the front
KEYS = 780.                             # the pressed row, 76 high
ROW = np.array([213., 650., 854., 64.]) # the control bay
CELLS = [381.+138.*i for i in range(5)] # the left edge of each key's place
WIDE = [138.]*4+[134.]
LAMP_X, CAP_X, CAP_Y = 32., 78., 694.   # in a key's place
SHARP = .7 if QUICK else 2048/1464.
EYE = 2000.                             # a metre in front of it
rng = np.random.default_rng(1988)


def cloud(shape, size):
    z = gaussian_filter(rng.standard_normal(shape), size, mode="reflect")
    return (z/z.std()).astype(np.float32)


def ring(half, q):
    """Distance from the edge of a tube-shaped opening, inside negative."""
    def d(x, y):
        u, v = np.abs(x-MIDDLE[0])/half[0], np.abs(y-MIDDLE[1])/half[1]
        r = (u**q+v**q)**(1/q)
        return (r-1.)*np.hypot(x-MIDDLE[0], y-MIDDLE[1])/np.maximum(r, 1e-3)
    return d


def finish(k):
    """Paint, wear, dirt and print of the whole front, k dots to a place."""
    w, h = int(AREA[2]*k), int(SEEN*k)
    y, x = np.mgrid[:h, :w].astype(np.float32)/k+AREA[1::-1].reshape(2, 1, 1).astype(np.float32)
    fine, mid, slow = cloud((h, w), .8), cloud((h, w), 3.*k), cloud((h, w), 26.*k)
    chips = .55*cloud((h, w), 2.6*k)+.60*cloud((h, w), .9*k)+.35*cloud((h, w), .45*k)
    tone = 1.+.030*fine+.018*mid+.055*slow
    # Enamel comes off first where the edge rolls and where sleeves pass.
    lip = np.exp(-(np.maximum(np.abs(ring((432., 331.), 8.5)(x, y))-2., 0)/3.4)**2)
    side = np.exp(-(np.maximum(508.-np.abs(x-640.), 0)/5.)**2)*(np.abs(x-640.) < 510)
    sleeve = np.clip((y-560.)/160., 0, 1)*np.exp(-((x-820.)/330.)**2)
    bare = np.clip((chips-2.35+1.55*np.maximum(lip, side)+.40*sleeve)*2.6, 0, 1)
    nick = np.clip((cloud((h, w), 1.3*k)-3.1)*3., 0, 1)
    bare = np.maximum(bare, nick)
    # Rust creeps out from under what has been bare for longest.
    rust = np.clip(gaussian_filter(bare, 1.6*k)*1.7-bare*.6, 0, 1)*np.clip(.5+.5*slow, 0, 1)
    scratches = Image.new("L", (w, h))
    d = ImageDraw.Draw(scratches)
    for _ in range(210):
        cx, cy = rng.uniform(0, w), rng.uniform(h*.0, h)
        a, r = rng.normal(0., .5), rng.exponential(17.)*k
        bow = rng.normal(0, .12)*r
        d.line([(cx, cy), (cx+r*.5*np.cos(a)-bow*np.sin(a), cy+r*.5*np.sin(a)+bow*np.cos(a)), (cx+r*np.cos(a), cy+r*np.sin(a))], fill=int(rng.uniform(30, 150)), width=1)
    cut = np.asarray(scratches.filter(ImageFilter.GaussianBlur(.5)), np.float32)/255.
    # Dust lies on whatever faces up: the sill under the tube, the top of the bay.
    below = np.clip((y-MIDDLE[1]-240.)/40., 0, 1)
    frame = np.clip(ring(GLASS, 6.)(x, y)/6., 0, 1)*np.clip(-ring((431., 330.), 8.5)(x, y)/4., 0, 1)
    sill = below*frame*np.clip(.60+.10*mid+.16*fine+.20*slow, 0, 1)
    film = np.clip(.15+.09*slow+.02*mid, 0, .5)
    # The hands of nine years, round every key.
    grime = np.zeros_like(x)
    for left in CELLS:
        grime += np.exp(-((x-left-CAP_X)/46.)**2-((y-CAP_Y-4.)/19.)**2)
    grime = np.clip(grime*(.62+.30*mid+.12*fine), 0, 1)
    return dict(x=x, y=y, tone=tone, bare=bare, rust=rust, cut=cut, sill=sill, film=film, grime=grime, fine=fine, mid=mid, slow=slow, k=k, size=(h, w))


def printed(m):
    """What the maker put on the bay, in white enamel ink."""
    k = m["k"]
    h, w = m["size"]
    im = Image.new("L", (w*2, h*2))
    d = ImageDraw.Draw(im)
    font = lambda name, size: ImageFont.truetype(str(ROOT/"game/ui/fonts"/(name+".ttf")), int(size*k*2))
    at = lambda px, py: ((px-AREA[0])*k*2, (py-AREA[1])*k*2)
    name, f = "WATERSHED", font("BarlowCondensed-ExtraBold", 19)
    step = 14.3
    for i, c in enumerate(name): d.text(at(297.+(i-4)*step, 674.), c, font=f, fill=235, anchor="mm")
    d.text(at(297., 695.), "CV–197 • VIDEO RECEIVER", font=font("IBMPlexMono-Medium", 8.6), fill=205, anchor="mm")
    d.rectangle((*at(369., 662.), *at(370., 702.)), fill=110)
    a = np.asarray(im.resize((w, h), Image.Resampling.LANCZOS), np.float32)/255.
    return a*np.clip(1.05-.18*np.maximum(m["mid"], 0)-.5*np.clip(m["fine"]-1.7, 0, 1), 0, 1)


def glass_dust(m):
    """What nobody has wiped off the tube since the last inspection."""
    k = m["k"]
    h, w = m["size"]
    x, y = m["x"]-MIDDLE[0], m["y"]-MIDDLE[1]
    rim = np.clip(1.+ring(GLASS, 6.)(m["x"], m["y"])/110., 0, 1)
    dust = .10+.30*rim**2+.16*np.clip(y/290., 0, 1)**2
    dust *= np.clip(1.+.26*m["slow"]+.05*m["mid"]+.10*m["fine"], .1, 3)
    # A sleeve went over it twice, from the left, and stopped short of the edge.
    for cx, cy, r, wide, a0, a1 in ((-60., 330., 420., 74., -2.35, -.95), (20., 420., 400., 60., -2.2, -1.05)):
        rad, a = np.hypot(x-cx, y-cy), np.arctan2(y-cy, x-cx)
        arc = np.exp(-((rad-r)/wide)**4)/(1+np.exp((a0-a)*14))/(1+np.exp((a-a1)*14))
        lines = gaussian_filter(rng.standard_normal(1400), 1.6)
        lines = lines/lines.std()
        dust *= 1.-arc*(.62+.12*np.interp(rad, np.arange(1400)*.7, lines))
    # Fingers: two that pointed at something, low on the right.
    marks = np.zeros_like(x)
    for cx, cy, r, turn in ((176., 118., 15., .5), (203., 131., 14., .45), (-250., 196., 16., -.6)):
        c, s = np.cos(turn), np.sin(turn)
        u, v = ((x-cx)*c+(y-cy)*s)/r, (-(x-cx)*s+(y-cy)*c)/(r*1.35)
        rad = np.hypot(u, v)
        whorl = .5+.5*np.sin(np.hypot(u*r+1.5*v, v*r*1.2)*2.1+1.2*np.sin(3*np.arctan2(v, u)))
        marks += np.exp(-rad**6)*(.35+.65*whorl)*np.clip(.6+.4*m["mid"], 0, 1)
    specks = np.zeros((h, w), np.float32)
    n = 5200
    sx, sy = rng.integers(0, w, n), rng.integers(0, h, n)
    np.maximum.at(specks, (sy, sx), rng.uniform(.2, 1., n).astype(np.float32)**2.)
    specks = gaussian_filter(specks, .42*k)*(2*np.pi*(.42*k)**2)
    hairs = Image.new("L", (w, h))
    d = ImageDraw.Draw(hairs)
    for _ in range(46):
        cx, cy, a, r = rng.uniform(0, w), rng.uniform(0, h), rng.uniform(0, np.pi), rng.uniform(4, 15)*k
        b = rng.normal(0, .8)
        d.line([(cx+r*t*np.cos(a+b*t), cy+r*t*np.sin(a+b*t)) for t in np.linspace(0, 1, 9)], fill=int(rng.uniform(60, 190)), width=1)
    hairs = np.asarray(hairs.filter(ImageFilter.GaussianBlur(.45*k)), np.float32)/255.
    return np.clip(dust+.30*marks+.55*specks+.55*hairs, 0, 1)


def build(m, pressed=False, lights=("lamp", "tube", "room"), band=None):
    import bpy
    from mathutils import Vector
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    c = scene.cycles
    c.device, c.samples, c.use_denoising, c.max_bounces, c.seed = "CPU", 20 if QUICK else 26, True, 5, 1988
    c.sample_clamp_indirect = 6.
    c.denoising_input_passes, c.denoising_quality = "RGB_ALBEDO", "BALANCED"
    scene.render.threads_mode, scene.render.threads = "FIXED", 2
    scene.render.resolution_x, scene.render.resolution_y = int(round(AREA[2]*SHARP)), int(round(SEEN*SHARP))
    if pressed: band = ROW[1]+4., ROW[1]+80.
    if band:
        scene.render.use_border = scene.render.use_crop_to_border = True
        scene.render.border_min_x, scene.render.border_max_x = 0., 1.
        top, low = (band[0]-AREA[1])/SEEN, (band[1]-AREA[1])/SEEN
        scene.render.border_min_y, scene.render.border_max_y = 1.-low, 1.-top
    scene.view_settings.view_transform = "Raw"
    scene.render.image_settings.file_format = "OPEN_EXR"
    U = 100.
    to = lambda p: np.stack([(p[..., 0]-640.)/U, (360.-p[..., 1])/U, p[..., 2]/U], -1)

    laid = {}

    def sheet(name, a):
        # Several finishes share a map. Each is loaded once.
        if id(a) in laid: return laid[id(a)][0]
        key, a = a, np.asarray(a, np.float32)
        im = bpy.data.images.new(name, a.shape[1], a.shape[0], alpha=False, float_buffer=True)
        im.colorspace_settings.name = "Non-Color"
        full = np.ones((*a.shape[:2], 4), np.float32)
        full[..., :3] = a[::-1, :, None] if a.ndim == 2 else a[::-1]
        im.pixels.foreach_set(full.ravel())
        laid[id(key)] = im, key
        return im

    def material(name, colour, rough, bump=None, depth=.004, gloss=.5, metal=None, coat=0.):
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        t = mat.node_tree
        s = t.nodes["Principled BSDF"]

        def put(value, slot):
            if isinstance(value, np.ndarray):
                n = t.nodes.new("ShaderNodeTexImage")
                n.image = sheet(name+slot, value)
                t.links.new(n.outputs[0], s.inputs[slot])
            else: s.inputs[slot].default_value = (value, value, value, 1.) if slot == "Base Color" else value
        put(colour, "Base Color")
        put(rough, "Roughness")
        if metal is not None: put(metal, "Metallic")
        s.inputs["Specular IOR Level"].default_value = gloss
        s.inputs["Coat Weight"].default_value = coat
        if bump is not None:
            n, b = t.nodes.new("ShaderNodeTexImage"), t.nodes.new("ShaderNodeBump")
            n.image = sheet(name+"bump", bump)
            b.inputs["Distance"].default_value = depth
            t.links.new(n.outputs[0], b.inputs["Height"])
            t.links.new(b.outputs[0], s.inputs["Normal"])
        return mat

    def solid(name, p, faces, mat, smooth=True):
        """Points in places of the page, the third towards the eye."""
        p = np.asarray(p, float)
        me = bpy.data.meshes.new(name)
        me.from_pydata(to(p).tolist(), [], [list(map(int, f)) for f in faces])
        me.uv_layers.new(name="flat")
        idx = np.empty(len(me.loops), np.int32)
        me.loops.foreach_get("vertex_index", idx)
        # The finish is laid on from the front, as it is seen from the eye.
        flat = np.stack([(p[:, 0]-AREA[0])/AREA[2], 1.-(p[:, 1]-AREA[1])/SEEN], -1)
        me.uv_layers["flat"].data.foreach_set("uv", flat[idx].astype(np.float32).ravel())
        me.polygons.foreach_set("use_smooth", np.full(len(me.polygons), smooth))
        me.materials.append(mat)
        me.update()
        o = bpy.data.objects.new(name, me)
        scene.collection.objects.link(o)
        return o

    def profile(name, sections, mat, n=320):
        """Tube-shaped rings: half width, half height, exponent, depth, drop."""
        a = np.linspace(0, 2*np.pi, n, endpoint=False)
        # Most of the points go where a corner turns.
        a = a+.215*np.sin(4*a)
        rings = []
        for hx, hy, q, z, drop in sections:
            u, v = np.cos(a), np.sin(a)
            f = (np.abs(u)**q+np.abs(v)**q)**(-1/q)
            rings.append(np.stack([MIDDLE[0]+hx*u*f, MIDDLE[1]+drop-hy*v*f, np.full(n, z)], -1))
        i = np.arange(n)+np.arange(len(sections)-1)[:, None]*n
        j = np.roll(np.arange(n), -1)+np.arange(len(sections)-1)[:, None]*n
        f = np.stack([i, i+n, j+n, j], -1).reshape(-1, 4)
        return solid(name, np.concatenate(rings), f, mat)

    def box(name, left, top, w, h, low, high, mat, r=6., b=2.5, dish=0.):
        """A flat part with round corners and a rolled front edge."""
        cs = [(1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)]
        def loop(inset, z):
            rr, hw, hh = max(r-inset, .4), w/2-inset, h/2-inset
            pts = [(sx*(hw-rr)+rr*np.cos(t), sy*(hh-rr)+rr*np.sin(t)) for sx, sy, a0 in cs for t in np.radians(np.linspace(a0, a0+90, 7))]
            pts = np.array(pts)
            return np.column_stack([left+w/2+pts[:, 0], top+h/2-pts[:, 1], np.full(len(pts), z)])
        levels = [loop(0., low)]+[loop(b*(1-np.cos(t)), high-b+b*np.sin(t)) for t in np.linspace(0, np.pi/2, 5)]
        if dish: levels += [loop(b+(min(w, h)/2-b)*s, high-dish*(1-(1-s)**2)) for s in (.25, .5, .75, .96)]
        n = len(levels[0])
        p = np.concatenate(levels)
        f = [[k*n+i, k*n+(i+1) % n, (k+1)*n+(i+1) % n, (k+1)*n+i] for k in range(len(levels)-1) for i in range(n)]
        f.append(list(range((len(levels)-1)*n, len(levels)*n)))
        o = solid(name, p, f, mat)
        return o

    def turned(name, x, y, rings, mat, n=40):
        a = np.linspace(0, 2*np.pi, n, endpoint=False)
        p = np.concatenate([np.column_stack([x+r*np.cos(a), y-r*np.sin(a), np.full(n, z)]) for r, z in rings])
        f = [[k*n+i, k*n+(i+1) % n, (k+1)*n+(i+1) % n, (k+1)*n+i] for k in range(len(rings)-1) for i in range(n)]
        f.append(list(range((len(rings)-1)*n, len(rings)*n)))
        return solid(name, p, f, mat)

    bare, rust, film, sill = m["bare"], m["rust"], m["film"], m["sill"]
    grain = .5+.08*m["fine"]+.012*m["mid"]
    relief = grain-.75*bare-.25*np.clip(m["cut"]*2, 0, 1)
    def worn(paint, steel=.42, dirt=1.):
        a = paint*m["tone"]*(1.-.30*dirt*m["grime"])
        a = a*(1-film*.5)+.30*film*.5
        a = a+(.5*paint+.12-a)*np.clip(m["cut"]*1.3, 0, 1)
        a = a*(1-rust*.55)+.07*rust*.55
        a = a*(1-bare)+steel*(.75+.10*m["fine"])*bare
        return np.clip(a*(1-sill*.75)+.33*sill*.75, .005, .9)
    rough = np.clip(.47+.025*m["mid"]+.04*m["fine"]+.10*film-.12*m["grime"]-.12*bare+.5*sill, .2, .95)
    blank = np.clip(bare*.8, 0, 1)
    enamel = material("Enamel", worn(.205), rough, relief, .006, .5, blank)
    inner = material("Frame", np.clip(.036*m["tone"]*(1-film*.4)+.018*film+.30*sill*.42+.05*m["cut"], 0, 1), np.clip(.36+.05*m["mid"]+.10*film+.5*sill, .2, .95), grain, .005, .5)
    seal = material("Seal", .012, .55, None)
    bay = np.clip(.052*m["tone"]*(1-.35*m["grime"])+.02*film+.10*np.clip(m["cut"], 0, 1)*.5, 0, 1)
    ink = printed(m)
    panel = material("Bay", bay*(1-ink)+.62*ink, np.clip(.42+.05*m["mid"]+.10*film-.16*m["grime"], .2, .9), grain, .004)
    caps, worked = [], np.clip(.36-.12*m["grime"]+.05*m["mid"], .16, .8)
    for tone in (.34, .31, .33, .30, .16):
        caps.append(material(f"Cap{len(caps)}", np.clip(tone*m["tone"]*(1-.34*m["grime"]*np.clip(.6+.6*m["mid"], 0, 1.6))+.03*np.clip(m["cut"], 0, 1), 0, 1), worked, grain, .003))
    well = material("Well", .008, .7)
    ringed = material("Ring", .30, .28, None, metal=1.)
    lens = material("Lens", .030, .10, None, coat=1.)
    steel = material("Steel", np.clip(.42*(1-.5*rust)*m["tone"]*(1-.4*film), 0, 1), .38, grain, .004, metal=.9)
    rail = material("Rail", worn(.105, .36, 0.), rough, relief, .006, .5, blank)
    profile("Case", [(508, 414, 27, -330, 36), (508, 414, 27, -26, 36), (507, 413, 27, -14, 36), (504, 411, 27, -5.5, 36), (498, 406, 26, -1.2, 36), (490, 399, 26, 0, 36),
                     (437, 336, 9, 0, 0), (434.5, 333.4, 8.8, -.8, 0), (431, 330, 8.5, -3.2, 0), (428, 327, 8.2, -7.5, 0), (426, 325, 8, -13.5, 0), (425.2, 324.2, 8, -21, 0)], enamel)
    profile("Frame", [(425.6, 324.6, 8, -18, 0), (424.4, 323.4, 7.8, -22, 0), (422, 321, 7.5, -24.5, 0), (417, 316, 7, -34, 0), (412, 311, 6.5, -56, 0), (409.6, 308.6, 6.2, -63, 0), (408, 307, 6.1, -64.5, 0), (406, 305, 6, -64, 0)], inner)
    profile("Seal", [(408.5, 307.4, 6, -70, 0), (407.4, 306.2, 6, -64.6, 0), (405.4, 304, 6, -63, 0), (403, 301, 6, -64.6, 0), (402, 299.8, 6, -68, 0), (401.6, 299.4, 6, -110, 0)], seal)
    # The face of the tube, with the radii of the one on the cart.
    dust = m["dust"]
    u, v = np.meshgrid(np.linspace(-1, 1, 49), np.linspace(-1, 1, 37))
    p = np.stack([MIDDLE[0]+434*u, MIDDLE[1]+328*v, -50.-34*u*u-26*v*v], -1).reshape(-1, 3)
    i = (np.arange(48)+np.arange(36)[:, None]*49).ravel()
    tube = solid("Tube", p, np.stack([i, i+49, i+50, i+1], -1), material("Glass", np.clip(.030+.42*dust**1.4, 0, 1), np.clip(.055+.30*dust, 0, 1), None, gloss=.5))
    glow = tube.active_material.node_tree.nodes["Principled BSDF"].inputs
    glow["Emission Color"].default_value = (1, 1, 1, 1)
    # The bay, let into the chin with a dark seam, and what is pressed on it.
    box("Seam", ROW[0]-3, ROW[1]-3, ROW[2]+6, ROW[3]+6, -20, .5, well, 15., .4)
    box("Bay", *ROW, -20, 3.4, panel, 12., 2.2)
    for i, left in enumerate(CELLS):
        x, high = left+CAP_X, 9. if pressed else 22.
        box("Well", x-31, CAP_Y-16.5, 62, 33, -20, 3.9, well, 6., .4)
        box("Cap", x-27, CAP_Y-12.5, 54, 25, -20, high, caps[i], 4.5, 3., .9)
        if i == 4: continue
        turned("Ring", left+LAMP_X, CAP_Y, [(8.2, 3.), (8.2, 6.4), (7.2, 7.4), (5.9, 7.2), (5.6, 5.)], ringed)
        turned("Lens", left+LAMP_X, CAP_Y, [(5.7, 4.), (5.6, 7.), (4.6, 9.2), (2.8, 10.6), (1., 11.)], lens)
    turn = np.random.default_rng(7)
    for x, y in ((164., 682.), (1116., 682.), (164., 40.), (1116., 40.)):
        turned("Cup", x, y, [(12.4, -2.), (12.2, 1.6), (11., 2.4), (9.6, 1.4)], steel)
        turned("Screw", x, y, [(9.4, 0.), (9.2, 4.), (7.6, 6.2), (4.6, 7.2), (1., 7.5)], steel)
        a = turn.uniform(0, np.pi)
        for t, long in ((a, 6.6), (a+np.pi/2, 6.6)):
            q = np.array([[-long, -1.1], [long, -1.1], [long, 1.1], [-long, 1.1]])@np.array([[np.cos(t), np.sin(t)], [-np.sin(t), np.cos(t)]])
            solid("Slot", np.column_stack([x+q[:, 0], y+q[:, 1], np.full(4, 7.7)]), [[0, 1, 2, 3]], well, False)
    # The slotted uprights it is bolted between.
    for side in (-1, 1):
        x0 = 640.+side*522.
        for a, b in ((0., 21.), (39., 62.)):
            box("Upright", min(x0+side*a, x0+side*b), -500., b-a, 1900., -8., -3., rail, 1.2, 1.)
        for n in range(-6, 14):
            y = 64.+126.*n
            box("Web", min(x0+side*19., x0+side*41.), y, 22., 84., -8., -3.0, rail, .6, .2)
        box("Return", x0+side*62.-3., -500., 6., 1900., -120., -3., rail, 1.2, 1.)
    # Behind it the room: a wall, a window with its blind half down, a cabinet.
    dim = material("Wall", .16, .9)
    dark = material("Night", .01, .2)
    pale = material("Trim", .34, .7)
    solid("Wall", [[-4200, -3000, -3600], [5400, -3000, -3600], [5400, 3400, -3600], [-4200, 3400, -3600]], [[0, 3, 2, 1]], dim, False)
    box("Pane", -900., -700., 760., 1300., -3600., -3560., dark, 4., 1.)
    for x in (-950., -140.): box("Post", x, -760., 60., 1420., -3600., -3500., pale, 4., 2.)
    box("Ledge", -960., 600., 900., 60., -3600., -3400., pale, 4., 2.)
    for n in range(9): box("Slat", -890., -700.+58.*n, 740., 30., -3540., -3500., pale, 2., 1.)
    box("Cabinet", 1560., 120., 900., 1900., -3300., -2700., pale, 8., 3.)
    # The top of the desk and what lies on it, for the glass to look at.
    solid("Desk", [[-2600, 1060, 100], [3200, 1060, 100], [3200, 1060, 2600], [-2600, 1060, 2600]], [[0, 1, 2, 3]], material("Oak", .10, .5), False)
    for px, pz, s in ((1050., 900., 1.), (760., 1240., .9)):
        solid("Sheet", [[px, 1057, pz], [px+430*s, 1057, pz-60], [px+520*s, 1057, pz+500*s], [px+90*s, 1057, pz+560*s]], [[0, 1, 2, 3]], material("Paper", .62, .8), False)

    eye = bpy.data.cameras.new("Eye")
    eye.lens, eye.sensor_width, eye.sensor_fit = 36.*EYE/AREA[2], 36., "HORIZONTAL"
    eye.shift_y = (360.-(AREA[1]+SEEN/2))/AREA[2]
    eye.clip_end = 1000.
    # The lens is open as far as it goes, forty millimetres wide.
    eye.dof.use_dof, eye.dof.focus_distance, eye.dof.aperture_fstop = True, (EYE+8.)/U, eye.lens*.001/(80./U)
    o = bpy.data.objects.new("Eye", eye)
    o.location = (0., 0., EYE/U)
    scene.collection.objects.link(o)
    scene.camera = o
    # The lamp on the desk, right of the chair and lower than the eye.
    l = bpy.data.lights.new("Lamp", "AREA")
    l.shape, l.size, l.energy = "ELLIPSE", 1.6, 640.
    l.size_y = .95
    lamp = bpy.data.objects.new("Lamp", l)
    lamp.location = to(np.array([1100., 20., 600.]))
    lamp.rotation_euler = (Vector(to(np.array([760., 900., 60.])))-lamp.location).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(lamp)
    # The bulb itself shows from under the shade.
    l = bpy.data.lights.new("Bulb", "AREA")
    l.shape, l.size, l.energy = "DISK", .40, 420.
    bulb = bpy.data.objects.new("Bulb", l)
    bulb.location = lamp.location+Vector((-.18, -.09, .04))
    bulb.rotation_euler = lamp.rotation_euler
    scene.collection.objects.link(bulb)
    world = bpy.data.worlds.new("Room")
    scene.world = world
    world.use_nodes = True
    back = world.node_tree.nodes["Background"].inputs
    WORK.mkdir(parents=True, exist_ok=True)
    out = {}
    for light in lights:
        lamp.hide_render = bulb.hide_render = light != "lamp"
        glow["Emission Strength"].default_value = float(light == "tube")
        back["Color"].default_value = (1, 1, 1, 1) if light == "room" else (0, 0, 0, 1)
        scene.render.filepath = str(WORK/f"{light}{'_down' if pressed else ''}.exr")
        bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(scene.render.filepath, check_existing=False)
        im.colorspace_settings.name = "Non-Color"
        a = np.empty(im.size[0]*im.size[1]*4, np.float32)
        im.pixels.foreach_get(a)
        out[light] = a.reshape(im.size[1], im.size[0], 4)[::-1, :, :3].mean(2).copy()
        print("lit", light, out[light].shape, float(out[light].mean()), flush=True)
    return out


def main():
    m = finish(1. if QUICK else 1.5)
    m["dust"] = glass_dust(m)
    WORK.mkdir(parents=True, exist_ok=True)
    up = build(m)
    down = build(m, True)
    np.savez(WORK/"passes.npz", dust=m["dust"], **{"up_"+k: v for k, v in up.items()}, **{"down_"+k: v for k, v in down.items()})
    sheet_of(WORK if QUICK or "--lab" in sys.argv else OUT)


def sheet_of(where):
    got = np.load(WORK/"passes.npz")
    h, w = got["up_lamp"].shape
    k = w/AREA[2]
    y, x = np.mgrid[:h, :w]/k+AREA[1::-1].reshape(2, 1, 1)
    on = np.clip(.5-ring(GLASS, 6.)(x, y)*k, 0, 1)
    paint = lambda a: float(np.median(a[int((600-AREA[1])*k):int((640-AREA[1])*k), int((1085-AREA[0])*k):int((1128-AREA[0])*k)]))
    full = np.zeros((int(round(AREA[3]*k)), w, 3), np.float32)
    shares = {"lamp": .30/paint(got["up_lamp"]), "tube": 1., "room": .30/paint(got["up_room"])}
    print("paint", {l: paint(got["up_"+l]) for l in ("lamp", "tube", "room")}, "shares", shares)
    at = int(round((KEYS-AREA[1])*k))
    for i, light in enumerate(("lamp", "tube", "room")):
        full[:h, :, i] = got["up_"+light]*shares[light]
        low = got["down_"+light]*shares[light]
        full[at:at+low.shape[0], :, i] = low[:full.shape[0]-at]
        full[at+low.shape[0]:, :, i] = low[-1]
    # The tube shines four times as bright as its frame ever gets.
    full[..., 1] *= 4.
    # The glass returns a twenty-fifth of a lamp, and that is still too much for
    # film. It bends over before it is white.
    r = full[:h, :, 0]
    full[:h, :, 0] = r*(1-on)+on*(.42*r/(1.+r*.8))
    dust = np.asarray(Image.fromarray(got["dust"]).resize((w, h), Image.Resampling.LANCZOS))
    full[:h, :, 1] = full[:h, :, 1]*(1-on)+on*np.clip(dust, 0, 1)**2
    im = Image.fromarray((np.clip(full, 0, 1)**.5*255+.5).astype(np.uint8), "RGB")
    w, h = im.width-im.width % 4, (im.height+2)//4*4
    last = im.crop((0, im.height-1, w, im.height))
    im = im.crop((0, 0, w, h))
    for y in range(full.shape[0], h): im.paste(last, (0, y))
    im.save(where/"receiver.png", optimize=True)
    print("saved", where/"receiver.png", im.size)


if __name__ == "__main__":
    if "--sheet" in sys.argv: sheet_of(WORK if "--lab" in sys.argv or QUICK else OUT)
    else: main()
