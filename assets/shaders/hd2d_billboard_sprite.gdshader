shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

uniform sampler2D sprite_tex : source_color, filter_nearest, repeat_disable;
uniform vec4 modulate_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 outline_color : source_color = vec4(0.05, 0.04, 0.09, 1.0);
uniform float outline_width : hint_range(0.0, 3.0) = 1.0;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform float self_illum : hint_range(0.0, 2.0) = 0.42;
uniform vec2 uv_offset = vec2(0.0, 0.0);
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform bool flip_h = false;

void fragment() {
	vec2 local_uv = UV;
	if (flip_h) {
		local_uv.x = 1.0 - local_uv.x;
	}
	vec2 sample_uv = uv_offset + local_uv * uv_scale;
	vec4 tex = texture(sprite_tex, sample_uv);
	vec2 tex_px = 1.0 / vec2(textureSize(sprite_tex, 0));
	vec2 ps = tex_px * outline_width;

	vec4 out_col = vec4(0.0);
	if (tex.a < 0.18 && outline_width > 0.01) {
		float n = 0.0;
		n = max(n, texture(sprite_tex, clamp(sample_uv + vec2(ps.x, 0.0), uv_offset, uv_offset + uv_scale - tex_px * 0.25)).a);
		n = max(n, texture(sprite_tex, clamp(sample_uv + vec2(-ps.x, 0.0), uv_offset, uv_offset + uv_scale - tex_px * 0.25)).a);
		n = max(n, texture(sprite_tex, clamp(sample_uv + vec2(0.0, ps.y), uv_offset, uv_offset + uv_scale - tex_px * 0.25)).a);
		n = max(n, texture(sprite_tex, clamp(sample_uv + vec2(0.0, -ps.y), uv_offset, uv_offset + uv_scale - tex_px * 0.25)).a);
		if (n > 0.25) {
			out_col = vec4(outline_color.rgb, outline_color.a * modulate_color.a);
		}
	} else if (tex.a >= 0.18) {
		vec3 tinted = tex.rgb * modulate_color.rgb;
		vec3 final_rgb = mix(tinted, vec3(2.1, 2.05, 2.0), hit_flash);
		out_col = vec4(final_rgb, tex.a * modulate_color.a);
	}

	ALBEDO = out_col.rgb;
	ALPHA = out_col.a;
	ALPHA_SCISSOR_THRESHOLD = 0.22;
	ROUGHNESS = 0.88;
	EMISSION = out_col.rgb * mix(self_illum, 1.35, hit_flash);
}
