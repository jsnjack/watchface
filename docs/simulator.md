# Simulator

The Connect IQ simulator runs in a Podman container on a private X display, so
nothing opens on the desktop. All runs go through `scripts/headless-gui.sh`, which
the Makefile calls with `HEADLESS_SHARE_RUNTIME=1` because rootless Podman needs the
desktop's runtime directory.

## Pieces

- `tools/sim/Containerfile` and `entrypoint.sh` build `localhost/ciq-sim:8.4.0`
  (Ubuntu 22.04 with the simulator's GTK and WebKit libraries, Xvfb and xdotool).
  `sim-shot.sh` builds the image the first time it is needed.
- `tools/sim/sim-shot.sh PRG OUTDIR [COUNT] [INTERVAL]` starts the simulator, loads
  the PRG with `monkeydo`, waits until the face has rendered, and saves COUNT
  screenshots of the 260 × 260 display, plus `full.png`, `sim.log` (the app's
  `System.println` output and any crash) and `simulator.log`. It fails when the app
  crashes or the face does not render, and prints its usage when the arguments are wrong.
- With `SIM_TEST=1`, `sim-shot.sh` runs the PRG's unit tests (`monkeydo -t`) instead
  and passes only when the summary line reports no failures and no errors.
- `tools/sim/pick.py` picks one screenshot per demo scenario for the gallery.

The SDK is found under `~/.Garmin/ConnectIQ/Sdks`, and `~/.Garmin` is mounted as an
overlay, so the simulator's writes to it are discarded when the container stops. The
container has no network.

## Unit tests

`make test-sim` builds `bin/AtlasTest.prg` with `monkeyc -t` and runs it. The tests
are the `(:test)` functions in `test/`: weather mapping, day phases, weather ageing,
battery rounding, settings validation, sibling faces' settings, palette decoding, ridge
limits, Orbital geometry, text formatting and the weather details. A run takes about 15 seconds.

## Screenshots

`make screenshots` runs `bin/AtlasDemo.prg` with one screenshot a second for
`SHOT_COUNT` (100) seconds, a full cycle of the scenarios plus a margin for start-up.
The demo build replaces the live `Feed` with one that shows scenario
`((minute × 60 + second) / 3) % 30` from `source/demo/Demo.mc` and logs its memory use
and label. `pick.py` reads the time from each shot's name, keeps the last shot of each
3-second slot, blacks out the corners outside
the round display, checks that every pixel is one of the 64 colours, and writes
`design/gallery/sim/sim-NN.png` with `captions.json`. The gallery is rebuilt after it.
Adding scenarios lengthens the cycle: raise `SHOT_COUNT` to at least 3 × the scenario
count plus a few seconds, and `pick.py` says how many it needs when shots are missing.

## Traps

- Under the wrapper's private D-Bus there is no systemd, so Podman fails with
  `crun: sd-bus call ... No route to host` unless it uses `--cgroup-manager=cgroupfs`.
  `sim-shot.sh` wraps `podman` to add it.
- `monkeydo -t` exits 1 even when every test passes; only the summary line counts.
- The display's position in the simulator window comes from the device's
  `simulator.json` plus the window frame and menu bar (`CHROME_X=1`, `CHROME_Y=26`).
  If screenshots come out shifted after an image or theme change, measure them again
  from `full.png`.
