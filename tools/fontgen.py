"""Generate Connect IQ BMFont fonts (.fnt + .png + .json metrics) from TTF files.

Connect IQ only accepts BMFont text files, so this replaces the BMFont GUI
tool and gives us control the GUI lacks:

* tabular digits: every digit gets the same advance and is centred in its
  cell, so the time never shifts sideways when a digit changes;
* tracking per font, and a separate advance for ':' so the colon sits
  optically centred and slightly tighter than a digit cell;
* the line box starts at the top of the tallest included glyph, so
  drawText(y) puts the cap/digit top at a known offset (stored in the JSON);
* one-bit glyphs rendered with the font's hinting. The FR255 cannot draw
  anti-aliased custom fonts: the resource compiler reduces smooth glyphs to one
  bit on its own terms, which leaves uneven strokes. Hinted one-bit glyphs come
  through unchanged.

Fonts are described in FONTS below and written to resources/fonts/.
"""

from __future__ import annotations

import json
import sys
from dataclasses import dataclass, field
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tools" / "fonts" / "src"

DIGITS = "0123456789"
TEXT = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789 .,:-/%°+\u2212"


@dataclass
class FontSpec:
    id: str  # resource id, also the file stem
    family: str  # folder under tools/fonts/src
    file: str
    size: int  # pixel size passed to FreeType
    wght: int
    chars: str = DIGITS + ":"
    tabular: bool = True
    tracking: int = 0  # extra px added to every advance
    colon_advance: float = 0.55  # colon cell as a fraction of a digit cell
    antialias: bool = False
    opsz: int | None = None
    cap: int | None = None  # target digit height in px; overrides size
    extra: dict = field(default_factory=dict)


def load(spec: FontSpec) -> ImageFont.FreeTypeFont:
    f = ImageFont.truetype(str(SRC / spec.family / spec.file), spec.size, layout_engine=ImageFont.Layout.RAQM)
    axes = f.get_variation_axes()
    vals = []
    for a in axes:
        name = a["name"].decode() if isinstance(a["name"], bytes) else a["name"]
        if name.lower().startswith("weight"):
            vals.append(spec.wght)
        elif name.lower().startswith("optical"):
            vals.append(spec.opsz or a["maximum"])
        else:
            vals.append(a["default"])
    if axes:
        f.set_variation_by_axes(vals)
    return f


def render_glyph(f: ImageFont.FreeTypeFont, ch: str, antialias: bool, features):
    """Return (alpha array, left, top) with left/top relative to the pen origin
    on the baseline."""
    mode = "L" if antialias else "1"
    ascent, descent = f.getmetrics()
    pad = 8
    w = int(f.getlength(ch, features=features)) + 2 * pad + f.size
    h = ascent + descent + 2 * pad
    img = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(img)
    d.fontmode = mode
    d.text((pad, pad), ch, font=f, fill=255, features=features)
    a = np.asarray(img).astype(np.uint8)
    ys, xs = np.nonzero(a)
    if len(xs) == 0:
        return np.zeros((0, 0), np.uint8), 0, 0
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    # pen origin in this image is (pad, pad + ascent) on the baseline
    return a[y0:y1, x0:x1], int(x0 - pad), int(y0 - (pad + ascent))


