import Toybox.Lang;

//! Fixed scenarios for simulator screenshots (demo.jungle only). The face shows scenario
//! (secondOfHour / SECONDS_PER_SCENARIO) % count(), so a capture at a known time shows a known
//! scenario; tools/sim/pick.py uses the same formula.
(:demo)
module Demo {
    const SECONDS_PER_SCENARIO = 3;

    // face, appearance, palette, battery style, bold, hour, minute, weekday, day, month,
    // temperature (null = none), weather kind, weather state, battery, phase,
    // weather detail setting, feels like, UV index, wind km/h, wind bearing, do not disturb
    const SCENARIOS = [
        [FACE_HORIZON, APPEARANCE_LIGHT, 0, 0, true, 10, 24, "Tue", 27, "Apr", 18, WeatherKind.PARTLY, WEATHER_FRESH, 84, DayPhase.DAY, WeatherDetail.SHOW_NOTABLE, 17, 2, 12, 240, false],
        [FACE_HORIZON, APPEARANCE_LIGHT, 0, 0, true, 6, 41, "Sat", 14, "Mar", 4, WeatherKind.FOG, WEATHER_FRESH, 52, DayPhase.DAWN, WeatherDetail.SHOW_NOTABLE, 0, 0, 8, 90, false],
        [FACE_HORIZON, APPEARANCE_LIGHT, 0, 1, true, 19, 58, "Fri", 4, "Jul", 23, WeatherKind.CLEAR, WEATHER_FRESH, 31, DayPhase.DUSK, WeatherDetail.SHOW_WIND, 22, 2, 14, 270, true],
        [FACE_HORIZON, APPEARANCE_LIGHT, 1, 0, true, 14, 5, "Wed", 21, "Oct", 11, WeatherKind.RAIN, WEATHER_FRESH, 100, DayPhase.DAY, WeatherDetail.SHOW_NOTABLE, 9, 1, 38, 200, false],
        [FACE_HORIZON, APPEARANCE_AUTO, 0, 0, true, 23, 12, "Sun", 6, "Dec", -3, WeatherKind.CLEAR, WEATHER_FRESH, 9, DayPhase.NIGHT, WeatherDetail.SHOW_OFF, -9, 0, 22, 20, true],
        [FACE_HORIZON, APPEARANCE_LIGHT, 2, 2, false, 12, 30, "Thu", 18, "Jun", 21, WeatherKind.CLEAR, WEATHER_STALE, 67, DayPhase.DAY, WeatherDetail.SHOW_UV, 21, 7, 10, 180, false],
        [FACE_ORBITAL, APPEARANCE_LIGHT, 0, 0, true, 10, 24, "Tue", 27, "Apr", 18, WeatherKind.PARTLY, WEATHER_FRESH, 84, DayPhase.DAY, WeatherDetail.SHOW_NOTABLE, 19, 7, 10, 300, false],
        [FACE_ORBITAL, APPEARANCE_LIGHT, 3, 1, true, 6, 41, "Sat", 14, "Mar", 4, WeatherKind.FOG, WEATHER_FRESH, 52, DayPhase.DAWN, WeatherDetail.SHOW_FEELS, 2, 0, 9, 60, false],
        [FACE_ORBITAL, APPEARANCE_LIGHT, 1, 2, true, 19, 58, "Fri", 4, "Jul", 23, WeatherKind.CLEAR, WEATHER_FRESH, 31, DayPhase.DUSK, WeatherDetail.SHOW_NOTABLE, 23, 3, 31, 90, true],
        [FACE_ORBITAL, APPEARANCE_DARK, 2, 0, true, 23, 12, "Sun", 6, "Dec", -3, WeatherKind.SNOW, WEATHER_FRESH, 9, DayPhase.NIGHT, WeatherDetail.SHOW_NOTABLE, -8, 0, 12, 10, true],
        [FACE_ORBITAL, APPEARANCE_DARK, 0, 1, true, 14, 5, "Wed", 21, "Oct", 11, WeatherKind.RAIN, WEATHER_FRESH, 100, DayPhase.DAY, WeatherDetail.SHOW_WIND, 9, 1, 18, 45, false],
        [FACE_ORBITAL, APPEARANCE_LIGHT, 0, 0, false, 8, 0, "Mon", 1, "Jan", null, WeatherKind.NONE, WEATHER_MISSING, 67, DayPhase.DAY, WeatherDetail.SHOW_NOTABLE, null, null, null, null, false],
        [FACE_TERRAIN, APPEARANCE_LIGHT, 0, 0, true, 10, 24, "Tue", 27, "Apr", 18, WeatherKind.PARTLY, WEATHER_FRESH, 84, DayPhase.DAY, WeatherDetail.SHOW_NOTABLE, 15, 8, 24, 120, false],
        [FACE_TERRAIN, APPEARANCE_LIGHT, 1, 1, true, 6, 41, "Sat", 14, "Mar", 4, WeatherKind.FOG, WEATHER_FRESH, 52, DayPhase.DAWN, WeatherDetail.SHOW_FEELS, 1, 0, 9, 60, true],
        [FACE_TERRAIN, APPEARANCE_LIGHT, 2, 2, true, 19, 58, "Fri", 4, "Jul", 23, WeatherKind.CLEAR, WEATHER_FRESH, 31, DayPhase.DUSK, WeatherDetail.SHOW_NOTABLE, 22, 2, 42, 315, false],
        [FACE_TERRAIN, APPEARANCE_DARK, 0, 0, true, 23, 12, "Sun", 6, "Dec", -3, WeatherKind.SNOW, WEATHER_FRESH, 9, DayPhase.NIGHT, WeatherDetail.SHOW_NOTABLE, -10, 0, 15, 30, true],
        [FACE_TERRAIN, APPEARANCE_DARK, 1, 2, true, 14, 5, "Wed", 21, "Oct", 11, WeatherKind.RAIN, WEATHER_FRESH, 100, DayPhase.DAY, WeatherDetail.SHOW_WIND, 8, 1, 24, 180, false],
        [FACE_TERRAIN, APPEARANCE_LIGHT, 0, 0, false, 8, 0, "Mon", 1, "Jan", null, WeatherKind.NONE, WEATHER_MISSING, 67, DayPhase.DAY, WeatherDetail.SHOW_NOTABLE, null, null, null, null, false],
        [FACE_LINE, APPEARANCE_LIGHT, 0, 1, true, 10, 24, "Tue", 27, "Apr", 18, WeatherKind.PARTLY, WEATHER_FRESH, 84, DayPhase.DAY, WeatherDetail.SHOW_NOTABLE, 17, 3, 12, 240, false],
        [FACE_LINE, APPEARANCE_LIGHT, 1, 1, false, 19, 58, "Fri", 4, "Jul", 23, WeatherKind.CLEAR, WEATHER_FRESH, 31, DayPhase.DUSK, WeatherDetail.SHOW_WIND, 22, 2, 14, 270, true],
        [FACE_LINE, APPEARANCE_LIGHT, 2, 0, true, 14, 5, "Wed", 21, "Oct", 11, WeatherKind.RAIN, WEATHER_FRESH, 100, DayPhase.DAY, WeatherDetail.SHOW_NOTABLE, 9, 1, 38, 200, false],
        [FACE_LINE, APPEARANCE_DARK, 0, 1, true, 23, 12, "Sun", 6, "Dec", -3, WeatherKind.SNOW, WEATHER_FRESH, 9, DayPhase.NIGHT, WeatherDetail.SHOW_NOTABLE, -9, 0, 22, 20, true],
        [FACE_ORBIT, APPEARANCE_LIGHT, 3, 1, true, 10, 24, "Tue", 27, "Apr", 18, WeatherKind.PARTLY, WEATHER_FRESH, 84, DayPhase.DAY, WeatherDetail.SHOW_NOTABLE, 19, 7, 24, 300, false],
        [FACE_ORBIT, APPEARANCE_LIGHT, 3, 1, true, 19, 58, "Fri", 4, "Jul", 23, WeatherKind.CLEAR, WEATHER_FRESH, 31, DayPhase.DUSK, WeatherDetail.SHOW_NOTABLE, 23, 2, 12, 90, false],
        [FACE_ORBIT, APPEARANCE_LIGHT, 2, 0, false, 6, 41, "Sat", 14, "Mar", 4, WeatherKind.FOG, WEATHER_FRESH, 52, DayPhase.DAWN, WeatherDetail.SHOW_FEELS, 1, 0, 9, 60, true],
        [FACE_ORBIT, APPEARANCE_DARK, 3, 1, true, 23, 12, "Sun", 6, "Dec", -3, WeatherKind.SNOW, WEATHER_FRESH, 9, DayPhase.NIGHT, WeatherDetail.SHOW_NOTABLE, -8, 0, 12, 10, true],
        [FACE_RELIEF, APPEARANCE_LIGHT, 0, 1, true, 10, 24, "Tue", 27, "Apr", 18, WeatherKind.PARTLY, WEATHER_FRESH, 84, DayPhase.DAY, WeatherDetail.SHOW_NOTABLE, 17, 2, 12, 240, false],
        [FACE_RELIEF, APPEARANCE_LIGHT, 1, 1, true, 6, 41, "Sat", 14, "Mar", 4, WeatherKind.FOG, WEATHER_FRESH, 52, DayPhase.DAWN, WeatherDetail.SHOW_NOTABLE, 0, 0, 8, 90, true],
        [FACE_RELIEF, APPEARANCE_LIGHT, 2, 2, true, 19, 58, "Fri", 4, "Jul", 23, WeatherKind.CLEAR, WEATHER_FRESH, 31, DayPhase.DUSK, WeatherDetail.SHOW_NOTABLE, 22, 2, 42, 315, false],
        [FACE_RELIEF, APPEARANCE_DARK, 0, 1, true, 23, 12, "Sun", 6, "Dec", -3, WeatherKind.SNOW, WEATHER_FRESH, 9, DayPhase.NIGHT, WeatherDetail.SHOW_NOTABLE, -10, 0, 15, 30, true]
    ];

