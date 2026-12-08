#!/usr/bin/env bash
# Real two-process LanSession → LoadingScene → LanGame integration over loopback.
# Each peer gets a separate temporary user profile. Tests different vehicle
# choices, customization, movement, a malformed RPC, and disconnect to lobby.
# Usage: GODOT_BIN=/path/to/godot bash qa/lan_game_e2e.sh [--mode=enet|--mode=ws] [--keep-logs]
set -uo pipefail
GODOT_BIN="${GODOT_BIN:-${GODOT_PATH:-godot}}"
PROJECT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
MODE=enet
KEEP=0
for arg in "$@"; do
	case "$arg" in
		--mode=enet) MODE=enet ;;
		--mode=ws) MODE=ws ;;
		--keep-logs) KEEP=1 ;;
		*) echo "Unknown option: $arg" >&2; exit 2 ;;
	esac
done
command -v "$GODOT_BIN" >/dev/null 2>&1 || { echo "Godot not found: $GODOT_BIN" >&2; exit 2; }
cd "$PROJECT_DIR" || exit 2
[ -d .godot ] || { echo "Import the project first" >&2; exit 2; }
LOGDIR="$(mktemp -d /tmp/k2_lan_game_XXXXXX)"
mkdir -p "$LOGDIR/host-data" "$LOGDIR/client-data"
HOST_PID=""
cleanup() {
	if [ -n "$HOST_PID" ]; then kill "$HOST_PID" 2>/dev/null || true; fi
	if [ "$KEEP" = 0 ] && [ "${STATUS:-1}" = 0 ]; then rm -rf "$LOGDIR"; else echo "Logs: $LOGDIR"; fi
}
trap cleanup EXIT
run_side() {
	local role="$1"
	env XDG_DATA_HOME="$LOGDIR/$role-data" K2_E2E_ROLE="$role" \
		K2_LAN_TRANSPORT="$( [ "$MODE" = ws ] && printf ws || printf enet )" \
		timeout --kill-after=5s 90 "$GODOT_BIN" --headless --path . \
		--script res://qa/lan_game_e2e.gd >"$LOGDIR/$role.log" 2>&1
}
echo "LAN game integration: Godot $("$GODOT_BIN" --version), transport $MODE, loopback"
( run_side host ) &
HOST_PID=$!
sleep 2
run_side client
CLIENT_CODE=$?
wait "$HOST_PID"
HOST_CODE=$?
HOST_PID=""
STATUS=0
for role in host client; do
	code=$HOST_CODE; [ "$role" = client ] && code=$CLIENT_CODE
	echo "--- $role (exit $code) ---"
	grep -E '\[PASS\]|\[FAIL\]|^=== LAN GAME|^SCRIPT ERROR|^ERROR: ' "$LOGDIR/$role.log" || true
	unexpected="$(grep -E '^SCRIPT ERROR|^ERROR: ' "$LOGDIR/$role.log" | grep -vE 'ObjectDB instances were leaked|resources still in use at exit' || true)"
	if [ "$code" -ne 0 ] || [ -n "$unexpected" ] || ! grep -q '^=== LAN GAME E2E' "$LOGDIR/$role.log"; then STATUS=1; fi
done
if [ "$STATUS" -eq 0 ]; then echo "RESULT: LAN game integration green ($MODE)"; else echo "RESULT: LAN game integration FAILED ($MODE)"; fi
exit "$STATUS"
