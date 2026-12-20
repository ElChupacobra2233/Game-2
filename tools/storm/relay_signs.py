"""Fixed-seed atlas for the railroad, dam, Grange and relay mast (Pillow, NumPy, SciPy).
Run python tools/storm/relay_signs.py. Only this script needs fonts.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import gaussian_filter

OUT = Path(__file__).resolve().parents[2] / "game" / "storm" / "relay" / "signs.png"
OUT.parent.mkdir(exist_ok=True)
rng = np.random.default_rng(1997105)
atlas = Image.new("RGB", (2048, 1024), "#777263")
ink = ImageDraw.Draw(atlas)
ivory = "#eeeeda"
gold = "#fcc03f"
red = "#982b1f"
black = "#131c23"
navy = "#12304a"
green = "#164135"
maroon = "#6a2d25"


def words(x, y, text, size, color=black, face="DejaVuSans-Bold.ttf", limit=482):
    while True:
        f = ImageFont.truetype(face, size)
        left, top, right, bottom = ink.textbbox((0, 0), text, font=f)
        if right - left < limit:
            break
        size -= 2
    ink.text((x - (left + right) * .5, y - (top + bottom) * .5), text, color, font=f)


def plate(index, text, color, paper, size=102, rim=4):
    x = (index // 8) * 512
    y = (index % 8) * 128
    ink.rectangle([x, y, x + 511, y + 127], paper)
    if rim:
        ink.rounded_rectangle((x + 7, y + 7, x + 504, y + 120), 14, paper, color, rim)
    for dx in (20, 492):
        ink.ellipse((x + dx - 4, y + 60, x + dx + 4, y + 68), "#535359")
        ink.line((x + dx - 2, y + 66, x + dx + 2, y + 62), "#ccc8a7", 2)
    words(x + 256, y + 64, text, size, color, limit=442)


# Opposing crossbucks, signal markers and the packing company's fascia.
plate(0, "RAILROAD", black, ivory, 88, 0)
plate(1, "CROSSING", black, ivory, 88, 0)
plate(2, "APPLE PACKING", ivory, maroon)
plate(3, "HOLD", black, ivory)
plate(4, "BW   48", ivory, navy, 112, 0)
plate(5, "FREIGHT", black, gold)
plate(6, "TRACK  1", black, ivory)
plate(7, "LOW ROAD", ivory, green)

plate(8, "NORTH", black, ivory, 112)
plate(9, "MILL", black, ivory, 112)
plate(10, "SOUTH", black, ivory, 112)
plate(11, "SPILL", ivory, red, 111)
plate(12, "CAUTION", black, gold)
plate(13, "HYDRO    3", ivory, green)
plate(14, "HIGH WATER", black, gold)
plate(15, "INTAKE", ivory, red)
plate(16, "GRANGE HALL", black, ivory, 108, 0)
plate(17, "SHELTER", ivory, navy, 112)
plate(18, "SCHOOL BUS", black, gold, 108, 0)
plate(19, "BELLWETHER", black, gold, 108, 0)
plate(20, "07", black, gold, 120, 0)
plate(21, "TX", black, ivory, 110)
plate(22, "AUX", black, ivory, 110)
plate(23, "RELAY  4", ivory, navy, 110)

# The physical gauge runs from 6 m to 14 m at 128 texels per metre.
x = 1536
ink.rectangle((x, 0, 2047, 1023), ivory)
for tick in range(81):
    y = 1024 - round(tick * 12.8)
    width = 142 if tick % 10 == 0 else (96 if tick % 5 == 0 else 56)
    ink.line((x + 512 - width, y, x + 511, y), black, 7 if tick % 5 == 0 else 3)
    if tick % 10 == 0 and tick and tick < 80:
        # Precompensate for the narrow physical strip under the fixed lens.
        number = str(6 + tick // 10)
        face = ImageFont.truetype("DejaVuSans-Bold.ttf", 116)
        a, b, c, d = face.getbbox(number)
        mark = Image.new("L", (c - a, d - b))
        ImageDraw.Draw(mark).text((-a, -b), number, 255, font=face)
        size = (104 * len(number), 65)
        mark = mark.resize(size, Image.Resampling.LANCZOS)
        atlas.paste(black, (x + 218 - size[0] // 2, y - size[1] // 2), mark)
for side, tint in ((False, gold), (True, red)):
    y = 358 if side else 448
    ink.polygon([(x + 26, y - 40), (x + 120, y), (x + 26, y + 40)], tint, black, 5)

# Corroded enamel and discoloured runoff.
speck = gaussian_filter(rng.random((1024, 2048)), .91)
wear = np.clip((speck - .71) * 5.5, 0., .82)
drip = gaussian_filter(rng.random((1024, 2048)), (13., .99))
dark = np.clip(1.02 - np.abs(drip - .5) * 1.34, .73, 1.)
colors = np.asarray(atlas) * (dark[..., None] + rng.normal(0., .019, (*drip.shape, 1)))
colors = colors * (1. - wear[..., None]) + np.array([99., 61., 38.]) * wear[..., None]
Image.fromarray(np.clip(np.round(colors / 6.) * 6., 0, 255).astype("uint8")).save(OUT, optimize=True)
