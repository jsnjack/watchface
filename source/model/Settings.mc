import Toybox.Application;
import Toybox.Lang;

//! Face ids, matching the "face" property values. Line, Orbit and Relief are drawn
//! differently from their siblings Horizon, Orbital and Terrain but share their palettes
//! and battery styles.
enum {
    FACE_HORIZON = 0,
    FACE_ORBITAL = 1,
    FACE_TERRAIN = 2,
    FACE_LINE = 3,
    FACE_ORBIT = 4,
    FACE_RELIEF = 5
}

//! Appearance ids, matching the "appearance" property values.
enum {
    APPEARANCE_LIGHT = 0,
    APPEARANCE_DARK = 1,
    APPEARANCE_AUTO = 2
}

//! Property keys and value ranges shared with resources/settings/properties.xml.
module SettingKeys {
    const FACE = "face";
    const APPEARANCE = "appearance";
    const TIME_WEIGHT = "timeWeight";
    const DYNAMIC = "dynamic";
    const DETAIL = "weatherDetail";
    //! Per-face keys and defaults, indexed by face id. The defaults give each new face its
    //! concept's look: Orbit in Graphite with ticks, Line and Relief with their gauges.
    const PALETTE = ["horizonPalette", "orbitalPalette", "terrainPalette", "linePalette", "orbitPalette",
                     "reliefPalette"];
    const BATTERY = ["horizonBattery", "orbitalBattery", "terrainBattery", "lineBattery", "orbitBattery",
                     "reliefBattery"];
    const DEFAULT_PALETTE = [0, 0, 0, 0, 3, 0];
    const DEFAULT_BATTERY = [0, 0, 0, 1, 1, 1];

    const FACE_COUNT = 6;
    const APPEARANCE_COUNT = 3;
    const WEIGHT_COUNT = 2;
    const BATTERY_STYLE_COUNT = 3;
    const DETAIL_COUNT = 5;

    //! The face whose palettes and battery styles face uses: Horizon, Orbital or Terrain.
    function family(face as Number) as Number {
        return face >= FACE_LINE ? face - FACE_LINE : face;
    }

    //! Number of palettes of face.
    function paletteCount(face as Number) as Number {
        return [Gen.HZ_PALETTE_NAMES, Gen.OR_PALETTE_NAMES, Gen.TR_PALETTE_NAMES][family(face)] as Number;
    }
}

//! The user's choices, read from application properties.
class Settings {
    var face as Number = FACE_HORIZON;
    var appearance as Number = APPEARANCE_LIGHT;
    //! Palette and battery style of the selected face.
    var palette as Number = 0;
    var batteryStyle as Number = 0;
    var boldTime as Boolean = true;
    var dynamic as Boolean = true;
    //! A WeatherDetail.SHOW_* value.
    var detail as Number = WeatherDetail.SHOW_NOTABLE;

    function initialize() {
        load();
    }

    //! Re-read every property; out-of-range values fall back to the defaults.
    function load() as Void {
        face = choice(Properties.getValue(SettingKeys.FACE), SettingKeys.FACE_COUNT, FACE_HORIZON);
        appearance = choice(Properties.getValue(SettingKeys.APPEARANCE), SettingKeys.APPEARANCE_COUNT,
                            APPEARANCE_LIGHT);
        palette = choice(Properties.getValue(SettingKeys.PALETTE[face] as String),
                         SettingKeys.paletteCount(face), SettingKeys.DEFAULT_PALETTE[face] as Number);
        batteryStyle = choice(Properties.getValue(SettingKeys.BATTERY[face] as String),
                              SettingKeys.BATTERY_STYLE_COUNT, SettingKeys.DEFAULT_BATTERY[face] as Number);
        boldTime = choice(Properties.getValue(SettingKeys.TIME_WEIGHT), SettingKeys.WEIGHT_COUNT, 0) == 0;
        detail = choice(Properties.getValue(SettingKeys.DETAIL), SettingKeys.DETAIL_COUNT, WeatherDetail.SHOW_NOTABLE);
        var dyn = Properties.getValue(SettingKeys.DYNAMIC);
        dynamic = dyn instanceof Boolean ? dyn : true;
    }

    //! True when the face should use its dark colours; sunDown is true between sunset and sunrise.
    function isDark(sunDown as Boolean) as Boolean {
        return appearance == APPEARANCE_DARK || (appearance == APPEARANCE_AUTO && sunDown);
    }

    //! Returns value when it is a Number in [0, count), otherwise fallback.
    static function choice(value as PropertyValueType or Null, count as Number, fallback as Number) as Number {
        if (value instanceof Number && value >= 0 && value < count) {
            return value;
        }
        return fallback;
    }
}
