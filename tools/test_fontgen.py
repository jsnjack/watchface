"""Tests for the bitmap font generator."""

import re
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import fontgen


def advances(fnt: Path) -> dict[str, int]:
    """Character -> xadvance from a BMFont text file."""
    out = {}
    for line in fnt.read_text().splitlines():
        m = re.match(r"char id=(\d+) .*xadvance=(-?\d+)", line)
        if m:
            out[chr(int(m.group(1)))] = int(m.group(2))
    return out


class FontgenTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        cls.out = Path(cls.tmp.name)
        cls.specs = {s.id: s for s in fontgen.FONTS}
        cls.meta = {fid: fontgen.build(cls.specs[fid], cls.out) for fid in ("HzTimeB", "TrTimeR", "HzText")}

    @classmethod
    def tearDownClass(cls):
        cls.tmp.cleanup()

    def test_time_digits_share_one_advance(self):
        for fid in ("HzTimeB", "TrTimeR"):
            adv = advances(self.out / f"{fid}.fnt")
            self.assertEqual(len({adv[d] for d in fontgen.DIGITS}), 1, fid)
            self.assertLess(adv[":"], adv["0"], fid)

    def test_time_fonts_hit_their_digit_height(self):
        for fid in ("HzTimeB", "TrTimeR"):
            self.assertEqual(self.meta[fid]["capHeight"], self.specs[fid].cap, fid)

    def test_text_font_has_every_character_the_faces_draw(self):
        adv = advances(self.out / "HzText.fnt")
        self.assertEqual(set(fontgen.TEXT) - set(adv), set())

    def test_cap_top_lies_inside_the_line_box(self):
        for fid, m in self.meta.items():
            self.assertGreaterEqual(m["capTop"], 0, fid)
            self.assertLessEqual(m["capTop"] + m["capHeight"], m["lineHeight"], fid)


if __name__ == "__main__":
    unittest.main()