    //! Caption of each scenario, logged by DemoFeed so tools/sim/pick.py can label screenshots.
    const LABELS = [
        "Horizon, Fuji, day, calm: no detail",
        "Horizon, Fuji, dawn, fog, feels colder",
        "Horizon, Fuji, dusk, trail battery, wind pinned, do not disturb",
        "Horizon, Coast, rain, strong wind",
        "Horizon, Fuji, auto at night, 9%, detail off, do not disturb",
        "Horizon, Ink, regular, stale weather, UV pinned",
        "Orbital, Lavender, day, high UV",
        "Orbital, Graphite, ticks, feels-like pinned",
        "Orbital, Peach, cells, UV and wind (top), do not disturb",
        "Orbital, Ocean, dark, snow, feels colder, do not disturb",
        "Orbital, Lavender, dark, ticks, wind pinned",
        "Orbital, Lavender, regular, no weather",
        "Terrain, Sage, day, UV, wind and feels-like",
        "Terrain, Forest, spot height, feels-like pinned, do not disturb",
        "Terrain, Sand, scale bar, strong wind",
        "Terrain, Sage, dark, snow, feels colder, do not disturb",
        "Terrain, Forest, dark, scale bar, wind pinned",
        "Terrain, Sage, regular, no weather",
        "Line, Fuji, day, trail battery",
        "Line, Coast, dusk, regular, wind pinned, do not disturb",
        "Line, Ink, rain, battery on the ridge",
        "Line, Fuji, dark, night, 9%, wind and feels colder, do not disturb",
        "Orbit, Graphite, ticks, UV and wind",
        "Orbit, Graphite, ticks, calm",
        "Orbit, Ocean, arc, regular, feels pinned, do not disturb",
        "Orbit, Graphite, dark, 9%, feels colder, do not disturb",
        "Relief, Sage, spot height, calm",
        "Relief, Forest, dawn, feels colder, do not disturb",
        "Relief, Sand, scale bar, strong wind",
        "Relief, Sage, dark, 9%, feels colder, do not disturb"
    ];

