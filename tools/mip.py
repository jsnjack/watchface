"""Pixel-accurate model of the Forerunner 255 display for design previews.

The FR255 has a 260x260 round MIP display with an ARGB2222 pixel format:
each of R, G, B has 4 levels (0x00, 0x55, 0xAA, 0xFF), so 64 colours.
There is no alpha blending for bitmaps. Anti-aliased primitives blend with the
pixel underneath and then land on the nearest palette colour, which is what this
module models. Custom fonts are one-bit on this device (tools/fontgen.py), so
text is drawn without blending.

Canvas mirrors the subset of Toybox.Graphics.Dc that the watch faces use, so
a concept drawn here can be ported to Monkey C call for call.
"""

from __future__ import annotations

import json
import math
from pathlib import Path

import numpy as np
from PIL import Image

W = H = 260
LEVELS = np.array([0x00, 0x55, 0xAA, 0xFF], dtype=np.int32)
PALETTE = np.array([[r, g, b] for r in LEVELS for g in LEVELS for b in LEVELS], dtype=np.int32)


def snap(color: int) -> int:
    """Return the palette colour nearest to a 0xRRGGBB value."""
    rgb = np.array([(color >> 16) & 255, (color >> 8) & 255, color & 255])
    i = int(np.argmin(((PALETTE - rgb) ** 2).sum(1)))
    r, g, b = PALETTE[i]
    return int(r) << 16 | int(g) << 8 | int(b)


def is_palette(color: int) -> bool:
    return all(((color >> s) & 255) in (0, 0x55, 0xAA, 0xFF) for s in (16, 8, 0))


def luminance(color: int) -> float:
    """Relative luminance of a palette colour as the watch shows it.

    The screen reflects ambient light, and its in-between levels are much lighter than the
    same values on a monitor: on the FR255, AAAAAA looks lighter than a 50% black and white
    checkerboard (checked on the watch outdoors, 2026-12-07). So each level counts as a
    linear share of full reflectance (0, 1/3, 2/3, 1), not as an sRGB value.
    """
    r, g, b = (((color >> s) & 255) / 255 for s in (16, 8, 0))
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(fg: int, background: tuple[int, ...]) -> float:
    """WCAG contrast ratio of fg on the watch against a flat colour or a checkerboard of several."""
    a = luminance(fg)
    b = sum(luminance(c) for c in background) / len(background)
    return (max(a, b) + 0.05) / (min(a, b) + 0.05)


def rgb(color: int) -> np.ndarray:
    return np.array([(color >> 16) & 255, (color >> 8) & 255, color & 255], dtype=np.float32)


def quantize(arr: np.ndarray) -> np.ndarray:
    """Map an HxWx3 float/int array to the nearest palette colours."""
    flat = arr.reshape(-1, 3).astype(np.int32)
    # nearest per channel is exact for a separable 4x4x4 cube
    idx = np.clip(np.rint(flat / 85.0), 0, 3).astype(np.int32)
    return (idx * 85).reshape(arr.shape).astype(np.uint8)


class BmFont:
    """A BMFont (.fnt text + .png page) as produced by tools/fontgen.py."""

    def __init__(self, fnt_path: Path, antialias: bool = False):
        fnt_path = Path(fnt_path)
        self.antialias = antialias
        self.chars: dict[str, dict] = {}
        page = None
        for line in fnt_path.read_text().splitlines():
            tag, _, rest = line.partition(" ")
            kv = {}
            for part in rest.split():
                if "=" in part:
                    k, v = part.split("=", 1)
                    kv[k] = v.strip('"')
            if tag == "common":
                self.line_height = int(kv["lineHeight"])
                self.base = int(kv["base"])
            elif tag == "page":
                page = fnt_path.parent / kv["file"]
            elif tag == "char":
                c = {k: int(v) for k, v in kv.items() if k != "letter"}
                self.chars[chr(c["id"])] = c
        atlas = np.asarray(Image.open(page).convert("RGBA"))
        self.alpha = atlas[:, :, 3].astype(np.float32) / 255.0
        meta = fnt_path.with_suffix(".json")
        self.meta = json.loads(meta.read_text()) if meta.exists() else {}

    def width(self, text: str) -> int:
        return sum(self.chars[ch]["xadvance"] for ch in text if ch in self.chars)

    def glyph(self, ch: str):
        c = self.chars[ch]
        a = self.alpha[c["y"] : c["y"] + c["height"], c["x"] : c["x"] + c["width"]]
        if not self.antialias:
            a = (a >= 0.5).astype(np.float32)
        return c, a


