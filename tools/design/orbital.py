"""Orbital concepts: stacked time left, date + weather right, battery follows the bezel."""

from __future__ import annotations

import math

from common import (
    NONE,
    Canvas,
    font,
    low_battery,
    weather_icon,
)
from mip import JUSTIFY_CENTER, JUSTIFY_LEFT, JUSTIFY_RIGHT, checker

CX = CY = 130


def polar(r, deg):
    """Dc angle convention: 0 = 3 o'clock, 90 = 12 o'clock, counter-clockwise."""
    a = math.radians(deg)
    return CX + r * math.cos(a), CY - r * math.sin(a)


def battery_deg(pct):
    """Clockwise from 12 o'clock."""
    return 90 - 360 * pct / 100


def tick(c: Canvas, deg, r0, r1, w):
    """A radial tick as a thin quad (Monkey C: fillPolygon with 4 points)."""
    a = math.radians(deg)
    dx, dy = math.cos(a), -math.sin(a)
    nx, ny = -dy * w / 2, dx * w / 2
    x0, y0 = CX + dx * r0, CY + dy * r0
    x1, y1 = CX + dx * r1, CY + dy * r1
    c.fill_polygon([(x0 + nx, y0 + ny), (x1 + nx, y1 + ny), (x1 - nx, y1 - ny), (x0 - nx, y0 - ny)])


def stacked_time(c, s, x_right, top, hours_font, minutes_font, gap, hc, mc):
    fh, fm = font(hours_font), font(minutes_font)
    c.set_color(hc)
    c.draw_text(x_right, top - fh.meta["capTop"], fh, s.hh, JUSTIFY_RIGHT)
    c.set_color(mc)
    y2 = top + fh.meta["capHeight"] + gap
    c.draw_text(x_right, y2 - fm.meta["capTop"], fm, s.mm, JUSTIFY_RIGHT)
    return y2 + fm.meta["capHeight"]


def right_column(c, s, x, top, bottom, ink, soft, accent, bg, style="words"):
    fb, ft = font("OrTextB"), font("OrText")
    c.set_color(ink)
    if style == "words":
        c.draw_text(x, top - fb.meta["capTop"], fb, s.weekday, JUSTIFY_LEFT)
        c.set_color(soft)
        c.draw_text(x, top + 24 - ft.meta["capTop"], ft, f"{s.month} {s.day}", JUSTIFY_LEFT)
    else:  # "stack": WEEKDAY / big day / MONTH
        c.set_color(soft)
        c.draw_text(x, top - ft.meta["capTop"], ft, s.weekday.upper(), JUSTIFY_LEFT)
        c.set_color(ink)
        c.draw_text(x, top + 19 - fb.meta["capTop"], fb, f"{s.day} {s.month}", JUSTIFY_LEFT)
    # weather group anchored to the bottom of the minutes
    y_temp = bottom - fb.meta["capHeight"]
    if s.cond != NONE:
        weather_icon(c, x + 11, y_temp - 18, 22, s.cond, ink, accent, bg, night=s.is_night)
    c.set_color(ink)
    c.draw_text(x, y_temp - fb.meta["capTop"], fb, s.temp_text, JUSTIFY_LEFT)


THEMES = {
    "O1": {
        "bg": 0xFFFFFF,
        "ink": 0x000055,
        "soft": 0x5555AA,
        "track": 0xAAAAFF,
        "fill": 0xAA55FF,
        "knob": 0xFFAA55,
        "rule": 0xAAAAFF,
        "accent": 0xFF5500,
    },
    "O1d": {
        "bg": 0x000000,
        "ink": 0xFFFFFF,
        "soft": 0xAAAAFF,
        "track": 0x5555AA,
        "fill": 0xAA55FF,
        "knob": 0xFFAA55,
        "rule": 0x5555AA,
        "accent": 0xFFAA55,
    },
    "O2": {
        "bg": 0xFFFFFF,
        "ink": 0x000000,
        "soft": 0x555555,
        "track": 0xAAAAAA,
        "fill": 0x000000,
        "knob": 0xFF5500,
        "rule": 0xAAAAAA,
        "accent": 0xFF5500,
    },
    "O2d": {
        "bg": 0x000000,
        "ink": 0xFFFFFF,
        "soft": 0xAAAAAA,
        "track": 0x555555,
        "fill": 0xFFFFFF,
        "knob": 0xFF5500,
        "rule": 0x555555,
        "accent": 0xFFAA00,
    },
    "O3": {
        "bg": 0xFFFFFF,
        "bg2": 0xFFAA55,
        "ink": 0x000055,
        "soft": 0xAA5555,
        "track": 0xFFAAAA,
        "fill": 0x000055,
        "knob": 0xFF5500,
        "rule": 0xAA5555,
        "accent": 0xFF5500,
    },
    "O3d": {
        "bg": 0x000055,
        "bg2": 0x000000,
        "ink": 0xFFFFFF,
        "soft": 0xFFAAAA,
        "track": 0x5555AA,
        "fill": 0xFFAA55,
        "knob": 0xFF5500,
        "rule": 0x5555AA,
        "accent": 0xFFAA55,
    },
}


def low_fill(t, pct):
    return 0xFF0000 if low_battery(pct) and t["bg"] in (0xFFFFFF,) else (0xFF5500 if low_battery(pct) else t["fill"])


