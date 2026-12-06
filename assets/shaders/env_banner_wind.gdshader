shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

// 像素风风动巨幅战旗着色器 (顶端锚定，下摆随风起伏)
uniform sampler2D banner_tex : source_color, filter_nearest, repeat_disable;
uniform float wind_strength : hint_range(0.0, 1.2) = 0.26;
uniform float wind_speed : hint_range(0.0, 8.0) = 2.6;
uniform float phase_offset = 0.0;
uniform float emissive_boost : hint_range(0.0, 1.5) = 0.14;

void vertex() {
	// UV.y = 0 为旗杆顶端，UV.y = 1 为旗帜下摆
	float sway_weight = pow(clamp(UV.y, 0.0, 1.0), 1.35);
	float wave = sin(TIME * wind_speed + UV.y * 5.2 + UV.x * 2.0 + phase_offset);
	float gust = cos(TIME * wind_speed * 0.63 + UV.y * 2.8 + phase_offset * 1.7) * 0.38;
	VERTEX.z += (wave + gust) * wind_strength * sway_weight;
	VERTEX.x += sin(TIME * wind_speed * 0.85 + phase_offset) * wind_strength * 0.22 * sway_weight;
}

void fragment() {
	vec4 tex = texture(banner_tex, UV);
	ALBEDO = tex.rgb;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = 0.35;
	ROUGHNESS = 0.85;
	EMISSION = tex.rgb * emissive_boost;
}
