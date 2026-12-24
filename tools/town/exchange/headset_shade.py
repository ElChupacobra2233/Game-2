"""The shade of the headset on the shelf, a picture that is picked up together with it:
	python tools/town/exchange/headset_shade.py	# game/town/exchange/papers/headset_shade.png
Seen from above, its middle is the origin of the headset. The lamp hangs above and a little behind."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
WIDE, SIZE = .32, 256		# Metres, pixels.


def main():
    import board_set as board
    import hall_set as hall
    board.headset()
    points = []
    for parts in hall.fixtures["headset"].parts.values():
        for m in parts:
            rng = np.random.default_rng(3)
            p = np.asarray(m.p)[np.asarray(m.t)]
            size = np.linalg.norm(np.cross(p[:, 1]-p[:, 0], p[:, 2]-p[:, 0]), axis=1)
            pick = rng.choice(len(p), 30000, p=size/size.sum())
            a = np.sort(rng.random((2, 30000)), axis=0)
            points.append(p[pick, 0]*a[0][:, None]+p[pick, 1]*(a[1]-a[0])[:, None]+p[pick, 2]*(1-a[1])[:, None])
    p = np.concatenate(points)
    p = p[p[:, 1] > -.001]
    shade = np.zeros((SIZE, SIZE))
    # What lies higher throws a softer shade, and further to the front, away from the lamp.
    for low, high in ((-1, .006), (.006, .014), (.014, .028), (.028, 1)):
        q = p[(p[:, 1] >= low) & (p[:, 1] < high)]
        h = float(np.clip(q[:, 1].mean(), .002, .05)) if len(q) else 0
        at = ((np.stack([q[:, 0], q[:, 2]+h*.25], 1)/WIDE+.5)*SIZE).astype(int)
        one = np.zeros((SIZE, SIZE)); one[np.clip(at[:, 1], 0, SIZE-1), np.clip(at[:, 0], 0, SIZE-1)] = 1
        one = gaussian_filter(one, .8) > .12
        shade = 1-(1-shade)*(1-.62*gaussian_filter(one.astype(float), 1.6+h*230))
    print(shade.max().round(2), p.min(0).round(3), p.max(0).round(3))
    out = np.zeros((SIZE, SIZE, 4), "u1"); out[..., 3] = (shade*255).round()
    Image.fromarray(out).save(HERE.parents[2]/"game/town/exchange/papers/headset_shade.png")


main()
