import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

//! Orbital: stacked hours and minutes in two colours, date and weather in a column, and a
//! battery indicator that follows the bezel (arc, ticks or cells). The slot opposite the
//! weather details shows the feels-like temperature, or the battery percentage when it is low.
class OrbitalFace extends FaceRenderer {
    enum { BATTERY_ARC, BATTERY_TICKS, BATTERY_CELLS }
    //! What the slot opposite the weather details shows.
    enum { SLOT_NONE, SLOT_FEELS, SLOT_BATTERY }

    static const TICKS = 60;
    static const CELLS = 15;
    //! The cell gauge spans 270 degrees, open at the bottom, starting at 7:30.
    static const CELLS_START = 225;
    static const CELLS_SPAN = 270;
    private const CELL_GAP = 4;
    private const CELL_PEN = 8;
    private const KNOB_R = 6;

    protected var _hours as FontType;
    protected var _hoursTop as Number;
    protected var _hoursCap as Number;
    //! The minutes' font: the hours' font on Orbital, the regular weight on Orbit.
    protected var _minutes as FontType;
    protected var _minutesTop as Number;
    protected var _minutesCap as Number;
    protected var _textBold as FontType;
    protected var _text as FontType;

    function initialize(settings as Settings) {
        FaceRenderer.initialize(settings);
        if (settings.boldTime) {
            _hours = WatchUi.loadResource(Rez.Fonts.OrTimeB) as FontType;
            _hoursTop = Gen.OrTimeB_TOP;
            _hoursCap = Gen.OrTimeB_CAP;
        } else {
            _hours = WatchUi.loadResource(Rez.Fonts.OrTimeR) as FontType;
            _hoursTop = Gen.OrTimeR_TOP;
            _hoursCap = Gen.OrTimeR_CAP;
        }
        _minutes = _hours;
        _minutesTop = _hoursTop;
        _minutesCap = _hoursCap;
        _textBold = WatchUi.loadResource(Rez.Fonts.OrTextB) as FontType;
        _text = WatchUi.loadResource(Rez.Fonts.OrText) as FontType;
    }

    function drawBackground(dc as Dc, data as FaceData) as Void {
        var dark = isDark(data);
        var bg = color(dark, Palette.OR_BG);
        dc.setColor(bg, bg);
        dc.clear();
        var bg2 = color(dark, Palette.OR_BG2);
        if (bg2 != Palette.NONE) {
            dc.setColor(bg2, Graphics.COLOR_TRANSPARENT);
            Draw.checker(dc, 0, 0, Draw.SIZE, Draw.SIZE, 0);
        }
    }

    function drawInfo(dc as Dc, data as FaceData) as Void {
        var dark = isDark(data);
        var ink = color(dark, Palette.OR_INK);
        var fill = Draw.isLow(data.battery) ? Palette.lowBattery(dark) : color(dark, Palette.OR_FILL);
        var style = _settings.batteryStyle;
        if (style == BATTERY_TICKS) {
            drawTicks(dc, data.battery, fill, color(dark, Palette.OR_TRACK), color(dark, Palette.OR_BG),
                      color(dark, Palette.OR_KNOB));
        } else if (style == BATTERY_CELLS) {
            drawCells(dc, data.battery, fill, color(dark, Palette.OR_TRACK));
        } else {
            drawArc(dc, data.battery, fill, color(dark, Palette.OR_TRACK), color(dark, Palette.OR_BG),
                    color(dark, Palette.OR_KNOB));
        }
        var soft = color(dark, Palette.OR_SOFT);
        var slotY = style == BATTERY_CELLS ? Gen.OR_CELLS_BATTERY_Y : Gen.OR_BATTERY_Y;
        var slot = slotContent(data);
        if (slot == SLOT_BATTERY) {
            dc.setColor(fill, Graphics.COLOR_TRANSPARENT);
            Draw.text(dc, Draw.CENTER, slotY, _textBold, Gen.OrTextB_TOP, Draw.percent(data.battery),
                      Graphics.TEXT_JUSTIFY_CENTER);
        } else if (slot == SLOT_FEELS) {
            Draw.details(dc, Draw.CENTER, slotY, _textBold, Gen.OrTextB_TOP, Gen.OrTextB_CAP, [WeatherDetail.FEELS],
                         Draw.SIZE, data, ink, soft, Graphics.TEXT_JUSTIFY_CENTER, false);
        }

        drawColumn(dc, data, timeBottom(), dark, ink, soft);
        // Under the date: beside the widest weekday the glyph would touch the battery ring.
        if (data.doNotDisturb) {
            Draw.dndGlyph(dc, Gen.OR_COL_RIGHT - Draw.DND_SIZE, Gen.OR_DND_Y, Draw.DND_SIZE, ink, paper(dark));
        }

        // The weather details share the line opposite that slot. The feels-like temperature has the
        // slot, so the line shows it only when the low battery takes the slot instead.
        var detailY = style == BATTERY_CELLS ? Gen.OR_CELLS_DETAIL_Y : Gen.OR_DETAIL_Y;
        Draw.details(dc, Draw.CENTER, detailY, _text, Gen.OrText_TOP, Gen.OrText_CAP,
                     WeatherDetail.pick(_settings.detail, data, slot != SLOT_FEELS), Gen.OR_DETAIL_W, data, ink,
                     soft, Graphics.TEXT_JUSTIFY_CENTER, false);
    }

