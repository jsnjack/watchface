"""Single source for the production faces: layout constants and colour palettes.

tools/assets.py turns these into source/gen/*.mc for the watch and uses them
to render the Terrain contour backgrounds, so layout and colours cannot drift
between the generated bitmaps and the Monkey C code.
"""

from __future__ import annotations

# ---------------------------------------------------------------- layout
# y values are the top of the digits/caps; drawing code subtracts each font's capTop.
LAYOUT = {
    # Horizon: date, time, weather centred; battery on the near ridge
    "HZ_DETAIL_Y": 24,  # weather details (UV, wind, feels like) above the date
    "HZ_DETAIL_W": 142,  # widest detail line: the round screen at HZ_DETAIL_Y, less 4 px a side
    "HZ_DATE_Y": 44,
    "HZ_TIME_Y": 66,
    "HZ_WEATHER_Y": 138,
    "HZ_BATTERY_Y": 232,
    # Orbital: stacked time left-aligned at TIME_LEFT on the right, where a sleeve does not
    # cover it; date and weather column on the left, right-aligned at COL_RIGHT
    "OR_RING_R": 121,
    "OR_RING_PEN": 7,
    "OR_TIME_LEFT": 110,
    "OR_TIME_TOP": 62,
    "OR_TIME_GAP": 10,
    "OR_DIVIDER_X": 99,
    "OR_COL_RIGHT": 90,
    "OR_COL_TOP": 72,
    "OR_DND_Y": 120,  # do not disturb glyph in the column, between the date and the weather icon
    "OR_BATTERY_Y": 24,
    "OR_CELLS_BATTERY_Y": 226,
    # weather detail opposite the battery percentage: at the bottom, or at the top with cells
    "OR_DETAIL_Y": 212,
    "OR_CELLS_DETAIL_Y": 30,
    # widest detail line in either place: the long ticks and the knob reach in to radius 112
    "OR_DETAIL_W": 114,
    # Terrain: battery top, stacked time on the right, date beside the hours on the left
    # (right-aligned at DATE_RIGHT), weather bottom
    "TR_BATTERY_Y": 28,
    "TR_TIME_LEFT": 113,
    "TR_TIME_TOP": 59,
    "TR_TIME_GAP": 7,
    "TR_RULE_X": 107,
    "TR_DATE_RIGHT": 102,
    "TR_DATE_Y": 72,
    "TR_DETAIL_Y": 112,  # first weather detail, third line of the date column
    "TR_DETAIL_STEP": 14,  # one line per detail, up to three
    "TR_WEATHER_Y": 212,
}

# Terrain text boxes the contours must keep clear of (x0, y0, x1, y1). They cover
# the widest strings each slot can hold, for every battery style.
TERRAIN_ZONES = (
    (62, 22, 198, 44),  # battery: gauge, spot height or scale bar
    (110, 57, 223, 127),  # hours (two tabular digits, bold or regular)
    (110, 131, 223, 199),  # minutes
    (15, 66, 108, 156),  # do not disturb glyph, weekday, day month and up to three details
    (78, 206, 182, 234),  # weather icon + temperature
)

# ---------------------------------------------------------------- palettes
# Every colour must be one of the FR255's 64 (each channel 00/55/AA/FF);
# assets.py refuses to generate otherwise.
DAWN, DAY, DUSK, NIGHT = range(4)
NONE = -1

