import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

//! The watch face. Its Feed keeps the data current. The screen is built from three cached
//! 260 × 260 bitmaps, each redrawn only when what it shows changes:
//! - the background (sky, landscape, map), when the renderer's backgroundKey changes;
//! - the information layer: the background with the date, weather and battery over it,
//!   when that data or the background changes;
//! - while the watch is awake (the seconds after a wrist turn, when the system redraws every
//!   second), the frame: the information layer with the time, once a minute.
//! A minute asleep therefore costs one bitmap copy and the time, a second awake one copy.
//! A layer the graphics pool cannot hold is drawn directly instead.
class FaceView extends WatchUi.WatchFace {
    private var _settings as Settings;
    private var _feed as Feed;
    private var _data as FaceData;
    private var _renderer as FaceRenderer;
    private var _background as BufferedBitmapReference or Null;
    private var _backgroundKey as Number = -1;
    private var _info as BufferedBitmapReference or Null;
    //! The background key the information layer was drawn over; -1 when it must be redrawn.
    private var _infoKey as Number = -1;
    private var _frame as BufferedBitmapReference or Null;
    //! True while _frame shows the current data and settings.
    private var _frameValid as Boolean = false;
    //! True in high-power mode, between onExitSleep and onEnterSleep.
    private var _awake as Boolean = true;

    function initialize() {
        WatchFace.initialize();
        _settings = new Settings();
        _feed = new Feed();
        _data = new FaceData();
        _renderer = newRenderer(_settings);
    }

    //! Re-reads settings and rebuilds the renderer and every layer.
    function applySettings() as Void {
        _settings.load();
        _renderer = newRenderer(_settings);
        _backgroundKey = -1;
        _infoKey = -1;
        _frameValid = false;
    }

    function onUpdate(dc as Dc) as Void {
        var change = _feed.update(_data, _settings);
        if (change == FEED_SETTINGS) {
            _renderer = newRenderer(_settings);
            _backgroundKey = -1;
        }
        if (change == FEED_DATA || change == FEED_SETTINGS) {
            _infoKey = -1;
        }
        if (change != FEED_UNCHANGED) {
            _frameValid = false;
        }
        if (_awake) {
            var frame = frame();
            if (frame != null) {
                if (!_frameValid) {
                    compose(frame.getDc());
                    _frameValid = true;
                }
                dc.drawBitmap(0, 0, frame);
                return;
            }
        }
        // Asleep, the face updates once a minute with a new time each time, so a frame would
        // only add a copy.
        compose(dc);
    }

    function onExitSleep() as Void {
        _awake = true;
    }

    function onEnterSleep() as Void {
        _awake = false;
    }

    //! Draws the whole face onto dc: the information layer, then the time.
    private function compose(dc as Dc) as Void {
        var bitmap = info();
        if (bitmap != null) {
            dc.drawBitmap(0, 0, bitmap);
        } else {
            drawInfoLayer(dc);
        }
        _renderer.drawTime(dc, _data);
    }

    //! Draws everything but the time onto dc: the background, then the date, weather and battery.
    private function drawInfoLayer(dc as Dc) as Void {
        var bitmap = background();
        if (bitmap != null) {
            dc.drawBitmap(0, 0, bitmap);
        } else {
            _renderer.drawBackground(dc, _data);
        }
        _renderer.drawInfo(dc, _data);
    }

    //! The cached information layer, redrawn when the data or the background changed; null if
    //! the graphics pool cannot hold it.
    private function info() as BufferedBitmap or Null {
        var bitmap = _info != null ? (_info as BufferedBitmapReference).get() : null;
        if (bitmap == null) {
            _info = Graphics.createBufferedBitmap({:width => Draw.SIZE, :height => Draw.SIZE});
            bitmap = (_info as BufferedBitmapReference).get();
            _infoKey = -1;
            if (bitmap == null) {
                System.println("FaceView: no room for the information bitmap; drawing directly");
                return null;
            }
        }
        var key = _renderer.backgroundKey(_data);
        if (key != _infoKey) {
            drawInfoLayer((bitmap as BufferedBitmap).getDc());
            _infoKey = key;
        }
        return bitmap as BufferedBitmap;
    }

    //! The cached background, redrawn when the renderer's key changes; null if the graphics
    //! pool cannot hold it.
    private function background() as BufferedBitmap or Null {
        var bitmap = _background != null ? (_background as BufferedBitmapReference).get() : null;
        if (bitmap == null) {
            _background = Graphics.createBufferedBitmap({:width => Draw.SIZE, :height => Draw.SIZE});
            bitmap = (_background as BufferedBitmapReference).get();
            _backgroundKey = -1;
            if (bitmap == null) {
                System.println("FaceView: no room for the background bitmap; drawing directly");
                return null;
            }
        }
        var key = _renderer.backgroundKey(_data);
        if (key != _backgroundKey) {
            _renderer.drawBackground((bitmap as BufferedBitmap).getDc(), _data);
            _backgroundKey = key;
        }
        return bitmap as BufferedBitmap;
    }

    //! The bitmap for the finished screen; null if the graphics pool cannot hold it, in which
    //! case every update draws the screen as it does when asleep.
    private function frame() as BufferedBitmap or Null {
        var bitmap = _frame != null ? (_frame as BufferedBitmapReference).get() : null;
        if (bitmap == null) {
            _frameValid = false;
            _frame = Graphics.createBufferedBitmap({:width => Draw.SIZE, :height => Draw.SIZE});
            bitmap = (_frame as BufferedBitmapReference).get();
        }
        return bitmap as BufferedBitmap or Null;
    }

    private static function newRenderer(settings as Settings) as FaceRenderer {
        switch (settings.face) {
            case FACE_ORBITAL:
                return new OrbitalFace(settings);
            case FACE_TERRAIN:
                return new TerrainFace(settings);
            case FACE_LINE:
                return new LineFace(settings);
            case FACE_ORBIT:
                return new OrbitFace(settings);
            case FACE_RELIEF:
                return new ReliefFace(settings);
            default:
                return new HorizonFace(settings);
        }
    }
}
