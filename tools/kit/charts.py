"""Where the traced light of a model is kept. Nobody has to unwrap anything.

Every flat face of a few centimetres gets a rectangle of its own in the light
sheet (a chart). Everything round, folded or small keeps its light in the corners
of its mesh (points). shop.py calls divide() and lay_out() when it writes a model,
light.py fills the places in. UV2 of the model says where a corner finds its light:

    x > 0    place in the sheet of charts, 0 to 1
    x < 0    minus the place of its first of five texels among the points
    x = 0    no light of its own, it reads the volume
"""
import numpy as np
from scipy import sparse
from scipy.sparse import csgraph

GUTTER = 2
FLAT = .005			# A face may wave this far out of its plane and still be a chart.


def _faces(p, t):
    a, b, c = (p[t[:, k]] for k in range(3))
    n = np.cross(b-a, c-a)
    size = np.linalg.norm(n, axis=1)
    return n/np.maximum(size, 1e-15)[:, None], size/2


def _weld(p):
    _, back = np.unique(np.round(p/2e-5).astype(np.int64), axis=0, return_inverse=True)
    return back.reshape(-1)


def _pairs(who):
    """Triangles that share an edge, from welded corner numbers (n, 3)."""
    ends = np.sort(np.concatenate([who[:, [0, 1]], who[:, [1, 2]], who[:, [2, 0]]]), axis=1)
    owner = np.tile(np.arange(len(who)), 3)
    key = ends[:, 0].astype(np.int64)*(who.max()+1 if len(who) else 1)+ends[:, 1]
    order = np.argsort(key, kind="stable")
    same = key[order][1:] == key[order][:-1]
    return owner[order[:-1][same]], owner[order[1:][same]]


class Chart:
    """A rectangle on a plane: corner, two edges of unit length, what it looks at and its size."""

    def __init__(self, corner, right, down, out, size, density):
        self.corner, self.right, self.down, self.out = (np.asarray(v, float) for v in (corner, right, down, out))
        self.size, self.density = size, density
        self.shape = [max(4, int(np.ceil(v*density))) for v in size]	# Texels across and down.
        self.at = (0, 0)

    def place(self, p):
        """Metres across and down of points near the plane."""
        d = p-self.corner
        return np.stack([d@self.right, d@self.down], 1)


def _frame(out):
    """Across and down of a face, as somebody in front of it sees them."""
    down = np.array([0., -1., 0.]) if abs(out[1]) < .8 else np.array([0., 0., 1.])
    down = down-out*(down@out)
    down /= np.linalg.norm(down)
    return np.cross(out, down)*-1., down


