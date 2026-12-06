shader_type spatial;

// 58m × 36m 宏大主战场地面像素 PBR 着色器（v3.0：像素法线 + 动态云影 + 水冰镜面菲涅尔 + Boss 二阶段共振）
// 采样高锐度 Mipmap 像素大构图底图 + 法线图 + RGB 材质遮罩 (R=符文/裂隙微光, G=水渠/裂冰/大理石/星铜反光, B=点缀区)
uniform sampler2D floor_albedo : source_color, filter_nearest_mipmap_anisotropic, repeat_disable;
uniform sampler2D floor_mask : filter_linear_mipmap, repeat_disable;
uniform sampler2D floor_normal : hint_normal, filter_linear_mipmap, repeat_disable;
uniform float normal_depth : hint_range(0.0, 2.5) = 0.85;

uniform vec4 glow_tint : source_color = vec4(1.0, 0.82, 0.42, 1.0);
uniform vec4 phase2_glow_tint : source_color = vec4(1.0, 0.92, 0.62, 1.0);
uniform float glow_strength : hint_range(0.0, 2.5) = 0.34;
uniform float pulse_speed : hint_range(0.0, 6.0) = 1.4;
uniform float water_shimmer : hint_range(0.0, 1.0) = 0.0;
uniform float cloud_shadow_strength : hint_range(0.0, 0.6) = 0.16;
uniform float wave_tension : hint_range(0.0, 1.0) = 0.0;
uniform float boss_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float boss_phase2 : hint_range(0.0, 1.0) = 0.0;
uniform float mythic_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 mythic_tint : source_color = vec4(1.0, 0.9, 0.6, 1.0);
uniform vec4 reflect_tint : source_color = vec4(0.65, 0.78, 0.95, 1.0);

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.12);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 base_col = texture(floor_albedo, UV).rgb;
	vec3 m = texture(floor_mask, UV).rgb;

	float em_mask = m.r;
	float spec_mask = m.g;
	float acc_mask = m.b;

	// 柔和流动的云影 / 树影 / 极光投影（大幅打破 58x36 平面单调感，且不抢前景对比度）
	float shadow_mult = 1.0;
	if (cloud_shadow_strength > 0.005) {
		vec2 c_uv1 = v_world_pos.xz * 0.068 + vec2(TIME * 0.14, TIME * 0.055);
		vec2 c_uv2 = v_world_pos.xz * 0.135 - vec2(TIME * 0.08, -TIME * 0.045);
		float cloud_n = noise2(c_uv1) * 0.68 + noise2(c_uv2) * 0.32;
		float shade = smoothstep(0.38, 0.76, cloud_n);
		shadow_mult = 1.0 - shade * cloud_shadow_strength * (1.0 + 0.35 * wave_tension);
	}

	// 平滑无闪烁流动微光波纹（水渠 / 镜面冰面 / 圣池反光）
	float shimmer = 0.0;
	float fres_refl = 0.0;
	if (spec_mask > 0.45) {
		float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
		float fres = pow(1.0 - ndv, 2.4);
		fres_refl = fres * smoothstep(0.45, 0.92, spec_mask) * (0.14 + 0.16 * water_shimmer);
		if (water_shimmer > 0.01 && spec_mask > 0.55) {
			float w1 = sin(UV.x * 42.0 + UV.y * 16.0 - TIME * 1.20) * 0.5 + 0.5;
			float w2 = cos(UV.x * 24.0 - UV.y * 34.0 + TIME * 0.88) * 0.5 + 0.5;
			float ribbon = smoothstep(0.56, 0.92, w1 * w2);
			shimmer = ribbon * 0.085 * water_shimmer * spec_mask;
		}
	}

	vec3 active_glow = mix(glow_tint.rgb, phase2_glow_tint.rgb, boss_phase2);
	float pulse_spd = pulse_speed * (1.0 + 0.35 * wave_tension + 0.65 * boss_phase2);
	float pulse = 0.84 + 0.16 * sin(TIME * pulse_spd + UV.x * 6.5 + UV.y * 5.0);
	// Boss 二阶段：地板符文/裂纹能量显著跃升，并沿主轴展开微光潮汐
	float radial_wave = 0.5 + 0.5 * sin(length((UV - vec2(0.5)) * vec2(1.6, 1.0)) * 22.0 - TIME * 3.4);
	float boss_boost = 1.0 + 0.42 * boss_intensity + (0.65 + 0.45 * radial_wave) * boss_phase2 + 0.18 * wave_tension;

	vec3 final_albedo = base_col * shadow_mult + active_glow * shimmer + reflect_tint.rgb * fres_refl;
	ALBEDO = final_albedo;

	// 像素法线贴图（水渠/镜面区轻微平滑法线以保倒影质感）
	NORMAL_MAP = texture(floor_normal, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth * mix(1.0, 0.35, water_shimmer * smoothstep(0.65, 0.95, spec_mask));

	ROUGHNESS = mix(0.88, 0.24, spec_mask);
	METALLIC = mix(0.04, 0.28, spec_mask * (0.55 + 0.25 * (1.0 - acc_mask)));
	SPECULAR = mix(0.38, 0.72, spec_mask);

	vec3 em_out = active_glow * (em_mask * glow_strength * pulse * boss_boost + shimmer * 0.38);
	// 5★ 神话爆发瞬时地面符文共振微辉
	em_out += mythic_tint.rgb * (em_mask * 0.65 + spec_mask * 0.08) * mythic_flash;
	EMISSION = em_out;
}
