"""Check closed skin, key contact, nail fit and the folded fingers of the index pose."""
from unittest import TestCase, main
import numpy as np
from skin_study import Checks, Study


class FingertipStudy(Checks, TestCase):
	@classmethod
	def setUpClass(cls): cls.hand = Study("point", "press.glb")

	def test_contact(self):
		v = self.hand.skin
		self.assertAlmostEqual(float(v[:, 1].min()), 0., delta=.04)
		patch = v[v[:, 1] < .5]
		self.assertGreater(len(patch), 12)
		self.assertLess(np.linalg.norm(patch.mean(axis=0)), 1.45)
		self.assertLess(np.linalg.norm(patch, axis=1).max(), 6.8)
		self.assertGreater(float(v[v[:, 0] > 22., 1].min()), 4.)

	def test_folded_fingers_miss_the_other_keys(self):
		# A switch goes down 5.7 mm.
		for i in (1, 2, 3, 4): self.assertGreater(float(self.hand.skin_of(i)[:, 1].min()), 8.5)


if __name__ == "__main__":
	main()
