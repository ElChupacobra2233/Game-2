"""The oilskin that leans in behind the dispatcher on CAM 03: python tools/look/raincape.py [--again]

Writes game/watch/oilskin.glb. The coat is cut, sewn and hung by tools/storm/figure (the drape is kept in build/figures
until --again). It is the pattern of the coat in the lot and lies on the same sheet, figure_watcher_relief.png. Nobody is
in it: behind the edge of the hood there is felt that gives no light back. game/watch/wet.gdshader straightens the back
when the wearer comes closer, monitor.gd tells it how far.
"""
import sys
import time
from pathlib import Path

import numpy as np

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

OIL, FELT, GLOVE = '2c3234', '050607', '15191a'


def main(again=False):
    t0 = time.time()
    say = lambda *a: print(round(time.time() - t0, 1), *a, flush=True)
    m = wardrobe.COAT
    h, x = figures.kept('listener_coat', lambda: listener.drape(say=say), again)
    c = sew.Cloth(wardrobe.coat(m), wardrobe.coat_seams(m), float(h), density=.95)
    c.place(wardrobe.lay_coat(m, body.SPREAD))
    x = sew.untangle(c, x)
    say('coat', c.n, 'crossed', int(sew.crossings(c, x).sum()))
    atlas = figures.lay_out(1.86, c, 'coat_', True)
    f = finish.thin(c, x, 9000)
    n = finish.normals(x, c.part[f])[c.part]
    n = np.where(np.linalg.norm(n, axis=1, keepdims=True) < .5, finish.normals(x, c.face)[c.part], n)
    t, side = finish.runs(c.uv, x[c.part], f, n)
    uv = atlas.uv(np.array(['coat_' + k for k in c.names])[c.panel], c.uv)
    use = np.unique(f)
    to = np.zeros(len(c.uv), int); to[use] = np.arange(len(use))
    node = model.Node('Oilskin')
    node.add(turned(x[c.part][use]), to[f], model.CLOTH, OIL, .4, n=turned(n[use]), t=turned(t[use]), side=side, uv2=uv[use], material='Oil')

    j, fr = body.joints(listener.LISTEN)
    head = lambda *q: j['atlas'] + fr['head'] @ np.array(q)
    dark = lambda q: flesh.blend(flesh.blend(flesh.cone(q, head(0, .085, -.018), head(0, .098, .030), .084, .074), flesh.cone(q, head(0, .02, .046), head(0, -.010, .070), .054, .040), .04),
                                 flesh.cone(q, j['nape'] + [0, -.05, .010], j['atlas'], .064, .056), .03)
    for shape, lo, hi, step, share in ((dark, j['nape'] - [.15, .16, .15], j['atlas'] + [.15, .24, .24], .013, .45),):
        node.shape(lambda q, s=shape: s(turned(q)), turned(hi) * [1, 0, 1] + [0, lo[1], 0], turned(lo) * [1, 0, 1] + [0, hi[1], 0], step, share, model.HAIR, FELT, .95, material='Felt')
    grip = dict(index=(20, 30, 16, 4), middle=(26, 36, 20, 1), ring=(30, 40, 22, -2), little=(34, 42, 24, -6), thumb=dict(out=8, down=30, bend=(14, 22), roll=12))
    for k, s in (('r', 1), ('l', -1)):          # rubber gloves and boots, below the edge of the picture
        d = body.unit(j['wrist_' + k] - j['elbow_' + k])
        z = body.unit(np.cross(d, [0, 0, 1.]) * s)
        z = body.unit(np.array([-s, 0, .3]) - d * (np.array([-s, 0, .3]) @ d))
        turn = np.stack([np.cross(d, z) * s, d, z], 1)
        hand = flesh.hand(grip, slim=1.12)
        lo, hi = hand.box
        q = np.array([[a, b, e] for a in (lo[0], hi[0]) for b in (lo[1], hi[1]) for e in (lo[2], hi[2])]) @ turn.T + j['wrist_' + k]
        box = turned(q)
        node.shape(lambda p, hand=hand, turn=turn, o=j['wrist_' + k]: hand((turned(p) - o) @ turn), box.min(0), box.max(0), .0048, .22, model.BLACK, GLOVE, .5, material='Oil')
        a, b, toe = j['ankle_' + k], j['knee_' + k], body.unit(np.asarray(listener.LISTEN['toe_' + k], float))
        boot = lambda q, a=a, b=b, toe=toe: flesh.blend(flesh.cone(q, a + (b - a) * .92, a, .066, .052), flesh.cone(q, a + [0, -.045, 0] - toe * .03, a + [0, -.062, 0] + toe * .150, .050, .040), .03)
        lo, hi = np.minimum(a, b) - [.10, .12, .12], np.maximum(a, b) + [.10, .08, .24]
        node.shape(lambda q, s=boot: s(turned(q)), turned(hi) * [1, 0, 1] + [0, lo[1], 0], turned(lo) * [1, 0, 1] + [0, hi[1], 0], .013, .35, model.BLACK, GLOVE, .5, material='Oil')
    for part in node.parts:                     # somebody tall, half a step nearer than the feet of the drape
        part['p'] = part['p'] * 1.05 + [0, -.020, -.120]
    model.openness([node], [(np.eye(3), np.zeros(3))], rays=128, far=.6)
    model.save(HOME / 'game/watch/oilskin.glb', [node])
    say('done')


if __name__ == '__main__':
    main('--again' in sys.argv)