def divide(p, t, normals=None, density=128., least=.0024, fine=None):
    """Charts of one mesh. Gives a list of charts and the number of its chart for every
    triangle, -1 where light goes into the corners. fine is a factor for each triangle.
    With the normals of the corners, faces that are shaded round do not count as flat."""
    own = np.full(len(t), -1)
    charts = []
    if not len(t): return charts, own
    who = _weld(p)[t]
    n, area = _faces(p, t)
    if normals is not None:
        even = np.einsum("ijk,ik->ij", normals[t], n).min(1) > .996
    a, b = _pairs(who)
    level = np.einsum("ij,ij->i", n[a], n[b]) > .9990
    graph = sparse.coo_matrix((np.ones(level.sum(), "i1"), (a[level], b[level])), shape=(len(t),)*2)
    count, group = csgraph.connected_components(graph, directed=False)
    total = np.bincount(group, area, count)
    for g in np.flatnonzero(total > least):
        some = np.flatnonzero(group == g)
        if normals is not None and area[some][~even[some]].sum() > .35*total[g]: continue
        out = (n[some]*area[some, None]).sum(0)
        out /= np.linalg.norm(out)
        if (n[some]@out).min() < .90: continue
        q = p[t[some]].reshape(-1, 3)
        middle = np.average(q, axis=0, weights=np.repeat(area[some], 3))
        off = (q-middle)@out
        if np.ptp(off) > 2*FLAT: continue
        right, down = _frame(out)
        flat = np.stack([(q-middle)@right, (q-middle)@down], 1)
        span = np.ptp(flat, axis=0)
        # A piece that lies askew gets a frame that is askew with it.
        best, turn = span.prod(), 0.
        for angle in np.radians(np.arange(5, 90, 5)):
            c, s = np.cos(angle), np.sin(angle)
            size = np.ptp(flat@np.array([[c, -s], [s, c]]), axis=0).prod()
            if size < best*.90: best, turn = size, angle
        if turn:
            c, s = np.cos(turn), np.sin(turn)
            right, down = right*c+down*s, down*c-right*s
            flat = np.stack([(q-middle)@right, (q-middle)@down], 1)
            span = np.ptp(flat, axis=0)
        if span.min() < .028: continue
        scale = density*(1. if span.max() > 1.2 else 1.5 if span.max() > .5 else 2.)
        if fine is not None: scale *= float(np.average(fine[some], weights=area[some]))
        # A frame round an opening would waste a sheet. Its light goes into its corners.
        if span.prod()*scale**2 > 30000 and total[g] < .2*span.prod(): continue
        # So does the light of a face that is finely divided already.
        if len(some) > 24 and area[some].mean() < .5*(1.2/scale)**2: continue
        low = flat.min(0)
        charts.append(Chart(middle+out*np.median(off)+right*low[0]+down*low[1], right, down, out, tuple(span), scale))
        own[some] = len(charts)-1
    if not charts: return charts, own
    # Rolled edges and chamfers go with the face that they lie at.
    for _ in range(3):
        corners = who.reshape(-1)
        has = own >= 0
        near = sparse.coo_matrix((np.ones(has.sum()*3), (who[has].reshape(-1), np.repeat(own[has], 3))), shape=(corners.max()+1, len(charts))).tocsr()
        left = np.flatnonzero(~has)
        best, pick = np.full(len(t), .30), np.full(len(t), -1)
        touch = near[who[left].reshape(-1)].tocoo()
        for f, c in {(left[r//3], c) for r, c in zip(touch.row, touch.col)}:
            chart = charts[c]
            q = p[t[f]]-chart.corner
            if np.abs(q@chart.out).max() > .0085: continue
            at = np.stack([q@chart.right, q@chart.down], 1)
            if at.min() < -.0065 or (at-chart.size).max() > .0065: continue
            facing = n[f]@chart.out
            if facing > best[f]: best[f], pick[f] = facing, c
        if not (pick >= 0).any(): break
        own[pick >= 0] = pick[pick >= 0]
    return charts, own


def lay_out(charts, widest=2048):
    """Give every chart its place in one sheet. Returns width and height of the sheet."""
    edge = 2*GUTTER
    area = sum((c.shape[0]+edge)*(c.shape[1]+edge) for c in charts)
    wide = max([c.shape[0] for c in charts], default=8)+edge
    width = int(min(widest, max(wide, 8*np.ceil(np.sqrt(area*1.04)/8), 64)))
    width = max(8*-(-width//8), 8*-(-wide//8))
    rows = []			# Foot, height and end of every shelf.
    foot = 0
    for c in sorted(charts, key=lambda c: (-c.shape[1], -c.shape[0])):
        w, h = c.shape[0]+edge, c.shape[1]+edge
        for row in rows:
            if row[2]+w <= width and h <= row[1]:
                c.at = (row[2]+GUTTER, row[0]+GUTTER)
                row[2] += w
                break
        else:
            rows.append([foot, h, w])
            c.at = (GUTTER, foot+GUTTER)
            foot += h
    return width, 8*-(-max(foot, 8)//8)


def spots(chart, p, sheet):
    """Places of points in the sheet, 0 to 1."""
    at = chart.place(p)/np.array(chart.size)*np.array(chart.shape)
    at = np.clip(at, .5-GUTTER+.5, np.array(chart.shape)+GUTTER-1.)
    return (at+np.array(chart.at))/np.array(sheet)
