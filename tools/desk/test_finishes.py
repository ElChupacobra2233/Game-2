"""Verifiable silhouette, sightline and physical switch constraints."""
from pathlib import Path
import re
from unittest import TestCase, main

import numpy as np
from PIL import Image
from scipy.spatial import ConvexHull

import finishes
import model
import printshop
import props
import stoneware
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

    def test_stoneware(self):
        with model.node("Kiln"):
            stoneware.make_shell()
        parts = model.objects["Kiln"]["Ceramic"]
        for part in parts:
            self.outward(part)
        body, inside, grip = parts
        # The split at the top of the lip must not break the silhouette
        # or the highlight as it rolls into the coffee-stained interior.
        for channel in [0, 1]:
            np.testing.assert_allclose(body[channel][-81:], inside[channel][:81])
            np.testing.assert_allclose(grip[channel][::25], grip[channel][24::25], atol=1e-7)
        # Both feet flare into the outside wall, with no ceramic visible
        # through the glaze from the inside.
        handle = grip[0]
        feet = np.concatenate([handle[:25],handle[-25:]])
        radii = np.linalg.norm(feet[:, [0, 2]], axis=1)
        self.assertGreater(radii.min(), .0434)
        self.assertTrue(np.all(radii < .047+.001*(feet[:, 1]-.028)/.077))
        self.assertGreater(np.linalg.norm(handle[:, [0, 2]], axis=1).min(), .0434)
        # This material packs roughness into alpha. Verify the UV islands
        # and the thumb-polished shoulder on the shipped texture.
        with Image.open(model.OUT / "cherries.png") as image:
            self.assertEqual(image.mode, "RGBA")
            self.assertEqual(image.size, (stoneware.WIDTH,stoneware.HEIGHT))
            rgba = np.array(image)
        self.assertLess(body[3][:,1].max(),inside[3][:,1].min())
        self.assertLess(inside[3][:,1].max(),grip[3][:,1].min())
        grip_map = rgba[stoneware.HANDLE:stoneware.HANDLE+stoneware.GRIP_GIRTH,
                        16:16+stoneware.GRIP_LENGTH]
        self.assertLess(grip_map[100:149,77:155,3].mean()+12.,grip_map[100:149,299:379,3].mean())
        self.assertGreater(grip_map[:,:,0].std(), 5.)

    def test_register(self):
        telephone.phone("Beige", *telephone.IVORY_POSITION, telephone.IVORY_YAW, props.dial, props.lamp_led, None)
        # At the narrowest seated edge of the 16:9 frame, the complete
        # handset stays in shot. The flexible lead may drop out to the left.
        centre = model.origins["BeigeBody"]
        delta = model.origins["BeigeSet"]-centre
        grip = np.vstack([part[0] for surfaces in model.objects["BeigeSet"].values()
                          for part in surfaces])
        points = centre+(grip+delta)*[.785,.85,.785]
        focal = 470.5/np.tan(np.radians(44.5)*.5)
        for eye in [1.085,1.095,1.105]:
            local = (points-[0.,1.015,eye])@model.rot_x(-.061)
            screen = 836.-focal*local[:,0]/local[:,2]
            self.assertGreater(screen.min(),12.)
            self.assertLess(screen.min(),42.)
        keys = model.objects["BeigePad"]["DialPad"]
        self.assertEqual(len(keys), 12)
        for i, key in enumerate(keys):
            self.outward(key)
            vertices, _, _, uv, _ = key
            # All vertices within one cap must decode the same travel index.
            cells = np.floor(uv*[3., 4.])
            self.assertTrue(np.all(cells[:, 0]+3.*cells[:, 1] == i))
            axis = model.rot_y(telephone.IVORY_YAW) @ model.rot_x(telephone.DIAL)
            local = vertices @ axis
            self.assertAlmostEqual(local[-2, 1], .00569)
            self.assertAlmostEqual(local[:, 1].max()-local[-2, 1], .00031)
            self.assertAlmostEqual(np.ptp(local[:, 1]), .012)

    def test_telephone_spacing(self):
        printshop.make_keys()
        props.monitor()
        telephone.phone("Beige", *telephone.IVORY_POSITION, telephone.IVORY_YAW,
                        props.dial, props.lamp_led, None)

        def outline(name, materials, scale):
            # Handset and body are separate nodes, scaled at the base pivot.
            anchor = "BeigeBody" if name.startswith("Beige") else name
            origin = model.origins[anchor]
            points = np.vstack([part[0] for key in materials for part in model.objects[name][key]])
            world = origin+(points+model.origins[name]-origin)*scale
            floor = world[:,[0, 2]]
            return floor[ConvexHull(floor).vertices]

        def separation(a, b):
            # Test the real outlines, since world-aligned boxes overlap.
            edges = np.concatenate([np.diff(p, axis=0, append=p[:1]) for p in [a, b]])
            axes = model.unit(edges)[:, ::-1]*[1., -1.]
            x, y = axes@a.T, axes@b.T
            gap = np.maximum(x.min(axis=1)-y.max(axis=1), y.min(axis=1)-x.max(axis=1))
            return gap.max()

        keyboard = outline("Keyboard", ["Case", "CaseDark", "Keytops"], .859)
        console = outline("Computer", ["Case", "CaseDark"], 1.)
        # The keyboard lead enters the lower housing. The chassis and
        # tilted key field themselves must stay in front of the drive.
        self.assertGreater(separation(keyboard, console), 0.)
        size = [.785, .85, .785]
        base = outline("BeigeBody", ["IvoryResin", "IvoryBed"], size)
        receiver = outline("BeigeSet", ["IvoryResin", "IvoryCable", "Rubber"], size)
        for part in [base, receiver]:
            self.assertGreater(separation(part, keyboard), .008)
            self.assertGreater(separation(part, console), .005)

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
