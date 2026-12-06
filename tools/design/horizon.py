"""Horizon concepts: date above, time, weather below, landscape in the lower third."""

from __future__ import annotations

import itertools

from common import (
    CLEAR,
    CLOUDY,
    DAWN,
    DAY,
    DUSK,
    FOG,
    NIGHT,
    NONE,
    PARTLY,
    RAIN,
    SNOW,
    THUNDER,
    Canvas,
    battery_glyph,
    date_text,
    font,
    low_battery,
    weather_icon,
)
from mip import JUSTIFY_CENTER, JUSTIFY_LEFT, checker, hatch


# ------------------------------------------------------------------ geometry
def spline(ctrl, step=8, x0=-4, x1=264):
    """Catmull-Rom through art-directed control points, sampled every `step` px."""
    pts = [ctrl[0], *list(ctrl), ctrl[-1]]
    out = []
    for x in range(x0, x1 + 1, step):
        for i in range(1, len(pts) - 2):
            if pts[i][0] <= x <= pts[i + 1][0]:
                p0, p1, p2, p3 = pts[i - 1], pts[i], pts[i + 1], pts[i + 2]
                t = (x - p1[0]) / max(1, (p2[0] - p1[0]))
                y = 0.5 * (
                    (2 * p1[1])
                    + (-p0[1] + p2[1]) * t
                    + (2 * p0[1] - 5 * p1[1] + 4 * p2[1] - p3[1]) * t * t
                    + (-p0[1] + 3 * p1[1] - 3 * p2[1] + p3[1]) * t * t * t
                )
                out.append((x, round(y)))
                break
    return out


def closed(top, bottom=260):
    return [*top, (top[-1][0], bottom), (top[0][0], bottom)]


def ridge_top(poly):
    return poly[:-2]


def y_at(top, x):
    for (xa, ya), (xb, yb) in itertools.pairwise(top):
        if xa <= x <= xb:
            return ya + (yb - ya) * (x - xa) / (xb - xa)
    return top[-1][1]


# Layered ridges far -> near (exported to Monkey C by tools/export_geometry.py).
# The centre stays below y=160 so the weather line above stays clear.
RIDGE_CTRL = [
    [(-4, 186), (40, 176), (96, 180), (150, 168), (196, 150), (236, 168), (264, 176)],  # far: broad peak right
    [(-4, 170), (30, 172), (64, 182), (112, 194), (160, 188), (212, 196), (264, 184)],  # mid: rise on the left
    [(-4, 204), (50, 200), (100, 210), (150, 206), (200, 200), (264, 210)],  # low ridge
    [(-4, 214), (40, 218), (90, 224), (130, 226), (170, 224), (220, 216), (264, 212)],  # near: cradles battery
]
RIDGES = [closed(spline(c)) for c in RIDGE_CTRL]

