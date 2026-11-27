shader_type spatial;
render_mode cull_disabled;

uniform vec3 tip_sun_tint : source_color = vec3(0.98, 0.86, 0.54);
uniform float wind_strength : hint_range(0.0, 0.6) = 0.18;

varying float v_height;
varying vec3 v_inst_color;

void vertex() {
	v_height = clamp(VERTEX.y / 0.54, 0.0, 1.0);
	v_inst_color = COLOR.rgb;
	vec3 world_origin = MODEL_MATRIX[3].xyz;
	float gust = sin(TIME * 2.0 + world_origin.x * 0.44 + world_origin.z * 0.36) * wind_strength
	           + cos(TIME * 1.25 + world_origin.z * 0.58) * (wind_strength * 0.45);
	float bend = v_height * v_height;
	VERTEX.x += gust * bend;
	VERTEX.z += gust * 0.45 * bend;
	NORMAL = normalize(vec3(-gust * 0.6, 1.0, -gust * 0.3));
}

void fragment() {
	vec3 base = v_inst_color * mix(0.46, 1.15, v_height);
	vec3 sun_tip = tip_sun_tint * pow(v_height, 2.3) * 0.25;
	ALBEDO = base + sun_tip;
	ROUGHNESS = 0.88;
	BACKLIGHT = tip_sun_tint * 0.22 * v_height;
}
