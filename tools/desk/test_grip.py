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

	def _facing(self, i):
		"""How squarely a nail looks at the operator, and its area as he sees it in square
		millimetres. The eye was measured in the right hand's frame at the end of the seated
		44.5 degree pickup."""
		v, n, uv, f = self.hand.nails[i]
		face = (uv[:, 1] >= 0.) & (np.abs(uv[:, 0]) < .86)
		way = EYE-v[face]
		way /= np.linalg.norm(way, axis=1)[:, None]
		a, b, c = v[f[(uv[f, 1] >= 0.).all(axis=1)]].transpose(1, 0, 2)
		eye = EYE-(a+b+c).mean(axis=0)/3.
		return float((way*n[face]).sum(1).mean()), float(.5*np.cross(b-a, c-a).sum(axis=0)@(eye/np.linalg.norm(eye)))

	def test_fingers_go_over_the_far_side(self):
		# Four plates in a row that face the eye belong to a hand lying flat on
		# the set. Round the casting the last joints bend and the plates look away.
		for i in range(4):
			middle, distal = np.diff(self.hand.bones(i), axis=0)
			bend = np.degrees(np.arccos(middle@distal/(np.linalg.norm(middle)*np.linalg.norm(distal))))
			self.assertGreater(float(bend), 30.)
			self.assertLess(float(bend), 50.)
			self.assertLess(self._facing(i)[0], .35)

	def test_thumb_nail_on_the_held_line(self):
		# The thumb lies along the near side with its plate to the operator. The plate
		# of this hand has 100 square millimetres; seen from the chair no sliver may be left.
		facing, area = self._facing(4)
		self.assertGreater(facing, .5)
		self.assertGreater(area, 50.)
		self.assertLess(area, 120.)

	def test_closes_on_the_casting(self):
		self._closes(mould(1., -.45))

	def _closes(self, solid):
		d = solid(self.hand.v)
		self.assertGreater(float(d.min()), -.05)
		for i in range(5):
			self.assertGreater(int((d[self.hand.digit == i] < .12).sum()), 40, "Digit %d holds" % i)


class BeigeGrip(RedGrip):
	@classmethod
	def setUpClass(cls): cls.hand = Study("beige", "skin_beige.glb")

	def test_closes_on_the_casting(self):
		self._closes(mould(.785, -.45))


class Fist(Checks, TestCase):
	@classmethod
	def setUpClass(cls): cls.hand = Study("fist", "skin_fist.glb")


if __name__ == "__main__":
	main()
