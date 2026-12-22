"""Exchange the skin in a .glb and leave sleeve and pencil as they are."""
import json, struct
from pathlib import Path
import numpy as np

KIND = {5120: 'i1', 5121: 'u1', 5122: 'i2', 5123: 'u2', 5125: 'u4', 5126: 'f4'}
WIDTH = dict(SCALAR=1, VEC2=2, VEC3=3, VEC4=4)


def read(path):
	b = Path(path).read_bytes()
	n = struct.unpack('<I', b[12:16])[0]
	return json.loads(b[20:20+n]), b[28+n:]


def fetch(doc, blob, i):
	a = doc["accessors"][i]
	v = doc["bufferViews"][a["bufferView"]]
	w = WIDTH[a["type"]]
	at = v.get("byteOffset", 0)+a.get("byteOffset", 0)
	kind = np.dtype(KIND[a["componentType"]])
	step = v.get("byteStride", kind.itemsize*w)
	raw = np.lib.stride_tricks.as_strided(np.frombuffer(blob, 'u1', offset=at), (a["count"], kind.itemsize*w), (step, 1))
	return raw.copy().view(kind).reshape(a["count"], w), bool(a.get("normalized"))


class Writer:
	def __init__(self):
		self.blob, self.views, self.accessors = b"", [], []

	def add(self, a, index=False, normalized=False):
		a = np.ascontiguousarray(a)
		self.blob += b"\0"*(-len(self.blob) % 4)
		self.views.append({"buffer": 0, "byteOffset": len(self.blob), "byteLength": a.nbytes, "target": 34963 if index else 34962})
		self.blob += a.tobytes()
		kind = next(k for k, v in KIND.items() if np.dtype(v) == a.dtype)
		out = {"bufferView": len(self.views)-1, "componentType": kind, "count": len(a), "type": "SCALAR" if index else {2: "VEC2", 3: "VEC3", 4: "VEC4"}[a.shape[1]]}
		if normalized: out["normalized"] = True
		if not index and a.shape[1] == 3 and a.dtype == np.dtype('f4'):
			out["min"], out["max"] = a.min(0).tolist(), a.max(0).tolist()
		self.accessors.append(out)
		return len(self.accessors)-1


def threads(q):
	"""The worn edges of cuff and sleeve hold several hundred threads, rings of
	four around a line. Three to a ring and fewer rings read the same."""
	worn = q["TEXCOORD_0"][:, 0] < -.5
	if not worn.any(): return q
	from scipy.sparse import coo_matrix
	from scipy.sparse.csgraph import connected_components
	f = q["faces"].astype(np.int64)
	n = len(worn)
	_, piece = connected_components(coo_matrix((np.ones(f.size), (f.ravel(), np.roll(f, 1, 1).ravel())), shape=(n, n)), directed=False)
	first = np.unique(piece[worn], return_index=True)[1]
	at = np.flatnonzero(worn)
	starts = np.sort(at[first])
	ends = np.r_[starts[1:], at[-1]+1]
	if (ends-starts).max() <= 12: return q		# Done before.
	keep = ~worn
	out = {k: [v[keep]] for k, v in q.items() if k != "faces"}
	again = np.cumsum(keep)-1
	whole = keep[f].all(1)
	faces = [again[f[whole]]]
	count = keep.sum()
	turn = np.arange(3)*2.*np.pi/3.
	for a, b in zip(starts, ends):
		rings = (b-a)//4
		rows = np.round(np.linspace(0, rings-1, 4)).astype(int)
		p = q["POSITION"][a:b].reshape(rings, 4, 3)[rows]
		m = p.mean(1, keepdims=True)
		u, v = p[:, :1]-m, p[:, 1:2]-m
		r = u*np.cos(turn)[:, None]+v*np.sin(turn)[:, None]
		out["POSITION"].append((m+1.12*r).reshape(-1, 3).astype('f4'))
		out["NORMAL"].append((r/np.maximum(np.linalg.norm(r, axis=-1, keepdims=True), 1e-12)).reshape(-1, 3).astype('f4'))
		for k in out:
			if k not in ("POSITION", "NORMAL"): out[k].append(np.repeat(q[k][a:b].reshape(rings, 4, -1)[rows][:, :1], 3, axis=1).reshape(12, -1))
		i, j = np.arange(3), (np.arange(3)+1) % 3
		t = np.concatenate([np.concatenate((np.stack((3*k+i, 3*k+3+i, 3*k+j), 1), np.stack((3*k+j, 3*k+3+i, 3*k+3+j), 1))) for k in range(3)])
		c = np.cross(out["POSITION"][-1][t[:, 1]]-out["POSITION"][-1][t[:, 0]], out["POSITION"][-1][t[:, 2]]-out["POSITION"][-1][t[:, 0]])
		if (c*out["NORMAL"][-1][t].sum(1)).sum() < 0.: t = t[:, ::-1]
		faces.append(t+count)
		count += 12
	out = {k: np.concatenate(v) for k, v in out.items()}
	out["faces"] = np.concatenate(faces)
	return out


