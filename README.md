# Atlas

Atlas is a watch face for the Garmin Forerunner 255 with six designs to choose
from, in three pairs: Horizon and Line, Orbital and Orbit, Terrain and Relief. Each shows the 24-hour time, the date, the
current weather from the watch and the battery level, in colours chosen for the
watch's always-on screen and for reading in sunlight. A small extra line can show
the UV index, the wind and the feels-like temperature when they are worth knowing.

![The six faces in the Connect IQ simulator](design/gallery/sim/sim-00.png)
![](design/gallery/sim/sim-18.png)
![](design/gallery/sim/sim-06.png)
![](design/gallery/sim/sim-22.png)
![](design/gallery/sim/sim-12.png)
![](design/gallery/sim/sim-26.png)

- **Horizon**: the date, time and weather over layered mountains. The sky follows
  dawn, day, dusk and night and shows clouds, rain or fog when the weather has them.
  The battery level sits on the nearest ridge.
- **Line**: the same landscape drawn as thin ridge lines, with the sun as two rings.
  The front ridge is the battery gauge, filled up to the charge level.
- **Orbital**: heavy hours above minutes in the palette's colour on the right, date and
  weather on the left, and a battery ring around the edge of the screen. Above the time
  is the feels-like temperature, or the battery percentage once the battery is low.
- **Orbit**: the same layout with hours and minutes in one colour but lighter minutes,
  the weekday above the date, and 60 ticks around the edge with a planet at the charge
  level.
- **Terrain**: a topographic map whose contour lines stop short of the text, with the
  time on the right, the date on the left, the battery at the top and the weather at the
  bottom.
- **Relief**: the same map coloured in height bands, from pale lowlands around the
  text to dark peaks, with a spot-height triangle for the battery.

The gallery in `design/gallery/index.html` shows all six faces in the simulator,
plus the nine design concepts they were built from, in light and dark mode.

## Install on the watch

The face is installed by copying `bin/Atlas.prg` to the watch over USB
("sideloading"); it is not published in the Connect IQ store.

1. Connect the watch to the computer with its USB cable.
2. Run `make install`. It finds the watch (mounting it with `gio` if needed) and
   copies the PRG into `GARMIN/Apps`. Without the Makefile, open the watch in a file
   manager and copy `bin/Atlas.prg` into `GARMIN/Apps` yourself.
3. Unplug the watch. On the watch, hold UP, open **Watch Face**, scroll to **Atlas**
   and press START to apply it.

To remove it, delete `Atlas.prg` from `GARMIN/Apps`.

## Settings

Sideloaded watch faces cannot be configured from the Garmin Connect phone app, so the
settings are on the watch: in the **Watch Face** list, select Atlas and choose
**Customize**.

| Setting | Options | Default |
|---------|---------|---------|
| Watch face | Horizon, Line, Orbital, Orbit, Terrain, Relief | Horizon |
| Colour palette | Horizon and Line: Fuji, Coast, Ink. Orbital and Orbit: Lavender, Peach, Ocean, Graphite. Terrain and Relief: Sage, Forest, Sand | the first; Graphite on Orbit |
| Appearance | Light, Dark, Auto (light from sunrise, dark from sunset) | Auto |
| Time weight | Bold, Regular | Bold |
| Battery indicator | Horizon and Line: on the ridge, ridge trail, percentage only. Orbital and Orbit: arc, ticks, cells. Terrain and Relief: gauge, spot height, scale bar | the first; on Line, Orbit and Relief the second (trail, ticks, spot height) |
| Weather detail | When notable, Feels like, UV index, Wind, Off | When notable |
| Dynamic sky | On, Off (Horizon and Line: sky colours by time of day, weather in the sky; stars on Horizon) | On |

Each face remembers its own palette and battery indicator.

"When notable" shows each of these that is worth knowing right now: the UV index from
3, where sunscreen is advised; the wind from 20 km/h, where cycling into it gets hard;
and the feels-like temperature when it is 3° or more from the measured one. The wind
arrow points where the wind blows to. Choosing Feels like, UV index or Wind shows that
value all the time instead.

Where they go:

- **Horizon and Line**: one line above the date, with room for two. When all three are
  notable, the UV index gives way to the wind and the feels-like temperature.
- **Orbital and Orbit**: the feels-like temperature above the time, and the UV index
  and the wind on one line below it. Their battery percentage appears only at 15% or
  less, in place of the feels-like temperature, which then moves to the line below the
  time; otherwise the ring alone shows the charge.
- **Terrain and Relief**: one line each under the date.

When two values share a line, the wind shows as its arrow and speed, without "km/h".

## Do not disturb

While do not disturb is on, a small circle with a bar through it appears before the date
(under the date on Orbital and Orbit). It follows the watch's own setting within a
minute.

## Weather

The weather is the watch's own: Garmin Connect on the phone keeps it current, and the
face reads the latest reading every 5 minutes, or every minute until it has one. The
feels-like temperature, UV index and wind come from the same reading. The face makes no
network requests and needs no permissions. A reading older than 2 hours is shown in a muted colour; one
older than 6 hours, or none at all, is shown as "--°". Sunrise and sunset, used for
the Horizon sky and the Auto appearance, come from the same location as the weather.

## Battery use

Atlas updates once a minute and draws no seconds. It runs no background tasks, uses
no sensors or network, and reads only values the watch already keeps. Like Garmin's own
faces, it redraws only what changed: everything but the time is kept as a finished
image, so a normal minute costs one image copy and two numbers. The landscape, ring,
date, weather, battery and do not disturb are drawn again only when they change, a few times an hour
at most. In the few seconds after a wrist turn, when the watch refreshes every second,
the face copies one finished image.

## Build from source

You need:

- the [Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/) 8.4.0 with the
  Forerunner 255 device files in `~/.Garmin/ConnectIQ`, and Java;
- Python 3 with NumPy and Pillow (built with libraqm) for the asset tools, and `ruff`;
- Podman for the simulator, which runs headless in a container;
- a signing key named `developer_key` in the project folder. `make` prints the
  command to create one if it is missing.

```bash
make build        # bin/Atlas.prg for the watch, bin/AtlasDemo.prg for screenshots
make check        # format, type check, build, all tests and lint
make screenshots  # simulator screenshots into design/gallery, then the gallery
```

Each missing tool makes `make` stop with the command that installs it. To set up
a new machine step by step, including the files to copy from an existing one,
follow [docs/setup.md](docs/setup.md). See
[AGENTS.md](AGENTS.md) for how the project is laid out, and `docs/` for the rendering,
design and simulator details.

## Licences

The code is under the MIT License (`LICENSE`). The faces use bitmap fonts made from
Manrope, Sora and Space Grotesk, which are under the SIL Open Font License 1.1. Their
licences are in `licenses/`, and the generated bitmap fonts in `resources/fonts` are
distributed under the same licence.
