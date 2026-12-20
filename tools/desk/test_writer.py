"""Closed webs, nail placement and three real support pads on the pencil."""
from unittest import TestCase, main
import numpy as np
from scipy.ndimage import map_coordinates
import writer


class PencilStudy(TestCase):
    @classmethod
    def setUpClass(cls):
        # Omit only the optional Blender occlusion pass. No assets written.
        writer.skin(True)
        writer.g.sleeve()
        writer.stitches()
        writer.wax()
        cls.palm = writer.objects["Grip"]["Palm"][0]
        cls.nails = writer.objects["Grip"]["Nail"]

    def test_closed_skin(self):
        _, _, _, _, faces = self.palm
        edges = np.sort(np.vstack([faces[:, [a,(a+1)%3]] for a in range(3)]), axis=1)
        _, counts = np.unique(edges, axis=0, return_counts=True)
        np.testing.assert_array_equal(counts, np.full_like(counts, 2))

    def test_surface_winding(self):
        for group in ["Grip", "Sleeve", "Pencil"]:
            for key, meshes in writer.objects[group].items():
                for v, n, _, _, f in meshes:
                    np.testing.assert_allclose(np.linalg.norm(n, axis=1), 1., atol=1e-5)
                    area = np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]])
                    facing = np.einsum("ij,ij->i",area,n[f].mean(axis=1))
                    self.assertGreater(float(facing.min()), 0., key)

    def test_nail_plates_are_bedded(self):
        self.assertEqual(len(self.nails), 5)
        for points, _, _, uv, _ in self.nails:
            coords = ((points*1000. - writer.g.LOW)/writer.g.STEP).T
            signed = map_coordinates(writer.g.FIELD, coords, order=1)
            visible = signed[uv[:,1]>=0.]
            self.assertLess(abs(visible).max(), .87)
            self.assertGreater(visible.mean(), .23)
            self.assertLess(signed[uv[:,1]<0.].max(), -.66)

    def test_barrel_clearance_and_grip(self):
        points = self.palm[0]*1000.
        along = points@writer.PENCIL
        radius = np.linalg.norm(points-along[:,None]*writer.PENCIL, axis=1)
        # The rear length must clear the knuckle. The pads compress only at
        # the gripping end. The last two fingers rest on the paper.
        self.assertGreater(float(radius[along>77.].min()), 6.)
        self.assertGreater(float(radius.min()), 3.66)
        for bone in [writer.THUMB, *writer.DIGITS[:2]]:
            close = np.linalg.norm(points-bone[-1,:3], axis=1)<18.
            self.assertGreater(np.count_nonzero(close & (radius<4.5)), 17)
        self.assertGreater(float(points[:,1].min()), .71)
        self.assertLess(float(points[:,1].min()), 2.)


if __name__ == "__main__":
    main()