def exchange(source, target, parts):
	"""parts: {material: dict of attributes and "faces"}. Lengths in metres."""
	doc, blob = read(source)
	w = Writer()
	names = [m["name"] for m in doc["materials"]]
	keep = [n for n in names if n not in ("Palm", "Nail", "Vellus")]
	order = [n for n in parts]+keep
	old = {n: doc["materials"][names.index(n)] for n in names}
	materials = [old.get(n, {"name": n}) for n in order]
	meshes = []
	for node in doc["nodes"]:
		if "mesh" not in node: continue
		mesh = doc["meshes"][node["mesh"]]
		made = []
		if node["name"] == "Grip":
			for name, p in parts.items():
				at = {}
				for key, a in p.items():
					if key == "faces": continue
					small = a.dtype == np.dtype('u1')
					at[key] = w.add(a if small else a.astype('f4'), normalized=small)
				made.append({"attributes": at, "indices": w.add(p["faces"].astype('u4' if p["faces"].max() > 65534 else 'u2').ravel(), index=True), "material": order.index(name), "mode": 4})
		else:
			for q in mesh["primitives"]:
				got = {key: fetch(doc, blob, i) for key, i in q["attributes"].items()}
				old_faces, _ = fetch(doc, blob, q["indices"])
				part = dict({k: v[0] for k, v in got.items()}, faces=old_faces.reshape(-1, 3))
				if node["name"] == "Sleeve": part = threads(part)
				at = {key: w.add(part[key], normalized=got[key][1]) for key in got}
				made.append({"attributes": at, "indices": w.add(part["faces"].astype(old_faces.dtype).ravel(), index=True), "material": order.index(names[q["material"]]), "mode": 4})
		node["mesh"] = len(meshes)
		meshes.append({"name": mesh.get("name", node["name"]), "primitives": made})
	doc.update(meshes=meshes, materials=materials, accessors=w.accessors, bufferViews=w.views, buffers=[{"byteLength": len(w.blob)}])
	text = json.dumps(doc, separators=(',', ':')).encode()
	text += b" "*(-len(text) % 4)
	data = w.blob+b"\0"*(-len(w.blob) % 4)
	Path(target).write_bytes(struct.pack('<4sII', b"glTF", 2, 28+len(text)+len(data))+struct.pack('<I4s', len(text), b"JSON")+text+struct.pack('<I4s', len(data), b"BIN\0")+data)


def surfaces(path, node="Grip"):
	doc, blob = read(path)
	mesh = doc["meshes"][next(n["mesh"] for n in doc["nodes"] if n["name"] == node)]
	out = {}
	for q in mesh["primitives"]:
		s = {k: fetch(doc, blob, i)[0] for k, i in q["attributes"].items()}
		s["faces"] = fetch(doc, blob, q["indices"])[0].reshape(-1, 3)
		out[doc["materials"][q["material"]]["name"]] = s
	return out
