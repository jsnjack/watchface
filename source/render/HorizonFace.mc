import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

//! Horizon: date, time and weather over a layered mountain landscape whose colours,
//! sun and clouds follow the time of day and the weather.
class HorizonFace extends FaceRenderer {
    enum { BATTERY_RIDGE, BATTERY_TRAIL, BATTERY_PERCENT }

    private const SUN_R = 15;
    private const MOON_CUT_R = 13;
    //! The trail runs along the near ridge between these x values.
    const TRAIL_X0 = 18;
    const TRAIL_X1 = 242;
    private const STARS = [[40, 120], [210, 108], [180, 132], [88, 104], [226, 140], [30, 150]];

    protected var _time as FontType;
    protected var _timeTop as Number;
    protected var _text as FontType;
    protected var _small as FontType;

    function initialize(settings as Settings) {
        FaceRenderer.initialize(settings);
        if (settings.boldTime) {
            _time = WatchUi.loadResource(Rez.Fonts.HzTimeB) as FontType;
            _timeTop = Gen.HzTimeB_TOP;
        } else {
            _time = WatchUi.loadResource(Rez.Fonts.HzTimeR) as FontType;
            _timeTop = Gen.HzTimeR_TOP;
        }
        _text = WatchUi.loadResource(Rez.Fonts.HzText) as FontType;
        _small = WatchUi.loadResource(Rez.Fonts.HzSmall) as FontType;
    }

    function backgroundKey(data as FaceData) as Number {
        return ((isDark(data) ? 1 : 0) * 4 + phase(data)) * 8 + sky(data);
    }

