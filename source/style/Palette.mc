import Toybox.Lang;

//! Colour lookup for the generated palette tables in Gen (source/gen/Generated.mc).
module Palette {
    //! "No colour" (for example, no horizon glow in daytime).
    const NONE = -1;
    const NONE_CODE = 0xFF;

    // Horizon fields
    enum { HZ_SKY_A, HZ_SKY_B, HZ_GLOW, HZ_RIDGE0, HZ_RIDGE1, HZ_RIDGE2, HZ_RIDGE3, HZ_SUN }
    // Horizon text fields
    enum { HZ_TEXT, HZ_SOFT, HZ_BATTERY_TEXT, HZ_CLOUD, HZ_ACCENT }
    // Line fields
    enum { LN_FAR, LN_MID, LN_NEAR }
    // Orbital fields
    enum { OR_BG, OR_BG2, OR_INK, OR_SOFT, OR_TRACK, OR_FILL, OR_KNOB, OR_RULE, OR_ACCENT, OR_MINUTE }
    // Terrain fields
    enum { TR_PAPER, TR_INK, TR_SOFT, TR_ACCENT }

    //! Expands a 6-bit rrggbb code to 0xRRGGBB, each channel 00, 55, AA or FF.
    function rgb(code as Number) as Number {
        if (code == NONE_CODE) {
            return NONE;
        }
        return ((code >> 4) & 3) * 0x550000 + ((code >> 2) & 3) * 0x5500 + (code & 3) * 0x55;
    }

    //! Horizon colour for a palette, mode and day phase; field is one of HZ_SKY_A..HZ_SUN.
    function horizon(palette as Number, dark as Boolean, phase as Number, field as Number) as Number {
        var row = (palette * 2 + (dark ? 1 : 0)) * 4 + phase;
        return rgb(Gen.HZ_PAL[row * Gen.HZ_FIELDS + field]);
    }

    //! Horizon text colour, shared by all palettes; field is one of HZ_TEXT..HZ_ACCENT.
    function horizonInk(dark as Boolean, field as Number) as Number {
        return rgb(Gen.HZ_INK[(dark ? Gen.HZ_INK_FIELDS : 0) + field]);
    }

    //! Line ridge colour for a Horizon palette and mode; field is one of LN_FAR..LN_NEAR.
    function line(palette as Number, dark as Boolean, field as Number) as Number {
        return rgb(Gen.LN_PAL[(palette * 2 + (dark ? 1 : 0)) * Gen.LN_FIELDS + field]);
    }

    //! Orbital colour for a palette and mode; field is one of OR_BG..OR_MINUTE.
    function orbital(palette as Number, dark as Boolean, field as Number) as Number {
        return rgb(Gen.OR_PAL[(palette * 2 + (dark ? 1 : 0)) * Gen.OR_FIELDS + field]);
    }

    //! Terrain colour for a palette and mode; field is one of TR_PAPER..TR_ACCENT.
    function terrain(palette as Number, dark as Boolean, field as Number) as Number {
        return rgb(Gen.TR_PAL[(palette * 2 + (dark ? 1 : 0)) * Gen.TR_FIELDS + field]);
    }

    //! Colour of the battery level at or below Draw.LOW_BATTERY percent.
    function lowBattery(dark as Boolean) as Number {
        return rgb(Gen.LOW_BATTERY[dark ? 1 : 0]);
    }
}
