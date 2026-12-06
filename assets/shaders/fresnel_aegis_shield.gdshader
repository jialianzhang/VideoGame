shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, unshaded;

uniform vec4 shield_color : source_color = vec4(1.0, 0.84, 0.36, 0.85);
uniform vec4 rim_color : source_color = vec4(1.4, 1.25, 0.65, 1.0);
uniform float pulse_boost : hint_range(0.0, 2.0) = 0.0;
uniform float hex_scale : hint_range(4.0, 32.0) = 14.0;

float hex_dist(vec2 p) {
	p = abs(p);
	return max(dot(p, normalize(vec2(1.0, 1.73205))), p.x);
}

float hex_grid(vec2 uv) {
	vec2 r = vec2(1.0, 1.73205);
	vec2 h = r * 0.5;
	vec2 a = mod(uv, r) - h;
	vec2 b = mod(uv - h, r) - h;
	vec2 gv = dot(a, a) < dot(b, b) ? a : b;
	return 0.5 - hex_dist(gv);
}

void fragment() {
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.4);
	float hg = hex_grid(UV * vec2(hex_scale * 1.6, hex_scale));
	float hex_line = 1.0 - smoothstep(0.02, 0.075, hg);
	float scan = 0.5 + 0.5 * sin(UV.y * 22.0 - TIME * 4.2);
	float energy = fresnel * (0.68 + 0.32 * scan) + hex_line * (0.22 + fresnel * 0.45) + pulse_boost * 0.55;
	vec3 col = mix(shield_color.rgb, rim_color.rgb, clamp(fresnel + pulse_boost * 0.4, 0.0, 1.0));
	ALBEDO = col * (1.15 + pulse_boost * 0.8);
	ALPHA = clamp(energy * shield_color.a, 0.0, 0.92);
}
