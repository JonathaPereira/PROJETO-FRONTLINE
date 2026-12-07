shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec4 shield_color : source_color = vec4(0.18, 0.85, 1.0, 1.0);
uniform float pulse_intensity : hint_range(0.0, 2.0) = 0.0;

uniform float shield_charge : hint_range(0.0, 1.0) = 1.0;
varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float fresnel = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 3.8);

	float scan = sin(local_pos.y * 9.0 - TIME * 3.2) * 0.5 + 0.5;
	// Colmeia hexagonal sutil concentrada apenas nas bordas Fresnel (centro cristalino igual ao mockup)
	vec2 p = vec2(atan(local_pos.x, local_pos.z) * 4.5, local_pos.y * 3.8);
	p.x *= 1.1547;
	vec2 a = mod(p, vec2(1.0, 1.732)) - vec2(0.5, 0.866);
	vec2 b = mod(p - vec2(0.5, 0.866), vec2(1.0, 1.732)) - vec2(0.5, 0.866);
	float d = min(dot(a, a), dot(b, b));
	float hex_edge = smoothstep(0.20, 0.245, d);
	float pattern = hex_edge * 0.42 + scan * 0.08;

	float hit_boost = pulse_intensity * 0.65;
	float alpha = clamp(fresnel * 0.44 + pattern * fresnel * 0.18 + hit_boost * 0.42, 0.0, 0.62);

	ALBEDO = shield_color.rgb * (1.25 + hex_edge * 0.25 + pulse_intensity * 1.35);
	ALPHA = alpha * shield_color.a * mix(0.42, 1.0, shield_charge);
}
