import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

//! Terrain: a topographic map whose contour lines break around the information,
//! as maps break them around labels. The contours are pre-rendered by tools/assets.py.
class TerrainFace extends FaceRenderer {
    enum { BATTERY_GAUGE, BATTERY_SPOT, BATTERY_SCALE }

    //! Scale bar: five 20% segments.
    static const SCALE_SEGMENTS = 5;
    private const SCALE_SEGMENT_W = 16;
    private const SCALE_H = 6;

    private var _time as FontType;
    private var _timeTop as Number;
    private var _timeCap as Number;
    private var _textBold as FontType;
    private var _label as FontType;

    function initialize(settings as Settings) {
        FaceRenderer.initialize(settings);
        if (settings.boldTime) {
            _time = WatchUi.loadResource(Rez.Fonts.TrTimeB) as FontType;
            _timeTop = Gen.TrTimeB_TOP;
            _timeCap = Gen.TrTimeB_CAP;
        } else {
            _time = WatchUi.loadResource(Rez.Fonts.TrTimeR) as FontType;
            _timeTop = Gen.TrTimeR_TOP;
            _timeCap = Gen.TrTimeR_CAP;
        }
        _textBold = WatchUi.loadResource(Rez.Fonts.TrTextB) as FontType;
        _label = WatchUi.loadResource(Rez.Fonts.TrLabel) as FontType;
    }

    function drawBackground(dc as Dc, data as FaceData) as Void {
        var ids = [
            Rez.Drawables.TerrainSageLight, Rez.Drawables.TerrainSageDark,
            Rez.Drawables.TerrainForestLight, Rez.Drawables.TerrainForestDark,
            Rez.Drawables.TerrainSandLight, Rez.Drawables.TerrainSandDark
        ];
        var map = WatchUi.loadResource(ids[_settings.palette * 2 + (isDark(data) ? 1 : 0)]) as BitmapResource;
        dc.drawBitmap(0, 0, map);
    }

