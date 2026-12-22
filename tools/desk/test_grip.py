"""The two grips on the handsets and the fist, as they are written for the game."""
from unittest import TestCase, main
import numpy as np
from skin_fit import mould
from skin_poses import EYE
from skin_study import Checks, Study


class RedGrip(Checks, TestCase):
	@classmethod
	def setUpClass(cls): cls.hand = Study("red", "grip.glb")

	def test_tapered_terminal_phalanges(self):
		for i in range(4):
			middle, distal = np.diff(self.hand.bones(i), axis=0)
			# The pad reaches 3 mm past the end of the bone.
			self.assertGreater(np.linalg.norm(middle), np.linalg.norm(distal)-3.)
			turn = middle@distal/(np.linalg.norm(middle)*np.linalg.norm(distal))
			self.assertLess(float(turn), .87)
			self.assertLess(self.hand.girth(i, .85, 1), .72*self.hand.girth(i, .3, 0))
		self.assertLess(self.hand.girth(3, .85, 1), .84*self.hand.girth(0, .85, 1))

	def test_facing_in_the_red_grip(self):
		# Operator eye measured in the right hand's frame at the end of the
		# seated 44.5 degree pickup. A nail seen nearly edge-on reads as an
		# extension of the finger in the game.
		for v, n, uv, _ in self.hand.nails[:4]:
			face = (uv[:, 1] >= 0.) & (np.abs(uv[:, 0]) < .86)
			way = EYE-v[face]
			way /= np.linalg.norm(way, axis=1)[:, None]
			self.assertGreater(float((way*n[face]).sum(1).mean()), .19)

	def test_nail_coverage_on_the_held_line(self):
		# The signed area facing the eye, in square millimetres. A plate of a
		# grown hand has 80 to 130, no sliver and no shield.
		for (v, _, uv, f), least in zip(self.hand.nails[:4], (72., 50., 43., 36.), strict=True):
			a, b, c = v[f[(uv[f, 1] >= 0.).all(axis=1)]].transpose(1, 0, 2)
			way = EYE-(a+b+c).mean(axis=0)/3.
			area = .5*np.cross(b-a, c-a).sum(axis=0)@(way/np.linalg.norm(way))
			self.assertGreater(float(area), least)
			self.assertLess(float(area), 130.)

	def test_closes_on_the_casting(self):
		self._closes(mould(1., -2.793))

	def _closes(self, solid):
		d = solid(self.hand.v)
		self.assertGreater(float(d.min()), -.05)
		for i in range(5):
			self.assertGreater(int((d[self.hand.digit == i] < .12).sum()), 40, "Digit %d holds" % i)


class BeigeGrip(RedGrip):
	@classmethod
	def setUpClass(cls): cls.hand = Study("beige", "skin_beige.glb")

	def test_closes_on_the_casting(self):
		self._closes(mould(.785, -2.725))


class Fist(Checks, TestCase):
	@classmethod
	def setUpClass(cls): cls.hand = Study("fist", "skin_fist.glb")


if __name__ == "__main__":
	main()
