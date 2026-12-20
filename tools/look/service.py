"""Original service markings for the Bellwether monitor.

Two atlas texels per millimetre. The first 384 mm wrap the rear panel.
The last 128 mm cover the band below each cheek's louvers.
"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
FONTS = ROOT/'game/ui/fonts'
INK = '#202322'
PAPER = '#ece4ca'
WHITE = '#e8e6cf'
BOLD = 'BarlowCondensed-ExtraBold'
PRINT = 'Barlow-SemiBold'
TYPE = 'IBMPlexMono-Medium'
sheet = Image.new('RGBA', (1024, 1024))
pen = ImageDraw.Draw(sheet)
rng = np.random.default_rng(3077)


def label(x, y, text, size=16, family=PRINT, fill=WHITE):
    font = ImageFont.truetype(str(FONTS/(family+'.ttf')), size)
    pen.text((x, y), text, anchor='mm', font=font, fill=fill)


def fastener(x, y):
    for r, dy, col in [(12, 3, '#1c1916'), (11, 0, '#2b241a'), (9, -1, '#ac9e8d'), (8, 1, '#5c574a')]:
        pen.ellipse((x-r, y+dy-r, x+r, y+dy+r), col)
    pen.line((x-5, y-5, x+5, y+5), INK, 3)
    pen.line((x+5, y-5, x-5, y+5), INK, 3)


def enclosure():
    # Sunken grille above the hot horizontal stage.
    for x in (126, 409, 692):
        for y in range(71, 200, 19):
            pen.rounded_rectangle((x, y-3, x+201, y+10), 5, '#827f72')
            pen.rounded_rectangle((x, y, x+201, y+10), 4, '#1a1a19')
            pen.rounded_rectangle((x+4, y+2, x+197, y+8), 3, '#060709')
    for x in (69, 955):
        for y in (60, 351, 691):
            fastener(x, y)
    pen.rounded_rectangle((128, 263, 563, 441), 5, '#151615')
    pen.rounded_rectangle((126, 259, 561, 437), 5, '#bbb79e')
    pen.rectangle((130, 263, 557, 433), '#252723')
    label(345, 297, 'W A T E R S H E D', 36, BOLD)
    label(345, 335, 'VIDEO RECEIVER     •     MODEL CV–197', 22)
    pen.line((172, 355, 516, 355), '#938972', 2)
    label(345, 376, '120 V AC    60 Hz    48 W', 21, TYPE)
    label(345, 411, 'SERVICE NO.  C1087–H', 20, TYPE, '#bfb499')
    pen.rounded_rectangle((594, 263, 892, 441), 6, '#171514')
    pen.rounded_rectangle((592, 259, 890, 437), 6, '#d1af69')
    pen.rectangle((601, 268, 881, 319), '#2a241e')
    label(739, 294, 'C A U T I O N', 33, BOLD, '#e4c68b')
    label(741, 344, 'ELECTRIC SHOCK HAZARD', 21, BOLD, INK)
    label(741, 372, 'DO NOT OPEN', 22, BOLD, INK)
    label(741, 409, 'KEEP VENTS CLEAR', 18, PRINT, INK)
    # Match the three fixed connectors in tools/look/watch.py.
    for x, word in [(232, 'VIDEO IN'), (418, 'LOOP OUT'), (604, 'AC LINE')]:
        label(x, 489, word, 21)
        pen.ellipse((x-35, 507, x+35, 577), '#242723', '#b4b2a0', 2)
        pen.ellipse((x-27, 515, x+27, 569), '#898778', INK, 4)
    pen.line((182, 607, 465, 607), '#a59c8f', 2)
    label(324, 633, '75 OHM   VIDEO', 17, TYPE)
    pen.rectangle((709, 493, 889, 599), '#cec5b1')
    label(800, 516, 'NOV  1987', 19, TYPE, INK)
    for x in range(725, 868, 5):
        pen.line((x, 539, x, 566), INK, int(rng.integers(1, 5)))
    label(800, 580, '87.11.3840', 14, TYPE, INK)


def sides():
    # Paper service ticket and riveted property strip below the vents.
    pen.polygon([(350, 827), (563, 821), (565, 946), (352, 953)], '#514737')
    pen.rounded_rectangle((353, 825, 560, 948), 2, PAPER)
    label(455, 846, 'SERVICE RECORD', 21, BOLD, INK)
    pen.line((361, 865, 550, 865), '#706753', 2)
    label(456, 884, '09 SEP 1997', 19, TYPE, INK)
    label(456, 921, 'H. HOLD    OK', 17, TYPE, '#343958')
    pen.rounded_rectangle((593, 847, 830, 941), 6, '#201e1c')
    pen.rounded_rectangle((591, 843, 828, 937), 6, '#a5a59a')
    pen.rectangle((600, 852, 819, 891), '#233834')
    label(710, 873, 'COUNTY  DISPATCH', 22, BOLD)
    label(710, 915, 'VIDEO   03', 23, TYPE, INK)


if __name__ == '__main__':
    enclosure()
    sides()
    stickers=sheet.crop((0, 768, 1024, 1024))
    sheet.paste(stickers, (-53, 768))
    pixels = np.asarray(sheet).copy()
    shape = pixels.shape[:2]
    wear = rng.normal(0., 7., shape)
    wear[rng.random(shape)<.007] -= 65.
    pixels[:, :, :3] = np.clip(pixels[:, :, :3]+wear[:, :, None], 0., 255.).astype('uint8')
    pixels[pixels[:, :, 3]==0] = 0
    Image.fromarray(pixels).save(ROOT/'game/watch/service.png')
