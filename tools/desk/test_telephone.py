"""Millimetre-scale checks for the desk telephone art and its grip."""
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest import TestCase, main
import numpy as np
from PIL import Image

import caps
import model
import telephone
import printshop
import touch


class Telephone(TestCase):
    def test_casting(self):
        vertices, normals, faces = telephone.crown()
        np.testing.assert_allclose(np.linalg.norm(normals, axis=1), 1., atol=1e-5)
        edges = np.sort(np.vstack((faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]])), axis=1)
        edges, counts = np.unique(edges, axis=0, return_counts=True)
        np.testing.assert_array_equal(counts, np.full_like(counts, 2))
        self.assertEqual(len(vertices) - len(edges) + len(faces), 2)
        points = vertices[faces]
        normals_at_faces = normals[faces].mean(axis=1)
        area = np.cross(points[:, 1]-points[:, 0], points[:, 2]-points[:, 0])
        self.assertGreater(float(np.sum(area*normals_at_faces, axis=1).min()), 0.)
        # The centre of the grip is anchored 24 mm above the handle origin.
        centre = vertices[np.abs(vertices[:, 0]) < .003]
        np.testing.assert_allclose((centre.max(0) + centre.min(0)) * .5, [0., .194, 0.], atol=.0008)
        np.testing.assert_allclose(centre.max(0)[1:] - centre.min(0)[1:], [.032, .044], atol=.0008)

    def test_rubber(self):
        for red in [True, False]:
            with model.node("test_coil"):
                telephone.spring(red, ("ffffff", "lead"))
            points, normals, _, place, _ = model.objects["test_coil"]["lead"][0]
            centre = points.reshape((-1, telephone.SIDES, 3)).mean(axis=1)
            np.testing.assert_allclose(centre[0], telephone.RED_JACK if red else telephone.BEIGE_JACK, atol=.0001)
            np.testing.assert_allclose(centre[-1], [.138 if red else -.138, .079, -.069], atol=.0001)
            np.testing.assert_allclose(np.linalg.norm(normals, axis=1), 1., atol=.0002)
            self.assertGreaterEqual(points[:, 1].min(), -.00005)
            self.assertLess(np.linalg.norm(np.diff(centre, axis=0), axis=1).max(), .004)
            np.testing.assert_allclose(
                np.linalg.norm(points.reshape((-1, telephone.SIDES, 3)) - centre[:, None], axis=2),
                .00384 if red else .00346, atol=.00002
            )
            # A receiver that rises by itself lifts whole turns, by their way along the cord.
            way = place.reshape((-1, telephone.SIDES, 2))[:, :, 0]
            self.assertTrue(np.all(way == way[:, :1]) and np.all(np.diff(way[:, 0]) > 0.))
            self.assertEqual((way[0, 0], way[-1, 0]), (0., 1.))
            # Both instruments use a separate articulated lead when off hook.
            # The desk lead has to end inside the moulded strain relief. The
            # red receiver lies the other way round.
            with model.node("test_receiver"), model.frame(rot=model.rot_y(np.pi) if red else model.I):
                telephone.receiver(("ffffff", "resin"), ("ffffff", "trim"), ("ffffff", "tail"))
            tail = np.vstack([part[0] for part in model.objects["test_receiver"]["tail"]])
            tail -= [0., .064, .069]
            self.assertTrue(np.all(tail.min(0) <= centre[-1]))
            self.assertTrue(np.all(tail.max(0) >= centre[-1]))

    def test_lids(self):
        # The operator looks straight into both ends of a lifted receiver, so
        # no light may lean on the flat faces there. Running caps.py again
        # must not change the model.
        doc, data = caps.load(caps.MODEL)
        nodes = {node.get("name"): node for node in doc["nodes"]}
        for name, (yaw, height) in caps.SETS.items():
            part = doc["meshes"][nodes[name]["mesh"]]["primitives"][0]
            points, normals = (caps.read(doc, data, part["attributes"][key]) @ caps.turn(yaw, "y") for key in ("POSITION", "NORMAL"))
            faces = caps.read(doc, data, part["indices"]).reshape(-1, 3)
            for side in (-1, 1):
                tilt = caps.turn(-side*caps.LEAN, "z")
                here = ((points-[side*.094, -.020, 0.]) @ tilt)[faces]
                area = .5*np.cross(here[:, 1]-here[:, 0], here[:, 2]-here[:, 0])
                flat = area[:, 1] < -np.cos(np.radians(.9))*np.linalg.norm(area, axis=1)
                flat &= (here[..., 1].max(1) < height) & (np.hypot(here[..., 0], here[..., 2]).max(1) < .036)
                light = (normals @ tilt)[faces[flat]][..., 1]
                self.assertLess(np.degrees(np.arccos(np.clip(-light, -1., 1.))).max(), .1, name)
                lid = flat & (here[..., 1].max(1) < here[flat][..., 1].min()+.0001)
                self.assertGreater(-area[lid, 1].sum(), np.pi*.021**2, name)
        with TemporaryDirectory() as folder:
            again = Path(folder)/"console.glb"
            again.write_bytes(caps.MODEL.read_bytes())
            caps.flatten(again)
            self.assertEqual(again.read_bytes(), caps.MODEL.read_bytes())

    def test_lead_clearance(self):
        # The scarlet coil lies in the open on the right of its set, clear of
        # the foot of the lamp and of the line cord behind it.
        with model.node("desk_lead"), model.frame((.314,.7605,.349),model.rot_y(-.632)):
            telephone.spring(True, ("ffffff", "lead"))
        wire = model.objects["desk_lead"]["lead"][0][0]
        self.assertGreater(np.hypot(wire[:,0]-.691,wire[:,2]+.14).min(),.102+.05)
        line = np.array([(.379,.260),(.416,.184),(.498,.137),(.588,.106)])
        for a, b in zip(line,line[1:]):
            along = np.clip((wire[:,[0,2]]-a)@(b-a)/np.sum((b-a)**2),0.,1.)[:,None]
            self.assertGreater(np.linalg.norm(wire[:,[0,2]]-a-along*(b-a),axis=1).min(),.05)
        self.assertGreater(wire[:,1].min(),.76019)
        self.assertLess(wire[:,1].min(),.761)
        self.assertLess(wire[:,2].max(),.498)
        # All of it is in the picture from the chair, see game/duty/view.gd.
        eye = (wire-[0.,1.015,1.095]) @ model.rot_x(-.061)
        self.assertLess((eye[:,0]/-eye[:,2]).max(),np.tan(np.radians(44.5)*.5)*16./9.)
        # Check the entire outside of the coil from its socket collar, not
        # just its centreline. Every turn must stay outside the housing.
        local = (wire-[.314,.7605,.349]) @ model.rot_y(-.632)
        shoulder = np.abs(local-[0.,.030,.011])-[.095,.035,.119]
        self.assertGreater(np.min(np.max(shoulder,axis=1)),0.)

    def test_surface_sample(self):
        with Image.open(model.OUT/"touch.png") as image:
            rgba = np.asarray(image)
        self.assertEqual(rgba.shape,(touch.SIZE,touch.SIZE,4))
        # A few prints and streaks on plastic that is otherwise wiped, and
        # hair lines that cover little of the face.
        self.assertGreater(np.mean(rgba[:,:,0]>77),.02)
        self.assertLess(np.mean(rgba[:,:,0]>77),.22)
        line = np.hypot(*(rgba[:,:,2:].astype(float)-127.5).transpose(2,0,1))/127.5
        self.assertGreater(np.mean(line>.2),.01)
        self.assertLess(np.mean(line>.2),.16)
        # Neither side of the tile is preferred, or a lower mip would lean.
        self.assertLess(abs(rgba[:,:,2].mean()-127.5),1.5)
        self.assertLess(abs(rgba[:,:,3].mean()-127.5),1.5)
        # No seam along the tile edge.
        for pixels in [rgba[:,:,0].astype(float),rgba[:,:,1].astype(float),line*255.]:
            edge = np.abs(pixels[0]-pixels[-1]).mean()
            inside = np.abs(np.diff(pixels,axis=0)).mean()
            self.assertLess(edge,inside*1.75)
        settings=(model.OUT/"touch.png.import").read_text()
        self.assertIn("mipmaps/generate=true",settings)
        self.assertIn("process/fix_alpha_border=false",settings)

    def test_lead_rest_positions(self):
        table = telephone.lead_paths()
        self.assertEqual(table.shape, (6, 1024, 3))
        with Image.open(model.OUT / "lead_paths.png") as actual:
            np.testing.assert_array_equal(table, np.asarray(actual))
        for red in [True, False]:
            positions, vertical, _, progress, turns = telephone._spline(red)
            self.assertEqual(turns, 48 if red else 44)
            row = 0 if red else 3
            packed = table[row].astype(float)*256. + table[row+1].astype(float)
            xyz = (packed / 65535. - .5)*.5
            u = table[row+2]/127.5 - 1.
            samples = np.linspace(0., 1., 1024)
            def at(samples_3d):
                return np.column_stack([np.interp(progress, samples, axis) for axis in samples_3d.T])
            # Bound the error in metres between the packed samples used by the
            # GPU and the original high precision winding at the transfer.
            np.testing.assert_allclose(at(xyz), positions, atol=.000012)
            np.testing.assert_allclose(at(u), vertical, atol=.005)

    def test_sloping_keybed(self):
        printshop.make_keys()
        telephone.phone("Red", 0., 0., 0., None, lambda *_: None, None)
        parts = model.objects["RedBody"]["RedKeys"]
        self.assertEqual(len(parts), 12)
        # Check the registration of the actual moulded cap, including the
        # ink at its centre and the taper of its four rounded sides.
        points = []
        for digit, (vertices, _, _, uv, _) in zip("123456789*0#", parts):
            x0, y0, x1, y1 = printshop.uv["keyr" + digit]
            np.testing.assert_allclose(uv[-2], [(x0+x1)*.5,(y0+y1)*.5])
            self.assertTrue(np.all((uv >= [x0,y0]) & (uv <= [x1,y1])))
            points.append(vertices[-2])
        points = np.array(points)
        self.assertTrue(np.all(np.diff(points[::3, 1]) < 0.))
        cap_plane = (points-telephone.ORIGIN) @ model.rot_x(telephone.SCARLET_DIAL)
        np.testing.assert_allclose(cap_plane[:, 1], .03306, atol=.00001)
        # Verify finger clearance and predictable spacing independently of yaw.
        for row in range(4):
            np.testing.assert_allclose(np.diff(cap_plane[3*row:3*row+3, 0]), .024, atol=.00001)
        for column in range(3):
            np.testing.assert_allclose(np.diff(cap_plane[column::3, 2]), .0242, atol=.00001)


if __name__ == "__main__":
    main()