    //! Number of scenarios.
    function count() as Number {
        return SCENARIOS.size();
    }

    //! Overwrites data and settings with scenario index.
    function apply(index as Number, data as FaceData, settings as Settings) as Void {
        var s = SCENARIOS[index] as Array;
        settings.face = s[0] as Number;
        settings.appearance = s[1] as Number;
        settings.palette = s[2] as Number;
        settings.batteryStyle = s[3] as Number;
        settings.boldTime = s[4] as Boolean;
        settings.dynamic = true;
        settings.detail = s[15] as Number;
        data.hour = s[5] as Number;
        data.minute = s[6] as Number;
        data.weekday = s[7] as String;
        data.day = s[8] as Number;
        data.month = s[9] as String;
        data.temperature = s[10] as Number or Null;
        data.weather = s[11] as Number;
        data.weatherState = s[12] as Number;
        data.battery = s[13] as Number;
        data.phase = s[14] as Number;
        // The scenarios set no sun times; their night phase stands for the sun being down.
        data.sunDown = data.phase == DayPhase.NIGHT;
        data.feelsLike = s[16] as Number or Null;
        data.uvIndex = s[17] as Number or Null;
        data.windKmh = s[18] as Number or Null;
        data.windBearing = s[19] as Number or Null;
        data.doNotDisturb = s[20] as Boolean;
    }
}
