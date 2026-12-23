"""The shade of the hand on the brass at the entry, held against rays.

Repeats hand_cover() of game/desk/hand_shade.gdshaderinc for the fist where
knock.gd plants it, and counts rays from the disc that meet a finger.
"""
import re
import unittest
from pathlib import Path

import numpy as np

from skin_hand import DIGITS, SCALE

DESK = Path(__file__).parents[2]/"game/desk"


def points(text):
	return np.array([[float(x) for x in m.split(",")] for m in re.findall(r"Vector3\(([^)]*)\)", text)])


def digits(pose):
	source = (DESK/"skin_joints.gd").read_text()
	pivots, tips = (points((t := source[source.index('"%s"' % pose, source.index("const "+name)):])[:t.index("]")])
		for name in ["PIVOTS", "TIPS"])
	return np.concatenate([np.r_[pivots[i*3:i*3+3], tips[i:i+1]] for i in range(5)])


def rods(pose):
	d = digits(pose)
	for i in range(15):
		yield d[i//3*4+i%3], d[i//3*4+i%3+1], .0101-.0013*(i % 3)+(.0019 if i > 11 else 0.)
	yield d[0], d[12], .0135


def cover(p, n, hand):
	open_ = 1.
	for a, b, wide in hand:
		size = np.linalg.norm(b-a)
		along = (b-a)/size
		l = np.array([0., size])+(a-p)@along
		up = a-p-along*l[0]
		off = max(np.linalg.norm(up), 1e-6)
		h = max(off, wide*.7)
		part = n@up/off*(l/(h*h+l*l)+np.arctan(l/h)/h)-n@along*h/(h*h+l*l)
		open_ *= 1.-np.clip(wide/np.pi*(part[1]-part[0]), 0., 1.)
	return open_


def rays(p, n, hand, count=8000):
	u = np.random.default_rng(1997).random((count, 2))
	turn, low = 2*np.pi*u[:, 0], np.sqrt(u[:, 1])
	x = np.cross(n, [.3, .9, .2])
	x /= np.linalg.norm(x)
	d = np.outer(low*np.cos(turn), x)+np.outer(low*np.sin(turn), np.cross(n, x))+np.outer(np.sqrt(1.-u[:, 1]), n)
	hit = np.zeros(count, bool)
	for a, b, wide in hand:
		q, s = p-a, b-a
		long, slant, back, rest = s@s, d@s, d@q, s@q
		at = np.clip((rest-slant*back)/np.maximum(long-slant*slant, 1e-12), 0., 1.)
		far = np.maximum(slant*at-back, 0.)
		at = np.clip((rest+far*slant)/long, 0., 1.)
		far = np.maximum(slant*at-back, 0.)
		hit |= np.linalg.norm(q+d*far[:, None]-np.outer(at, s), axis=1) < wide
	return 1.-hit.mean()


def spin(axis, a):
	i, j = (axis+1) % 3, (axis+2) % 3
	m = np.eye(3)
	m[i, i] = m[j, j] = np.cos(a)
	m[i, j], m[j, i] = -np.sin(a), np.sin(a)
	return m


class HandShade(unittest.TestCase):
	def test_cover_of_the_fist(self):
		source = (DESK/"knock.gd").read_text()
		contact = points(re.search(r"CONTACT := Vector3\([^)]*\)", source).group())[0]
		self.assertIn("Basis(Vector3.BACK,-.717-.19*distance)*Basis(Vector3.RIGHT,.627+.24*distance)*Basis(Vector3.UP,.065)", source)
		turn = spin(1, np.pi)@spin(2, -.717)@spin(0, .627)@spin(1, .065)
		hand = list(rods("fist"))
		n = turn.T@[0., 0., -1.]
		seen = []
		for right in range(-60, 61, 20):
			for up in range(-60, 61, 20):
				if right*right+up*up > 71**2: continue
				p = turn.T@[.015-right*.001, .010+up*.001, -.00041]+contact
				seen.append((cover(p, n, hand), rays(p, n, hand)))
		seen = np.array(seen)
		self.assertLess(np.abs(seen[:, 0]-seen[:, 1]).max(), .12)
		self.assertLess(np.abs(seen[:, 0]-seen[:, 1]).mean(), .05)
		# Under the knuckles more than half of the room is gone, at the rim little.
		self.assertLess(seen[:, 0].min(), .5)
		self.assertGreater(seen[:, 0].max(), .85)

	def test_rods_end_where_the_skin_does(self):
		for pose in ["red", "beige", "pinch", "fist"]:
			hand = list(rods(pose))
			for i, d in enumerate(DIGITS):
				a, b, wide = hand[i*3+2]
				self.assertAlmostEqual(np.linalg.norm(b-a)+wide, (d.length-d.joints[2])*.001*SCALE, delta=.0012, msg=pose+" "+d.name)


if __name__ == "__main__":
	unittest.main()
