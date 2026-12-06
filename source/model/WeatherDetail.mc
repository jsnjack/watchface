import Toybox.Lang;

//! The optional weather detail each face can show: the feels-like temperature, the UV
//! index or the wind. The "weatherDetail" setting picks one, or lets the face show
//! whichever is notable right now.
module WeatherDetail {
    //! Values of the "weatherDetail" setting.
    enum {
        SHOW_NOTABLE = 0,
        SHOW_FEELS = 1,
        SHOW_UV = 2,
        SHOW_WIND = 3,
        SHOW_OFF = 4
    }

    //! What a face draws in its detail slot.
    enum {
        FEELS = 0,
        UV = 1,
        WIND = 2,
        NONE = 3
    }

    //! "When notable" thresholds. UV 6 is "high" on the WHO scale; Beaufort force 5 (a fresh
    //! breeze) starts at 29 km/h.
    const UV_NOTABLE = 6;
    const WIND_NOTABLE_KMH = 30;
    //! Degrees between the feels-like and the measured temperature.
    const FEELS_NOTABLE_GAP = 3;

    //! The detail to draw for setting and data, or NONE. "When notable" uses only fresh
    //! readings and picks the value furthest above its threshold, relative to the threshold;
    //! ties go to UV, then wind. A pinned detail is also shown from a stale reading. A face
    //! that shows the feels-like temperature in a slot of its own passes withFeels false,
    //! so the detail never repeats it.
    function pick(setting as Number, data as FaceData, withFeels as Boolean) as Number {
        if (data.weatherState == WEATHER_MISSING) {
            return NONE;
        }
        if (setting == SHOW_FEELS) {
            return withFeels && data.feelsLike != null ? FEELS : NONE;
        }
        if (setting == SHOW_UV) {
            return data.uvIndex != null ? UV : NONE;
        }
        if (setting == SHOW_WIND) {
            return data.windKmh != null ? WIND : NONE;
        }
        if (setting != SHOW_NOTABLE || data.weatherState != WEATHER_FRESH) {
            return NONE;
        }
        // Scores are percent of the threshold, so 100 means "just notable".
        var best = NONE;
        var bestScore = 99;
        var uv = data.uvIndex;
        if (uv != null && uv * 100 / UV_NOTABLE > bestScore) {
            best = UV;
            bestScore = uv * 100 / UV_NOTABLE;
        }
        var wind = data.windKmh;
        if (wind != null && wind * 100 / WIND_NOTABLE_KMH > bestScore) {
            best = WIND;
            bestScore = wind * 100 / WIND_NOTABLE_KMH;
        }
        var feels = data.feelsLike;
        var temperature = data.temperature;
        if (withFeels && feels != null && temperature != null) {
            var gap = feels > temperature ? feels - temperature : temperature - feels;
            if (gap * 100 / FEELS_NOTABLE_GAP > bestScore) {
                best = FEELS;
            }
        }
        return best;
    }
}
