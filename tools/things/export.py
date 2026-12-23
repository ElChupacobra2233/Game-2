"""Write the things as .glb: python tools/things/export.py names    One surface, COLOR_0.r what a
point sees past the hand, .g what it is made of: 0 its sheets, 1 rubber, 2 the mirror."""
import json, struct, sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parents[1]/"desk"))	# The operator's hand is made there.
from skin_glb import Writer
from skin_lean import tangents

ROOT = Path(__file__).resolve().parents[2]


def write(name, target):
	m = np.load(ROOT/"build"/"things"/(name+".npz"))
	seen = ROOT/"build"/"things"/(name+"_seen.npz")
	see = np.load(seen)["see"] if seen.exists() else np.ones(len(m["p"]))
	p, n, uv, f = m["p"], m["n"], m["uv"], m["f"]
	t = tangents(p, n, uv*[1., -1.], f)
	c = np.column_stack((np.uint8(np.clip(see*255., 0, 255)), np.uint8(np.round(m["kind"]*.25*255.)), np.zeros(len(p), np.uint8), np.full(len(p), 255, np.uint8)))
	w = Writer()
	at = {"POSITION": w.add((p*.001).astype("f4")), "NORMAL": w.add(n.astype("f4")), "TANGENT": w.add(t.astype("f4")), "TEXCOORD_0": w.add(uv.astype("f4")), "COLOR_0": w.add(c, normalized=True)}
	doc = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"name": "Thing", "mesh": 0}], "materials": [{"name": "Thing"}],
		"meshes": [{"name": name, "primitives": [{"attributes": at, "indices": w.add(f.astype("u4").ravel(), index=True), "material": 0, "mode": 4}]}],
		"accessors": w.accessors, "bufferViews": w.views, "buffers": [{"byteLength": len(w.blob)}]}
	text = json.dumps(doc, separators=(",", ":")).encode()
	text += b" "*(-len(text) % 4)
	data = w.blob+b"\0"*(-len(w.blob) % 4)
	Path(target).write_bytes(struct.pack("<4sII", b"glTF", 2, 28+len(text)+len(data))+struct.pack("<I4s", len(text), b"JSON")+text+struct.pack("<I4s", len(data), b"BIN\0")+data)
	print(name, len(p), "points, open %.2f to %.2f" % (see.min(), see.max()))


if __name__ == "__main__":
	for name in sys.argv[1:]: write(name, ROOT/"build"/"things"/(name+".glb"))
