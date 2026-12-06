shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// 轻量对象池地面战斗印记着色器（焦痕 / 霜裂 / 圣光炙纹 / 虚空蚀斑）
// 克制透明与自然噪声边缘消融，确保 100% 位于敌方红色预警圈之下且零视觉噪点
uniform sampler2D scar_tex : source_color, filter_nearest_mipmap, repeat_disable;
uniform vec4 scar_tint : source_color = vec4(1.0, 1.0, 1.0, 0.75);
uniform float fade_progress : hint_range(0.0, 1.0) = 0.0;
uniform float dissolve_seed = 0.0;
uniform float glow_amount : hint_range(0.0, 1.5) = 0.28;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.12);
	return fract(p.x * p.y);
}

void fragment() {
	vec4 tex = texture(scar_tex, UV);
	if (tex.a < 0.04) {
		discard;
	}
	vec2 cell = floor(UV * 28.0 + vec2(dissolve_seed * 7.3, dissolve_seed * 13.1));
	float n = hash21(cell);
	float radial = length(UV - vec2(0.5)) * 2.0;
	// 从外缘向中心颗粒状像素消融
	float cut = fade_progress * 1.18 - (1.0 - radial) * 0.22;
	float edge_mask = smoothstep(cut - 0.14, cut + 0.12, n);
	float life_alpha = (1.0 - smoothstep(0.55, 1.0, fade_progress)) * edge_mask;

	// 刚落地前 15% 保留余温微辉，随后沉静为贴地焦痕/霜迹
	float fresh_heat = (1.0 - smoothstep(0.0, 0.28, fade_progress)) * glow_amount;
	vec3 col = tex.rgb * scar_tint.rgb * (0.85 + fresh_heat * 1.35);

	ALBEDO = col;
	ALPHA = clamp(tex.a * scar_tint.a * life_alpha, 0.0, 0.72);
}
