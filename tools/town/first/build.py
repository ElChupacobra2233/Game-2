"""The four things that she needs in the opening: the SPEAKER key on the beige telephone,
the night sheet under the lamp, the flashlight in its clips and the portable radio in its
charger. Writes game/town/first/*.glb and *.png:

	python tools/town/first/build.py [key] [sheet] [torch] [wall]

Sizes in metres. Every thing has its middle at the origin, where game/town/hub_plain.gd
puts it. Needs numpy, scipy, Pillow, embreex and bpy, see tools/kit/requirements.txt.
"""
import json, struct, sys
from math import atan, cos, pi, sin
from pathlib import Path
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont
from scipy import ndimage as nd

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT/"tools"/"kit"))
from shapes import Mesh, box, curve, join, lathe, outwards, plate, quad, rounded, smooth, strip, tube
from shade import spread, unit
from shop import sidecar

OUT = ROOT/"game"/"town"/"first"
FONTS = ROOT/"game"/"ui"/"fonts"
PENCIL = ROOT/"game"/"desk"/"DeskPencil.ttf"
CAPS = "/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed-Bold.ttf"	# As on the other caps of that telephone.
WALL = -.040	# The plaster, from the middle of what hangs there.


# Files -----------------------------------------------------------------------

def glb(path, name, p, n, f, **more):
	"""One surface. more: uv, uv2, color (0 to 1), tangent."""
	blob, views, accessors = bytearray(), [], []

	def add(a, kind, target, normalized=False, ends=False):
		while len(blob) % 4: blob.append(0)
		views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, "target": target})
		blob.extend(a.tobytes())
		one = {"bufferView": len(views)-1, "componentType": {"float32": 5126, "uint8": 5121, "uint32": 5125}[a.dtype.name], "count": len(a), "type": kind}
		if normalized: one["normalized"] = True
		if ends: one["min"], one["max"] = a.min(0).tolist(), a.max(0).tolist()
		accessors.append(one)
		return len(accessors)-1
	at = {"POSITION": add(p.astype("f4"), "VEC3", 34962, ends=True), "NORMAL": add(n.astype("f4"), "VEC3", 34962)}
	for key, word, kind in (("tangent", "TANGENT", "VEC4"), ("uv", "TEXCOORD_0", "VEC2"), ("uv2", "TEXCOORD_1", "VEC2")):
		if key in more: at[word] = add(more[key].astype("f4"), kind, 34962)
	if "color" in more: at["COLOR_0"] = add(np.uint8(np.round(np.clip(more["color"], 0, 1)*255)), "VEC4", 34962, True)
	index = add(f.astype("u4").reshape(-1), "SCALAR", 34963)
	doc = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"name": name, "mesh": 0}], "materials": [{"name": name}],
		"meshes": [{"name": name, "primitives": [{"attributes": at, "indices": index, "material": 0, "mode": 4}]}],
		"accessors": accessors, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
	text = json.dumps(doc, separators=(",", ":")).encode()
	text += b" "*(-len(text) % 4)
	blob.extend(b"\0"*(-len(blob) % 4))
	sidecar(path)
	path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28+len(text)+len(blob))+struct.pack("<I4s", len(text), b"JSON")+text+struct.pack("<I4s", len(blob), b"BIN\0")+bytes(blob))
	print(f"{path.name}: {len(f)} triangles, {path.stat().st_size//1024} KB")


PICTURE = '''[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="{res}"

[params]

compress/mode={mode}
compress/high_quality=true
compress/lossy_quality=0.7
compress/hdr_compression=1
compress/normal_map=0
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/fix_alpha_border=false
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=0
'''


def picture(name, a, mode="L", packed=False):
	"""Small print stays as it is drawn, in grey. Everything else is packed for the card."""
	Image.fromarray(np.uint8(np.clip(a, 0, 255)), mode).save(OUT/name, optimize=True)
	side = OUT/(name+".import")
	if not side.exists(): side.write_text(PICTURE.format(res="res://town/first/"+name, mode=2 if packed else 0))


def read(path):
	raw = Path(path).read_bytes()
	size = struct.unpack("<I", raw[12:16])[0]
	doc, blob = json.loads(raw[20:20+size]), raw[28+size:]
	first = doc["meshes"][0]["primitives"][0]

	def get(i):
		a = doc["accessors"][i]
		v = doc["bufferViews"][a["bufferView"]]
		wide = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
		return np.frombuffer(blob, {5126: "f4", 5125: "u4", 5123: "u2", 5121: "u1"}[a["componentType"]], a["count"]*wide, v.get("byteOffset", 0)+a.get("byteOffset", 0)).reshape(-1, wide)
	return {k: get(i) for k, i in first["attributes"].items()}, get(first["indices"]).reshape(-1, 3)


def open_to(p, n, things, rays=260, reach=.5):
	"""Share of the half space over a point that is free as far as reach."""
	from embreex import rtcore_scene
	from embreex.mesh_construction import TriangleMesh
	scene = rtcore_scene.EmbreeScene()
	for q, f in things: TriangleMesh(scene, np.ascontiguousarray(q, np.float32), np.ascontiguousarray(f, np.int32))
	total, most = np.zeros(len(p)), 0.
	start = np.ascontiguousarray(p+n*.00025, np.float32)
	for d in spread(rays):
		face = np.maximum(n@d, 0.)
		on = np.flatnonzero(face > .002)
		if len(on): total[on] += face[on]*np.clip(scene.run(start[on], np.broadcast_to(d, (len(on), 3)).astype(np.float32).copy(), query="DISTANCE")/reach, 0, 1)
		most += np.maximum(n@d, 0.)
	return total/np.maximum(most, 1e-6)


