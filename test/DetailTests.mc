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
    return WeatherDetail.pick(WeatherDetail.SHOW_NOTABLE, calm) == WeatherDetail.NONE;
}

(:test)
function notableDetailShowsAValueAtItsThreshold(logger as Logger) as Boolean {
    return WeatherDetail.pick(WeatherDetail.SHOW_NOTABLE, detailData(18, 18, 6, 10)) == WeatherDetail.UV
        && WeatherDetail.pick(WeatherDetail.SHOW_NOTABLE, detailData(18, 18, 2, 30)) == WeatherDetail.WIND
        && WeatherDetail.pick(WeatherDetail.SHOW_NOTABLE, detailData(4, 1, 0, 10)) == WeatherDetail.FEELS
        && WeatherDetail.pick(WeatherDetail.SHOW_NOTABLE, detailData(28, 31, 0, 10)) == WeatherDetail.FEELS;
}

(:test)
function notableDetailPicksTheValueFurthestAboveItsThreshold(logger as Logger) as Boolean {
    // wind 45 is 150% of its threshold, UV 7 is 116%, a 4° gap is 133%
    var windy = WeatherDetail.pick(WeatherDetail.SHOW_NOTABLE, detailData(10, 6, 7, 45)) == WeatherDetail.WIND;
    // a 9° gap is 300%
    var bitter = WeatherDetail.pick(WeatherDetail.SHOW_NOTABLE, detailData(0, -9, 7, 45)) == WeatherDetail.FEELS;
    // equal scores go to UV, then wind
    var tie = WeatherDetail.pick(WeatherDetail.SHOW_NOTABLE, detailData(18, 18, 6, 30)) == WeatherDetail.UV;
    return windy && bitter && tie;
}

(:test)
function notableDetailIgnoresStaleWeather(logger as Logger) as Boolean {
    var data = detailData(18, 18, 9, 50);
    data.weatherState = WEATHER_STALE;
    return WeatherDetail.pick(WeatherDetail.SHOW_NOTABLE, data) == WeatherDetail.NONE
        && WeatherDetail.pick(WeatherDetail.SHOW_UV, data) == WeatherDetail.UV;
}

(:test)
function pinnedDetailShowsWhatTheSettingNames(logger as Logger) as Boolean {
    var data = detailData(18, 17, 1, 5);
    return WeatherDetail.pick(WeatherDetail.SHOW_FEELS, data) == WeatherDetail.FEELS
        && WeatherDetail.pick(WeatherDetail.SHOW_UV, data) == WeatherDetail.UV
        && WeatherDetail.pick(WeatherDetail.SHOW_WIND, data) == WeatherDetail.WIND
        && WeatherDetail.pick(WeatherDetail.SHOW_OFF, detailData(0, -9, 9, 50)) == WeatherDetail.NONE;
}

(:test)
function detailNeedsAReading(logger as Logger) as Boolean {
    var unknown = detailData(18, null, null, null);
    var missing = detailData(18, -9, 9, 50);
    missing.weatherState = WEATHER_MISSING;
    return WeatherDetail.pick(WeatherDetail.SHOW_UV, unknown) == WeatherDetail.NONE
        && WeatherDetail.pick(WeatherDetail.SHOW_WIND, unknown) == WeatherDetail.NONE
        && WeatherDetail.pick(WeatherDetail.SHOW_FEELS, unknown) == WeatherDetail.NONE
        && WeatherDetail.pick(WeatherDetail.SHOW_NOTABLE, unknown) == WeatherDetail.NONE
        && WeatherDetail.pick(WeatherDetail.SHOW_WIND, missing) == WeatherDetail.NONE;
}

(:test)
function weatherValuesConvertAndRound(logger as Logger) as Boolean {
    return DataSource.kmh(10.0) == 36 && DataSource.kmh(0.0) == 0 && DataSource.kmh(8.4) == 30
        && DataSource.rounded(6.6) == 7 && DataSource.rounded(-3.4) == -3 && DataSource.rounded(null) == null
        && Draw.degrees(-4).equals("−4°") && Draw.degrees(17).equals("17°");
}
