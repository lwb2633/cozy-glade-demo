shader_type spatial;
render_mode cull_disabled;

uniform sampler2D foliage_tex : source_color, filter_linear_mipmap;
uniform vec3 tint_color : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 backlight_color : source_color = vec3(0.95, 0.88, 0.58);
uniform float wind_amp : hint_range(0.0, 0.25) = 0.07;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = sin(TIME * 1.8 + wp.x * 0.9 + wp.z * 0.7) * wind_amp;
	float flutter = cos(TIME * 3.1 + wp.y * 1.6 + wp.x) * (wind_amp * 0.45);
	VERTEX.x += sway;
	VERTEX.y += flutter;
}

void fragment() {
	vec4 tex = texture(foliage_tex, UV);
	if (tex.a < 0.45) {
		discard;
	}
	ALBEDO = tex.rgb * tint_color;
	ROUGHNESS = 0.82;
	SPECULAR = 0.12;
	BACKLIGHT = backlight_color * 0.34;
}