def tangents(v, n, uv, t):
	"""Per vertex, along u, square to the normal, with the side v runs to."""
	a, b, c = v[t[:, 0]], v[t[:, 1]], v[t[:, 2]]
	p, q, r = uv[t[:, 0]], uv[t[:, 1]], uv[t[:, 2]]
	e, f, g, h = b-a, c-a, q-p, r-p
	det = g[:, 0]*h[:, 1]-g[:, 1]*h[:, 0]
	det = np.where(np.abs(det) < 1e-14, 1e-14, det)[:, None]
	along, over = (e*h[:, 1:]-f*g[:, 1:])/det, (f*g[:, :1]-e*h[:, :1])/det
	# Large triangles count for more, stretched ones do not.
	area = np.linalg.norm(np.cross(e, f), axis=1, keepdims=True)
	along, over = unit(along)*area, unit(over)*area
	x, y = np.zeros_like(v), np.zeros_like(v)
	for k in range(3):
		np.add.at(x, t[:, k], along)
		np.add.at(y, t[:, k], over)
	x = unit(x-n*(x*n).sum(1, keepdims=True))
	# A face with no width on the sheet, like the cut of a nail, takes any.
	weak = np.linalg.norm(x, axis=1) < .5
	x[weak] = unit(np.cross(n[weak], np.where(np.abs(n[weak][:, :1]) > .7, [0., 1., 0.], [1., 0., 0.])))
	side = np.where((np.cross(n, x)*y).sum(1) < 0., -1., 1.)
	return np.column_stack((x, side))


def face(name, size): return ImageFont.truetype(str(FONTS/name) if not str(name).startswith("/") else str(name), size)


def noise(h, w, size, seed):
	a = nd.gaussian_filter(np.random.default_rng(seed).standard_normal((h, w)), size, mode="wrap")
	return a/a.std()


# The SPEAKER key --------------------------------------------------------------

def key():
	"""x to the right, y away from the slope of the telephone, z down towards her. An island of the same
	mould with a bar key on it and a small red lens beside that. The slope lies 5 mm under the origin."""
	low = -.005
	island = plate(rounded(.0560, .0150, .0042, 7, cx=.0048), .0013, r=.0007, inner=.0012).turn("x", -90).move(0, low, 0)
	# The cap: straight sides that lean in, and a hollow for the finger.
	rows, normals, edge = [], [], []
	outline = lambda w, d, r: np.array(rounded(w, d, r, 8))
	levels = [(.0330, .0122, .0016, 0.), (.0326, .0118, .0016, .0042), (.0319, .0111, .0018, .0066), (.0315, .0107, .0019, .0072), (.0308, .0100, .0019, .00752), (.0298, .0090, .0018, .00762)]
	hollow = [(.0296, .0088, .0018), (.0250, .0072, .0018), (.0190, .0054, .0016), (.0120, .0034, .0012), (.0050, .0014, .0005), (.0004, .0002, .00005)]
	dip = lambda x, z: .00762-.00042*(1-(x/.0152)**2)*np.clip(1-(z/.0047)**2, 0, 1)
	for w, d, r, y in levels:
		o = outline(w, d, r)
		rows.append(np.column_stack([o[:, 0], np.full(len(o), y), -o[:, 1]]))
	for w, d, r in hollow:
		o = outline(w, d, r)
		rows.append(np.column_stack([o[:, 0], dip(o[:, 0], o[:, 1]), -o[:, 1]]))
	rows = np.array(rows)
	along = np.roll(rows, -1, 1)-np.roll(rows, 1, 1)
	up = np.gradient(rows, axis=0)
	n = np.cross(along, up)
	n /= np.maximum(np.linalg.norm(n, axis=2, keepdims=True), 1e-12)
	if n[1, :, :][:, [0, 2]].ravel()@(rows[1][:, [0, 2]]).ravel() < 0: n = -n
	n[-1] = [0, 1, 0]
	e = np.concatenate([[.0, .1, .6, 1., .8, .35], [.2, 0, 0, 0, 0, 0]])
	cap = strip(rows, n, e[:, None], closed=True).move(0, low+.0014, 0)
	cap.uv = np.column_stack([cap.p[:, 0]/.0330+.5, cap.p[:, 2]/.0122+.5])
	ring = lathe([(.0034, 0.), (.0034, .0010, .0003), (.0030, .0013, .0003), (.0025, .0011, .0002), (.0022, .0004)], n=28, r=.0002).move(.027, low+.0012, 0)
	a = np.linspace(0, 1, 7)[:, None]
	b = np.linspace(0, 2*pi, 28, endpoint=False)[None]
	r = .0023*np.sin(a*pi/2)
	dome = np.stack([r*np.sin(b), .0004+.0010*np.cos(a*pi/2)+0*b, r*np.cos(b)], -1)
	dn = np.stack([.5*np.sin(a*pi/2)*np.sin(b), np.cos(a*pi/2)+.35+0*b, .5*np.sin(a*pi/2)*np.cos(b)], -1)
	lens = strip(dome, dn/np.linalg.norm(dn, axis=2, keepdims=True), 1., closed=True).move(.027, low+.0012, 0)
	parts = [(island, 0.), (cap, .5), (ring, .25), (lens, 1.)]
	m = join([q for q, _ in parts])
	kind = np.concatenate([np.full(len(q.p), k) for q, k in parts])
	ground = (np.array([[-.09, low, -.0075], [.09, low, -.0075], [.09, low, .0075], [-.09, low, .0075]]), np.array([[0, 1, 2], [0, 2, 3]]))
	wall = (np.array([[-.06, low, -.0078], [.06, low, -.0078], [.06, low+.0045, -.0085], [-.06, low+.0045, -.0085]]), np.array([[0, 1, 2], [0, 2, 3]]))	# The plate under the other keys stands higher.
	see = open_to(m.p, m.n, [(m.p, m.t), ground, wall], reach=.03)
	glb(OUT/"key.glb", "key", m.p, m.n, m.t, uv=m.uv, color=np.column_stack([see, np.clip(m.e, 0, 1), kind, np.ones(len(m.p))]))
	# The word, twice as fine as the smallest pixel that will ever show it.
	w, h = 512, 192
	im = Image.new("L", (w*2, h*2), 0)
	d = ImageDraw.Draw(im)
	f = face(CAPS, 128)
	box_ = d.textbbox((0, 0), "SPEAKER", font=f)
	d.text((w-(box_[2]-box_[0])/2-box_[0], h-(box_[3]-box_[1])/2-box_[1]), "SPEAKER", font=f, fill=255)
	d.rounded_rectangle((40, 40, 2*w-40, 2*h-40), 40, outline=70, width=5)
	a = np.asarray(im.resize((w, h), Image.LANCZOS), float)
	a *= 1-.10*np.clip(noise(h, w, 2.2, 4)-1.1, 0, 1)
	picture("key_word.png", a)


