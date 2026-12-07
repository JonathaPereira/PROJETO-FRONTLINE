shader_type canvas_item;
render_mode unshaded;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float oxygen_ratio : hint_range(0.0, 1.0) = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = UV;
	vec2 centered = uv - vec2(0.5);
	float dist = length(centered * vec2(1.35, 1.0));

	// Ondulação suave de refração e raios de luz subaquáticos vindos da superfície
	float wave_x = sin(uv.y * 14.0 + TIME * 2.4) * 0.5 + 0.5;
	float rays = pow(max(0.0, sin(uv.x * 11.0 + uv.y * 2.5 - TIME * 1.1)), 4.0) * (1.0 - uv.y) * 0.28;

	// Pequenas bolhas subindo lentamente pela visão
	vec2 cell = floor(vec2(uv.x * 26.0, uv.y * 16.0 + TIME * 0.85));
	vec2 f = fract(vec2(uv.x * 26.0, uv.y * 16.0 + TIME * 0.85)) - vec2(0.5);
	float seed = hash21(cell);
	float bubble = 0.0;
	if (seed > 0.92) {
		float r = 0.08 + fract(seed * 19.3) * 0.09;
		bubble = smoothstep(r, r * 0.35, length(f)) * 0.35;
	}

	vec3 base_tint = mix(vec3(0.03, 0.22, 0.30), vec3(0.01, 0.11, 0.18), smoothstep(0.18, 0.85, dist));
	vec3 col = base_tint + vec3(0.16, 0.62, 0.72) * (rays + wave_x * 0.06) + vec3(0.62, 0.92, 1.0) * bubble;

	// Vinheta de alerta suave quando o oxigênio cai abaixo de 30%
	float low_o2 = 1.0 - smoothstep(0.08, 0.32, oxygen_ratio);
	float vig = smoothstep(0.26, 0.92, dist);
	col = mix(col, vec3(0.55, 0.10, 0.08), low_o2 * vig * 0.55);

	float alpha = intensity * clamp(0.32 + vig * 0.42 + bubble * 0.30 + low_o2 * vig * 0.22, 0.0, 0.84);
	COLOR = vec4(col, alpha);
}
