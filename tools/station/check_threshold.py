"""Check physical silhouettes in the fixed hall.gd lens at multiple resolutions.

Render 'before knock dark trace' at 16:9. Pass the output folder(s) to this
script. All comparisons use the game's own rendered frames. These checks
supplement visual inspection of the two shifts and their moving approach.
"""

from math import radians, tan
from pathlib import Path
import sys

import numpy as np
from PIL import Image


# tools/station/hall.gd normal approach. World +X is screen left.
EYE = np.array((.024, 1.51, 4.066))
AIM = np.array((.0, .748, 7.934))
FWD = (AIM - EYE) / np.linalg.norm(AIM - EYE)
RIGHT = np.cross(FWD, (0., 1., 0.))
RIGHT /= np.linalg.norm(RIGHT)
UP = np.cross(RIGHT, FWD)


def verify(folder):
    def read(name):
        with Image.open(folder / f'{name}.png') as image:
            return np.asarray(image.convert('L'), dtype='float32')

    clean, press, outage, residue = map(read, ('before', 'knock', 'dark', 'trace'))
    h, w = clean.shape
    assert h >= 720 and w * 9 == h * 16, 'Use 16:9 captures at or above 720p'
    assert all(frame.shape == clean.shape for frame in (press, outage, residue))
    focal = .5 * h / tan(radians(21.5))

    def project(x, y, z=7.977):
        delta = np.array((x, y, z)) - EYE
        size = focal / (delta @ FWD)
        u = round(w * .5 + size * (delta @ RIGHT))
        v = round(h * .5 - size * (delta @ UP))
        return u, v

    def mean(frame, at, radius):
        u, v = project(*at)
        n = round(focal * .25 * radius)
        return frame[v-n:v+n+1, u-n:u+n+1].mean()

    palm = (.21, 1.543)
    head = (-.036, 1.723)
    cage = (.77, 1.863, 7.08)
    # The impression interrupts a wet film, without moving the player or
    # changing any other object on this side of the room.
    assert np.abs(clean[:, :w//4] - press[:, :w//4]).mean() < 1.5, 'Lens or room lighting changed'
    assert mean(clean, head, .038) > 85, 'Window too dark to read the crossing'
    assert mean(press, cage, .028) > mean(outage, cage, .028) + 22, 'Cage did not lose power'
    assert mean(residue, head, .038) > .92 * mean(clean, head, .038), 'Visitor did not withdraw'
    assert mean(residue, palm, .018) > .77 * mean(clean, palm, .018), 'Palm stayed in the glass'
    # An approaching player sees four raised fingers above the palm. Sample
    # several levels, allowing for wire, imperfect antialiasing and rain.
    for mode, image in (('mains', press), ('battery', outage)):
        assert mean(image, head, .038) < .51 * mean(clean, head, .038), 'Backlight lost the silhouette'
        assert mean(image, palm, .018) < .49 * mean(clean, palm, .018), 'Palm failed to displace water'
        hits = 0
        for y in np.arange(1.596, 1.624, .003):
            left, row = project(.314, y)
            right, _ = project(.11, y)
            solid = image[row, left:right] < .52 * clean[row, left:right]
            boundaries = np.flatnonzero(np.diff(np.r_[False, solid, False]))
            widths = boundaries[1::2] - boundaries[::2]
            hits += int((widths >= max(2, round(.0025 * h))).sum() == 4)
        assert hits >= 5, f'Four fingers no longer distinct on {mode} at {w}x{h}'
        print(f'{w}x{h} {mode} · four fingers at {hits}/10 probe heights, '
              f'palm {mean(image, palm, .018):.1f} against {mean(clean, palm, .018):.1f}')


if __name__ == '__main__':
    for path in sys.argv[1:] or ['build/station/threshold']:
        verify(Path(path))
