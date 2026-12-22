"""What the operator sees of herself in the chair: python tools/station/lap.py

Writes game/world/lap.glb. She wears what the relief wears: the same drapes (kept in build/figures) on the same sheet,
figure_wool.png, so run tools/station/relief.py first when the clothes have changed. Sleeves and hands belong to
whatever the hands are doing. The camera sits low in this chair, so the back is slid down and the chest goes away
under the eye. Its highest point stays below the near plane through the whole turn (tools/station/seat_camera.gd).
"""
import sys
import time
from pathlib import Path

import numpy as np
from scipy.sparse import coo_matrix
from scipy.spatial import cKDTree

HOME = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(HOME / 'tools/station'), str(HOME / 'tools/storm/figure')]
import finish
import model
import relief
import seated
import uniform
from uniform import turned


def slouch(p):
    """down in the chair. What comes near the eye is drawn in, or it would fill the view as nobody's chest does"""
    y = p[:, 1]
    away = .84 * .03 * np.logaddexp(0, (y - .625) / .03)
    high = np.where(y > .82, .82 + .060 * (1 - np.exp(-np.maximum(y - .82, 0) / .060)), y)
    return np.stack([p[:, 0] * (1 - .40 * uniform.ease(y, .60, .86)), high, p[:, 2] - away], 1)


def tuck(c, x, d, y, gap=.008):
    """nothing of the trousers comes through the cardigan that lies on them, and what it covers can go"""
    trunk = ~np.char.startswith(c.name.astype(str), 'sleeve')
    n = finish.normals(x, c.face)
    on = np.unique(c.part[trunk])
    far, i = cKDTree(x[on]).query(y)
    i = on[i]
    off = y - x[i]
    out = (off * n[i]).sum(1)
    beside = np.linalg.norm(off - out[:, None] * n[i], axis=1)
    push = np.where((beside < .010) & (np.abs(out + .010) < .026), np.maximum(out + gap, 0), 0.)[:, None] * n[i]
    e = np.concatenate([d.face[:, [0, 1]], d.face[:, [1, 2]], d.face[:, [2, 0]]])
    link = coo_matrix((np.ones(2 * len(e)), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (len(y), len(y))).tocsr()
    each = np.maximum(link.sum(1).A1, 1)[:, None]
    soft = push
    for _ in range(6):                              # and the cloth beside it goes along
        soft = (link @ soft) / each
        soft = np.where(np.linalg.norm(push, axis=1, keepdims=True) > np.linalg.norm(soft, axis=1, keepdims=True), push, soft)
    e = np.sort(np.concatenate([c.face[:, [0, 1]], c.face[:, [1, 2]], c.face[:, [2, 0]]]), axis=1)
    e, count = np.unique(e, axis=0, return_counts=True)
    edge, _ = cKDTree(x[np.unique(e[count == 1])]).query(y)
    y = y - soft
    near = (1 - uniform.ease(far, .020, .055))[:, None]
    for _ in range(14):                             # nor does a fold stand up at its edge
        y = y + near * .6 * ((link @ y) / each - y)
    return y, (beside < .010) & (np.abs(out + .024) < .030) & (edge > .035)


def button(node, at, n):
    r = .0088
    p, f, nn = model.lathe([(-.0012, r * .95), (.0002, r), (.0010, r * .97), (.0010, r * .87), (.0023, r * .76), (.0036, r * .52), (.0043, r * .25), (.0045, 0)], at, n, 18, .75)
    node.add(p, f, model.METAL, relief.BRASS, .40, .75, n=nn, shade=False)


def main():
    t0 = time.time()
    say = lambda *a: print(round(time.time() - t0, 1), *a, flush=True)
    c, x, d, y, atlas, _ = relief.drapes(say, False)
    y, covered = tuck(c, x, d, y)
    y = slouch(y)
    legs = y[d.part[d.tri]]
    legs = d.tri[((legs[..., 1].min(1) < .640) | (legs[..., 2].max(1) > .02)) & ~covered[d.part[d.tri]].all(1)]      # her front stands open below the last button
    q = x[c.part[c.tri]]
    near = c.tri[~np.char.startswith(c.name[c.tri[:, 0]].astype(str), 'sleeve') & (q[..., 1].min(1) < 1.05) & (q[..., 2].max(1) > -.075)]
    a = uniform.Thin(c, slouch(x), 'cardigan_', atlas, 3600, near)
    b = uniform.Thin(d, y, 'trousers_', atlas, 4600, legs)
    lap = model.Node('Uniform')
    relief.garment(lap, a, relief.WOOL, .93)
    relief.garment(lap, b, relief.SLATE, .90)
    lap.parts[-1]['thin'][:] = 1                    # woven, not knitted
    at = relief.Surface(a, np.zeros((c.n, 1)))
    for h in seated.BUTTONS:
        p, n, _ = at('front_l', (-.004, h))
        button(lap, turned(p[0] + n[0] * .0018), turned(n[0]))
    for k in 'rl':
        relief.shoe(lap, k)
    model.openness([lap], [(np.eye(3), np.zeros(3))], rays=128, far=.45)
    model.save(HOME / 'game/world/lap.glb', [lap])
    top = np.concatenate([q['p'] for q in lap.parts])
    say('bounds', top.min(0).round(3), top.max(0).round(3))


if __name__ == '__main__':
    main()