# ---------------------------------------------------------------- palettes
# Each phase: sky (top, low, glow), ridges far->near, sun, mist, battery text colour.
LIGHT = {
    DAWN: {
        "top": (0xFFFFFF, 0xFFFFAA),
        "low": 0xFFFFAA,
        "glow": 0xFFAAAA,
        "ridges": [0xFFAAAA, 0xAA55AA, 0x550055, 0x000055],
        "sun": 0xFF5500,
        "mist": 0xFFFFFF,
    },
    DAY: {
        "top": (0xFFFFFF, 0xFFFFAA),
        "low": 0xFFFFAA,
        "glow": None,
        "ridges": [0xAAAAFF, 0x5555AA, 0x0000AA, 0x000055],
        "sun": 0xFFAA00,
        "mist": 0xFFFFFF,
    },
    DUSK: {
        "top": (0xFFFFFF, 0xFFFFAA),
        "low": 0xFFFFAA,
        "glow": 0xFFAA55,
        "ridges": [0xFFAA55, 0xAA5555, 0x550055, 0x000055],
        "sun": 0xFF5500,
        "mist": 0xFFFFFF,
    },
    NIGHT: {
        "top": (0xFFFFFF, 0xAAAAFF),
        "low": 0xAAAAFF,
        "glow": None,
        "ridges": [0x5555AA, 0x0000AA, 0x000055, 0x000000],
        "sun": 0xFFFFAA,
        "mist": 0xFFFFFF,
    },
}
DARK = {
    DAWN: {
        "top": (0x000055, 0x000000),
        "low": 0x000055,
        "glow": 0xAA5555,
        "ridges": [0xAA5555, 0x550055, 0x000055, 0x000000],
        "sun": 0xFF5500,
        "mist": 0x000055,
    },
    DAY: {
        "top": (0x000055, 0x000000),
        "low": 0x000055,
        "glow": None,
        "ridges": [0x5555AA, 0x005555, 0x000055, 0x000000],
        "sun": 0xFFAA00,
        "mist": 0x000055,
    },
    DUSK: {
        "top": (0x000055, 0x000000),
        "low": 0x000055,
        "glow": 0xAA5500,
        "ridges": [0xAA5500, 0x550055, 0x000055, 0x000000],
        "sun": 0xFFAA00,
        "mist": 0x000055,
    },
    NIGHT: {
        "top": (0x000055, 0x000000),
        "low": 0x000055,
        "glow": None,
        "ridges": [0x5555AA, 0x000055, 0x000000, 0x000000],
        "sun": 0xFFFFAA,
        "mist": 0x000055,
    },
}


def ink(dark):
    return {
        "text": 0xFFFFFF if dark else 0x000055,
        "soft": 0xAAAAFF if dark else 0x5555AA,
        "bg": 0x000055 if dark else 0xFFFFAA,
    }


def sky(c: Canvas, p):
    a, b = p["top"]
    c.clear(a)
    c.set_color(b)
    checker(c, 0, 0, 260, 260)  # ivory = 50/50 white + cream (navy + black in dark)
    if p["glow"] is not None:  # dawn/dusk glow: replace the other half of the checker
        c.set_color(p["glow"])
        checker(c, 0, 150, 260, 30, phase=1)


def sun_pos(phase):
    # sunrise on the right (east), sunset on the left (west), high at noon
    return {DAWN: (200, 170), DAY: (204, 146), DUSK: (60, 170), NIGHT: (58, 150)}[phase]


def text_block(
    c: Canvas,
    s,
    k,
    time_font="HzTimeB",
    date_y=44,
    time_y=66,
    wx_y=138,
    date_style="short",
    icon_ink=None,
    icon_accent=0xFFAA00,
    bg=None,
):
    ft, fd = font(time_font), font("HzText")
    c.set_color(k["text"])
    c.draw_text(130, date_y - fd.meta["capTop"], fd, date_text(s, date_style), JUSTIFY_CENTER)
    c.draw_text(131, time_y - ft.meta["capTop"], ft, s.time, JUSTIFY_CENTER)
    # weather: icon + temperature, centred as one group
    t = s.temp_text
    tw = fd.width(t)
    has_icon = s.cond != NONE
    gw = tw + (28 if has_icon else 0)
    x = 130 - gw // 2
    if has_icon:
        weather_icon(
            c,
            x + 11,
            wx_y + 6,
            22,
            s.cond,
            icon_ink or k["text"],
            icon_accent,
            bg if bg is not None else k["bg"],
            night=s.is_night,
        )
        x += 28
    c.set_color(k["text"])
    c.draw_text(x, wx_y - fd.meta["capTop"], fd, t, JUSTIFY_LEFT)


def mist_bands(c: Canvas, color, rows):
    """Japanese 'suyari-gasumi' cloud bands: long rounded bars."""
    c.set_color(color)
    for x, y, w in rows:
        c.fill_rounded_rect(x, y, w, 7, 3)


