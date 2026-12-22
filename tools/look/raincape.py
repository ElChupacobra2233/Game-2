"""The oilskin that leans in behind the dispatcher on CAM 03: python tools/look/raincape.py [--again]

Writes game/watch/oilskin.glb. The coat is cut, sewn and hung by tools/storm/figure (the drape is kept in build/figures
until --again). It is the pattern of the coat in the lot and lies on the same sheet, figure_watcher_relief.png. The hood
and the cuffs end in a rolled hem with a wire or a tape in it. One bare hand has come to rest on the top edge of the chair
back. Nobody is in the hood: behind its edge there is felt that gives no light back. game/watch/wet.gdshader straightens
the back when the wearer comes closer, monitor.gd tells it how far.
"""
import sys
import time
from pathlib import Path

import numpy as np
from scipy.spatial import cKDTree

HOME = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(HOME / 'tools/storm'), str(HOME / 'tools/storm/figure')]
import body
import figures
import finish
import flesh
import listener
import model
import sew
import wardrobe
from uniform import turned

OIL, FELT, GLOVE, SKIN = '262b2c', '050607', '15191a', 'a98d7b'


def rim(c, x, *keys):
    """the free edge along some seams of the pattern, in order"""
    e = np.unique(np.sort(np.concatenate([np.stack([c.part[c.edges[k]][:-1], c.part[c.edges[k]][1:]], 1) for k in keys]), 1), axis=0)
    e = e[e[:, 0] != e[:, 1]]
    near = {}
    for a, b in e:
        near.setdefault(a, []).append(b)
        near.setdefault(b, []).append(a)
    ends = [k for k, n in near.items() if len(n) == 1]
    line = [ends[0] if ends else e[0, 0]]
    seen = set(line)
    while True:
        more = [k for k in near[line[-1]] if k not in seen]
        if not more:
            return x[line], not ends
        line.append(more[0])
        seen.add(more[0])


