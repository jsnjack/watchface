"""Terrain concepts: topographic contours frame a plateau that holds the information.

The height field is flattened under the text ("plateau"), so contour lines
wrap around the information instead of crossing it, and a hard mask removes
any contour pixel within 4 px of a text box.
"""

from __future__ import annotations

import math
from functools import cache

import numpy as np
from common import (
    NONE,
    Canvas,
    battery_glyph,
    font,
    low_battery,
    weather_icon,
)
from mip import JUSTIFY_CENTER, JUSTIFY_LEFT, JUSTIFY_RIGHT, checker

N = 260
YY, XX = np.mgrid[0:N, 0:N].astype(np.float32)


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def rect_dist(x0, y0, x1, y1):
    dx = np.maximum(np.maximum(x0 - XX, XX - x1), 0)
    dy = np.maximum(np.maximum(y0 - YY, YY - y1), 0)
    return np.hypot(dx, dy)


# Tight text boxes per layout (x0, y0, x1, y1); contours break 5 px around them,
# the way maps break contour lines around labels.
ZONES_T1 = ((98, 24, 162, 42), (40, 58, 148, 124), (40, 130, 148, 196), (156, 68, 232, 106), (88, 208, 172, 232))


def noise(seed, scale=1.0, octaves=((0.035, 1.0), (0.08, 0.45))):
    rng = np.random.default_rng(seed)
    out = np.zeros((N, N), np.float32)
    for k, a in octaves:
        for _ in range(3):
            th = rng.uniform(0, math.pi)
            out += a * np.sin((XX * math.cos(th) + YY * math.sin(th)) * k + rng.uniform(0, 6.28))
    return out * scale


@cache
def height(seed=7, zones=ZONES_T1, flatten=0.8, falloff=34):
    f = np.zeros((N, N), np.float32)
    hills = [
        (-30, 20, 80, 1.0),
        (280, 150, 70, 1.25),
        (30, 280, 70, 0.9),
        (220, 280, 50, 0.55),
        (200, -20, 50, 0.65),
        (-30, 170, 50, 0.7),
        (205, 165, 26, 0.35),
    ]
    for cx, cy, sg, amp in hills:
        f += amp * np.exp(-((XX - cx) ** 2 + (YY - cy) ** 2) / (2 * sg * sg))
    f += noise(seed, 0.035)
    d = np.min(np.stack([rect_dist(*z) for z in zones]), axis=0)
    dn = d + noise(seed + 1, 2.2)  # organic falloff around the labels
    m = (1 - smoothstep(0, falloff, dn)) * flatten
    iv = 0.06
    plateau = float(np.median(f[d <= 0]))
    f = f * (1 - m) + plateau * m
    return f, iv, d  # d is the true distance: the hard mask uses it


def drop_small(mask, min_px=14):
    """Remove connected fragments (8-connectivity) smaller than min_px."""
    h, w = mask.shape
    seen = np.zeros_like(mask)
    out = mask.copy()
    ys, xs = np.nonzero(mask)
    for y0, x0 in zip(ys, xs, strict=False):
        if seen[y0, x0]:
            continue
        stack, comp = [(y0, x0)], []
        seen[y0, x0] = True
        while stack:
            y, x = stack.pop()
            comp.append((y, x))
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    yy, xx = y + dy, x + dx
                    if 0 <= yy < h and 0 <= xx < w and mask[yy, xx] and not seen[yy, xx]:
                        seen[yy, xx] = True
                        stack.append((yy, xx))
        if len(comp) < min_px:
            for y, x in comp:
                out[y, x] = False
    return out


