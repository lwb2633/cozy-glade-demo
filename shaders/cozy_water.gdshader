shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

uniform vec3 shallow_color : source_color = vec3(0.36, 0.72, 0.66);
uniform vec3 deep_color : source_color = vec3(0.13, 0.34, 0.45);
uniform vec3 sky_reflect_color : source_color = vec3(0.95, 0.74, 0.56);
uniform vec3 sun_color : source_color = vec3(1.0, 0.94, 0.78);
uniform vec3 sun_direction = vec3(0.65, 0.36, -0.45);

varying float v_depth;
varying vec3 v_world_pos;

void vertex() {
	v_depth = COLOR.r;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float shore_damp = smoothstep(0.0, 0.35, v_depth);
	float w1 = sin(wp.x * 1.7 + TIME * 1.55) * 0.022;
	float w2 = cos(wp.z * 2.0 - TIME * 1.25) * 0.018;
	VERTEX.y += (w1 + w2) * shore_damp;

	// Analytical wave normal for smooth mobile reflections
	float dx = cos(wp.x * 1.7 + TIME * 1.55) * 1.7 * 0.022 * shore_damp;
	float dz = -sin(wp.z * 2.0 - TIME * 1.25) * 2.0 * 0.018 * shore_damp;
	NORMAL = normalize(vec3(-dx, 1.0, -dz));
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (v_depth < -0.02) {
		discard;
	}

	// Micro-ripples
	vec2 p = v_world_pos.xz;
	float r1 = sin(p.x * 3.6 + TIME * 1.6 + sin(p.y * 2.4)) * 0.5;
	float r2 = cos(p.y * 4.2 - TIME * 1.35 + cos(p.x * 2.7)) * 0.5;
	vec3 world_n = normalize(vec3((r1 - r2) * 0.08, 1.0, (r1 + r2) * 0.08));
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);

	// Depth tint
	float depth_t = smoothstep(0.0, 1.05, v_depth);
	vec3 col = mix(shallow_color, deep_color, depth_t);

	// Fresnel reflection
	float fresnel = pow(1.0 - max(dot(world_n, view_dir), 0.0), 3.0);
	col = mix(col, sky_reflect_color, clamp(fresnel * 0.65, 0.0, 0.72));

	// Sun specular glints
	vec3 half_v = normalize(normalize(sun_direction) + view_dir);
	float spec = pow(max(dot(world_n, half_v), 0.0), 88.0);
	vec3 sparkle = sun_color * spec * 1.2;

	// Animated shoreline foam
	float foam_wave = sin(v_depth * 24.0 - TIME * 2.8 + r1 * 3.2);
	float shore = smoothstep(0.24, 0.02, v_depth);
	float foam = shore * (0.55 + 0.45 * smoothstep(0.2, 0.85, foam_wave));
	col = mix(col, vec3(0.97, 0.98, 0.95), clamp(foam * 0.82, 0.0, 0.88));

	ALBEDO = col;
	EMISSION = sparkle * 0.65;
	ROUGHNESS = 0.14;
	SPECULAR = 0.75;
	ALPHA = smoothstep(-0.01, 0.14, v_depth) * 0.88;
}
