"""Generate every derived asset of the watch face from tools/*.py sources.

    python3 -I tools/assets.py

Writes:
  resources/fonts/*.fnt|png, resources/fonts/fonts.xml   (fontgen.FONTS)
  resources/drawables/terrain/*.png + drawables.xml      (Terrain contour and Relief band maps)
  resources/drawables/launcher.png
  source/gen/Generated.mc                                (layout, palettes, ridges, font metrics)
"""

from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw

TOOLS = Path(__file__).resolve().parent
ROOT = TOOLS.parent
sys.path.insert(0, str(TOOLS))
sys.path.insert(0, str(TOOLS / "design"))

import fontgen
import production as P
from mip import Canvas, checker, is_palette

FONT_DIR = ROOT / "resources" / "fonts"
DRAW_DIR = ROOT / "resources" / "drawables"
GEN = ROOT / "source" / "gen" / "Generated.mc"
NONE_CODE = 0xFF

RIDGE_X0, RIDGE_STEP = -4, 8
# Relief bands are cleared to the plateau this close to a text zone (px). The production
# zones fill most of the face, so the plateau flattening reaches less far than in the
# concept and the bands are closer together, or the clearings would leave no relief.
RELIEF_CLEAR = 4
RELIEF_FALLOFF = 16
RELIEF_SPACING = 1.6


