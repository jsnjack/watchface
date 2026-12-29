# Rendering and data flow

This file describes how the watch face gets its data, how a face is drawn, and how
to extend it with a palette, a setting or a face.

## One update

`FaceView.onUpdate` runs once a minute in low-power mode and once a second while the
watch is in high-power mode (for a few seconds after a wrist turn). Each call:

1. `Feed.update(data, settings)` refreshes `FaceData` and says what changed. The live
   `Feed` (`source/model/Feed.mc`) calls `DataSource.read` only when the minute has
   changed. It returns `FEED_DATA` when more than the time changed (the date, weather,
   battery level, do not disturb or day phase), `FEED_TIME` when only the time did, and otherwise
   `FEED_UNCHANGED`, so the second-by-second updates cost one clock read. The demo
   `Feed` (`source/demo/DemoFeed.mc`) applies a fixed scenario instead and returns
   `FEED_SETTINGS` when the scenario changes, so the view rebuilds the renderer.
2. The screen is composed from three cached 260 × 260 `BufferedBitmap` layers, each
   redrawn only when what it shows changes:
   - the background (`drawBackground`), redrawn when the renderer's
     `backgroundKey(data)` differs from the last one, a few times a day at most;
   - the information layer: the background copied, with `drawInfo` drawing the date,
     weather and battery over it. It is redrawn after `FEED_DATA` or `FEED_SETTINGS`, or
     when the background changed;
   - the time, drawn by `drawTime` over a copy of the information layer on every update.
3. While the watch is awake (between `onExitSleep` and `onEnterSleep`), the composed
   screen goes into a third bitmap, the frame, which stays valid until the minute, the
   data or the settings change. The once-a-second updates of that period copy the frame.
   Asleep, every update brings a new minute, so the view composes straight onto the
   screen and a frame would only add a copy.

If the graphics pool cannot hold a layer, the view draws that layer directly instead.
Settings changes arrive through `AtlasApp.onSettingsChanged`, which calls
`FaceView.applySettings`: it reloads `Settings`, builds a new renderer and invalidates
every layer.

## Data (`source/model`)

`DataSource.read` fills `FaceData`:

| Field | Source | Notes |
|-------|--------|-------|
| hour, minute | `System.getClockTime()` | always 24-hour |
| weekday, day, month | `Gregorian.info(now, FORMAT_MEDIUM)` | read when `Time.today()` changes; English names when the localized ones have letters the fonts lack |
| temperature, weather, weatherState | `Weather.getCurrentConditions()` | see below |
| feelsLike, uvIndex, windKmh, windBearing | the same reading | rounded; wind converted from m/s; UV only where the API has it (API 5.1, which the FR255 has) |
| battery | `System.getSystemStats().battery` | rounded, clamped to 0..100 |
| doNotDisturb | `System.getDeviceSettings().doNotDisturb` | read every minute, so the glyph follows the mode within a minute |
| phase, sunDown | `DayPhase.at` and `DayPhase.isSunDown` with sunrise and sunset | sun times from `Weather.getSunrise/getSunset` at the observation location, looked up on a new day and when a new observation arrives; 07:00 and 19:30 when unknown |

Weather comes only from the watch's own cache, which the phone's Garmin Connect app
fills. The face never asks for it, so it uses no network and no background process.
`DataSource` reads that cache every 5 minutes (`WEATHER_READ_MINUTES`) and keeps the
reading; its age is checked every minute. Until it has a usable reading (none yet, or one
without a temperature, as right after an install or a restart), it reads the cache every
minute instead, so the weather appears within a minute once the watch has it. The
weather fields count as changed only when a reading or its age changes what they hold.
The reading's age decides how it is drawn:

| Age | `weatherState` | Drawn as |
|-----|----------------|----------|
| up to 2 h | `WEATHER_FRESH` | icon and temperature; Horizon also shows the weather in the sky |
| 2 to 6 h | `WEATHER_STALE` | icon and temperature in the muted colour; plain sky |
| older, or none | `WEATHER_MISSING` | "--°" without an icon |

`WeatherKind.fromCondition` maps all 54 `Weather.CONDITION_*` values onto seven
glyphs (clear, partly cloudy, cloudy, rain, snow, thunder, fog). A different weather
source can replace `readWeather` without touching the renderers.

The day phases are dawn (45 min before sunrise to 60 min after), day, dusk (60 min
before sunset to 45 min after) and night. Appearance "Auto" is dark from sunset to sunrise
(`FaceData.sunDown`), so the face is already dark through the second half of dusk and
the first half of dawn, when a white screen would dazzle. The phases still choose
Horizon's sky colours and the moon in the weather icon.

### Weather details

