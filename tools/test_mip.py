"""Tests for the MIP palette model the design renders and asset checks rely on."""

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from mip import Canvas, checker, is_palette, snap


class PaletteTest(unittest.TestCase):
    def test_palette_has_four_levels_per_channel(self):
        self.assertTrue(is_palette(0xFF5500))
        self.assertTrue(is_palette(0x000000))
        self.assertFalse(is_palette(0xFF5501))
        self.assertFalse(is_palette(0x808080))

    def test_snap_picks_the_nearest_palette_colour(self):
        self.assertEqual(snap(0xFE5A02), 0xFF5500)
        self.assertEqual(snap(0x7F7F7F), 0x555555)
        self.assertTrue(is_palette(snap(0x123456)))

    def test_canvas_refuses_colours_outside_the_palette(self):
        with self.assertRaises(AssertionError):
            Canvas(0xFFFFFF).set_color(0x808080)


class CheckerTest(unittest.TestCase):
    def test_checker_fills_every_other_pixel(self):
        c = Canvas(0xFFFFFF)
        c.set_color(0x000000)
        checker(c, 10, 10, 6, 6)
        cells = c.px[10:16, 10:16, 0] == 0
        self.assertEqual(int(cells.sum()), 18)
        for y in range(5):
            for x in range(5):
                self.assertNotEqual(cells[y, x], cells[y, x + 1])
                self.assertNotEqual(cells[y, x], cells[y + 1, x])

    def test_checker_stays_inside_its_box(self):
        c = Canvas(0xFFFFFF)
        c.set_color(0x000000)
        checker(c, 10, 10, 6, 6)
        outside = c.px.copy()
        outside[10:16, 10:16] = 255
        self.assertTrue((outside == 255).all())


if __name__ == "__main__":
    unittest.main()
