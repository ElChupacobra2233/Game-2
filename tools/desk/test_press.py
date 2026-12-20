"""Check manifold skin, key contact, nail fit and the relaxed index pose."""
from unittest import TestCase, main
from scipy.ndimage import map_coordinates
import numpy as np
import press


class FingertipStudy(TestCase):
    digits = press.DIGITS

    @classmethod
    def setUpClass(cls):
        press.skin(True)
        cls.palm = press.objects["Grip"]["Palm"][0]
        cls.nails = press.objects["Grip"]["Nail"]

    def test_closed_skin(self):
        points, _, _, _, f = self.palm
        edge = np.sort(np.vstack([f[:, [j,(j+1)%3]] for j in range(3)]), axis=1)
        edges, counts = np.unique(edge, axis=0, return_counts=True)
        np.testing.assert_array_equal(counts, np.full_like(counts,2))
        self.assertEqual(len(points)-len(edges)+len(f),2)

    def test_contact(self):
        v = self.palm[0]*1000.
        self.assertAlmostEqual(v[:,1].min(),0.,delta=.04)
        patch = v[v[:,1]<.5]
        self.assertGreater(len(patch),12)
        self.assertLess(np.linalg.norm(patch.mean(axis=0)),1.45)
        self.assertLess(np.linalg.norm(patch,axis=1).max(),6.6)
        self.assertGreater(v[v[:,0]>22.,1].min(),4.)

    def test_oriented_faces(self):
        for v,n,_,_,f in [self.palm]+self.nails:
            np.testing.assert_allclose(np.linalg.norm(n,axis=1),1.,atol=1e-5)
            area = np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]])
            facing = np.einsum("ij,ij->i",area,n[f].mean(axis=1))
            self.assertGreater(float(facing.min()),0.)

    def test_cuticle_seating(self):
        self.assertEqual(len(self.nails),5)
        for digit,(points,n,_,uv,_) in zip(self.digits,self.nails):
            coords = ((points*1000.-press.g.LOW)/press.g.STEP).T
            signed = map_coordinates(press.g.FIELD,coords,order=1)
            visible = signed[uv[:,1]>=0.]
            self.assertLess(abs(visible).max(),.56)
            self.assertGreater(visible.mean(),.06)
            self.assertLess(signed[uv[:,1]<0.].max(),-.64)
            axis = press.unit(digit[-1,:3]-digit[-2,:3])
            tip = points[uv[:,1]>.91].mean(axis=0)
            bed = points[(uv[:,1]>=0.) & (uv[:,1]<.11)].mean(axis=0)
            self.assertGreater(float((tip-bed)@axis),.005)


if __name__ == "__main__":
    main()
