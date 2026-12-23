"""Flat faces for the ear and mouth pieces of both receivers.

slim.py welds the rim of a lid to its face, so the light on the face leaned
towards the rim, triangle by triangle. Nobody saw that while the caps lay on the
hook. The operator looks straight into them as soon as a receiver is up. This
gives every lid its own points and one normal. Run it after props.py.
"""
import json, struct, sys
from pathlib import Path
import numpy as np

MODEL = Path(__file__).resolve().parents[2]/"game"/"desk"/"console.glb"
TYPES = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "<u1"}
PARTS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
# How each lies on its set, and from what height on its caps are flat. The outer
# step of the smaller casting has too few corners left: straight light would show
# them, and the soft light that slim.py leaves there does not.
SETS = {"RedSet": (-.632, -.0288), "BeigeSet": (.851, -.0300)}
LEAN = .262		# Of the caps towards each other.


def load(path):
	raw = path.read_bytes()
	size = struct.unpack("<I", raw[12:16])[0]
	return json.loads(raw[20:20+size]), bytearray(raw[28+size:])


def save(path, doc, data):
	data += b"\0"*(-len(data) % 4)
	doc["buffers"][0]["byteLength"] = len(data)
	head = json.dumps(doc, separators=(",", ":")).encode()
	head += b" "*(-len(head) % 4)
	path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28+len(head)+len(data))+struct.pack("<I4s", len(head), b"JSON")+head+struct.pack("<I4s", len(data), b"BIN\0")+bytes(data))


def read(doc, data, i):
	a = doc["accessors"][i]
	view = doc["bufferViews"][a["bufferView"]]
	n = PARTS[a["type"]]
	assert "byteStride" not in view
	return np.frombuffer(bytes(data), TYPES[a["componentType"]], a["count"]*n, view.get("byteOffset", 0)+a.get("byteOffset", 0)).reshape(-1, n).copy()


def write(doc, data, i, values):
	a = doc["accessors"][i]
	data += b"\0"*(-len(data) % 4)
	view = dict(doc["bufferViews"][a["bufferView"]], byteOffset=len(data), byteLength=values.nbytes)
	data += values.tobytes()
	doc["bufferViews"].append(view)
	a.update(bufferView=len(doc["bufferViews"])-1, byteOffset=0, count=len(values))
	if "min" in a: a.update(min=values.min(0).tolist(), max=values.max(0).tolist())


def turn(angle, axis):
	c, s = np.cos(angle), np.sin(angle)
	return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]] if axis == "y" else [[c, -s, 0], [s, c, 0], [0, 0, 1]])


def flatten(path=MODEL):
	doc, data = load(path)
	changed = 0
	for node in doc["nodes"]:
		if node.get("name") not in SETS: continue
		part = doc["meshes"][node["mesh"]]["primitives"][0]
		at = part["attributes"]
		points = {k: read(doc, data, v) for k, v in at.items()}
		faces = read(doc, data, part["indices"]).reshape(-1, 3).astype(np.int64)
		yaw, height = SETS[node["name"]]
		yaw = turn(yaw, "y")
		for side in (-1, 1):
			tilt = turn(-side*LEAN, "z")
			here = (points["POSITION"]@yaw-np.array([side*.094, -.020, 0.]))@tilt
			corner = here[faces]
			face = np.cross(corner[:, 1]-corner[:, 0], corner[:, 2]-corner[:, 0])
			lid = face[:, 1] < -np.cos(np.radians(1.))*np.linalg.norm(face, axis=1)
			lid &= (corner[..., 1].max(1) < height) & (np.hypot(corner[..., 0], corner[..., 2]).max(1) < .036)
			if not lid.any(): continue
			old, new = np.unique(faces[lid], return_inverse=True)
			start = len(points["POSITION"])
			for k in points: points[k] = np.vstack((points[k], points[k][old]))
			points["NORMAL"][start:] = (np.array([0., -1., 0.])@tilt.T@yaw.T).astype("f4")
			faces[lid] = start+new.reshape(-1, 3)
			changed += len(old)
		used, faces = np.unique(faces, return_inverse=True)
		for k, v in at.items(): write(doc, data, v, points[k][used])
		index = doc["accessors"][part["indices"]]
		if len(used) > 65535: index["componentType"] = 5125
		write(doc, data, part["indices"], faces.reshape(-1, 1).astype(TYPES[index["componentType"]]))
	save(path, *packed(doc, data))
	print("caps.py: %d points of the lids stand straight" % changed)


def packed(doc, data):
	"""Leaves out what nothing refers to any more."""
	used = sorted({a["bufferView"] for a in doc["accessors"] if "bufferView" in a} | {i["bufferView"] for i in doc.get("images", []) if "bufferView" in i})
	fresh, views, place = bytearray(), [], {}
	for i in used:
		view = doc["bufferViews"][i]
		start = view.get("byteOffset", 0)
		fresh += b"\0"*(-len(fresh) % 4)
		place[i] = len(views)
		views.append(dict(view, byteOffset=len(fresh)))
		fresh += data[start:start+view["byteLength"]]
	for thing in doc["accessors"]+doc.get("images", []):
		if "bufferView" in thing: thing["bufferView"] = place[thing["bufferView"]]
	doc["bufferViews"] = views
	return doc, fresh


if __name__ == "__main__":
	flatten(Path(sys.argv[1]) if len(sys.argv) > 1 else MODEL)
