shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float aspect_ratio = 1.7778;

// 最多同时驱动 4 组屏幕空间径向热浪冲击波或黑洞引力透镜
// wave_centers[i] = vec4(uv_x, uv_y, current_radius, thickness)
// wave_params[i]  = vec4(refract_strength, chroma_split, active_flag, is_lensing)
uniform vec4 wave_centers[4];
uniform vec4 wave_params[4];

// MythicDirector 神话大招压暗聚光参数
uniform float mythic_dim : hint_range(0.0, 0.85) = 0.0;
uniform vec2 spotlight_uv = vec2(0.5, 0.5);
uniform float spotlight_radius : hint_range(0.08, 0.8) = 0.28;
uniform vec4 mythic_tint : source_color = vec4(0.04, 0.03, 0.08, 1.0);

// 5★ 神话爆发与 Boss 击杀瞬态像素冲击帧 (Impact Frame, 2~3 帧高反差黑白/反色速度线)
uniform float impact_flash : hint_range(0.0, 1.0) = 0.0;
uniform float impact_phase : hint_range(0.0, 1.0) = 0.0;
uniform vec2 impact_uv = vec2(0.5, 0.5);
uniform vec4 impact_accent : source_color = vec4(1.0, 0.90, 0.45, 1.0);

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 total_disp = vec2(0.0);
	float max_chroma = 0.0;

	for (int i = 0; i < 4; i++) {
		if (wave_params[i].z < 0.5) {
			continue;
		}
		vec2 center = wave_centers[i].xy;
		float rad = wave_centers[i].z;
		float thick = max(0.008, wave_centers[i].w);
		float strength = wave_params[i].x;
		float chroma = wave_params[i].y;
		bool is_lens = wave_params[i].w > 0.5;

		vec2 diff = uv - center;
		vec2 corr = vec2(diff.x * aspect_ratio, diff.y);
		float d = length(corr);
		vec2 dir = d > 0.0001 ? (corr / d) : vec2(0.0, 1.0);
		dir.x /= aspect_ratio;

		if (is_lens) {
			// 黑洞奇点向心引力弯曲
			float pull = (1.0 - smoothstep(0.0, rad, d)) * smoothstep(0.0, rad * 0.22, d);
			total_disp -= dir * pull * strength;
			max_chroma = max(max_chroma, pull * chroma);
		} else {
			// 爆破径向膨胀热浪环
			float band = 1.0 - smoothstep(0.0, thick, abs(d - rad));
			total_disp -= dir * band * strength;
			max_chroma = max(max_chroma, band * chroma);
		}
	}

	vec2 suv = clamp(uv + total_disp, vec2(0.001), vec2(0.999));
	vec3 col;
	if (max_chroma > 0.0002) {
		float r = texture(screen_tex, clamp(suv + vec2(max_chroma, 0.0), vec2(0.001), vec2(0.999))).r;
		float g = texture(screen_tex, suv).g;
		float b = texture(screen_tex, clamp(suv - vec2(max_chroma, 0.0), vec2(0.001), vec2(0.999))).b;
		col = vec3(r, g, b);
	} else {
		col = texture(screen_tex, suv).rgb;
	}

	if (mythic_dim > 0.005) {
		vec2 sdiff = uv - spotlight_uv;
		float sd = length(vec2(sdiff.x * aspect_ratio, sdiff.y));
		float spot_mask = smoothstep(spotlight_radius * 0.45, spotlight_radius * 1.45, sd);
		col = mix(col, col * mythic_tint.rgb * 2.1, spot_mask * mythic_dim);
	}

	if (impact_flash > 0.01) {
		vec2 idiff = uv - impact_uv;
		vec2 icorr = vec2(idiff.x * aspect_ratio, idiff.y);
		float idist = length(icorr);
		float ang = atan(icorr.y, icorr.x);
		// 日系作画级高反差像素冲击帧（锐利墨黑 + 纸白对比，仅焦点与速度线带阵营高光）
		float sector = floor((ang + 3.14159265) * 26.0);
		float h = hash11(sector + floor(impact_phase * 5.0) * 31.0);
		float radial_line = step(0.68, h) * smoothstep(0.18 + 0.18 * h, 0.48 + 0.14 * h, idist);
		float luma = dot(col, vec3(0.299, 0.587, 0.114));
		float hard_bw = smoothstep(0.28, 0.42, luma);
		bool invert_beat = impact_phase > 0.34 && impact_phase < 0.72;
		vec3 ink = vec3(0.03, 0.025, 0.05);
		vec3 paper = vec3(0.98, 0.97, 0.94);
		vec3 comic = invert_beat
			? mix(paper, ink, hard_bw)
			: mix(ink, paper, hard_bw);
		vec3 line_col = invert_beat ? ink : mix(paper, impact_accent.rgb, 0.45);
		comic = mix(comic, line_col, radial_line * 0.85);
		float core_glow = (1.0 - smoothstep(0.0, 0.22, idist)) * 0.65;
		comic = mix(comic, mix(paper, impact_accent.rgb * 1.35, 0.55), core_glow);
		col = mix(col, comic, impact_flash * 0.86);
	}

	COLOR = vec4(col, 1.0);
}
