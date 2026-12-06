shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 primary_color : source_color = vec4(1.45, 1.15, 0.42, 1.0);
uniform vec4 core_color : source_color = vec4(1.95, 1.80, 1.35, 1.0);
uniform float intensity : hint_range(0.0, 3.0) = 0.95;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform bool radial_disc = false;
uniform bool tapered_trail = false;
uniform bool compass_ring = false;

void fragment() {
	if (compass_ring) {
		// 主将脚底极简 360° 指向罗盘圈：超细圆环 + 正前方 (+Z / UV.y->1) 锐利剑芒三角箭头，圈内 100% 透明零遮挡
		vec2 c = UV * 2.0 - vec2(1.0);
		float r = length(c);
		float thin_ring = smoothstep(0.68, 0.715, r) * (1.0 - smoothstep(0.735, 0.77, r));

		// 指向 +Y (对应 PlaneMesh +Z 前方) 的锐利三角剑尖指针
		float in_tip_y = smoothstep(0.71, 0.74, c.y) * (1.0 - smoothstep(0.95, 0.99, c.y));
		float tip_half_w = max(0.005, (0.98 - c.y) * 0.58);
		float arrow_head = in_tip_y * (1.0 - smoothstep(tip_half_w * 0.65, tip_half_w, abs(c.x)));

		float mask = clamp(thin_ring * 0.72 + arrow_head * 1.45, 0.0, 1.0) * (1.0 - dissolve);
		vec3 col = mix(primary_color.rgb, core_color.rgb, clamp(arrow_head, 0.0, 1.0));
		ALBEDO = col * intensity;
		ALPHA = clamp(mask, 0.0, 0.90);
	} else if (radial_disc) {
		// 镂空精雕法阵：仅外环双轨与符文刻线发光，内部通透不遮挡角色与地砖
		vec2 c = UV * 2.0 - vec2(1.0);
		float r = length(c);
		float ang = atan(c.y, c.x);
		float ring_outer = smoothstep(0.90, 0.945, r) * (1.0 - smoothstep(0.955, 0.995, r));
		float ring_inner = smoothstep(0.68, 0.715, r) * (1.0 - smoothstep(0.725, 0.76, r));
		float ticks = step(0.55, sin(ang * 16.0 + TIME * 2.6)) * smoothstep(0.78, 0.81, r) * (1.0 - smoothstep(0.86, 0.89, r));
		float star = step(0.82, cos(ang * 6.0 - TIME * 1.4)) * smoothstep(0.42, 0.68, r) * (1.0 - smoothstep(0.68, 0.72, r)) * 0.55;
		float edge_glow = (1.0 - smoothstep(0.72, 1.0, r)) * 0.04;

		float pat = (ring_outer * 1.15 + ring_inner * 0.75 + ticks * 0.70 + star + edge_glow) * (1.0 - dissolve);
		vec3 col = mix(primary_color.rgb, core_color.rgb, clamp(ring_outer * 0.8 + ticks * 0.4, 0.0, 1.0));
		ALBEDO = col * intensity;
		ALPHA = clamp(pat, 0.0, 0.88);
	} else if (tapered_trail) {
		// 流线型彗星法术弹道尾迹：前端锐亮聚拢，尾部渐窄羽化消散
		float along = UV.y;
		float half_w = mix(0.08, 0.48, pow(along, 0.65));
		float dist_x = abs(UV.x - 0.5);
		float cross = 1.0 - smoothstep(half_w * 0.25, half_w, dist_x);
		float hot_core = (1.0 - smoothstep(0.0, half_w * 0.35, dist_x)) * smoothstep(0.45, 0.98, along);
		float tip_cap = 1.0 - smoothstep(0.90, 1.0, along);
		float tail_fade = smoothstep(0.0, 0.55, along);
		float shimmer = 0.78 + 0.22 * sin(along * 24.0 - TIME * 26.0);

		float mask = cross * tail_fade * tip_cap * shimmer * (1.0 - dissolve);
		vec3 col = mix(primary_color.rgb, core_color.rgb, clamp(hot_core * 1.25, 0.0, 1.0));
		ALBEDO = col * intensity;
		ALPHA = clamp(mask, 0.0, 0.95);
	} else {
		// 垂直天罚光柱 / 烈焰天柱
		float edge_x = 1.0 - abs(UV.x * 2.0 - 1.0);
		float core = pow(clamp(edge_x, 0.0, 1.0), 3.2);
		float outer = pow(clamp(edge_x, 0.0, 1.0), 1.15);
		float wave_a = 0.65 + 0.35 * sin(UV.y * 18.0 - TIME * 16.0 + UV.x * 6.0);
		float wave_b = 0.70 + 0.30 * cos(UV.y * 31.0 - TIME * 24.0 - UV.x * 9.0);
		float v_fade = smoothstep(0.0, 0.08, UV.y) * (1.0 - smoothstep(0.72, 1.0, UV.y));
		float mask = (outer * wave_a * 0.52 + core * wave_b * 1.05) * v_fade * (1.0 - dissolve);
		vec3 col = mix(primary_color.rgb, core_color.rgb, core);
		ALBEDO = col * intensity;
		ALPHA = clamp(mask, 0.0, 0.95);
	}
}
