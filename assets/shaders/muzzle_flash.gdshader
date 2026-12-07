shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec4 core_color : source_color = vec4(2.4, 2.15, 1.55, 1.0);
uniform vec4 flare_color : source_color = vec4(1.85, 0.82, 0.14, 1.0);
uniform float mode = 0.0;
uniform float intensity = 1.0;

void fragment() {
	float a = 0.0;
	float core_w = 0.0;

	if (mode < 0.5) {
		vec2 p = (UV - vec2(0.5)) * 2.0;
		float r = length(p);
		float ang = atan(p.y, p.x);
		float petal_r = 0.42
			+ 0.34 * pow(abs(cos(ang * 2.5 + 0.4)), 2.2)
			+ 0.24 * pow(abs(sin(ang * 3.0 - 0.7)), 3.0);
		float glow = exp(-r * r * 18.0);
		float petals = smoothstep(petal_r, 0.05, r) * pow(max(0.0, 1.0 - r), 1.6);
		core_w = glow;
		a = clamp(glow * 1.15 + petals * 0.92, 0.0, 1.0) * smoothstep(1.0, 0.78, r);
	} else {
		float u = (UV.x - 0.5) * 2.0;
		float v = UV.y;
		float w = mix(0.65, 0.08, pow(clamp(v, 0.0, 1.0), 0.7));
		float radial = exp(-(u / max(0.02, w)) * (u / max(0.02, w)) * 3.8);
		float axial = smoothstep(0.0, 0.08, v) * pow(max(0.0, 1.0 - v), 1.45);
		core_w = exp(-(u / max(0.02, w * 0.45)) * (u / max(0.02, w * 0.45)) * 4.5) * axial;
		a = clamp(radial * axial * 1.15, 0.0, 1.0);
	}

	vec3 col = mix(flare_color.rgb, core_color.rgb, clamp(core_w * 1.15, 0.0, 1.0));
	ALBEDO = col * intensity;
	ALPHA = clamp(a * intensity, 0.0, 1.0);
}