# --------------------------------------------------------------- H1 Mist
def h1(s, dark=False, dynamic=True):
    p = (DARK if dark else LIGHT)[s.phase if dynamic else DAY]
    k = ink(dark)
    c = Canvas()
    sky(c, p)
    c.set_aa(True)
    sx, sy = sun_pos(s.phase if dynamic else DAY)
    clouded = dynamic and s.cond in (CLOUDY, RAIN, SNOW, THUNDER, FOG)
    if not clouded:
        c.set_color(p["sun"])
        c.fill_circle(sx, sy, 15)
        if s.phase == NIGHT:
            c.set_color(p["low"])
            c.fill_circle(sx + 7, sy - 4, 13)
    if dark and dynamic:
        c.set_color(0xFFFFFF)
        for x, y in [(40, 120), (210, 108), (180, 132), (88, 104), (226, 140), (30, 150)]:
            c.draw_point(x, y)
    # ridges with mist at the foot of each layer
    for i, poly in enumerate(RIDGES):
        c.set_color(p["ridges"][i])
        c.fill_polygon(poly)
        if i < 2:
            nxt = min(y for _, y in ridge_top(RIDGES[i + 1]))
            c.set_color(p["top"][1] if not dark else p["top"][0])
            checker(c, 0, nxt - 2, 260, 40)
    if dynamic and s.cond in (PARTLY, CLOUDY, RAIN, SNOW, THUNDER, FOG):
        bands = [(150, 170, 64), (186, 178, 44)] if s.cond == PARTLY else [(24, 164, 84), (140, 172, 96), (70, 184, 70)]
        mist_bands(c, 0xFFFFFF if not dark else 0x5555AA, bands)
    if dynamic and s.cond in (RAIN, THUNDER):
        c.set_color(p["ridges"][1])
        hatch(c, 40, 176, 180, 14, step=4)
    if dynamic and s.cond == FOG:
        c.set_color(p["mist"])
        checker(c, 0, 176, 260, 34)
    # battery on the near ridge
    near = p["ridges"][-1]
    bt = font("HzSmall")
    txt = f"{s.battery}%"
    tw = bt.width(txt)
    x = 130 - (tw + 22) // 2
    lowc = 0xFF5500 if low_battery(s.battery) else (0xFFFFAA if not dark else 0xAAAAFF)
    battery_glyph(
        c, x, 232, s.battery, lowc if low_battery(s.battery) else (0xFFFFAA if not dark else 0xAAAAFF), lowc, near
    )
    c.set_color(0xFFFFAA if not dark else 0xAAAAFF)
    c.draw_text(x + 22, 231 - bt.meta["capTop"], bt, txt)
    c.set_aa(False)
    text_block(c, s, k, bg=p["low"], icon_accent=0xFF5500 if not dark else 0xFFAA00)
    return c


# --------------------------------------------------------------- H2 Poster
PEAKS = [  # (apex x, apex y, left foot x, right foot x): faceted peaks, back to front
    (186, 166, 96, 300),
    (72, 160, -40, 150),
]
POSTER = {  # light mode, per phase: sky colours, sun, peak lit/shade (back, front), foothill, lake
    DAWN: {
        "sky": (0xFFFFFF, 0xFFFFAA),
        "sun": 0xFF5500,
        "lit": [0xFFAAAA, 0xAAAAFF],
        "shade": [0xAA5555, 0x5555AA],
        "hill": 0x550055,
        "lake": 0x000055,
        "line": 0xAA55AA,
    },
    DAY: {
        "sky": (0xFFFFFF, 0xFFFFAA),
        "sun": 0xFFAA00,
        "lit": [0xAAFFFF, 0xAAAAFF],
        "shade": [0x55AAAA, 0x5555AA],
        "hill": 0x005555,
        "lake": 0x000055,
        "line": 0x5555AA,
    },
    DUSK: {
        "sky": (0xFFFFFF, 0xFFFFAA),
        "sun": 0xFF5500,
        "lit": [0xFFAA55, 0xFFAAAA],
        "shade": [0xAA5500, 0xAA5555],
        "hill": 0x550000,
        "lake": 0x000055,
        "line": 0xAA5555,
    },
    NIGHT: {
        "sky": (0xFFFFFF, 0xAAAAFF),
        "sun": 0xFFFFFF,
        "lit": [0x5555AA, 0xAAAAFF],
        "shade": [0x000055, 0x5555AA],
        "hill": 0x000055,
        "lake": 0x000000,
        "line": 0x5555AA,
    },
}
POSTER_DARK = {
    "sky": (0x000055, 0x000000),
    "lit": [0x5555AA, 0x0000AA],
    "shade": [0x000055, 0x000055],
    "hill": 0x000000,
    "lake": 0x000000,
    "line": 0x0000AA,
}


