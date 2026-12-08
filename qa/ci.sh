#!/usr/bin/env bash
# Kilometer 2 — CI / pre-release gate.
#
# What it adds over `qa/run_tests.sh`:
#   * per-suite wall-clock timeout, so one hung suite cannot eat the job,
#   * detection of engine errors in the log (not just [FAIL] lines and the exit code),
#   * a machine-readable summary (reports/ci_summary.json) with per-suite timing and counts,
#   * a check-count delta against the previous run (catches a suite that silently stopped
#     running half its checks — the most common way a green suite lies),
#   * the real boot-flow smoke test (qa/smoke_boot.gd) in the same gate.
#
# Usage:
#   GODOT_BIN=/path/to/godot bash qa/ci.sh
#   bash qa/ci.sh -k lan                  # only suites/scripts matching "lan"
#   bash qa/ci.sh --no-smoke --timeout=300
#   bash qa/ci.sh --gates                 # + perf_gate, a 10 s soak and the one-process LAN probe
#   bash qa/ci.sh --json=reports/ci_summary.json
# Exit: 0 all green, 1 failures/hangs, 2 environment problem (no Godot, no .godot cache).
set -uo pipefail

GODOT_BIN="${GODOT_BIN:-${GODOT_PATH:-godot}}"
PROJECT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
FILTER=""
DO_SMOKE=1
SUITE_TIMEOUT=240
JSON_OUT="reports/ci_summary.json"
DO_IMPORT=0
DO_GATES=0

while [ $# -gt 0 ]; do
	case "$1" in
		-k|--filter) FILTER="${2:-}"; shift 2 ;;
		--no-smoke) DO_SMOKE=0; shift ;;
		--smoke) DO_SMOKE=1; shift ;;
		--timeout=*) SUITE_TIMEOUT="${1#*=}"; shift ;;
		--json=*) JSON_OUT="${1#*=}"; shift ;;
		--import) DO_IMPORT=1; shift ;;
		--gates) DO_GATES=1; shift ;;
		-h|--help) sed -n '2,20p' "${BASH_SOURCE[0]}"; exit 0 ;;
		*) echo "unknown argument: $1" >&2; exit 2 ;;
	esac
done

if ! command -v "$GODOT_BIN" >/dev/null 2>&1; then
	echo "FAIL: Godot binary not found ('$GODOT_BIN'). Set GODOT_BIN." >&2
	exit 2
fi

cd "$PROJECT_DIR" || exit 2
GODOT_VER="$("$GODOT_BIN" --version 2>/dev/null | tail -1)"
case "$GODOT_VER" in
	4.7.2.stable.*) ;;
	*) echo "FAIL: this project requires Godot 4.7.2-stable (found '$GODOT_VER')" >&2; exit 2 ;;
esac
echo "Godot : $GODOT_VER"
echo "Suite : timeout ${SUITE_TIMEOUT}s   filter '${FILTER:-<all>}'   smoke=$DO_SMOKE"
echo

LOG_DIR="$(mktemp -d)"
trap 'rm -rf "$LOG_DIR"' EXIT

if [ "$DO_IMPORT" = "1" ] || [ ! -d .godot ]; then
	echo "== import =="
	import_log="$LOG_DIR/import.log"
	"$GODOT_BIN" --headless --path . --import >"$import_log" 2>&1
	import_code=$?
	import_errors="$(grep -E '^ERROR: |^SCRIPT ERROR' "$import_log" || true)"
	if [ "$import_code" -ne 0 ]; then
		echo "FAIL: Godot import exited $import_code" >&2
		tail -20 "$import_log" >&2
		exit 1
	fi
	if [ -n "$import_errors" ]; then
		# On a cold cache Godot can request the custom Estedad font before its
		# import finishes. Only those four exact messages are retryable; every
		# other import error fails immediately, including script parse errors.
		unexpected="$(printf '%s\n' "$import_errors" | grep -vE "^ERROR: (Cannot open file 'res://\.godot/imported/Estedad-Medium\.ttf-[^']+\.fontdata'\.|Failed loading resource: res://\.godot/imported/Estedad-Medium\.ttf-[a-f0-9]+\.fontdata\.|Failed loading resource: res://assets/fonts/Estedad-Medium\.ttf\.|Error loading custom project font 'res://assets/fonts/Estedad-Medium\.ttf')$" || true)"
		if [ -n "$unexpected" ]; then
			echo "FAIL: unexpected import error(s):" >&2
			printf '%s\n' "$unexpected" >&2
			exit 1
		fi
		echo "   cold font-cache messages; verifying a clean second import"
		"$GODOT_BIN" --headless --path . --import >"$LOG_DIR/import_retry.log" 2>&1
		import_code=$?
		import_errors="$(grep -E '^ERROR: |^SCRIPT ERROR' "$LOG_DIR/import_retry.log" || true)"
		if [ "$import_code" -ne 0 ] || [ -n "$import_errors" ]; then
			echo "FAIL: second import exited $import_code or still reported errors" >&2
			printf '%s\n' "$import_errors" >&2
			exit 1
		fi
	fi
	echo "   import verified: exit 0, no remaining errors"
