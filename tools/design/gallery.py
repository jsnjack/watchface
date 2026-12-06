"""Render all concepts and write design/gallery/index.html.

Usage: python3 -I tools/design/gallery.py
"""

from __future__ import annotations

import html
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))


import horizon
import orbital
import terrain
from common import ROOT, SCENARIOS, font
from mip import JUSTIFY_LEFT, PALETTE, Canvas

OUT = ROOT / "design" / "gallery"
IMG = OUT / "img"
# Simulator screenshots of the built faces, written by `make screenshots` (tools/sim/pick.py).
SIM = OUT / "sim"
CHOSEN = {"H1", "H3", "O1", "O2", "T1", "T2"}
GROUPS = [("Horizon", horizon), ("Orbital", orbital), ("Terrain", terrain)]
TYPE = {
    "Horizon": ("Manrope", "ExtraBold 800 time · 54 px digits; SemiBold text · 14 px caps", "HzTimeB", "HzText"),
    "Orbital": ("Sora", "SemiBold 640 time · 64 px digits; Regular/SemiBold text", "OrTimeB", "OrTextB"),
    "Terrain": ("Space Grotesk", "Bold 700 time · 66 px digits; Medium/Bold text", "TrTimeB", "TrTextB"),
}


def hexs(c):
    return f"#{c:06X}"


def specimen(group):
    fam, note, tf, xf = TYPE[group]
    c = Canvas(0xFFFFFF)
    c.set_color(0x000055)
    ft, fx = font(tf), font(xf)
    c.draw_text(8, 6 - ft.meta["capTop"], ft, "0123", JUSTIFY_LEFT)
    c.draw_text(8, 6 + ft.meta["capHeight"] + 8 - ft.meta["capTop"], ft, "4567", JUSTIFY_LEFT)
    y = 6 + 2 * ft.meta["capHeight"] + 20
    c.draw_text(8, y, fx, "Tue 27 Apr  18°C  84%", JUSTIFY_LEFT)
    img = c.image(round_mask=False).crop((0, 0, 260, y + 26))
    name = f"type-{group.lower()}.png"
    img.save(IMG / name)
    return name, fam, note


def main():
    IMG.mkdir(parents=True, exist_ok=True)
    concepts = []
    all_used = set()
    for group, mod in GROUPS:
        for cid, name, desc, fn in mod.CONCEPTS:
            used = set()
            shots = []
            for s in SCENARIOS:
                for mode in ("light", "dark"):
                    cv = fn(s, dark=(mode == "dark"))
                    u = cv.colors_used()
                    bad = [c for c in u if any(((c >> sh) & 255) not in (0, 85, 170, 255) for sh in (16, 8, 0))]
                    assert not bad, f"{cid} uses non-palette colours {bad}"
                    used |= u
                    fname = f"{cid}-{s.key}-{mode}.png"
                    cv.image().save(IMG / fname)
                    shots.append({"file": fname, "scenario": s.key, "label": s.label, "mode": mode})
            all_used |= used
            concepts.append(
                {
                    "id": cid,
                    "group": group,
                    "name": name,
                    "desc": desc,
                    "chosen": cid in CHOSEN,
                    "colors": sorted(used),
                    "shots": shots,
                }
            )
    specimens = [specimen(g) for g, _ in GROUPS]
    (OUT / "index.html").write_text(page(concepts, specimens, all_used))
    print(
        f"wrote {OUT / 'index.html'} with {sum(len(c['shots']) for c in concepts)} renders, "
        f"{len(all_used)} of 64 palette colours used"
    )