def main(again=False):
    t0 = time.time()
    say = lambda *a: print(round(time.time() - t0, 1), *a, flush=True)
    m = listener.COAT
    h, x = figures.kept('listener_coat', lambda: listener.drape(say=say), again)
    c = sew.Cloth(wardrobe.coat(m), wardrobe.coat_seams(m), float(h), density=.95)
    c.place(wardrobe.lay_coat(m, body.SPREAD))
    x = sew.untangle(c, x)
    say('coat', c.n, 'crossed', int(sew.crossings(c, x).sum()))
    # The sheet is the one of the coat in the lot, whose sleeves are longer.
    whole = sew.Cloth(wardrobe.coat(wardrobe.SLICKER), wardrobe.coat_seams(wardrobe.SLICKER), float(h), density=.95)
    atlas = figures.lay_out(1.86, whole, 'coat_', True)
    f = finish.thin(c, x, 9000)
    n = finish.normals(x, c.part[f])[c.part]
    n = np.where(np.linalg.norm(n, axis=1, keepdims=True) < .5, finish.normals(x, c.face)[c.part], n)
    t, side = finish.runs(c.uv, x[c.part], f, n)
    uv = atlas.uv(np.array(['coat_' + k for k in c.names])[c.panel], c.uv)
    use = np.unique(f)
    to = np.zeros(len(c.uv), int); to[use] = np.arange(len(use))
    node = model.Node('Oilskin')
    node.add(turned(x[c.part][use]), to[f], model.CLOTH, OIL, .4, n=turned(n[use]), t=turned(t[use]), side=side, uv2=uv[use], material='Oil')

    for keys, wire in (([k for k in c.edges if k[0].startswith('hood') and k[1] == 'face'], .0052), ([('sleeve_l', 'cufff'), ('sleeve_l', 'cuffb')], .0042),
                       ([('sleeve_r', 'cufff'), ('sleeve_r', 'cuffb')], .0042)):
        line, close = rim(c, x, *keys)
        p, g, nn, _ = model.tube(line, wire, 6, cap=not close, close=close)
        node.add(turned(p), g, model.CLOTH, OIL, .4, n=turned(nn), uv2=np.broadcast_to(atlas.at_flat, (len(p), 2)), material='Oil', shade=False)

    pose = listener.pose()
    j, fr = body.joints(pose)
    head = lambda *q: j['atlas'] + fr['head'] @ np.array(q)
    dark = lambda q: flesh.blend(flesh.blend(flesh.cone(q, head(0, .085, -.030), head(0, .098, .010), .084, .074), flesh.cone(q, head(0, .02, .026), head(0, -.010, .050), .054, .040), .04),
                                 flesh.cone(q, j['nape'] + [0, -.05, .010], j['atlas'], .064, .056), .03)
    # The hood has settled on the head. The felt keeps a finger's breadth inside of it, or the crown would show a hole.
    hood = np.unique(c.part[np.isin(np.array(c.names)[c.panel], ['hood_l', 'hood_r', 'hood_m'])])
    out = finish.normals(x, c.face)[hood]
    out = out * np.sign(((x[hood] - head(0, .08, 0)) * out).sum(1).mean())
    near = cKDTree(x[hood])

    def felt(q):
        k = near.query(q)[1]
        return np.maximum(dark(q), ((q - x[hood][k]) * out[k]).sum(-1) + .013)
    for shape, lo, hi, step, share in ((felt, j['nape'] - [.15, .16, .15], j['atlas'] + [.15, .24, .24], .013, .45),):
        node.shape(lambda q, s=shape: s(turned(q)), turned(hi) * [1, 0, 1] + [0, lo[1], 0], turned(lo) * [1, 0, 1] + [0, hi[1], 0], step, share, model.HAIR, FELT, .95, material='Felt')
    flat = lambda part: part.update(uv2=np.broadcast_to(atlas.at_flat, (len(part['p']), 2)).copy())
    hang = dict(index=(20, 30, 16, 4), middle=(26, 36, 20, 1), ring=(30, 40, 22, -2), little=(34, 42, 24, -6), thumb=dict(out=8, down=30, bend=(14, 22), roll=12))
    for k, s in (('r', 1), ('l', -1)):          # boots and the right hand are below the edge of the picture
        d = body.unit(j['wrist_' + k] - j['elbow_' + k])
        if k == 'l':
            turn, at = listener.hold()
            hand = flesh.hand(listener.GRIP, slim=1.03, cuff=.012)
        else:
            z = body.unit(np.array([-s, 0, .3]) - d * (np.array([-s, 0, .3]) @ d))
            turn, at = np.stack([np.cross(d, z) * s, d, z], 1), j['wrist_' + k]
            hand = flesh.hand(hang, slim=1.06, cuff=.012)
        lo, hi = hand.box
        q = np.array([[a, b, e] for a in (lo[0], hi[0]) for b in (lo[1], hi[1]) for e in (lo[2], hi[2])]) @ turn.T + at
        q = turned(np.r_[q, [at - d * .11 - .035, at - d * .11 + .035]])
        node.shape(lambda p, hand=hand, turn=turn, at=at, d=d: flesh.blend(hand((turned(p) - at) @ turn), flesh.cone(turned(p), at, at - d * .10, .0235, .0270), .014),
                   q.min(0), q.max(0), .0032 if k == 'l' else .0060, .20 if k == 'l' else .07, model.BLACK, SKIN, .5, material='Oil')
        flat(node.parts[-1])
        a, b, toe = j['ankle_' + k], j['knee_' + k], body.unit(np.asarray(pose['toe_' + k], float))
        boot = lambda q, a=a, b=b, toe=toe: flesh.blend(flesh.cone(q, a + (b - a) * .92, a, .066, .052), flesh.cone(q, a + [0, -.045, 0] - toe * .03, a + [0, -.062, 0] + toe * .150, .050, .040), .03)
        lo, hi = np.minimum(a, b) - [.10, .12, .12], np.maximum(a, b) + [.10, .08, .24]
        node.shape(lambda q, s=boot: s(turned(q)), turned(hi) * [1, 0, 1] + [0, lo[1], 0], turned(lo) * [1, 0, 1] + [0, hi[1], 0], .013, .35, model.BLACK, GLOVE, .5, material='Oil')
        flat(node.parts[-1])
    for part in node.parts:                     # somebody tall, half a step nearer than the feet of the drape
        part['p'] = part['p'] * listener.SIZE + listener.SHIFT
    model.openness([node], [(np.eye(3), np.zeros(3))], rays=128, far=.6)
    model.save(HOME / 'game/watch/oilskin.glb', [node])
    print(sum(len(p['f']) for p in node.parts), 'triangles', [len(p['f']) for p in node.parts])
    say('done')


if __name__ == '__main__':
    main('--again' in sys.argv)