JUSTIFY_LEFT, JUSTIFY_CENTER, JUSTIFY_RIGHT = 0, 1, 2


class Canvas:
    """Subset of Toybox.Graphics.Dc with palette-exact output."""

    def __init__(self, bg: int = 0xFFFFFF):
        self.px = np.zeros((H, W, 3), dtype=np.float32)
        self.px[:] = rgb(snap(bg))
        self.fg = 0x000000
        self.pen = 1
        self.aa = False
        self.clip = (0, 0, W, H)

    # -- state ---------------------------------------------------------
    def set_color(self, fg: int):
        assert is_palette(fg), f"{fg:06X} is not an FR255 palette colour"
        self.fg = fg

    def set_pen(self, w: int):
        self.pen = w

    def set_aa(self, on: bool):
        self.aa = on

    def set_clip(self, x, y, w, h):
        self.clip = (x, y, x + w, y + h)

    def clear_clip(self):
        self.clip = (0, 0, W, H)

    # -- core: paint a coverage mask with the current colour -------------
    def _paint(self, cov: np.ndarray, x0: int = 0, y0: int = 0, color: int | None = None, aa: bool | None = None):
        color = self.fg if color is None else color
        aa = self.aa if aa is None else aa
        h, w = cov.shape
        cx0, cy0, cx1, cy1 = self.clip
        xa, ya = max(x0, cx0), max(y0, cy0)
        xb, yb = min(x0 + w, cx1), min(y0 + h, cy1)
        if xa >= xb or ya >= yb:
            return
        c = cov[ya - y0 : yb - y0, xa - x0 : xb - x0]
        if not aa:
            c = (c >= 0.5).astype(np.float32)
        dst = self.px[ya:yb, xa:xb]
        col = rgb(color)
        blended = dst * (1 - c[..., None]) + col * c[..., None]
        self.px[ya:yb, xa:xb] = quantize(blended)

    # -- primitives ------------------------------------------------------
    def clear(self, color: int):
        self.px[:] = rgb(snap(color))

    def fill_rect(self, x, y, w, h):
        cov = np.ones((int(h), int(w)), dtype=np.float32)
        self._paint(cov, int(x), int(y), aa=False)

    def _supersample(self, inside, x0, y0, x1, y1, ss=4):
        """Coverage of an implicit shape over the box, using ss x ss samples."""
        x0, y0 = math.floor(x0), math.floor(y0)
        x1, y1 = math.ceil(x1), math.ceil(y1)
        xs = x0 + (np.arange((x1 - x0) * ss) + 0.5) / ss
        ys = y0 + (np.arange((y1 - y0) * ss) + 0.5) / ss
        X, Y = np.meshgrid(xs, ys)
        m = inside(X, Y).astype(np.float32)
        cov = m.reshape(y1 - y0, ss, x1 - x0, ss).mean(axis=(1, 3))
        return cov, x0, y0

    def fill_circle(self, cx, cy, r):
        cov, x0, y0 = self._supersample(
            lambda X, Y: (X - cx - 0.5) ** 2 + (Y - cy - 0.5) ** 2 <= r * r,
            cx - r - 1,
            cy - r - 1,
            cx + r + 2,
            cy + r + 2,
        )
        self._paint(cov, x0, y0)

    def draw_circle(self, cx, cy, r):
        p = self.pen / 2
        cov, x0, y0 = self._supersample(
            lambda X, Y: np.abs(np.hypot(X - cx - 0.5, Y - cy - 0.5) - r) <= p,
            cx - r - p - 1,
            cy - r - p - 1,
            cx + r + p + 2,
            cy + r + p + 2,
        )
        self._paint(cov, x0, y0)

    def fill_polygon(self, pts):
        assert len(pts) <= 64, "Dc.fillPolygon has a 64 point limit"
        from PIL import ImageDraw

        ss = 4 if self.aa else 1
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
        x0, y0 = int(min(xs)) - 1, int(min(ys)) - 1
        x1, y1 = int(max(xs)) + 2, int(max(ys)) + 2
        m = Image.new("L", ((x1 - x0) * ss, (y1 - y0) * ss), 0)
        ImageDraw.Draw(m).polygon(
            [((px - x0 + 0.5) * ss - 0.5, (py - y0 + 0.5) * ss - 0.5) for px, py in pts], fill=255
        )
        a = np.asarray(m, dtype=np.float32) / 255.0
        cov = a.reshape(y1 - y0, ss, x1 - x0, ss).mean(axis=(1, 3))
        self._paint(cov, x0, y0)

    def draw_line(self, x0, y0, x1, y1):
        """Bresenham, pen width 1 (the only width the faces use for lines)."""
        x0, y0, x1, y1 = int(x0), int(y0), int(x1), int(y1)
        dx, dy = abs(x1 - x0), -abs(y1 - y0)
        sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
        err = dx + dy
        cx0, cy0, cx1, cy1 = self.clip
        col = rgb(self.fg)
        while True:
            if cx0 <= x0 < cx1 and cy0 <= y0 < cy1:
                self.px[y0, x0] = col
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                x0 += sx
            if e2 <= dx:
                err += dx
                y0 += sy

    def draw_point(self, x, y):
        cx0, cy0, cx1, cy1 = self.clip
        if cx0 <= x < cx1 and cy0 <= y < cy1:
            self.px[int(y), int(x)] = rgb(self.fg)

    def draw_arc(self, cx, cy, r, clockwise, start, end, butt=True):
        """Dc.drawArc: degrees, 0 = 3 o'clock, 90 = 12 o'clock."""
        p = self.pen / 2
        if clockwise:
            start, end = end, start
        span = (end - start) % 360 or (360 if end != start else 0)

        def inside(X, Y):
            dx, dy = X - cx - 0.5, -(Y - cy - 0.5)
            d = np.hypot(dx, dy)
            ang = (np.degrees(np.arctan2(dy, dx)) - start) % 360
            return (np.abs(d - r) <= p) & (ang <= span)

        cov, x0, y0 = self._supersample(inside, cx - r - p - 1, cy - r - p - 1, cx + r + p + 2, cy + r + p + 2)
        self._paint(cov, x0, y0)

    def fill_rounded_rect(self, x, y, w, h, rad):
        def inside(X, Y):
            qx = np.maximum(np.abs(X - (x + w / 2)) - (w / 2 - rad), 0)
            qy = np.maximum(np.abs(Y - (y + h / 2)) - (h / 2 - rad), 0)
            return qx * qx + qy * qy <= rad * rad

        cov, x0, y0 = self._supersample(inside, x - 1, y - 1, x + w + 1, y + h + 1)
        self._paint(cov, x0, y0)

    # -- text ------------------------------------------------------------
    def draw_text(self, x, y, font: BmFont, text: str, justify=JUSTIFY_LEFT, color: int | None = None):
        width = font.width(text)
        if justify == JUSTIFY_CENTER:
            x -= width // 2
        elif justify == JUSTIFY_RIGHT:
            x -= width
        pen = int(x)
        for ch in text:
            if ch not in font.chars:
                continue
            c, a = font.glyph(ch)
            if a.size:
                self._paint(a, pen + c["xoffset"], int(y) + c["yoffset"], color=color, aa=font.antialias)
            pen += c["xadvance"]
        return width

    # -- output ------------------------------------------------------------
    def image(self, round_mask=True, bezel=0x000000) -> Image.Image:
        out = self.px.astype(np.uint8).copy()
        if round_mask:
            yy, xx = np.mgrid[0:H, 0:W]
            outside = (xx - 129.5) ** 2 + (yy - 129.5) ** 2 > 130**2
            out[outside] = rgb(bezel).astype(np.uint8)
        return Image.fromarray(out, "RGB")

    def colors_used(self) -> set[int]:
        flat = self.px.astype(np.int32).reshape(-1, 3)
        u = np.unique(flat, axis=0)
        return {int(r) << 16 | int(g) << 8 | int(b) for r, g, b in u}


def checker(canvas: Canvas, x, y, w, h, phase=0):
    """50% checkerboard in the current colour, drawn as 45-degree lines.

    This is exactly how the Monkey C code draws it: one drawLine per diagonal
    inside a clip rectangle, so the pattern costs ~ (w+h)/2 calls.
    """
    canvas.set_clip(x, y, w, h)
    start = x - h - ((x - h + y + phase) % 2)
    for sx in range(start, x + w + 1, 2):
        canvas.draw_line(sx, y, sx + h, y + h)
    canvas.clear_clip()


def hatch(canvas: Canvas, x, y, w, h, step=3):
    """Diagonal hatch in the current colour (risograph-style screen)."""
    canvas.set_clip(x, y, w, h)
    for sx in range(x - h - (x - h + y) % step, x + w + 1, step):
        canvas.draw_line(sx, y, sx + h, y + h)
    canvas.clear_clip()
