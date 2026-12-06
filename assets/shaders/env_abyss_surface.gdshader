shader_type spatial;
render_mode unshaded, cull_disabled;

// 万丈深渊底面动态流光着色器 (y = -15m)
// abyss_mode: 0 = 圣光云海, 1 = 忍庭雾谷流水, 2 = 深渊紫焰熔岩暗河, 3 = 极寒冰渊寒雾
uniform int abyss_mode = 0;
uniform float boss_intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec4 base_color : source_color = vec4(0.05, 0.05, 0.09, 1.0);
uniform vec4 mid_color : source_color = vec4(0.14, 0.12, 0.18, 1.0);
uniform vec4 glow_color : source_color = vec4(0.85, 0.65, 0.35, 1.0);
uniform vec2 arena_center_xz = vec2(29.0, 18.0);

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

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise2(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wp = v_world_pos.xz;
	vec2 rel = wp - arena_center_xz;
	float radial = length(rel * vec2(0.011, 0.014));
	float edge_fade = 1.0 - smoothstep(0.65, 1.38, radial);

	vec3 col = base_color.rgb;
	if (abyss_mode == 0) {
		// 翻涌金色云海
		float c1 = fbm(wp * 0.032 + vec2(TIME * 0.12, TIME * 0.04));
		float c2 = fbm(wp * 0.068 - vec2(TIME * 0.08, -TIME * 0.05));
		float billows = smoothstep(0.32, 0.78, c1 * 0.65 + c2 * 0.35);
		col = mix(base_color.rgb, mid_color.rgb, billows);
		col += glow_color.rgb * smoothstep(0.62, 0.90, c1 * c2 * 2.1) * (0.45 + 0.35 * boss_intensity);
	} else if (abyss_mode == 1) {
		// 绯红雾谷流水 + 倒映月光波纹
		float river = fbm(wp * 0.048 + vec2(TIME * 0.16, -TIME * 0.24));
		float ripple = sin(wp.x * 0.42 + wp.y * 0.28 + river * 5.0 - TIME * 1.4) * 0.5 + 0.5;
		float mist = fbm(wp * 0.025 + vec2(-TIME * 0.06, TIME * 0.03));
		col = mix(base_color.rgb, mid_color.rgb, mist * 0.75 + river * 0.25);
		col += glow_color.rgb * smoothstep(0.68, 0.94, ripple * river * 1.35) * (0.38 + 0.38 * boss_intensity);
	} else if (abyss_mode == 2) {
		// 深渊奔流紫焰暗河与炽热裂脉
		vec2 flow_uv = wp * 0.045 + vec2(TIME * 0.08, TIME * 0.22);
		float n1 = fbm(flow_uv);
		float n2 = fbm(flow_uv * 2.1 - vec2(n1 * 1.6, TIME * 0.15));
		float river_band = abs(sin((wp.x * 0.055 + n1 * 2.2)));
		float lava_vein = (1.0 - smoothstep(0.0, 0.22, river_band)) * smoothstep(0.32, 0.72, n2);
		col = mix(base_color.rgb, mid_color.rgb, n1 * 0.65);
		col += glow_color.rgb * lava_vein * (1.05 + 0.75 * boss_intensity);
	} else {
		// 极寒冰渊深雾 + 冰裂幽蓝微光
		float fog_w = fbm(wp * 0.036 + vec2(-TIME * 0.11, TIME * 0.07));
		float ridge = abs(fbm(wp * 0.075) - 0.5);
		float ice_glow = (1.0 - smoothstep(0.0, 0.07, ridge)) * 0.65;
		col = mix(base_color.rgb, mid_color.rgb, fog_w);
		col += glow_color.rgb * (ice_glow + smoothstep(0.64, 0.9, fog_w) * 0.22) * (0.7 + 0.5 * boss_intensity);
	}

	ALBEDO = mix(base_color.rgb * 0.75, col, edge_fade);
}
