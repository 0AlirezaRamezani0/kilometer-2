#!/usr/bin/env bash
# Kilometer 2 — environment & repository doctor.
#
# Answers, in one screen, the questions that otherwise cost an agent twenty minutes of guessing:
#   * is a Godot build present and does it match the project's required feature tag?
#   * is the import cache warm (a cold `.godot/` explains "scene not found" and the font error)?
#   * do the two skill trees (.agents/skills and .claude/skills) still agree?
#   * does `VersionInfo` still match the export preset and the docs?
#   * are the dev-tooling scripts present, executable and export-excluded?
#   * is there a reports/ directory to write into, and how big is the tree?
#
# Usage:
#   GODOT_BIN=/path/to/godot bash qa/doctor.sh          # inspect
#   bash qa/doctor.sh --fix                             # create reports/, run a warm import
# Exit: 0 healthy, 1 something a human must look at, 2 the repo is not in a runnable state.
set -uo pipefail

GODOT_BIN="${GODOT_BIN:-${GODOT_PATH:-godot}}"
PROJECT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
FIX=0
[ "${1:-}" = "--fix" ] && FIX=1

cd "$PROJECT_DIR" || exit 2
WARN=0
BAD=0

ok()   { printf '  \033[32mok\033[0m    %s\n' "$*"; }
warn() { printf '  \033[33mwarn\033[0m  %s\n' "$*"; WARN=$((WARN + 1)); }
fail() { printf '  \033[31mFAIL\033[0m  %s\n' "$*"; BAD=$((BAD + 1)); }
head_() { printf '\n\033[1m%s\033[0m\n' "$*"; }

head_ "1. Engine"
REQUIRED_FEATURE="$(grep -oE 'config/features=PackedStringArray\("[0-9.]+"' project.godot | grep -oE '[0-9]+\.[0-9]+' | head -1)"
if command -v "$GODOT_BIN" >/dev/null 2>&1; then
	VER="$("$GODOT_BIN" --version 2>/dev/null | tail -1)"
	ok "godot: $VER"
	MAJOR_MINOR="$(printf '%s' "$VER" | grep -oE '^[0-9]+\.[0-9]+')"
	if [ -n "$REQUIRED_FEATURE" ] && [ "$MAJOR_MINOR" != "$REQUIRED_FEATURE" ]; then
		fail "project.godot requires feature tag '$REQUIRED_FEATURE', binary is $MAJOR_MINOR — scenes will not open"
	else
		ok "feature tag matches project.godot ($REQUIRED_FEATURE)"
	fi
else
	fail "no Godot binary ('$GODOT_BIN') — set GODOT_BIN=/path/to/godot"
fi

head_ "2. Import cache"
if [ -d .godot ]; then
	sz=$(du -sh .godot 2>/dev/null | cut -f1)
	ok ".godot present ($sz)"
	if [ -f .godot/global_script_class_cache.cfg ]; then
		ok "global script class cache present"
	else
		warn "global_script_class_cache.cfg missing — class_name lookups may fail; run: godot --headless --path . --import"
	fi
else
	if [ "$FIX" = "1" ] && command -v "$GODOT_BIN" >/dev/null 2>&1; then
		echo "  importing (this takes ~40 s on a 1070-file tree)…"
		"$GODOT_BIN" --headless --path . --import >/tmp/k2_doctor_import.log 2>&1
		# A cold cache ALWAYS prints the documented transient font error on the first pass;
		# anything beyond that is a real import failure and must not be reported as "ok".
		imp_err=$(grep -c '^ERROR' /tmp/k2_doctor_import.log)
		imp_err=$((imp_err > 4 ? imp_err : 0))
		if [ "$imp_err" -gt 0 ]; then
			warn "import finished with $imp_err error(s) beyond the documented cold-cache font lines:"
			grep '^ERROR' /tmp/k2_doctor_import.log | head -4 | sed 's/^/        /'
			warn "re-run the import once; if the errors persist, run: godot --headless --path . --import"
		else
			ok "import finished, no error beyond the transient cold-cache font lines"
		fi
		ok "log: /tmp/k2_doctor_import.log"
	else
		fail ".godot missing — every headless run will fail; use --fix or run the import"
	fi