def code(color: int) -> int:
    """6-bit palette code rrggbb (2 bits each); NONE_CODE for 'no colour'."""
    if color == P.NONE:
        return NONE_CODE
    if not is_palette(color):
        raise SystemExit(f"colour {color:06X} is not one of the FR255's 64 colours")
    r, g, b = (color >> 16) & 255, (color >> 8) & 255, color & 255
    return (r // 85) << 4 | (g // 85) << 2 | (b // 85)


def bytes_literal(values) -> str:
    return "[" + ", ".join(f"0x{v:02X}" for v in values) + "]b"


def wrap(text: str, indent="        ", width=100) -> str:
    out, line = [], ""
    for part in text.split(", "):
        add = (", " if line else "") + part
        if len(indent) + len(line) + len(add) > width:
            out.append(line + ",")
            line = part
        else:
            line += add
    out.append(line)
    return ("\n" + indent).join(out)


# ------------------------------------------------------------------- fonts
def build_fonts():
    FONT_DIR.mkdir(parents=True, exist_ok=True)
    for old in FONT_DIR.glob("*"):
        if old.suffix in (".fnt", ".png", ".json"):
            old.unlink()
    metas = {}
    for spec in fontgen.FONTS:
        metas[spec.id] = fontgen.build(spec, FONT_DIR)
    for j in FONT_DIR.glob("*.json"):
        j.unlink()
    xml = [
        "<fonts>",
        *(
            f'    <font id="{spec.id}" filename="{spec.id}.fnt" antialias="{str(spec.antialias).lower()}"/>'
            for spec in fontgen.FONTS
        ),
        "</fonts>",
    ]
    (FONT_DIR / "fonts.xml").write_text("\n".join(xml) + "\n")
    return metas


# ----------------------------------------------------------------- terrain
def terrain_backgrounds():
    import terrain as T

    out = DRAW_DIR / "terrain"
    out.mkdir(parents=True, exist_ok=True)
    f, iv, d = T.height(seed=7, zones=P.TERRAIN_ZONES, flatten=0.8)
    e, idx, q = T.contour_pixels(f, iv, d)
    low = e & (q % 8 < 3)
    high = e & (q % 8 >= 3)
    ids = []
    for name, modes in P.TERRAIN.items():
        for mode, pal in zip(("Light", "Dark"), modes, strict=False):
            bg_a, bg_b, l_low, l_high, l_index = pal[:5]
            c = Canvas(bg_a)
            if bg_b != bg_a:
                c.set_color(bg_b)
                checker(c, 0, 0, 260, 260)
            T.paint_mask(c, low, l_low)
            T.paint_mask(c, high, l_high)
            T.paint_mask(c, idx, l_index)
            rid = f"Terrain{name}{mode}"
            c.image(round_mask=False).save(out / f"{rid}.png")
            ids.append(rid)
    return ids


def relief_backgrounds():
    import terrain as T

    out = DRAW_DIR / "terrain"
    band, edges = T.relief(P.TERRAIN_ZONES, clear=RELIEF_CLEAR, falloff=RELIEF_FALLOFF, spacing=RELIEF_SPACING)
    ids = []
    for name, modes in P.RELIEF.items():
        for mode, (ramp, contour) in zip(("Light", "Dark"), modes, strict=True):
            c = Canvas(ramp[0][0])
            T.paint_relief(c, band, edges, [(b, None if o == P.NONE else o) for b, o in ramp], contour)
            rid = f"Relief{name}{mode}"
            c.image(round_mask=False).save(out / f"{rid}.png")
            ids.append(rid)
    return ids


def launcher_icon():
    s = 4
    img = Image.new("RGB", (40 * s, 40 * s), (0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse((0, 0, 40 * s - 1, 40 * s - 1), fill=(255, 255, 170))
    d.ellipse((24 * s, 9 * s, 34 * s, 19 * s), fill=(255, 85, 0))
    d.polygon(
        [
            (0, 26 * s),
            (12 * s, 17 * s),
            (22 * s, 24 * s),
            (30 * s, 20 * s),
            (40 * s, 25 * s),
            (40 * s, 40 * s),
            (0, 40 * s),
        ],
        fill=(85, 85, 170),
    )
    d.polygon(
        [(0, 31 * s), (14 * s, 27 * s), (26 * s, 30 * s), (40 * s, 28 * s), (40 * s, 40 * s), (0, 40 * s)],
        fill=(0, 0, 85),
    )
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).ellipse((0, 0, 40 * s - 1, 40 * s - 1), fill=255)
    bg = Image.new("RGB", img.size, (0, 0, 0))
    img = Image.composite(img, bg, mask).resize((40, 40), Image.NEAREST)
    img.save(DRAW_DIR / "launcher.png")


def drawables_xml(terrain_ids):
    lines = [
        "<drawables>",
        '    <bitmap id="LauncherIcon" filename="launcher.png"/>',
        *(
            f'    <bitmap id="{rid}" filename="terrain/{rid}.png" dithering="none" compress="true"/>'
            for rid in terrain_ids
        ),
        "</drawables>",
    ]
    (DRAW_DIR / "drawables.xml").write_text("\n".join(lines) + "\n")


# --------------------------------------------------------------- Monkey C
def ridges():
    import horizon as Hz

    tops = [Hz.spline(c) for c in Hz.RIDGE_CTRL]
    for t in tops:
        xs = [x for x, _ in t]
        assert xs == list(range(RIDGE_X0, RIDGE_X0 + RIDGE_STEP * len(xs), RIDGE_STEP)), "ridge x must be uniform"
        assert len(t) + 2 <= 64, "fillPolygon takes at most 64 points"
        assert all(0 <= y < 256 for _, y in t)
    return [[y for _, y in t] for t in tops]


def generated_mc(metas, ridge_ys):
    hz = []
    for modes in P.HORIZON.values():
        for mode in modes:
            for phase in (P.DAWN, P.DAY, P.DUSK, P.NIGHT):
                hz.extend(code(c) for c in mode[phase])
    hz_ink = [code(c) for mode in P.HORIZON_INK for c in mode]
    orb = [code(c) for modes in P.ORBITAL.values() for mode in modes for c in mode]
    ter = [code(c) for modes in P.TERRAIN.values() for mode in modes for c in (mode[1], *mode[5:])]
    line = [code(c) for modes in P.LINE.values() for mode in modes for c in mode]
    low = [code(c) for c in P.LOW_BATTERY]

    L = [
        "// Generated by tools/assets.py from tools/production.py, tools/fontgen.py and",
        "// tools/design/horizon.py. Do not edit; run `make assets`.",
        "import Toybox.Lang;",
        "",
        "module Gen {",
    ]
    L.append("    // Layout (y = top of digits or caps)")
    for k, v in P.LAYOUT.items():
        L.append(f"    const {k} = {v};")
    L.append("")
    L.append("    // Font metrics: TOP = rows above the cap/digit top in the line box, CAP = digit height")
    for fid, m in metas.items():
        L.append(f"    const {fid}_TOP = {m['capTop']};")
        L.append(f"    const {fid}_CAP = {m['capHeight']};")
    L.append("")
    L.append("    // Palettes as 6-bit codes rrggbb; 0xFF = none. Decode with Palette.rgb().")
    L.append(f"    const HZ_PALETTE_NAMES = {len(P.HORIZON)};")
    L.append("    const HZ_FIELDS = 8;  // skyA, skyB, glow, ridge0..3, sun")
    L.append(f"    const HZ_PAL = {wrap(bytes_literal(hz))};")
    L.append("    const HZ_INK_FIELDS = 5;  // text, soft, battery text, cloud band, accent")
    L.append(f"    const HZ_INK = {wrap(bytes_literal(hz_ink))};")
    L.append("    const LN_FIELDS = 3;  // far, middle and near ridge line, per Horizon palette and mode")
    L.append(f"    const LN_PAL = {wrap(bytes_literal(line))};")
    L.append(f"    const OR_PALETTE_NAMES = {len(P.ORBITAL)};")
    L.append("    const OR_FIELDS = 10;  // bg, bg2, ink, soft, track, fill, knob, rule, accent, minute")
    L.append(f"    const OR_PAL = {wrap(bytes_literal(orb))};")
    L.append(f"    const TR_PALETTE_NAMES = {len(P.TERRAIN)};")
    L.append("    const TR_FIELDS = 4;  // paper, ink, soft, accent")
    L.append(f"    const TR_PAL = {wrap(bytes_literal(ter))};")
    L.append(f"    const LOW_BATTERY = {bytes_literal(low)};")
    L.append("")
    L.append(f"    // Horizon ridges far -> near: y of the ridge line at x = {RIDGE_X0} + {RIDGE_STEP} * i")
    L.append(f"    const RIDGE_X0 = {RIDGE_X0};")
    L.append(f"    const RIDGE_STEP = {RIDGE_STEP};")
    L.append(f"    const RIDGE_POINTS = {len(ridge_ys[0])};")
    for i, ys in enumerate(ridge_ys):
        L.append(f"    const RIDGE_{i} = {wrap(bytes_literal(ys))};")
    L.append("}")
    GEN.parent.mkdir(parents=True, exist_ok=True)
    GEN.write_text("\n".join(L) + "\n")


def main():
    metas = build_fonts()
    terrain_ids = terrain_backgrounds() + relief_backgrounds()
    launcher_icon()
    drawables_xml(terrain_ids)
    generated_mc(metas, ridges())
    print(f"fonts: {len(metas)}, terrain and relief maps: {len(terrain_ids)}, wrote {GEN.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