    //! The battery percentage when the battery is low, otherwise the feels-like temperature
    //! when the weather reading has one.
    static function slotContent(data as FaceData) as Number {
        if (Draw.isLow(data.battery)) {
            return SLOT_BATTERY;
        }
        return data.weatherState != WEATHER_MISSING && data.feelsLike != null ? SLOT_FEELS : SLOT_NONE;
    }

    //! Draws the stacked time on the right, where a sleeve does not cover it, left-aligned so the
    //! column edge stays put: hours in ink, minutes in minuteColor.
    function drawTime(dc as Dc, data as FaceData) as Void {
        var dark = isDark(data);
        var left = Gen.OR_TIME_LEFT;
        var top = Gen.OR_TIME_TOP;
        dc.setColor(color(dark, Palette.OR_INK), Graphics.COLOR_TRANSPARENT);
        Draw.text(dc, left, top, _hours, _hoursTop, data.hours(), Graphics.TEXT_JUSTIFY_LEFT);
        dc.setColor(minuteColor(dark), Graphics.COLOR_TRANSPARENT);
        Draw.text(dc, left, top + _hoursCap + Gen.OR_TIME_GAP, _minutes, _minutesTop, data.minutes(),
                  Graphics.TEXT_JUSTIFY_LEFT);
    }

    //! Colour of the minutes: the palette's minute colour, for the two-tone time.
    protected function minuteColor(dark as Boolean) as Number {
        return color(dark, Palette.OR_MINUTE);
    }

    //! Bottom of the minutes, which the column's weather lines up with.
    protected function timeBottom() as Number {
        return Gen.OR_TIME_TOP + _hoursCap + Gen.OR_TIME_GAP + _minutesCap;
    }

