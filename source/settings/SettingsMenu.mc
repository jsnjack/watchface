import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

//! Labels for every choice setting, as string resource ids.
module SettingLabels {
    //! Face names, indexed by face id.
    const FACES = [Rez.Strings.FaceHorizon, Rez.Strings.FaceOrbital, Rez.Strings.FaceTerrain, Rez.Strings.FaceLine,
                   Rez.Strings.FaceOrbit, Rez.Strings.FaceRelief];
    //! The order the face list shows them in: each new face after its sibling.
    const FACE_ORDER = [FACE_HORIZON, FACE_LINE, FACE_ORBITAL, FACE_ORBIT, FACE_TERRAIN, FACE_RELIEF];
    const APPEARANCES = [Rez.Strings.AppearanceLight, Rez.Strings.AppearanceDark, Rez.Strings.AppearanceAuto];
    const WEIGHTS = [Rez.Strings.WeightBold, Rez.Strings.WeightRegular];
    //! Indexed by WeatherDetail.SHOW_* value.
    const DETAILS = [Rez.Strings.DetailNotable, Rez.Strings.DetailFeels, Rez.Strings.DetailUv,
                     Rez.Strings.DetailWind, Rez.Strings.Off];

    //! Palette names of a face.
    function palettes(face as Number) as Array<ResourceId> {
        face = SettingKeys.family(face);
        if (face == FACE_ORBITAL) {
            return [Rez.Strings.PaletteLavender, Rez.Strings.PalettePeach, Rez.Strings.PaletteOcean,
                    Rez.Strings.PaletteGraphite];
        }
        if (face == FACE_TERRAIN) {
            return [Rez.Strings.PaletteSage, Rez.Strings.PaletteForest, Rez.Strings.PaletteSand];
        }
        return [Rez.Strings.PaletteFuji, Rez.Strings.PaletteCoast, Rez.Strings.PaletteInk];
    }

    //! Battery indicator names of a face.
    function batteries(face as Number) as Array<ResourceId> {
        face = SettingKeys.family(face);
        if (face == FACE_ORBITAL) {
            return [Rez.Strings.BatteryArc, Rez.Strings.BatteryTicks, Rez.Strings.BatteryCells];
        }
        if (face == FACE_TERRAIN) {
            return [Rez.Strings.BatteryGauge, Rez.Strings.BatterySpot, Rez.Strings.BatteryScale];
        }
        return [Rez.Strings.BatteryRidge, Rez.Strings.BatteryTrail, Rez.Strings.BatteryPercent];
    }
}

//! The on-watch settings menu. Palette and battery items apply to the selected face.
class SettingsMenu extends WatchUi.Menu2 {
    function initialize() {
        Menu2.initialize({:title => Rez.Strings.SettingsTitle});
        var s = new Settings();
        addItem(new WatchUi.MenuItem(Rez.Strings.SettingFace, null, :face, null));
        addItem(new WatchUi.MenuItem(Rez.Strings.SettingPalette, null, :palette, null));
        addItem(new WatchUi.MenuItem(Rez.Strings.SettingAppearance, null, :appearance, null));
        addItem(new WatchUi.MenuItem(Rez.Strings.SettingWeight, null, :weight, null));
        addItem(new WatchUi.MenuItem(Rez.Strings.SettingBattery, null, :battery, null));
        addItem(new WatchUi.MenuItem(Rez.Strings.SettingDetail, null, :detail, null));
        addItem(new WatchUi.ToggleMenuItem(Rez.Strings.SettingDynamic, null, :dynamic, s.dynamic, null));
        refresh();
    }

    //! Updates every item's sublabel to the current value.
    function refresh() as Void {
        var s = new Settings();
        setSub(:face, SettingLabels.FACES[s.face] as ResourceId);
        setSub(:palette, SettingLabels.palettes(s.face)[s.palette]);
        setSub(:appearance, SettingLabels.APPEARANCES[s.appearance] as ResourceId);
        setSub(:weight, SettingLabels.WEIGHTS[s.boldTime ? 0 : 1] as ResourceId);
        setSub(:battery, SettingLabels.batteries(s.face)[s.batteryStyle]);
        setSub(:detail, SettingLabels.DETAILS[s.detail] as ResourceId);
    }

    private function setSub(id as Symbol, label as ResourceId) as Void {
        var index = findItemById(id);
        if (index < 0) {
            return;
        }
        var item = getItem(index) as WatchUi.MenuItem;
        item.setSubLabel(WatchUi.loadResource(label) as String);
        updateItem(item, index);
    }
}

//! Opens a list of choices for the selected item, or flips the toggle.
class SettingsMenuDelegate extends WatchUi.Menu2InputDelegate {
    private var _menu as SettingsMenu;

    function initialize(menu as SettingsMenu) {
        Menu2InputDelegate.initialize();
        _menu = menu;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (id == :dynamic) {
            Properties.setValue(SettingKeys.DYNAMIC, (item as WatchUi.ToggleMenuItem).isEnabled());
            Application.getApp().onSettingsChanged();
            return;
        }
        var s = new Settings();
        var key = SettingKeys.FACE;
        var labels = SettingLabels.FACES;
        var current = s.face;
        // The stored value of each choice in list order; null means the list position.
        var values = null;
        if (id == :face) {
            values = SettingLabels.FACE_ORDER;
        } else if (id == :palette) {
            key = SettingKeys.PALETTE[s.face] as String;
            labels = SettingLabels.palettes(s.face);
            current = s.palette;
        } else if (id == :appearance) {
            key = SettingKeys.APPEARANCE;
            labels = SettingLabels.APPEARANCES;
            current = s.appearance;
        } else if (id == :weight) {
            key = SettingKeys.TIME_WEIGHT;
            labels = SettingLabels.WEIGHTS;
            current = s.boldTime ? 0 : 1;
        } else if (id == :battery) {
            key = SettingKeys.BATTERY[s.face] as String;
            labels = SettingLabels.batteries(s.face);
            current = s.batteryStyle;
        } else if (id == :detail) {
            key = SettingKeys.DETAIL;
            labels = SettingLabels.DETAILS;
            current = s.detail;
        }
        var count = values != null ? values.size() : labels.size();
        var focus = current;
        var choices = new WatchUi.Menu2({:title => item.getLabel()});
        for (var i = 0; i < count; i++) {
            var value = values != null ? values[i] as Number : i;
            if (value == current) {
                focus = i;
            }
            choices.addItem(new WatchUi.MenuItem(labels[value] as ResourceId, null, value, null));
        }
        choices.setFocus(focus);
        WatchUi.pushView(choices, new ChoiceDelegate(key, _menu), WatchUi.SLIDE_LEFT);
    }
}

//! Stores the chosen value and returns to the settings menu.
class ChoiceDelegate extends WatchUi.Menu2InputDelegate {
    private var _key as String;
    private var _menu as SettingsMenu;

    function initialize(key as String, menu as SettingsMenu) {
        Menu2InputDelegate.initialize();
        _key = key;
        _menu = menu;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        Properties.setValue(_key, item.getId() as Number);
        Application.getApp().onSettingsChanged();
        _menu.refresh();
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}
