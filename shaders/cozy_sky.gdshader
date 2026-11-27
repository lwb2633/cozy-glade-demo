shader_type sky;

uniform vec3 top_color : source_color = vec3(0.22, 0.39, 0.58);
uniform vec3 horizon_color : source_color = vec3(0.96, 0.72, 0.52);
uniform vec3 bottom_color : source_color = vec3(0.84, 0.65, 0.54);
uniform vec3 sun_color : source_color = vec3(1.0, 0.94, 0.78);
uniform vec3 cloud_color : source_color = vec3(1.0, 0.93, 0.84);
uniform float star_intensity : hint_range(0.0, 1.0) = 0.05;
uniform float cloud_opacity : hint_range(0.0, 1.0) = 0.55;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = fract(sin(dot(i, vec2(127.1, 311.7))) * 43758.5453);
	float b = fract(sin(dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7))) * 43758.5453);
	float c = fract(sin(dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	float d = fract(sin(dot(i + vec2(1.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		v += amp * noise2(p);
		p *= 2.05;
		amp *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float h = dir.y;
	vec3 col = mix(horizon_color, top_color, pow(max(h, 0.0), 0.52));
	col = mix(col, bottom_color, smoothstep(0.0, -0.25, h));

	// Sun halo & disc
	vec3 sun_dir = normalize(LIGHT0_DIRECTION);
	float sun_amt = max(dot(dir, sun_dir), 0.0);
	col += sun_color * pow(sun_amt, 10.0) * 0.42;
	col += sun_color * smoothstep(0.9965, 0.9992, sun_amt) * 1.8;

	// Painterly drifting clouds
	if (h > 0.04) {
		vec2 cuv = dir.xz / (h + 0.18) * 1.45 + vec2(TIME * 0.012, -TIME * 0.008);
		float cl = fbm(cuv);
		float mask = smoothstep(0.48, 0.78, cl) * smoothstep(0.04, 0.28, h);
		vec3 lit_cloud = mix(cloud_color * 0.85, sun_color * 1.1, pow(sun_amt, 3.0) * 0.5);
		col = mix(col, lit_cloud, mask * cloud_opacity);
	}

	// Twinkling stars at night
	if (star_intensity > 0.01 && h > 0.06) {
		vec3 grid = floor(dir * 185.0);
		float n = hash3(grid);
		if (n > 0.9942) {
			float twinkle = 0.65 + 0.35 * sin(TIME * 2.6 + n * 95.0);
			col += vec3(0.95, 0.97, 1.0) * star_intensity * twinkle * smoothstep(0.06, 0.35, h);
		}
	}

	COLOR = col;
}
