"""Locality and determinism of the pencil-grip contact repair."""
import unittest

import numpy as np
from closed_skin import crossings, repair


class PadContacts(unittest.TestCase):
    def solve(self, field, step):
        orig = field.copy()
        low = np.array([5., -7., -52.])
        self.assertIs(field, repair(field, low, step))
        self.assertFalse(list(crossings(field)))
        self.assertTrue(np.isfinite(field).all())
        self.assertTrue((field <= orig).all())
        first = field.copy()
        np.testing.assert_array_equal(first, repair(field, low, step))
        # Translation of the local hand coordinates may not move the repair.
        np.testing.assert_array_equal(first, repair(orig, low + 12., step))

    def test_pad_tangency_in_each_orientation(self):
        for axis in range(3):
            for reverse in (False, True):
                with self.subTest(axis=axis, reverse=reverse):
                    field = np.full((17, 20, 23), 6., 'f')
                    slab = np.moveaxis(field, axis, 0)
                    slab[5, 7, 9 + int(reverse)] = -.33
                    slab[5, 8, 10 - int(reverse)] = -.12
                    negative = np.argwhere(field < 0.)
                    centers = np.vstack(list(crossings(field)))
                    np.testing.assert_array_equal(centers, negative.mean(axis=0, keepdims=True))
                    old = field.copy()
                    self.solve(field, 1.17)
                    delta = np.argwhere(field != old) - centers
                    self.assertLessEqual(np.abs(delta).max(), 4.)
                    self.assertTrue((slab[5, 7:9, 9:11] < 0.).all())

    def test_no_repair_for_bore_and_well_separated_pads(self):
        x, y, z = np.ogrid[-20:21, -20:21, -20:21]
        axis_dist = np.sqrt(x*x + y*y)
        field = np.maximum(np.abs(x) - 11., np.maximum(3.9-axis_dist, np.abs(z)-8.))
        old = field.copy()
        self.solve(field, 1.)
        np.testing.assert_array_equal(field, old)

    def test_neighbouring_contacts(self):
        field = np.full((12, 12, 12), 2.6, 'f')
        for i in range(7):
            field[2+i, 3+(i%2), 4:7] = -.28
        self.assertGreater(len(np.vstack(list(crossings(field)))), 5)
        self.solve(field, .75)


if __name__ == '__main__':
    unittest.main()
