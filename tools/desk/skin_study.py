"""The written models taken apart again, for the checks of the hand. Millimetres."""
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree
import skin_glb
import skin_poses
from skin_hand import DIGITS, SCALE, unit
from skin_pose import Skin

DESK = Path(__file__).resolve().parents[2]/"game"/"desk"


def on_triangles(p, a, b, c):
	"""The nearest place on a triangle, as shares of its corners. One triangle to a point."""
	ab, ac = b-a, c-a
	dot = lambda x, y: (x*y).sum(-1)
	d1, d2, d3, d4, d5, d6 = dot(ab, p-a), dot(ac, p-a), dot(ab, p-b), dot(ac, p-b), dot(ab, p-c), dot(ac, p-c)
	va, vb, vc = d3*d6-d5*d4, d5*d2-d1*d6, d1*d4-d3*d2
	safe = lambda x, y: x/np.where(np.abs(y) < 1e-12, 1e-12, y)
	total = va+vb+vc
	v, w = safe(vb, total), safe(vc, total)
	t = safe(d4-d3, (d4-d3)+(d5-d6))
	edge = (va <= 0.) & (d4-d3 >= 0.) & (d5-d6 >= 0.)
	v, w = np.where(edge, 1.-t, v), np.where(edge, t, w)
	edge = (vb <= 0.) & (d2 >= 0.) & (d6 <= 0.)
	v, w = np.where(edge, 0., v), np.where(edge, safe(d2, d2-d6), w)
	edge = (vc <= 0.) & (d1 >= 0.) & (d3 <= 0.)
	v, w = np.where(edge, safe(d1, d1-d3), v), np.where(edge, 0., w)
	for corner, here in (((0., 0.), (d1 <= 0.) & (d2 <= 0.)), ((1., 0.), (d3 >= 0.) & (d4 <= d3)), ((0., 1.), (d6 >= 0.) & (d5 <= d6))):
		v, w = np.where(here, corner[0], v), np.where(here, corner[1], w)
	return np.stack((1.-v-w, v, w), axis=-1)


class Study:
	"""Skin and nails of one pose. name is the pose as skin_poses.py calls it."""

	def __init__(self, name, file, size=1000.):
		self.name = name
		parts = skin_glb.surfaces(DESK/file)
		palm, nail = parts["Palm"], parts["Nail"]
		self.v, self.n, self.f = palm["POSITION"].astype(float)*size, palm["NORMAL"].astype(float), palm["faces"].astype(int)
		self.frames = [(part["NORMAL"].astype(float), part["TANGENT"].astype(float)) for part in (palm, nail)]
		# The unwrap doubles the points along its borders.
		self.skin, same = np.unique(palm["POSITION"], axis=0, return_inverse=True)
		self.skin = self.skin.astype(float)*size
		self.welded = same.ravel()[self.f]
		self.digit = np.round(palm["TEXCOORD_3"][:, 1]).astype(int)
		self.nails = []
		who = np.round(nail["TEXCOORD_3"][:, 1]).astype(int)
		for i in range(5):
			at = np.flatnonzero(who == i)
			f = nail["faces"].astype(int)
			f = np.searchsorted(at, f[(who[f] == i).all(1)])
			self.nails.append((nail["POSITION"][at].astype(float)*size, nail["NORMAL"][at].astype(float), nail["TEXCOORD_0"][at].astype(float), f))
		self._tree = cKDTree(self.v[self.f].mean(1))

	def height(self, p):
		"""How far points stand off the skin. Below it they are negative."""
		best, out = np.full(len(p), np.inf), np.zeros(len(p))
		for k in self._tree.query(p, k=48)[1].T:
			t = self.f[k]
			share = on_triangles(p, *self.v[t].transpose(1, 0, 2))[..., None]
			away = p-(self.v[t]*share).sum(1)
			d = np.linalg.norm(away, axis=1)
			less = d < best
			best = np.where(less, d, best)
			out = np.where(less, d*np.where((away*(self.n[t]*share).sum(1)).sum(1) < 0., -1., 1.), out)
		return out

	def bones(self, i):
		"""Middle joint, last joint and tip of a digit in this pose."""
		d = DIGITS[i]
		return Skin(np.array([d.out(at, 0., 0.) for at in d.joints[1:]])*SCALE).bend(skin_poses.load(self.name))

	def along(self, i):
		"""The way the last bone of a digit points."""
		return unit(np.diff(self.bones(i)[1:], axis=0)[0])

	def girth(self, i, share, bone):
		"""Mean radius of a digit part of the way along one of its bones."""
		a, b = self.bones(i)[bone:bone+2]
		way, long_ = unit(b-a), np.linalg.norm(b-a)
		p = self.skin_of(i)-a
		t = p@way
		r = p-t[:, None]*way
		near = (np.abs(t-share*long_) < 1.6) & (np.linalg.norm(r, axis=1) < 15.)
		return np.linalg.norm(r[near]-r[near].mean(0), axis=1).mean()

	def skin_of(self, i):
		return self.v[self.digit == i]


