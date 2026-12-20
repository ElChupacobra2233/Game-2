"""Offline QA for the procedural grip before Godot generates lower detail meshes."""
import shutil
from unittest import TestCase, main, skipUnless

import numpy as np
from scipy.ndimage import map_coordinates

import grip


@skipUnless(shutil.which("blender"), "Requires Blender on PATH")
class GripStudy(TestCase):
    @classmethod
    def setUpClass(cls):
        grip.palm()
        cls.palm = grip.objects["Grip"]["Palm"][0]
        cls.nails = grip.objects["Grip"]["Nail"]

    def test_webs_are_closed(self):
        _, _, _, _, f = self.palm
        edges = np.sort(np.vstack((f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]])), axis=1)
        _, counts = np.unique(edges, axis=0, return_counts=True)
        np.testing.assert_array_equal(counts, np.full_like(counts, 2))

    def test_surface_orientation(self):
        for v, n, _, _, f in [self.palm, *self.nails]:
            np.testing.assert_allclose(np.linalg.norm(n, axis=1), 1., atol=1e-5)
            cross = np.cross(v[f[:, 1]]-v[f[:, 0]], v[f[:, 2]]-v[f[:, 0]])
            area = np.einsum("ij,ij->i", cross, n[f].mean(axis=1))
            self.assertGreater(float(area.min()), 0.)

    def test_tapered_terminal_phalanges(self):
        for digit in grip.STEMS:
            # The radius narrows beyond the joint, with distinct changes
            # in direction at the intermediate and distal phalanges.
            self.assertLess(digit[-1, 3], .72*digit[5, 3])
            proximal, middle, distal = np.diff(digit[[2,5,8,10], :3], axis=0)
            self.assertGreater(np.linalg.norm(proximal), np.linalg.norm(middle))
            self.assertGreater(np.linalg.norm(middle), np.linalg.norm(distal))
            turn = middle@distal/(np.linalg.norm(middle)*np.linalg.norm(distal))
            self.assertLess(float(turn), .81)
        self.assertLess(grip.STEMS[-1][-1, 3], .84*grip.STEMS[0][-1, 3])

    def test_facing_in_the_red_grip(self):
        # Operator eye measured in the right hand's frame at the end
        # of the seated 44.5° pickup. Use just the plate, excluding the
        # narrow return buried beneath the cuticle. A nearly edge-on
        # nail reads as an extension of the cylindrical finger in game.
        eye = np.array([-.03785, -.18754, -.50653])
        for vertices, normals, _, uv, _ in self.nails[1:]:
            face = (uv[:,1] >= .0) & (np.abs(uv[:,0]) < .86)
            direction = eye-vertices[face]
            direction /= np.linalg.norm(direction,axis=1)[:,None]
            cosine = np.einsum("ij,ij->i", direction, normals[face])
            self.assertGreater(float(cosine.mean()), .19)

    def test_nail_coverage_on_the_held_line(self):
        # Measure the signed area facing the eye, in square millimetres.
        # Exclude the cuticle return, whose far side points into the pad.
        # This guards a thin sliver that could still pass the normal check.
        eye = np.array([-37.85, -187.54, -506.53])
        for (v, _, _, uv, f), minimum in zip(self.nails[1:], (72., 50., 43., 36.), strict=True):
            plate = f[(uv[f, 1] >= 0.).all(axis=1)]
            points = v[plate] * 1000.
            a, b, c = points.transpose(1, 0, 2)
            normal = .5 * np.cross(b - a, c - a)
            to_eye = eye - points.mean(axis=(0, 1))
            area = normal.sum(axis=0) @ (to_eye / np.linalg.norm(to_eye))
            self.assertGreater(float(area), minimum)
            self.assertLess(float(area), 103.)

    def test_nails_follow_each_pad(self):
        self.assertEqual(len(self.nails), 5)
        for v, _, _, uv, _ in self.nails:
            ijk = ((v*1000 - grip.LOW)/grip.STEP).T
            # Millimetres above or below the deformed finger surface. A
            # negative value embeds the edge underneath the cuticle.
            gap = map_coordinates(grip.FIELD, ijk, order=1)
            self.assertLess(float(np.max(np.abs(gap[uv[:, 1] >= 0.]))), .48)
            self.assertLess(float(gap[uv[:, 1] < 0.].max()), -.48)
            self.assertLess(float(gap[uv[:, 1] == 0.].mean()), 0.)
            self.assertGreater(float(gap[uv[:, 0] == 0.].mean()), .17)


if __name__ == "__main__":
    main()
