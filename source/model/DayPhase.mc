import Toybox.Lang;

//! Parts of the day that drive the Horizon colours and the automatic dark mode.
module DayPhase {
    enum {
        DAWN = 0,
        DAY = 1,
        DUSK = 2,
        NIGHT = 3
    }

    //! Used when the watch has no location for sunrise and sunset (minutes after midnight).
    const DEFAULT_SUNRISE = 420;
    const DEFAULT_SUNSET = 1170;

    //! Dawn runs from 45 min before sunrise to 60 min after; dusk mirrors it around sunset.
    const DAWN_BEFORE = 45;
    const DAWN_AFTER = 60;
    const DUSK_BEFORE = 60;
    const DUSK_AFTER = 45;

    //! True from sunset until sunrise (minutes after midnight): when the Auto appearance is dark.
    function isSunDown(minuteOfDay as Number, sunrise as Number, sunset as Number) as Boolean {
        return minuteOfDay < sunrise || minuteOfDay >= sunset;
    }

    //! Phase at minuteOfDay, given sunrise and sunset as minutes after midnight.
    function at(minuteOfDay as Number, sunrise as Number, sunset as Number) as Number {
        if (minuteOfDay >= sunrise - DAWN_BEFORE && minuteOfDay < sunrise + DAWN_AFTER) {
            return DAWN;
        }
        if (minuteOfDay >= sunrise + DAWN_AFTER && minuteOfDay < sunset - DUSK_BEFORE) {
            return DAY;
        }
        if (minuteOfDay >= sunset - DUSK_BEFORE && minuteOfDay < sunset + DUSK_AFTER) {
            return DUSK;
        }
        return NIGHT;
    }
}