fi

declare -a ROWS=()
TOTAL_PASS=0
TOTAL_FAIL=0
TOTAL_ERR=0
TOTAL_SKIP=0
BAD=0
ENTRYPOINTS=()

# Runs one entrypoint (tests/test_*.gd or qa/*.gd) and appends a result row.
run_one() {
	local path="$1" kind="$2" label
	label="$(basename "$path")"
	local out="$LOG_DIR/$label.log"
	local start end dur code
	start=$(date +%s)
	timeout --kill-after=5s "$SUITE_TIMEOUT" \
		"$GODOT_BIN" --headless --path . --script "res://$path" >"$out" 2>&1
	code=$?
	end=$(date +%s)
	dur=$((end - start))

	# [FAIL-EXPECTED] is the harness self-test marker and must not count as a failure.
	local p f se ee
	p=$(grep -c '\[PASS\]' "$out" || true)
	f=$(grep -c '\[FAIL\]' "$out" || true)
	se=$(grep -c 'SCRIPT ERROR' "$out" || true)
	# Exclude only the documented shutdown artifacts. The toolkit's three
	# deliberate probe errors are excluded ONLY in that toolkit self-test.
	if [ "$path" = "tests/test_qa_toolkit.gd" ]; then
		ee=$(grep -E '^ERROR: ' "$out" | grep -vcE 'ObjectDB instances were leaked|resources still in use at exit|K2_TOOLKIT_(PROBE_ERROR|ATTRIBUTION|REPEAT)([^A-Z_]|$)' || true)
	else
		ee=$(grep -E '^ERROR: ' "$out" | grep -vcE 'ObjectDB instances were leaked|resources still in use at exit' || true)
	fi

	local status="ok"
	if [ "$code" -eq 124 ] || [ "$code" -eq 137 ]; then
		status="TIMEOUT"
	elif [ "$f" -gt 0 ] || [ "$code" -ne 0 ] || [ "$se" -gt 0 ] || [ "$ee" -gt 0 ] || [ "$p" -eq 0 ]; then
		status="FAIL"
	fi
	[ "$status" != "ok" ] && BAD=$((BAD + 1))

	TOTAL_PASS=$((TOTAL_PASS + p))
	TOTAL_FAIL=$((TOTAL_FAIL + f))
	TOTAL_ERR=$((TOTAL_ERR + ee))
	ROWS+=("$(printf '%-40s %-8s %5s %5s %5s %5s %6ss %s' \
		"$label" "$kind" "$p" "$f" "$se" "$ee" "$dur" "$status")")
	ENTRYPOINTS+=("{\"path\":\"$path\",\"kind\":\"$kind\",\"checks\":$p,\"failures\":$f,\"script_errors\":$se,\"engine_errors\":$ee,\"seconds\":$dur,\"status\":\"$status\"}")
	printf '%-40s %-8s %5s %5s %5s %5s %6ss %s\n' "$label" "$kind" "$p" "$f" "$se" "$ee" "$dur" "$status"
	if [ "$status" != "ok" ]; then
		echo "    ---- first failures ($out) ----"
		grep -m5 -E '\[FAIL\]|SCRIPT ERROR|^ERROR: ' "$out" | sed 's/^/    /'
		[ "$p" -eq 0 ] && echo "    no passing checks were reported"
		[ "$code" -ne 0 ] && echo "    process exit: $code"
	fi
}

