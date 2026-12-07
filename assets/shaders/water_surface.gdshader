shader_type spatial;
render_mode blend_mix, cull_disabled, specular_schlick_ggx;

uniform vec3 shallow_color : source_color = vec3(0.06, 0.42, 0.56);
uniform vec3 deep_color : source_color = vec3(0.02, 0.16, 0.28);
uniform vec3 foam_color : source_color = vec3(0.68, 0.90, 0.98);
uniform float wave_scale : hint_range(0.05, 2.0) = 0.28;
uniform float wave_speed : hint_range(0.1, 4.0) = 1.15;
uniform float alpha_val : hint_range(0.2, 1.0) = 0.84;
uniform float edge_fade : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float ripple = sin(wp.x * 1.4 + TIME * wave_speed) * 0.030 + cos(wp.z * 1.7 - TIME * wave_speed * 0.85) * 0.025;
	VERTEX.y += ripple;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv_a = v_world_pos.xz * wave_scale + vec2(TIME * 0.06, -TIME * 0.04);
	vec2 uv_b = v_world_pos.xz * wave_scale * 1.8 - vec2(TIME * 0.05, TIME * 0.07);
	float n1 = noise2d(uv_a * 4.5);
	float n2 = noise2d(uv_b * 6.0);
	float crest = smoothstep(0.62, 0.92, (n1 + n2) * 0.5);

	float organic_alpha = alpha_val;
	float shore_foam = 0.0;
	if (edge_fade > 0.5) {
		vec2 p = UV * 2.0 - 1.0;
		float warp = (noise2d(v_world_pos.xz * 0.45) - 0.5) * 0.34;
		float rad = length(p) + warp;
		float aa = min(fwidth(rad), 0.08);
		float mask = 1.0 - smoothstep(0.67, 0.99 + aa, rad);
		shore_foam = smoothstep(0.57, 0.73, rad) * (1.0 - smoothstep(0.76, 0.99 + aa, rad));
		shore_foam *= smoothstep(0.34, 0.72, noise2d(v_world_pos.xz * 0.78));
		organic_alpha = alpha_val * mask;
	}

	vec3 col = mix(deep_color, shallow_color, clamp(0.35 + n1 * 0.55, 0.0, 1.0));
	col = mix(col, foam_color, clamp(crest * 0.25 + shore_foam * 0.36, 0.0, 1.0));
	ALBEDO = col;
	ROUGHNESS = mix(0.24, 0.62, shore_foam);
	METALLIC = 0.08;
	SPECULAR = 0.42;
	ALPHA = organic_alpha;
	EMISSION = foam_color * (crest * 0.012 + shore_foam * 0.025);
}
