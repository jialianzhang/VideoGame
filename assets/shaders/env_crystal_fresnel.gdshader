shader_type spatial;
render_mode cull_back;

// HD-2D 晶体/冰玉/暗影紫晶/时空棱晶菲涅尔立体着色器（v3.2：多向晶面切光 + 边缘菲涅尔辉光，零周期斑点/条纹）
uniform vec4 core_color : source_color = vec4(0.08, 0.28, 0.52, 1.0);
uniform vec4 rim_color : source_color = vec4(0.56, 0.94, 1.0, 1.0);
uniform vec4 vein_color : source_color = vec4(0.84, 1.0, 1.0, 1.0);
uniform float fresnel_power : hint_range(1.0, 5.0) = 2.35;
uniform float rim_strength : hint_range(0.0, 3.0) = 1.15;
uniform float base_emission : hint_range(0.0, 3.0) = 0.42;
uniform float boss_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float boss_phase2 : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_norm;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	vec3 wn = normalize(v_world_norm);
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	float fres = pow(1.0 - ndv, fresnel_power);

	// 利用真实世界法线进行多向晶面切光，相邻晶面自然呈现冷暖明暗折光，杜绝任何周期斑点或斑马纹
	float key_facet = clamp(dot(wn, normalize(vec3(0.42, 0.78, 0.46))) * 0.5 + 0.5, 0.0, 1.0);
	float rim_facet = pow(clamp(dot(wn, normalize(vec3(-0.62, 0.48, -0.62))), 0.0, 1.0), 3.0);
	float top_frost = pow(clamp(wn.y, 0.0, 1.0), 2.2);
	float height_grad = clamp((v_world_pos.y + 2.5) / 16.0, 0.0, 1.0);
	float internal_depth = pow(ndv, 1.4);

	// Boss 二阶段沿晶柱柔和上涌的极光脉流（平滑无硬边）
	float p2_wave = (0.5 + 0.5 * sin(v_world_pos.y * 0.42 - TIME * 2.4)) * boss_phase2;

	vec3 alb = mix(core_color.rgb * 0.58, core_color.rgb * 1.42, key_facet * 0.62 + height_grad * 0.38);
	alb = mix(alb, rim_color.rgb, clamp(fres * 0.56 + top_frost * 0.22, 0.0, 0.85));
	alb = mix(alb, core_color.rgb * 0.45, internal_depth * 0.28);

	float energy = base_emission * (1.0 + 0.48 * boss_intensity + 0.92 * boss_phase2);
	vec3 em = rim_color.rgb * (fres * rim_strength * (0.68 + 0.55 * boss_phase2))
		+ vein_color.rgb * ((rim_facet * 0.34 + top_frost * 0.16) * (0.55 + 0.65 * boss_phase2) + p2_wave * 0.16)
		+ core_color.rgb * energy * 0.48;

	ALBEDO = alb;
	ROUGHNESS = mix(0.20, 0.05, clamp(fres + rim_facet * 0.4, 0.0, 1.0));
	METALLIC = 0.22;
	SPECULAR = 0.88;
	EMISSION = em;
}
