import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

//! Relief: Terrain drawn as filled height bands, with the information in pale clearings.
//! The maps are pre-rendered by tools/assets.py; everything else is Terrain's.
class ReliefFace extends TerrainFace {
    function initialize(settings as Settings) {
        TerrainFace.initialize(settings);
    }

    function drawBackground(dc as Dc, data as FaceData) as Void {
        var ids = [
            Rez.Drawables.ReliefSageLight, Rez.Drawables.ReliefSageDark,
            Rez.Drawables.ReliefForestLight, Rez.Drawables.ReliefForestDark,
            Rez.Drawables.ReliefSandLight, Rez.Drawables.ReliefSandDark
        ];
        var map = WatchUi.loadResource(ids[_settings.palette * 2 + (isDark(data) ? 1 : 0)]) as BitmapResource;
        dc.drawBitmap(0, 0, map);
    }
}
