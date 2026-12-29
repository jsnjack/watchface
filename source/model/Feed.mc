import Toybox.Lang;
import Toybox.System;

//! What Feed.update changed, so the view knows what to redraw.
enum {
    FEED_UNCHANGED = 0,
    //! A new minute: the time must be drawn again.
    FEED_TIME = 1,
    //! A new minute and new data besides (date, weather, battery, do not disturb or day phase):
    //! the information layer must be drawn again too.
    FEED_DATA = 2,
    //! New settings (demo scenarios only): the face must be rebuilt.
    FEED_SETTINGS = 3
}

//! Keeps the face's data current: it reads the watch's data once a minute.
//! demo.jungle replaces this class with the one in source/demo/DemoFeed.mc.
(:live)
class Feed {
    private var _source as DataSource;
    //! Minute of day of the last read.
    private var _readMinute as Number = -1;

    function initialize() {
        _source = new DataSource();
    }

    //! Refreshes data when the minute has changed. Returns FEED_DATA when more than the time
    //! changed, FEED_TIME when only the time did, else FEED_UNCHANGED; settings never change here.
    function update(data as FaceData, settings as Settings) as Number {
        var clock = System.getClockTime();
        var minute = clock.hour * 60 + clock.min;
        if (minute == _readMinute) {
            return FEED_UNCHANGED;
        }
        var changed = _source.read(data, clock);
        _readMinute = minute;
        return changed ? FEED_DATA : FEED_TIME;
    }
}