printf '%-40s %-8s %5s %5s %5s %5s %8s\n' "ENTRYPOINT" "KIND" "PASS" "FAIL" "SERR" "EERR" "TIME"
printf '%s\n' "------------------------------------------------------------------------------------------"
for t in tests/test_*.gd; do
	[ -n "$FILTER" ] && case "$t" in *"$FILTER"*) ;; *) continue ;; esac
	run_one "$t" "suite"
done

# `case` stops at the first match, so each optional entrypoint needs its own test.
if [ "$DO_GATES" = "1" ]; then
	case "${FILTER}" in ""|*perf*) run_one "qa/perf_gate.gd" "gate" ;; *) TOTAL_SKIP=$((TOTAL_SKIP + 1)) ;; esac
	case "${FILTER}" in ""|*soak*) run_one "qa/soak.gd" "soak" ;; *) TOTAL_SKIP=$((TOTAL_SKIP + 1)) ;; esac
	case "${FILTER}" in ""|*lan*)  run_one "qa/lan_probe.gd" "lan" ;; *) TOTAL_SKIP=$((TOTAL_SKIP + 1)) ;; esac
fi

if [ "$DO_SMOKE" = "1" ]; then
	case "${FILTER}" in
		""|*smoke*) run_one "qa/smoke_boot.gd" "smoke" ;;
		*) TOTAL_SKIP=$((TOTAL_SKIP + 1)) ;;
	esac
fi
printf '%s\n' "------------------------------------------------------------------------------------------"
if [ "${#ENTRYPOINTS[@]}" -eq 0 ]; then
	echo "FAIL: no entrypoints matched the selected filter" >&2
	BAD=$((BAD + 1))
fi
printf '%-40s %-8s %5s %5s %5s %5s\n' "TOTAL (${#ENTRYPOINTS[@]} entrypoints)" "" "$TOTAL_PASS" "$TOTAL_FAIL" "" "$TOTAL_ERR"

# ---------------------------------------------------------------------------------------------
# Delta against the previous summary: a suite that suddenly runs fewer checks is a red flag
# even when it reports zero failures (e.g. an early `return` in `_run_suite`).
# ---------------------------------------------------------------------------------------------
PREV_CHECKS=0
if [ -z "$FILTER" ] && [ -f "$JSON_OUT" ]; then
	PREV_CHECKS=$(grep -o '"checks_total": *[0-9]*' "$JSON_OUT" | grep -o '[0-9]*' | head -1)
fi
if [ -n "${PREV_CHECKS:-}" ] && [ "${PREV_CHECKS:-0}" -gt 0 ]; then
	DELTA=$((TOTAL_PASS - PREV_CHECKS))
	printf 'checks vs previous run: %+d (previous %s)\n' "$DELTA" "$PREV_CHECKS"
	if [ "$DELTA" -lt 0 ]; then
		echo "WARN: fewer checks ran than last time — did a suite start returning early?"
	fi
fi

mkdir -p "$(dirname "$JSON_OUT")"
{
	printf '{\n'
	printf '  "godot": "%s",\n' "$GODOT_VER"
	printf '  "generated_at": "%s",\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
	printf '  "checks_total": %d,\n' "$TOTAL_PASS"
	printf '  "failures_total": %d,\n' "$TOTAL_FAIL"
	printf '  "engine_errors_total": %d,\n' "$TOTAL_ERR"
	printf '  "bad_entrypoints": %d,\n' "$BAD"
	join="$(printf '%s,' "${ENTRYPOINTS[@]}" | sed 's/,$//')"
	printf '  "entrypoints": [\n    %s\n  ]\n' "$join"
	printf '}\n'
} >"$JSON_OUT"
echo "summary: $JSON_OUT"

if [ "$BAD" -gt 0 ]; then
	echo "RESULT: FAIL ($BAD entrypoint(s) red)"
	exit 1
fi
echo "RESULT: all green"
exit 0
