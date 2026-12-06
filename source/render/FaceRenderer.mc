import Toybox.Graphics;
import Toybox.Lang;

//! A face draws in two layers. The background (sky, landscape, contours) is rendered
//! into a cached bitmap and redrawn only when backgroundKey changes; the foreground
//! (time, date, weather, battery) is drawn over it on every update.
class FaceRenderer {
    protected var _settings as Settings;

    function initialize(settings as Settings) {
        _settings = settings;
    }

    //! A number that changes whenever the background must be redrawn.
    function backgroundKey(data as FaceData) as Number {
        return isDark(data) ? 1 : 0;
    }

    //! Draws the parts that change rarely; the result is cached in a bitmap.
    function drawBackground(dc as Dc, data as FaceData) as Void {
    }

    //! Draws the time, date, weather and battery over the background.
    function drawForeground(dc as Dc, data as FaceData) as Void {
    }

    //! True when this update uses the dark colours, from the appearance setting and the time of day.
    protected function isDark(data as FaceData) as Boolean {
        return _settings.isDark(data.isNight());
    }

    //! Date in the "Tue 27 Apr" order.
    protected function shortDate(data as FaceData) as String {
        return data.weekday + " " + data.day.toString() + " " + data.month;
    }
}
