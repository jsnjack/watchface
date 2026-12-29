import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;

//! Drawing helpers shared by the three faces. tools/design/common.py and tools/mip.py
//! hold the Python twins used for the previews; keep them in step.
module Draw {
    const SIZE = 260;
    const CENTER = 130;
    //! Battery level at or below which the battery turns the low-battery colour.
    const LOW_BATTERY = 15;
    const DEGREE = "°";
    const MINUS = "−";
    //! Weather detail labels; faces with capital labels upper-case them.
    const FEELS_LABEL = "Feels";
    const UV_LABEL = "UV";
    const WIND_UNIT = "km/h";
    //! Space between the wind arrow and the speed (px).
    const ARROW_GAP = 3;
    //! Space between two weather details on one line, in spaces of the line's font.
    const DETAIL_GAP = 2;
    //! Width and height of the do not disturb glyph, and its distance from text beside it (px).
    const DND_SIZE = 13;
    const DND_GAP = 5;
    //! Wind arrow outline as (along, across) fractions of its length; the tip is at along = 0.5.
    const ARROW_SHAPE = [[0.5, 0.0], [0.0, 0.42], [0.0, 0.14], [-0.5, 0.14], [-0.5, -0.14], [0.0, -0.14],
                         [0.0, -0.42]];

    //! 50% checkerboard in the current colour: pixels where (x - y) has the parity of phase.
    //! Drawn as 45-degree lines inside a clip, about (w + h) / 2 calls. Leaves anti-aliasing off.
    function checker(dc as Dc, x as Number, y as Number, w as Number, h as Number, phase as Number) as Void {
        dc.setAntiAlias(false);
        dc.setPenWidth(1);
        dc.setClip(x, y, w, h);
        var start = x - h;
        if ((start + y + phase) % 2 != 0) {
            start -= 1;
        }
        for (var sx = start; sx <= x + w; sx += 2) {
            dc.drawLine(sx, y, sx + h, y + h);
        }
        dc.clearClip();
    }

    //! Diagonal hatch (one line every step px) in the current colour. Leaves anti-aliasing off.
    function hatch(dc as Dc, x as Number, y as Number, w as Number, h as Number, step as Number) as Void {
        dc.setAntiAlias(false);
        dc.setPenWidth(1);
        dc.setClip(x, y, w, h);
        var start = x - h;
        var rem = (start + y) % step;
        start -= rem < 0 ? rem + step : rem;
        for (var sx = start; sx <= x + w; sx += step) {
            dc.drawLine(sx, y, sx + h, y + h);
        }
        dc.clearClip();
    }

    //! drawText with y as the top of the caps/digits; top is the font's *_TOP metric.
    function text(dc as Dc, x as Numeric, capY as Numeric, font as FontType, top as Number, str as String,
                  justify as Number) as Void {
        dc.drawText(x, capY - top, font, str, justify);
    }

    //! "18°C", "−3°C", or "--°" without a reading.
    function temperature(celsius as Number or Null) as String {
        if (celsius == null) {
            return "--" + DEGREE;
        }
        return degrees(celsius) + "C";
    }

    //! "18°" or "−4°", without the unit, as the feels-like temperature is shown.
    function degrees(celsius as Number) as String {
        return (celsius < 0 ? MINUS + (-celsius).toString() : celsius.toString()) + DEGREE;
    }

