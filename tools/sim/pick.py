"""Pick one simulator screenshot per demo scenario for the gallery.

    python3 -I tools/sim/pick.py SHOTS_DIR OUT_DIR

SHOTS_DIR holds the output of sim-shot.sh run on bin/AtlasDemo.prg with one shot per
second for a full cycle of scenarios. The demo shows scenario (second of the hour //
SECONDS_PER_SCENARIO) % count, so the shot taken in the last second of each slot shows
that scenario after it has rendered. Writes OUT_DIR/sim-NN.png (outside the round display blacked out) and
OUT_DIR/captions.json with the scenario labels from sim.log. Exits 1 when a scenario
is missing or a screenshot has colours the watch cannot show.
"""

import json
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image

# Must match Demo.SECONDS_PER_SCENARIO in source/demo/Demo.mc.
SECONDS_PER_SCENARIO = 3
SIZE = 260
LEVELS = [0x00, 0x55, 0xAA, 0xFF]
LOG_LINE = re.compile(r"demo scenario=(\d+) .* label=(.*)$")


def labels(log: Path) -> dict[int, str]:
    """Scenario index -> caption, from the demo's log lines."""
    out = {}
    for line in log.read_text().splitlines():
        m = LOG_LINE.search(line)
        if m:
            out[int(m.group(1))] = m.group(2).strip()
    return out


def main(shots: Path, out: Path) -> int:
    captions = labels(shots / "sim.log")
    if not captions:
        print(f"pick: no demo scenario lines in {shots / 'sim.log'}", file=sys.stderr)
        return 1
    count = max(captions) + 1
    picked: dict[int, Path] = {}
    for p in sorted(shots.glob("shot-*.png")):
        stamp = p.stem[len("shot-") :]
        t = int(stamp[2:4]) * 60 + int(stamp[4:6])
        if t % SECONDS_PER_SCENARIO == SECONDS_PER_SCENARIO - 1:
            picked.setdefault((t // SECONDS_PER_SCENARIO) % count, p)
    missing = sorted(set(range(count)) - set(picked))
    if missing:
        print(
            f"pick: no screenshot for scenarios {missing}; take at least {count * SECONDS_PER_SCENARIO + 6} shots, "
            "1 s apart",
            file=sys.stderr,
        )
        return 1

    out.mkdir(parents=True, exist_ok=True)
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    centre = (SIZE - 1) / 2
    outside = (xx - centre) ** 2 + (yy - centre) ** 2 > (SIZE / 2) ** 2
    bad = []
    for i, p in sorted(picked.items()):
        a = np.asarray(Image.open(p).convert("RGB")).copy()
        a[outside] = 0
        if not np.isin(a[~outside], LEVELS).all():
            bad.append(i)
        Image.fromarray(a).save(out / f"sim-{i:02d}.png")
    (out / "captions.json").write_text(json.dumps([captions.get(i, "") for i in range(count)], indent=1) + "\n")
    if bad:
        print(f"pick: scenarios {bad} have colours outside the 64-colour palette", file=sys.stderr)
        return 1
    print(f"pick: wrote {count} screenshots to {out}")
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 3:
        print(__doc__, file=sys.stderr)
        sys.exit(2)
    sys.exit(main(Path(sys.argv[1]), Path(sys.argv[2])))
