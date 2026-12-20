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
