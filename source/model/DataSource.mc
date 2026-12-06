import Toybox.Lang;
import Toybox.Math;
import Toybox.Position;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Weather;

//! Reads the clock, date, weather, battery and sun times into a FaceData.
//! Only Garmin's cached weather is used, so the face never makes network requests.
class DataSource {
    //! The watch's weather is read this often (minutes); its age is checked every minute.
    //! Garmin Connect refreshes it far less often, so reading it every minute gains nothing.
    static const WEATHER_READ_MINUTES = 5;
    //! Metres per second to kilometres per hour.
    static const KMH_PER_MS = 3.6;
    //! Weather older than this is drawn in the muted colour (seconds).
    static const STALE_AFTER = 2 * 3600;
    //! Weather older than this is not shown at all (seconds).
    static const EXPIRED_AFTER = 6 * 3600;
    //! English names for when the localized ones use letters the bitmap fonts lack.
    static const WEEKDAYS = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
    static const MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];

    private var _sunrise as Number = DayPhase.DEFAULT_SUNRISE;
    private var _sunset as Number = DayPhase.DEFAULT_SUNSET;
    //! Day of year * 24 + hour of the last sun-time lookup; it runs at most once an hour.
    private var _sunKey as Number = -1;
    //! The last weather reading and when it was taken (minutes since the epoch).
    private var _conditions as Weather.CurrentConditions or Null = null;
    private var _conditionsMinute as Number or Null = null;

    function initialize() {
    }

    //! Fills data with the current state.
    function read(data as FaceData) as Void {
        var clock = System.getClockTime();
        data.hour = clock.hour;
        data.minute = clock.min;
        var now = Time.now();
        readDate(data, now);
        var nowMinute = now.value() / 60;
        var last = _conditionsMinute;
        if (last == null || nowMinute - last >= WEATHER_READ_MINUTES || nowMinute < last) {
            _conditions = (Toybox has :Weather) ? Weather.getCurrentConditions() : null;
            _conditionsMinute = nowMinute;
        }
        var location = readWeather(data, now);
        data.battery = batteryPercent(System.getSystemStats().battery);
        updateSunTimes(now, location, clock.hour);
        data.phase = DayPhase.at(clock.hour * 60 + clock.min, _sunrise, _sunset);
    }

    private function readDate(data as FaceData, now as Moment) as Void {
        var info = Gregorian.info(now, Time.FORMAT_MEDIUM);
        var weekday = info.day_of_week as String;
        var month = info.month as String;
        if (!isPlainAscii(weekday) || !isPlainAscii(month)) {
            var shortInfo = Gregorian.info(now, Time.FORMAT_SHORT);
            weekday = WEEKDAYS[(shortInfo.day_of_week as Number) - 1];
            month = MONTHS[(shortInfo.month as Number) - 1];
        }
        data.weekday = weekday;
        data.day = info.day;
        data.month = month;
    }

    //! Fills the weather fields from the last reading, aged to now. Returns the observation
    //! location, for sun times.
    private function readWeather(data as FaceData, now as Moment) as Location or Null {
        data.temperature = null;
        data.weather = WeatherKind.NONE;
        data.weatherState = WEATHER_MISSING;
        data.feelsLike = null;
        data.uvIndex = null;
        data.windKmh = null;
        data.windBearing = null;
        var conditions = _conditions;
        if (conditions == null || conditions.temperature == null) {
            return null;
        }
        var observed = conditions.observationTime;
        var age = observed != null ? now.value() - observed.value() : 0;
        data.weatherState = weatherState(age);
        if (data.weatherState == WEATHER_MISSING) {
            return conditions.observationLocationPosition;
        }
        data.temperature = rounded(conditions.temperature);
        var condition = conditions.condition;
        data.weather = condition != null ? WeatherKind.fromCondition(condition) : WeatherKind.NONE;
        data.feelsLike = rounded(conditions.feelsLikeTemperature);
        if (conditions has :uvIndex) {
            data.uvIndex = rounded(conditions.uvIndex);
        }
        var wind = conditions.windSpeed;
        if (wind != null) {
            data.windKmh = kmh(wind);
            data.windBearing = conditions.windBearing;
        }
        return conditions.observationLocationPosition;
    }

    private function updateSunTimes(now as Moment, location as Location or Null, hour as Number) as Void {
        var key = Gregorian.info(now, Time.FORMAT_SHORT).day * 24 + hour;
        if (key == _sunKey || location == null || !(Weather has :getSunrise)) {
            return;
        }
        _sunKey = key;
        var rise = Weather.getSunrise(location as Location, now);
        var set = Weather.getSunset(location as Location, now);
        if (rise == null || set == null) {
            // Polar day or night: keep the previous (or default) times.
            return;
        }
        _sunrise = minuteOfDay(rise);
        _sunset = minuteOfDay(set);
    }

    //! Freshness of a weather reading that is ageSeconds old.
    static function weatherState(ageSeconds as Number) as Number {
        if (ageSeconds > EXPIRED_AFTER) {
            return WEATHER_MISSING;
        }
        return ageSeconds > STALE_AFTER ? WEATHER_STALE : WEATHER_FRESH;
    }

    //! Wind speed in whole km/h.
    static function kmh(metresPerSecond as Float) as Number {
        return Math.round(metresPerSecond * KMH_PER_MS).toNumber();
    }

    //! value rounded to a whole number, or null.
    static function rounded(value as Numeric or Null) as Number or Null {
        return value != null ? Math.round(value.toFloat()).toNumber() : null;
    }

    //! Battery level rounded and clamped to 0..100.
    static function batteryPercent(level as Float) as Number {
        var pct = Math.round(level).toNumber();
        return pct < 0 ? 0 : (pct > 100 ? 100 : pct);
    }

    //! True when every character can be drawn with the bundled fonts (printable ASCII).
    static function isPlainAscii(text as String) as Boolean {
        var chars = text.toCharArray();
        for (var i = 0; i < chars.size(); i++) {
            var c = chars[i].toNumber();
            if (c < 32 || c > 126) {
                return false;
            }
        }
        return true;
    }

    private static function minuteOfDay(moment as Moment) as Number {
        var info = Gregorian.info(moment, Time.FORMAT_SHORT);
        return info.hour * 60 + info.min;
    }
}
