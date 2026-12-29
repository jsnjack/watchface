# Atlas watch faces for the Garmin Forerunner 255.
# `make check` is the validation gate: format -> vet -> build -> test -> lint -> AGENTS.md size.

SHELL       := /bin/bash
.SHELLFLAGS := -eo pipefail -c

DEVICE   := fr255
KEY      := developer_key
# The simulator image and sim-shot.sh accept only SDK 8.4.0, so the build uses
# the same version; SDK=/path/to/connectiq-sdk chooses another (docs/setup.md).
SDK      ?= $(lastword $(sort $(wildcard $(HOME)/.Garmin/ConnectIQ/Sdks/connectiq-sdk-lin-8.4.0-*)))
MONKEYC  := $(SDK)/bin/monkeyc
# -l 3: strict type checking; -w: print compiler warnings, which `make lint` turns into failures.
MCFLAGS  := -d $(DEVICE) -y $(KEY) -l 3 -w
PY       := python3 -I
AGENTS_MAX_BYTES := 30000
REPO     := jsnjack/watchface
RELEASE_BRANCH := master

PRG      := bin/Atlas.prg
DEMO_PRG := bin/AtlasDemo.prg
TEST_PRG := bin/AtlasTest.prg
SHOTS    := bin/shots
GEN      := source/gen/Generated.mc
MC_SRC    = $(shell find source test -name '*.mc')
RES_SRC   = $(shell find resources -type f)
ASSET_SRC = $(filter-out tools/test_%.py,$(wildcard tools/*.py)) \
            $(wildcard tools/design/common.py tools/design/horizon.py tools/design/terrain.py) \
            $(wildcard tools/fonts/src/*/*.ttf)
# The simulator needs the desktop's runtime directory for rootless Podman.
HEADLESS := HEADLESS_SHARE_RUNTIME=1 scripts/headless-gui.sh

# Every target writes into bin/ or the generated sources.
.NOTPARALLEL:
.PHONY: check fmt vet build demo test test-tools test-sim lint agents-size assets screenshots gallery install \
        release release-preflight clean standards need-sdk need-key need-python need-ruff need-podman

check: fmt vet build test lint agents-size

fmt: need-ruff
	ruff format tools

# Strict type check of the app with its tests; the result is the PRG `make test` runs.
vet: $(TEST_PRG)

build: $(PRG) $(DEMO_PRG)

demo: $(DEMO_PRG)

test: test-tools test-sim

test-tools: need-python
	$(PY) -m unittest discover -s tools -p 'test_*.py'

test-sim: $(TEST_PRG) need-podman
	SIM_TEST=1 $(HEADLESS) tools/sim/sim-shot.sh $(TEST_PRG) bin/test-run

lint: need-ruff $(PRG) $(DEMO_PRG) $(TEST_PRG)
	ruff check tools
	@if grep -h '^WARNING' bin/*.log; then echo "lint: fix the compiler warnings above"; exit 1; fi

agents-size:
	@size=$$(wc -c < AGENTS.md); \
	if [ "$$size" -gt $(AGENTS_MAX_BYTES) ]; then \
	  echo "AGENTS.md is $$size bytes, over the $(AGENTS_MAX_BYTES)-byte limit: move detail to docs/ (AGENTS.universal.md, \"AGENTS.md size\")"; \
	  exit 1; \
	fi

assets: $(GEN)

# assets.py writes the fonts, the Terrain backgrounds, the launcher icon and Generated.mc together.
$(GEN): $(ASSET_SRC) | need-python
	$(PY) tools/assets.py

$(PRG): $(GEN) $(MC_SRC) $(RES_SRC) monkey.jungle manifest.xml | need-sdk need-key
	@mkdir -p bin
	$(MONKEYC) $(MCFLAGS) -f monkey.jungle -o $@ 2>&1 | tee bin/Atlas.log

$(DEMO_PRG): $(GEN) $(MC_SRC) $(RES_SRC) demo.jungle manifest.xml | need-sdk need-key
	@mkdir -p bin
	$(MONKEYC) $(MCFLAGS) -f demo.jungle -o $@ 2>&1 | tee bin/AtlasDemo.log

$(TEST_PRG): $(GEN) $(MC_SRC) $(RES_SRC) monkey.jungle manifest.xml | need-sdk need-key
	@mkdir -p bin
	$(MONKEYC) $(MCFLAGS) -t -f monkey.jungle -o $@ 2>&1 | tee bin/AtlasTest.log

# One shot a second for a full cycle of the demo's scenarios (3 s each) plus a margin.
SHOT_COUNT := 100

# Runs the demo build in the headless simulator (one shot a second) and copies one
# screenshot per scenario into the gallery.
screenshots: $(DEMO_PRG) need-podman need-python
	rm -rf $(SHOTS)
	$(HEADLESS) tools/sim/sim-shot.sh $(DEMO_PRG) $(SHOTS) $(SHOT_COUNT) 1 >/dev/null
	$(PY) tools/sim/pick.py $(SHOTS) design/gallery/sim
	$(PY) tools/design/gallery.py

gallery: need-python
	$(PY) tools/design/gallery.py

install: $(PRG)
	scripts/install.sh $(PRG)

# grm tags the commit that origin's release branch points to, so a release
# from a dirty or unpushed checkout would publish different code.
release-preflight:
	@command -v grm >/dev/null 2>&1 || { echo "grm is not installed. Install it from https://github.com/jsnjack/grm"; exit 1; }
	@command -v monova >/dev/null 2>&1 || { echo "monova is not installed. Install it from https://github.com/jsnjack/monova"; exit 1; }
	@test -z "$$(git status --porcelain)" || { echo "Commit your changes before make release."; exit 1; }
	@test "$$(git branch --show-current)" = "$(RELEASE_BRANCH)" || { echo "Switch to $(RELEASE_BRANCH) before make release."; exit 1; }
	@test "$$(git rev-parse HEAD)" = "$$(git ls-remote origin refs/heads/$(RELEASE_BRANCH) | cut -f1)" || { echo "Push this commit to origin/$(RELEASE_BRANCH) before make release."; exit 1; }

# Publishes the watch face as GitHub release v<version>, the version monova reads from the
# commit subjects. The second preflight catches files that check reformatted or regenerated.
release: release-preflight check
	$(MAKE) release-preflight
	grm release $(REPO) -f $(PRG) -t "v$$(monova)"

clean:
	rm -rf bin

standards:
	curl -sL https://raw.githubusercontent.com/jsnjack/standards/master/AGENTS.universal.md -o AGENTS.universal.md
	curl -sL https://raw.githubusercontent.com/jsnjack/standards/master/headless-gui.sh -o scripts/headless-gui.sh

need-sdk:
	@if [ ! -x "$(MONKEYC)" ]; then \
	  echo "Connect IQ SDK 8.4.0 not found under ~/.Garmin/ConnectIQ/Sdks. Download it as docs/setup.md describes,"; \
	  echo "or set SDK=/path/to/connectiq-sdk"; \
	  exit 1; \
	fi
	@if [ ! -f "$(HOME)/.Garmin/ConnectIQ/Devices/$(DEVICE)/compiler.json" ]; then \
	  echo "The $(DEVICE) device files are missing from ~/.Garmin/ConnectIQ/Devices. Unpack them from pc-system as docs/setup.md describes."; \
	  exit 1; \
	fi
	@command -v java >/dev/null || { echo "monkeyc needs Java. Install it with: sudo dnf install java-21-openjdk"; exit 1; }

need-key:
	@if [ ! -f $(KEY) ]; then \
	  echo "$(KEY) is missing. Create a signing key with:"; \
	  echo "  openssl genrsa -out $(KEY).pem 4096 && openssl pkcs8 -topk8 -inform PEM -outform DER -in $(KEY).pem -out $(KEY) -nocrypt"; \
	  exit 1; \
	fi

need-python:
	@$(PY) -c 'import numpy, PIL.features, sys; sys.exit(0 if PIL.features.check("raqm") else 1)' 2>/dev/null || { \
	  echo "The asset tools need Python 3 with NumPy and Pillow built with libraqm. Install them with:"; \
	  echo "  sudo dnf install python3-numpy python3-pillow libraqm"; \
	  exit 1; \
	}

need-ruff:
	@command -v ruff >/dev/null || { echo "ruff is not installed. Install it with: sudo dnf install ruff"; exit 1; }

need-podman:
	@command -v podman >/dev/null || { echo "The simulator runs in Podman. Install it with: sudo dnf install podman"; exit 1; }