    //! Draws the weather details kinds (WeatherDetail values in drawing order) on one line with
    //! their cap tops at capY. While the line is wider than maxWidth, the first detail gives way
    //! (see WeatherDetail.dropped), so the last one is always drawn. Each detail is a soft label
    //! and an ink value ("Feels −4°", "UV 7"), or for wind an arrow and the speed in ink, with
    //! the unit in soft when the wind has the line to itself. justify is TEXT_JUSTIFY_LEFT (x is
    //! the left edge), TEXT_JUSTIFY_RIGHT (x is the right edge) or TEXT_JUSTIFY_CENTER. upper
    //! draws the labels in capitals. A stale reading is all soft.
    function details(dc as Dc, x as Number, capY as Number, font as FontType, top as Number, cap as Number,
                     kinds as Array<Number>, maxWidth as Number, data as FaceData, ink as Number, soft as Number,
                     justify as Number, upper as Boolean) as Void {
        if (kinds.size() == 0) {
            return;
        }
        var gap = DETAIL_GAP * dc.getTextWidthInPixels(" ", font);
        if (kinds.size() > 1) {
            var widths = new Array<Number>[kinds.size()];
            for (var i = 0; i < kinds.size(); i++) {
                widths[i] = detail(dc, 0, capY, font, top, cap, kinds[i], data, ink, soft, upper, false, false);
            }
            kinds = kinds.slice(WeatherDetail.dropped(widths, gap, maxWidth), null);
        }
        var alone = kinds.size() == 1;
        var width = gap * (kinds.size() - 1);
        for (var i = 0; i < kinds.size(); i++) {
            width += detail(dc, 0, capY, font, top, cap, kinds[i], data, ink, soft, upper, alone, false);
        }
        var left = x;
        if (justify == Graphics.TEXT_JUSTIFY_CENTER) {
            left = x - width / 2;
        } else if (justify == Graphics.TEXT_JUSTIFY_RIGHT) {
            left = x - width;
        }
        for (var i = 0; i < kinds.size(); i++) {
            left += detail(dc, left, capY, font, top, cap, kinds[i], data, ink, soft, upper, alone, true) + gap;
        }
    }

    //! Width of the weather detail kind, drawn with its left edge at left when draw is true;
    //! see details. unit adds "km/h" to a wind speed; it is always there when no arrow is drawn.
    function detail(dc as Dc, left as Number, capY as Number, font as FontType, top as Number, cap as Number,
                    kind as Number, data as FaceData, ink as Number, soft as Number, upper as Boolean,
                    unit as Boolean, draw as Boolean) as Number {
        var prefix = "";
        var suffix = "";
        var value = "";
        var arrow = false;
        if (kind == WeatherDetail.FEELS) {
            prefix = FEELS_LABEL;
            value = degrees(data.feelsLike as Number);
        } else if (kind == WeatherDetail.UV) {
            prefix = UV_LABEL;
            value = (data.uvIndex as Number).toString();
        } else {
            var kmh = data.windKmh as Number;
            value = kmh.toString();
            arrow = data.windBearing != null && kmh > 0;
            if (unit || !arrow) {
                suffix = WIND_UNIT;
            }
        }
        if (upper) {
            prefix = prefix.toUpper();
            suffix = suffix.toUpper();
        }
        var space = dc.getTextWidthInPixels(" ", font);
        var arrowWidth = arrow ? cap + ARROW_GAP : 0;
        var prefixWidth = prefix.length() > 0 ? dc.getTextWidthInPixels(prefix, font) + space : 0;
        var valueWidth = dc.getTextWidthInPixels(value, font);
        var suffixWidth = suffix.length() > 0 ? space + dc.getTextWidthInPixels(suffix, font) : 0;
        if (draw) {
            var valueColor = data.weatherState == WEATHER_STALE ? soft : ink;
            var at = left;
            if (arrow) {
                dc.setColor(valueColor, Graphics.COLOR_TRANSPARENT);
                windArrow(dc, at + cap / 2.0, capY + cap / 2.0, cap.toFloat(), data.windBearing as Number);
                at += arrowWidth;
            }
            if (prefixWidth > 0) {
                dc.setColor(soft, Graphics.COLOR_TRANSPARENT);
                text(dc, at, capY, font, top, prefix, Graphics.TEXT_JUSTIFY_LEFT);
                at += prefixWidth;
            }
            dc.setColor(valueColor, Graphics.COLOR_TRANSPARENT);
            text(dc, at, capY, font, top, value, Graphics.TEXT_JUSTIFY_LEFT);
            if (suffixWidth > 0) {
                dc.setColor(soft, Graphics.COLOR_TRANSPARENT);
                text(dc, at + valueWidth + space, capY, font, top, suffix, Graphics.TEXT_JUSTIFY_LEFT);
            }
        }
        return arrowWidth + prefixWidth + valueWidth + suffixWidth;
    }

