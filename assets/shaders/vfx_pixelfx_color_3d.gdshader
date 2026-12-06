shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// Pass 1 of Dual-Buffer PixelFX 3D:
// Crisp nearest-neighbor base pigment, dark void cores, stone debris, and true smooth alpha smoke (NO ALPHA_SCISSOR).
uniform sampler2D sprite_tex : source_color, filter_nearest, repeat_disable;
uniform vec4 modulate_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec2 uv_offset = vec2(0.0, 0.0);
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform bool flip_h = false;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
uniform float color_boost : hint_range(0.5, 2.5) = 1.05;

void fragment() {
	vec2 local_uv = UV;
	if (flip_h) {
		local_uv.x = 1.0 - local_uv.x;
	}
	vec2 sample_uv = uv_offset + local_uv * uv_scale;
	vec4 tex = texture(sprite_tex, sample_uv);
	if (tex.a < 0.01) {
		discard;
	}
	ALBEDO = tex.rgb * modulate_color.rgb * color_boost;
	ALPHA = clamp(tex.a * modulate_color.a * opacity, 0.0, 1.0);
}