def page(concepts, specimens, all_used):
    pal = "".join(
        f'<span class="sw{" used" if (int(r) << 16 | int(g) << 8 | int(b)) in all_used else ""}" '
        f'style="background:#{int(r):02X}{int(g):02X}{int(b):02X}" '
        f'title="#{int(r):02X}{int(g):02X}{int(b):02X}"></span>'
        for r, g, b in PALETTE
    )
    cards = []
    for c in concepts:
        hero_l = next(s for s in c["shots"] if s["scenario"] == "day" and s["mode"] == "light")
        hero_d = next(s for s in c["shots"] if s["scenario"] == "night" and s["mode"] == "dark")
        strip = "".join(
            f'<figure class="shot" data-mode="{s["mode"]}"><img src="img/{s["file"]}" width="260" height="260" '
            f'alt="{html.escape(c["name"])}, {html.escape(s["label"])}, {s["mode"]}" loading="lazy">'
            f"<figcaption>{html.escape(s['label'])}</figcaption></figure>"
            for s in c["shots"]
        )
        sw = "".join(f'<span class="sw" style="background:{hexs(x)}" title="{hexs(x)}"></span>' for x in c["colors"])
        badge = '<span class="badge">Implemented</span>' if c["chosen"] else ""
        cards.append(f"""
<section class="concept" id="{c["id"].lower()}">
  <h3>{c["id"]} · {html.escape(c["name"].split(" · ")[1])} {badge}</h3>
  <p class="desc">{html.escape(c["desc"])}</p>
  <div class="hero">
    <figure><img class="native" src="img/{hero_l["file"]}" width="260" height="260" alt="{html.escape(c["name"])} light, native size"><figcaption>native 260 × 260</figcaption></figure>
    <figure><img class="big" src="img/{hero_l["file"]}" width="520" height="520" alt="{html.escape(c["name"])} light, enlarged"><figcaption>2× enlarged, pixels kept crisp</figcaption></figure>
    <figure><img class="big" src="img/{hero_d["file"]}" width="520" height="520" alt="{html.escape(c["name"])} dark, enlarged"><figcaption>dark mode, night, 2×</figcaption></figure>
  </div>
  <p class="cols">{len(c["colors"])} palette colours: {sw}</p>
  <div class="strip">{strip}</div>
</section>""")
    groups = []
    for (g, _), (img, fam, note) in zip(GROUPS, specimens, strict=False):
        body = "".join(x for x, c in zip(cards, concepts, strict=False) if c["group"] == g)
        groups.append(f"""
<h2 id="{g.lower()}">{g}</h2>
<div class="type"><img src="img/{img}" alt="{fam} specimen"><p><b>{fam}</b><br>{note}<br>
Tabular digits, one advance per digit, so the time never shifts sideways.</p></div>
{body}""")
    return (
        TEMPLATE.replace("{{PALETTE}}", pal)
        .replace("{{SIM}}", simulator_section())
        .replace("{{GROUPS}}", "".join(groups))
        .replace("{{NUSED}}", str(len(all_used)))
    )


def simulator_section() -> str:
    """The built faces as the Connect IQ simulator draws them, if `make screenshots` has run."""
    captions_file = SIM / "captions.json"
    if not captions_file.exists():
        return ""
    captions = json.loads(captions_file.read_text())
    figures = "".join(
        f'<figure><img src="sim/sim-{i:02d}.png" width="260" height="260" alt="{html.escape(c)}" loading="lazy">'
        f"<figcaption>{html.escape(c)}</figcaption></figure>"
        for i, c in enumerate(captions)
    )
    return f"""
<h2 id="simulator">The built faces in the simulator</h2>
<p class="note">Screenshots of bin/AtlasDemo.prg in the Connect IQ simulator (fr255), one per demo scenario.
They show the Monkey C code, not the Python concept renders, and every pixel is one of the 64 colours.</p>
<div class="strip sim">{figures}</div>"""


