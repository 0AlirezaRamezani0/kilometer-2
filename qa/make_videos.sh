#!/usr/bin/env bash
# Kilometer 2 — renders the review clips of the 2026-12-01 changes.
#
#   bash qa/make_videos.sh              # all three clips
#   bash qa/make_videos.sh rail         # one clip: rail | map | colliders
#
# Needs a display for rendering (Xvfb is fine) and ffmpeg for encoding:
#   sudo apt-get install -y xvfb ffmpeg
#
# Frames go to /tmp (never into the repo); the mp4s land in reports/videos/.
set -uo pipefail

GODOT_BIN="${GODOT_BIN:-godot}"
FRAMES="${K2_FRAMES:-/tmp/k2frames}"
OUT="reports/videos"
WANT="${1:-all}"

command -v "$GODOT_BIN" >/dev/null 2>&1 || { echo "FAIL: godot not found (set GODOT_BIN)" >&2; exit 2; }
command -v ffmpeg >/dev/null 2>&1 || { echo "FAIL: ffmpeg not found" >&2; exit 2; }
command -v xvfb-run >/dev/null 2>&1 || { echo "FAIL: xvfb-run not found" >&2; exit 2; }

mkdir -p "$OUT"

render() {
	local clip="$1"
	echo "== rendering $clip"
	xvfb-run -a "$GODOT_BIN" --path . --script res://qa/capture_videos.gd -- "--clip=$clip" \
		| grep -E "frames written|SCRIPT ERROR" || true
}

encode() { # encode <name> <fps> <frames dir>
	ffmpeg -y -loglevel error -framerate "$2" -i "$FRAMES/$3/%05d.png" \
		-c:v libx264 -pix_fmt yuv420p -crf 23 -movflags +faststart "$OUT/$1"
	local size
	size=$(du -h "$OUT/$1" | cut -f1)
	echo "   $OUT/$1  ($size)"
}

if [ "$WANT" = "all" ] || [ "$WANT" = "rail" ]; then
	render rail && encode 01_garage_rail.mp4 20 rail
fi
if [ "$WANT" = "all" ] || [ "$WANT" = "map" ]; then
	render map && encode 02_map.mp4 30 map
fi
if [ "$WANT" = "all" ] || [ "$WANT" = "colliders" ]; then
	render colliders
	# Legacy plan on the left, art-derived plan on the right, same camera move.
	ffmpeg -y -loglevel error -framerate 24 -i "$FRAMES/colliders_v1/%05d.png" \
		-framerate 24 -i "$FRAMES/colliders_v2/%05d.png" \
		-filter_complex "[0:v]scale=800:450,pad=806:450:0:0:black[a];[1:v]scale=800:450[b];[a][b]hstack=inputs=2[v]" \
		-map "[v]" -c:v libx264 -pix_fmt yuv420p -crf 23 -movflags +faststart \
		"$OUT/03_colliders_v1_vs_v2.mp4"
	echo "   $OUT/03_colliders_v1_vs_v2.mp4  ($(du -h "$OUT/03_colliders_v1_vs_v2.mp4" | cut -f1))"
fi

echo "done → $OUT"