def contour_pixels(f, iv, d, pad=5):
    q = np.floor(f / iv).astype(np.int32)
    e = np.zeros_like(q, bool)
    e[:, 1:] |= q[:, 1:] != q[:, :-1]
    e[1:, :] |= q[1:, :] != q[:-1, :]
    index = np.zeros_like(e)
    hi = np.maximum(q, np.roll(q, 1, 1))
    index[:, 1:] |= (q[:, 1:] != q[:, :-1]) & (hi[:, 1:] % 4 == 0)
    hi = np.maximum(q, np.roll(q, 1, 0))
    index[1:, :] |= (q[1:, :] != q[:-1, :]) & (hi[1:, :] % 4 == 0)
    # index contours are 2 px: add the pixel below/right
    idx2 = index.copy()
    idx2[1:, :] |= index[:-1, :]
    keep = d > pad
    return drop_small(e & keep), drop_small(idx2 & keep), q


def paint_mask(c: Canvas, mask, color):
    c.px[mask] = np.array([(color >> 16) & 255, (color >> 8) & 255, color & 255], np.float32)


THEMES = {
    "T1": {
        "bg": (0xFFFFFF, 0xFFFFAA),
        "line": 0xAAFFAA,
        "line2": 0x55AA55,
        "index": 0x55AA55,
        "ink": 0x005500,
        "soft": 0x55AA55,
        "accent": 0xFFAA00,
    },
    "T1d": {
        "bg": (0x000000, 0x000000),
        "line": 0x005500,
        "line2": 0x005500,
        "index": 0x55AA55,
        "ink": 0xAAFFAA,
        "soft": 0x55AA55,
        "accent": 0xFFAA00,
    },
}


def time_stack(c, s, x_right, top, fid_h, fid_m, gap, ink):
    fh, fm = font(fid_h), font(fid_m)
    c.set_color(ink)
    c.draw_text(x_right, top - fh.meta["capTop"], fh, s.hh, JUSTIFY_RIGHT)
    y2 = top + fh.meta["capHeight"] + gap
    c.draw_text(x_right, y2 - fm.meta["capTop"], fm, s.mm, JUSTIFY_RIGHT)
    return y2 + fm.meta["capHeight"]


def battery_top(c, s, y, ink, bg, fill=None):
    fb = font("TrTextB")
    txt = f"{s.battery}%"
    w = fb.width(txt) + 24
    x = 130 - w // 2
    low = low_battery(s.battery)
    battery_glyph(c, x, y + 3, s.battery, ink, 0xFF0000 if low else (fill or ink), bg)
    c.set_color(ink)
    c.draw_text(x + 24, y - fb.meta["capTop"], fb, txt)


def weather_bottom(c, s, y, ink, accent, bg):
    fb = font("TrTextB")
    t = s.temp_text
    gw = fb.width(t) + (28 if s.cond != NONE else 0)
    x = 130 - gw // 2
    if s.cond != NONE:
        weather_icon(c, x + 11, y + 7, 22, s.cond, ink, accent, bg, night=s.is_night)
        x += 28
    c.set_color(ink)
    c.draw_text(x, y - fb.meta["capTop"], fb, t)


def date_side(c, s, x, y, ink, soft, upper=False):
    fb, fl = font("TrTextB"), font("TrLabel")
    c.set_color(soft)
    c.draw_text(x, y - fl.meta["capTop"], fl, s.weekday.upper(), JUSTIFY_LEFT)
    c.set_color(ink)
    c.draw_text(x, y + 16 - fb.meta["capTop"], fb, f"{s.day} {s.month}", JUSTIFY_LEFT)


# --------------------------------------------------------------- T1 Survey
def t1(s, dark=False, dynamic=True):
    t = THEMES["T1d" if dark else "T1"]
    c = Canvas(t["bg"][0])
    c.set_color(t["bg"][1])
    checker(c, 0, 0, 260, 260)
    f, iv, d = height()
    e, idx, q = contour_pixels(f, iv, d)
    # depth: lines get darker with elevation band
    lvl = q % 8
    paint_mask(c, e & (lvl < 3), t["line"])
    paint_mask(c, e & (lvl >= 3), t["line2"])
    paint_mask(c, idx, t["index"])
    bg = t["bg"][1]
    battery_top(c, s, 28, t["ink"], bg)
    time_stack(c, s, 147, 59, "TrTimeB", "TrTimeB", 7, t["ink"])
    c.set_color(t["soft"])
    c.fill_rect(152, 70, 1, 34)
    date_side(c, s, 158, 72, t["ink"], t["soft"])
    weather_bottom(c, s, 212, t["ink"], t["accent"], bg)
    return c