def build(spec: FontSpec, out_dir: Path):
    if spec.cap:
        # find the pixel size whose rendered '0' is exactly `cap` px tall
        size = round(spec.cap * 1.4)
        seen = set()
        while size not in seen:
            seen.add(size)
            spec.size = size
            a, _, _ = render_glyph(load(spec), "0", spec.antialias, ["tnum"])
            h = a.shape[0]
            if h == spec.cap:
                break
            size += 1 if h < spec.cap else -1
    f = load(spec)
    features = ["tnum", "kern"] if spec.tabular else ["kern"]
    glyphs = {}
    for ch in spec.chars:
        a, left, top = render_glyph(f, ch, spec.antialias, features)
        adv = f.getlength(ch, features=features)
        glyphs[ch] = {"a": a, "left": left, "top": top, "adv": adv}

    # digit cell: widest digit ink + small sidebearing, or the font's tnum advance
    digit_ch = [c for c in spec.chars if c in DIGITS]
    if spec.tabular and digit_ch:
        cell = max(round(glyphs[c]["adv"]) for c in digit_ch)
        for c in digit_ch:
            g = glyphs[c]
            ink_w = g["a"].shape[1]
            g["left"] = (cell - ink_w) // 2
            g["adv"] = cell
        if ":" in glyphs:
            g = glyphs[":"]
            colon = max(g["a"].shape[1] + 4, round(cell * spec.colon_advance))
            g["left"] = (colon - g["a"].shape[1]) // 2
            g["adv"] = colon

    # line box: top of the tallest glyph -> y = 0
    top = int(min(g["top"] for g in glyphs.values() if g["a"].size))
    bottom = int(max(g["top"] + g["a"].shape[0] for g in glyphs.values() if g["a"].size))
    line_h = bottom - top
    base = -top

    # cap/digit top relative to the line top, for layout code
    ref = "0" if "0" in glyphs else "H"
    cap_top = glyphs[ref]["top"] - top if ref in glyphs else 0
    cap_h = glyphs[ref]["a"].shape[0] if ref in glyphs else line_h

    # pack into one atlas row-major, 1px gutter
    max_w = 512
    x = y = row_h = 0
    placed = {}
    for ch, g in glyphs.items():
        gh, gw = g["a"].shape if g["a"].size else (0, 0)
        if x + gw + 1 > max_w:
            x, y, row_h = 0, y + row_h + 1, 0
        placed[ch] = (x, y)
        x += gw + 1
        row_h = max(row_h, gh)
    atlas_h = y + row_h + 1
    atlas_w = max_w
    atlas = np.zeros((atlas_h, atlas_w, 4), np.uint8)
    atlas[..., :3] = 255
    for ch, g in glyphs.items():
        if not g["a"].size:
            continue
        px, py = placed[ch]
        gh, gw = g["a"].shape
        atlas[py : py + gh, px : px + gw, 3] = g["a"]

    out_dir.mkdir(parents=True, exist_ok=True)
    png = out_dir / f"{spec.id}.png"
    Image.fromarray(atlas, "RGBA").save(png)

    lines = [
        (
            f'info face="{spec.id}" size={spec.size} bold=0 italic=0 charset="" unicode=1 '
            f"stretchH=100 smooth={int(spec.antialias)} aa=1 padding=0,0,0,0 spacing=1,1"
        ),
        f"common lineHeight={line_h} base={base} scaleW={atlas_w} scaleH={atlas_h} pages=1 packed=0",
        f'page id=0 file="{png.name}"',
        f"chars count={len(glyphs)}",
    ]
    for ch, g in glyphs.items():
        px, py = placed[ch]
        gh, gw = g["a"].shape if g["a"].size else (0, 0)
        xadv = round(float(g["adv"])) + spec.tracking
        yoff = g["top"] - top if g["a"].size else 0
        lines.append(
            f"char id={ord(ch)} x={px} y={py} width={gw} height={gh} "
            f"xoffset={g['left']} yoffset={yoff} xadvance={xadv} page=0 chnl=15"
        )
    (out_dir / f"{spec.id}.fnt").write_text("\n".join(lines) + "\n")
    meta = {
        "id": spec.id,
        "family": spec.family,
        "wght": spec.wght,
        "size": spec.size,
        "lineHeight": int(line_h),
        "capTop": int(cap_top),
        "capHeight": int(cap_h),
        "antialias": spec.antialias,
        "digitAdvance": int(glyphs["0"]["adv"]) + spec.tracking if "0" in glyphs else None,
    }
    (out_dir / f"{spec.id}.json").write_text(json.dumps(meta, indent=1))
    return meta


# Production font table, shared by the design previews and the watch build.
# Ids are short because they become Rez.Fonts.<id> in Monkey C.
SG = ("spacegrotesk", "SpaceGrotesk[wght].ttf")
MR = ("manrope", "Manrope[wght].ttf")
SR = ("sora", "Sora[wght].ttf")


def _f(id, fam, cap, wght, chars=DIGITS + ":", tabular=True, tracking=0, colon=0.55):
    return FontSpec(
        id=id,
        family=fam[0],
        file=fam[1],
        size=0,
        cap=cap,
        wght=wght,
        chars=chars,
        tabular=tabular,
        tracking=tracking,
        colon_advance=colon,
    )


FONTS = [
    # Horizon: Manrope, calm and humanist-geometric
    _f("HzTimeB", MR, 54, 800, tracking=-1),
    _f("HzTimeR", MR, 54, 560, tracking=-1),
    # One-bit text weights are heavier than the old anti-aliased ones, so that hinted
    # strokes stay two pixels wide and the text keeps its weight.
    _f("HzText", MR, 14, 760, TEXT, tabular=False),
    _f("HzSmall", MR, 11, 800, TEXT, tabular=False, tracking=1),
    # Orbital: Sora, geometric with a slightly futuristic edge
    _f("OrTimeB", SR, 64, 640, tracking=-2),
    _f("OrTimeR", SR, 64, 400, tracking=-2),
    _f("OrTextB", SR, 16, 730, TEXT, tabular=False),
    _f("OrText", SR, 13, 600, TEXT, tabular=False),
    # Terrain: Space Grotesk, technical and cartographic
    _f("TrTimeB", SG, 66, 700, tracking=-2),
    _f("TrTimeR", SG, 66, 480, tracking=-2),
    _f("TrTextB", SG, 16, 760, TEXT, tabular=False),
    _f("TrLabel", SG, 10, 720, TEXT, tabular=False, tracking=1),
]


def build_all(out_dir: Path):
    metas = {}
    for spec in FONTS:
        metas[spec.id] = build(spec, out_dir)
    (out_dir / "fonts-meta.json").write_text(json.dumps(metas, indent=1))
    return metas


if __name__ == "__main__" and len(sys.argv) == 2:
    for k, m in build_all(Path(sys.argv[1])).items():
        print(
            f"{k:9s} size={m['size']:3d} cap={m['capHeight']:3d} capTop={m['capTop']:2d} "
            f"line={m['lineHeight']:3d} digitAdv={m['digitAdvance']}"
        )
    sys.exit(0)

if __name__ == "__main__":
    # ad-hoc: fontgen.py family file size wght out_dir
    fam, file, size, wght, out = sys.argv[1:6]
    print(build(FontSpec(id=f"{fam}_{size}_{wght}", family=fam, file=file, size=int(size), wght=int(wght)), Path(out)))
