#!/usr/bin/env python3
"""The thumb that holds a page, taken from the operator's own hand.

The hand that turns the tuning collar closes on a sheet of paper in the same
way, so its model is mirrored to the left and the page goes under the thumb.
One picture for each kind of light, all in shares of what the same light does
to white paper beside it:

    lamp    the desk lamp beyond the upper right corner of the page
    room    the tubes, and whatever else comes from above
    pane    the window side, all that is left with the mains out

game/ui/thumb.png holds four squares: the hand in each light with its outline
in alpha, and what is left of the three on the page round it in red, green and
blue. The alpha of that last one tells what lies in front of the page. The
fingers go on behind it, and the game cuts them off where its page begins.

    python tools/ui/thumb.py [--quick] [--hand | --again]        then import the project

--hand takes the light on the page from the last run and pictures the hand only.
--again puts the sheet together from everything that the last run has pictured.
"""
from pathlib import Path
import sys
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter

HERE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(HERE/"desk"))
import skin_glb  # noqa: E402

GAME = HERE.parent/"game"
OUT = GAME/"ui/thumb.png"
QUICK = "--quick" in sys.argv
KEEP = "--hand" in sys.argv
AGAIN = "--again" in sys.argv
SIDE = 344 if QUICK else 688
SPAN = 172.             # millimetres across one square
TIP = (.7814, .1756)    # where the tip of the thumb comes to lie in it, from the upper left
EDGE = TIP[0]-22.4/SPAN # where the page begins that the shade is taken from
CAST = TIP[0]-13.4/SPAN # and the one that takes the light off the fingers
LEAN = 50.              # how far the thumb leans from upright, in degrees
RISE = 9.               # how steeply it comes down on the page
SAMPLES = {"hand": 56, "both": 36, "bare": 16, "front": 16}
PRESS = 1.6             # millimetres the pad gives way
REACH = 31.             # and how far the fingers reach on below the page
AIM = ((TIP[0]-.5)*SPAN/10-2.24, (.5-TIP[1])*SPAN/10-2.18, 0.)    # what the lamps point at, in centimetres


def unit(v):
    v = np.asarray(v, float)
    return v/np.linalg.norm(v, axis=-1, keepdims=True)


def hand():
    """The left hand in centimetres. X to the right, Y up the page, Z towards the reader."""
    parts = skin_glb.surfaces(GAME/"desk/tuning.glb")
    skin, nail = parts["Palm"], parts["Nail"]
    p = skin["POSITION"]*1000.
    who = np.round(skin["TEXCOORD_3"][:, 1]).astype(int)
    last = (who == 4) & (skin["TEXCOORD_3"][:, 0] > .97)
    tip = p[last]
    bend = skin["TEXCOORD_3"][:, 0]
    axis = unit(tip.mean(0)-p[(who == 4) & (bend > .35) & (bend < .65)].mean(0))
    plate = nail["POSITION"][nail["COLOR_0"][:, 1] > 215]*1000.
    back = plate.mean(0)-tip.mean(0)
    back = unit(back-axis*(axis@back))
    side = np.cross(axis, back)
    frame = np.stack([side, axis, back])
    print("thumb", len(tip), len(plate), "axis", axis.round(2), "back", back.round(2))

    def seat(q):
        q = (q*1000.-tip.mean(0))@frame.T
        q[:, 0] *= -1.                              # The other hand.
        a = np.radians(RISE)
        q = q@np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]])
        a = np.radians(-LEAN)
        return q@np.array([[np.cos(a), np.sin(a), 0], [-np.sin(a), np.cos(a), 0], [0, 0, 1]])
    a, b = seat(skin["POSITION"]), seat(nail["POSITION"])
    end = a[last]
    front = end[np.argmax(end[:, 1]*np.cos(np.radians(LEAN))+end[:, 0]*np.sin(np.radians(LEAN)))]
    shift = np.array([-front[0], -front[1], -end[:, 2].min()-PRESS])
    a, b = a+shift, b+shift
    # On the collar the fingers were closed. Here they lie stretched out below the page.
    ramp = lambda lo, hi, x: (lambda t: t*t*(3-2*t))(np.clip((x-lo)/(hi-lo), 0, 1))
    a[:, 0] += REACH*ramp(-92.4, -49.4, a[:, 0])*ramp(8., -20., a[:, 2])*(who < 4)
    # The pad flattens where it lies on the page.
    near = last & (a[:, 2] < 1.5)
    a[near, 2] = np.maximum(a[near, 2], .02+.03*np.maximum(a[near, 2]+PRESS, 0.))
    seat = np.array([(TIP[0]-.5)*SPAN, (.5-TIP[1])*SPAN, 0.])
    return ((a+seat)/10., skin), ((b+seat)/10., nail)


