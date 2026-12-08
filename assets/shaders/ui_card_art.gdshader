// Kilometer 2 — rail card art shader.
//
// The card is one full-bleed picture: the render covers the whole card and the name and the
// spec line are printed *on* it, so the hard band between picture and caption is gone.
//
//   1. cover fit — the 800x500 render is cropped to the card's aspect without distorting the car;
//   2. rounded corner mask — anti-aliased rounded-rect SDF, so the corners stay smooth at every
//      card size (`clip_contents` can only ever cut a rectangle);
//   3. bottom gradient — the lower third dissolves into the card colour so the labels have
//      contrast on any render.
//
// The node is a ColorRect, whose UV is guaranteed to be 0..1 over the full rect, so the shape is
// derived from `UV * rect_size`. There is deliberately no per-card fade here any more: the strip
// dissolves into the slab with one overlay (see `ui_edge_fade.gdshader`), so a card can never
// jump to zero alpha while it crosses the edge.
shader_type canvas_item;
render_mode unshaded;

// The render (an asset from `assets/ui/vehicle_cards/`).
uniform sampler2D art : source_color, filter_linear, repeat_disable;
// Card size in pixels; pushed from `_resize_rail_cards()`.
uniform vec2 rect_size = vec2(240.0, 168.0);
uniform float radius : hint_range(0.0, 48.0) = 18.0;

// Bottom gradient: where it starts (0 = top of the card), how strong it is and what it becomes.
uniform float grad_start : hint_range(0.0, 1.0) = 0.36;
uniform float grad_strength : hint_range(0.0, 1.0) = 0.96;
uniform vec3 grad_color : source_color = vec3(0.031, 0.039, 0.051);

// 0 = full brightness, 1 = idle. Hovered/selected cards lift a little.
uniform float dim : hint_range(0.0, 1.0) = 0.16;
// 1.0 = exact cover. > 1 zooms into the render, < 1 pulls back (clamped, so no bleeding).
uniform float art_zoom = 1.0;
// Nudges the render inside the card, in UV units (+y moves the car up out of the caption).
uniform vec2 art_offset = vec2(0.0, 0.0);


void fragment() {
	vec2 uv = clamp(UV, vec2(0.0), vec2(1.0));
	vec2 px = uv * rect_size;

	// --- rounded rect SDF (anti-aliased, ~1.5 px feather) --------------------------------
	vec2 half_size = rect_size * 0.5;
	vec2 q = abs(px - half_size) - half_size + vec2(radius);
	float sdf = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
	float shape = 1.0 - smoothstep(-1.5, 0.5, sdf);

	// --- cover fit ------------------------------------------------------------------------
	vec2 art_sz = vec2(textureSize(art, 0));
	float card_aspect = rect_size.x / max(rect_size.y, 1.0);
	float art_aspect = art_sz.x / max(art_sz.y, 1.0);
	vec2 fit = vec2(min(1.0, card_aspect / art_aspect), min(1.0, art_aspect / card_aspect));
	vec2 art_uv = clamp((uv - vec2(0.5)) * fit / max(art_zoom, 0.01) + vec2(0.5) + art_offset,
		vec2(0.0), vec2(1.0));
	vec4 tex = texture(art, art_uv);

	// --- the labels sit on this: darken the lower third -----------------------------------
	float g = pow(smoothstep(grad_start, 1.0, uv.y), 0.85);
	vec3 rgb = mix(tex.rgb, grad_color, g * grad_strength);
	rgb *= 1.0 - dim * 0.22;

	COLOR = vec4(rgb, tex.a * shape);
}
