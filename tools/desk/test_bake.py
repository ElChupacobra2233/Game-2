"""Run the real Blender occlusion pass on a triangle and test cache recovery."""
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest import TestCase, main, skipUnless
from unittest.mock import patch
import shutil

import numpy as np

import aging


@skipUnless(shutil.which("blender"), "Requires Blender on PATH")
class BakeCacheTest(TestCase):
    def test_recovery(self):
        vertices = np.array([[0., 0., 0.], [0., .05, 0.], [.05, 0., 0.]])
        normals = np.tile([0., 0., 1.], (3, 1))
        faces = np.array([[0, 1, 2]], dtype=np.uint32)

        with TemporaryDirectory() as folder, patch.object(aging, "ROOT", Path(folder)):
            expected = aging.occlusion(vertices, normals, faces)
            np.testing.assert_allclose(expected, np.zeros(3))
            with patch.object(aging.subprocess, "run", side_effect=AssertionError("Cache miss")):
                np.testing.assert_equal(aging.occlusion(vertices, normals, faces), expected)

            target = next(Path(folder).rglob("*.npy"))
            target.write_bytes(b"truncated")
            np.testing.assert_equal(aging.occlusion(vertices, normals, faces), expected)

            other = vertices * .8
            with patch.object(aging.subprocess, "run", side_effect=InterruptedError):
                with self.assertRaises(InterruptedError):
                    aging.occlusion(other, normals, faces)
            self.assertEqual(list(Path(folder).rglob("*.npy")), [target])
            np.testing.assert_equal(aging.occlusion(other, normals, faces), expected)
            self.assertEqual(len(list(Path(folder).rglob("*.npy"))), 2)


if __name__ == "__main__":
    main()
