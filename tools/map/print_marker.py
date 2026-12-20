"""Original grease-pencil impression shared by the Exchange photo and its frame."""
from pathlib import Path
import argparse
import numpy as np
from PIL import Image


def draw():
    # Leave a transparent margin. A non-repeating sampler clamps to the outer
    # texels at the edge of the photograph, including on minified mip levels.
    w, h = 512, 390
    rng = np.random.default_rng(19651116)

    def grain(cols, rows):
        field = rng.standard_normal((rows, cols), dtype=np.float32)
        return np.asarray(Image.fromarray(field).resize((w, h), Image.Resampling.BICUBIC))

    y, x = np.mgrid[:h, :w].astype(np.float32)
    x, y = x-w*.493, y-h*.501
    u = (x*.985-y*.179)/206.
    v = (x*.179+y*.985)/139.
    angle = np.arctan2(v, u)
    fine = grain(w, h)
    coarse = grain(154, 126)
    drag = grain(62, 58)
    radius = np.hypot(u, v)
    # The second incomplete turn presses a little harder below the doors.
    first = 1.+.021*np.sin(angle*3.4)+.018*np.cos(angle*5.)+.008*np.sin(13.*angle)
    second = .98+.048*np.cos(angle*2.)-.026*np.sin(angle*4.)+.028*np.sin(angle)
    second_lift = np.clip(.55+.89*np.sin(angle-.28)+.44*np.cos(3.*angle), 0., 1.)
    tooth = .11*fine+.13*coarse+.07*drag
    width = .048+.011*np.cos(angle*3.)+.006*np.sin(angle*6.)+.004*drag
    score = np.cos((radius-first)*285.+2.*np.sin(4.*angle))*.044
    coverage = np.clip((width-np.abs(radius-first))/.029+.55+tooth+score, 0., 1.)
    trace = np.clip((.035-np.abs(radius-second))/.025+.52+tooth, 0., 1.)*second_lift
    pressure = (1.-(1.-coverage)*(1.-trace))
    shade = np.clip(.60+tooth+.12*np.cos(3.*angle)+.24*trace+score, 0., 1.)
    alpha = pressure*np.clip(.812+tooth+score+.142*trace, .10, .98)
    pigment = np.stack([209.-49.*shade, 61.-38.*shade, 46.-25.*shade, 255.*alpha], axis=-1)
    return Image.fromarray(np.uint8(np.clip(pigment, 0, 255)))


def make(output):
    output.mkdir(exist_ok=True, parents=True)
    draw().save(output/"print_marker.png", optimize=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=Path(__file__).resolve().parents[2]/"game"/"art")
    make(parser.parse_args().output)