# --------------------------------------------------------------- T2 Hypsometric
RAMP_LIGHT = [  # (base, checker overlay or None) from valley to summit
    (0xFFFFAA, None),
    (0xFFFFAA, 0xAAFFAA),
    (0xAAFFAA, None),
    (0xAAFFAA, 0x55AA55),
    (0x55AA55, None),
    (0x55AA55, 0x005500),
    (0x005500, None),
]
RAMP_DARK = [
    (0x000000, None),
    (0x000000, 0x005500),
    (0x005500, None),
    (0x005500, 0x55AA55),
    (0x55AA55, None),
    (0x55AA55, 0xAAFFAA),
    (0xAAFFAA, None),
]


BANDS = 7
# Extra clearing around the text, varying along the edge so it looks worn, not cut (px).
CLEAR_WOBBLE = 6


def relief(zones, clear=0.0, falloff=34, spacing=2.2):
    """Height bands 0..BANDS-1 (0 = the plateau around the text) and the contour mask
    between bands. `falloff` is how far the plateau flattening reaches (px) and `spacing`
    the band height in contour intervals. With `clear`, every pixel within clear px of a
    zone, and within up to CLEAR_WOBBLE px more along an irregular edge, is band 0."""
    f, iv, d = height(seed=3, zones=zones, flatten=0.9, falloff=falloff)
    iv *= spacing
    q = np.floor(f / iv).astype(np.int32)
    plateau_q = int(np.median(q[d < 1]))
    band = np.clip(q - plateau_q, 0, BANDS - 1)
    band = np.where(q < plateau_q, np.clip(plateau_q - q, 0, BANDS - 1), band)
    if clear > 0:
        n = noise(8, 1.0)
        wobble = (n - n.min()) / (n.max() - n.min()) * CLEAR_WOBBLE
        band = np.where(d <= clear + wobble, 0, band)
    e, _, _ = contour_pixels(f, iv, d)
    return band, e & (band >= 2)


def paint_relief(c: Canvas, band, edges, ramp, contour):
    """Paints the bands with ramp [(base, overlay or None)] and the contours between them."""
    par = (XX - YY) % 2 == 0
    for i, (base, over) in enumerate(ramp):
        m = band == i
        paint_mask(c, m, base)
        if over is not None:
            paint_mask(c, m & par, over)
    paint_mask(c, edges, contour)


def t2(s, dark=False, dynamic=True):
    band, edges = relief(ZONES_T1)
    ramp = RAMP_DARK if dark else RAMP_LIGHT
    c = Canvas(ramp[0][0])
    # thin contour between bands, darker than both
    paint_relief(c, band, edges, ramp, 0x005500 if not dark else 0x000000)
    ink = 0x005500 if not dark else 0xAAFFAA
    soft = 0x55AA55
    bg = ramp[0][0]
    # battery as a spot height: summit triangle + value
    fb = font("TrTextB")
    txt = f"{s.battery}%"
    w = fb.width(txt) + 16
    x = 130 - w // 2
    c.set_aa(True)
    c.set_color(0xFF0000 if low_battery(s.battery) else ink)
    c.fill_polygon([(x + 5, 29), (x + 11, 40), (x - 1, 40)])
    c.set_aa(False)
    c.set_color(ink)
    c.draw_text(x + 16, 28 - fb.meta["capTop"], fb, txt)
    time_stack(c, s, 147, 59, "TrTimeB", "TrTimeR", 7, ink)
    date_side(c, s, 158, 72, ink, soft)
    weather_bottom(c, s, 212, ink, 0xFFAA00, bg)
    return c


