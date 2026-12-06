shader_type sky;

// 五大生态动态程序化天幕着色器（v3.0：新增第 5 生态裂隙穹核 + 全 5 套 Boss 二阶段天象剧变 + 波次末段高压）
// biome_mode: 0 = 圣光金殿(云海破晓/日蚀), 1 = 绯红忍庭(血月暮穹), 2 = 暗影深渊(裂隙漩涡),
//             3 = 极寒冰原(极光星海), 4 = 裂隙穹核(时空星穹奇点)
uniform int biome_mode = 0;
uniform float boss_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float boss_phase2 : hint_range(0.0, 1.0) = 0.0;
uniform float wave_tension : hint_range(0.0, 1.0) = 0.0;
uniform vec3 sky_zenith : source_color = vec3(0.06, 0.07, 0.14);
uniform vec3 sky_horizon : source_color = vec3(0.24, 0.19, 0.14);
uniform vec3 accent_color : source_color = vec3(1.0, 0.82, 0.42);
uniform vec3 accent_secondary : source_color = vec3(0.95, 0.45, 0.35);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise2(p);
		p *= 2.04;
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	// 适配 -28.5° ~ -25.7° 动态英雄透视仰角：让血月/日蚀/极光/星穹奇点精准落于正北巨构背后的天际黄金点
	float h_vis = clamp((dir.y + 0.34) / 0.40, 0.0, 1.0);
	float drama = clamp(boss_intensity * 0.65 + boss_phase2 * 0.85 + wave_tension * 0.25, 0.0, 1.35);
	vec3 zenith = mix(sky_zenith, sky_zenith * 0.40, min(1.0, drama));
	vec3 horizon = mix(sky_horizon, mix(sky_horizon, accent_color * 0.48, 0.52), min(1.0, drama));
	vec3 col = mix(horizon, zenith, pow(h_vis, 0.74));

	float north_mask = smoothstep(-0.18, -0.58, dir.z);
	vec2 north_uv = vec2(dir.x / max(0.30, -dir.z), (dir.y + 0.21) / max(0.30, -dir.z));

	// 星辰层（圣光破晓除外；裂隙穹核星海加倍繁密）
	if (biome_mode != 0 || boss_phase2 > 0.25) {
		float star_scale = (biome_mode == 4) ? 58.0 : 44.0;
		vec2 star_cell = floor(dir.xz / max(0.18, abs(dir.y) + 0.24) * star_scale);
		float s_rnd = hash21(star_cell);
		float s_thresh = (biome_mode == 4) ? 0.972 : 0.984;
		float star = smoothstep(s_thresh, 0.999, s_rnd) * smoothstep(0.06, 0.52, h_vis);
		float twinkle = 0.62 + 0.38 * sin(TIME * (2.6 + 1.8 * boss_phase2) + s_rnd * 45.0);
		float day_fade = (biome_mode == 0) ? boss_phase2 : 1.0;
		col += vec3(0.88, 0.93, 1.0) * star * twinkle * (0.76 * day_fade);
	}

	if (biome_mode == 0) {
		// 圣光金殿：破晓金色云海 + 圣阳；Boss 二阶段演化为「炽金日蚀圣环」
		vec2 cloud_uv = vec2(dir.x * 2.6 + TIME * (0.018 + 0.03 * boss_phase2), (dir.y + 0.32) * 5.6);
		float clouds = fbm(cloud_uv);
		float cloud_rim = smoothstep(0.38, 0.76, clouds) * (1.0 - smoothstep(0.72, 1.0, h_vis));
		vec2 sun_p = north_uv - vec2(0.0, 0.02);
		float sun_r = length(sun_p);
		float sun_glow = exp(-sun_r * 2.0) * (0.85 + 0.45 * boss_intensity + 0.65 * boss_phase2);
		float sun_core = smoothstep(0.145, 0.03, sun_r) * north_mask;
		float eclipse_disc = smoothstep(0.118, 0.095, sun_r) * north_mask * boss_phase2;
		float eclipse_corona = exp(-abs(sun_r - 0.125) * 26.0) * north_mask * boss_phase2 * 1.45;
		float rays = pow(max(0.0, cos(atan(sun_p.y, sun_p.x) * (8.0 + 4.0 * step(0.5, boss_phase2)) + TIME * (0.14 + 0.28 * boss_phase2))), 4.0) * exp(-sun_r * 1.55) * north_mask;

		col = mix(col, col * vec3(0.52, 0.44, 0.46), boss_phase2 * 0.62);
		col += accent_color * (cloud_rim * 0.36 + sun_glow * 0.62 + rays * (0.28 + 0.38 * boss_phase2) + eclipse_corona);
		col += accent_secondary * eclipse_corona * 0.48;
		col += vec3(1.0, 0.96, 0.84) * sun_core * (0.94 * (1.0 - eclipse_disc * 0.88));
		col = mix(col, vec3(0.04, 0.02, 0.05), eclipse_disc * 0.92);
	} else if (biome_mode == 1) {
		// 绯红忍庭：正北巨型血月 + 飘云纱；Boss 二阶段血月膨大 30% 并卷起赤红风暴云
		vec2 moon_p = north_uv - vec2(0.0, 0.02);
		float moon_r = length(moon_p);
		float moon_rad = mix(0.205, 0.275, boss_phase2);
		float moon_disc = smoothstep(moon_rad + 0.014, moon_rad - 0.010, moon_r) * north_mask;
		float crater = fbm(moon_p * 11.0 + vec2(3.1, 1.7));
		vec3 base_moon = mix(accent_secondary, vec3(1.0, 0.80, 0.62), 0.30 + 0.35 * crater);
		vec3 p2_moon = mix(vec3(1.0, 0.14, 0.18), vec3(1.0, 0.56, 0.28), 0.25 + 0.40 * crater);
		vec3 moon_col = mix(base_moon, p2_moon, boss_phase2) * (1.22 + 0.48 * boss_intensity + 0.55 * boss_phase2);
		float halo = exp(-moon_r * mix(2.5, 1.85, boss_phase2)) * north_mask * (0.72 + 0.52 * boss_intensity + 0.65 * boss_phase2);
		float veil = fbm(vec2(north_uv.x * 3.0 - TIME * (0.045 + 0.095 * boss_phase2), north_uv.y * 5.8 + sin(TIME * 0.4) * 0.15));
		float cloud_veil = smoothstep(0.46, 0.78, veil) * (0.48 + 0.28 * boss_phase2);

		col += accent_color * halo * 0.82;
		col = mix(col, moon_col, moon_disc * (1.0 - cloud_veil * 0.44));
		float mist = (1.0 - smoothstep(0.0, 0.52, h_vis)) * (0.45 + 0.38 * veil);
		col += mix(accent_color, vec3(1.0, 0.18, 0.22), boss_phase2) * mist * (0.24 + 0.24 * boss_phase2);
	} else if (biome_mode == 2) {
		// 暗影深渊：旋转裂隙漩涡；Boss 二阶段裂隙撕扩、双旋臂狂卷
		vec2 vp = north_uv - vec2(0.0, 0.02);
		float stretch = mix(1.36, 1.12, boss_phase2);
		float vr = length(vp * vec2(0.76, stretch));
		float vang = atan(vp.y * stretch, vp.x * 0.76);
		float spin = TIME * (0.46 + 0.55 * boss_intensity + 1.10 * boss_phase2);
		float spiral = fbm(vec2(vang * (2.4 + 1.4 * boss_phase2) + vr * 6.8 - spin, vr * 4.5));
		float ring_r = mix(0.20, 0.28, boss_phase2);
		float vortex_ring = exp(-abs(vr - ring_r) * mix(7.5, 5.2, boss_phase2)) * (0.68 + 0.65 * spiral) * north_mask;
		float vortex_eye = smoothstep(ring_r * 0.58, 0.02, vr) * north_mask;
		float outer_swirl = exp(-vr * mix(1.65, 1.25, boss_phase2)) * spiral * north_mask;
		float pulse = 0.88 + 0.14 * sin(TIME * (3.6 + 2.8 * boss_phase2)) + 0.35 * boss_intensity + 0.55 * boss_phase2;

		col += accent_color * (outer_swirl * 0.72 + vortex_ring * 1.28) * pulse;
		col += accent_secondary * vortex_ring * (0.48 + 0.42 * boss_phase2) * pulse;
		col = mix(col, vec3(0.02, 0.005, 0.05), vortex_eye * 0.90);
	} else if (biome_mode == 3) {
		// 极寒冰原：翠蓝/靛紫极光帘幕；Boss 二阶段三幕极光暴走席卷天穹
		float spd = 1.0 + 1.35 * boss_phase2;
		float ax = dir.x * 3.4;
		float wave1 = sin(ax * 2.2 + TIME * 0.42 * spd) * 0.058 + sin(ax * 4.8 - TIME * 0.31 * spd) * 0.026;
		float wave2 = cos(ax * 2.9 - TIME * 0.36 * spd + 1.4) * 0.062 + sin(ax * 5.4 + TIME * 0.28 * spd) * 0.024;
		float wave3 = sin(ax * 3.7 + TIME * 0.58 * spd + 2.6) * 0.052;
		float band1 = exp(-abs((dir.y + 0.24) - wave1) * mix(15.5, 11.0, boss_phase2)) * (0.58 + 0.42 * fbm(vec2(ax * 2.5 + TIME * 0.18 * spd, 2.0)));
		float band2 = exp(-abs((dir.y + 0.16) - wave2) * mix(13.5, 9.5, boss_phase2)) * (0.52 + 0.48 * fbm(vec2(ax * 3.1 - TIME * 0.20 * spd, 6.0)));
		float band3 = exp(-abs((dir.y + 0.08) - wave3) * 10.5) * boss_phase2;
		float curtain_stripes = 0.65 + 0.35 * sin(ax * 28.0 + TIME * (1.1 + 1.6 * boss_phase2));
		float aur_gain = (0.95 + 0.58 * boss_intensity + 0.78 * boss_phase2) * north_mask;

		col += accent_color * (band1 + band3 * 0.75) * curtain_stripes * 1.05 * aur_gain;
		col += accent_secondary * (band2 + band3 * 0.55) * curtain_stripes * 0.80 * aur_gain;
	} else {
		// 裂隙穹核（第 5 生态）：星海星云带 + 黄金星环与双色时空裂隙奇点
		float neb = fbm(vec2(dir.x * 2.4 + TIME * 0.02, dir.y * 4.2 - dir.z * 1.5));
		float neb_band = exp(-abs(dir.y + 0.18 - sin(dir.x * 2.2) * 0.08) * 6.0) * smoothstep(0.32, 0.78, neb);
		col += mix(accent_secondary, accent_color, neb) * neb_band * (0.42 + 0.35 * boss_phase2);

		vec2 sp = north_uv - vec2(0.0, 0.03);
		float sr = length(sp);
		float sang = atan(sp.y, sp.x);
		float rot = TIME * (0.35 + 0.95 * boss_phase2);

		// 双重反向旋转黄金/青蓝星盘光弧
		float arc1 = exp(-abs(sr - 0.24) * 24.0) * (0.55 + 0.45 * cos(sang * 4.0 + rot * 2.0)) * north_mask;
		float arc2 = exp(-abs(sr - 0.16) * 28.0) * (0.55 + 0.45 * sin(sang * 6.0 - rot * 2.8)) * north_mask;
		float tear_glow = exp(-sr * mix(2.8, 1.9, boss_phase2)) * north_mask;
		float eye = smoothstep(mix(0.075, 0.105, boss_phase2), 0.015, sr) * north_mask;
		float flare = pow(max(0.0, cos(sang * 4.0 + rot * 0.5)), 8.0) * exp(-sr * 2.2) * north_mask;

		float p_gain = 1.0 + 0.45 * boss_intensity + 0.85 * boss_phase2;
		col += accent_color * (arc2 * 1.15 + tear_glow * 0.55 + flare * 0.65) * p_gain;
		col += vec3(1.0, 0.84, 0.42) * (arc1 * 1.25 + flare * 0.42) * p_gain;
		col += accent_secondary * tear_glow * (0.45 + 0.45 * boss_phase2);
		col = mix(col, vec3(0.02, 0.015, 0.06), eye * 0.85);
		col += vec3(1.0, 0.96, 0.85) * exp(-abs(sr - mix(0.075, 0.105, boss_phase2)) * 42.0) * north_mask * (0.85 + 0.9 * boss_phase2);
	}

	COLOR = col;
}
