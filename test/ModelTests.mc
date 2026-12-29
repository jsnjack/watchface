import Toybox.Lang;
import Toybox.System;
import Toybox.Test;
import Toybox.Weather;

// Unit tests, compiled only with `monkeyc --unit-test` and run in the simulator (`make test`).

(:test)
function weatherKindMapsEveryCondition(logger as Logger) as Boolean {
    var all = [
        Weather.CONDITION_CLEAR, Weather.CONDITION_PARTLY_CLOUDY, Weather.CONDITION_MOSTLY_CLOUDY,
        Weather.CONDITION_RAIN, Weather.CONDITION_SNOW, Weather.CONDITION_WINDY, Weather.CONDITION_THUNDERSTORMS,
        Weather.CONDITION_WINTRY_MIX, Weather.CONDITION_FOG, Weather.CONDITION_HAZY, Weather.CONDITION_HAIL,
        Weather.CONDITION_SCATTERED_SHOWERS, Weather.CONDITION_SCATTERED_THUNDERSTORMS,
        Weather.CONDITION_UNKNOWN_PRECIPITATION, Weather.CONDITION_LIGHT_RAIN, Weather.CONDITION_HEAVY_RAIN,
        Weather.CONDITION_LIGHT_SNOW, Weather.CONDITION_HEAVY_SNOW, Weather.CONDITION_LIGHT_RAIN_SNOW,
        Weather.CONDITION_HEAVY_RAIN_SNOW, Weather.CONDITION_CLOUDY, Weather.CONDITION_RAIN_SNOW,
        Weather.CONDITION_PARTLY_CLEAR, Weather.CONDITION_MOSTLY_CLEAR, Weather.CONDITION_LIGHT_SHOWERS,
        Weather.CONDITION_SHOWERS, Weather.CONDITION_HEAVY_SHOWERS, Weather.CONDITION_CHANCE_OF_SHOWERS,
        Weather.CONDITION_CHANCE_OF_THUNDERSTORMS, Weather.CONDITION_MIST, Weather.CONDITION_DUST,
        Weather.CONDITION_DRIZZLE, Weather.CONDITION_TORNADO, Weather.CONDITION_SMOKE, Weather.CONDITION_ICE,
        Weather.CONDITION_SAND, Weather.CONDITION_SQUALL, Weather.CONDITION_SANDSTORM,
        Weather.CONDITION_VOLCANIC_ASH, Weather.CONDITION_HAZE, Weather.CONDITION_FAIR, Weather.CONDITION_HURRICANE,
        Weather.CONDITION_TROPICAL_STORM, Weather.CONDITION_CHANCE_OF_SNOW, Weather.CONDITION_CHANCE_OF_RAIN_SNOW,
        Weather.CONDITION_CLOUDY_CHANCE_OF_RAIN, Weather.CONDITION_CLOUDY_CHANCE_OF_SNOW,
        Weather.CONDITION_CLOUDY_CHANCE_OF_RAIN_SNOW, Weather.CONDITION_FLURRIES, Weather.CONDITION_FREEZING_RAIN,
        Weather.CONDITION_SLEET, Weather.CONDITION_ICE_SNOW, Weather.CONDITION_THIN_CLOUDS
    ];
    for (var i = 0; i < all.size(); i++) {
        var kind = WeatherKind.fromCondition(all[i] as Number);
        if (kind == WeatherKind.NONE) {
            logger.error("condition " + all[i] + " has no glyph");
            return false;
        }
    }
    return WeatherKind.fromCondition(Weather.CONDITION_UNKNOWN) == WeatherKind.NONE;
}