    //! Filled arrow s px long, centred on (cx, cy), pointing where the wind blows to: the
    //! opposite of bearing, which is where it comes from (degrees clockwise from north).
    function windArrow(dc as Dc, cx as Float, cy as Float, s as Float, bearing as Number) as Void {
        var angle = Math.toRadians(bearing + 180);
        // Unit vector along the arrow on screen, where y grows downwards.
        var ux = Math.sin(angle);
        var uy = -Math.cos(angle);
        var points = new Array<Point2D>[ARROW_SHAPE.size()];
        for (var i = 0; i < ARROW_SHAPE.size(); i++) {
            var p = ARROW_SHAPE[i] as Array<Float>;
            var along = p[0] * s;
            var across = p[1] * s;
            points[i] = [cx + along * ux - across * uy, cy + along * uy + across * ux];
        }
        dc.setAntiAlias(true);
        dc.fillPolygon(points);
        dc.setAntiAlias(false);
    }

    //! Battery level as "84%".
    function percent(pct as Number) as String {
        return pct.toString() + "%";
    }

    //! True when the battery level should be drawn in the low-battery colour.
    function isLow(pct as Number) as Boolean {
        return pct <= LOW_BATTERY;
    }

    // ------------------------------------------------------------ weather glyphs
    //! Filled cloud centred on (cx, cy), about s px wide.
    function cloud(dc as Dc, cx as Float, cy as Float, s as Float) as Void {
        dc.fillCircle(cx - s * 0.20, cy + s * 0.04, s * 0.20);
        dc.fillCircle(cx + s * 0.04, cy - s * 0.10, s * 0.27);
        dc.fillCircle(cx + s * 0.28, cy + s * 0.06, s * 0.18);
        dc.fillRoundedRectangle(cx - s * 0.40, cy + s * 0.02, s * 0.86, s * 0.22, s * 0.11);
    }

    //! Sun disc with eight dot rays centred on (cx, cy), about s px wide.
    function sun(dc as Dc, cx as Float, cy as Float, s as Float) as Void {
        dc.fillCircle(cx, cy, s * 0.22);
        var dot = s * 0.065 > 1.2 ? s * 0.065 : 1.2;
        for (var i = 0; i < 8; i++) {
            var a = i * Math.PI / 4;
            dc.fillCircle(cx + Math.cos(a) * s * 0.40, cy + Math.sin(a) * s * 0.40, dot);
        }
    }

    //! Crescent: a disc with a disc of bg colour cut out of its upper right.
    function moon(dc as Dc, cx as Float, cy as Float, s as Float, fg as Number, bg as Number) as Void {
        dc.setColor(fg, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy, s * 0.30);
        dc.setColor(bg, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx + s * 0.16, cy - s * 0.10, s * 0.26);
    }

    //! Weather glyph of a WeatherKind. ink colours the cloud, accent the sun, moon and precipitation;
    //! bg is the colour behind the glyph, used for cut-outs.
    function weatherIcon(dc as Dc, cx as Float, cy as Float, s as Float, kind as Number, ink as Number,
                         accent as Number, bg as Number, night as Boolean) as Void {
        dc.setAntiAlias(true);
        if (kind == WeatherKind.CLEAR) {
            if (night) {
                moon(dc, cx, cy, s, accent, bg);
            } else {
                dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
                sun(dc, cx, cy, s);
            }
        } else if (kind == WeatherKind.PARTLY) {
            if (night) {
                moon(dc, cx + s * 0.16, cy - s * 0.16, s * 0.8, accent, bg);
            } else {
                dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
                sun(dc, cx + s * 0.16, cy - s * 0.14, s * 0.78);
            }
            dc.setColor(bg, Graphics.COLOR_TRANSPARENT);
            cloud(dc, cx - s * 0.06, cy + s * 0.12, s * 0.92 + 3);
            dc.setColor(ink, Graphics.COLOR_TRANSPARENT);
            cloud(dc, cx - s * 0.06, cy + s * 0.12, s * 0.92);
        } else if (kind == WeatherKind.FOG) {
            dc.setColor(ink, Graphics.COLOR_TRANSPARENT);
            var widths = [0.80, 0.62, 0.80];
            var offsets = [0.0, -0.08, 0.04];
            for (var i = 0; i < 3; i++) {
                var w = widths[i] as Float;
                dc.fillRoundedRectangle(cx - s * w / 2 + s * (offsets[i] as Float), cy - s * 0.30 + i * s * 0.26,
                                        s * w, 3, 1);
            }
        } else if (kind != WeatherKind.NONE) {
            var dy = kind == WeatherKind.CLOUDY ? 0.0 : -s * 0.12;
            dc.setColor(ink, Graphics.COLOR_TRANSPARENT);
            cloud(dc, cx, cy + dy, s);
            dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
            if (kind == WeatherKind.RAIN) {
                dc.setAntiAlias(false);
                for (var i = 0; i < 3; i++) {
                    var x = cx - s * 0.22 + i * s * 0.22;
                    var y = cy + s * 0.30;
                    dc.drawLine(x, y, x - 3, y + 5);
                    dc.drawLine(x + 1, y, x - 2, y + 5);
                }
            } else if (kind == WeatherKind.SNOW) {
                for (var i = 0; i < 3; i++) {
                    dc.fillCircle(cx - s * 0.22 + i * s * 0.22, cy + s * 0.34 + (i % 2) * 2, 1.6);
                }
            } else if (kind == WeatherKind.THUNDER) {
                var x = cx + s * 0.02;
                var y = cy + s * 0.18;
                dc.fillPolygon([[x, y], [x - 5, y + 7], [x - 1, y + 7], [x - 3, y + 13], [x + 4, y + 4],
                                [x, y + 4], [x + 2, y]]);
            }
        }
        dc.setAntiAlias(false);
    }