def linear(c):
    return np.where(c <= .04045, c/12.92, ((c+.055)/1.055)**2.4)


def nail_sheet(n=256):
    """What skin_nail() in skin.gdshaderinc paints for a thumb."""
    v, u = np.mgrid[:n, :n].astype(float)/(n-1)
    u = u*2-1
    step = lambda a, b, x: (lambda t: t*t*(3-2*t))(np.clip((x-a)/(b-a), 0, 1))
    mix = lambda a, b, t: a+(b-a)*t[..., None]
    side, bow = np.abs(u), u*u
    edge = .925-.04*bow+.006*np.sin(9*u+8.4)
    past = step(edge-.012, edge+.018, v)
    moon = (1-step(-.045, .045, v-.385+.2*bow))*(1-step(.62, .8, side))
    bed = np.broadcast_to(np.array([.49, .30, .236]), (n, n, 3))
    bed = mix(bed, np.array([.585, .425, .335]), .8*step(.3, .8, v)*(1-step(.55, .95, side)))
    bed = mix(bed, np.array([.575, .425, .35]), .7*moon)*(1-.16*step(.6, 1, side))[..., None]
    ridge = np.sin(23*u+4)+.7*np.sin(41*u+8+.8*v)+.5*np.sin(67*u-4)
    grime = (v-edge-.018)/.018
    dirt = np.clip(np.exp(-grime*grime)*(.62+.3*np.sin(5.3*u+6.8)+.16*np.sin(17*u+4)), 0, 1)
    c = mix(bed*(1+.012*ridge)[..., None], np.array([.535, .445, .335]), past)*(1-dirt[..., None]*[.5, .58, .64])
    skin = np.maximum(1-step(.16, .218, v-.1*bow), step(.93, .985, side))
    return mix(c, np.array([.475, .325, .245]), .72*skin)


