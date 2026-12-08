#!/usr/bin/env bash
# Kilometer 2 — two-process LAN debug harness.
#
# Boots qa/lan_probe.gd twice (host + client) as two real OS processes that talk over loopback,
# then tears the client down hard. This is the reproduction of the "changelog says the roundtrip
# was verified, but nobody can re-run it" gap: the ENet SIGSEGV on disconnect, ENet timeouts
# during scene load and the discovery beacon all live in inter-process behaviour that a
# single-engine test cannot reach.
#
# Usage:
#   bash qa/lan_debug.sh                    # ENet (shipping transport)
#   bash qa/lan_debug.sh --mode=ws          # WebSocket/TCP fallback (K2_LAN_TRANSPORT=ws)
#   bash qa/lan_debug.sh --mode=discovery   # beacon handshake only, no gameplay session
#   bash qa/lan_debug.sh --keep-logs        # leave /tmp/k2_lan_* logs in place
#   GODOT_BIN=/path/to/godot bash qa/lan_debug.sh
#
# Each side writes its own engine-error report to reports/lan_probe_<role>.json, so a failure
# says *which* side raised what and at which script line.
set -uo pipefail

GODOT_BIN="${GODOT_BIN:-${GODOT_PATH:-godot}}"
PROJECT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
MODE="enet"
KEEP=0
LAN_PORT="${K2_LAN_PORT:-42424}"
DISC_PORT="${K2_LAN_DISCOVERY_PORT:-42425}"
TARGET="${K2_LAN_TARGET:-127.0.0.1}"
BOOT_WAIT=3

while [ $# -gt 0 ]; do
	case "$1" in
		--mode=*) MODE="${1#*=}"; shift ;;
		--port=*) LAN_PORT="${1#*=}"; shift ;;
		--discovery-port=*) DISC_PORT="${1#*=}"; shift ;;
		--target=*) TARGET="${1#*=}"; shift ;;
		--boot-wait=*) BOOT_WAIT="${1#*=}"; shift ;;
		--keep-logs) KEEP=1; shift ;;
		-h|--help) sed -n '2,20p' "${BASH_SOURCE[0]}"; exit 0 ;;
		*) echo "unknown argument: $1" >&2; exit 2 ;;
	esac
done

command -v "$GODOT_BIN" >/dev/null 2>&1 || { echo "FAIL: Godot not found ('$GODOT_BIN')" >&2; exit 2; }
cd "$PROJECT_DIR" || exit 2
[ -d .godot ] || { echo "FAIL: .godot missing — run: $GODOT_BIN --headless --path . --import" >&2; exit 2; }

LOGDIR="$(mktemp -d /tmp/k2_lan_XXXXXX)"
HOST_LOG="$LOGDIR/host.log"
CLIENT_LOG="$LOGDIR/client.log"
TRANSPORT_ENV=""
[ "$MODE" = "ws" ] && TRANSPORT_ENV="K2_LAN_TRANSPORT=ws"

echo "Godot      : $("$GODOT_BIN" --version 2>/dev/null | tail -1)"
echo "mode       : $MODE   game port: $LAN_PORT   discovery port: $DISC_PORT   target: $TARGET"
echo "logs       : $LOGDIR"
echo

run_side() { # role label log expected_mode
	local role="$1" label="$2" log="$3" mode="$4"
	env $TRANSPORT_ENV \
		K2_LAN_ROLE="$role" K2_LAN_LABEL="$label" K2_LAN_PORT="$LAN_PORT" \
		K2_LAN_DISCOVERY_PORT="$DISC_PORT" K2_LAN_TARGET="$TARGET" K2_LAN_MODE="$mode" \
		timeout 90 "$GODOT_BIN" --headless --path . --script res://qa/lan_probe.gd >"$log" 2>&1
	echo $?
}

if [ "$MODE" = "discovery" ]; then
	# A listener-only process needs a host that answers beacons.
	( run_side beacon-host "discovery-host" "$HOST_LOG" "" >"$LOGDIR/host.code" ) &
	HOST_PID=$!
	sleep "$BOOT_WAIT"
	CLIENT_CODE=$( run_side client "discovery-client" "$CLIENT_LOG" "discovery" )
	wait $HOST_PID 2>/dev/null
	HOST_CODE=$(cat "$LOGDIR/host.code" 2>/dev/null || echo 99)
else
	( run_side host "host" "$HOST_LOG" "" >"$LOGDIR/host.code" ) &
	HOST_PID=$!
	sleep "$BOOT_WAIT"                       # let the host bind before the client dials
	CLIENT_CODE=$( run_side client "client" "$CLIENT_LOG" "" )
	wait $HOST_PID 2>/dev/null
	HOST_CODE=$(cat "$LOGDIR/host.code" 2>/dev/null || echo 99)
fi

print_side() { # label log code
	echo "── $1 (exit $3) ─────────────────────────────────────────────"
	grep -E '\[PASS\]|\[FAIL\]|=== |   E ' "$2" | sed 's/^/  /'
	# The failure that matters most in a networking harness is often silent in stdout: point at
	# the first engine error even when the assertions were all green.
	if ! grep -q '\[FAIL\]' "$2" && [ "$3" -ne 0 ]; then
		echo "  (no [FAIL] line, but the process exited $3 — full log: $2)"
	fi
	echo
}

print_side "HOST"   "$HOST_LOG"   "$HOST_CODE"
print_side "CLIENT" "$CLIENT_LOG" "$CLIENT_CODE"

STATUS=0
[ "$HOST_CODE" -ne 0 ] && STATUS=1
[ "$CLIENT_CODE" -ne 0 ] && STATUS=1

if [ "$KEEP" = "0" ] && [ "$STATUS" -eq 0 ]; then
	rm -rf "$LOGDIR"
else
	echo "logs kept in $LOGDIR"
fi

if [ "$STATUS" -eq 0 ]; then
	echo "RESULT: LAN roundtrip green ($MODE)"
else
	echo "RESULT: LAN roundtrip FAILED ($MODE) — inspect the side that is red above."
fi
exit "$STATUS"
