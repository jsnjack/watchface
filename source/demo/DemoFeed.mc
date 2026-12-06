import Toybox.Lang;
import Toybox.System;

//! Replaces the live Feed in demo.jungle: it cycles through Demo.SCENARIOS, a new one every
//! Demo.SECONDS_PER_SCENARIO seconds, and logs memory use for each.
(:demo)
class Feed {
    private var _scenario as Number = -1;

    function initialize() {
    }

    //! Applies the scenario for the current second. Returns FEED_SETTINGS when it changed,
    //! so the view rebuilds the face for the scenario's settings, else FEED_UNCHANGED.
    function update(data as FaceData, settings as Settings) as Number {
        var clock = System.getClockTime();
        var scenario = ((clock.min * 60 + clock.sec) / Demo.SECONDS_PER_SCENARIO) % Demo.count();
        if (scenario == _scenario) {
            return FEED_UNCHANGED;
        }
        _scenario = scenario;
        Demo.apply(scenario, data, settings);
        var stats = System.getSystemStats();
        System.println("demo scenario=" + scenario + " usedMemory=" + stats.usedMemory + " totalMemory="
                       + stats.totalMemory + " label=" + Demo.LABELS[scenario]);
        return FEED_SETTINGS;
    }
}