def build():
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    c = scene.cycles
    c.device, c.samples, c.use_denoising, c.max_bounces = "CPU", 24 if QUICK else 56, True, 6
    c.seed = 1965
    scene.render.threads_mode, scene.render.threads = "FIXED", 2
    scene.render.resolution_x = scene.render.resolution_y = SIDE
    scene.render.film_transparent = True
    scene.view_settings.view_transform = "Raw"
    scene.render.image_settings.file_format = "OPEN_EXR"
    scene.render.image_settings.color_mode = "RGBA"

    def sheet(name, a, data=True):
        im = bpy.data.images.new(name, a.shape[1], a.shape[0], alpha=False, float_buffer=True)
        im.colorspace_settings.name = "Non-Color"
        full = np.ones((*a.shape[:2], 4), np.float32)
        full[..., :3] = a
        im.pixels.foreach_set(full.ravel())
        return im

    def material(name, colour, normal=None, rough=None, value=.5, flesh=0.):
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        t = m.node_tree
        s = t.nodes["Principled BSDF"]
        uv = t.nodes.new("ShaderNodeUVMap")
        uv.uv_map = "skin"

        def read(im):
            n = t.nodes.new("ShaderNodeTexImage")
            n.image = im
            t.links.new(uv.outputs[0], n.inputs[0])
            return n.outputs[0]
        if isinstance(colour, tuple): s.inputs["Base Color"].default_value = (*colour, 1.)
        else: t.links.new(read(colour), s.inputs["Base Color"])
        s.inputs["Roughness"].default_value = value
        if rough: t.links.new(read(rough), s.inputs["Roughness"])
        if normal:
            n = t.nodes.new("ShaderNodeNormalMap")
            n.uv_map = "skin"
            t.links.new(read(normal), n.inputs["Color"])
            t.links.new(n.outputs[0], s.inputs["Normal"])
        s.inputs["Specular IOR Level"].default_value = .36
        s.inputs["Subsurface Weight"].default_value = flesh
        s.inputs["Subsurface Radius"].default_value = (.30, .115, .06)
        s.inputs["Subsurface Scale"].default_value = 1.
        return m

    def solid(name, p, faces, uv, mat, smooth=True):
        m = bpy.data.meshes.new(name)
        m.from_pydata(p.tolist(), [], faces.tolist())
        m.uv_layers.new(name="skin")
        m.uv_layers["skin"].data.foreach_set("uv", uv[faces.ravel()].astype(np.float32).ravel())
        m.polygons.foreach_set("use_smooth", np.full(len(faces), smooth))
        m.materials.append(mat)
        o = bpy.data.objects.new(name, m)
        scene.collection.objects.link(o)
        return o

    (a, skin), (b, nail) = hand()
    tone = np.asarray(Image.open(GAME/"desk/skin_tone.png").convert("RGBA").resize((1024, 1024)), np.float32)/255.
    relief = np.asarray(Image.open(GAME/"desk/skin_relief.png").convert("RGB").resize((2048, 2048)), np.float32)/255.
    tone, relief = tone[::-1], relief[::-1]
    slope = (relief[..., :2]*2-1)*.9
    slope[..., 0] *= -1                                # Mirrored with the hand.
    n = np.stack([slope[..., 0], -slope[..., 1], np.sqrt(np.maximum(.05, 1-(slope**2).sum(-1)))], -1)*.5+.5
    palm = material("Palm", sheet("tone", linear(tone[..., :3])*tone[..., 3:]**.5), sheet("relief", n), sheet("rough", np.repeat(relief[..., 2:], 3, 2)), flesh=.55)
    plate = material("Nail", sheet("nail", nail_sheet().astype(np.float32)), value=.34, flesh=.25)
    turned = skin["faces"].astype(int)[:, ::-1]
    uv = skin["TEXCOORD_0"].copy()
    uv[:, 1] = 1-uv[:, 1]
    fingers = [solid("Skin", a, turned, uv, palm)]
    uv = nail["TEXCOORD_0"].copy()
    uv[:, 0] = uv[:, 0]*.5+.5
    fingers.append(solid("Nail", b, nail["faces"].astype(int)[:, ::-1], uv, plate))
    white = material("White", (.8, .8, .8), value=1.)
    white.node_tree.nodes["Principled BSDF"].inputs["Specular IOR Level"].default_value = 0.

    def flat(name, left, height=0.):
        left = (left-.5)*SPAN/10.
        p = np.array([[left, -40, height], [40, -40, height], [40, 40, height], [left, 40, height]], float)
        return solid(name, p, np.array([[0, 1, 2, 3]]), np.zeros((4, 2)), white, False)
    page, cast, level = flat("Page", EDGE), flat("Cast", CAST), flat("Level", -2.)
    cast.visible_camera = False
    level.is_holdout = True

    eye = bpy.data.cameras.new("Eye")
    eye.type, eye.ortho_scale = "ORTHO", SPAN/10.
    o = bpy.data.objects.new("Eye", eye)
    o.location = (0, 0, 60)
    scene.collection.objects.link(o)
    scene.camera = o

    from mathutils import Vector

    def area(name, place, size, power, tall=None):
        l = bpy.data.lights.new(name, "AREA")
        l.shape, l.size, l.energy = ("RECTANGLE" if tall else "DISK"), size, power
        if tall: l.size_y = tall
        o = bpy.data.objects.new(name, l)
        o.location = Vector(place)+Vector(AIM)
        o.rotation_euler = (-Vector(place)).to_track_quat("-Z", "Y").to_euler()
        scene.collection.objects.link(o)
        return o
    lamps = {"lamp": area("lamp", (27., 16., 18.5), 9., 9000.), "pane": area("pane", (-46., 8., 27.), 44., 26000., 30.)}
    world = bpy.data.worlds.new("Room")
    scene.world = world
    world.use_nodes = True
    # Brighter from above the reader's shoulders than along the desk.
    t = world.node_tree
    g = t.nodes.new("ShaderNodeTexCoord")
    s = t.nodes.new("ShaderNodeSeparateXYZ")
    r = t.nodes.new("ShaderNodeMapRange")
    r.inputs["From Min"].default_value, r.inputs["From Max"].default_value = -.2, .9
    r.inputs["To Min"].default_value, r.inputs["To Max"].default_value = .10, 1.
    t.links.new(g.outputs["Generated"], s.inputs[0])
    t.links.new(s.outputs["Z"], r.inputs["Value"])
    t.links.new(r.outputs[0], t.nodes["Background"].inputs["Strength"])

    work = HERE.parent/"build/thumb"
    work.mkdir(parents=True, exist_ok=True)

    def shoot(light, name, seen):
        for k, o in lamps.items(): o.hide_render = k != light
        t.nodes["Background"].inputs["Color"].default_value = (1, 1, 1, 1) if light == "room" else (0, 0, 0, 1)
        for o in [*fingers, page, cast, level]: o.hide_render = o not in seen
        path = work/f"{light}_{name}{'_quick' if QUICK else ''}.exr"
        c.samples = SAMPLES[name] if not QUICK else 24
        if not ((AGAIN or KEEP and name in ("both", "bare")) and path.exists()):
            scene.render.filepath = str(path)
            bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(str(path), check_existing=False)
        im.colorspace_settings.name = "Non-Color"
        a = np.empty(SIDE*SIDE*4, np.float32)
        im.pixels.foreach_get(a)
        bpy.data.images.remove(im)
        return a.reshape(SIDE, SIDE, 4)[::-1]
    out = {}
    for light in ["lamp", "room", "pane"]:
        out[light] = (shoot(light, "hand", [*fingers, cast]), shoot(light, "both", [*fingers, page]), shoot(light, "bare", [page]))
        print("lit", light, flush=True)
    out["front"] = shoot("lamp", "front", [*fingers, level])[..., 3]
    return out


