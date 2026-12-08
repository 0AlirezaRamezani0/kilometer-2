#!/usr/bin/env bash
# Kilometer 2 — renders the vehicle-rail card art in Blender (front three-quarter, studio).
#
#   bash tools/render_car_cards.sh              # all 6 cars
#   bash tools/render_car_cards.sh pride         # one car
#   K2_SAMPLES=256 bash tools/render_car_cards.sh pride # cleaner, slower
#
# Four steps, each one replaceable:
#   1. Godot exports every car as a single GLB (body + wheels + glass + interior, already
#      assembled by the vehicle's own showcase scene)      → tools/_car_glb/<slug>.glb
#   2. The Godot-specific KHR_node_visibility extension is stripped; Blender 4.3 refuses
#      the whole file otherwise.                            → /tmp/k2cargl/<slug>.glb
#   3. Blender renders 1600x1000 Cycles stills, studio lights, 128 samples
#                                                           → /tmp/k2cards/<slug>.png
#   4. The stills are cropped to the car, downscaled to the 800x500 card and written as
#      lossy WebP (~35 KB each) into assets/ui/vehicle_cards/, then Godot re-imports them.
#
# Needs: godot (GODOT_BIN), blender, xvfb-run, python3 + Pillow.
set -uo pipefail

GODOT_BIN="${GODOT_BIN:-godot}"
CARGL="${K2_CARGL:-/tmp/k2cargl}"
CARDS="${K2_CARDS:-/tmp/k2cards}"
OUT_DIR="assets/ui/vehicle_cards"
SAMPLES="${K2_SAMPLES:-128}"
WANT="${1:-all}"
SLUGS=(pride tara megan pride132 quick samand)

for tool in "$GODOT_BIN" blender xvfb-run python3; do
	command -v "$tool" >/dev/null 2>&1 || { echo "FAIL: $tool not found" >&2; exit 2; }
done

mkdir -p "$CARGL" "$CARDS" "$OUT_DIR"

echo "== 1/4 godot: export assembled cars to glTF"
xvfb-run -a "$GODOT_BIN" --path . --script res://tools/export_car_glb.gd \
	| grep -E "^car |^skip" || true

echo "== 2/4 strip KHR_node_visibility"
for slug in "${SLUGS[@]}"; do
	[ -f "tools/_car_glb/$slug.glb" ] || { echo "  missing tools/_car_glb/$slug.glb"; continue; }
	python3 tools/blender/strip_glb_ext.py "tools/_car_glb/$slug.glb" "$CARGL/$slug.glb" >/dev/null \
		&& echo "  $slug ok"
done

echo "== 3/4 blender: render ($SAMPLES samples, 1600x1000)"
for slug in "${SLUGS[@]}"; do
	if [ "$WANT" != "all" ] && [ "$WANT" != "$slug" ]; then
		continue
	fi
	echo "  rendering $slug …"
	blender --background --python tools/blender/render_car_cards.py -- \
		--glb "$CARGL/$slug.glb" --out "$CARDS/$slug.png" --samples "$SAMPLES" \
		| grep -E "^rendered|Error" || true
done

echo "== 4/4 crop + downscale -> $OUT_DIR (800x500 webp)"
python3 tools/blender/make_card_webp.py "$CARDS" "$OUT_DIR" "$WANT"

echo "== godot: import"
"$GODOT_BIN" --path . --headless --import 2>&1 | grep -ciE "error" | xargs -I{} echo "  errors: {}"
echo "done → $OUT_DIR"
