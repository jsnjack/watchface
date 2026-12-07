# Setting up a development machine

This file sets up a machine so that `make check` passes: the Connect IQ SDK
and its device files, the signing key, the simulator container and the
Python tools. It is written for an agent or a person starting on a new
machine, and it records how the first machine got its environment.

Wristnav uses the same SDK, device files, signing key and simulator image
and adds an Android app
([its docs/setup.md](https://github.com/jsnjack/wristnav/blob/master/docs/setup.md)).
A machine set up for one of them needs only the rest for the other.

## What the build needs

| Piece | Used by | Where a new machine gets it |
|-------|---------|-----------------------------|
| x86_64 Linux, Fedora | everything | the commands below use `dnf`; the first machine runs Fedora 45 |
| Connect IQ SDK **8.4.0** | `monkeyc`, the simulator | a public zip from Garmin (step 2) |
| fr255 device files and fonts | `monkeyc`, the simulator | pc-system (step 3); Garmin hands them out only after a Garmin login |
| `developer_key` in the project folder | signs every PRG | pc-system, encrypted (step 3) |
| `localhost/ciq-sim:8.4.0` image | the simulator | built from `tools/sim/Containerfile` (step 4) |
| Java 17 or later, Xvfb, D-Bus, Podman | `monkeyc`, `scripts/headless-gui.sh` | `dnf` (step 1) |
| Python 3, NumPy, Pillow with libraqm | `tools/`: assets, tests, gallery | `dnf` (step 1) |
| `ruff` | `make fmt`, `make lint` | Astral's release, through `grm` (step 1) |

pc-system is the user's private repository of dotfiles and encrypted
credentials (`git@github.com:jsnjack/pc-system.git`, cloned to
`~/workspace/pc-system`). Its `pcs` tool copies files from it to the machine.
The fonts the faces use are committed (`tools/fonts/src`), so the asset tools
need no network.

## How the first machine got its environment

The Connect IQ part was there before this repository existed. The user
installed Garmin's SDK Manager (in `/opt/garmin`, since removed), logged in
with a Garmin account, and on 2026-01-18 downloaded SDK 8.4.0 and the
Forerunner 255 device files into `~/.Garmin/ConnectIQ` and created
`developer_key` in this folder. The agent that built the faces found these in
place and never installed them. Python with NumPy and Pillow came from
Fedora, and `ruff` 0.17.6 from `grm install astral-sh/ruff`. On 2026-12-07
the device files, the fonts and the key went into pc-system, so that a new
machine gets them without the SDK Manager and without copying files by hand.

The agent built only the simulator container, on 2026-12-06. It needed one
because the SDK's simulator does not start on Fedora: it links
`libwebkit2gtk-4.0.so.37`, `libjavascriptcoregtk-4.0.so.18` and
`libjpeg.so.8`, and Fedora 45 ships only WebKitGTK 4.1. The container is
Ubuntu 22.04, which has those libraries; the SDK and device files are
mounted into it, not copied. Two more problems came up on the way:

- Xvfb on the host with the simulator in the container timed out, so Xvfb
  runs inside the container (`tools/sim/entrypoint.sh`).
- Podman under `scripts/headless-gui.sh` failed with
  `crun: sd-bus call: org.freedesktop.systemd1 ... No route to host`, because
  the wrapper's private D-Bus has no systemd. `sim-shot.sh` therefore runs
  Podman with `--cgroup-manager=cgroupfs`, and the Makefile sets
  `HEADLESS_SHARE_RUNTIME=1` so rootless Podman finds its runtime directory.

## Setting up a new machine

Run the steps in order; each ends with a check. Clone the repositories into
`~/workspace` first. The signing key goes into this checkout in step 3, and
`git clone` refuses a folder that already exists:

```bash
mkdir -p ~/workspace && cd ~/workspace
git clone git@github.com:jsnjack/watchface.git
git clone git@github.com:jsnjack/pc-system.git    # skip if it is already there
```

### 1. System packages

A person runs the `dnf` part, because it needs `sudo`:

```bash
sudo dnf install make git curl unzip openssl gnupg2 java-25-openjdk-headless \
    podman xorg-x11-server-Xvfb dbus-daemon \
    python3 python3-numpy python3-pillow libraqm glib2 gvfs-mtp
```

Install `ruff` with [grm](https://github.com/jsnjack/grm), as on the first
machine, so that `make fmt` formats the same way:

```bash
grm install astral-sh/ruff
```

Rootless Podman needs a range of user ids for the current user. Fedora adds
one when it creates the user; add it if this prints nothing:

```bash
grep "^$USER:" /etc/subuid
# if empty:
sudo usermod --add-subuids 100000-165535 --add-subgids 100000-165535 "$USER"
podman system migrate
```

Check: `java -version` prints 17 or later,
`podman info --format '{{.Host.Security.Rootless}}'` prints `true`, and
`make test-tools` passes.

### 2. Connect IQ SDK 8.4.0

Download it from Garmin. The zip has no top-level folder, so unpack it into
one:

```bash
V=connectiq-sdk-lin-8.4.0-2025-12-03-5122605dc
mkdir -p ~/.Garmin/ConnectIQ/Sdks/$V && cd ~/.Garmin/ConnectIQ/Sdks/$V
curl -fLO https://developer.garmin.com/downloads/connect-iq/sdks/$V.zip
unzip -q $V.zip && rm $V.zip
```

Install exactly this version. The Makefile builds with 8.4.0, and
`tools/sim/sim-shot.sh` and the image accept only 8.4.0; Garmin's newest
(9.3.0) is not tested here. `make SDK=/path/to/connectiq-sdk` chooses another
SDK for the build only.

Check: `ls ~/.Garmin/ConnectIQ/Sdks/$V/bin/monkeyc ~/.Garmin/ConnectIQ/Sdks/$V/bin/simulator`.

### 3. The key and the device files from pc-system

Unpack the device files, then apply the key:

```bash
cd ~/workspace/pc-system && git pull
tar -C ~ -xzf garmin/connectiq-fr255.tar.gz
./pcs apply --yes workspace/watchface/developer_key
```

The archive holds the fr255 device files and the Latin fonts the simulator
draws with (91 files) and unpacks them into `~/.Garmin/ConnectIQ`. Garmin's
Chinese, Japanese and Korean fonts are left out, because the faces show no
such text. `pcs apply` writes the key, decrypted, with mode 600. gpg asks for the
pc-system passphrase in a desktop window; a person types it. `pcs` backs up
any file it replaces under `~/.pcs-backups`, and it sets this checkout's
folder to mode 700 because it holds the key.

Check:

```bash
ls ~/.Garmin/ConnectIQ/Devices/fr255/simulator.json
ls -l ~/workspace/watchface/developer_key        # -rw-------
make -C ~/workspace/watchface need-sdk need-key && echo ok
```

Without pc-system, a person installs the SDK Manager from
https://developer.garmin.com/connect-iq/sdk/, logs in and downloads the
Forerunner 255; it is a GTK program and may not start on Fedora for the same
missing-library reason as the simulator. `make` prints the command that
creates a new `developer_key`; it builds and runs, but the PRGs on the watch
so far were signed with the first machine's key.

### 4. The simulator image

`sim-shot.sh` builds the image on first use, but inside the headless wrapper
its errors are hard to read. Build it once by hand (a few minutes, about
800 MB, from docker.io and the Ubuntu mirrors):

```bash
cd ~/workspace/watchface
podman build -t localhost/ciq-sim:8.4.0 -f tools/sim/Containerfile tools/sim
```

Wristnav uses the same image under the same tag, built from identical files,
so build it in one repository only.

Check: `make test-sim` ends with `PASSED (passed=28, failed=0, errors=0)`
(the count grows as tests are added). It takes about 15 seconds on the first
machine.

### 5. The full check

```bash
make check
git status --short
```

In a fresh clone the first build regenerates the fonts, the Terrain and
Relief maps and `source/gen/Generated.mc`, because Git gives every file the
checkout time and they look older than `tools/`. On the first machine the
result is identical to the committed files. If `git status` shows changes
under `resources/` or `source/gen/` although nobody changed `tools/`, the new
machine's Pillow or FreeType renders differently: do not commit them, restore
them with `git restore resources source/gen`, and compare the library
versions with the first machine (Pillow 12.3.0, NumPy 2.5.5, Python 3.15).
The same applies to changes under `tools/` after `make fmt` with another
`ruff` version.

`make screenshots` and `make install` are not part of the check. The first
also needs the image and Python; the second needs the watch on USB.

## Agents and sandboxes

The first image build needs the network (docker.io and the Ubuntu mirrors),
and every simulator run starts a rootless Podman container, which writes to
`~/.local/share/containers` and `/tmp` and uses `$XDG_RUNTIME_DIR`. An agent
in a sandbox that blocks any of these fails in ways that look like a broken
setup: Podman cannot create its storage, or the simulator never starts. Run
these commands outside the sandbox, or allow those paths. Leave `sudo` and
the gpg passphrase to the person.

## When something fails

| Message | Cause | Fix |
|---------|-------|-----|
| `Connect IQ SDK 8.4.0 not found under ~/.Garmin/ConnectIQ/Sdks` | no SDK, or another version | step 2 |
| `The fr255 device files are missing from ~/.Garmin/ConnectIQ/Devices` | the archive from pc-system is not unpacked | step 3 |
| `sim-shot: SDK not found; set CIQ_SDK` | an SDK is installed, but not 8.4.0 | step 2 |
| `developer_key is missing` | key not applied | step 3, or `make KEY=/path/to/developer_key` |
| `pcs: '…' is not a managed target or skill`, or no `garmin/connectiq-fr255.tar.gz` | pc-system is older than 2026-12-07 | `git pull` in pc-system |
| `pcs apply` reports a gpg error for the key | wrong passphrase, or the prompt was closed | run step 3 again and type the pc-system passphrase |
| `monkeyc needs Java` | no Java | step 1 |
| `The asset tools need Python 3 with NumPy and Pillow built with libraqm` | a Python package or libraqm missing | step 1 |
| `ruff is not installed` | no `ruff` | step 1 |
| `libwebkit2gtk-4.0.so.37: cannot open shared object file` | the simulator was started on the host | use `make test-sim` or `make screenshots`; never run `bin/simulator` or `monkeydo` directly |
| `crun: sd-bus call: … No route to host` | Podman ran under the headless wrapper without `--cgroup-manager=cgroupfs` | go through `sim-shot.sh`, which adds it |
| `headless-gui: xvfb-run is not installed` | Xvfb or D-Bus missing | step 1 |
| `cannot find mappings for user`, `newuidmap` errors | no subordinate user ids | step 1 |
| `simulator not listening on port 1234 after 30s`, `face did not render within 60s` | a slow first start | `READY_TIMEOUT=120 RENDER_TIMEOUT=180 make test-sim` |
| `monkeydo -t` exits 1 although every test passed | Garmin's tool always does | judge by the `PASSED (… failed=0, errors=0)` line, as `sim-shot.sh` does |
| screenshots show the wrong part of the window | another GTK theme or font in the image | measure the window chrome in `bin/shots/full.png` and set `CHROME_X` and `CHROME_Y` (`sim-shot.sh` header) |
| changed fonts or `Generated.mc` after the first build | another Pillow or FreeType | step 5 |

`sim-shot.sh` saves the simulator's own log as `simulator.log` and the app's
output as `sim.log` in its output folder (`bin/test-run` for the tests); read
both when the simulator fails.