# The night sheet ---------------------------------------------------------------

PAGE = (1100, 1420)


def page():
	"""What the county prints. Drawn twice as large, in grey: 0 is ink, 255 the paper."""
	W, H = PAGE[0]*2, PAGE[1]*2
	im = Image.new("L", (W, H), 255)
	d = ImageDraw.Draw(im)
	F = lambda n, s: face(n+".ttf", s)

	def spaced(x, y, words, font, fill, gap=0, middle=False):
		wide = sum(font.getlength(c)+gap for c in words)-gap
		if middle: x -= wide/2
		for c in words:
			d.text((x, y), c, font=font, fill=fill)
			x += font.getlength(c)+gap
	spaced(W/2, 150, "BELLWETHER COUNTY", F("Barlow-Medium", 84), 40, 10, True)
	spaced(W/2, 244, "NIGHT SHEET", F("Barlow-SemiBold", 206), 14, 6, True)
	spaced(W/2, 488, "ONE LINE FOR EACH PERSON BROUGHT IN", F("Barlow-Medium", 66), 44, 5, True)
	left, right = 176, W-164
	small, plain = F("Barlow-Medium", 66), F("Barlow-SemiBold", 62)
	d.text((left+8, 650), "DATE", font=plain, fill=36)
	d.line((left+186, 726, left+900, 726), fill=52, width=5)
	d.text((1190, 650), "DESK", font=plain, fill=36)
	d.line((1370, 726, right, 726), fill=52, width=5)
	top, head, row = 830, 126, 224
	cols = [left, left+136, 890, 1262, 1452, right]
	d.rectangle((left, top, right, top+head), fill=226)
	for i in range(6): d.text((left+68, top+head+row*(i+.5)), str(i+1), font=F("Barlow-SemiBold", 104), fill=52, anchor="mm")
	d.rectangle((left, top, right, top+head+6*row), outline=22, width=10)
	for x in cols[1:-1]: d.line((x, top, x, top+head+6*row), fill=46, width=6)
	d.line((left, top+head, right, top+head), fill=22, width=9)
	for i in range(1, 6): d.line((left, top+head+i*row, right, top+head+i*row), fill=54, width=5)
	for x, word in zip(cols[1:], ["NAME", "FROM", "TIME", "HANDED OVER TO"]): d.text((x+24, top+head/2+2), word, font=plain, fill=34, anchor="lm")
	foot = top+head+6*row
	spaced(W/2, foot+84, "A FULL SHEET ENDS THE SHIFT.", F("Barlow-SemiBold", 70), 34, 4, True)
	spaced(W/2, foot+176, "LEAVE THE LAST COLUMN UNTIL HANDOVER.", F("Barlow-Medium", 64), 48, 3, True)
	d.text((left, H-190), "FORM D-6   REV. 4/71", font=F("Barlow-Medium", 46), fill=80)
	d.text((right, H-190), "COUNTY PRINT SHOP, BELLWETHER, WASH.", font=F("Barlow-Medium", 46), fill=80, anchor="ra")
	a = np.asarray(im, np.float32)/255.
	# Offset print on a hard press: the ink spreads a little and lies unevenly.
	ink = nd.gaussian_filter(1-a, 1.1)
	ink = np.clip((ink-.5)*1.5+.52, 0, 1)*(ink > .02)
	h, w = ink.shape
	fine = np.kron(noise(h//2, w//2, .8, 9), np.ones((2, 2), np.float32))
	ink *= np.clip(.93-.055*fine-.05*np.kron(noise(h//20, w//20, 3, 5), np.ones((20, 20), np.float32))[:h, :w], 0, 1)
	return ink


def written():
	"""Her pencil, on the line behind DATE and nowhere else. It rides over the tooth of the
	paper and presses harder downwards."""
	W, H = PAGE[0]*2, PAGE[1]*2
	im = Image.new("L", (W, H), 0)
	f = ImageFont.truetype(str(PENCIL), 400)
	tall = f.getbbox("N", anchor="ls")
	f = ImageFont.truetype(str(PENCIL), round(400*66/-tall[1]))	# Half as tall again as the word DATE.
	x, foot = 408, 720
	rng = np.random.default_rng(15)
	for c in "Nov 15, 1997":
		one = Image.new("L", (160, 200), 0)
		ImageDraw.Draw(one).text((40, 130), c, font=f, fill=255, anchor="ls")
		one = one.rotate(rng.uniform(-3, 3), Image.BICUBIC, center=(60, 130))
		at = int(x-40), int(foot-130+rng.uniform(-3, 2))
		im.paste(ImageChops.lighter(im.crop((*at, at[0]+160, at[1]+200)), one), at)
		x += f.getlength(c)*1.04+rng.uniform(-1.5, 2.5)
	a = np.asarray(im.rotate(.7, Image.BICUBIC, center=(700, foot)), np.float32)/255.
	h, w = a.shape
	a = nd.gaussian_filter(a, .9)
	tooth = np.kron(noise(h//2, w//2, .7, 21), np.ones((2, 2), np.float32))
	press = .86+.08*np.kron(noise(h//40, w//40, 1.2, 8), np.ones((40, 40), np.float32))[:h, :w]
	return np.clip(a*1.35-.10, 0, 1)*np.clip(press-.15*np.clip(tooth+.2, 0, 2), .3, 1)*.90


TURNED = -2.6		# Degrees. Nobody lays a sheet down square.
## What lies on the wood under it, from its middle, and how far that lifts it: a rubber
## band, a paper clip and a dried blot. All of them belong to desk/console.glb.
UNDER = ((.031, -.0765, .0019, .038), (.0915, .0495, .0014, .032), (-.097, -.014, .0011, .050))


def laid(x, z):
	"""How high the sheet lies above the wood: hardly at all, but never flat, and the corner
	on her side, away from the red telephone, stands up."""
	u, v = x/.108, z/.1395
	wave = .00050+.00035*np.sin(2.1*u+1.1)*np.cos(1.7*v-.4)+.00020*np.sin(3.9*v+u)
	off = np.clip((u+v*1.15-1.02)/1.13, 0, 1)
	other = np.clip((-u+v*1.1-1.52)/.6, 0, 1)
	a = np.radians(-TURNED)
	for bx, bz, high, wide in UNDER:
		qx, qz = cos(a)*bx+sin(a)*bz, -sin(a)*bx+cos(a)*bz
		wave = wave+high*np.exp(-(((x-qx)**2+(z-qz)**2)/wide**2)**1.5)
	return wave+.0125*off**1.75+.0021*other**1.8


def sheet():
	nu, nv = 48, 62
	u, v = np.meshgrid(np.linspace(-1, 1, nu+1), np.linspace(-1, 1, nv+1), indexing="ij")
	x, z = u*.108, v*.1395
	at = lambda x, z: np.stack([x, laid(x, z)-.002+.0002, z], -1)
	h = 2e-4
	n = np.cross(at(x, z+h)-at(x, z-h), at(x+h, z)-at(x-h, z))
	n /= np.linalg.norm(n, axis=-1, keepdims=True)
	p = at(x, z)
	i = np.arange(u.size).reshape(u.shape)
	q = np.stack([i[:-1, :-1], i[:-1, 1:], i[1:, 1:], i[1:, :-1]], -1).reshape(-1, 4)
	f = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
	m = Mesh(p.reshape(-1, 3), n.reshape(-1, 3), f, 1., np.stack([(u+1)/2, (v+1)/2], -1).reshape(-1, 2))
	m = m.turn("y", TURNED)
	tint = np.array([1.0, .985, .93])*np.ones((len(m.p), 3))
	brim = np.minimum(1-np.abs(u), (1-np.abs(v))*1.29).reshape(-1)
	tint *= (1-.10*np.exp(-brim/.035))[:, None]*[1, .985, .95]
	glb(OUT/"sheet.glb", "sheet", m.p, m.n, m.t, uv=m.uv, color=np.column_stack([tint, np.ones(len(tint))]))
	ring(OUT/"sheet_shade.glb", "sheet_shade", rounded(.216, .279, .002, 3), laid, TURNED)
	ink = page()
	pencil = written()
	print("the page is drawn")
	for name, a in (("sheet.png", ink), ("sheet_dated.png", 1-(1-ink)*(1-pencil))):
		a = a.reshape(a.shape[0]//2, 2, a.shape[1]//2, 2).mean((1, 3))
		tone = 1-a*.90
		tone *= 1-.012*np.clip(noise(*tone.shape, 1.2, 3), -2, 2)
		picture(name, tone*250)


def ring(path, name, outline, height, turned):
	"""The soft shadow that a sheet lays on the wood round it, darker and wider where it stands up.
	Falls away from the lamp, which hangs over the far left of the sheet. COLOR.a is the shade."""
	o = np.array(outline)
	o = np.column_stack([o[:, 0], -o[:, 1]])
	# More points along the sides, or a lifted corner would throw a triangle.
	fine = [a+(b-a)*t for a, b in zip(o, np.roll(o, -1, 0)) for t in np.linspace(0, 1, max(1, int(np.linalg.norm(b-a)/.006)), endpoint=False)]
	o = np.array(fine)
	d = np.roll(o, -1, 0)-np.roll(o, 1, 0)
	out = np.column_stack([d[:, 1], -d[:, 0]])
	out /= np.linalg.norm(out, axis=1, keepdims=True)
	out *= np.sign((out*o).sum())
	up = np.maximum(height(o[:, 0], o[:, 1]), 0.)
	away = np.array([.286, .288])/.32*up[:, None]*.9	# The lamp hangs .32 above the desk, so far to the left and behind.
	rows, shade = [], []
	for k, (reach, dark) in enumerate(((-.010, .0), (-.0016, .55), (.0, .50), (.4, .28), (1., .0))):
		r = reach if reach <= 0 else reach*(.0035+1.5*up)[:, None]
		q = o+out*r+away*(1. if reach > -.005 else .0)
		rows.append(np.column_stack([q[:, 0], np.full(len(q), -.002+.00012), q[:, 1]]))
		shade.append(np.full(len(q), dark)*np.clip(1.15-up*28, .45, 1))
	m = strip(np.array(rows), np.broadcast_to([0., 1., 0.], (5, len(o), 3)), 1., closed=True).turn("y", turned)
	glb(path, name, m.p, m.n, m.t, color=np.column_stack([np.zeros((len(m.p), 3)), np.concatenate(shade)]))


# The wall ----------------------------------------------------------------------

AXIS = .0055		# Of the flashlight, from the middle of the place.
LIFT = .0436		# It is longer below the middle of its own grip than above it.


def torch():
	"""The black one that she holds later (tools/things), with a tenth of its triangles, head down in the clips."""
	import bpy
	a, f = read(ROOT/"game"/"town"/"held"/"torch.glb")
	bpy.ops.wm.read_factory_settings(use_empty=True)
	mesh = bpy.data.meshes.new("torch")
	p, uv = a["POSITION"].astype(float), a["TEXCOORD_0"].astype(float)
	# One point where the seams of the sheets split it, or the skin would tear open.
	key_, back = np.unique(np.round(p*2e5).astype(np.int64), axis=0, return_inverse=True)
	back = back.reshape(-1)
	q = np.zeros((len(key_), 3)); q[back] = p
	g = back[f]
	good = (g[:, 0] != g[:, 1]) & (g[:, 1] != g[:, 2]) & (g[:, 0] != g[:, 2])
	mesh.from_pydata(q.tolist(), [], g[good].tolist())
	layer = mesh.uv_layers.new(name="uv")
	layer.data.foreach_set("uv", uv[f[good]].reshape(-1))
	ob = bpy.data.objects.new("torch", mesh)
	bpy.context.scene.collection.objects.link(ob)
	bpy.context.view_layer.objects.active = ob
	less = ob.modifiers.new("less", "DECIMATE")
	less.ratio = .15
	less.use_collapse_triangulate = True
	done = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
	done.calc_loop_triangles()
	n_loop = np.zeros(len(done.loops)*3); done.corner_normals.foreach_get("vector", n_loop)
	v = np.zeros(len(done.vertices)*3); done.vertices.foreach_get("co", v)
	where = np.zeros(len(done.loops), int); done.loops.foreach_get("vertex_index", where)
	w = np.zeros(len(done.loops)*2); done.uv_layers[0].data.foreach_get("uv", w)
	tri = np.zeros(len(done.loop_triangles)*3, int); done.loop_triangles.foreach_get("loops", tri)
	v, w = v.reshape(-1, 3), w.reshape(-1, 2)
	# Normals of the fine model, or every flat ring would turn round.
	from scipy.spatial import cKDTree
	fine = np.concatenate([p, p+a["NORMAL"]*0])
	near = cKDTree(p)
	rough_n = np.zeros((len(v), 3))
	np.add.at(rough_n, where[tri.reshape(-1, 3)].reshape(-1), np.repeat(np.cross(v[where[tri.reshape(-1, 3)[:, 1]]]-v[where[tri.reshape(-1, 3)[:, 0]]], v[where[tri.reshape(-1, 3)[:, 2]]]-v[where[tri.reshape(-1, 3)[:, 0]]]), 3, 0))
	rough_n /= np.maximum(np.linalg.norm(rough_n, axis=1, keepdims=True), 1e-12)
	d, i = near.query(v, k=6)
	N = a["NORMAL"].astype(float)[i]
	N = np.where((N*rough_n[:, None]).sum(-1, keepdims=True) > .1, N, 0)*np.exp(-d/.0006)[..., None]
	n = N.sum(1)
	bad = np.linalg.norm(n, axis=1) < 1e-6
	n[bad] = rough_n[bad]
	n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
	corner = np.column_stack([where, np.round(w*8192)]).astype(np.int64)
	_, first, back = np.unique(corner, axis=0, return_index=True, return_inverse=True)
	p, n, uv, f = v[where[first]], n[where[first]], w[first], back.reshape(-1)[tri].reshape(-1, 3)
	t = tangents(p, n, uv*[1., -1.], f)
	# Head (at -x in its own space) down: the way a hand takes it without turning it over.
	turn = np.array([[0., 0., 1.], [1., 0., 0.], [0., 1., 0.]])	# x to y, y to z, z to x.
	p, n, t = p@turn.T, n@turn.T, np.column_stack([t[:, :3]@turn.T, t[:, 3]])
	p = p+[AXIS, LIFT, 0.]
	about = [(m.p, m.t) for m in (fittings_of_torch(), plaster())]
	see = open_to(p, n, [(p, f)]+about)
	glb(OUT/"torch.glb", "torch", p, n, f, uv=uv, tangent=t, color=np.column_stack([see, np.zeros((len(p), 2)), np.ones(len(p))]))
	for name in ("surface", "relief", "stuff"): a = Image.open(ROOT/"game"/"town"/"held"/f"torch_{name}.png"); picture(f"torch_{name}.png", np.asarray(a), a.mode, True)


def plaster():
	return quad([WALL, -.6, .6], [0, 0, -1.2], [0, 1.2, 0], normal=[1., 0, 0])


PLASTIC, PAINT, STEEL, RUBBER, PRINT, LAMP = range(6)
CELLS = {}		# Name to (left, top, width, height) in shares of the atlas.


def of(m, kind, colour=None):
	"""Say what a part is made of. Its tone becomes its colour, as it is shown."""
	if colour is not None: m = Mesh(m.p, m.n, m.t, m.e, m.uv, np.broadcast_to(np.array([int(colour[i:i+2], 16) for i in (0, 2, 4)])/255., (len(m.p), 3)))
	m.kind = np.full(len(m.p), kind)
	return m


def out(m): return m.turn("y", 90)	# What was drawn facing +z faces the hall, its right to the north.


def wall_card(name, x, y, z, wide, high, lean=0.):
	"""A print on something that faces the hall. It reads from +z to -z."""
	l, t, w, h = CELLS[name]
	m = quad([-wide/2, -high/2, 0], [wide, 0, 0], [0, high, 0], normal=[0, 0, 1.], cuts=(8, 2))
	m.uv = np.column_stack([l+w*(m.p[:, 0]/wide+.5), t+h*(.5-m.p[:, 1]/high)])
	m = out(m.turn("z", lean)).move(x, y, z)
	return of(m, PRINT, "ffffff")


def screw(x, y, z, turn, r=.0036):
	"""Round head with a slot."""
	head = lathe([(0.0001, .0015), (r*.5, .00135), (r*.86, .0008), (r, 0.)], n=16, r=.0002, axis="x").move(x, y, z)
	cut = box(.0006, r*1.7, .0009, r=.0001).turn("x", turn).move(x+.0013, y, z)
	return [of(head, STEEL, "8d8b84"), of(cut, STEEL, "161513")]


def fittings_of_torch():
	parts = []
	board = plate(rounded(.092, .262, .0034, 4), .015, r=.0016, inner=.0010)
	board = out(board).move(WALL, 0, 0)
	parts.append(of(board, PAINT, "8e9079"))
	x = WALL+.015
	parts.append(wall_card("board", x+.00012, 0, 0, .086, .256))
	for k, (y, z) in enumerate(((.117, .034), (.117, -.034), (-.117, .034), (-.117, -.034))): parts += screw(x, y, z, 23+61*k)
	for y in (.066, -.060):
		half = [(AXIS+.0168, .0262), (AXIS+.0179, .0247), (AXIS+.0176, .0226), (AXIS+.0156, .0196), (AXIS+.0128, .0168), (AXIS+.0104, .0172), (AXIS+.0060, .0196), (AXIS-.0010, .0205), (AXIS-.0110, .0180), (AXIS-.0220, .0116), (x+.0016, .0085), (x+.0007, .0060)]
		path = curve([(a, 0., b) for a, b in half]+[(a, 0., -b) for a, b in half[::-1]], 5)
		far = np.minimum(np.arange(len(path)), np.arange(len(path))[::-1])
		clip = tube(path, .00045, .0062*(1-.62*np.clip(1-far/5., 0, 1)**2), up=(0, 1, 0), power=.35, n=16, e=.8, caps=True)
		parts.append(of(clip.move(0, y, 0), STEEL, "77746d"))
	kind = np.concatenate([q.kind for q in parts])
	m = join(parts)
	m.kind = kind
	return m


def radio():
	parts = []
	black, grey = "201f1e", "282725"
	# The charger: a plate on the wall, and a pocket that the radio stands in.
	back = plate(rounded(.078, .118, .006, 5), .007, r=.0014, inner=.003)
	parts.append(of(out(back).move(WALL, -.046, 0), PLASTIC, grey))
	wide, deep, r = .0716, .0465, .0075
	x0 = WALL+.006
	def ring_(w, d, r_, y, dip=0.):
		o = np.array(rounded(w, d, r_, 6))
		x = o[:, 1]+x0+deep/2
		front = smooth(x0+deep*.45, x0+deep*.92, x)
		return np.column_stack([x, y-dip*front, -o[:, 0]])
	rows = [ring_(wide-.010, deep-.010, r-.003, -.1035), ring_(wide-.003, deep-.003, r, -.1025), ring_(wide, deep, r, -.0995), ring_(wide+.001, deep+.0005, r, -.066, .0),
		ring_(wide+.0015, deep+.001, r, -.0462, .012), ring_(wide+.0008, deep+.0004, r, -.0450, .012), ring_(wide-.0030, deep-.0030, r-.0012, -.0448, .012), ring_(wide-.0042, deep-.0042, r-.0018, -.0458, .012), ring_(wide-.0060, deep-.0060, r-.0025, -.0900)]
	rows = np.array(rows)
	along, up = np.roll(rows, -1, 1)-np.roll(rows, 1, 1), np.gradient(rows, axis=0)
	n = np.cross(along, up)
	n /= np.maximum(np.linalg.norm(n, axis=2, keepdims=True), 1e-12)
	mid = np.array([x0+deep/2, 0, 0])
	if ((n[3]*(rows[3]-mid))[:, [0, 2]]).sum() < 0: n = -n
	pocket = strip(rows, n, np.array([.3, .5, .4, 1., .35, 0., 0., .4, 1.])[:, None], closed=True)
	parts.append(of(pocket, PLASTIC, grey))
	parts.append(wall_card("charger", x0+deep+.00098, -.0815, 0, .056, .0165))
	lamp_ = lathe([(.0001, .0016), (.0012, .0013), (.0019, .0004), (.0019, 0.)], n=16, r=.0002, axis="x").move(x0+deep+.0009, -.0815, .0212)
	parts.append(of(lamp_, LAMP, "3cc25a"))
	# The cable of the charger, down the wall and behind the rail of the panelling.
	cable = curve([(x0+.006, -.100, -.012), (x0+.004, -.116, -.0125), (WALL+.0045, -.140, -.0135), (WALL+.0030, -.200, -.0122), (WALL+.0032, -.290, -.0150), (WALL+.0030, -.380, -.0128), (WALL+.0032, -.470, -.0140), (WALL+.004, -.500, -.0140)], 8)
	parts.append(of(tube(cable, .0026, n=8, e=1.), RUBBER, "1d1c1a"))
	for y in (-.176, -.372):
		parts.append(of(tube(curve([(WALL, y, -.0175), (WALL+.0062, y, -.0160), (WALL+.0066, y, -.0128), (WALL+.0060, y, -.0098), (WALL, y, -.0083)], 4), .0006, n=6, e=.3), STEEL, "77746c"))
	# The radio leans back a little in its pocket.
	r_ = []
	body = plate(rounded(.0590, .1240, .0065, 6), .0345, r=.0026, inner=.0012)
	r_.append(of(body, PLASTIC, black))
	f = .0345
	# Two thirds of the front are the loudspeaker: slats over a dark hollow, in a raised rim.
	r_.append(of(plate(rounded(.0450, .0370, .0030, 4, cy=.0265), f+.00025, r=.0001, inner=.0008, base=f-.001), PLASTIC, "0b0b0a"))
	rim = np.array(rounded(.0458, .0378, .0034, 6, cy=.0265))
	r_.append(of(tube(np.column_stack([rim, np.full(len(rim), f+.0003)]), .0008, .0009, up=(0, 0, 1), closed=True, n=8, e=.35), PLASTIC, black))
	for k in range(9): r_.append(of(box(.0444, .0023, .0016, r=.0005, seg=2).kept(.72).move(0, .0265+.0150-k*.00375, f+.0007), PLASTIC, black))
	# A waist round the body where the two shells meet, and the bar that one talks with.
	for side in (1,): r_.append(of(box(.0032, .040, .0150, r=.0014, seg=2).move(-side*.0302, .018, .019), RUBBER, "1a1a19"))
	r_.append(of(box(.0022, .0085, .0085, r=.0010, seg=2).move(-.0300, .048, .019), RUBBER, "3a3733"))
	tape = wall_card("tape", 0, 0, 0, .0465, .0135)
	tape = Mesh(np.column_stack([-tape.p[:, 2], tape.p[:, 1], tape.p[:, 0]]), np.column_stack([-tape.n[:, 2], tape.n[:, 1], tape.n[:, 0]]), tape.t, tape.e, tape.uv, tape.tone)
	tape = tape.turn("z", -1.7).move(.0004, -.0056, f+.00025)
	tape.kind = np.full(len(tape.p), PRINT)
	r_.append(tape)
	r_.append(of(lathe([(.0001, .0002), (.0012, .0002), (.0013, .0009), (.0019, .0010), (.0020, 0.)], n=14, r=.0002, axis="z").move(-.0190, -.0056-.0125, f), PLASTIC, "0d0d0c"))
	r_ = [(q, q.kind) for q in r_]
	up_ = []
	def on_top(m, kind, colour): up_.append((of(m, kind, colour), None))
	top = .0620
	on_top(box(.0520, .0030, .0270, r=.0012, seg=2).move(0, top+.0012, .0168), PLASTIC, black)
	for cx, rad, tall, cz in ((-.0128, .0078, .0135, .0170), (.0052, .0066, .0120, .0170)):
		n_ = 40
		knob = lathe([(rad*1.10, 0.), (rad*1.10, .0022, .0004), (rad, .0030, .0004), (rad*.94, tall, .0009), (.0001, tall)], n=n_, r=.0004)
		a = np.arctan2(knob.p[:, 0], knob.p[:, 2])
		rib = (knob.p[:, 1] > .0032) & (np.hypot(knob.p[:, 0], knob.p[:, 2]) > rad*.85)
		k = 1-.055*rib*(np.round(a/(2*pi)*n_) % 2)
		knob = knob.like(knob.p*np.column_stack([k, np.ones_like(k), k]), knob.n)
		mark = box(.0010, .0003, rad*.62, r=.0001).move(0, tall+.0001, rad*.45)
		on_top(knob.turn("y", 40).move(cx, top+.0025, cz), PLASTIC, "232321")
		on_top(mark.turn("y", 40).move(cx, top+.0025, cz), PAINT, "c9c2ae")
	aerial = lathe([(.0072, 0.), (.0072, .0070, .0008), (.0060, .0100, .0010), (.0053, .0140, .0010), (.0046, .0740, .0016), (.0030, .0790, .0016), (.0001, .0800)], n=20, r=.0006)
	on_top(aerial.move(.0205, top+.0020, .0168), RUBBER, "1b1b1a")
	kinds = [k for _, k in r_]+[q.kind for q, _ in up_]
	m = join([q for q, _ in r_]+[q for q, _ in up_])
	m.kind = np.concatenate(kinds)
	m2 = out(m)			# Its front, +z, to the hall, its right side to the north.
	m2 = m2.turn("z", 3.2, about=(0, -.062, 0)).move(x0+.0062, -.0270, 0)
	m2.kind = m.kind
	parts.append(m2)
	kind = np.concatenate([q.kind for q in parts])
	split = len(kind)-len(m2.kind)
	whole = join(parts)
	whole.kind = kind
	return whole, split


def atlas():
	"""Prints of the wall: the painted board, the label of the charger, the tape. RGB as shown, alpha is roughness."""
	W, H = 1024, 1024
	im = Image.new("RGB", (W*2, H*2), (142, 144, 121))
	d = ImageDraw.Draw(im)
	rough = Image.new("L", (W*2, H*2), 150)
	dr = ImageDraw.Draw(rough)

	def cell(name, x, y, w, h, inset=2):
		CELLS[name] = ((x+inset)/W, (y+inset)/H, (w-2*inset)/W, (h-2*inset)/H)
		return x*2, y*2, w*2, h*2
	# The board: 86 by 256 mm. Somebody painted the place of the flashlight on it.
	x, y, w, h = cell("board", 8, 8, 338, 1006)
	k = h/.256
	cx, cy = x+w/2, y+h/2
	def shape(grow):
		prof = [(-.156, .0165), (-.156, .0202), (-.060, .0202), (.0935-.0436+.0436, .0202), (.094, .0205), (.108, .0245), (.120, .0287), (.156, .0287)]
		r = [(-.1435, .015), (-.140, .0202), (.0938, .0202), (.108, .0245), (.119, .0287), (.156, .0287)]
		pts = [(cx+(q+grow)*k, cy+(s+(grow if s > 0 else -grow))*k) for s, q in r]+[(cx-(q+grow)*k, cy+(s+(grow if s > 0 else -grow))*k) for s, q in r[::-1]]
		return pts
	d.line(shape(.0042)+shape(.0042)[:1], fill=(196, 190, 168), width=int(.0022*k), joint="curve")
	f = face("BarlowCondensed-ExtraBold.ttf", int(.0085*k/.72))
	d.text((cx, y+.0115*k), "FLASHLIGHT", font=f, fill=(196, 190, 168), anchor="mm")
	d.text((cx, y+h-.0105*k), "PUT IT BACK", font=face("BarlowCondensed-ExtraBold.ttf", int(.0072*k/.72)), fill=(196, 190, 168), anchor="mm")
	# The label of the charger, 56 by 16.5 mm, silver print on black foil.
	x, y, w, h = cell("charger", 360, 8, 560, 165)
	d.rectangle((x, y, x+w, y+h), fill=(37, 36, 33)); dr.rectangle((x, y, x+w, y+h), fill=95)
	d.rounded_rectangle((x+14, y+14, x+w-14, y+h-14), 26, outline=(146, 141, 126), width=5)
	d.text((x+250, y+h*.36), "CHARGE", font=face("Barlow-SemiBold.ttf", 92), fill=(176, 170, 152), anchor="lm")
	d.text((x+250, y+h*.72), "12 V  DC  0.4 A", font=face("Barlow-Medium.ttf", 56), fill=(140, 135, 121), anchor="lm")
	d.text((x+w-60, y+h*.36), "NI-CD", font=face("Barlow-Medium.ttf", 60), fill=(140, 135, 121), anchor="rm")
	# The tape, 46.5 by 13.5 mm: cloth tape gone yellow, lettered with a marker.
	x, y, w, h = cell("tape", 360, 190, 632, 184)
	d.rectangle((x, y, x+w, y+h), fill=(170, 157, 124)); dr.rectangle((x, y, x+w, y+h), fill=215)
	f = ImageFont.truetype(str(PENCIL), 236)
	pen = Image.new("L", (w, h), 0)
	pd = ImageDraw.Draw(pen)
	wide = pd.textlength("DISPATCH 2", font=f)
	if wide > w*.90: f = ImageFont.truetype(str(PENCIL), int(236*w*.90/wide))
	pd.text((w/2, h*.54), "DISPATCH 2", font=f, fill=255, anchor="mm", stroke_width=9)
	pen = pen.filter(ImageFilter.GaussianBlur(1.6))
	im.paste(Image.new("RGB", (w, h), (20, 19, 22)), (x, y), pen.point(lambda v: int(v*.93)))
	im, rough = im.resize((W, H), Image.LANCZOS), rough.resize((W, H), Image.LANCZOS)
	a = np.asarray(im, np.float32).copy()
	g = np.asarray(rough, np.float32).copy()
	# Weave of the tape, dirt on its ends, and paint that was brushed on.
	Y, X = np.mgrid[0:H, 0:W]
	tape = (X >= 360) & (X < 992) & (Y >= 190) & (Y < 374)
	weave = 1+.030*np.sin(X*2*pi/4.1)+.026*np.sin(Y*2*pi/4.7)+.028*noise(H, W, 1.1, 5)+.040*noise(H, W, 14, 6)
	ends = np.clip(1-np.minimum(X-360, 992-X)/38., 0, 1)*.20+np.clip(1-np.minimum(Y-190, 374-Y)/16., 0, 1)*.20
	a[tape] *= (weave*(1-ends))[tape][:, None]
	board = (X < 350)
	brush = nd.gaussian_filter(np.random.default_rng(2).standard_normal((H, W)), (30, .8)); brush /= brush.std()
	a[board] *= (1+.022*brush+.035*noise(H, W, 40, 3))[board][:, None]
	g[board] += (9*brush)[board]
	worn = noise(H, W, 2.4, 12)+.8*noise(H, W, 11, 13)
	line = np.abs(a-[142, 144, 121]).sum(2) > 60
	rub = board & line & (worn > 1.55)
	a[rub] = a[rub]*.3+np.array([128, 129, 108])*.7
	lab = (X >= 360) & (Y < 176)
	a[lab] *= (1-.10*np.clip(worn-1.2, 0, 1.5))[lab][:, None]
	picture("wall.png", np.dstack([a, g]), "RGBA", True)


def wall():
	atlas()
	first = fittings_of_torch()
	second, split = radio()
	fine = read(OUT/"torch.glb") if (OUT/"torch.glb").exists() else None
	for name, m, others in (("board", first, [(fine[0]["POSITION"], fine[1])] if fine else []), ("radio", second, [])):
		w = plaster()
		see = open_to(m.p, m.n, [(m.p, m.t), (w.p, w.t)]+others)
		uv2 = np.column_stack([np.clip(m.e, 0, 1), m.kind])
		cuts = [("board", 0, len(m.p))] if name == "board" else [("charger", 0, split), ("radio", split, len(m.p))]
		for part, lo, hi in cuts:
			t = m.t[(m.t >= lo).all(1) & (m.t < hi).all(1)]-lo
			glb(OUT/(part+".glb"), part, m.p[lo:hi], m.n[lo:hi], t, uv=m.uv[lo:hi], uv2=uv2[lo:hi], color=np.column_stack([m.tone, see])[lo:hi])
	shade_on_wall(OUT/"board_shade.glb", "board_shade", rounded(.092, .262, .003, 3), .013, 0.)
	shade_on_wall(OUT/"charger_shade.glb", "charger_shade", rounded(.078, .118, .006, 5), .012, -.046)


def shade_on_wall(path, name, outline, reach, y):
	"""The soft dark brim where something stands off the plaster."""
	o = np.array(outline)
	o = np.array([a+(b-a)*t for a, b in zip(o, np.roll(o, -1, 0)) for t in np.linspace(0, 1, max(1, int(np.linalg.norm(b-a)/.012)), endpoint=False)])
	d = np.roll(o, -1, 0)-np.roll(o, 1, 0)
	away = np.column_stack([d[:, 1], -d[:, 0]])
	away /= np.linalg.norm(away, axis=1, keepdims=True)
	away *= np.sign((away*o).sum())
	rows, shade = [], []
	for share, dark in ((-.15, .62), (.0, .62), (.22, .36), (.55, .13), (1., 0.)):
		q = o+away*reach*share-[0., .15*reach*max(share, 0)]
		rows.append(np.column_stack([np.full(len(q), WALL+.0006), q[:, 1]+y, -q[:, 0]]))
		shade.append(np.full(len(q), dark))
	m = strip(np.array(rows), np.broadcast_to([1., 0., 0.], (5, len(o), 3)), 1., closed=True)
	glb(path, name, m.p, m.n, m.t, color=np.column_stack([np.zeros((len(m.p), 3)), np.concatenate(shade)]))


if __name__ == "__main__":
	OUT.mkdir(parents=True, exist_ok=True)
	asked = sys.argv[1:] or ["key", "sheet", "torch", "wall"]
	if "torch" in asked: atlas()	# The board needs its cells.
	for name in asked: globals()[name]()