(:test)
function weatherKindPicksExpectedGlyphs(logger as Logger) as Boolean {
    var cases = [
        [Weather.CONDITION_CLEAR, WeatherKind.CLEAR],
        [Weather.CONDITION_PARTLY_CLOUDY, WeatherKind.PARTLY],
        [Weather.CONDITION_CLOUDY, WeatherKind.CLOUDY],
        [Weather.CONDITION_DRIZZLE, WeatherKind.RAIN],
        [Weather.CONDITION_SLEET, WeatherKind.SNOW],
        [Weather.CONDITION_THUNDERSTORMS, WeatherKind.THUNDER],
        [Weather.CONDITION_MIST, WeatherKind.FOG]
    ];
    var ok = true;
    for (var i = 0; i < cases.size(); i++) {
        var c = cases[i] as Array<Number>;
        if (WeatherKind.fromCondition(c[0]) != c[1]) {
            logger.error("condition " + c[0] + " maps to " + WeatherKind.fromCondition(c[0]) + ", want " + c[1]);
            ok = false;
        }
    }
    return ok;
}

(:test)
function sunDownSwitchesAtSunsetAndSunrise(logger as Logger) as Boolean {
    var rise = 420;
    var set = 1170;
    return DayPhase.isSunDown(0, rise, set) && DayPhase.isSunDown(rise - 1, rise, set)
        && !DayPhase.isSunDown(rise, rise, set) && !DayPhase.isSunDown(set - 1, rise, set)
        && DayPhase.isSunDown(set, rise, set) && DayPhase.isSunDown(24 * 60 - 1, rise, set);
}

(:test)
function dayPhaseFollowsSunriseAndSunset(logger as Logger) as Boolean {
    var rise = 420;
    var set = 1170;
    var cases = [
        [rise - 46, DayPhase.NIGHT], [rise - 45, DayPhase.DAWN], [rise + 59, DayPhase.DAWN],
        [rise + 60, DayPhase.DAY], [set - 61, DayPhase.DAY], [set - 60, DayPhase.DUSK],
        [set + 44, DayPhase.DUSK], [set + 45, DayPhase.NIGHT], [0, DayPhase.NIGHT]
    ];
    var ok = true;
    for (var i = 0; i < cases.size(); i++) {
        var c = cases[i] as Array<Number>;
        if (DayPhase.at(c[0], rise, set) != c[1]) {
            logger.error("minute " + c[0] + " gives phase " + DayPhase.at(c[0], rise, set) + ", want " + c[1]);
            ok = false;
        }
    }
    return ok;
}

(:test)
function weatherStateAgesOut(logger as Logger) as Boolean {
    return DataSource.weatherState(0) == WEATHER_FRESH
        && DataSource.weatherState(DataSource.STALE_AFTER) == WEATHER_FRESH
        && DataSource.weatherState(DataSource.STALE_AFTER + 1) == WEATHER_STALE
        && DataSource.weatherState(DataSource.EXPIRED_AFTER) == WEATHER_STALE
        && DataSource.weatherState(DataSource.EXPIRED_AFTER + 1) == WEATHER_MISSING;
}

(:test)
function weatherChangeComparesEveryValue(logger as Logger) as Boolean {
    var a = [18, 1, WEATHER_FRESH, null, 7, 1000000, null] as Array<Number or Null>;
    var same = [18, 1, WEATHER_FRESH, null, 7, 1000000, null] as Array<Number or Null>;
    var otherWind = [18, 1, WEATHER_FRESH, null, 7, 1000001, null] as Array<Number or Null>;
    var feelsAppears = [18, 1, WEATHER_FRESH, 17, 7, 1000000, null] as Array<Number or Null>;
    return !DataSource.differs(a, same) && DataSource.differs(a, otherWind) && DataSource.differs(a, feelsAppears);
}

(:test)
function weatherIsReadEveryFiveMinutesOrUntilUsable(logger as Logger) as Boolean {
    var last = 1000;
    var step = DataSource.WEATHER_READ_MINUTES;
    return DataSource.readsWeather(null, last, false)
        && !DataSource.readsWeather(last, last + 1, true)
        && !DataSource.readsWeather(last, last + step - 1, true)
        && DataSource.readsWeather(last, last + step, true)
        && DataSource.readsWeather(last, last - 1, true)
        && DataSource.readsWeather(last, last + 1, false);
}