def contact(front, light):
    """What is left of the light in the gap where the skin comes down on the paper.

    The page gives way under a thumb and rises beside it. At this size that is
    a line of dark, narrower on the side of the lamp, which the trace has not got
    because its page is flat.
    """
    out = distance_transform_edt(front < .5)*SPAN/SIDE    # in millimetres
    down, along = np.gradient(gaussian_filter(out, SIDE/344.))
    facing = (.86*along-.50*down)/np.maximum(np.hypot(along, down), 1e-6)
    near = .62*np.exp(-out/.55)+.26*np.exp(-out/2.6)
    if light == "lamp":
        near *= 1-.45*np.clip(facing, 0, 1)
        near += .24*np.clip(-facing, 0, 1)*np.exp(-out/5.)
    return 1-np.clip(near, 0, .9)


def main():
    got = build()
    sheet = np.zeros((2*SIDE, 2*SIDE, 4), np.float32)
    first = int(EDGE*SIDE)+2
    y, x = np.mgrid[:SIDE, :SIDE]/(SIDE-1.)
    rim = np.clip(np.minimum(np.minimum(1-x, y), 1-y)/.13, 0, 1)
    rim = rim*rim*(3-2*rim)
    for i, light in enumerate(["lamp", "room", "pane"]):
        cut, both, bare = got[light]
        level = bare[:, first:, :3].mean(2)/.8
        full = np.empty((SIDE, SIDE), np.float32)
        full[:, first:] = level
        full[:, :first] = level[:, :1]
        skin = cut[..., :3]/np.maximum(cut[..., 3:], .02)/full[..., None]
        left = np.where(bare[..., 3] > .5, both[..., :3].mean(2)/np.maximum(bare[..., :3].mean(2), 1e-4), 1.)
        a = cut[..., 3]
        # Under the hand the shade goes on, so that nothing shines at its rim.
        at = distance_transform_edt(a > .02, return_distances=False, return_indices=True)
        left = np.clip(gaussian_filter(left[tuple(at)], SIDE/800.), 0., 1.)
        left = 1-(1-left)*rim*(.72 if light == "pane" else 1.)
        left = left*contact(got["front"], light)
        at = distance_transform_edt(a < .9, return_distances=False, return_indices=True)
        skin = np.where((a < .9)[..., None], skin[tuple(at)], skin)
        square = (slice(i//2*SIDE, (i//2+1)*SIDE), slice(i % 2*SIDE, (i % 2+1)*SIDE))
        sheet[(*square, slice(0, 3))] = np.clip(skin, 0, 1)**(1/2.2)
        sheet[(*square, 3)] = a
        sheet[SIDE:, SIDE:, i] = left**(1/2.2)
        print(light, "skin", np.median(skin[a > .95], axis=0).round(3), "shade", left.min().round(3))
    sheet[SIDE:, SIDE:, 3] = got["front"]
    path = OUT if not QUICK else HERE.parent/"build/thumb/quick.png"
    Image.fromarray((np.clip(sheet, 0, 1)*255+.5).astype(np.uint8), "RGBA").save(path, optimize=True)
    print(path, path.stat().st_size)


if __name__ == "__main__":
    main()
