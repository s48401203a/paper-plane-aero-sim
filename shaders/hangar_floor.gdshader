shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 wood_a : source_color = vec3(0.62, 0.46, 0.28);
uniform vec3 wood_b : source_color = vec3(0.48, 0.34, 0.20);
uniform vec3 line_col : source_color = vec3(0.94, 0.90, 0.78);

void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float plank = fract(wp.z * 0.55);
	float grain = fract(sin(wp.x * 8.0 + floor(wp.z * 0.55) * 17.0) * 91.2);
	vec3 col = mix(wood_a, wood_b, smoothstep(0.08, 0.12, plank) * (1.0 - smoothstep(0.88, 0.92, plank)));
	col *= 0.88 + grain * 0.18;
	float every10 = abs(fract(wp.x / 10.0 + 0.5) - 0.5);
	float mark = (1.0 - smoothstep(0.025, 0.055, every10)) * step(abs(wp.z), 3.2) * step(0.4, wp.x);
	col = mix(col, line_col, mark * 0.7);
	float center = (1.0 - smoothstep(0.03, 0.07, abs(wp.z))) * step(0.0, wp.x);
	col = mix(col, vec3(0.90, 0.82, 0.55), center * 0.25);
	ALBEDO = col;
	ROUGHNESS = 0.42;
	SPECULAR = 0.18;
}