def h2(s, dark=False, dynamic=True):
    phase = s.phase if dynamic else DAY
    p = dict(POSTER[phase])
    if dark:
        p.update(POSTER_DARK)
    k = ink(dark)
    a, b = p["sky"]
    c = Canvas(a)
    c.set_color(b)
    checker(c, 0, 0, 260, 260)
    c.set_aa(True)
    # striped sun sitting in the valley; the cuts widen towards the horizon
    clouded = dynamic and s.cond in (CLOUDY, RAIN, SNOW, THUNDER, FOG)
    if not clouded:
        c.set_color(p["sun"])
        c.fill_circle(132, 200, 40)
        y, gap = 182, 1
        while y < 216:
            c.set_color(a)
            c.fill_rect(88, y, 90, gap)
            c.set_color(b)
            checker(c, 88, y, 90, gap)
            y += 7
            gap += 1
    for i, (ax, ay, lx, rx) in enumerate(PEAKS):
        c.set_color(p["lit"][i])
        c.fill_polygon([(ax, ay), (ax - 6, 214), (lx, 214)])
        c.set_color(p["shade"][i])
        c.fill_polygon([(ax, ay), (rx, 214), (ax - 6, 214)])
    if dynamic and (s.cond == SNOW or phase == DAWN):
        c.set_color(0xFFFFFF if not dark else 0xAAAAFF)
        ax, ay = PEAKS[1][:2]
        c.fill_polygon([(ax, ay), (ax + 13, ay + 15), (ax + 5, ay + 12), (ax - 1, ay + 17), (ax - 8, ay + 12)])
    # foothill band and lake
    c.set_color(p["hill"])
    c.fill_polygon([(-4, 206), (60, 214), (140, 210), (210, 214), (264, 204), (264, 222), (-4, 222)])
    c.set_color(p["lake"])
    c.fill_rect(0, 222, 260, 38)
    c.set_color(p["line"])
    for y, x0, x1 in [(244, 56, 92), (250, 150, 204), (238, 172, 196)]:
        c.fill_rect(x0, y, x1 - x0, 1)
    # battery: the shoreline bar
    acc = 0xFF5500 if low_battery(s.battery) else (0xFFFFAA if not dark else 0xFFAA00)
    w = 110
    c.set_color(p["line"])
    c.fill_rect(75, 225, w, 2)
    c.set_color(acc)
    c.fill_rect(75, 225, max(2, round(w * s.battery / 100)), 2)
    bt = font("HzSmall")
    c.set_color(0xFFFFFF)
    c.draw_text(130, 231 - bt.meta["capTop"], bt, f"{s.battery}%", JUSTIFY_CENTER)
    if dynamic and s.cond in (PARTLY, CLOUDY, RAIN, THUNDER, FOG):
        c.set_color(0xFFFFFF if not dark else 0x5555AA)
        bands = [(150, 176, 60, 9)] if s.cond == PARTLY else [(140, 172, 80, 9), (30, 186, 70, 9), (120, 196, 60, 7)]
        for x, y, w2, h2_ in bands:
            c.fill_rounded_rect(x, y, w2, h2_, 4)
    if dynamic and s.cond in (RAIN, THUNDER):
        c.set_color(p["line"])
        hatch(c, 60, 182, 140, 26, step=5)
    c.set_aa(False)
    text_block(
        c,
        s,
        k,
        date_style="upper",
        date_y=42,
        time_y=62,
        wx_y=134,
        bg=b,
        icon_accent=0xFF5500 if not dark else 0xFFAA00,
    )
    return c


