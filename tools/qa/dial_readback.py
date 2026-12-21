"""Read the beige phone's four LCD cells from a 16:9 desktop capture."""

# Top, upper right, lower right, bottom, lower left, upper left, middle.
# These masks also appear in game/desk/dial_window.gdshader.
MASKS = (63, 6, 91, 79, 102, 109, 125, 7, 127, 111)
# Projected segment centres and sample radii once the phone has settled.
SAMPLES = (
    (1, -17, 7, 5), (12, -9, 6, 4), (11, 8, 6, 4), (-1, 17, 7, 5),
    (-13, 8, 6, 4), (-11, -9, 6, 4), (0, 0, 7, 5),
)


def read_cells(cells):
    """Reject incomplete shapes, a skipped cell or an unexpected cursor."""
    number = ""
    for i, mask in enumerate(cells):
        if not mask or (mask == 8 and len(number) == i):
            # The blinking cursor only lights the bottom segment.
            continue
        if i != len(number) or mask not in MASKS:
            return None
        number += str(MASKS.index(mask))
    return number


def dial_readback(image):
    # A dark surround crosses all four cells while the camera moves. Testing
    # each complete glyph keeps that frame from acknowledging a key press.
    pixels = image.load()
    scale = image.width / 1280

    def segment(x, y, rx, ry):
        left, top, right, bottom = (round(value * scale) for value in
                                    (x - rx, y - ry, x + rx, y + ry))
        dark = 0
        for py in range(top, bottom):
            for px in range(left, right):
                r, g, b = pixels[px, py]
                if r < 90 and g < 93 and b < 85:
                    dark += 1
        return dark > (right - left) * (bottom - top) * .18

    cells = []
    for i in range(4):
        x, y = 683 + 55*i, 205 - i
        cells.append(sum(1 << bit for bit, (dx, dy, rx, ry) in enumerate(SAMPLES)
                         if segment(x + dx, y + dy, rx, ry)))
    return read_cells(cells)
