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
    # The low light leaks through a damaged sweep, with black rubber
    # between bright gaps. A solid self-lit line reads as a floating door.
    with Image.open(folder / 'knock.png') as source:
        door = np.asarray(source.convert("RGB"), dtype='float32')
    half_height = round(h / 310)
    peaks = []
    for x in np.linspace(-.431, .431, 181):
        u, v = project(x, .034, 7.94)
        peaks.append(door[v-half_height:v+half_height+1, u, 2].max())
    lo, hi = np.quantile(peaks, [.1, .89])
    assert hi - lo > 63, 'The broken sweep is absent or a solid stripe'

    # The broad floor reflection belongs to the pane. Both warm walls
    # should remain discernible on either side of the inward tracks.
    def blue(x0):
        samples = []
        for z in np.linspace(6.48, 7.55, 28):
            for x in np.linspace(x0-.103, x0+.103, 18):
                u, v = project(x, .0, z)
                samples.append(door[v, u, 2] - door[v, u, 0])
        return np.median(samples)

    center = blue(.0)
    assert center > max(blue(-.43), blue(.43)) + 12, 'Cold light lost its path between the marks'
    print(f'{w}x{h} sweep blue levels {lo:.0f}–{hi:.0f}, reflected blue excess {center:.0f}')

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

    # Optional matched lenses test the weathered stencil below BELLWETHER
    # and the glint in the dial with and without the wire cage circuit.
    if all((folder / f'{key}.png').exists() for key in ['stamp','returned']):
        old, new = map(read, ('stamp', 'returned'))
        assert old.shape == new.shape == clean.shape
        changed = np.abs(old - new) > 27
        region = changed[int(.417*h):int(.588*h), int(.409*w):int(.646*w)]
        assert region.sum() > h*w*.00146, 'The new exchange stencil is hidden'
        assert region.sum() > changed.sum()*.895, 'The whole garment changed'
        # The last two figures must not disappear under a sleeve.
        figures = region[:, int(.18*w):]
        assert figures.sum() > h*w*.000148, 'The sleeve covered the exchange number'
        print(f'{w}x{h} stencil: {region.sum()} changed pixels including {figures.sum()} near the issue number')
    if all((folder / f'{key}.png').exists() for key in ['payroll','outage']):
        lit, dark = map(read, ('payroll','outage'))
        assert lit.shape == dark.shape == clean.shape
        face = np.s_[int(.417*h):int(.493*h),int(.455*w):int(.541*w)]
        assert np.quantile(dark[face], .85) > 87, 'Clock face unreadable on backup'
        assert lit[face].mean() > dark[face].mean()+3, 'Lost cage reflection on the clock'
        print(f'{w}x{h} payroll glass: {lit[face].mean():.1f} on mains, {dark[face].mean():.1f} on battery')


if __name__ == '__main__':
    for path in sys.argv[1:] or ['build/station/threshold']:
        verify(Path(path))
