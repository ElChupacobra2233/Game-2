"""Where the fist meets the plate and the fingertip its keys.

    python skin_contact.py      prints CONTACT for knock.gd, PADS for radio_reach.gd

Reads the written models and bends them the way the shaders do. Run it, and
contact_profile.py for the pencil, whenever skin_build.py has changed a pose.
"""
import re
from pathlib import Path
import numpy as np
import skin_glb
from skin_hand import ramp, unit

DESK = Path(__file__).resolve().parents[2]/"game"/"desk"


def about(axis, angle):
	x, y, z = unit(axis)
	c, s = np.cos(angle), np.sin(angle)
	k = np.array([[0., -z, y], [z, 0., -x], [-y, x, 0.]])
	return np.eye(3)*c+k*s+np.outer((x, y, z), (x, y, z))*(1.-c)


def joints(name, table):
	text = (DESK/"skin_joints.gd").read_text()
	part = text[text.index("const %s" % table):]
	part = part[part.index('"%s"' % name):]
	part = part[:part.index("]")]
	return np.array([[float(c) for c in v.split(",")] for v in re.findall(r"Vector3\(([^)]*)\)", part)])


def points(path):
	s = skin_glb.surfaces(DESK/path)
	p = np.vstack([s[k]["POSITION"] for k in ("Palm", "Nail")]).astype(float)
	share = np.vstack([np.hstack((s[k]["TEXCOORD_2"], s[k]["TEXCOORD_3"])) for k in ("Palm", "Nail")]).astype(float)
	return p, share


def pressed(p, share, flex=0., force=0.):
	"""press.gdshader"""
	pivots, hinges = joints("point", "PIVOTS"), joints("point", "HINGES")
	first = np.round(share[:, 3]) == 0
	a = np.where(first, share[:, 1], 0.)*.173*flex
	c, h = pivots[1], unit(hinges[1])
	q = p-c
	a = a[:, None]
	out = c+q*np.cos(a)+np.cross(h, q)*np.sin(a)+h*(q@h)[:, None]*(1.-np.cos(a))
	squeeze = force*np.where(first, share[:, 2], 0.)*(1.-ramp(0., .009, p[:, 1]))
	out[:, [0, 2]] *= (1.+.075*squeeze)[:, None]
	out[:, 1] -= np.minimum(out[:, 1], .00055)*squeeze
	return out


def fist():
	p, share = points("skin_fist.glb")
	base = about((0, 1, 0), np.pi)@about((0, 0, 1), -.717)@about((1, 0, 0), .627)@about((0, 1, 0), .065)
	q = p@base.T
	i = np.argmax(q[:, 2])
	near = q[:, 2] > q[i, 2]-.0004
	who = np.round(share[:, 3]).astype(int)
	print("Fist: finger %d, shares %s, touches with %d points over %.1f mm" % (who[i], np.round(share[i, :3], 2), near.sum(), 1e3*np.ptp(q[near], axis=0).max()))
	for k in range(5): print("   digit %d stays %.2f mm behind" % (k, 1e3*(q[i, 2]-q[who == k, 2].max())))
	print("const CONTACT := Vector3(%s)" % ",".join("%.9f" % c for c in p[i]))


def keys():
	text = (DESK/"radio_reach.gd").read_text()
	part = text[text.index("const BENDS"):text.index("# Centroids")]
	bends = [[float(c) for c in v.split(",")] for v in re.findall(r"Vector3\(([^)]*)\)", part)]
	p, share = points("press.glb")
	q = pressed(p, share, -2.98, 1.)
	print("const PADS := [")
	for a in bends[:4]:
		base = np.array([[1., 0., 0.], [0., 0., -1.], [0., 1., 0.]])@about((0, 1, 0), a[0])@about((0, 0, 1), a[1])@about((1, 0, 0), a[2])
		w = q@base.T
		low = w[:, 2].min()
		m = w[:, 2] < low+.00030
		c = w[m].mean(0)
		m = (w[:, 2] < low+.00034) & (np.linalg.norm(w-[c[0], c[1], low], axis=1) < .006)
		print("\tVector3(%.6f,%.6f,%.6f),\t# %d points" % (c[0], c[1], low, m.sum()))
	print("\tVector3.ZERO]")


if __name__ == "__main__":
	fist()
	keys()
