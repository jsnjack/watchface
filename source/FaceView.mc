import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

//! The watch face. Its Feed keeps the data current. The face's background is kept in a
//! buffered bitmap and redrawn only when it changes. While the watch is awake (the few
//! seconds after a wrist turn, when the system redraws every second) the finished screen
//! is kept in a second bitmap, so those updates copy it instead of drawing text again.
class FaceView extends WatchUi.WatchFace {
    private var _settings as Settings;
    private var _feed as Feed;
    private var _data as FaceData;
    private var _renderer as FaceRenderer;
    private var _background as BufferedBitmapReference or Null;
    private var _backgroundKey as Number = -1;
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

    //! Re-reads settings and rebuilds the renderer, background and frame.
    function applySettings() as Void {
        _settings.load();
        _renderer = newRenderer(_settings);
        _backgroundKey = -1;
        _frameValid = false;
    }

    function onUpdate(dc as Dc) as Void {
        var change = _feed.update(_data, _settings);
        if (change == FEED_SETTINGS) {
            _renderer = newRenderer(_settings);
            _backgroundKey = -1;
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
        // Asleep, the face updates once a minute with new data each time, so a frame would
        // only add a copy.
        compose(dc);
    }

    function onExitSleep() as Void {
        _awake = true;
    }

    function onEnterSleep() as Void {
        _awake = false;
    }

    //! Draws the background and the foreground onto dc.
    private function compose(dc as Dc) as Void {
        var bitmap = background();
        if (bitmap != null) {
            dc.drawBitmap(0, 0, bitmap);
        } else {
            _renderer.drawBackground(dc, _data);
        }
        _renderer.drawForeground(dc, _data);
    }

    //! The cached background, redrawn when the renderer's key changes; null if the
    //! graphics pool cannot hold it, in which case the caller draws directly.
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
