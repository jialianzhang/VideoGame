shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Pass 2 (next_pass) of Dual-Buffer PixelFX 3D:
// Pure additive glow layer extracted from patch-gg/pixelfx `frame.light` buffer.
// Soft tail feathering eliminates faint circular radius cutoff steps while pushing hot cores cleanly into HDR Bloom.
uniform sampler2D light_tex : source_color, filter_nearest, repeat_disable;
uniform vec4 glow_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec2 uv_offset = vec2(0.0, 0.0);
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform bool flip_h = false;
uniform float glow_energy : hint_range(0.0, 5.0) = 1.95;
uniform float halo_lift : hint_range(0.5, 1.5) = 1.06;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 local_uv = UV;
	if (flip_h) {
		local_uv.x = 1.0 - local_uv.x;
	}
	vec2 sample_uv = uv_offset + local_uv * uv_scale;
	vec4 ltex = texture(light_tex, sample_uv);
	float lum = max(ltex.r, max(ltex.g, ltex.b));
	if (ltex.a < 0.01 || lum < 0.006) {
		discard;
	}
	// Smooth outer tail fade prevents visible glow-disc edges; bright pixel cores retain full punch
	float tail_fade = smoothstep(0.006, 0.075, lum);
	vec3 shaped = pow(max(ltex.rgb, vec3(0.0001)), vec3(halo_lift)) * tail_fade;
	ALBEDO = shaped * glow_tint.rgb * glow_energy;
	ALPHA = clamp(opacity * glow_tint.a, 0.0, 1.0);
}
