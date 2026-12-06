shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// 多层半透明像素风流动云雾 / 寒雾 / 谷雾 / 紫渊幽雾带着色器
uniform sampler2D mist_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 mist_color : source_color = vec4(0.85, 0.72, 0.52, 0.36);
uniform float scroll_speed = 0.045;
uniform float density : hint_range(0.0, 1.5) = 0.48;
uniform float uv_repeat_x = 3.0;

void fragment() {
	vec2 uv1 = vec2(UV.x * uv_repeat_x + TIME * scroll_speed, UV.y);
	vec2 uv2 = vec2(UV.x * uv_repeat_x * 1.35 - TIME * scroll_speed * 0.65, clamp(UV.y * 1.05 - 0.02, 0.0, 1.0));
	vec4 t1 = texture(mist_tex, uv1);
	vec4 t2 = texture(mist_tex, uv2);

	float edge_x = smoothstep(0.0, 0.14, UV.x) * (1.0 - smoothstep(0.86, 1.0, UV.x));
	float edge_y = smoothstep(0.0, 0.24, UV.y) * (1.0 - smoothstep(0.76, 1.0, UV.y));
	float alpha = (t1.a * 0.65 + t2.a * 0.45) * edge_x * edge_y * mist_color.a * density;

	ALBEDO = mist_color.rgb * mix(0.86, 1.18, t1.r * 0.6 + t2.r * 0.4);
	ALPHA = clamp(alpha, 0.0, 0.68);
}
