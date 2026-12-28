shader_type spatial;
render_mode unshaded, cull_disabled;

// Rio open-sea plane. A tiled photo of real water gives the surface its
// ripples; near the waterline it fades into a flat turquoise shallow colour
// (vertex colour: rgb = deep tint, a = shallow weight, 1 at the waterline and
// 0 at SHALLOW_WIDTH_M out). No lights: the sea must keep its own colours.

uniform sampler2D sea_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 shallow_color : source_color = vec3(0.30, 0.66, 0.78);

void fragment() {
	vec3 tex = texture(sea_texture, UV).rgb;
	float shallow = COLOR.a;
	vec3 water = tex * mix(COLOR.rgb, vec3(1.0), shallow);
	ALBEDO = mix(water, shallow_color, shallow * 0.85);
}
