"""Run with python3 tools/qa/test_dial_readback.py. No X server required."""
import unittest

from dial_readback import dial_readback, read_cells


class Register:
    """Sample only the active strokes of the captured 6211 display."""
    # Recorded centres on the 1280 × 720 reference image. Keep these
    # separate from the reader's sample windows.
    strokes = (
        ((684, 188), (671, 196), (682, 205), (670, 213), (694, 213), (682, 222)),
        ((738, 187), (749, 195), (736, 204), (724, 211), (735, 221)),
        ((804, 194), (803, 211)),
        ((859, 193), (858, 210)),
    )

    def __init__(self, width, count):
        self.width = width
        self.segments = []
        for cell in self.strokes[:count]:
            for x, y in cell:
                horizontal = y < 191 or 200 < y < 208 or y > 218
                self.segments.append((x, y, 7 if horizontal else 2, 2 if horizontal else 4))

    def load(self):
        return self

    def __getitem__(self, point):
        x, y = (n * 1280 / self.width for n in point)
        if any(abs(x-a) <= w and abs(y-b) <= h for a, b, w, h in self.segments):
            return 20, 31, 18
        return 132, 161, 94


class DialReadback(unittest.TestCase):
    def test_projected_prefixes(self):
        for width in (640, 1280, 1920):
            for length in range(5):
                with self.subTest(width=width, length=length):
                    self.assertEqual(dial_readback(Register(width, length)), "6211"[:length])

    def test_wait_for_each_digit(self):
        for count in range(5):
            masks = [125, 91, 6, 6][:count] + [0] * (4-count)
            expected = "6211"[:count]
            self.assertEqual(read_cells(masks), expected)
            if count < 4:
                masks[count] = 8
                self.assertEqual(read_cells(masks), expected)

    def test_no_acknowledgement_from_pickup_frame(self):
        # The border covered the top stroke in every cell at 720p. The
        # low-resolution image also put both upper stems in shadow.
        for cells in ([1]*4, [35]*4, [0]*4, [127]*4):
            self.assertNotIn(read_cells(cells), ("6", "62", "621", "6211"))

    def test_bad_digit_or_gap(self):
        for cells in ([125, 0, 6, 0], [125, 8, 6, 6], [125, 91, 8, 8], [125, 91, 6, 1]):
            self.assertIsNone(read_cells(cells))
        self.assertEqual(read_cells([125, 91, 6, 7]), "6217")
        self.assertEqual(read_cells([125, 91, 6, 6]), "6211")


if __name__ == "__main__":
    unittest.main()