# --------------------------------------------------------------- H3 Line
def polyline(c, pts, width=1):
    for (xa, ya), (xb, yb) in itertools.pairwise(pts):
        for d in range(width):
            c.draw_line(xa, ya + d, xb, yb + d)


def h3(s, dark=False, dynamic=True):
    phase = s.phase if dynamic else DAY
    bg_a, bg_b = (0x000055, 0x000000) if dark else (0xFFFFFF, 0xFFFFAA)
    c = Canvas(bg_a)
    c.set_color(bg_b)
    checker(c, 0, 0, 260, 260)
    k = ink(dark)
    k["bg"] = bg_b
    lines = [0xAAAAAA, 0x5555AA, 0x000055] if not dark else [0x555555, 0x5555AA, 0xAAAAFF]
    acc = {DAWN: 0xFF5500, DAY: 0xFF5500, DUSK: 0xFF5500, NIGHT: 0xAA55FF}[phase]
    if dark:
        acc = 0xFFAA00
    if low_battery(s.battery):
        acc = 0xFF0000 if not dark else 0xFF5500
    # sun as two concentric rings
    sx, sy = sun_pos(phase)
    c.set_aa(True)
    if not (dynamic and s.cond in (CLOUDY, RAIN, SNOW, THUNDER, FOG)):
        c.set_color(acc if phase != NIGHT else lines[1])
        c.set_pen(2)
        c.draw_circle(sx, sy, 11)
        c.set_pen(1)
        c.draw_circle(sx, sy, 17)
    c.set_aa(False)
    tops = [ridge_top(r) for r in (RIDGES[0], RIDGES[1], RIDGES[3])]
    tops = [[(x, y - 4) for x, y in t] for t in tops]
    for i, t in enumerate(tops[:2]):
        c.set_color(lines[i])
        polyline(c, t, 1)
    # near ridge = battery trail: accent up to pct of the visible width
    near = tops[2]
    x_start, x_end = 18, 242
    x_cut = x_start + (x_end - x_start) * s.battery / 100
    left = [(x, y) for x, y in near if x <= x_cut] + [(x_cut, y_at(near, x_cut))]
    right = [(x_cut, y_at(near, x_cut))] + [(x, y) for x, y in near if x > x_cut]
    c.set_color(lines[2])
    polyline(c, [(round(x), round(y)) for x, y in right], 2)
    c.set_color(acc)
    polyline(c, [(round(x), round(y)) for x, y in left], 2)
    c.set_aa(True)
    my = y_at(near, x_cut)
    c.fill_circle(x_cut, my + 1, 4)
    c.set_aa(False)
    bt = font("HzSmall")
    txt = f"{s.battery}%"
    tx = min(max(x_cut, 86), 174)
    c.set_color(k["text"])
    c.draw_text(round(tx), round(my) + 9, bt, txt, JUSTIFY_CENTER)
    if dynamic and s.cond in (RAIN,):
        c.set_color(lines[1])
        hatch(c, 40, 176, 180, 14, step=5)
    text_block(
        c,
        s,
        k,
        time_font="HzTimeR",
        date_style="upper",
        bg=bg_b,
        icon_accent=acc if s.cond in (CLEAR, PARTLY) else lines[1],
        icon_ink=k["text"],
    )
    return c


CONCEPTS = [
    (
        "H1",
        "Horizon · Mist",
        (
            "Layered ridges fade into ukiyo-e mist bands; the sun rises on the right and sets on the left; "
            "cloud bands roll in with the forecast. Battery sits on the near ridge."
        ),
        h1,
    ),
    (
        "H2",
        "Horizon · Poster",
        (
            "Swiss travel-poster geometry: faceted peaks with a lit and a shaded face, a striped sun, "
            "and a lake whose shoreline is the battery bar."
        ),
        h2,
    ),
    (
        "H3",
        "Horizon · Line",
        (
            "Monoline landscape on ivory. The front ridge is the battery gauge: it is drawn in the "
            "accent colour up to the charge level, where a marker carries the percentage."
        ),
        h3,
    ),
]