    //! Weather glyph and temperature centred as one group on cx; capY is the top of the digits.
    //! A stale reading is drawn in soft for both glyph and text.
    function weatherGroup(dc as Dc, cx as Number, capY as Number, font as FontType, top as Number,
                          cap as Number, data as FaceData, ink as Number, soft as Number, accent as Number,
                          bg as Number) as Void {
        var stale = data.weatherState == WEATHER_STALE;
        var textColor = stale ? soft : ink;
        var str = temperature(data.temperature);
        var hasIcon = data.weather != WeatherKind.NONE && data.temperature != null;
        var width = dc.getTextWidthInPixels(str, font) + (hasIcon ? 28 : 0);
        var x = cx - width / 2;
        if (hasIcon) {
            weatherIcon(dc, x + 11.0, capY + cap / 2.0 - 1, 22.0, data.weather, textColor,
                        stale ? soft : accent, bg, data.isNight());
            x += 28;
        }
        dc.setColor(textColor, Graphics.COLOR_TRANSPARENT);
        text(dc, x, capY, font, top, str, Graphics.TEXT_JUSTIFY_LEFT);
    }

    //! Do not disturb glyph: a disc of ink with a bar of bg, DND_SIZE px wide with its left edge
    //! at x, centred on text whose caps start at capY and are cap px high. Not a crescent, which
    //! would read as the clear-night weather icon.
    function dndGlyph(dc as Dc, x as Number, capY as Number, cap as Number, ink as Number, bg as Number) as Void {
        var r = DND_SIZE / 2;
        var cy = capY + (cap - DND_SIZE) / 2 + r;
        dc.setAntiAlias(true);
        dc.setColor(ink, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x + r, cy, r);
        dc.setAntiAlias(false);
        dc.setColor(bg, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(x + 3, cy - 1, DND_SIZE - 6, 3);
    }

    //! Small horizontal battery: outline, nub and a fill proportional to pct. (x, y) = body top-left.
    function batteryGlyph(dc as Dc, x as Number, y as Number, pct as Number, ink as Number, fill as Number,
                          bg as Number) as Void {
        var w = 17;
        var h = 9;
        dc.setAntiAlias(true);
        dc.setColor(ink, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(x, y, w, h, 2);
        dc.setAntiAlias(false);
        dc.fillRectangle(x + w, y + h / 2 - 2, 2, 4);
        dc.setColor(bg, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(x + 1, y + 1, w - 2, h - 2);
        dc.setColor(fill, Graphics.COLOR_TRANSPARENT);
        var fw = Math.round((w - 4) * pct / 100.0).toNumber();
        dc.fillRectangle(x + 2, y + 2, fw < 1 ? 1 : fw, h - 4);
    }
}
