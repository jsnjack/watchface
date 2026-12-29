import Toybox.Lang;

//! How much to trust the weather reading.
enum {
    WEATHER_FRESH = 0,
    WEATHER_STALE = 1,
    WEATHER_MISSING = 2
}

//! A snapshot of everything the faces display, refreshed once a minute.
class FaceData {
    var hour as Number = 0;
    var minute as Number = 0;
    var weekday as String = "";
    var day as Number = 1;
    var month as String = "";
    //! Degrees Celsius; null when no usable reading exists.
    var temperature as Number or Null = null;
    //! A WeatherKind value.
    var weather as Number = WeatherKind.NONE;
    var weatherState as Number = WEATHER_MISSING;
    //! Feels-like temperature (wind chill or heat index) in °C; null when unknown.
    var feelsLike as Number or Null = null;
    //! UV index, rounded; null when unknown.
    var uvIndex as Number or Null = null;
    //! Wind speed in km/h, rounded; null when unknown.
    var windKmh as Number or Null = null;
    //! Direction the wind comes from, in degrees clockwise from north; null when unknown.
    var windBearing as Number or Null = null;
    //! 0..100
    var battery as Number = 0;
    //! True while the watch's do not disturb mode is on.
    var doNotDisturb as Boolean = false;
    //! A DayPhase value.
    var phase as Number = DayPhase.DAY;
    //! True from sunset until sunrise; the Auto appearance is dark then.
    var sunDown as Boolean = false;

    function initialize() {
    }

    //! True between the end of dusk and the start of dawn.
    function isNight() as Boolean {
        return phase == DayPhase.NIGHT;
    }

    //! "HH" in 24-hour format.
    function hours() as String {
        return hour.format("%02d");
    }

    //! "MM"
    function minutes() as String {
        return minute.format("%02d");
    }
}
