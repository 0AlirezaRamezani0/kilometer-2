shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float threshold : hint_range(0.0, 1.0) = 0.55;
uniform float strength : hint_range(0.0, 1.0) = 0.85;
uniform float desat : hint_range(0.0, 1.0) = 0.30;

void fragment() {
	vec3 c = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	float over = max(0.0, l - threshold);
	if (over > 0.0) {
		float k = strength * over / (1.0 + over * 0.9);
		c *= (1.0 - k);
		float gray = dot(c, vec3(0.2126, 0.7152, 0.0722));
		c = mix(c, vec3(gray), desat * clamp(over * 3.0, 0.0, 1.0));
	}
	COLOR = vec4(c, 1.0);
}
