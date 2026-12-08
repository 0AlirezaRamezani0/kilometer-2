shader_type canvas_item;

// Kilometer 2 — edge dissolve overlay.
//
// Drawn on top of the carousel strip, in the *panel colour*, so a card that reaches the edge
// dissolves into the panel instead of being cut by the clip rectangle. Because the overlay is
// opaque at the outermost pixel and transparent inward, cards can never pop out of existence:
// there is no per-card alpha to jump to zero.
//
//   UV.x == 0  -> outer edge (100% panel colour)
//   UV.x == 1  -> inner edge (0% panel colour)

uniform vec4 edge_color : source_color = vec4(0.09, 0.10, 0.12, 1.0);
// Mirror the gradient for the right-hand overlay.
uniform bool flip = false;
uniform float strength : hint_range(0.0, 1.0) = 1.0;
// Higher = the panel colour holds further in before the card shows through.
uniform float curve : hint_range(0.5, 4.0) = 1.45;

void fragment() {
	float t = clamp(UV.x, 0.0, 1.0);
	if (flip) {
		t = 1.0 - t;
	}
	float a = pow(1.0 - t, curve) * strength;
	COLOR = vec4(edge_color.rgb, edge_color.a * a);
}
