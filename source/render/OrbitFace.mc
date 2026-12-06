import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! Orbit: Orbital with bold hours over lighter minutes and a stacked date (weekday in small
//! capitals over day and month) without a divider. Its defaults, the Graphite palette and
//! the ticks with their planet knob, give the black-and-white concept look.
class OrbitFace extends OrbitalFace {
    //! Space between the weekday's cap top and the date's (px).
    private const DATE_STEP = 19;

    private var _minutes as FontType;
    private var _minutesTop as Number;
    private var _minutesCap as Number;

    function initialize(settings as Settings) {
        OrbitalFace.initialize(settings);
        _minutes = WatchUi.loadResource(Rez.Fonts.OrTimeR) as FontType;
        _minutesTop = Gen.OrTimeR_TOP;
        _minutesCap = Gen.OrTimeR_CAP;
    }

    //! Both lines in ink: Orbit contrasts the hours and minutes by weight, not colour.
    protected function drawTime(dc as Dc, data as FaceData, ink as Number, minute as Number) as Number {
        var right = Gen.OR_TIME_RIGHT;
        var top = Gen.OR_TIME_TOP;
        dc.setColor(ink, Graphics.COLOR_TRANSPARENT);
        Draw.text(dc, right, top, _hours, _hoursTop, data.hours(), Graphics.TEXT_JUSTIFY_RIGHT);
        var minutesY = top + _hoursCap + Gen.OR_TIME_GAP;
        Draw.text(dc, right, minutesY, _minutes, _minutesTop, data.minutes(), Graphics.TEXT_JUSTIFY_RIGHT);
        return minutesY + _minutesCap;
    }

    protected function drawColumn(dc as Dc, data as FaceData, bottom as Number, dark as Boolean, ink as Number,
                                  soft as Number) as Void {
        var x = Gen.OR_COL_X;
        dc.setColor(soft, Graphics.COLOR_TRANSPARENT);
        Draw.text(dc, x, Gen.OR_COL_TOP, _text, Gen.OrText_TOP, data.weekday.toUpper(), Graphics.TEXT_JUSTIFY_LEFT);
        dc.setColor(ink, Graphics.COLOR_TRANSPARENT);
        Draw.text(dc, x, Gen.OR_COL_TOP + DATE_STEP, _textBold, Gen.OrTextB_TOP,
                  data.day.toString() + " " + data.month, Graphics.TEXT_JUSTIFY_LEFT);
        drawWeather(dc, data, x, bottom - 6 - Gen.OrTextB_CAP, ink, soft, color(dark, Palette.OR_ACCENT),
                    paper(dark));
    }
}
