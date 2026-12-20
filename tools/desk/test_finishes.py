"""Verifiable silhouette, sightline and physical switch constraints."""
from pathlib import Path
import re
from unittest import TestCase, main

import numpy as np

import finishes
import model
import printshop
import props
import telephone


class Cabinet(TestCase):
    def outward(self, geometry):
        v, n, _, _, f = geometry
        xyz = v[f]
        area = np.cross(xyz[:, 1]-xyz[:, 0], xyz[:, 2]-xyz[:, 0])
        signed = (area*n[f].mean(axis=1)).sum(axis=1)
        self.assertGreater(signed.min(), 0.)
        np.testing.assert_allclose(np.linalg.norm(n, axis=1), 1., atol=1e-5)

    def test_painted_bevels(self):
        with model.node("Calibration"):
            finishes.reveal(*[("ffffff", "Case")]*3)
        parts = model.objects["Calibration"]["Case"]
        for strip in parts:
            self.outward(strip)
        # Adjacent strips share both positions and interpolation normals.
        for left, right in zip(parts[:-1], parts[1:]):
            for channel in [0, 1]:
                np.testing.assert_allclose(left[channel][-36:], right[channel][:36])
        # Only proud edges are exposed.
        v = np.array([[0., 0., 0.], [.001, 0., 0.], [0., .001, 0.]])
        n = np.array([[0., 0., 1.], [1., 0., 0.], [0., 1., 0.]])
        f = np.array([[0, 1, 2]])
        self.assertGreater(finishes.bevel_wear(v, n, f).min(), .97)
        self.assertEqual(finishes.bevel_wear(v, -n, f).max(), 0.)

    def test_register(self):
        telephone.phone("Beige", -.697, -.055, .851, props.dial, props.lamp_led, None)
        keys = model.objects["BeigePad"]["DialPad"]
        self.assertEqual(len(keys), 12)
        for i, key in enumerate(keys):
            self.outward(key)
            vertices, _, _, uv, _ = key
            # All vertices within one cap must decode the same travel index.
            cells = np.floor(uv*[3., 4.])
            self.assertTrue(np.all(cells[:, 0]+3.*cells[:, 1] == i))
            axis = model.rot_y(.851) @ model.rot_x(telephone.DIAL)
            local = vertices @ axis
            self.assertAlmostEqual(local[-2, 1], .00569)
            self.assertAlmostEqual(local[:, 1].max()-local[-2, 1], .00031)
            self.assertAlmostEqual(np.ptp(local[:, 1]), .012)

    def test_phosphor(self):
        printshop.make_keys()
        props.monitor()
        console = (model.ROOT / "game" / "ui" / "console.gd").read_text()

        def vector(key):
            value = re.search(r"const "+key+r" := Vector3\((.+?)\)", console)
            return np.array([float(v) for v in value.group(1).split(",")])

        height = float(re.search(r"const CRT_HEIGHT := ([.0-9]+)", console).group(1))
        origin = vector("CRT_SURFACE")
        outward = vector("CRT_NORMAL")
        up = vector("CRT_UP")
        v, n, _, uv, _ = model.objects["Computer"]["Terminal"][0]
        surface = v + model.origins["Computer"] - origin
        # Projected glyphs in the host console are aligned to the flat
        # glass perimeter. The centre of the tube may bulge towards us.
        np.testing.assert_allclose(surface @ up, (.5-uv[:, 1])*height, atol=.0001)
        corners = np.all((uv == 0.) | (uv == 1.), axis=1)
        np.testing.assert_allclose(surface[corners] @ outward, 0., atol=.0001)
        self.assertGreater((surface @ outward).max(), .007)
        self.assertGreater((n @ outward).min(), .93)
        keyboard = model.objects["Keyboard"]["Keytops"]
        self.assertEqual(len(keyboard), 104)
        for key in keyboard:
            self.outward(key)


if __name__ == "__main__":
    main()
