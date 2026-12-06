import Toybox.Graphics;
import Toybox.Lang;

//! Line: Horizon drawn as thin lines on a plain sky. The sun is two rings, and with the
//! trail battery style the near ridge line fills with the accent colour up to the charge
//! level. Sky and sun colours come from the Horizon palette; the lines from Gen.LN_PAL.
class LineFace extends HorizonFace {
    //! The lines sit this far above the Horizon ridge heights (px).
    private const LIFT = 4;
    private const RING_INNER = 11;
    private const RING_OUTER = 17;
    //! Gap between the trail marker and the top of the percentage below it (px).
    private const LABEL_GAP = 9;
    //! The percentage follows the marker but stays inside this range of x.
    private const LABEL_MIN_X = 86;
    private const LABEL_MAX_X = 174;
    //! Rain is a hatch over the sky with this line spacing (px).
    private const RAIN_STEP = 5;

    function initialize(settings as Settings) {
        HorizonFace.initialize(settings);
    }

    function drawBackground(dc as Dc, data as FaceData) as Void {
        var dark = isDark(data);
        var ph = phase(data);
        var pal = _settings.palette;
        var kind = sky(data);
        var skyA = Palette.horizon(pal, dark, ph, Palette.HZ_SKY_A);
        dc.setColor(skyA, skyA);
        dc.clear();
        dc.setColor(Palette.horizon(pal, dark, ph, Palette.HZ_SKY_B), Graphics.COLOR_TRANSPARENT);
        // No horizon glow: without filled ridges to cover it, its band would show as a box.
        Draw.checker(dc, 0, 0, Draw.SIZE, Draw.SIZE, 0);

        var mid = Palette.line(pal, dark, Palette.LN_MID);
        if (!WeatherKind.hidesSun(kind)) {
            var pos = sunPosition(ph);
            // The night sun colour is meant for a filled moon; a thin ring needs the line colour.
            var ring = ph == DayPhase.NIGHT ? mid : Palette.horizon(pal, dark, ph, Palette.HZ_SUN);
            dc.setAntiAlias(true);
            dc.setColor(ring, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(2);
            dc.drawCircle(pos[0], pos[1], RING_INNER);
            dc.setPenWidth(1);
            dc.drawCircle(pos[0], pos[1], RING_OUTER);
            dc.setAntiAlias(false);
        }

        var near = Palette.line(pal, dark, Palette.LN_NEAR);
        ridgeLine(dc, Gen.RIDGE_0, 1, Palette.line(pal, dark, Palette.LN_FAR), Draw.SIZE, near);
        ridgeLine(dc, Gen.RIDGE_1, 1, mid, Draw.SIZE, near);
        // With the trail style the near line is the battery gauge, drawn in the foreground.
        if (_settings.batteryStyle != HorizonFace.BATTERY_TRAIL) {
            ridgeLine(dc, Gen.RIDGE_3, 2, near, Draw.SIZE, near);
        }
        if (kind == WeatherKind.RAIN || kind == WeatherKind.THUNDER) {
            dc.setColor(mid, Graphics.COLOR_TRANSPARENT);
            Draw.hatch(dc, 40, 176, 180, 14, RAIN_STEP);
        }
    }

    //! The date line in capitals, "TUE 27 APR".
    protected function dateText(data as FaceData) as String {
        return shortDate(data).toUpper();
    }

    protected function drawBattery(dc as Dc, data as FaceData, dark as Boolean, ph as Number) as Void {
        var low = Draw.isLow(data.battery);
        var color = low ? Palette.lowBattery(dark) : Palette.horizonInk(dark, Palette.HZ_TEXT);
        var str = Draw.percent(data.battery);
        var style = _settings.batteryStyle;
        if (style == HorizonFace.BATTERY_TRAIL) {
            var accent = low ? color : Palette.horizonInk(dark, Palette.HZ_ACCENT);
            var cut = HorizonFace.TRAIL_X0 + (HorizonFace.TRAIL_X1 - HorizonFace.TRAIL_X0) * data.battery / 100;
            ridgeLine(dc, Gen.RIDGE_3, 2, accent, cut, Palette.line(_settings.palette, dark, Palette.LN_NEAR));
            var markerY = HorizonFace.ridgeY(Gen.RIDGE_3, cut) - LIFT + 1;
            dc.setAntiAlias(true);
            dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(cut, markerY, 4);
            dc.setAntiAlias(false);
            var labelX = cut < LABEL_MIN_X ? LABEL_MIN_X : (cut > LABEL_MAX_X ? LABEL_MAX_X : cut);
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            Draw.text(dc, labelX, markerY + LABEL_GAP, _small, Gen.HzSmall_TOP, str, Graphics.TEXT_JUSTIFY_CENTER);
            return;
        }
        var y = Gen.HZ_BATTERY_Y;
        if (style == HorizonFace.BATTERY_RIDGE) {
            var width = dc.getTextWidthInPixels(str, _small) + 22;
            var x = Draw.CENTER - width / 2;
            Draw.batteryGlyph(dc, x, y, data.battery, color, color,
                              Palette.horizon(_settings.palette, dark, ph, Palette.HZ_SKY_B));
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            Draw.text(dc, x + 22, y - 1, _small, Gen.HzSmall_TOP, str, Graphics.TEXT_JUSTIFY_LEFT);
        } else {
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            Draw.text(dc, Draw.CENTER, y - 1, _small, Gen.HzSmall_TOP, str, Graphics.TEXT_JUSTIFY_CENTER);
        }
    }

    //! Draws ridge ys, lifted by LIFT, as a line width px thick across the screen: in before
    //! up to x = cut and in after beyond it. Non-anti-aliased, so both colours cover the same
    //! pixels a single-colour line would.
    private function ridgeLine(dc as Dc, ys as ByteArray, width as Number, before as Number, cut as Number,
                               after as Number) as Void {
        dc.setAntiAlias(false);
        dc.setPenWidth(1);
        for (var i = 0; i < Gen.RIDGE_POINTS - 1; i++) {
            var x0 = Gen.RIDGE_X0 + i * Gen.RIDGE_STEP;
            var x1 = x0 + Gen.RIDGE_STEP;
            var y0 = ys[i] - LIFT;
            var y1 = ys[i + 1] - LIFT;
            if (x1 <= cut) {
                segment(dc, x0, y0, x1, y1, width, before);
            } else if (x0 >= cut) {
                segment(dc, x0, y0, x1, y1, width, after);
            } else {
                var yc = HorizonFace.ridgeY(ys, cut) - LIFT;
                segment(dc, x0, y0, cut, yc, width, before);
                segment(dc, cut, yc, x1, y1, width, after);
            }
        }
    }

    private function segment(dc as Dc, x0 as Number, y0 as Number, x1 as Number, y1 as Number, width as Number,
                             color as Number) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        for (var d = 0; d < width; d++) {
            dc.drawLine(x0, y0 + d, x1, y1 + d);
        }
    }
}
