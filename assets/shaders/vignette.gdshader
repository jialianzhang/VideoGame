shader_type canvas_item;

uniform float strength : hint_range(0.0, 1.0) = 0.48;
uniform float softness : hint_range(0.1, 1.0) = 0.58;

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float dist = length(uv * vec2(1.18, 1.0));
	float vig = smoothstep(0.42, 0.42 + softness, dist);
	COLOR = vec4(0.02, 0.025, 0.045, vig * strength);
}
