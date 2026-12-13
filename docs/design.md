# Design

This file covers the visual rules, the nine concepts, the fonts and the Python
tools that render the concepts and the gallery.

## The display

The Forerunner 255 has a 260 × 260 round transflective memory-in-pixel (MIP) screen.
It shows 64 colours (ARGB2222: each channel 00, 55, AA or FF), has no alpha blending,
and is lit by ambient light, so it reads best in sunlight with large flat areas of
saturated colour and strong contrast between text and background.

The designs follow from that:

- Every colour is one of the 64. `tools/mip.py` refuses others, and so do
  `tools/assets.py` and the tests.
- In-between tones (ivory, mist, haze, map tints) are 50% checkerboards of two palette
  colours. At about 200 ppi they blend at arm's length. The watch draws them as 45°
  lines inside a clip rectangle (`Draw.checker`); the Python canvas does the same.
- Text sits on flat colour, never on a pattern of strongly different colours, and the
  time always uses the highest-contrast pair in the palette.
- The in-between levels look much paler on the watch than on a monitor or in the
  simulator. On the FR255, `AAAAAA` looks lighter than a 50% black and white
  checkerboard (checked on the watch outdoors on 2026-12-07), so each level acts as a
  linear share of full reflectance: 0, 1/3, 2/3 and 1. A colour with `55` or `AA`
  channels is paler than it looks on screen, and orange or green text on white is
  never dark. Under that model, the time and main text need 4.5:1 against their
  background and secondary text (dates, labels, minutes) 3:1. `mip.contrast`
  computes it, and `tools/test_assets.py` checks every palette.
- No seconds, animation or glow effects, so the face redraws once a minute.

## Concepts

`make gallery` renders nine concepts, three per direction, in six weather and battery
scenarios, light and dark, into `design/gallery/index.html`. The six marked as
implemented became production faces. The battery ideas of the other three became
"Battery indicator" options, and every battery idea is an option on both faces of its
direction.

| Concept | Idea | Result |
|---------|------|--------|
| H1 Mist | layered ridges fading into mist bands, sun moving east to west, cloud bands with the weather | **Horizon** |
| H2 Poster | travel-poster peaks with lit and shaded faces, a striped sun, a lake shoreline as battery bar | not built |
| H3 Line | monoline landscape; the front ridge doubles as the battery gauge | **Line**, and the "Ridge trail" battery option |
| O1 Halo | stacked time, a ring around the bezel filled to the charge level | **Orbital** |
| O2 Orbit | 60 ticks around the bezel and a planet knob at the charge level | **Orbit**, and the "Ticks" battery option |
| O3 Cells | 15 battery cells over 270°, warm apricot background | "Cells" option and the Peach palette |
| T1 Survey | contour map whose lines break around the text, like map labels | **Terrain** |
| T2 Relief | hypsometric colour bands between contours | **Relief** |
| T3 Field map | grid, map legend for the date, scale bar for the battery | "Scale bar" battery option |

The production faces draw from the same values as the concept renders where it
matters: layout and palettes come from `tools/production.py`, and Horizon's four ridge
lines are the spline points from `tools/design/horizon.py`, exported to `Gen.RIDGE_*`.

## Palettes

| Face | Palettes | Notes |
|------|----------|-------|
| Horizon | Fuji, Coast, Ink | each has light and dark colours for dawn, day, dusk and night; text colours are shared |
| Line | Horizon's | the sky from Horizon; three line colours (far, mid, near) per palette and mode, so lines stay visible on a dark sky |
| Orbital, Orbit | Lavender, Peach, Ocean, Graphite | muted ring colours on white; Peach lays an apricot checkerboard over it; each has a minute colour for Orbital's two-tone time (violet, deep red, pure blue, deep red); Orbit defaults to Graphite |
| Terrain | Sage, Forest, Sand | cream or sage paper; black ink with dark green labels on Sage and Forest, dark brown ink with rust labels on Sand; three contour tones and index lines |
| Relief | Terrain's | seven height bands from paper to the darkest ink, flat or checkerboard, and one contour colour |

The low-battery colour (15% and below) is red in light mode and orange in dark mode.

## Typography

| Face | Family | Time (digit height) | Text (cap height) |
|------|--------|---------------------|-------------------|
| Horizon, Line | Manrope | weight 800, or 560 with "Regular"; 54 px | weight 760 at 14 px; weight 800 at 11 px for small labels |
| Orbital, Orbit | Sora | weight 800, or 400 with "Regular"; 64 px; Orbit's minutes always 400 | weight 730 at 16 px; weight 600 at 13 px |
| Terrain, Relief | Space Grotesk | weight 700, or 480 with "Regular"; 66 px | weight 760 at 16 px; weight 720 at 10 px for labels |

The weather details (UV index, wind, feels like) use each face's small text style,
with the label or unit in the soft colour and the value in ink. They go where the face
has room without moving anything: on one line above the date on Horizon, whose sun and
moon flank the weather row; on one line inside Orbital's ring below the time, opposite
the feels-like slot; and one per line under the date on Terrain, in the weekday's
capitals.

`tools/fontgen.py` turns the variable TTFs in `tools/fonts/src` into BMFont bitmap fonts:

- Sizes are set by digit height (`cap`), not point size, so each face's time has an
  exact pixel height.
- Digits are tabular: every digit gets the same advance and is centred in it, so the
  time never shifts sideways. The colon gets a narrower cell.
- Glyphs are one bit per pixel, rendered with the font's hinting so strokes line up
  with the pixel grid. The FR255 cannot draw anti-aliased custom fonts: given smooth
  glyphs, the resource compiler reduces them to one bit itself and leaves uneven
  strokes. Hinted one-bit glyphs pass through unchanged (the simulator's digits match
  them pixel for pixel), and the text weights are a step heavier than they would be
  with anti-aliasing, so strokes stay two pixels wide.
- Each font only contains the characters it needs: digits and colon for the time, a
  basic Latin set (`fontgen.TEXT`) for text.
- `assets.py` writes each font's metrics into `Gen` (`*_TOP` rows above the digit top,
  `*_CAP` digit height), so the Monkey C code places text by its digits.

All three families are under the SIL Open Font License 1.1; the licence texts are in
`licenses/`. The bitmap fonts in `resources/fonts` are derivatives and are distributed
under the same licence.

## Python tools

- `tools/mip.py`: a 260 × 260 canvas that only accepts palette colours, with the
  drawing calls the watch has (rectangles, circles, arcs, polygons up to 64 points,
  lines, bitmap text) and the checkerboard and hatch fills.
- `tools/design/common.py`: scenarios, weather glyphs, the battery glyph and the font
  cache (`design/_fonts`).
- `tools/design/horizon.py`, `orbital.py`, `terrain.py`: three concepts each, with
  light and dark palettes. `terrain.py` also holds the height field and contour
  extraction that `assets.py` uses for the production maps.
- `tools/design/gallery.py`: renders everything and writes the gallery page. If
  `make screenshots` has run, the page starts with the simulator screenshots of the
  built faces.

The Terrain contours come from a fixed height field (smooth hills plus noise). It is
flattened near the text zones and then masked by the true distance from each zone, so
lines stop 5 px from any text. Fragments under 14 px are removed, and every fourth
line is a 2 px index contour.

The Relief maps use the same height field cut into seven bands (`terrain.relief`). For
the production maps, `assets.py` drops the height towards the lowest band within 16 px
of each text zone and clears that band out to a slightly irregular edge (4 px plus
noise), so the text sits on plain paper and the clearings read as valleys rather than
boxes. Contours are drawn only between the upper bands.