# --------------------------------------------------------------- O1 Halo
def o1(s, dark=False, dynamic=True):
    t = THEMES["O1d" if dark else "O1"]
    c = Canvas(t["bg"])
    c.set_aa(True)
    # hairline track + thick progress arc from 12 o'clock clockwise
    c.set_color(t["track"])
    c.set_pen(1)
    c.draw_circle(CX, CY, 121)
    end = battery_deg(s.battery)
    c.set_color(low_fill(t, s.battery))
    c.set_pen(7)
    if s.battery > 0:
        c.draw_arc(CX, CY, 121, True, 90, end)
    # round caps + knob at the current level
    c.fill_circle(*polar(121, 90), 3.5)
    kx, ky = polar(121, end)
    c.set_color(t["bg"])
    c.fill_circle(kx, ky, 8)
    c.set_color(t["knob"])
    c.fill_circle(kx, ky, 6)
    c.set_aa(False)
    # battery % at the top, inside the ring
    fs = font("OrText")
    c.set_color(t["ink"])
    c.draw_text(CX, 24 - fs.meta["capTop"], fs, f"{s.battery}%", JUSTIFY_CENTER)
    bottom = stacked_time(c, s, 150, 62, "OrTimeB", "OrTimeB", 10, t["ink"], t["ink"])
    c.set_color(t["rule"])
    c.fill_rect(160, 70, 1, bottom - 76)
    right_column(c, s, 170, 72, bottom - 6, t["ink"], t["soft"], t["accent"], t["bg"])
    return c


# --------------------------------------------------------------- O2 Orbit
def o2(s, dark=False, dynamic=True):
    t = THEMES["O2d" if dark else "O2"]
    c = Canvas(t["bg"])
    c.set_aa(True)
    lit = round(60 * s.battery / 100)
    for i in range(60):
        deg = 90 - i * 6
        if i < lit:
            c.set_color(low_fill(t, s.battery))
            tick(c, deg, 112 if i % 5 == 0 else 115, 126, 2.4)
        else:
            c.set_color(t["track"])
            tick(c, deg, 120 if i % 5 else 116, 126, 1.6)
    # the planet sits on the orbit at the current level
    px, py = polar(120, battery_deg(s.battery))
    c.set_color(t["bg"])
    c.fill_circle(px, py, 8)
    c.set_color(t["knob"])
    c.fill_circle(px, py, 5.5)
    c.set_aa(False)
    fs = font("OrTextB")
    c.set_color(t["ink"])
    c.draw_text(CX, 30 - fs.meta["capTop"], fs, f"{s.battery}%", JUSTIFY_CENTER)
    bottom = stacked_time(c, s, 150, 64, "OrTimeB", "OrTimeR", 8, t["ink"], t["ink"])
    right_column(c, s, 166, 74, bottom - 4, t["ink"], t["soft"], t["accent"], t["bg"], style="stack")
    return c


# --------------------------------------------------------------- O3 Cells
def o3(s, dark=False, dynamic=True):
    t = THEMES["O3d" if dark else "O3"]
    c = Canvas(t["bg"])
    c.set_color(t["bg2"])
    checker(c, 0, 0, 260, 260)
    c.set_aa(True)
    # 270-degree segmented gauge, open at the bottom (7:30 -> 4:30 clockwise)
    cells, span, gap = 15, 270, 4
    step = span / cells
    lit = math.ceil(cells * s.battery / 100 - 1e-9)
    c.set_pen(8)
    for i in range(cells):
        a0 = 225 - i * step
        a1 = a0 - step + gap
        c.set_color(low_fill(t, s.battery) if i < lit else t["track"])
        c.draw_arc(CX, CY, 120, True, a0, a1)
    c.set_aa(False)
    fs = font("OrTextB")
    c.set_color(t["ink"])
    c.draw_text(CX, 226 - fs.meta["capTop"], fs, f"{s.battery}%", JUSTIFY_CENTER)
    stacked_time(c, s, 150, 58, "OrTimeB", "OrTimeR", 8, t["ink"], t["ink"])
    fb = font("OrTextB")
    # date group, rule, weather group
    x = 166
    c.set_color(t["ink"])
    c.draw_text(x, 62 - fb.meta["capTop"], fb, s.weekday, JUSTIFY_LEFT)
    ft = font("OrText")
    c.set_color(t["soft"])
    c.draw_text(x, 84 - ft.meta["capTop"], ft, f"{s.day} {s.month}", JUSTIFY_LEFT)
    c.set_color(t["rule"])
    c.fill_rect(x, 114, 52, 1)
    if s.cond != NONE:
        weather_icon(c, x + 11, 136, 22, s.cond, t["ink"], t["accent"], t["bg2"], night=s.is_night)
    c.set_color(t["ink"])
    c.draw_text(x, 156 - fb.meta["capTop"], fb, s.temp_text, JUSTIFY_LEFT)
    return c


CONCEPTS = [
    (
        "O1",
        "Orbital · Halo",
        (
            "A thick lavender arc on a hairline track runs clockwise from 12 o'clock; a peach knob "
            "marks the charge. Hours and minutes in one weight, a hairline divider, date over weather."
        ),
        o1,
    ),
    (
        "O2",
        "Orbital · Orbit",
        (
            "Sixty dial ticks fill clockwise with the charge and an orange planet sits on the orbit "
            "at the current level. Black, white and one accent; bold hours over regular minutes."
        ),
        o2,
    ),
    (
        "O3",
        "Orbital · Cells",
        (
            "Fifteen battery cells on a 270° gauge, open at the bottom where the percentage sits. "
            "Warm peach-tinted paper, bold hours over light minutes, a short rule between date and weather."
        ),
        o3,
    ),
]
