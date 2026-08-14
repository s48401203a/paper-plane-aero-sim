shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_lambert, specular_schlick_ggx, shadows_disabled;

uniform vec4 paper_color : source_color = vec4(0.957, 0.937, 0.875, 1.0);
uniform float roughness_val : hint_range(0.35, 1.0) = 0.62;
uniform float fiber : hint_range(0.0, 0.5) = 0.28;

varying vec3 v_obj;

void vertex() {
	v_obj = VERTEX;
}

void fragment() {
	float n = fract(sin(dot(v_obj.xz * 140.0, vec2(12.9898, 78.233))) * 43758.5453);
	float grain = mix(1.0, 0.84 + n * 0.22, fiber);
	// 中线折脊略暗，纸边略暖
	float spine = smoothstep(0.018, 0.002, abs(v_obj.z));
	vec3 col = paper_color.rgb * COLOR.rgb * grain;
	col = mix(col, col * vec3(0.78, 0.72, 0.62), spine * 0.55);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 2.4);
	col += paper_color.rgb * rim * 0.16;
	ALBEDO = col;
	ROUGHNESS = mix(roughness_val, 0.48, spine);
	SPECULAR = 0.16;
	METALLIC = 0.0;
}
