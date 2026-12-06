import Toybox.Lang;
import Toybox.System;

//! What Feed.update changed, so the view knows what to redraw.
enum {
    FEED_UNCHANGED = 0,
    //! New data: the foreground must be drawn again.
    FEED_DATA = 1,
    //! New settings (demo scenarios only): the face must be rebuilt.
    FEED_SETTINGS = 2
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

    //! Refreshes data when the minute has changed. Returns FEED_DATA when it did, else
    //! FEED_UNCHANGED; settings never change here.
    function update(data as FaceData, settings as Settings) as Number {
        var clock = System.getClockTime();
        var minute = clock.hour * 60 + clock.min;
        if (minute == _readMinute) {
            return FEED_UNCHANGED;
        }
        _source.read(data);
        _readMinute = minute;
        return FEED_DATA;
    }
}
