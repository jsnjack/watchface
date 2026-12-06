import Toybox.Lang;
import Toybox.Test;

(:test)
function paletteDecodesToDeviceColours(logger as Logger) as Boolean {
    var ok = Palette.rgb(0x3F) == 0xFFFFFF && Palette.rgb(0x00) == 0x000000 && Palette.rgb(0x01) == 0x000055
        && Palette.rgb(0x34) == 0xFF5500 && Palette.rgb(0x2B) == 0xAAAAFF && Palette.rgb(0xFF) == Palette.NONE;
    var tables = [Gen.HZ_PAL, Gen.HZ_INK, Gen.OR_PAL, Gen.TR_PAL, Gen.LOW_BATTERY];
    for (var t = 0; t < tables.size(); t++) {
        var table = tables[t] as ByteArray;
        for (var i = 0; i < table.size(); i++) {
            if (table[i] != Palette.NONE_CODE && table[i] > 0x3F) {
                logger.error("table " + t + " entry " + i + " is not a 6-bit colour code");
                ok = false;
            }
        }
    }
    return ok;
}

(:test)
function paletteTablesHaveEveryEntry(logger as Logger) as Boolean {
    return Gen.HZ_PAL.size() == Gen.HZ_PALETTE_NAMES * 2 * 4 * Gen.HZ_FIELDS
        && Gen.OR_PAL.size() == Gen.OR_PALETTE_NAMES * 2 * Gen.OR_FIELDS
        && Gen.TR_PAL.size() == Gen.TR_PALETTE_NAMES * 2 * Gen.TR_FIELDS
        && Gen.HZ_INK.size() == 2 * Gen.HZ_INK_FIELDS;
}

(:test)
function ridgesFitFillPolygon(logger as Logger) as Boolean {
    var ridges = [Gen.RIDGE_0, Gen.RIDGE_1, Gen.RIDGE_2, Gen.RIDGE_3];
    for (var i = 0; i < ridges.size(); i++) {
        var r = ridges[i] as ByteArray;
        // two closing points are added; Dc.fillPolygon takes at most 64
        if (r.size() != Gen.RIDGE_POINTS || r.size() + 2 > 64) {
            logger.error("ridge " + i + " has " + r.size() + " points");
            return false;
        }
    }
    return Gen.RIDGE_X0 + (Gen.RIDGE_POINTS - 1) * Gen.RIDGE_STEP >= Draw.SIZE - 1;
}

(:test)
function ridgeHeightInterpolates(logger as Logger) as Boolean {
    var ys = Gen.RIDGE_3;
    var x0 = Gen.RIDGE_X0 + 3 * Gen.RIDGE_STEP;
    var mid = HorizonFace.ridgeY(ys, x0 + Gen.RIDGE_STEP / 2);
    var lo = ys[3] < ys[4] ? ys[3] : ys[4];
    var hi = ys[3] < ys[4] ? ys[4] : ys[3];
    return HorizonFace.ridgeY(ys, x0) == ys[3] && mid >= lo && mid <= hi && HorizonFace.ridgeY(ys, -50) == ys[0];
}

(:test)
function orbitalBatteryGeometry(logger as Logger) as Boolean {
    return OrbitalFace.batteryAngle(0) == 90.0 && OrbitalFace.batteryAngle(50) == -90.0
        && OrbitalFace.batteryAngle(100) == -270.0 && OrbitalFace.ticksLit(0) == 0 && OrbitalFace.ticksLit(84) == 50
        && OrbitalFace.ticksLit(100) == 60 && OrbitalFace.cellsLit(0) == 0 && OrbitalFace.cellsLit(1) == 1
        && OrbitalFace.cellsLit(50) == 8 && OrbitalFace.cellsLit(100) == 15;
}

(:test)
function orbitalSlotShowsFeelsOrLowBattery(logger as Logger) as Boolean {
    var data = new FaceData();
    data.battery = 84;
    data.weatherState = WEATHER_FRESH;
    data.feelsLike = 16;
    var feels = OrbitalFace.slotContent(data) == OrbitalFace.SLOT_FEELS;
    data.weatherState = WEATHER_STALE;
    var stale = OrbitalFace.slotContent(data) == OrbitalFace.SLOT_FEELS;
    data.battery = 15;
    var low = OrbitalFace.slotContent(data) == OrbitalFace.SLOT_BATTERY;
    data.battery = 84;
    data.weatherState = WEATHER_MISSING;
    var missing = OrbitalFace.slotContent(data) == OrbitalFace.SLOT_NONE;
    data.weatherState = WEATHER_FRESH;
    data.feelsLike = null;
    var unknown = OrbitalFace.slotContent(data) == OrbitalFace.SLOT_NONE;
    return feels && stale && low && missing && unknown;
}

(:test)
function temperatureTextUsesMinusAndDegree(logger as Logger) as Boolean {
    return Draw.temperature(18).equals("18°C") && Draw.temperature(-3).equals("−3°C")
        && Draw.temperature(0).equals("0°C") && Draw.temperature(null).equals("--°");
}

(:test)
function lowBatteryThreshold(logger as Logger) as Boolean {
    return Draw.isLow(15) && !Draw.isLow(16) && Draw.percent(84).equals("84%");
}