# Horizon: per palette, per mode (light, dark), per phase:
# (skyA, skyB, glow, ridge0, ridge1, ridge2, ridge3, sun)
HORIZON = {
    "Fuji": (
        {
            DAWN: (0xFFFFFF, 0xFFFFAA, 0xFFAAAA, 0xFFAAAA, 0xAA55AA, 0x550055, 0x000055, 0xFF5500),
            DAY: (0xFFFFFF, 0xFFFFAA, NONE, 0xAAAAFF, 0x5555AA, 0x0000AA, 0x000055, 0xFFAA00),
            DUSK: (0xFFFFFF, 0xFFFFAA, 0xFFAA55, 0xFFAA55, 0xAA5555, 0x550055, 0x000055, 0xFF5500),
            NIGHT: (0xFFFFFF, 0xAAAAFF, NONE, 0x5555AA, 0x0000AA, 0x000055, 0x000000, 0xFFFF55),
        },
        {
            DAWN: (0x000055, 0x000000, 0xAA5555, 0xAA5555, 0x550055, 0x000055, 0x000000, 0xFF5500),
            DAY: (0x000055, 0x000000, NONE, 0x5555AA, 0x005555, 0x000055, 0x000000, 0xFFAA00),
            DUSK: (0x000055, 0x000000, 0xAA5500, 0xAA5500, 0x550055, 0x000055, 0x000000, 0xFFAA00),
            NIGHT: (0x000055, 0x000000, NONE, 0x5555AA, 0x0000AA, 0x000055, 0x000000, 0xFFFFAA),
        },
    ),
    "Coast": (
        {
            DAWN: (0xFFFFFF, 0xFFFFAA, 0xFFAAAA, 0xFFAAAA, 0x55AAAA, 0x005555, 0x000055, 0xFF5500),
            DAY: (0xFFFFFF, 0xFFFFAA, NONE, 0xAAFFFF, 0x55AAAA, 0x005555, 0x000055, 0xFFAA00),
            DUSK: (0xFFFFFF, 0xFFFFAA, 0xFFAA55, 0xFFAA55, 0x55AAAA, 0x005555, 0x000055, 0xFF5500),
            NIGHT: (0xFFFFFF, 0xAAFFFF, NONE, 0x55AAAA, 0x005555, 0x000055, 0x000000, 0xFFFF55),
        },
        {
            DAWN: (0x000055, 0x000000, 0xAA5555, 0xAA5555, 0x005555, 0x000055, 0x000000, 0xFF5500),
            DAY: (0x000055, 0x000000, NONE, 0x55AAAA, 0x005555, 0x000055, 0x000000, 0xFFAA00),
            DUSK: (0x000055, 0x000000, 0xAA5500, 0xAA5500, 0x005555, 0x000055, 0x000000, 0xFFAA00),
            NIGHT: (0x000055, 0x000000, NONE, 0x55AAAA, 0x005555, 0x000055, 0x000000, 0xFFFFAA),
        },
    ),
    "Ink": (
        {
            DAWN: (0xFFFFFF, 0xFFFFAA, NONE, 0xAAAAAA, 0x555555, 0x000055, 0x000000, 0xFF0000),
            DAY: (0xFFFFFF, 0xFFFFAA, NONE, 0xAAAAAA, 0x555555, 0x000055, 0x000000, 0xFF0000),
            DUSK: (0xFFFFFF, 0xFFFFAA, NONE, 0xAAAAAA, 0x555555, 0x000055, 0x000000, 0xFF5500),
            NIGHT: (0xFFFFFF, 0xAAAAAA, NONE, 0xAAAAAA, 0x555555, 0x000055, 0x000000, 0x555555),
        },
        {
            DAWN: (0x000000, 0x000055, NONE, 0xAAAAAA, 0x555555, 0x000055, 0x000000, 0xFF0000),
            DAY: (0x000000, 0x000055, NONE, 0xAAAAAA, 0x555555, 0x000055, 0x000000, 0xFF0000),
            DUSK: (0x000000, 0x000055, NONE, 0xAAAAAA, 0x555555, 0x000055, 0x000000, 0xFF5500),
            NIGHT: (0x000000, 0x000055, NONE, 0xAAAAAA, 0x555555, 0x000055, 0x000000, 0xFFFFFF),
        },
    ),
}
# Horizon text colours per mode: (text, soft, battery text, cloud band, accent)
HORIZON_INK = (
    (0x000055, 0x0000AA, 0xFFFFAA, 0xFFFFFF, 0xFF5500),
    (0xFFFFFF, 0xAAAAFF, 0xAAAAFF, 0x5555AA, 0xFFAA00),
)

# Orbital: per palette, per mode:
# (bg, bg2 checker or NONE, ink, soft, track, fill, knob, rule, accent, minute)
# minute colours Orbital's minutes (two-tone time); Orbit draws both lines in ink.
ORBITAL = {
    "Lavender": (
        (0xFFFFFF, NONE, 0x000055, 0x0000AA, 0xAAAAFF, 0x5500FF, 0xFFAA55, 0xAAAAFF, 0xFF5500, 0x5500AA),
        (0x000000, NONE, 0xFFFFFF, 0xAAAAFF, 0x5555AA, 0xAA55FF, 0xFFAA55, 0x5555AA, 0xFFAA55, 0xAA55FF),
    ),
    "Peach": (
        (0xFFFFFF, 0xFFAA55, 0x000055, 0xAA0000, 0xFFFFFF, 0x000055, 0xFF5500, 0xAA5555, 0xFF5500, 0xAA0000),
        (0x000055, 0x000000, 0xFFFFFF, 0xFFAAAA, 0x5555AA, 0xFFAA55, 0xFF5500, 0x5555AA, 0xFFAA55, 0xFFAA55),
    ),
    "Ocean": (
        (0xFFFFFF, NONE, 0x000055, 0x0000AA, 0xAAFFFF, 0x0055AA, 0xFFAA00, 0xAAAAAA, 0xFF5500, 0x0000FF),
        (0x000000, NONE, 0xFFFFFF, 0x55AAFF, 0x005555, 0x00AAFF, 0xFFAA00, 0x005555, 0xFFAA00, 0x00AAFF),
    ),
    "Graphite": (
        (0xFFFFFF, NONE, 0x000000, 0x000000, 0xAAAAAA, 0x000000, 0xFF5500, 0xAAAAAA, 0xFF5500, 0xAA0000),
        (0x000000, NONE, 0xFFFFFF, 0xAAAAAA, 0x555555, 0xFFFFFF, 0xFF5500, 0x555555, 0xFFAA00, 0xFFAA00),
    ),
}

