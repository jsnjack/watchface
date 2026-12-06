import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

//! Entry point: one watch face view, with settings from Garmin Connect or the watch menu.
class AtlasApp extends Application.AppBase {
    private var _view as FaceView or Null;

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        _view = new FaceView();
        return [_view as FaceView];
    }

    //! On-device settings, opened from the watch face's long-press menu.
    function getSettingsView() as [Views] or [Views, InputDelegates] or Null {
        var menu = new SettingsMenu();
        return [menu, new SettingsMenuDelegate(menu)];
    }

    //! Called after settings change in Garmin Connect, and by the settings menu.
    function onSettingsChanged() as Void {
        if (_view != null) {
            (_view as FaceView).applySettings();
        }
        WatchUi.requestUpdate();
    }
}
