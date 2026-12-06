shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// 柔和体积圣光 / 极光 / 裂隙斜射光束着色器
uniform vec4 ray_color : source_color = vec4(1.0, 0.86, 0.52, 1.0);
uniform float intensity : hint_range(0.0, 3.0) = 0.42;
uniform float speed : hint_range(0.0, 3.0) = 0.35;

void fragment() {
	// 柱面/面片水平边缘柔化 + 上下两端自然淡入淡出
	float edge_x = 1.0 - abs(UV.x * 2.0 - 1.0);
	float side_fade = pow(clamp(edge_x, 0.0, 1.0), 1.85);
	float v_fade = smoothstep(0.0, 0.22, UV.y) * (1.0 - smoothstep(0.62, 1.0, UV.y));

	// 菲涅尔视角衰减，避免斜看出现硬片边缘
	float fres = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.65);

	// 缓慢流动的光尘条纹
	float streak_a = 0.65 + 0.35 * sin(UV.x * 16.0 + UV.y * 5.0 - TIME * speed * 2.4);
	float streak_b = 0.72 + 0.28 * cos(UV.x * 29.0 - UV.y * 8.0 + TIME * speed * 1.7);
	float mask = side_fade * v_fade * fres * streak_a * streak_b;

	ALBEDO = ray_color.rgb * intensity;
	ALPHA = clamp(mask * 0.55, 0.0, 0.65);
}
