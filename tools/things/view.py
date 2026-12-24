"""The pose as the eye has it, grey light, without the game:

    python tools/things/view.py out.png '{"show":["torch","hook"]}' ['{...}' ...]

Settings are those of START in scene/work.gd: NAME_at (middle of the thing), NAME_head or
NAME_to (where it points), NAME_elbow (from the wrist towards the elbow), NAME_roll, NAME_over,
NAME_slide, NAME_spin (how the thing lies in the fist, see lies() in hold.py), fov,
"size":[960,540], "hands":{"hook":"bar"} (whose fingers), "left":["torch"]."""
import json, sys
from pathlib import Path
sys.dont_write_bytecode = True
sys.path[:0] = [str(Path(__file__).resolve().parent), str(Path(__file__).resolve().parents[1]/"desk")]
import numpy as np
from PIL import Image
from hold import ROOT, placed, start
from skin_hand import unit
from skin_pose import normals
HOME = str(ROOT)+"/"
START = start()


def tube(a, b, r0, r1, n=28, m=12):
	z = unit(b-a); u = unit(np.cross(z, [.3, 1., .2])); w = np.cross(z, u)
	t = np.linspace(0, 2*np.pi, n, endpoint=False)
	p = np.array([a+(b-a)*k+(r0+(r1-r0)*k)*(np.cos(t)[:, None]*u+np.sin(t)[:, None]*w) for k in np.linspace(0, 1, m)]).reshape(-1, 3)
	f = [(i*n+j, i*n+(j+1) % n, i*n+n+j) for i in range(m-1) for j in range(n)]+[(i*n+(j+1) % n, i*n+n+(j+1) % n, i*n+n+j) for i in range(m-1) for j in range(n)]
	return p, np.array(f)


def picture(s):
	w, h = s.get("size", [960, 540])
	parts = []
	for k in s["show"]:
		side = -1. if k in s.get("left", ["torch"]) else 1.
		own, (b, o) = placed(s, k, side)
		whose = s.get("hands", {}).get(k, "bar" if k == "hook" else k)
		hand = np.load(HOME+"build/skin/%s.npz" % whose)
		info = json.load(open(HOME+"build/things/%s.json" % whose))
		put = lambda p, b=b, o=o: p*.001@b.T+o
		flip = (lambda f: f[:, ::-1]) if side < 0 else (lambda f: f)
		thing = np.load(HOME+"build/things/%s.npz" % k)
		parts += [(put(hand["p"]), flip(hand["f"]), np.array([.80, .58, .46])), (put(hand["nail_p"]), flip(hand["nail_f"]), np.array([.95, .72, .66])), (put(thing["p"], *own), flip(thing["f"]), np.array([.16, .17, .19]))]
		cuff = np.array(info["cuff"])*1000.
		wrist = put(cuff[None])[0]
		to = unit(np.array(s[k+"_elbow"], float))
		turned = np.degrees(np.arccos(np.clip((b@np.array(info["sleeve"][2]))@to, -1, 1)))
		p, f = tube(wrist+to*.012, wrist+to*.33, .036, .050)
		parts.append((p, f, np.array([.30, .33, .42])))
		print(k, "wrist turned %.0f" % turned, "wrist at", np.round(wrist, 2))
	d = np.tan(np.radians(s["fov"]/2))
	from embreex import rtcore_scene as scene
	from embreex.mesh_construction import TriangleMesh
	e = scene.EmbreeScene()
	for p, f, c in parts: TriangleMesh(e, np.asarray(p*1000., 'f')[f])
	px, py = np.meshgrid(((np.arange(w)+.5)/w*2-1)*d*w/h, (1-(np.arange(h)+.5)/h*2)*d)
	way = unit(np.stack((px, py, -np.ones_like(px)), -1)).reshape(-1, 3)
	r = e.run(np.zeros_like(way).astype('f')+way.astype('f')*20., way.astype('f'), output=1)
	hit = r['primID'] >= 0
	nl, base = np.zeros_like(way), np.zeros_like(way)
	for g, (p, f, c) in enumerate(parts):
		m = hit & (r['geomID'] == g)
		if not m.any(): continue
		t = f[r['primID'][m]]
		n = normals(p, f)
		u, v = r['u'][m][:, None], r['v'][m][:, None]
		nn = unit(n[t[:, 0]]*(1-u-v)+n[t[:, 1]]*u+n[t[:, 2]]*v)
		nl[m] = np.where((nn*way[m]).sum(1, keepdims=True) > 0, -nn, nn)
		base[m] = c
	key, side = unit(np.array([-.35, .8, .45])), unit(np.array([.3, .3, -.8]))
	pos = way*(r['tfar'][:, None]*hit[:, None]+20.)
	rng = np.random.default_rng(3)
	at_ = np.flatnonzero(hit)
	ao = np.zeros(len(way))
	for _ in range(16):
		q = unit(nl[at_]+unit(rng.normal(size=(len(at_), 3)))*.999)
		ao[at_] += np.clip(e.run((pos[at_]+nl[at_]*.4).astype('f'), q.astype('f'), query='DISTANCE')/70., 0, 1)/16
	lit = .75*np.clip(nl@key, 0, 1)+.25*np.clip(nl@side, 0, 1)+.12
	out = np.full(way.shape, .03)
	out[hit] = (base*(lit*(.3+.7*ao))[:, None])[hit]
	return Image.fromarray(np.uint8(255*np.clip(out, 0, 1)**(1/2.2)).reshape(h, w, 3))


if __name__ == "__main__":
	shots = [picture({**START, "size": [960, 540], **json.loads(a)}) for a in sys.argv[2:] or ['{"show":["torch","hook"]}']]
	cols = 2 if len(shots) > 1 else 1
	w, h = max(a.width for a in shots), max(a.height for a in shots)
	sheet = Image.new("RGB", (w*cols, h*((len(shots)+cols-1)//cols)))
	for i, a in enumerate(shots): sheet.paste(a, (i % cols*w, i//cols*h))
	sheet.save(sys.argv[1])