class Checks:
	"""What holds for the skin and the nails of every pose. Mixed into a TestCase
	whose setUpClass sets cls.hand to a Study."""
	beside = ()		# Nails with something hard against their side.

	def test_closed_skin(self):
		f = self.hand.welded
		edge = np.sort(np.vstack([f[:, [j, (j+1) % 3]] for j in range(3)]), axis=1)
		edges, counts = np.unique(edge, axis=0, return_counts=True)
		np.testing.assert_array_equal(counts, np.full_like(counts, 2))
		self.assertEqual(len(self.hand.skin)-len(edges)+len(f), 2)

	def test_oriented_faces(self):
		for v, n, f in [(self.hand.v, self.hand.n, self.hand.f)]+[(v, n, f) for v, n, _, f in self.hand.nails]:
			np.testing.assert_allclose(np.linalg.norm(n, axis=1), 1., atol=1e-5)
			area = np.cross(v[f[:, 1]]-v[f[:, 0]], v[f[:, 2]]-v[f[:, 0]])
			self.assertGreater(float((area*n[f].mean(axis=1)).sum(1).min()), 0.)

	def test_frames(self):
		# Without a direction along the sheet a face would come out black.
		for n, t in self.hand.frames:
			np.testing.assert_allclose(np.linalg.norm(t[:, :3], axis=1), 1., atol=1e-4)
			self.assertLess(float(np.abs((t[:, :3]*n).sum(1)).max()), 1e-3)

	def test_size(self):
		# One hand with its nails, from the same mould in every pose.
		self.assertEqual(len(self.hand.f)+sum(len(f) for *_, f in self.hand.nails), 56208)

	def test_nails_grow_out_of_their_folds(self):
		self.assertEqual(len(self.hand.nails), 5)
		for i, (p, _, uv, _) in enumerate(self.hand.nails):
			gap = self.hand.height(p)
			u, v = np.abs(uv[:, 0]), uv[:, 1]
			with self.subTest(nail=i):
				# The bed carries the plate: nowhere through it, nowhere far above it.
				bed = gap[(v > .2) & (v < .75) & (u < .8)]
				self.assertGreater(float(bed.min()), .04)
				self.assertLess(float(bed.max()), .55)
				self.assertGreater(float(gap[(v >= 0.) & (uv[:, 0] == 0.)].mean()), .10)
				# Its root lies under the cuticle, its corners a little.
				self.assertLess(float(gap[v == 0.].mean()), -.15)
				self.assertLess(float(gap[(v == 0.) & (u < (.7 if i in self.beside else 1.1))].max()), -.06)
				# The free edge stands clear of the tip.
				self.assertGreater(float(gap[(v > .99) & (u < .8)].min()), .10)
				tip, back = p[v > .91].mean(axis=0), p[(v >= 0.) & (v < .11)].mean(axis=0)
				self.assertGreater(float((tip-back)@self.hand.along(i)), 5.)
