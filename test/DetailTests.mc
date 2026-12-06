import Toybox.Lang;
import Toybox.Test;

//! FaceData with fresh weather and the given detail values.
function detailData(temperature as Number, feels as Number?, uv as Number?, wind as Number?) as FaceData {
    var data = new FaceData();
    data.weatherState = WEATHER_FRESH;
    data.temperature = temperature;
    data.feelsLike = feels;
    data.uvIndex = uv;
    data.windKmh = wind;
    data.windBearing = 270;
    return data;
}

(:test)
function notableDetailStaysEmptyBelowEveryThreshold(logger as Logger) as Boolean {
    var calm = detailData(18, 16, 5, 29);
    return WeatherDetail.pick(WeatherDetail.SHOW_NOTABLE, calm, true) == WeatherDetail.NONE;
}

(:test)
function notableDetailShowsAValueAtItsThreshold(logger as Logger) as Boolean {
    return WeatherDetail.pick(WeatherDetail.SHOW_NOTABLE, detailData(18, 18, 6, 10), true) == WeatherDetail.UV
        && WeatherDetail.pick(WeatherDetail.SHOW_NOTABLE, detailData(18, 18, 2, 30), true) == WeatherDetail.WIND
        && WeatherDetail.pick(WeatherDetail.SHOW_NOTABLE, detailData(4, 1, 0, 10), true) == WeatherDetail.FEELS
        && WeatherDetail.pick(WeatherDetail.SHOW_NOTABLE, detailData(28, 31, 0, 10), true) == WeatherDetail.FEELS;
}

(:test)
function notableDetailPicksTheValueFurthestAboveItsThreshold(logger as Logger) as Boolean {
    // wind 45 is 150% of its threshold, UV 7 is 116%, a 4° gap is 133%
    var windy = WeatherDetail.pick(WeatherDetail.SHOW_NOTABLE, detailData(10, 6, 7, 45), true) == WeatherDetail.WIND;
    // a 9° gap is 300%
    var bitter = WeatherDetail.pick(WeatherDetail.SHOW_NOTABLE, detailData(0, -9, 7, 45), true) == WeatherDetail.FEELS;
    // equal scores go to UV, then wind
    var tie = WeatherDetail.pick(WeatherDetail.SHOW_NOTABLE, detailData(18, 18, 6, 30), true) == WeatherDetail.UV;
    return windy && bitter && tie;
}

(:test)
function notableDetailIgnoresStaleWeather(logger as Logger) as Boolean {
    var data = detailData(18, 18, 9, 50);
    data.weatherState = WEATHER_STALE;
    return WeatherDetail.pick(WeatherDetail.SHOW_NOTABLE, data, true) == WeatherDetail.NONE
        && WeatherDetail.pick(WeatherDetail.SHOW_UV, data, true) == WeatherDetail.UV;
}

(:test)
function pinnedDetailShowsWhatTheSettingNames(logger as Logger) as Boolean {
    var data = detailData(18, 17, 1, 5);
    return WeatherDetail.pick(WeatherDetail.SHOW_FEELS, data, true) == WeatherDetail.FEELS
        && WeatherDetail.pick(WeatherDetail.SHOW_UV, data, true) == WeatherDetail.UV
        && WeatherDetail.pick(WeatherDetail.SHOW_WIND, data, true) == WeatherDetail.WIND
        && WeatherDetail.pick(WeatherDetail.SHOW_OFF, detailData(0, -9, 9, 50), true) == WeatherDetail.NONE;
}

(:test)
function detailNeedsAReading(logger as Logger) as Boolean {
    var unknown = detailData(18, null, null, null);
    var missing = detailData(18, -9, 9, 50);
    missing.weatherState = WEATHER_MISSING;
    return WeatherDetail.pick(WeatherDetail.SHOW_UV, unknown, true) == WeatherDetail.NONE
        && WeatherDetail.pick(WeatherDetail.SHOW_WIND, unknown, true) == WeatherDetail.NONE
        && WeatherDetail.pick(WeatherDetail.SHOW_FEELS, unknown, true) == WeatherDetail.NONE
        && WeatherDetail.pick(WeatherDetail.SHOW_NOTABLE, unknown, true) == WeatherDetail.NONE
        && WeatherDetail.pick(WeatherDetail.SHOW_WIND, missing, true) == WeatherDetail.NONE;
}

(:test)
function weatherValuesConvertAndRound(logger as Logger) as Boolean {
    return DataSource.kmh(10.0) == 36 && DataSource.kmh(0.0) == 0 && DataSource.kmh(8.4) == 30
        && DataSource.rounded(6.6) == 7 && DataSource.rounded(-3.4) == -3 && DataSource.rounded(null) == null
        && Draw.degrees(-4).equals("−4°") && Draw.degrees(17).equals("17°");
}

(:test)
function detailWithoutFeelsPicksTheNextValue(logger as Logger) as Boolean {
    // Bitter cold is the most notable value, but a face with its own feels-like slot gets the wind.
    var wind = WeatherDetail.pick(WeatherDetail.SHOW_NOTABLE, detailData(0, -9, 7, 45), false) == WeatherDetail.WIND;
    var nothing = WeatherDetail.pick(WeatherDetail.SHOW_NOTABLE, detailData(4, 1, 0, 10), false) == WeatherDetail.NONE;
    var pinned = WeatherDetail.pick(WeatherDetail.SHOW_FEELS, detailData(4, 1, 0, 10), false) == WeatherDetail.NONE;
    return wind && nothing && pinned;
}
