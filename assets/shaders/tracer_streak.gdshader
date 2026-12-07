shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec4 core_color : source_color = vec4(2.8, 2.45, 1.75, 1.0);
uniform vec4 halo_color : source_color = vec4(1.9, 0.95, 0.22, 0.85);
uniform float fade_alpha = 1.0;

void fragment() {
	float u = (UV.x - 0.5) * 2.0;
	float v = clamp(UV.y, 0.0, 1.0);
	float axial = smoothstep(0.0, 0.04, v) * pow(max(0.0, 1.0 - v), 1.35);
	float halo_ax = smoothstep(0.0, 0.06, v) * pow(max(0.0, 1.0 - v), 1.85);
	float core = exp(-u * u * 26.0) * axial;
	float halo = exp(-u * u * 4.5) * halo_ax;
	ALBEDO = core_color.rgb * core + halo_color.rgb * halo;
	ALPHA = clamp((core + halo * halo_color.a) * fade_alpha, 0.0, 1.0);
}