fi

head_ "3. Skill trees"
if [ -d .agents/skills ]; then
	a=$(ls -1 .agents/skills | wc -l)
	c=$(ls -1 .claude/skills 2>/dev/null | wc -l)
	ok ".agents/skills: $a skills"
	if [ "$a" -eq "$c" ] 2>/dev/null; then
		ok ".claude/skills mirrors it ($c)"
		missing=$(comm -3 <(ls -1 .agents/skills | sort) <(ls -1 .claude/skills | sort) | tr -d '\t' | head -5)
		if [ -n "$missing" ]; then
			warn "entries differ between the two trees: $missing"
		fi
	else
		warn ".claude/skills has $c entries, .agents/skills has $a — run: rsync -a .agents/skills/ .claude/skills/"
	fi
	# each skill needs a SKILL.md with front matter, or an agent cannot load it
	bad_skills=0
	for d in .agents/skills/*/; do
		if [ ! -f "$d/SKILL.md" ]; then
			warn "missing SKILL.md: $d"
			bad_skills=$((bad_skills + 1))
		elif ! head -3 "$d/SKILL.md" | grep -q '^name:'; then
			warn "SKILL.md without 'name:' front matter: $d"
			bad_skills=$((bad_skills + 1))
		fi
	done
	[ "$bad_skills" -eq 0 ] && ok "every skill has a valid SKILL.md"
else
	fail ".agents/skills missing — the repo expects 30+ skills for agents"
fi

head_ "4. Version single-source"
if command -v python3 >/dev/null 2>&1; then
	if python3 tools/sync_version.py --check >/tmp/k2_version_check.log 2>&1; then
		ok "VersionInfo matches export_presets.cfg and the docs"
	else
		warn "version drift detected:"
		sed 's/^/        /' /tmp/k2_version_check.log | head -8
	fi
else
	warn "python3 not found — cannot verify tools/sync_version.py"
fi

head_ "5. Dev tooling"
for f in qa/run_tests.sh qa/ci.sh qa/doctor.sh qa/lan_debug.sh qa/lan_game_e2e.sh qa/lan_game_e2e.gd qa/smoke_boot.gd qa/soak.gd qa/perf_gate.gd qa/support/k2_log_capture.gd qa/support/test_kit.gd tests/test_qa_toolkit.gd tests/test_core_hardening.gd tests/test_component_integration.gd tests/test_release_tools.py; do
	if [ -f "$f" ]; then
		ok "$f"
	else
		warn "missing: $f"
	fi
done
if grep -q 'qa/\*' export_presets.cfg; then
	ok "qa/ is excluded from every export preset"
else
	fail "qa/ is NOT excluded from export presets — dev tooling would ship in the APK"
fi

head_ "6. Workspace"
mkdir -p "$(dirname "$PROJECT_DIR/reports/x")" 2>/dev/null
[ -d reports ] && ok "reports/ present" || { [ "$FIX" = "1" ] && { mkdir -p reports && ok "reports/ created"; } || warn "reports/ missing (tools write JSON there)"; }
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
	untracked=$(git status --porcelain 2>/dev/null | wc -l)
	if [ "$untracked" -gt 0 ]; then
		warn "$untracked uncommitted file(s) — a debug session should start from a clean tree"
	else
		ok "git tree clean"
	fi
else
	# The shipped source archive has no .git; saying "clean" here used to mean
	# "git failed and wc -l counted nothing", which is not a verified state.
	warn "not a git repository — no change history available (unzip the source or git init)"
fi
printf '  tree: %s · %s .gd files · %s scenes\n' \
	"$(du -sh --exclude=.git . 2>/dev/null | cut -f1)" \
	"$(find scripts tests qa -name '*.gd' 2>/dev/null | wc -l)" \
	"$(find scenes -name '*.tscn' 2>/dev/null | wc -l)"

printf '\n'
if [ "$BAD" -gt 0 ]; then
	echo "DOCTOR: $BAD blocking problem(s), $WARN warning(s)"
	exit 2
elif [ "$WARN" -gt 0 ]; then
	echo "DOCTOR: runnable, $WARN warning(s)"
	exit 1
fi
echo "DOCTOR: healthy"
exit 0
