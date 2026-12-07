"""Tests for the production values and the assets tools/assets.py generates from them."""

import sys
import unittest
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))

import assets
import production as P
from mip import contrast, is_palette


def all_colours():
    """Every colour production.py defines, with where it comes from."""
    for name, modes in P.HORIZON.items():
        for m, mode in enumerate(modes):
            for phase, colours in mode.items():
                for c in colours:
                    yield f"HORIZON {name} mode {m} phase {phase}", c
    for m, colours in enumerate(P.HORIZON_INK):
        for c in colours:
            yield f"HORIZON_INK mode {m}", c
    for table in ("ORBITAL", "TERRAIN", "LINE"):
        for name, modes in getattr(P, table).items():
            for m, colours in enumerate(modes):
                for c in colours:
                    yield f"{table} {name} mode {m}", c
    for name, modes in P.RELIEF.items():
        for m, (ramp, contour) in enumerate(modes):
            for band, pair in enumerate(ramp):
                for c in pair:
                    yield f"RELIEF {name} mode {m} band {band}", c
            yield f"RELIEF {name} mode {m} contour", contour
    for c in P.LOW_BATTERY:
        yield "LOW_BATTERY", c


class ProductionTest(unittest.TestCase):
    def test_every_colour_is_one_the_watch_can_show(self):
        for where, c in all_colours():
            with self.subTest(where=where):
                self.assertTrue(c == P.NONE or is_palette(c), f"{c:06X}")

    def test_every_palette_has_a_light_and_a_dark_mode(self):
        for table in (P.HORIZON, P.ORBITAL, P.TERRAIN, P.LINE, P.RELIEF):
            for name, modes in table.items():
                self.assertEqual(len(modes), 2, name)

    def test_line_and_relief_share_their_siblings_palette_names(self):
        self.assertEqual(list(P.LINE), list(P.HORIZON))
        self.assertEqual(list(P.RELIEF), list(P.TERRAIN))
        for name, modes in P.RELIEF.items():
            for ramp, _ in modes:
                self.assertEqual(len(ramp), 7, name)


class CodeTest(unittest.TestCase):
    def test_code_packs_two_bits_per_channel(self):
        self.assertEqual(assets.code(0xFFFFFF), 0x3F)
        self.assertEqual(assets.code(0xFF5500), 0x34)
        self.assertEqual(assets.code(0x000055), 0x01)
        self.assertEqual(assets.code(P.NONE), assets.NONE_CODE)

    def test_code_rejects_colours_outside_the_palette(self):
        with self.assertRaises(SystemExit):
            assets.code(0x808080)


class RidgeTest(unittest.TestCase):
    def test_ridges_fit_fill_polygon_and_span_the_screen(self):
        ridges = assets.ridges()
        self.assertEqual(len(ridges), 4)
        for ys in ridges:
            self.assertLessEqual(len(ys) + 2, 64)
            self.assertGreaterEqual(assets.RIDGE_X0 + assets.RIDGE_STEP * (len(ys) - 1), 259)
            self.assertLessEqual(assets.RIDGE_X0, 0)


def packed_pixels(path):
    img = np.asarray(Image.open(path).convert("RGB")).astype(np.int32)
    return img[..., 0] << 16 | img[..., 1] << 8 | img[..., 2]


def text_pairs():
    """(where, minimum ratio, text colour, background colours) for the text every palette draws.

    The time and main text (ink) need 4.5:1 on the watch; secondary text (dates, labels, minutes)
    3:1. Lines and contours that are faint on purpose are not text and are not listed.
    """
    for name, modes in P.HORIZON.items():
        for m, phases in enumerate(modes):
            text, soft, battery = P.HORIZON_INK[m][:3]
            for phase, colours in phases.items():
                sky = tuple(colours[:2])
                yield f"Horizon {name} mode {m} phase {phase} text", 4.5, text, sky
                yield f"Horizon {name} mode {m} phase {phase} soft", 3.0, soft, sky
                yield f"Horizon {name} mode {m} phase {phase} battery", 3.0, battery, (colours[6],)
    for name, modes in P.ORBITAL.items():
        for m, pal in enumerate(modes):
            bg = tuple(c for c in pal[:2] if c != P.NONE)
            yield f"Orbital {name} mode {m} ink", 4.5, pal[2], bg
            yield f"Orbital {name} mode {m} soft", 3.0, pal[3], bg
            yield f"Orbital {name} mode {m} minute", 3.0, pal[9], bg
    for name, modes in P.TERRAIN.items():
        for m, pal in enumerate(modes):
            band0 = tuple(c for c in P.RELIEF[name][m][0][0] if c != P.NONE)
            for face, bg in (("Terrain", tuple(pal[:2])), ("Relief", band0)):
                yield f"{face} {name} mode {m} ink", 4.5, pal[5], bg
                yield f"{face} {name} mode {m} soft", 3.0, pal[6], bg


class WatchContrastTest(unittest.TestCase):
    def test_text_stands_out_on_the_watch(self):
        for where, minimum, fg, bg in text_pairs():
            with self.subTest(where):
                self.assertGreaterEqual(contrast(fg, bg), minimum, f"{fg:06X} on {[f'{c:06X}' for c in bg]}")


class TerrainBackgroundTest(unittest.TestCase):
    def test_relief_text_zones_hold_only_the_lowest_band(self):
        folder = assets.DRAW_DIR / "terrain"
        for name, modes in P.RELIEF.items():
            for mode, (ramp, _) in zip(("Light", "Dark"), modes, strict=True):
                packed = packed_pixels(folder / f"Relief{name}{mode}.png")
                lowest = {c for c in ramp[0] if c != P.NONE}
                for x0, y0, x1, y1 in P.TERRAIN_ZONES:
                    with self.subTest(palette=name, mode=mode, zone=(x0, y0, x1, y1)):
                        zone = set(np.unique(packed[y0 : y1 + 1, x0 : x1 + 1]).tolist())
                        self.assertLessEqual(zone, lowest)

    def test_contours_keep_clear_of_every_text_zone(self):
        folder = assets.DRAW_DIR / "terrain"
        for name, modes in P.TERRAIN.items():
            for mode, pal in zip(("Light", "Dark"), modes, strict=True):
                packed = packed_pixels(folder / f"Terrain{name}{mode}.png")
                paper = {pal[0], pal[1]}
                for x0, y0, x1, y1 in P.TERRAIN_ZONES:
                    with self.subTest(palette=name, mode=mode, zone=(x0, y0, x1, y1)):
                        zone = set(np.unique(packed[y0 : y1 + 1, x0 : x1 + 1]).tolist())
                        self.assertLessEqual(zone, paper)


if __name__ == "__main__":
    unittest.main()
