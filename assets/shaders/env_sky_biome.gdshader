shader_type sky;

// 四大生态动态程序化天幕着色器
// biome_mode: 0 = 圣光金殿(云海破晓), 1 = 绯红忍庭(血月暮穹), 2 = 暗影深渊(裂隙漩涡), 3 = 极寒冰原(极光星海)
uniform int biome_mode = 0;
uniform float boss_intensity : hint_range(0.0, 1.0) = 0.0;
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
	// 精准匹配 -31.5° 英雄透视俯角 (屏幕上沿仰角约 -10.5° -> dir.y ≈ -0.18)：
	// 将视觉地平线下移至 -0.36，使血月 / 极光 / 裂隙漩涡 / 圣阳稳落于屏幕正上方黄金画框内
	float h_vis = clamp((dir.y + 0.36) / 0.38, 0.0, 1.0);
	vec3 zenith = mix(sky_zenith, sky_zenith * 0.52, boss_intensity);
	vec3 horizon = mix(sky_horizon, mix(sky_horizon, accent_color * 0.45, 0.45), boss_intensity);
	vec3 col = mix(horizon, zenith, pow(h_vis, 0.75));

	float north_mask = smoothstep(-0.20, -0.60, dir.z);
	// north_uv = (0, 0) 精确锚定在正北偏下 -14° (dir.y ≈ -0.24)——正北远景巨构背后的天际黄金点
	vec2 north_uv = vec2(dir.x / max(0.30, -dir.z), (dir.y + 0.23) / max(0.30, -dir.z));

	if (biome_mode != 0) {
		vec2 star_cell = floor(dir.xz / max(0.18, abs(dir.y) + 0.24) * 42.0);
		float s_rnd = hash21(star_cell);
		float star = smoothstep(0.985, 0.999, s_rnd) * smoothstep(0.08, 0.55, h_vis);
		float twinkle = 0.65 + 0.35 * sin(TIME * 2.8 + s_rnd * 40.0);
		col += vec3(0.85, 0.92, 1.0) * star * twinkle * 0.72;
	}

	if (biome_mode == 0) {
		// 圣光金殿：破晓金色云海 + 穿云圣阳辉光
		vec2 cloud_uv = vec2(dir.x * 2.6 + TIME * 0.018, (dir.y + 0.34) * 5.8);
		float clouds = fbm(cloud_uv);
		float cloud_rim = smoothstep(0.40, 0.76, clouds) * (1.0 - smoothstep(0.70, 1.0, h_vis));
		vec2 sun_p = north_uv - vec2(0.0, 0.01);
		float sun_r = length(sun_p);
		float sun_glow = exp(-sun_r * 2.1) * (0.82 + 0.45 * boss_intensity);
		float sun_core = smoothstep(0.14, 0.03, sun_r) * north_mask;
		float rays = pow(max(0.0, cos(atan(sun_p.y, sun_p.x) * 8.0 + TIME * 0.12)), 4.0) * exp(-sun_r * 1.7) * north_mask;
		col += accent_color * (cloud_rim * 0.36 + sun_glow * 0.62 + rays * 0.26);
		col += vec3(1.0, 0.96, 0.84) * sun_core * 0.92;
	} else if (biome_mode == 1) {
		// 绯红忍庭：正北悬空巨型血月 + 飘过云纱 + 绯红暮霭
		vec2 moon_p = north_uv - vec2(0.0, 0.01);
		float moon_r = length(moon_p);
		float moon_disc = smoothstep(0.21, 0.188, moon_r) * north_mask;
		float crater = fbm(moon_p * 12.0 + vec2(3.1, 1.7));
		vec3 moon_col = mix(accent_secondary, vec3(1.0, 0.82, 0.64), 0.32 + 0.36 * crater) * (1.22 + 0.55 * boss_intensity);
		float halo = exp(-moon_r * 2.6) * north_mask * (0.72 + 0.55 * boss_intensity);
		float veil = fbm(vec2(north_uv.x * 3.0 - TIME * 0.045, north_uv.y * 6.0));
		float cloud_veil = smoothstep(0.48, 0.78, veil) * 0.48;
		col += accent_color * halo * 0.78;
		col = mix(col, moon_col, moon_disc * (1.0 - cloud_veil * 0.50));
		float mist = (1.0 - smoothstep(0.0, 0.46, h_vis)) * (0.45 + 0.35 * veil);
		col += accent_color * mist * 0.24;
	} else if (biome_mode == 2) {
		// 暗影深渊：正北高空旋转巨型裂隙漩涡 + 虚空脉动
		vec2 vp = north_uv - vec2(0.0, 0.01);
		float vr = length(vp * vec2(0.78, 1.38));
		float vang = atan(vp.y * 1.38, vp.x * 0.78);
		float spin = TIME * (0.45 + 0.65 * boss_intensity);
		float spiral = fbm(vec2(vang * 2.4 + vr * 6.8 - spin, vr * 4.5));
		float vortex_ring = exp(-abs(vr - 0.20) * 7.5) * (0.68 + 0.62 * spiral) * north_mask;
		float vortex_eye = smoothstep(0.12, 0.02, vr) * north_mask;
		float outer_swirl = exp(-vr * 1.65) * spiral * north_mask;
		float pulse = 0.88 + 0.14 * sin(TIME * 3.6) + 0.38 * boss_intensity;
		col += accent_color * (outer_swirl * 0.70 + vortex_ring * 1.25) * pulse;
		col += accent_secondary * vortex_ring * 0.48 * pulse;
		col = mix(col, vec3(0.03, 0.01, 0.06), vortex_eye * 0.88);
	} else {
		// 极寒冰原：多层起伏流动的翠蓝/靛紫极光帘幕
		float ax = dir.x * 3.4;
		float wave1 = sin(ax * 2.2 + TIME * 0.42) * 0.055 + sin(ax * 4.8 - TIME * 0.31) * 0.025;
		float wave2 = cos(ax * 2.9 - TIME * 0.36 + 1.4) * 0.06 + sin(ax * 5.4 + TIME * 0.28) * 0.022;
		float band1 = exp(-abs((dir.y + 0.25) - wave1) * 16.0) * (0.58 + 0.42 * fbm(vec2(ax * 2.5 + TIME * 0.15, 2.0)));
		float band2 = exp(-abs((dir.y + 0.18) - wave2) * 14.0) * (0.52 + 0.48 * fbm(vec2(ax * 3.1 - TIME * 0.18, 6.0)));
		float curtain_stripes = 0.65 + 0.35 * sin(ax * 28.0 + TIME * 1.1);
		float aur_gain = (0.95 + 0.68 * boss_intensity) * north_mask;
		col += accent_color * band1 * curtain_stripes * 1.05 * aur_gain;
		col += accent_secondary * band2 * curtain_stripes * 0.78 * aur_gain;
	}

	COLOR = col;
}
