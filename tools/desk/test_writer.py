"""Closed webs, nail placement and three real support pads on the pencil."""
from unittest import TestCase, main
import numpy as np
import skin_glb
from skin_poses import BARREL, FACING, PENCIL, RISE, SIDE
from skin_study import DESK, Checks, Study


class PencilStudy(Checks, TestCase):
	beside = (1,)

	@classmethod
	def setUpClass(cls):
		# The rig in the game enlarges the pencil and its hand by 1.174.
		cls.hand = Study("pencil", "pencil/writing.glb", 1174.)
		cls.along = cls.hand.skin@PENCIL
		cls.off = cls.hand.skin-cls.along[:, None]*PENCIL
		cls.radius = np.linalg.norm(cls.off, axis=1)

	def test_surface_winding(self):
		for node in ["Sleeve", "Pencil"]:
			for key, part in skin_glb.surfaces(DESK/"pencil"/"writing.glb", node).items():
				v, n, f = part["POSITION"].astype(float), part["NORMAL"].astype(float), part["faces"].astype(int)
				np.testing.assert_allclose(np.linalg.norm(n, axis=1), 1., atol=1e-5)
				area = np.cross(v[f[:, 1]]-v[f[:, 0]], v[f[:, 2]]-v[f[:, 0]])
				self.assertGreater(float((area*n[f].mean(axis=1)).sum(1).min()), 0., key)

	def test_the_thumbnail_faces_the_operator(self):
		# From above the desk only the nail of the opposed thumb is seen in full.
		facing = [float(n[uv[:, 1] >= 0.].mean(axis=0)@FACING) for _, n, uv, _ in self.hand.nails]
		self.assertGreater(facing[4], .60)
		for other in facing[:4]: self.assertLess(other, .15)

	def test_fingertips_are_distinct(self):
		# The curled fingers have separate ends under the first.
		tips = np.array([self.hand.bones(i)[2] for i in (1, 2, 3)])
		for tip in tips: self.assertGreater(int((np.linalg.norm(self.hand.skin-tip, axis=1) < 7.*1.174).sum()), 20)
		between = self.hand.height((tips[1:]+tips[:-1])*.5)
		self.assertGreater(float(between[0]), 0.)
		# The last two lie side by side and touch.
		self.assertGreater(float(between[1]), -1.2)

	def test_barrel_clearance_and_grip(self):
		# Thumb and forefinger grasp the sharpened end over the side of the
		# second finger, each with a pad pressed flat.
		for i in (0, 1, 4):
			p = self.hand.skin_of(i)
			along = p@PENCIL
			radius = np.linalg.norm(p-along[:, None]*PENCIL, axis=1)
			held = radius < BARREL+.12
			self.assertGreater(int(held.sum()), 17, "Digit %d holds" % i)
			self.assertGreater(float(along[held & (along < 72.)].min()), 24.)
		self.assertGreater(float(self.radius.min()), BARREL-.09)
		# The rear settles in the web of the thumb, and nothing lies over it.
		web = (self.along > 78.) & (self.along < 122.) & (self.radius < BARREL+.5)
		self.assertGreater(int(web.sum()), 6)
		over = (self.along > 60.) & (self.along < 157.) & (np.abs(self.off@SIDE) < BARREL) & (self.off@RISE > 0.)
		self.assertEqual(int(over.sum()), 0)
		self.assertGreater(float(self.radius[self.along > 141.].min()), 7.)

	def test_the_heel_carries_the_hand(self):
		y = self.hand.skin[:, 1]
		self.assertGreater(float(y.min()), .83)
		self.assertLess(float(y.min()), 2.35)
		self.assertLess(float(y[self.hand.skin[:, 0] > 111.].min()), 1.3)
		# The tips float, or every fold of the paper would lift the wrist.
		near = self.hand.skin[:, 0] < 84.
		self.assertGreater(float(y[near].min()), 1.8)
		self.assertLess(float(y[near].min()), 4.5)


if __name__ == "__main__":
	main()
