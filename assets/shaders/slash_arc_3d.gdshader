shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 core_color : source_color = vec4(1.8, 1.65, 1.15, 1.0);
uniform vec4 edge_color : source_color = vec4(1.35, 0.85, 0.22, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.35;
uniform float arc_width : hint_range(0.15, 0.95) = 0.62;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	// UV.x: 0 -> 1 沿斩击弧方向推进；UV.y: 0(内圈) -> 1(外刃锋)
	float head = mix(0.12, 1.28, progress);
	float tail = head - arc_width;
	float along = smoothstep(tail, head - 0.06, UV.x) * (1.0 - smoothstep(head - 0.04, head + 0.04, UV.x));

	// 外圈刀刃最锐利明亮，内侧拉丝消散
	float radial = smoothstep(0.10, 0.72, UV.y) * (1.0 - smoothstep(0.88, 1.0, UV.y));
	float streak = 0.65 + 0.35 * sin(UV.x * 38.0 - TIME * 28.0 + UV.y * 9.0);
	float hot_blade = smoothstep(0.68, 0.90, UV.y) * smoothstep(head - 0.32, head - 0.04, UV.x);

	float mask = along * radial * streak;
	float fade_out = 1.0 - smoothstep(0.68, 1.0, progress);
	vec3 col = mix(edge_color.rgb, core_color.rgb, clamp(hot_blade * 1.35 + 0.25, 0.0, 1.0));
	ALBEDO = col * (1.4 + hot_blade * 1.1);
	ALPHA = clamp(mask * fade_out * 1.25, 0.0, 1.0);
}
