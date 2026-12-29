import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Weather;

//! Reads the clock, date, weather, battery, do not disturb mode and sun times into a FaceData.
//! Only Garmin's cached weather is used, so the face never makes network requests.
class DataSource {
    //! The watch's weather is read this often (minutes); its age is checked every minute.
    //! Garmin Connect refreshes it far less often, so reading it every minute gains nothing.
    //! Without a usable reading (none, or one without a temperature) it is read every minute,
    //! so the weather appears within a minute once the watch has it, as after an install.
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
    //! Local midnight of the day the date was read for (seconds since the epoch). The date is
    //! read again only when it changes.
    private var _day as Number = -1;
    //! Observation time of the reading the sun times were looked up for.
    private var _sunObserved as Number = -1;
    //! The last weather reading and when it was taken (minutes since the epoch).
    private var _conditions as Weather.CurrentConditions or Null = null;
    private var _conditionsMinute as Number or Null = null;

    function initialize() {
    }

    //! Fills data with the current state at clock, the time Feed has just read. Returns true
    //! when anything but the time changed, so the view draws the information layer again only
    //! then. Every minute this costs a battery read, a read of the watch's settings for do not
    //! disturb and a few comparisons; the date is read once a day, the weather cache every
    //! WEATHER_READ_MINUTES (every minute while it has no usable reading), and the sun times on
    //! a new day or a new weather observation.
    function read(data as FaceData, clock as ClockTime) as Boolean {
        data.hour = clock.hour;
        data.minute = clock.min;
        var now = Time.now();
        var changed = false;
        var day = Time.today().value();
        var newDay = day != _day;
        if (newDay) {
            _day = day;
            readDate(data, now);
            changed = true;
        }
        var nowMinute = now.value() / 60;
        var conditions = _conditions;
        var usable = conditions != null && conditions.temperature != null;
        var newReading = readsWeather(_conditionsMinute, nowMinute, usable);
        if (newReading) {
            _conditions = (Toybox has :Weather) ? Weather.getCurrentConditions() : null;
            _conditionsMinute = nowMinute;
        }
        // Between readings only the reading's age can change what the face shows.
        if (newReading || stateAt(now) != data.weatherState) {
            changed = readWeather(data, now) || changed;
        }
        if (newDay || newReading) {
            updateSunTimes(now, newDay);
        }
        var battery = batteryPercent(System.getSystemStats().battery);
        var minuteOfDay = clock.hour * 60 + clock.min;
        var phase = DayPhase.at(minuteOfDay, _sunrise, _sunset);
        var sunDown = DayPhase.isSunDown(minuteOfDay, _sunrise, _sunset);
        var doNotDisturb = isDoNotDisturbOn();
        if (battery != data.battery || doNotDisturb != data.doNotDisturb || phase != data.phase
            || sunDown != data.sunDown) {
            data.battery = battery;
            data.doNotDisturb = doNotDisturb;
            data.phase = phase;
            data.sunDown = sunDown;
            changed = true;
        }
        return changed;
    }

    //! True while the watch reports do not disturb as on.
    private function isDoNotDisturbOn() as Boolean {
        var device = System.getDeviceSettings();
        return (device has :doNotDisturb) && device.doNotDisturb;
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

    //! Fills the weather fields from the last reading, aged to now. Returns true when any of
    //! them changed.
    private function readWeather(data as FaceData, now as Moment) as Boolean {
        var before = weatherValues(data);
        data.temperature = null;
        data.weather = WeatherKind.NONE;
        data.feelsLike = null;
        data.uvIndex = null;
        data.windKmh = null;
        data.windBearing = null;
        data.weatherState = stateAt(now);
        var conditions = _conditions;
        if (conditions != null && data.weatherState != WEATHER_MISSING) {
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
        }
        return differs(before, weatherValues(data));
    }

    //! weatherState of the last reading at now; WEATHER_MISSING without a reading.
    private function stateAt(now as Moment) as Number {
        var conditions = _conditions;
        if (conditions == null || conditions.temperature == null) {
            return WEATHER_MISSING;
        }
        var observed = conditions.observationTime;
        return weatherState(observed != null ? now.value() - observed.value() : 0);
    }

    //! Looks up sunrise and sunset at the reading's location on a new day, and when a new
    //! observation arrives, which may come from somewhere else.
    private function updateSunTimes(now as Moment, newDay as Boolean) as Void {
        var conditions = _conditions;
        if (!(Weather has :getSunrise) || conditions == null) {
            return;
        }
        var location = conditions.observationLocationPosition;
        var observed = conditions.observationTime;
        var stamp = observed != null ? observed.value() : 0;
        if (location == null || (!newDay && stamp == _sunObserved)) {
            return;
        }
        _sunObserved = stamp;
        var rise = Weather.getSunrise(location, now);
        var set = Weather.getSunset(location, now);
        if (rise == null || set == null) {
            // Polar day or night: keep the previous (or default) times.
            return;
        }
        _sunrise = minuteOfDay(rise);
        _sunset = minuteOfDay(set);
    }

    //! The weather fields of data, to compare before and after a reading.
    private static function weatherValues(data as FaceData) as Array<Number or Null> {
        return [data.temperature, data.weather, data.weatherState, data.feelsLike, data.uvIndex, data.windKmh,
                data.windBearing];
    }

    //! True when the weather cache must be read at nowMinute (minutes since the epoch): on the
    //! first read, WEATHER_READ_MINUTES after the last one (lastMinute) or when the clock went
    //! back, and every minute while the last reading is not usable.
    static function readsWeather(lastMinute as Number or Null, nowMinute as Number, usable as Boolean) as Boolean {
        return lastMinute == null || !usable || nowMinute - lastMinute >= WEATHER_READ_MINUTES
            || nowMinute < lastMinute;
    }

    //! True when two equally long lists of values differ anywhere.
    static function differs(a as Array<Number or Null>, b as Array<Number or Null>) as Boolean {
        for (var i = 0; i < a.size(); i++) {
            if (a[i] != b[i]) {
                return true;
            }
        }
        return false;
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
