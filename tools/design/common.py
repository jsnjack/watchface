"""Shared pieces for the concept renders: scenarios, fonts, icons, battery glyphs.

Every drawing function here uses only Canvas calls that exist on Dc, so the
Monkey C port in source/render/ follows the same steps.
"""

from __future__ import annotations

import math
import sys
from dataclasses import dataclass
from functools import cache
from pathlib import Path

TOOLS = Path(__file__).resolve().parent.parent
ROOT = TOOLS.parent
sys.path.insert(0, str(TOOLS))

import fontgen
from mip import BmFont, Canvas

FONT_DIR = ROOT / "design" / "_fonts"


@cache
def font(fid: str) -> BmFont:
    if not (FONT_DIR / f"{fid}.fnt").exists():
        fontgen.build_all(FONT_DIR)
    return BmFont(FONT_DIR / f"{fid}.fnt")


# ---------------------------------------------------------------- scenarios
# Weather icon classes (the Monkey C code maps Weather.CONDITION_* to these)
CLEAR, PARTLY, CLOUDY, RAIN, SNOW, THUNDER, FOG, NONE = range(8)
COND_NAMES = ["clear", "partly cloudy", "cloudy", "rain", "snow", "thunder", "fog", "no data"]

# Day phases used by Horizon (and by auto light/dark)
DAWN, DAY, DUSK, NIGHT = range(4)
PHASE_NAMES = ["dawn", "day", "dusk", "night"]


@dataclass
class Scenario:
    key: str
    hour: int
    minute: int
    weekday: str
    day: int
    month: str
    temp: int | None
    cond: int
    battery: int
    phase: int
    label: str

    @property
    def hh(self):
        return f"{self.hour:02d}"

    @property
    def mm(self):
        return f"{self.minute:02d}"

    @property
    def time(self):
        return f"{self.hh}:{self.mm}"

    @property
    def temp_text(self):
        return "--°" if self.temp is None else f"{self.temp}°C"

    @property
    def is_night(self):
        return self.phase == NIGHT


SCENARIOS = [
    Scenario("day", 10, 24, "Tue", 27, "Apr", 18, PARTLY, 84, DAY, "10:24 · partly cloudy · 84%"),
    Scenario("dawn", 6, 41, "Sat", 14, "Mar", 4, FOG, 52, DAWN, "06:41 · fog · 52%"),
    Scenario("dusk", 19, 58, "Fri", 4, "Jul", 23, CLEAR, 31, DUSK, "19:58 · clear · 31%"),
    Scenario("rain", 14, 5, "Wed", 21, "Oct", 11, RAIN, 100, DAY, "14:05 · rain · 100%"),
    Scenario("night", 23, 12, "Sun", 6, "Dec", -3, SNOW, 9, NIGHT, "23:12 · snow · 9% (low)"),
    Scenario("nodata", 8, 0, "Mon", 1, "Jan", None, NONE, 67, DAY, "08:00 · weather unavailable"),
]
HERO = SCENARIOS[0]


# ------------------------------------------------------------------- icons
def cloud(c: Canvas, cx, cy, s):
    """Filled cloud glyph centred on (cx, cy) in a box ~s wide."""
    c.fill_circle(cx - s * 0.20, cy + s * 0.04, s * 0.20)
    c.fill_circle(cx + s * 0.04, cy - s * 0.10, s * 0.27)
    c.fill_circle(cx + s * 0.28, cy + s * 0.06, s * 0.18)
    c.fill_rounded_rect(int(cx - s * 0.40), int(cy + s * 0.02), int(s * 0.86), int(s * 0.22), int(s * 0.11))


def sun(c: Canvas, cx, cy, s):
    c.fill_circle(cx, cy, s * 0.22)
    for i in range(8):
        a = i * math.pi / 4
        c.fill_circle(cx + math.cos(a) * s * 0.40, cy + math.sin(a) * s * 0.40, max(1.2, s * 0.065))


def moon(c: Canvas, cx, cy, s, bg):
    fg = c.fg
    c.fill_circle(cx, cy, s * 0.30)
    c.set_color(bg)
    c.fill_circle(cx + s * 0.16, cy - s * 0.10, s * 0.26)
    c.set_color(fg)


def weather_icon(c: Canvas, cx, cy, s, cond, ink, accent, bg, night=False):
    """Draw a weather glyph. ink = cloud colour, accent = sun/bolt/precip."""
    aa = c.aa
    c.set_aa(True)
    if cond == CLEAR:
        c.set_color(accent)
        if night:
            moon(c, cx, cy, s, bg)
        else:
            sun(c, cx, cy, s)
    elif cond == PARTLY:
        c.set_color(accent)
        if night:
            moon(c, cx + s * 0.16, cy - s * 0.16, s * 0.8, bg)
        else:
            sun(c, cx + s * 0.16, cy - s * 0.14, s * 0.78)
        # knock-out halo so the cloud reads as in front
        c.set_color(bg)
        cloud(c, cx - s * 0.06, cy + s * 0.12, s * 0.92 + 3)
        c.set_color(ink)
        cloud(c, cx - s * 0.06, cy + s * 0.12, s * 0.92)
    elif cond in (CLOUDY, RAIN, SNOW, THUNDER):
        dy = -s * 0.12 if cond != CLOUDY else 0
        c.set_color(ink)
        cloud(c, cx, cy + dy, s)
        c.set_color(accent)
        if cond == RAIN:
            for i in range(3):
                x = cx - s * 0.22 + i * s * 0.22
                y = cy + s * 0.30
                c.draw_line(x, y, x - 3, y + 5)
                c.draw_line(x + 1, y, x - 2, y + 5)
        elif cond == SNOW:
            for i in range(3):
                c.fill_circle(cx - s * 0.22 + i * s * 0.22, cy + s * 0.34 + (i % 2) * 2, 1.6)
        elif cond == THUNDER:
            x, y = cx + s * 0.02, cy + s * 0.18
            c.fill_polygon(
                [(x, y), (x - 5, y + 7), (x - 1, y + 7), (x - 3, y + 13), (x + 4, y + 4), (x, y + 4), (x + 2, y)]
            )
    elif cond == FOG:
        c.set_color(ink)
        for i, (w, off) in enumerate([(0.80, 0), (0.62, -0.08), (0.80, 0.04)]):
            c.fill_rounded_rect(int(cx - s * w / 2 + s * off), int(cy - s * 0.30 + i * s * 0.26), int(s * w), 3, 1)
    c.set_aa(aa)


def battery_glyph(c: Canvas, x, y, pct, ink, fill, bg, w=17, h=9):
    """Small horizontal battery: outline, nub and a fill proportional to pct.
    (x, y) is the top-left corner of the body."""
    c.set_color(ink)
    c.fill_rounded_rect(x, y, w, h, 2)
    c.fill_rect(x + w, y + h // 2 - 2, 2, 4)
    c.set_color(bg)
    c.fill_rect(x + 1, y + 1, w - 2, h - 2)
    c.set_color(fill)
    fw = max(1, round((w - 4) * pct / 100))
    c.fill_rect(x + 2, y + 2, fw, h - 4)


def low_battery(pct):
    return pct <= 15


def date_text(s: Scenario, style="short"):
    if style == "short":
        return f"{s.weekday} {s.day} {s.month}"
    if style == "upper":
        return f"{s.weekday.upper()} {s.day} {s.month.upper()}"
    if style == "comma":
        return f"{s.weekday}, {s.month} {s.day}"
    raise ValueError(style)
