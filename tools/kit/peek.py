"""A quick look at a model without the game and without its light, in some ten seconds:

    python tools/kit/peek.py motel 1.7,1.51,-.6 0,.9,-4 /tmp/a.png [--fov=60] [--state=a] [--only=name,name]

Plain colours of the stocks under an even sky and a lamp beside the eye. It shows shapes,
sizes and holes, nothing else. A wall that is seen from its back is red.
"""
import sys
from math import pi
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]


def look(place, eye, to, out, fov=60., state="", size=(960, 540), rays=48, lamp=1.):
    import mitsuba as mi
    mi.set_variant("llvm_ad_rgb")
    with np.load(ROOT/"build/town"/place/"model.npz") as z: m = {k: z[k] for k in z.files}
    states = [str(s) for s in m["states"]]
    keep = np.ones(len(m["t"]), bool) if not state else (m["mask"] >> states.index(state)) & 1 > 0
    p, n, t, stock, table = m["p"], m["n"], m["t"][keep], m["stock"][keep], m["table"]
    scene = {"type": "scene", "integrator": {"type": "path", "max_depth": 4}, "sky": {"type": "constant", "radiance": {"type": "rgb", "value": [.35, .36, .38]}},
             "lamp": {"type": "point", "position": [float(eye[0]+.15), float(eye[1]+.35), float(eye[2])], "intensity": {"type": "rgb", "value": [lamp*2.2, lamp*2.1, lamp*1.9]}},
             "camera": {"type": "perspective", "fov": fov, "fov_axis": "x", "near_clip": .02, "to_world": mi.ScalarTransform4f().look_at(origin=list(map(float, eye)), target=list(map(float, to)), up=[0, 1, 0] if abs(to[1]-eye[1]) < 20*np.hypot(to[0]-eye[0], to[2]-eye[2]) else [0, 0, -1]),
                        "film": {"type": "hdrfilm", "width": size[0], "height": size[1], "rfilter": {"type": "tent"}}, "sampler": {"type": "independent", "sample_count": rays}}}
    for s in np.unique(stock):
        if table[s, :3].sum() <= 0:
            c = [.85, .8, .6]
        else: c = np.clip(table[s, :3], .02, .9).tolist()
        some = t[stock == s]
        use, i = np.unique(some, return_inverse=True)
        mesh = mi.Mesh(f"m{s}", len(use), len(some), has_vertex_normals=True)
        q = mi.traverse(mesh)
        q["vertex_positions"], q["vertex_normals"], q["faces"] = p[use].astype("f4").ravel(), n[use].astype("f4").ravel(), i.astype("u4").ravel()
        q.update()
        path = Path("/dev/shm")/f"peek_{place}_{s}.ply"
        mesh.write_ply(str(path))
        thin = table[s, 3] > 0
        plain = {"type": "diffuse", "reflectance": {"type": "rgb", "value": c}}
        scene[f"m{s}"] = {"type": "ply", "filename": str(path), "bsdf": {"type": "twosided", "a": plain} if thin else {"type": "twosided", "a": plain, "b": {"type": "diffuse", "reflectance": {"type": "rgb", "value": [.8, .03, .02]}}}}
    image = mi.render(mi.load_dict(scene))
    mi.util.write_bitmap(str(out), image)
    for s in np.unique(stock): (Path("/dev/shm")/f"peek_{place}_{s}.ply").unlink(missing_ok=True)


if __name__ == "__main__":
    words = [a for a in sys.argv[1:] if not a.startswith("--")]
    more = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    three = lambda s: [float(v) for v in s.split(",")]
    look(words[0], three(words[1]), three(words[2]), words[3] if len(words) > 3 else "/tmp/peek.png", float(more.get("fov", 60)), more.get("state", ""), rays=int(more.get("rays", 48)), lamp=float(more.get("lamp", 1)))
