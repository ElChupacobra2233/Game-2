"""Finds how the arm is turned in a blow: the two poses of BLOWS in game/town/held/held.gd.

    python tools/things/blow.py knife axe        looks for both, about a minute for each
    python tools/things/blow.py --look axe       shows the way of the blow that stands in held.gd

Hand, sleeve and thing are one stiff piece that turns about the fist. So the edge cannot be led by
the wrist, and what is wanted is written down in WISH: where the head is on the screen when it is
over the shoulder and where when it lands (across and up, 1 is the edge of the picture above), how
far before the eyes, and where the fist is. Then the edge has to go first all the way down, the end
of the sleeve has to stay out of the picture, and the elbow has to stay beside or below the fist.
Everything as the eye sees it: x to the right, y up, z towards her. pack.gd has to have run."""
import re, sys
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
HELD, POSES, WORK = ROOT/"game/town/held/held.gd", ROOT/"game/town/held/poses.gd", ROOT/"tools/things/scene/work.gd"
WIDE = 1/np.tan(np.radians(63)/2)
WISH = dict(
	knife=dict(head=.22, up=(.60, .62), down=(-.34, -.20), deep=.70, fist=((.235, -.14, -.42), (.085, -.205, -.56))),
	axe=dict(head=.27, up=(.95, 1.15), down=(.03, .10), deep=.86, fist=((.245, -.03, -.42), (.115, -.135, -.65)), front=-.62),
)

unit = lambda v: np.asarray(v, float)/np.linalg.norm(v)
smooth = lambda a, b, x: (lambda t: t*t*(3-2*t))(np.clip((x-a)/(b-a), 0, 1))
screen = lambda p: np.array([WIDE*p[0]/max(-p[2], .03)*9/16, WIDE*p[1]/max(-p[2], .03)])


def turn(v):
	a = np.linalg.norm(v)
	if a < 1e-9: return np.eye(3)
	k = v/a
	k = np.array([[0, -k[2], k[1]], [k[2], 0, -k[0]], [-k[1], k[0], 0]])
	return np.eye(3)+np.sin(a)*k+(1-np.cos(a))*k@k


def numbers(text): return [float(a) for a in re.findall(r"-?\d*\.?\d+(?:e-?\d+)?", text)]


def rest(name):
	"""The axes of the thing (head, edge), the place of the fist and the way to the elbow."""
	row = re.search(r'"%s":Transform3D\(((?:Vector3\([^)]*\),?){4})\)' % name, POSES.read_text()).group(1)
	x, _, z, at = [np.array(numbers(a)) for a in re.findall(r"Vector3\(([^)]*)\)", row)]
	elbow = numbers(re.search(r'"%s_elbow":\[([^\]]*)\]' % name, WORK.read_text()).group(1))
	return unit(-x), unit(-z), at, np.array(elbow)


def blow(name):
	"""What stands in held.gd."""
	row = re.search(r'\t"%s":(\{.*?\])\}' % name, HELD.read_text(), re.S).group(1)
	key = lambda k, other: numbers(re.search(r'"%s":([^,\[]*)' % k, row).group(1))[0] if '"%s"' % k in row else other
	poses = [numbers(re.search(r'"%s":\[([^\]]*)\]' % k, row).group(1).replace("Vector3", "")) for k in ("raised", "struck")]
	return key("lasts", .45), key("lands", .46), key("falls", .26), np.array(poses[0]+poses[1])


def way(name, v, lands, falls, steps=18):
	"""Moments of the blow until it lands: time, head on the screen and before the eyes, edge,
	elbow, end of the sleeve on the screen, how far the edge leads, how far the head has gone, fist."""
	head, edge, at, elbow = rest(name)
	out, last = [], None
	for t in np.concatenate([np.linspace(0, lands-falls, 5), np.linspace(lands-falls, lands, steps)[1:]]):
		hit = smooth(0, 1, np.clip((t-lands+falls)/falls, 0, 1)**1.6)
		back = smooth(0, lands-falls, t)*(1-hit)
		r = turn(v[:3]*back+v[6:9]*hit)
		fist = at+v[3:6]*back+v[9:]*hit
		p = fist+r@head*WISH[name]["head"]
		gone = 0. if last is None else np.linalg.norm(p-last)
		leads = 0. if gone < 1e-9 else (p-last)@(r@edge)/gone
		out.append((t, screen(p), -p[2], r@edge, r@unit(elbow), np.abs(screen(fist+r@elbow)).max(), leads, gone, fist))
		last = p
	return out


def cost(v, name, lands, falls):
	q, o = WISH[name], way(name, v, lands, falls)
	up, dn = o[4], o[-1]
	leads, gone = np.array([m[6] for m in o[5:]]), np.array([m[7] for m in o[5:]])
	c = 6*(1-(leads*gone).sum()/gone.sum())
	c += 3*((up[1]-q["up"])**2).sum()+8*((dn[1]-q["down"])**2).sum()+20*(dn[2]-q["deep"])**2
	c += 60*((up[8]-q["fist"][0])**2).sum()+60*((dn[8]-q["fist"][1])**2).sum()
	c += sum(4*max(0, 1.35-m[5])**2 for m in o)
	c += 4*max(0, dn[4][1]-.10)**2+4*max(0, up[4][1]+.35)**2+3*max(0, .35-dn[4][2])**2
	if "front" in q: c += 8*max(0, dn[3][2]-q["front"])**2
	return c+.1*(v[:3]@v[:3]+v[6:9]@v[6:9])


def look(name, v, lands, falls):
	for m in way(name, v, lands, falls)[::2]:
		print("  %.2f  head %5.2f %5.2f, %.2f m  edge %s  elbow %s  sleeve ends at %.2f  edge leads %5.2f"
			% (m[0], *m[1], m[2], m[3].round(2), m[4].round(2), m[5], m[6]))


if __name__ == "__main__":
	from scipy.optimize import minimize
	only = "--look" in sys.argv
	for name in [a for a in sys.argv[1:] if a in WISH] or WISH:
		lasts, lands, falls, v = blow(name)
		if not only:
			best, dice = None, np.random.default_rng(3)
			for i in range(5):
				first = v if i == 0 else np.concatenate([dice.normal(0, a, 3) for a in (.6, .05, .6, .08)])
				r = minimize(cost, first, args=(name, lands, falls), method="Powell", options=dict(maxiter=60, xtol=1e-3, ftol=1e-4))
				if best is None or r.fun < best.fun: best = r
			v = best.x
		print("%s  %.3f" % (name, cost(v, name, lands, falls)))
		print('  "raised":[Vector3(%.3f,%.3f,%.3f),Vector3(%.3f,%.3f,%.3f)],\n  "struck":[Vector3(%.3f,%.3f,%.3f),Vector3(%.3f,%.3f,%.3f)]' % tuple(v))
		look(name, v, lands, falls)
