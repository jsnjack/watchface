import Toybox.Lang;

//! The optional weather details each face can show: the UV index, the wind and the
//! feels-like temperature. The "weatherDetail" setting pins one of them, or lets the face
//! show every one that is notable right now.
module WeatherDetail {
    //! Values of the "weatherDetail" setting.
    enum {
        SHOW_NOTABLE = 0,
        SHOW_FEELS = 1,
        SHOW_UV = 2,
        SHOW_WIND = 3,
        SHOW_OFF = 4
    }

    //! The details a face can draw.
    enum {
        FEELS = 0,
        UV = 1,
        WIND = 2
    }

    //! "When notable" thresholds. UV 3 is "moderate" on the WHO scale, where sun protection
    //! starts to be advised.
    const UV_NOTABLE = 3;
    //! Beaufort force 4 (a moderate breeze) starts at 20 km/h: riding into it is hard work.
    const WIND_NOTABLE_KMH = 20;
    //! Degrees between the feels-like and the measured temperature.
    const FEELS_NOTABLE_GAP = 3;

    //! The details to draw for setting and data, in drawing order: UV, wind, feels-like. A
    //! pinned detail is drawn whenever the reading has it, even a stale one. "When notable" uses
    //! only a fresh reading and returns every value at or over its threshold. A face that
    //! shows the feels-like temperature in a slot of its own passes withFeels false, so the
    //! details never repeat it.
    function pick(setting as Number, data as FaceData, withFeels as Boolean) as Array<Number> {
        var kinds = [] as Array<Number>;
        if (data.weatherState == WEATHER_MISSING) {
            return kinds;
        }
        var uv = data.uvIndex;
        var wind = data.windKmh;
        var feels = withFeels ? data.feelsLike : null;
        if (setting == SHOW_UV || setting == SHOW_WIND || setting == SHOW_FEELS) {
            if (setting == SHOW_UV && uv != null) {
                kinds.add(UV);
            } else if (setting == SHOW_WIND && wind != null) {
                kinds.add(WIND);
            } else if (setting == SHOW_FEELS && feels != null) {
                kinds.add(FEELS);
            }
            return kinds;
        }
        if (setting != SHOW_NOTABLE || data.weatherState != WEATHER_FRESH) {
            return kinds;
        }
        if (uv != null && uv >= UV_NOTABLE) {
            kinds.add(UV);
        }
        if (wind != null && wind >= WIND_NOTABLE_KMH) {
            kinds.add(WIND);
        }
        var temperature = data.temperature;
        if (feels != null && temperature != null) {
            var gap = feels > temperature ? feels - temperature : temperature - feels;
            if (gap >= FEELS_NOTABLE_GAP) {
                kinds.add(FEELS);
            }
        }
        return kinds;
    }

    //! How many details at the front of a line give way so that it fits in maxWidth: widths
    //! are the details' widths in drawing order, gap the space between two of them. The first
    //! ones give way (UV, then wind), and the last one always stays.
    function dropped(widths as Array<Number>, gap as Number, maxWidth as Number) as Number {
        var width = 0;
        for (var i = 0; i < widths.size(); i++) {
            width += widths[i];
        }
        width += gap * (widths.size() - 1);
        var drop = 0;
        while (width > maxWidth && drop < widths.size() - 1) {
            width -= widths[drop] + gap;
            drop++;
        }
        return drop;
    }
}