# --------------------------------------------------------------- T3 Field map
def t3(s, dark=False, dynamic=True):
    bgc, grid, line, ink, _soft = (
        (0xFFFFFF, 0x55AA55, 0x55AA55, 0x005500, 0x55AA55)
        if not dark
        else (0x000000, 0x005500, 0x005500, 0xFFFFFF, 0x55AA55)
    )
    c = Canvas(bgc)
    zones = ((66, 24, 196, 42), (40, 58, 146, 196), (156, 66, 212, 124), (180, 146, 212, 182), (88, 208, 172, 232))
    f, iv, d = height(seed=11, zones=zones, flatten=0.6)
    e, idx, _ = contour_pixels(f, iv * 1.5, d)
    # dotted map grid every 32 px
    gmask = np.zeros((N, N), bool)
    for g in range(2, N, 32):
        gmask[g, ::2] = True
        gmask[::2, g] = True
    paint_mask(c, gmask & (d > 4), grid)
    paint_mask(c, e, line)
    paint_mask(c, idx, ink if not dark else 0x55AA55)
    # battery: segmented map scale bar (5 x 20%)
    fl = font("TrLabel")
    x0, y0, seg = 82, 30, 16
    lit = s.battery / 20
    for i in range(5):
        c.set_color(ink)
        c.fill_rect(x0 + i * seg, y0, seg, 6)
        if i + 1 > lit:
            frac = max(0.0, lit - i)
            c.set_color(bgc)
            c.fill_rect(x0 + i * seg + 1 + round((seg - 2) * frac), y0 + 1, seg - 2 - round((seg - 2) * frac), 4)
    if low_battery(s.battery):
        c.set_color(0xFF0000)
        c.fill_rect(x0 + 1, y0 + 1, max(2, round(seg * 5 * s.battery / 100) - 2), 4)
    c.set_color(ink)
    c.draw_text(x0 - 4, y0 - 1 - fl.meta["capTop"], fl, "0", JUSTIFY_RIGHT)
    c.draw_text(x0 + 5 * seg + 5, y0 - 1 - fl.meta["capTop"], fl, f"{s.battery}%", JUSTIFY_LEFT)
    time_stack(c, s, 146, 59, "TrTimeB", "TrTimeB", 7, ink)
    # date as a map legend entry
    fb = font("TrTextB")
    c.set_color(ink)
    c.draw_text(160, 72 - fl.meta["capTop"], fl, s.weekday.upper(), JUSTIFY_LEFT)
    c.draw_text(160, 88 - fb.meta["capTop"], fb, f"{s.day}", JUSTIFY_LEFT)
    c.draw_text(160, 110 - fl.meta["capTop"], fl, s.month.upper(), JUSTIFY_LEFT)
    # north arrow
    c.set_aa(True)
    c.fill_polygon([(196, 150), (202, 168), (196, 164), (190, 168)])
    c.set_aa(False)
    c.draw_text(196, 172 - fl.meta["capTop"], fl, "N", JUSTIFY_CENTER)
    weather_bottom(c, s, 214, ink, 0xFFAA00, bgc)
    return c


CONCEPTS = [
    (
        "T1",
        "Terrain · Survey",
        (
            "Contour lines on warm ivory wrap around a flat plateau that holds the information. "
            "Three greens give depth; every fourth line is a 2 px index contour."
        ),
        t1,
    ),
    (
        "T2",
        "Terrain · Relief",
        (
            "Hypsometric tints: elevation bands in seven greens (three solid, four dithered) rise "
            "towards the bezel. Battery is a map spot height: ▲ 84%."
        ),
        t2,
    ),
    (
        "T3",
        "Terrain · Field map",
        (
            "A field map on white: dotted grid, sparse contours, a north arrow, the date as a "
            "legend entry and the battery as a segmented scale bar."
        ),
        t3,
    ),
]
