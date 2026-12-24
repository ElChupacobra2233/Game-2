"""The hands on the things that are carried, held against the approved grip on the red handset."""
import json, sys
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree
sys.path.insert(0, str(Path(__file__).resolve().parents[1]/"desk"))	# The operator's hand is made there.
import hold, skin_build
from skin_lean import nearest
from skin_model import rest
from skin_pose import normals

ROOT = Path(__file__).resolve().parents[2]


def lengths(pivots, tips):
	out = []
	for i in range(5):
		q = np.vstack((pivots[i*3:i*3+3], tips[i:i+1]))
		out.append(np.linalg.norm(np.diff(q, axis=0), axis=1).sum()*1000.)
	return np.array(out)


def folded(q, who, s):
	"""How many points of the thumb lie on the fingers, and how deep it is in them."""
	p, n = q["p"], normals(q["p"], q["f"])
	fingers, thumb = np.flatnonzero((who < 4) & (s > 12.)), np.flatnonzero((who == 4) & (s > 26.))
	d, at = cKDTree(p[fingers]).query(p[thumb])
	at = fingers[at]
	out = np.where(d < 3., ((p[thumb]-p[at])*n[at]).sum(1), d)
	return int((out < .4).sum()), out.min()


def main(names):
	p = rest()["p"].astype(float)
	who, s, _, _ = nearest(p)
	j = skin_build.joints("red")
	red = lengths(np.array(j[0]), np.array(j[2]))
	print("red      digits, joints to tips, in mm:", red.round(1))
	good = True
	for name in names:
		k = json.loads((ROOT/"build"/"things"/(name+".json")).read_text())
		mine = lengths(np.array(k["pivots"]), np.array(k["tips"]))
		q = np.load(ROOT/"build"/"skin"/(name+".npz"))
		d = hold.SOLIDS[name](q["p"])
		touch = [int(((d < .12) & (who == i) & (s > 0.)).sum()) for i in range(5)]
		# A hand that is closed round a rod carries it on its heel and on the roots of the
		# fingers. Between them the palm is hollow, and nobody can look in there.
		palm = [float(d[(s <= 0.) & (np.abs(q["p"][:, 0]-x) < 5.)].min()) for x in range(-35, 45, 10)]
		knuckles = np.array(k["pivots"]).reshape(5, 3, 3)[:4, 0]*1000.
		chord = knuckles[3]-knuckles[0]
		arc = [float(np.linalg.norm(np.cross(a-knuckles[0], chord))/np.linalg.norm(chord)) for a in knuckles[1:3]]
		print("%-6s digits %s, longest difference %.1f / deepest skin %.2f, nails %.2f mm" % (name, mine.round(1), np.abs(mine-red).max(), d.min(), hold.SOLIDS[name](q["nail_p"]).min()))
		print("       points on the shaft: fingers %s thumb %d / heel off the shaft %.2f, hollow of the palm up to %.1f mm / knuckles off their chord %.1f %.1f mm" % (touch[:4], touch[4], min(palm), max(palm), arc[0], arc[1]))
		on, deep = folded(q, who, s)
		print("       thumb on the fingers: %d points, %.2f mm" % (on, deep))
		good &= np.abs(mine-red).max() < 2. and d.min() > -.15 and min(touch[:4]) > 40 and max(touch[4], on) > 40 and deep > -1.2 and min(palm) < .1 and max(palm) < 9.
		if name == "torch":
			low, high, deep = hold.held_where(q["p"], hold.fitted(name))
			print("       on the barrel from %.0f to %.0f mm, deepest %.2f mm in its real outline" % (low, high, deep))
			good &= deep > -.25
	print("all well" if good else "NOT well")
	return good


if __name__ == "__main__": sys.exit(0 if main(sys.argv[1:] or ["torch", "bar"]) else 1)
