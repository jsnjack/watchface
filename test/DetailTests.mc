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

//! True when kinds holds exactly the WeatherDetail values expected, in that order.
function sameDetails(kinds as Array<Number>, expected as Array<Number>) as Boolean {
    if (kinds.size() != expected.size()) {
        return false;
    }
    for (var i = 0; i < kinds.size(); i++) {
        if (kinds[i] != expected[i]) {
            return false;
        }
    }
    return true;
}

//! WeatherDetail.pick for "When notable" on a face without a feels-like slot of its own.
function notable(data as FaceData) as Array<Number> {
    return WeatherDetail.pick(WeatherDetail.SHOW_NOTABLE, data, true);
}

(:test)
function notableDetailStaysEmptyBelowEveryThreshold(logger as Logger) as Boolean {
    return sameDetails(notable(detailData(18, 16, 2, 19)), [] as Array<Number>);
}

(:test)
function notableDetailShowsAValueAtItsThreshold(logger as Logger) as Boolean {
    return sameDetails(notable(detailData(18, 18, 3, 10)), [WeatherDetail.UV])
        && sameDetails(notable(detailData(18, 18, 2, 20)), [WeatherDetail.WIND])
        && sameDetails(notable(detailData(4, 1, 0, 10)), [WeatherDetail.FEELS])
        && sameDetails(notable(detailData(28, 31, 0, 10)), [WeatherDetail.FEELS]);
}

(:test)
function notableDetailShowsEveryNotableValueInDrawingOrder(logger as Logger) as Boolean {
    var all = sameDetails(notable(detailData(10, 6, 4, 45)),
                          [WeatherDetail.UV, WeatherDetail.WIND, WeatherDetail.FEELS]);
    var two = sameDetails(notable(detailData(0, -9, 0, 25)), [WeatherDetail.WIND, WeatherDetail.FEELS]);
    return all && two;
}

(:test)
function notableDetailIgnoresStaleWeather(logger as Logger) as Boolean {
    var data = detailData(18, 18, 9, 50);
    data.weatherState = WEATHER_STALE;
    return sameDetails(notable(data), [] as Array<Number>)
        && sameDetails(WeatherDetail.pick(WeatherDetail.SHOW_UV, data, true), [WeatherDetail.UV]);
}

(:test)
function pinnedDetailShowsWhatTheSettingNames(logger as Logger) as Boolean {
    var data = detailData(18, 17, 1, 5);
    return sameDetails(WeatherDetail.pick(WeatherDetail.SHOW_FEELS, data, true), [WeatherDetail.FEELS])
        && sameDetails(WeatherDetail.pick(WeatherDetail.SHOW_UV, data, true), [WeatherDetail.UV])
        && sameDetails(WeatherDetail.pick(WeatherDetail.SHOW_WIND, data, true), [WeatherDetail.WIND])
        && sameDetails(WeatherDetail.pick(WeatherDetail.SHOW_OFF, detailData(0, -9, 9, 50), true), [] as Array<Number>);
}

(:test)
function detailNeedsAReading(logger as Logger) as Boolean {
    var unknown = detailData(18, null, null, null);
    var missing = detailData(18, -9, 9, 50);
    missing.weatherState = WEATHER_MISSING;
    return sameDetails(WeatherDetail.pick(WeatherDetail.SHOW_UV, unknown, true), [] as Array<Number>)
        && sameDetails(WeatherDetail.pick(WeatherDetail.SHOW_WIND, unknown, true), [] as Array<Number>)
        && sameDetails(WeatherDetail.pick(WeatherDetail.SHOW_FEELS, unknown, true), [] as Array<Number>)
        && sameDetails(notable(unknown), [] as Array<Number>)
        && sameDetails(WeatherDetail.pick(WeatherDetail.SHOW_WIND, missing, true), [] as Array<Number>);
}

(:test)
function detailLineDropsUvFirstUntilItFits(logger as Logger) as Boolean {
    // Horizon's widths: UV 44, wind without its unit 33, feels-like 88, two spaces 8 apart.
    var all = WeatherDetail.dropped([44, 33, 88], 8, 142) == 1;
    var pair = WeatherDetail.dropped([44, 88], 8, 142) == 0;
    var tight = WeatherDetail.dropped([33, 88], 8, 114) == 1;
    var last = WeatherDetail.dropped([200], 8, 114) == 0;
    return all && pair && tight && last;
}

(:test)
function weatherValuesConvertAndRound(logger as Logger) as Boolean {
    return DataSource.kmh(10.0) == 36 && DataSource.kmh(0.0) == 0 && DataSource.kmh(8.4) == 30
        && DataSource.rounded(6.6) == 7 && DataSource.rounded(-3.4) == -3 && DataSource.rounded(null) == null
        && Draw.degrees(-4).equals("−4°") && Draw.degrees(17).equals("17°");
}

(:test)
function detailWithoutFeelsLeavesItToTheSlot(logger as Logger) as Boolean {
    // A face with its own feels-like slot gets the other notable values, and nothing for a pinned feels-like.
    var others = sameDetails(WeatherDetail.pick(WeatherDetail.SHOW_NOTABLE, detailData(0, -9, 4, 45), false),
                             [WeatherDetail.UV, WeatherDetail.WIND]);
    var calm = detailData(4, 1, 0, 10);
    var nothing = sameDetails(WeatherDetail.pick(WeatherDetail.SHOW_NOTABLE, calm, false), [] as Array<Number>);
    var pinned = sameDetails(WeatherDetail.pick(WeatherDetail.SHOW_FEELS, calm, false), [] as Array<Number>);
    return others && nothing && pinned;
}
