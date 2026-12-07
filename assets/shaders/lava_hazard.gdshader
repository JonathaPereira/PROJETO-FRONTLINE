shader_type spatial;
render_mode blend_mix, depth_draw_opaque, specular_schlick_ggx;

uniform vec3 crust_color : source_color = vec3(0.07, 0.05, 0.05);
uniform vec3 magma_orange : source_color = vec3(1.0, 0.30, 0.04);
uniform vec3 magma_yellow : source_color = vec3(1.0, 0.80, 0.16);
uniform float flow_speed : hint_range(0.05, 2.5) = 0.38;
uniform float emission_strength : hint_range(0.5, 8.0) = 2.8;
uniform float edge_fade : hint_range(0.0, 1.0) = 1.0;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(234.56, 789.12));
	p += dot(p, p + 34.56);
	return fract(p.x * p.y);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	v += noise2d(p) * 0.60;
	v += noise2d(p * 2.15 + vec2(4.2, 1.7)) * 0.28;
	v += noise2d(p * 4.40 - vec2(2.1, 6.3)) * 0.12;
	return v;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(wp.x * 1.1 + TIME * 1.4) * 0.02 + cos(wp.z * 1.3 + TIME * 1.1) * 0.02;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 flow = vec2(TIME * flow_speed * 0.22, TIME * flow_speed * 0.16);
	float n_flow = fbm(v_world_pos.xz * 0.65 + flow);
	float n_cracks = fbm(v_world_pos.xz * 1.45 - flow * 1.25);

	float organic_mask = 1.0;
	float crust_ring = 0.0;
	if (edge_fade > 0.5) {
		vec2 p = UV * 2.0 - 1.0;
		float shape_warp = (fbm(v_world_pos.xz * 0.52) - 0.5) * 0.42;
		float radial = length(p) + shape_warp;
		float aa = min(fwidth(radial), 0.08);
		organic_mask = 1.0 - smoothstep(0.72, 1.0 + aa, radial);
		crust_ring = smoothstep(0.52, 0.73, radial) * (1.0 - smoothstep(0.80, 1.0 + aa, radial));
	}

	float heat = clamp(n_flow * 0.62 + n_cracks * 0.54 - crust_ring * 0.45 - 0.14, 0.0, 1.0);
	float glow_mask = smoothstep(0.30, 0.76, heat) * organic_mask;
	vec3 lava_col = mix(magma_orange, magma_yellow, smoothstep(0.58, 0.94, heat));
	vec3 cooled_edge = mix(crust_color * (0.78 + n_cracks * 0.36), crust_color * vec3(1.28, 1.03, 0.87), crust_ring);
	vec3 final_albedo = mix(cooled_edge, lava_col, glow_mask);
	ALBEDO = final_albedo;
	ROUGHNESS = mix(0.92, 0.34, glow_mask);
	METALLIC = 0.04;
	EMISSION = lava_col * glow_mask * emission_strength * (1.0 - crust_ring * 0.28);
	ALPHA = clamp(organic_mask, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.06;
}
