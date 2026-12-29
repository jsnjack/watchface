import Toybox.Graphics;
import Toybox.Lang;

//! A face draws in three layers, so that each is drawn only as often as it changes:
//! - the background (sky, landscape, contours), cached until backgroundKey changes, which
//!   happens a few times a day at most;
//! - the information (date, weather, battery, do not disturb), cached over the background
//!   until that data changes, a few times an hour at most;
//! - the time, drawn over the cached layers every minute.
class FaceRenderer {
    protected var _settings as Settings;

    function initialize(settings as Settings) {
        _settings = settings;
    }

    //! A number that changes whenever the background must be redrawn.
    function backgroundKey(data as FaceData) as Number {
        return isDark(data) ? 1 : 0;
    }

    //! Draws the parts that change a few times a day at most.
    function drawBackground(dc as Dc, data as FaceData) as Void {
    }

    //! Draws everything but the time over the background: date, weather, battery and, while it is
    //! on, the do not disturb glyph.
    function drawInfo(dc as Dc, data as FaceData) as Void {
    }

    //! Draws the time, the only thing that changes every minute.
    function drawTime(dc as Dc, data as FaceData) as Void {
    }

    //! True when this update uses the dark colours, from the appearance setting and whether the
    //! sun is down.
    protected function isDark(data as FaceData) as Boolean {
        return _settings.isDark(data.sunDown);
    }

    //! Date in the "Tue 27 Apr" order.
    protected function shortDate(data as FaceData) as String {
        return data.weekday + " " + data.day.toString() + " " + data.month;
    }
}