# Terrain: per palette, per mode:
# (bgA, bgB checker, line low, line high, index line, ink, soft, accent)
TERRAIN = {
    "Sage": (
        (0xFFFFFF, 0xFFFFAA, 0xAAFFAA, 0x55AA55, 0x55AA55, 0x000000, 0x005500, 0xFFAA00),
        (0x000000, 0x000000, 0x005500, 0x005500, 0x55AA55, 0xAAFFAA, 0x55AA55, 0xFFAA00),
    ),
    "Forest": (
        (0xFFFFFF, 0xAAFFAA, 0x55AA55, 0x55AA55, 0x005500, 0x000000, 0x005500, 0xFF5500),
        (0x000000, 0x005500, 0x55AA55, 0x55AA55, 0xAAFFAA, 0xFFFFFF, 0xAAFFAA, 0xFFAA00),
    ),
    "Sand": (
        (0xFFFFFF, 0xFFFFAA, 0xFFAA55, 0xAA5500, 0xAA5500, 0x550000, 0xAA0000, 0xFF5500),
        (0x000000, 0x000000, 0x550000, 0xAA5500, 0xAA5500, 0xFFAA55, 0xFF5500, 0xFFAA00),
    ),
}

# Low-battery colour per mode (light, dark)
LOW_BATTERY = (0xFF0000, 0xFF5500)

# Line: Horizon drawn in thin lines. It takes the sky, glow and sun colours of the
# Horizon palette with the same name; these are its line colours per mode (light, dark):
# (far ridge, middle ridge, near ridge). The near ridge is also the battery trail's track.
LINE = {
    "Fuji": ((0xAAAAFF, 0x5555AA, 0x000055), (0x0000AA, 0x5555AA, 0xAAAAFF)),
    "Coast": ((0x55AAAA, 0x0055AA, 0x000055), (0x005555, 0x55AAAA, 0xAAFFFF)),
    "Ink": ((0xAAAAAA, 0x555555, 0x000000), (0x555555, 0xAAAAAA, 0xFFFFFF)),
}

# Relief: Terrain drawn as filled height bands. Per Terrain palette and mode (light, dark):
# seven bands from the clearings that hold the text (band 0, the Terrain paper) to the
# summits, each a colour or a 50% checkerboard of two (base, overlay or NONE), and the
# colour of the thin contour between bands.
RELIEF = {
    "Sage": (
        (
            (
                (0xFFFFFF, 0xFFFFAA),
                (0xFFFFAA, 0xAAFFAA),
                (0xAAFFAA, NONE),
                (0xAAFFAA, 0x55AA55),
                (0x55AA55, NONE),
                (0x55AA55, 0x005500),
                (0x005500, NONE),
            ),
            0x005500,
        ),
        (
            (
                (0x000000, NONE),
                (0x000000, 0x005500),
                (0x005500, NONE),
                (0x005500, 0x55AA55),
                (0x55AA55, NONE),
                (0x55AA55, 0xAAFFAA),
                (0xAAFFAA, NONE),
            ),
            0x000000,
        ),
    ),
    "Forest": (
        (
            (
                (0xFFFFFF, 0xAAFFAA),
                (0xAAFFAA, NONE),
                (0xAAFFAA, 0x55AA55),
                (0x55AA55, NONE),
                (0x55AA55, 0x005500),
                (0x005500, NONE),
                (0x005500, 0x000000),
            ),
            0x000000,
        ),
        (
            (
                (0x000000, 0x005500),
                (0x005500, NONE),
                (0x005500, 0x55AA55),
                (0x55AA55, NONE),
                (0x55AA55, 0xAAFFAA),
                (0xAAFFAA, NONE),
                (0xAAFFAA, 0xFFFFFF),
            ),
            0x000000,
        ),
    ),
    "Sand": (
        (
            (
                (0xFFFFFF, 0xFFFFAA),
                (0xFFFFAA, 0xFFAA55),
                (0xFFAA55, NONE),
                (0xFFAA55, 0xAA5500),
                (0xAA5500, NONE),
                (0xAA5500, 0x550000),
                (0x550000, NONE),
            ),
            0x550000,
        ),
        (
            (
                (0x000000, NONE),
                (0x000000, 0x550000),
                (0x550000, NONE),
                (0x550000, 0xAA5500),
                (0xAA5500, NONE),
                (0xAA5500, 0xFFAA55),
                (0xFFAA55, NONE),
            ),
            0x000000,
        ),
    ),
}