Each face can show three weather details: the UV index, the wind speed with an arrow
pointing where the wind blows to, and the feels-like temperature.
`WeatherDetail.pick(setting, data, withFeels)` returns the ones to draw, in that order
(`withFeels` is false on Orbital and Orbit while they show the feels-like temperature
in a slot of their own):

| Setting | Details drawn |
|---------|---------------|
| When notable (default) | from a fresh reading only, every value at or over its threshold: UV 3 or more (WHO "moderate", where sun protection is advised), wind 20 km/h or more (Beaufort 4, hard work on a bike), and a feels-like temperature 3° or more from the measured one. None when nothing is notable. |
| Feels like, UV index, Wind | that value whenever the reading has it, muted when the reading is stale |
| Off | nothing |

`Draw.details` draws them on one line no wider than the face allows (`Gen.HZ_DETAIL_W`,
`Gen.OR_DETAIL_W`). While the line is too wide, the first detail gives way
(`WeatherDetail.dropped`): on Horizon, all three need about 180 px of 142, so UV gives
way to the wind and the feels-like temperature. Terrain draws one line per detail, so
nothing gives way there. Each detail has its label or unit in the face's soft colour
and its value in ink: "Feels −4°", "UV 7", or an arrow, "38" and "km/h". A wind that
shares its line leaves out "km/h".

### Do not disturb

While the watch's do not disturb mode is on, every face shows a small disc with a bar
through it (`Draw.dndGlyph`): before the date on Horizon and Line, before the weekday on
Terrain and Relief, and under the date on Orbital and Orbit (`OR_DND_Y`), where a glyph
beside the widest weekday would touch the battery ring. It is not a crescent, because the
weather icon and Horizon's sky already use one for a clear night. The glyph needs no
permission and has no setting.

Garmin gives watch faces only the number of alarms (`alarmCount`), not their times, and
nothing about sleep need or sleep score, so no face shows those.

## Faces (`source/render`)

