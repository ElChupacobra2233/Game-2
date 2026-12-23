"""Check closed skin, key contact, nail fit and the folded fingers of the index pose."""
from unittest import TestCase, main
import numpy as np
from skin_fit import pad
from skin_pose import Pose, Skin
from skin_poses import RADIO, load
from skin_study import Checks, Study


class FingertipStudy(Checks, TestCase):
	@classmethod
	def setUpClass(cls): cls.hand = Study("point", "press.glb")

	def test_contact(self):
		# The hand is turned at every switch of the radio, so the others may hang lower than
		# this finger here. radio_reach_test.gd measures them where they are in the room.
		v = self.hand.skin_of(0)
		self.assertAlmostEqual(float(v[:, 1].min()), 0., delta=.04)
		patch = v[v[:, 1] < .5]
		self.assertGreater(len(patch), 12)
		self.assertLess(np.linalg.norm(patch.mean(axis=0)), 4.)	# PADS in radio_reach.gd has the place to a tenth.
		self.assertLess(np.linalg.norm(patch, axis=1).max(), 8.)
		self.assertGreater(float(v[v[:, 0] > 22., 1].min()), 4.)

	def test_folded_fingers_stay_behind_the_pressed_key(self):
		# Seen along each of the four switches, with the finger as straight as it presses.
		q = load("point")
		straight = q.fingers.copy()
		straight[0, 3] -= 29.5
		tip = Skin(np.array([pad(0, t, a) for t in (.45, .6, .75, .9, 1.02) for a in (150., 180., 210.)])).bend(Pose(straight, q.thumb, q.cup, q.basis, q.origin))
		for up in RADIO:
			for i in (1, 2, 3, 4): self.assertGreater(float((self.hand.skin_of(i)@up).min()-(tip@up).min()), 3.)


if __name__ == "__main__":
	main()
