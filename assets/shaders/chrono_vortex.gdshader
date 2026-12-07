shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform float surge : hint_range(0.0, 1.0) = 0.0;
uniform vec3 color_deep : source_color = vec3(0.02, 0.05, 0.14);
uniform vec3 color_outer : source_color = vec3(0.14, 0.84, 1.0);
uniform vec3 color_mid : source_color = vec3(0.56, 0.22, 1.0);
uniform vec3 color_core : source_color = vec3(1.0, 0.84, 0.36);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float mask = smoothstep(1.0, 0.88, r);
	float ang = atan(p.y, p.x);

	float speed = 1.0 + surge * 5.2;
	float t = TIME * speed;

	// Espirais logarítmicas de dobra temporal em dupla camada sobre horizonte escuro de singularidade
	float spiral_a = sin(ang * 5.0 - log(max(r, 0.04)) * 8.5 - t * 3.4);
	float spiral_b = cos(ang * 3.0 + r * 12.0 - t * 2.6);
	float ribbons = pow(clamp((spiral_a * 0.6 + spiral_b * 0.4) * 0.5 + 0.5, 0.0, 1.0), 1.85);
	float ripples = pow(sin(r * 22.0 - t * 5.5) * 0.5 + 0.5, 2.2);

	// Anel luminoso na borda do horizonte de eventos + singularidade central
	float rim = smoothstep(0.70, 0.93, r) * smoothstep(1.0, 0.91, r);
	float core_glow = exp(-r * r * (7.5 - surge * 4.0));

	vec3 spiral_col = mix(color_mid, color_outer, ribbons);
	vec3 col = mix(color_deep, spiral_col, clamp(ribbons * 0.88 + ripples * 0.28, 0.0, 1.0));
	col = mix(col, color_core, clamp(core_glow * 1.15 + rim * 0.55 + surge * 0.42, 0.0, 1.0));
	col += color_outer * (rim * 1.15 + ripples * 0.30);

	float alpha = mask * clamp(0.84 + rim * 0.16 + core_glow * 0.16, 0.0, 0.98);
	ALBEDO = col * (1.15 + surge * 1.05);
	ALPHA = alpha;
}
