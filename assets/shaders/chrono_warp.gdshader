shader_type canvas_item;
render_mode unshaded;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform float time_sec = 0.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = UV;
	vec2 p = uv - vec2(0.5);
	p.x *= 1.7777;
	float r = length(p);
	float ang = atan(p.y, p.x);

	// Túnel cronológico polar com raios de hipervelocidade e espiral de dobra
	float tunnel_z = 1.0 / max(r, 0.06);
	float swirl_ang = ang + tunnel_z * (0.28 + intensity * 0.55) - time_sec * 2.2;

	// Feixes radiais de viagem no tempo (raios de luz ciano/violeta/dourado) sem costura em +-PI
	float sector = mod(floor((swirl_ang + 3.14159265) / 6.2831853 * 56.0), 56.0);
	float streak_seed = hash12(vec2(sector, 17.3));
	float streak_wave = fract(tunnel_z * 0.42 - time_sec * (3.6 + streak_seed * 2.8) + streak_seed * 6.0);
	float streak = smoothstep(0.18, 0.85, streak_wave) * smoothstep(1.0, 0.86, streak_wave);
	float angular_sharp = pow(abs(cos(swirl_ang * 28.0)), 3.0);
	float beams = streak * angular_sharp * smoothstep(0.06, 0.42, r);

	// Anéis concêntricos de relógio/dobra temporal atravessando o visor
	float chrono_rings = pow(max(0.0, sin(r * 24.0 - time_sec * 12.0)), 6.0) * smoothstep(0.08, 0.55, r);
	float edge_vignette = smoothstep(0.14, 0.88, r);

	// Separação cromática temporal nas bordas (ciano <-> dourado <-> violeta)
	vec3 c_cyan = vec3(0.18, 0.90, 1.0);
	vec3 c_violet = vec3(0.54, 0.24, 1.0);
	vec3 c_gold = vec3(1.0, 0.82, 0.34);

	float band = sin(swirl_ang * 3.0 - time_sec * 4.5) * 0.5 + 0.5;
	vec3 tunnel_col = mix(c_violet, c_cyan, band);
	tunnel_col = mix(tunnel_col, c_gold, clamp(chrono_rings * 0.85 + streak_seed * 0.28, 0.0, 1.0));

	vec3 bg_col = mix(vec3(0.01, 0.03, 0.08), vec3(0.05, 0.08, 0.20), edge_vignette);
	vec3 final_col = bg_col + tunnel_col * (beams * 2.15 + chrono_rings * 1.35 + edge_vignette * 0.48);

	// Clarão de singularidade no pico da dobra temporal
	vec3 flash_col = mix(vec3(0.62, 0.96, 1.0), vec3(1.0, 0.96, 0.84), flash_amount);
	final_col = mix(final_col, flash_col, flash_amount);

	float alpha = clamp(intensity * (0.58 + edge_vignette * 0.38 + beams * 0.40 + chrono_rings * 0.30) + flash_amount, 0.0, 1.0);
	COLOR = vec4(final_col, alpha);
}
