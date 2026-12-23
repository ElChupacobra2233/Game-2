"""The grip on the tuning collar: its two contacts, the hub and the flange around them."""
from unittest import TestCase, main
import numpy as np
from skin_poses import AXLE, WHEEL
from skin_study import Checks, Study


class TuningStudy(Checks, TestCase):
	@classmethod
	def setUpClass(cls): cls.hand = Study("pinch", "tuning.glb")

	def test_contact(self):
		# Depth is measured from the face of the hub in mm. A compliant pad can
		# settle fractionally into the valleys of the knurled brass edge.
		x, y, z = (self.hand.skin@WHEEL.T+AXLE).T
		r = np.hypot(x, y)
		# The flange behind the collar lies at -13.8 and reaches out to 44 mm.
		self.assertGreater(float(z[r < 44.].min()), -13.7)
		self.assertGreater(float(np.maximum(r-19.4, z).min()), .3)
		gap = np.maximum(r-24.43, z+2.35)
		for side in [y < 0., y > 0.]:
			self.assertAlmostEqual(float(gap[side].min()), 0., delta=.4)
			self.assertGreater(int(np.sum(gap[side] < .46)), 2)
		for v, *_ in self.hand.nails:
			x, y, z = (v@WHEEL.T+AXLE).T
			r = np.hypot(x, y)
			# Beside the collar or in front of it, a millimetre off the brass.
			self.assertGreater(float(np.maximum(r-24.43, z+2.35).min()), .97)
			self.assertGreater(float(np.maximum(r-19.4, z).min()), .97)
			self.assertGreater(float(z[r < 44.].min(initial=9.)), -13.4)


if __name__ == "__main__":
	main()
