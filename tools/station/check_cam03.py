"""Compare a CAM 03 inspection on work lights, battery sconces and no signal.

Run tools/station/cam03.gd with watch emergency outage. These measurements
complement the motion and bookmark checks. Review the figures by eye as well.
"""
from pathlib import Path
import sys

import numpy as np
from PIL import Image


def read(path):
    with Image.open(path) as image:
        assert image.width * 9 == image.height * 16 and image.height >= 720, "Use 16:9 at 720p or above"
        return np.asarray(image.convert("RGB").resize((1280, 720), Image.Resampling.BOX), dtype=float)


def inspect(folder):
    desk = []
    for name in ("watch", "emergency", "outage"):
        color = read(folder / f"{name}.png")
        luma = color @ np.array([.263, .635, .102])
        # Physical tube, independent pilot lamp and the person only the tube sees.
        osd = luma[196:223, 548:626]
        indicator = color[560:582, 617:643]
        lit = (indicator[:, :, 0] > 182) & (indicator[:, :, 0] - indicator[:, :, 1] > 43)
        wet = luma[336:381, 508:575]
        hood = luma[305:350, 456:469]
        if name != "outage":
            assert np.count_nonzero(lit) > 28, "The tube pilot is too dim"
            assert np.count_nonzero(osd > 165) > 62, "Lost station ID"
            assert np.percentile(wet, 94) > 66, "Slicker lost its wet shoulder"
            assert np.median(hood) + 12 < np.median(wet), "Too much light inside the hood"
        else:
            assert not lit.any(), "Pilot still on with the breaker open"
            assert max(osd.max(), wet.max(), hood.max()) < 64, "Phosphor left on dead glass"
        # In the real room, the empty backrest should not merge into the desk.
        back = luma[440:496, 1044:1213]
        shadow = luma[401:417, 1038:1208]
        separation = np.median(back) - np.median(shadow)
        assert separation > 3., "Lost the chair silhouette"
        desk.append(np.median(luma[344:390, 847:988]))
        print(f"{name} | chair separation {separation:.1f} | shoulder {np.percentile(wet, 94):.1f}")
    assert desk[0] > desk[1] * 1.4, "The lamp did not leave the map"


if __name__ == "__main__":
    inspect(Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[2] / "build/station/cam03")