(:test)
function readReportsChangesOnlyOnce(logger as Logger) as Boolean {
    var source = new DataSource();
    var data = new FaceData();
    // The first read fills everything; a second one in the same minute finds nothing new.
    // (A minute or a battery level could tick over between the two, but not within a test.)
    var first = source.read(data, System.getClockTime());
    var second = source.read(data, System.getClockTime());
    if (!first || second) {
        logger.error("first read changed=" + first + ", second read changed=" + second);
        return false;
    }
    return true;
}

(:test)
function readReportsADoNotDisturbChange(logger as Logger) as Boolean {
    var source = new DataSource();
    var data = new FaceData();
    source.read(data, System.getClockTime());
    var actual = System.getDeviceSettings().doNotDisturb;
    // As if the mode had been switched since the last read.
    data.doNotDisturb = !actual;
    var changed = source.read(data, System.getClockTime());
    return changed && data.doNotDisturb == actual;
}

(:test)
function batteryPercentRoundsAndClamps(logger as Logger) as Boolean {
    return DataSource.batteryPercent(83.6) == 84 && DataSource.batteryPercent(-2.0) == 0
        && DataSource.batteryPercent(100.4) == 100;
}

(:test)
function plainAsciiDetectsNonLatinNames(logger as Logger) as Boolean {
    return DataSource.isPlainAscii("Tue") && DataSource.isPlainAscii("Di.") && !DataSource.isPlainAscii("Mär")
        && !DataSource.isPlainAscii("Вт");
}

(:test)
function settingsChoiceRejectsBadValues(logger as Logger) as Boolean {
    return Settings.choice(1, 3, 0) == 1 && Settings.choice(3, 3, 0) == 0 && Settings.choice(-1, 3, 2) == 2
        && Settings.choice(null, 3, 1) == 1 && Settings.choice("2", 3, 0) == 0 && Settings.choice(true, 3, 0) == 0;
}

(:test)
function settingsDarkFollowsAppearance(logger as Logger) as Boolean {
    var s = new Settings();
    s.appearance = APPEARANCE_LIGHT;
    var light = !s.isDark(true) && !s.isDark(false);
    s.appearance = APPEARANCE_DARK;
    var dark = s.isDark(true) && s.isDark(false);
    s.appearance = APPEARANCE_AUTO;
    var auto = s.isDark(true) && !s.isDark(false);
    return light && dark && auto;
}

(:test)
function settingsSiblingFacesShareTheirFamily(logger as Logger) as Boolean {
    var family = SettingKeys.family(FACE_LINE) == FACE_HORIZON && SettingKeys.family(FACE_ORBIT) == FACE_ORBITAL
        && SettingKeys.family(FACE_RELIEF) == FACE_TERRAIN && SettingKeys.family(FACE_TERRAIN) == FACE_TERRAIN;
    var counts = SettingKeys.paletteCount(FACE_LINE) == SettingKeys.paletteCount(FACE_HORIZON)
        && SettingKeys.paletteCount(FACE_ORBIT) == SettingKeys.paletteCount(FACE_ORBITAL)
        && SettingKeys.paletteCount(FACE_RELIEF) == SettingKeys.paletteCount(FACE_TERRAIN);
    return family && counts && SettingKeys.PALETTE.size() == SettingKeys.FACE_COUNT
        && SettingKeys.BATTERY.size() == SettingKeys.FACE_COUNT;
}

(:test)
function settingsNewFacesDefaultToTheirConceptsIndicator(logger as Logger) as Boolean {
    // Line, Orbit and Relief start on the battery indicator their concept introduced (trail, ticks,
    // spot height), and Orbit on the Graphite palette.
    return SettingKeys.DEFAULT_BATTERY[FACE_LINE] == 1 && SettingKeys.DEFAULT_BATTERY[FACE_ORBIT] == 1
        && SettingKeys.DEFAULT_BATTERY[FACE_RELIEF] == 1 && SettingKeys.DEFAULT_PALETTE[FACE_ORBIT] == 3
        && SettingKeys.DEFAULT_PALETTE[FACE_HORIZON] == 0 && SettingKeys.DEFAULT_BATTERY[FACE_HORIZON] == 0;
}
