shader_type spatial;

// 58m × 36m 宏大主战场地面像素着色器（抗闪烁平滑高光版）
// 采样高锐度 Mipmap 像素大构图底图 + RGB 材质遮罩 (R=符文/裂隙微光, G=水渠/裂冰/大理石反光, B=点缀区)
uniform sampler2D floor_albedo : source_color, filter_nearest_mipmap_anisotropic, repeat_disable;
uniform sampler2D floor_mask : filter_linear_mipmap, repeat_disable;
uniform vec4 glow_tint : source_color = vec4(1.0, 0.82, 0.42, 1.0);
uniform float glow_strength : hint_range(0.0, 2.0) = 0.34;
uniform float pulse_speed : hint_range(0.0, 6.0) = 1.4;
uniform float water_shimmer : hint_range(0.0, 1.0) = 0.0;
uniform float boss_intensity : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 base_col = texture(floor_albedo, UV).rgb;
	vec3 m = texture(floor_mask, UV).rgb;

	float em_mask = m.r;
	float spec_mask = m.g;

	// 平滑无闪烁流动微光波纹（彻底消除离散 step() 移动闪点）
	float shimmer = 0.0;
	if (water_shimmer > 0.01 && spec_mask > 0.55) {
		float w1 = sin(UV.x * 38.0 + UV.y * 14.0 - TIME * 1.15) * 0.5 + 0.5;
		float w2 = cos(UV.x * 22.0 - UV.y * 31.0 + TIME * 0.85) * 0.5 + 0.5;
		float ribbon = smoothstep(0.58, 0.92, w1 * w2);
		shimmer = ribbon * 0.075 * water_shimmer * spec_mask;
	}

	float pulse = 0.86 + 0.14 * sin(TIME * pulse_speed + UV.x * 6.0 + UV.y * 4.5);
	float boss_boost = 1.0 + 0.45 * boss_intensity;

	ALBEDO = base_col + glow_tint.rgb * shimmer;
	ROUGHNESS = mix(0.88, 0.34, spec_mask);
	METALLIC = mix(0.04, 0.20, spec_mask * 0.55);
	EMISSION = glow_tint.rgb * (em_mask * glow_strength * pulse * boss_boost + shimmer * 0.32);
}
