shader_type canvas_item;

uniform vec4 outline_color : source_color = vec4(0.05, 0.04, 0.08, 0.92);
uniform float width : hint_range(0.0, 3.0) = 1.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;

varying vec4 v_mod;

void vertex() {
	v_mod = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 ps = TEXTURE_PIXEL_SIZE * width;
	float a = tex.a;
	if (a < 0.1) {
		float n = 0.0;
		n = max(n, texture(TEXTURE, UV + vec2(ps.x, 0.0)).a);
		n = max(n, texture(TEXTURE, UV + vec2(-ps.x, 0.0)).a);
		n = max(n, texture(TEXTURE, UV + vec2(0.0, ps.y)).a);
		n = max(n, texture(TEXTURE, UV + vec2(0.0, -ps.y)).a);
		n = max(n, texture(TEXTURE, UV + vec2(ps.x, ps.y)).a * 0.75);
		n = max(n, texture(TEXTURE, UV + vec2(-ps.x, ps.y)).a * 0.75);
		n = max(n, texture(TEXTURE, UV + vec2(ps.x, -ps.y)).a * 0.75);
		n = max(n, texture(TEXTURE, UV + vec2(-ps.x, -ps.y)).a * 0.75);
		if (n > 0.25) {
			COLOR = vec4(outline_color.rgb, outline_color.a * v_mod.a);
		} else {
			COLOR = vec4(0.0);
		}
	} else {
		vec3 col = mix(tex.rgb * v_mod.rgb, vec3(1.8, 1.8, 1.8), flash);
		COLOR = vec4(col, tex.a * v_mod.a);
	}
}