    function drawInfo(dc as Dc, data as FaceData) as Void {
        var dark = isDark(data);
        var ink = color(dark, Palette.TR_INK);
        var soft = color(dark, Palette.TR_SOFT);
        var paper = color(dark, Palette.TR_PAPER);

        drawBattery(dc, data.battery, dark, ink, paper);

        // The date column sits left of the time, right-aligned against the rule. The weather details
        // follow the date, one per line; the rule spans the column.
        var details = WeatherDetail.pick(_settings.detail, data, true);
        var columnBottom = details.size() > 0
            ? Gen.TR_DETAIL_Y + (details.size() - 1) * Gen.TR_DETAIL_STEP + Gen.TrLabel_CAP
            : Gen.TR_DATE_Y + 32;
        dc.setColor(soft, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(Gen.TR_RULE_X, Gen.TR_DATE_Y - 2, 1, columnBottom - Gen.TR_DATE_Y + 2);
        var weekday = data.weekday.toUpper();
        Draw.text(dc, Gen.TR_DATE_RIGHT, Gen.TR_DATE_Y, _label, Gen.TrLabel_TOP, weekday,
                  Graphics.TEXT_JUSTIFY_RIGHT);
        if (data.doNotDisturb) {
            var glyphX = Gen.TR_DATE_RIGHT - dc.getTextWidthInPixels(weekday, _label) - Draw.DND_GAP - Draw.DND_SIZE;
            Draw.dndGlyph(dc, glyphX, Gen.TR_DATE_Y, Gen.TrLabel_CAP, ink, paper);
        }
        dc.setColor(ink, Graphics.COLOR_TRANSPARENT);
        Draw.text(dc, Gen.TR_DATE_RIGHT, Gen.TR_DATE_Y + 16, _textBold, Gen.TrTextB_TOP,
                  data.day.toString() + " " + data.month, Graphics.TEXT_JUSTIFY_RIGHT);
        for (var i = 0; i < details.size(); i++) {
            Draw.details(dc, Gen.TR_DATE_RIGHT, Gen.TR_DETAIL_Y + i * Gen.TR_DETAIL_STEP, _label, Gen.TrLabel_TOP,
                         Gen.TrLabel_CAP, [details[i]], Draw.SIZE, data, ink, soft, Graphics.TEXT_JUSTIFY_RIGHT, true);
        }

        Draw.weatherGroup(dc, Draw.CENTER, Gen.TR_WEATHER_Y, _textBold, Gen.TrTextB_TOP, Gen.TrTextB_CAP, data, ink,
                          soft, color(dark, Palette.TR_ACCENT), paper);
    }

    //! Draws the stacked time on the right, where a sleeve does not cover it.
    function drawTime(dc as Dc, data as FaceData) as Void {
        dc.setColor(color(isDark(data), Palette.TR_INK), Graphics.COLOR_TRANSPARENT);
        var left = Gen.TR_TIME_LEFT;
        Draw.text(dc, left, Gen.TR_TIME_TOP, _time, _timeTop, data.hours(), Graphics.TEXT_JUSTIFY_LEFT);
        Draw.text(dc, left, Gen.TR_TIME_TOP + _timeCap + Gen.TR_TIME_GAP, _time, _timeTop, data.minutes(),
                  Graphics.TEXT_JUSTIFY_LEFT);
    }

    private function drawBattery(dc as Dc, pct as Number, dark as Boolean, ink as Number, paper as Number) as Void {
        var low = Draw.isLow(pct);
        var lowColor = Palette.lowBattery(dark);
        var str = Draw.percent(pct);
        var y = Gen.TR_BATTERY_Y;
        var style = _settings.batteryStyle;
        if (style == BATTERY_SCALE) {
            drawScaleBar(dc, pct, low ? lowColor : ink, ink, paper);
            return;
        }
        var width = dc.getTextWidthInPixels(str, _textBold) + (style == BATTERY_SPOT ? 16 : 24);
        var x = Draw.CENTER - width / 2;
        if (style == BATTERY_SPOT) {
            // A map spot height: summit triangle and value.
            dc.setAntiAlias(true);
            dc.setColor(low ? lowColor : ink, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[x + 5, y + 1], [x + 11, y + 12], [x - 1, y + 12]]);
            dc.setAntiAlias(false);
            x += 16;
        } else {
            Draw.batteryGlyph(dc, x, y + 3, pct, ink, low ? lowColor : ink, paper);
            x += 24;
        }
        dc.setColor(ink, Graphics.COLOR_TRANSPARENT);
        Draw.text(dc, x, y, _textBold, Gen.TrTextB_TOP, str, Graphics.TEXT_JUSTIFY_LEFT);
    }

    //! A map scale bar of five 20% segments, filled up to the charge, with "0" and the value at its ends.
    private function drawScaleBar(dc as Dc, pct as Number, fill as Number, ink as Number, paper as Number) as Void {
        var w = SCALE_SEGMENT_W * SCALE_SEGMENTS;
        var x0 = Draw.CENTER - w / 2;
        var y = Gen.TR_BATTERY_Y + 2;
        dc.setColor(ink, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(x0, y, w, SCALE_H);
        dc.setColor(paper, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(x0 + 1, y + 1, w - 2, SCALE_H - 2);
        dc.setColor(fill, Graphics.COLOR_TRANSPARENT);
        var filled = Math.round((w - 2) * pct / 100.0).toNumber();
        dc.fillRectangle(x0 + 1, y + 1, filled, SCALE_H - 2);
        dc.setColor(ink, Graphics.COLOR_TRANSPARENT);
        for (var i = 1; i < SCALE_SEGMENTS; i++) {
            dc.fillRectangle(x0 + i * SCALE_SEGMENT_W, y, 1, SCALE_H);
        }
        Draw.text(dc, x0 - 4, y - 2, _label, Gen.TrLabel_TOP, "0", Graphics.TEXT_JUSTIFY_RIGHT);
        Draw.text(dc, x0 + w + 5, y - 2, _label, Gen.TrLabel_TOP, Draw.percent(pct), Graphics.TEXT_JUSTIFY_LEFT);
    }

    private function color(dark as Boolean, field as Number) as Number {
        return Palette.terrain(_settings.palette, dark, field);
    }
}
