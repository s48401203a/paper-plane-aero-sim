shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 grass_a : source_color = vec3(0.38, 0.58, 0.20);
uniform vec3 grass_b : source_color = vec3(0.50, 0.68, 0.24);
uniform vec3 dry : source_color = vec3(0.70, 0.62, 0.30);
uniform vec3 dirt : source_color = vec3(0.55, 0.42, 0.26);
uniform vec3 sand : source_color = vec3(0.78, 0.70, 0.46);
uniform vec3 line_col : source_color = vec3(0.96, 0.92, 0.78);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	return noise(p) * 0.50 + noise(p * 2.13) * 0.28 + noise(p * 4.27) * 0.15 + noise(p * 8.1) * 0.07;
}

void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float n = fbm(wp.xz * 0.22);
	float blades = fbm(wp.xz * 1.8 + vec2(n * 2.0, 0.0));
	vec3 grass = mix(grass_a, grass_b, blades);
	grass = mix(grass, dry, smoothstep(0.58, 0.86, n) * 0.45);

	float track = 1.0 - smoothstep(2.1, 4.8, abs(wp.z));
	float worn = fbm(wp.xz * 0.55);
	vec3 path = mix(dirt, sand, worn);
	vec3 col = mix(grass, path, track * (0.72 + worn * 0.22));

	float flower = step(0.93, noise(floor(wp.xz * 5.4)));
	flower *= (1.0 - track);
	vec3 bloom = mix(vec3(0.98, 0.84, 0.20), vec3(0.95, 0.42, 0.52), step(0.97, noise(floor(wp.xz * 5.4 + 3.1))));
	col = mix(col, bloom, flower * 0.85);

	float every10 = abs(fract(wp.x / 10.0 + 0.5) - 0.5);
	float mark = 1.0 - smoothstep(0.03, 0.07, every10);
	mark *= step(abs(wp.z), 5.6) * step(wp.x, 320.0) * step(0.4, wp.x);
	col = mix(col, line_col, mark * 0.62);
	float center = 1.0 - smoothstep(0.035, 0.09, abs(wp.z));
	center *= step(0.0, wp.x) * step(wp.x, 320.0);
	col = mix(col, vec3(0.86, 0.74, 0.46), center * 0.28);

	ALBEDO = col;
	ROUGHNESS = mix(0.94, 0.78, track);
	SPECULAR = 0.04;
}
