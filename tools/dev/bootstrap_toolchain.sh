#!/usr/bin/env bash
# Kilometer 2 — one-shot dev toolchain bootstrap (Linux / WSL / macOS).
#
# Installs exactly the tools this repo's gates expect, at the versions the
# project was verified against, then proves the environment with qa/doctor.sh.
#
#   bash tools/dev/bootstrap_toolchain.sh              # engine + linters
#   bash tools/dev/bootstrap_toolchain.sh --no-engine  # linters only
#   GODOT_VERSION=4.7.2 bash tools/dev/bootstrap_toolchain.sh
#
# Everything lands in $K2_TOOLS (default ~/.local), never in the repo, so the
# workspace stays snapshot-sized and `git status` stays clean.
set -uo pipefail

GODOT_VERSION="${GODOT_VERSION:-4.7.2}"
K2_TOOLS="${K2_TOOLS:-$HOME/.local}"
BIN="$K2_TOOLS/bin"
OPT="$K2_TOOLS/opt"
WITH_ENGINE=1
[ "${1:-}" = "--no-engine" ] && WITH_ENGINE=0

REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
ok() { printf '  \033[32mok\033[0m    %s\n' "$*"; }
warn() { printf '  \033[33mwarn\033[0m  %s\n' "$*"; }
fail() { printf '  \033[31mFAIL\033[0m  %s\n' "$*"; }
head_() { printf '\n\033[1m%s\033[0m\n' "$*"; }

mkdir -p "$BIN" "$OPT"

head_ "1. Godot $GODOT_VERSION (headless-capable editor build)"
if [ "$WITH_ENGINE" = "1" ]; then
	if command -v godot >/dev/null 2>&1 && \
	   godot --version 2>/dev/null | grep -q "^${GODOT_VERSION}"; then
		ok "godot $(godot --version 2>/dev/null | tail -1) already on PATH"
	else
		ARCH="$(uname -m)"
		case "$ARCH" in
			x86_64|amd64) ASSET="Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip" ;;
			aarch64|arm64) ASSET="Godot_v${GODOT_VERSION}-stable_linux.arm64.zip" ;;
			*) fail "unsupported arch $ARCH — download Godot manually"; exit 1 ;;
		esac
		URL="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable/${ASSET}"
		echo "  fetching $ASSET …"
		curl -fsSL -o "$OPT/godot.zip" "$URL" || { fail "download failed: $URL"; exit 1; }
		# checksum, when the release publishes one
		if curl -fsSL -o "$OPT/godot.zip.sha256" "$URL.sha256" 2>/dev/null; then
			(cd "$OPT" && sha256sum -c <(sed "s|Godot_v[^ ]*|godot.zip|" godot.zip.sha256) >/dev/null 2>&1) \
				&& ok "sha256 verified" || warn "sha256 could not be verified"
		fi
		unzip -oq "$OPT/godot.zip" -d "$OPT" && rm -f "$OPT/godot.zip"
		EXTRACTED="$(find "$OPT" -maxdepth 1 -name "Godot_v${GODOT_VERSION}*" -type f ! -name '*.zip' | head -1)"
		if [ -z "$EXTRACTED" ]; then fail "archive did not contain the binary"; exit 1; fi
		chmod +x "$EXTRACTED"
		ln -sf "$EXTRACTED" "$BIN/godot"
		ok "installed $("$BIN/godot" --version | tail -1) -> $BIN/godot"
	fi
else
	warn "engine install skipped (--no-engine)"
fi

head_ "2. GDScript static analysis — gdtoolkit (gdlint / gdformat / gdparse)"
if python3 -c "import gdtoolkit" 2>/dev/null; then
	ok "gdtoolkit $(python3 -c 'import importlib.metadata as m;print(m.version("gdtoolkit"))' 2>/dev/null) already installed"
else
	pip3 install --quiet --user "gdtoolkit>=4" && ok "gdtoolkit installed" || fail "pip install gdtoolkit failed"
fi
for t in gdlint gdformat gdparse; do
	command -v "$t" >/dev/null 2>&1 && ok "$t" || warn "$t not on PATH (add $(python3 -c 'import site;print(site.USER_BASE)')/bin)"
done

head_ "3. Shell + Python linting"
if command -v shellcheck >/dev/null 2>&1; then
	ok "shellcheck $(shellcheck --version | awk '/version:/{print $2}')"
else
	(apt-get install -y -qq shellcheck >/dev/null 2>&1 || sudo apt-get install -y -qq shellcheck >/dev/null 2>&1) \
		&& ok "shellcheck installed" || warn "install shellcheck manually (apt/brew)"
fi
python3 -c "import pyflakes" 2>/dev/null || pip3 install --quiet --user pyflakes 2>/dev/null
command -v jq >/dev/null 2>&1 && ok "jq" || warn "jq missing (reports/*.json poking)"

head_ "4. Verification"
export GODOT_BIN="${GODOT_BIN:-$BIN/godot}"
if [ -x "$GODOT_BIN" ] || command -v "$GODOT_BIN" >/dev/null 2>&1; then
	(cd "$REPO" && bash qa/doctor.sh --fix | tail -20)
	(cd "$REPO" && python3 tools/audit_project.py | head -6)
	(cd "$REPO" && python3 tools/skills_sync.py check | tail -3)
else
	warn "no Godot binary; skipped qa/doctor.sh"
fi

head_ "Done"
cat <<EOF
  export PATH="$BIN:\$PATH"
  export GODOT_BIN="$BIN/godot"
  cd $REPO
  bash qa/run_tests.sh          # 24 suites
  bash qa/ci.sh --gates         # full gate
EOF