TEMPLATE = """<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>FR255 watch faces · concept gallery</title>
<style>
:root { color-scheme: light dark; }
body { margin: 0; background: var(--bunk-bg, Canvas); color: var(--bunk-fg, CanvasText);
  font: 15px/1.5 system-ui, sans-serif; }
article { max-width: 1180px; margin: 0 auto; padding: 24px 20px 80px; }
h1 { font-size: 28px; margin: 0 0 4px; }
h2 { font-size: 22px; margin: 48px 0 12px; padding-top: 12px; border-top: 1px solid var(--bunk-border, #8884); }
h3 { font-size: 18px; margin: 28px 0 6px; }
.lede, .desc, figcaption, .cols, .note { color: var(--bunk-muted, GrayText); }
.toolbar { position: sticky; top: 0; z-index: 2; display: flex; flex-wrap: wrap; gap: 8px 16px; align-items: center;
  padding: 10px 0; background: var(--bunk-bg, Canvas); border-bottom: 1px solid var(--bunk-border, #8884); }
.toolbar label { display: inline-flex; gap: 6px; align-items: center; cursor: pointer; }
.toolbar a { color: var(--bunk-accent, LinkText); }
.facts { border-collapse: collapse; margin: 12px 0; }
.facts td { padding: 3px 14px 3px 0; vertical-align: top; }
.facts td:first-child { color: var(--bunk-muted, GrayText); white-space: nowrap; }
.sw { display: inline-block; width: 14px; height: 14px; margin: 1px; vertical-align: middle;
  outline: 1px solid var(--bunk-border, #8884); }
.palette .sw { width: 22px; height: 22px; opacity: .35; }
.palette .sw.used { opacity: 1; }
.badge { font-size: 12px; font-weight: 600; padding: 2px 8px; border-radius: 10px; vertical-align: middle;
  background: var(--bunk-accent, #2a6); color: var(--bunk-bg, #fff); }
img { image-rendering: pixelated; image-rendering: crisp-edges; display: block; }
.hero { display: flex; flex-wrap: wrap; gap: 16px; align-items: flex-end; }
figure { margin: 0; }
figcaption { font-size: 12px; margin-top: 4px; }
.strip { display: grid; grid-template-columns: repeat(auto-fill, minmax(140px, 1fr)); gap: 12px; margin-top: 12px; }
.strip img { width: 100%; height: auto; }
body.zoom .strip { grid-template-columns: repeat(auto-fill, minmax(260px, 1fr)); }
body.zoom .strip img { width: 260px; }
body.mode-light .shot[data-mode="dark"], body.mode-dark .shot[data-mode="light"] { display: none; }
body.mip img { filter: saturate(.72) contrast(.86) brightness(.96); }
.type { display: flex; gap: 16px; align-items: center; flex-wrap: wrap; }
.type img { width: 260px; outline: 1px solid var(--bunk-border, #8884); }
.callout { border-left: 4px solid var(--bunk-accent, #2a6); padding: 8px 14px; margin: 16px 0;
  background: var(--bunk-code-bg, #8881); }
</style>
</head>
<body class="mode-light">
<article id="bunk-doc">
<h1 id="top">Forerunner 255 watch faces: nine concepts</h1>
<p class="lede">Three directions (Horizon, Orbital, Terrain), three variations each. Every image is a
pixel-exact 260 × 260 render using only the FR255's 64 colours. The six marked <span class="badge">Implemented</span>
are built in Monkey C as the faces Horizon, Line, Orbital, Orbit, Terrain and Relief; the battery ideas of the
other concepts ship as the "Battery indicator" setting.</p>

<div class="toolbar">
  <span>Show:</span>
  <label><input type="radio" name="mode" value="light" checked> Light</label>
  <label><input type="radio" name="mode" value="dark"> Dark</label>
  <label><input type="radio" name="mode" value="both"> Both</label>
  <label><input type="checkbox" id="zoom"> Native size strips</label>
  <label><input type="checkbox" id="mip"> MIP look (rough approximation)</label>
  <a href="#simulator">Simulator</a><a href="#horizon">Horizon</a><a href="#orbital">Orbital</a><a href="#terrain">Terrain</a>
</div>

{{SIM}}
<h2 id="display">Designing for this display</h2>
<table class="facts">
<tr><td>Screen</td><td>260 × 260 round, transflective memory-in-pixel (MIP), always on; ~200 ppi</td></tr>
<tr><td>Colour</td><td>ARGB2222: 4 levels per channel (00, 55, AA, FF) = 64 colours; no alpha blending</td></tr>
<tr><td>Memory</td><td>Watch face app: 128 KB; fonts and bitmaps live in a separate 1 MB graphics pool</td></tr>
<tr><td>Drawing</td><td>Anti-aliased primitives (setAntiAlias), buffered bitmaps, fillPolygon ≤ 64 points; no vector fonts, no curved text</td></tr>
<tr><td>Updates</td><td>Once a minute in low power; the faces draw no seconds, so nothing else wakes the CPU</td></tr>
</table>
<div class="callout"><p><b>How the designs use MIP.</b> Large flat areas of single palette colours, which MIP shows
crisply and which reflect sunlight well. Where a tone between two palette colours is needed (warm ivory, mist,
haze, hypsometric tints) the faces use a 50% checkerboard of two palette colours. At ~200 ppi it blends into an
in-between tone at arm's length, the same trick screen printing uses. Text never sits on a pattern of
strongly different colours, and the time always gets the highest-contrast pair available.</p></div>
<p class="palette">The 64 FR255 colours ({{NUSED}} used across all concepts, others dimmed):<br>{{PALETTE}}</p>
<p class="note">Scenarios in every strip: day with partial cloud; foggy dawn; clear sunset; rain at full charge;
snowy night at 9% (low-battery colour); weather unavailable. "Dark" shows the dark appearance; "Auto" switches
between the two at sunrise and sunset.</p>
{{GROUPS}}
</article>
<script>
const b = document.body;
document.querySelectorAll('input[name=mode]').forEach(r => r.addEventListener('change', e => {
  b.classList.remove('mode-light', 'mode-dark');
  if (e.target.value !== 'both') b.classList.add('mode-' + e.target.value);
}));
document.getElementById('zoom').addEventListener('change', e => b.classList.toggle('zoom', e.target.checked));
document.getElementById('mip').addEventListener('change', e => b.classList.toggle('mip', e.target.checked));
</script>
</body>
</html>
"""

if __name__ == "__main__":
    main()
