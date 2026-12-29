# Atlas watch faces

Atlas is a Connect IQ watch face for the Garmin Forerunner 255 (260 × 260 round MIP
display, 64 colours, always on). It holds six faces, chosen in its settings: Horizon,
Orbital and Terrain, and a sibling of each (Line, Orbit, Relief) that shares its
palettes and battery options. Each face shows the 24-hour time, the date, Garmin's own
weather (temperature and an icon) and the battery level, plus a small glyph while do not
disturb is on. Nothing else is drawn, and the face makes no network requests.

Read [AGENTS.universal.md](AGENTS.universal.md) for the conventions every project
follows. This file adds what is specific to this one.

## Layout

```
source/                 Monkey C app (compiled by monkeyc)
  AtlasApp.mc           app entry: creates the view, the settings menu, reacts to setting changes
  FaceView.mc           WatchFace view: Feed -> FaceData, three cached layers, the time on top
  model/                data and settings: FaceData, DataSource (clock, date, weather, battery,
                        do not disturb, sun times), Feed (once-a-minute refresh), Settings,
                        DayPhase, WeatherKind, WeatherDetail (which of UV, wind and feels like to show)
  render/               drawing: FaceRenderer base, HorizonFace, OrbitalFace, TerrainFace and
                        their subclasses LineFace, OrbitFace, ReliefFace; Draw (shared text,
                        dither, weather icons, battery glyph)
  style/Palette.mc      decodes the generated colour tables
  settings/             on-watch settings menu (Menu2)
  demo/                 (:demo) fixed scenarios and a Feed that cycles them, for screenshots
  gen/Generated.mc      GENERATED from tools/: layout, font metrics, palettes, ridge lines
test/                   (:test) Monkey C unit tests, run in the simulator
resources/              strings, settings, fonts (GENERATED), drawables (GENERATED Terrain and
                        Relief maps)
tools/                  Python: production values, asset generator, design renderer, tests
  production.py         single source of layout constants, text zones and palettes
  assets.py             writes resources/fonts, resources/drawables and source/gen
  fontgen.py            TTF -> BMFont bitmap fonts with tabular digits
  mip.py                64-colour canvas used by the design renders and asset checks
  design/               the nine concept renders and the HTML gallery
  sim/                  headless Connect IQ simulator container and scripts
design/gallery/         GENERATED concept gallery and simulator screenshots
scripts/                headless-gui.sh (GUI wrapper from standards), install.sh
```

## Commands

```bash
make check        # fmt -> vet -> build -> test -> lint -> agents-size; run after every change
make build        # bin/Atlas.prg (release) and bin/AtlasDemo.prg (demo scenarios)
make test         # Python unit tests, then Monkey C unit tests in the headless simulator
make assets       # regenerate fonts, Terrain and Relief maps and source/gen/Generated.mc
make screenshots  # demo build in the simulator -> design/gallery/sim, then the gallery
make gallery      # rebuild design/gallery/index.html from the Python concept renders
make install      # copy bin/Atlas.prg to a watch connected by USB
make release      # check, then publish bin/Atlas.prg as GitHub release v<monova>; needs a pushed master
make standards    # refresh AGENTS.universal.md and scripts/headless-gui.sh
```

`make vet` is the strict type check (`monkeyc -l 3`) of the app with its tests.
`make lint` runs `ruff check` and fails on any monkeyc warning in the build logs.
There is no Monkey C formatter in the SDK; match the surrounding style by hand
(4-space indent, 120 columns, `//!` doc comments on public symbols).

## Rules that cross packages

- **Production values live in `tools/production.py`.** Layout constants, Terrain text
  zones and every palette are defined there, and `make assets` writes them into
  `source/gen/Generated.mc` and the Terrain bitmaps. Never edit generated files; change
  the Python source and run `make assets` (the build does this when tools/ changes).
- **Only the 64 device colours.** Each channel is 00, 55, AA or FF. `assets.py` exits on
  any other colour and `tools/test_assets.py` checks every palette. In-between tones are
  50% checkerboards of two palette colours (`Draw.checker`).
- **Text never sits on contours or patterns.** Terrain contours and Relief's upper
  bands are cleared from the rectangles in `TERRAIN_ZONES`; moving text on Terrain or
  Relief means moving its zone too, and the zone tests fail otherwise.
- **A sibling face is a subclass.** Line, Orbit and Relief extend Horizon, Orbital and
  Terrain and override protected hooks (`drawBackground`, `dateText`, `drawBattery`,
  `minuteColor`, `drawColumn`). Settings index palette and battery tables by
  `SettingKeys.family(face)`, so a sibling shares its parent's palette names and styles.
- **Three cached layers.** `drawBackground` goes into a 260 × 260 bitmap redrawn when
  `backgroundKey()` changes; `drawInfo` (date, weather, battery, do not disturb) into a second one over
  it, redrawn only when `Feed` returns `FEED_DATA`; `drawTime` draws the time on top
  every minute. Only the time may change every minute: anything else drawn in
  `drawTime` costs every update. While awake, the finished screen is a third bitmap.
- **Energy first.** Nothing may update faster than once a minute: no seconds,
  `onPartialUpdate`, timers, animations, background services, sensors or network. New
  data must come from values the watch already keeps, read no more often than needed.
- **Data is read once a minute** by `Feed` (live) and handed to renderers as `FaceData`;
  `DataSource.read` reports whether anything but the time changed.
  Renderers never call system APIs for data.
- **Build variants by annotation.** `monkey.jungle` excludes `(:demo)` code and
  `demo.jungle` excludes `(:live)` code. `(:release)` and `(:debug)` are built into
  monkeyc and must not be used for this.

## Traps

- `Dc.fillPolygon` takes at most 64 points. Horizon ridges are 34 points plus 2 to close.
- Only BMFont (`.fnt`) bitmap fonts work on this device; vector fonts and radial text do
  not. Font metrics (`*_TOP`, `*_CAP` in Gen) place text by the top of its digits.
- The FR255 draws custom fonts one bit per pixel and ignores `antialias="true"`, so
  `fontgen.py` renders hinted one-bit glyphs; smooth glyphs come out ragged.
- `monkeydo -t` exits 1 even when every test passes; `tools/sim/sim-shot.sh` decides by
  the `PASSED (... failed=0, errors=0)` line.
- Under `scripts/headless-gui.sh` there is no systemd session bus, so Podman needs
  `--cgroup-manager=cgroupfs` (done inside `sim-shot.sh`) and the wrapper needs
  `HEADLESS_SHARE_RUNTIME=1` (done in the Makefile).
- Never run the simulator on the desktop; always go through the Makefile targets.
- `developer_key` signs every PRG. It is private and listed in `.gitignore`.
- The watch mounts over MTP, where plain `cp` fails with "Operation not supported";
  `scripts/install.sh` copies with `gio copy`.
- Localized weekday or month names with letters the bitmap fonts lack fall back to
  English (`DataSource.isPlainAscii`).

## Where the details are

| Read this | Before working on |
|-----------|-------------------|
| [docs/setup.md](docs/setup.md) | setting up a new machine, or a build or simulator that fails before any code runs |
| [docs/rendering.md](docs/rendering.md) | the data flow, a face's drawing code, memory, adding a palette or setting |
| [docs/design.md](docs/design.md) | colours, typography, the concepts, the Python design renders and gallery |
| [docs/simulator.md](docs/simulator.md) | the headless simulator, unit tests in it, screenshots |
| [README.md](README.md) | installing on the watch, settings, licences |