Each face extends `FaceRenderer` and draws only from `FaceData`, `Settings` and the
generated tables in `Gen`. Positions come from `Gen` layout constants; text is placed
by the top of its digits (`Draw.text` subtracts the font's `*_TOP`).

- **Horizon** (`HorizonFace`). The background key combines dark mode, day phase and
  the sky weather, so the bitmap is redrawn a few times a day. The background is a
  checkerboard sky of two colours, a horizon glow, the sun or moon, stars in dark mode,
  four ridges from `Gen.RIDGE_0..3` with mist bands, and the weather
  (cloud bands, rain hatching, fog). With "Dynamic sky" off, the colours stay on the
  day phase, and no stars or weather are drawn in the sky. The battery sits on the near
  ridge as a glyph and percentage, as a trail along `RIDGE_3` filled to the charge
  level, or as the percentage alone. The weather details share a small line above the
  date, because the sun and moon flank the weather row and leave no room beside it.
- **Orbital** (`OrbitalFace`). The background is a flat colour, with a checkerboard
  for the palettes that use one; its key is only the dark mode. The battery indicator
  follows the bezel as an arc with a knob, 60 ticks, or 15 cells over 270°. The time is
  stacked on the right, left-aligned, hours in ink and minutes in the palette's minute
  colour (`OR_MINUTE`). A divider separates it from a column on the left for the date and
  weather, right-aligned against the divider. The time sits on the right because a sleeve
  covers the left of a watch worn on the left wrist, for example when cycling. Two slots sit
  inside the ring: at the top (at the bottom with the cells, which leave the top open)
  `slotContent` puts the feels-like temperature, or the battery percentage in the
  low-battery colour at 15% or less; the opposite slot holds the weather details, picked
  with `withFeels` false while the first slot shows the feels-like temperature, so that
  they never repeat it. `OR_DETAIL_W` keeps that line inside the long ticks and the
  knob, which reach in to radius 112.
- **Terrain** (`TerrainFace`). The background is one of six pre-rendered contour maps
  (`Rez.Drawables.Terrain<Palette><Light|Dark>`); its key is only the dark mode. The
  contours were cleared around the text zones when `tools/assets.py` rendered them.
  The time is stacked on the right, as on Orbital, and the date column is on the left,
  right-aligned against a rule. The battery is a gauge glyph, a spot-height triangle or a
  map scale bar. The weather details follow the date in the date column, one line each
  (`TR_DETAIL_STEP` apart), in the capitals of the weekday label; their text zone is part
  of the date column's zone, which holds all three, so the contours stay clear of them.

Line, Orbit and Relief are subclasses of these three. They keep the parent's layout,
fonts, weather and detail, and override only the protected hooks they change:

- **Line** (`LineFace` extends `HorizonFace`). The background has Horizon's sky
  without the horizon glow (with no filled ridges to cover it, it would show as a box), the sun or moon as two thin rings, and ridges 0, 1 and 3 as 1–2 px lines in
  `Gen.LN_PAL` colours (far, mid, near) instead of filled ridges. Horizon's ridge
  colours would vanish as lines in dark mode, so Line has its own table, `LINE` in
  `production.py`. Rain and thunder are a hatch over the sky; there are no stars or
  cloud bands. The date is in capitals. With the trail style, the near ridge line is
  drawn in the information layer: in the accent colour up to the charge level and in the near
  line colour after it, with a marker at the cut and the percentage below it.
- **Orbit** (`OrbitFace` extends `OrbitalFace`). Hours in the time weight over
  regular-weight minutes (`_minutes`), both in ink (`minuteColor`), no divider, and a date column of the weekday in capitals over
  "day month". The default battery style is the 60 ticks.
- **Relief** (`ReliefFace` extends `TerrainFace`). Only the background differs: one of
  six pre-rendered height-band maps (`Rez.Drawables.Relief<Palette><Light|Dark>`). The
  map is seven bands from `RELIEF` in `production.py`, each a flat colour or a
  checkerboard of two, with thin contours between the upper bands. Around the text
  zones the height drops to the lowest band, so text always sits on its flat colour.

`Draw` holds what the faces share: the checkerboard and hatch fills (45° lines inside
a clip, which costs far fewer calls than single pixels), text placement, the weather
glyphs, the battery glyph, temperature text with a real minus sign, and the low-battery
threshold (15%).

## Energy

The face does no more between minutes than Garmin's own faces:

- Nothing changes faster than once a minute: no seconds, no animation, no
  `onPartialUpdate`, no timers, and no background service.
- No network requests, sensor reads or permissions. All data comes from values the
  watch already keeps: the clock, the battery level, do not disturb and the weather cache.
- A minute asleep costs a clock, battery and device settings read, a few comparisons, one bitmap copy and
  the time's two numbers. The date is read once a day, the weather cache every 5
  minutes (every minute while there is no reading), and the sun times on a new day or a
  new observation.
- The information layer is redrawn only when the date, weather, battery level, do not
  disturb or day phase changes, a few times an hour at most; the background a few times a day on
  Horizon and Line, and only on a light/dark switch on Orbital and Terrain.
- In the seconds after a wrist turn, when the system asks for an update every second,
  the face copies the finished frame.

Measured in the simulator over 300 updates each, a minute's update costs 4.4 to 12
times less than redrawing the date, weather and battery every minute did: 4.6 times on
Orbital, 12 on Orbit (its 60 ticks), and the data read half as much. The simulator runs
on a desktop processor, so only these ratios carry over to the watch.

## Memory

The demo build logs memory after each scenario. The largest was 52,760 of 126,792
bytes. The three layer bitmaps (260 × 260 at 8 bits per pixel, about 66 KB each, so
about 200 KB of the 1 MB pool in the FR255 device definition) and the fonts live in the
separate graphics pool, not in the app's memory. The
release PRG is about 260 KB, most of it fonts and the twelve Terrain and Relief maps.

## Adding things

- **A palette.** Add an entry to `HORIZON`, `ORBITAL` or `TERRAIN` in
  `tools/production.py` (light and dark), and the sibling's entry to `LINE` or `RELIEF`
  (Orbit uses `ORBITAL` as it is), a `Palette<Name>` string in
  `resources/strings/strings.xml`, and the string to `SettingLabels.palettes` in
  `source/settings/SettingsMenu.mc` and to the matching list in
  `resources/settings/settings.xml`. `make assets` updates the tables and, for Terrain,
  renders the new maps and adds them to `drawables.xml`; also add the resource ids to
  the lists in `TerrainFace.drawBackground` and `ReliefFace.drawBackground`. The palette
  count in `Gen` updates itself.
- **A face.** Add a `FACE_*` id in `Settings.mc` (ids are stored, so append), its
  palette and battery keys and defaults in `SettingKeys`, its place in
  `SettingLabels.FACE_ORDER`, the properties, settings entries and strings, a case in
  `FaceView.newRenderer`, and demo scenarios in `Demo.mc`.
- **A setting.** Add the property (`resources/settings/properties.xml`), the
  Connect-app entry (`settings.xml`), the strings, a key in `SettingKeys`, a field in
  `Settings` read in `load()`, and a menu item in `SettingsMenu`.
- **A layout change.** Edit `LAYOUT` (and for Terrain, `TERRAIN_ZONES`) in
  `tools/production.py`. Mirror it in the design render if the gallery should match.