    function drawBackground(dc as Dc, data as FaceData) as Void {
        var dark = isDark(data);
        var ph = phase(data);
        var pal = _settings.palette;
        var skyA = Palette.horizon(pal, dark, ph, Palette.HZ_SKY_A);
        var skyB = Palette.horizon(pal, dark, ph, Palette.HZ_SKY_B);
        var kind = sky(data);

        dc.setColor(skyA, skyA);
        dc.clear();
        dc.setColor(skyB, Graphics.COLOR_TRANSPARENT);
        Draw.checker(dc, 0, 0, Draw.SIZE, Draw.SIZE, 0);
        var glow = Palette.horizon(pal, dark, ph, Palette.HZ_GLOW);
        if (glow != Palette.NONE) {
            dc.setColor(glow, Graphics.COLOR_TRANSPARENT);
            Draw.checker(dc, 0, 150, Draw.SIZE, 30, 1);
        }

        dc.setAntiAlias(true);
        if (!WeatherKind.hidesSun(kind)) {
            var pos = sunPosition(ph);
            dc.setColor(Palette.horizon(pal, dark, ph, Palette.HZ_SUN), Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(pos[0], pos[1], SUN_R);
            if (ph == DayPhase.NIGHT) {
                dc.setColor(skyB, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(pos[0] + 7, pos[1] - 4, MOON_CUT_R);
            }
        }
        if (dark && _settings.dynamic) {
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            for (var i = 0; i < STARS.size(); i++) {
                var star = STARS[i] as Array<Number>;
                dc.drawPoint(star[0], star[1]);
            }
        }

        var ridges = [Gen.RIDGE_0, Gen.RIDGE_1, Gen.RIDGE_2, Gen.RIDGE_3];
        var mist = dark ? skyA : skyB;
        for (var i = 0; i < ridges.size(); i++) {
            dc.setAntiAlias(true);
            dc.setColor(Palette.horizon(pal, dark, ph, Palette.HZ_RIDGE0 + i), Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon(ridgePolygon(ridges[i] as ByteArray));
            if (i < 2) {
                // Mist at the foot of the two far ridges: fade them into the sky.
                dc.setColor(mist, Graphics.COLOR_TRANSPARENT);
                Draw.checker(dc, 0, minY(ridges[i + 1] as ByteArray) - 2, Draw.SIZE, 40, 0);
            }
        }
        drawWeatherSky(dc, kind, dark, pal, ph, mist);
    }

    function drawInfo(dc as Dc, data as FaceData) as Void {
        var dark = isDark(data);
        var ph = phase(data);
        var ink = Palette.horizonInk(dark, Palette.HZ_TEXT);
        var soft = Palette.horizonInk(dark, Palette.HZ_SOFT);
        var center = Draw.CENTER;

        // The weather details share one line above the date: the sun and moon flank the weather row.
        // It holds two of them; with all three notable, UV gives way.
        Draw.details(dc, center, Gen.HZ_DETAIL_Y, _small, Gen.HzSmall_TOP, Gen.HzSmall_CAP,
                     WeatherDetail.pick(_settings.detail, data, true), Gen.HZ_DETAIL_W, data, ink, soft,
                     Graphics.TEXT_JUSTIFY_CENTER, false);
        var skyB = Palette.horizon(_settings.palette, dark, ph, Palette.HZ_SKY_B);
        drawDate(dc, data, ink, skyB);
        Draw.weatherGroup(dc, center, Gen.HZ_WEATHER_Y, _text, Gen.HzText_TOP, Gen.HzText_CAP, data, ink, soft,
                          Palette.horizonInk(dark, Palette.HZ_ACCENT), skyB);
        drawBattery(dc, data, dark, ph);
    }

    function drawTime(dc as Dc, data as FaceData) as Void {
        dc.setColor(Palette.horizonInk(isDark(data), Palette.HZ_TEXT), Graphics.COLOR_TRANSPARENT);
        Draw.text(dc, Draw.CENTER + 1, Gen.HZ_TIME_Y, _time, _timeTop, data.hours() + ":" + data.minutes(),
                  Graphics.TEXT_JUSTIFY_CENTER);
    }

    //! Draws the date line centred, with the do not disturb glyph before it while that mode is on.
    private function drawDate(dc as Dc, data as FaceData, ink as Number, bg as Number) as Void {
        var str = dateText(data);
        var lead = data.doNotDisturb ? Draw.DND_SIZE + Draw.DND_GAP : 0;
        var x = Draw.CENTER - (lead + dc.getTextWidthInPixels(str, _text)) / 2;
        if (data.doNotDisturb) {
            Draw.dndGlyph(dc, x, Gen.HZ_DATE_Y, Gen.HzText_CAP, ink, bg);
        }
        dc.setColor(ink, Graphics.COLOR_TRANSPARENT);
        Draw.text(dc, x + lead, Gen.HZ_DATE_Y, _text, Gen.HzText_TOP, str, Graphics.TEXT_JUSTIFY_LEFT);
    }

    //! The date line, "Tue 27 Apr".
    protected function dateText(data as FaceData) as String {
        return shortDate(data);
    }

    // -------------------------------------------------------------- battery
    protected function drawBattery(dc as Dc, data as FaceData, dark as Boolean, ph as Number) as Void {
        var low = Draw.isLow(data.battery);
        var color = low ? Palette.lowBattery(dark) : Palette.horizonInk(dark, Palette.HZ_BATTERY_TEXT);
        var near = Palette.horizon(_settings.palette, dark, ph, Palette.HZ_RIDGE3);
        var str = Draw.percent(data.battery);
        var y = Gen.HZ_BATTERY_Y;
        var style = _settings.batteryStyle;
        if (style == BATTERY_TRAIL) {
            drawTrail(dc, data.battery, low ? color : Palette.horizonInk(dark, Palette.HZ_ACCENT),
                      Palette.horizon(_settings.palette, dark, ph, Palette.HZ_RIDGE2));
        }
        if (style == BATTERY_RIDGE) {
            var width = dc.getTextWidthInPixels(str, _small) + 22;
            var x = Draw.CENTER - width / 2;
            Draw.batteryGlyph(dc, x, y, data.battery, color, color, near);
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            Draw.text(dc, x + 22, y - 1, _small, Gen.HzSmall_TOP, str, Graphics.TEXT_JUSTIFY_LEFT);
        } else {
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            Draw.text(dc, Draw.CENTER, y - 1, _small, Gen.HzSmall_TOP, str, Graphics.TEXT_JUSTIFY_CENTER);
        }
    }

    //! A 2 px path along the near ridge: accent up to the charge level, track colour after it.
    private function drawTrail(dc as Dc, pct as Number, accent as Number, track as Number) as Void {
        var ys = Gen.RIDGE_3;
        var cut = TRAIL_X0 + (TRAIL_X1 - TRAIL_X0) * pct / 100;
        dc.setAntiAlias(false);
        dc.setPenWidth(1);
        var prevX = TRAIL_X0;
        var prevY = ridgeY(ys, TRAIL_X0);
        for (var x = TRAIL_X0 + 4; x <= TRAIL_X1; x += 4) {
            var y = ridgeY(ys, x);
            dc.setColor(x <= cut ? accent : track, Graphics.COLOR_TRANSPARENT);
            dc.drawLine(prevX, prevY, x, y);
            dc.drawLine(prevX, prevY + 1, x, y + 1);
            prevX = x;
            prevY = y;
        }
        dc.setAntiAlias(true);
        dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cut, ridgeY(ys, cut) + 1, 4);
        dc.setAntiAlias(false);
    }

    // ---------------------------------------------------------------- helpers
    //! The day phase the colours follow: the real one, or day with dynamic effects off.
    protected function phase(data as FaceData) as Number {
        return _settings.dynamic ? data.phase : DayPhase.DAY;
    }

    //! The weather drawn in the sky: only with dynamic effects on and a fresh reading.
    protected function sky(data as FaceData) as Number {
        if (!_settings.dynamic || data.weatherState != WEATHER_FRESH) {
            return WeatherKind.CLEAR;
        }
        return data.weather == WeatherKind.NONE ? WeatherKind.CLEAR : data.weather;
    }

    //! Sunrise on the right (east), sunset on the left (west), high at midday.
    protected function sunPosition(ph as Number) as Array<Number> {
        return [[200, 170], [204, 146], [60, 170], [58, 150]][ph] as Array<Number>;
    }

    private function drawWeatherSky(dc as Dc, kind as Number, dark as Boolean, pal as Number, ph as Number,
                                    mist as Number) as Void {
        if (kind == WeatherKind.CLEAR) {
            return;
        }
        dc.setAntiAlias(true);
        dc.setColor(Palette.horizonInk(dark, Palette.HZ_CLOUD), Graphics.COLOR_TRANSPARENT);
        // Long rounded cloud bands, as in Japanese prints.
        if (kind == WeatherKind.PARTLY) {
            dc.fillRoundedRectangle(150, 170, 64, 7, 3);
            dc.fillRoundedRectangle(186, 178, 44, 7, 3);
        } else {
            dc.fillRoundedRectangle(24, 164, 84, 7, 3);
            dc.fillRoundedRectangle(140, 172, 96, 7, 3);
            dc.fillRoundedRectangle(70, 184, 70, 7, 3);
        }
        if (kind == WeatherKind.RAIN || kind == WeatherKind.THUNDER) {
            dc.setColor(Palette.horizon(pal, dark, ph, Palette.HZ_RIDGE1), Graphics.COLOR_TRANSPARENT);
            Draw.hatch(dc, 40, 176, 180, 14, 4);
        } else if (kind == WeatherKind.FOG) {
            dc.setColor(mist, Graphics.COLOR_TRANSPARENT);
            Draw.checker(dc, 0, 176, Draw.SIZE, 34, 0);
        }
    }

    private function ridgePolygon(ys as ByteArray) as Array<Point2D> {
        var n = Gen.RIDGE_POINTS;
        var pts = new Array<Point2D>[n + 2];
        for (var i = 0; i < n; i++) {
            pts[i] = [Gen.RIDGE_X0 + i * Gen.RIDGE_STEP, ys[i]];
        }
        pts[n] = [Gen.RIDGE_X0 + (n - 1) * Gen.RIDGE_STEP, Draw.SIZE];
        pts[n + 1] = [Gen.RIDGE_X0, Draw.SIZE];
        return pts;
    }

    private function minY(ys as ByteArray) as Number {
        var m = Draw.SIZE;
        for (var i = 0; i < ys.size(); i++) {
            if (ys[i] < m) {
                m = ys[i];
            }
        }
        return m;
    }

    //! Ridge height at x, interpolated between the stored points.
    static function ridgeY(ys as ByteArray, x as Number) as Number {
        var i = (x - Gen.RIDGE_X0) / Gen.RIDGE_STEP;
        if (i < 0) {
            return ys[0];
        }
        if (i >= Gen.RIDGE_POINTS - 1) {
            return ys[Gen.RIDGE_POINTS - 1];
        }
        var x0 = Gen.RIDGE_X0 + i * Gen.RIDGE_STEP;
        return ys[i] + (ys[i + 1] - ys[i]) * (x - x0) / Gen.RIDGE_STEP;
    }
}