    //! Draws the divider and the column left of it, right-aligned at OR_COL_RIGHT: weekday and
    //! date at the top, weather at the bottom, which is aligned with the bottom of the minutes.
    protected function drawColumn(dc as Dc, data as FaceData, bottom as Number, dark as Boolean, ink as Number,
                                  soft as Number) as Void {
        dc.setColor(color(dark, Palette.OR_RULE), Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(Gen.OR_DIVIDER_X, Gen.OR_COL_TOP - 2, 1, bottom - Gen.OR_COL_TOP - 4);
        var x = Gen.OR_COL_RIGHT;
        dc.setColor(ink, Graphics.COLOR_TRANSPARENT);
        Draw.text(dc, x, Gen.OR_COL_TOP, _textBold, Gen.OrTextB_TOP, data.weekday, Graphics.TEXT_JUSTIFY_RIGHT);
        dc.setColor(soft, Graphics.COLOR_TRANSPARENT);
        Draw.text(dc, x, Gen.OR_COL_TOP + 24, _text, Gen.OrText_TOP, data.month + " " + data.day.toString(),
                  Graphics.TEXT_JUSTIFY_RIGHT);
        drawWeather(dc, data, x, bottom - 6 - Gen.OrTextB_CAP, ink, soft, color(dark, Palette.OR_ACCENT),
                    paper(dark));
    }

    // ------------------------------------------------------------ indicators
    private function drawArc(dc as Dc, pct as Number, fill as Number, track as Number, bg as Number,
                             knob as Number) as Void {
        var r = Gen.OR_RING_R;
        var c = Draw.CENTER;
        dc.setAntiAlias(true);
        dc.setColor(track, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawCircle(c, c, r);
        dc.setColor(fill, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(Gen.OR_RING_PEN);
        if (pct >= 100) {
            dc.drawCircle(c, c, r);
        } else if (pct > 0) {
            dc.drawArc(c, c, r, Graphics.ARC_CLOCKWISE, 90, batteryAngle(pct));
        }
        dc.setPenWidth(1);
        // rounded start cap at 12 o'clock
        dc.fillCircle(c, c - r, Gen.OR_RING_PEN / 2.0);
        var p = polar(r, batteryAngle(pct));
        dc.setColor(bg, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(p[0], p[1], KNOB_R + 2);
        dc.setColor(knob, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(p[0], p[1], KNOB_R);
        dc.setAntiAlias(false);
    }

    private function drawTicks(dc as Dc, pct as Number, fill as Number, track as Number, bg as Number,
                               knob as Number) as Void {
        var lit = ticksLit(pct);
        dc.setAntiAlias(true);
        for (var i = 0; i < TICKS; i++) {
            var deg = 90 - i * 6;
            if (i < lit) {
                dc.setColor(fill, Graphics.COLOR_TRANSPARENT);
                tick(dc, deg, i % 5 == 0 ? 112 : 115, 126, 2.4);
            } else {
                dc.setColor(track, Graphics.COLOR_TRANSPARENT);
                tick(dc, deg, i % 5 == 0 ? 116 : 120, 126, 1.6);
            }
        }
        var p = polar(120, batteryAngle(pct));
        dc.setColor(bg, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(p[0], p[1], 8);
        dc.setColor(knob, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(p[0], p[1], 5.5);
        dc.setAntiAlias(false);
    }

    private function drawCells(dc as Dc, pct as Number, fill as Number, track as Number) as Void {
        var lit = cellsLit(pct);
        var step = CELLS_SPAN / CELLS;
        dc.setAntiAlias(true);
        dc.setPenWidth(CELL_PEN);
        for (var i = 0; i < CELLS; i++) {
            var a0 = CELLS_START - i * step;
            dc.setColor(i < lit ? fill : track, Graphics.COLOR_TRANSPARENT);
            dc.drawArc(Draw.CENTER, Draw.CENTER, 120, Graphics.ARC_CLOCKWISE, a0, a0 - step + CELL_GAP);
        }
        dc.setPenWidth(1);
        dc.setAntiAlias(false);
    }

    //! Weather icon above the temperature, both right-aligned at x; tempY is the temperature's cap top.
    protected function drawWeather(dc as Dc, data as FaceData, x as Number, tempY as Number, ink as Number,
                                 soft as Number, accent as Number, bg as Number) as Void {
        var stale = data.weatherState == WEATHER_STALE;
        var textColor = stale ? soft : ink;
        if (data.weather != WeatherKind.NONE && data.temperature != null) {
            Draw.weatherIcon(dc, x - 11.0, tempY - 18.0, 22.0, data.weather, textColor, stale ? soft : accent, bg,
                             data.isNight());
        }
        dc.setColor(textColor, Graphics.COLOR_TRANSPARENT);
        Draw.text(dc, x, tempY, _textBold, Gen.OrTextB_TOP, Draw.temperature(data.temperature),
                  Graphics.TEXT_JUSTIFY_RIGHT);
    }

    // ---------------------------------------------------------------- helpers
    //! Colour field of the selected palette.
    protected function color(dark as Boolean, field as Number) as Number {
        return Palette.orbital(_settings.palette, dark, field);
    }

    //! The colour behind the column, for glyph cut-outs.
    protected function paper(dark as Boolean) as Number {
        var bg2 = color(dark, Palette.OR_BG2);
        return bg2 != Palette.NONE ? bg2 : color(dark, Palette.OR_BG);
    }

    private function tick(dc as Dc, deg as Number, r0 as Number, r1 as Number, w as Float) as Void {
        var a = Math.toRadians(deg);
        var dx = Math.cos(a);
        var dy = -Math.sin(a);
        var nx = -dy * w / 2;
        var ny = dx * w / 2;
        var c = Draw.CENTER;
        var x0 = c + dx * r0;
        var y0 = c + dy * r0;
        var x1 = c + dx * r1;
        var y1 = c + dy * r1;
        dc.fillPolygon([[x0 + nx, y0 + ny], [x1 + nx, y1 + ny], [x1 - nx, y1 - ny], [x0 - nx, y0 - ny]]);
    }

    private function polar(r as Number, deg as Float) as Array<Float> {
        var a = Math.toRadians(deg);
        return [Draw.CENTER + r * Math.cos(a), Draw.CENTER - r * Math.sin(a)] as Array<Float>;
    }

    //! Dc angle of the battery level: 90 (12 o'clock) at 0%, clockwise to -270 at 100%.
    static function batteryAngle(pct as Number) as Float {
        return 90 - 360.0 * pct / 100;
    }

    //! Ticks shown as charged, out of TICKS, rounded to the nearest tick.
    static function ticksLit(pct as Number) as Number {
        return Math.round(TICKS * pct / 100.0).toNumber();
    }

    //! Cells shown as charged; any charge above a whole cell lights the next one.
    static function cellsLit(pct as Number) as Number {
        return Math.ceil(CELLS * pct / 100.0).toNumber();
    }
}
