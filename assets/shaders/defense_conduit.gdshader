shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;
uniform int mode = 0;
uniform bool protected_line = false;
varying float along;
void vertex() {
	along = VERTEX.z;
}
void fragment() {
	float pulse = pow(0.5 + 0.5 * cos(along * 38.0 - TIME * (mode == 1 ? 8.0 : 3.0)), 5.0);
	vec3 idle = protected_line ? vec3(0.15, 0.95, 0.65) : vec3(0.12, 0.67, 0.80);
	ALBEDO = mix(idle, mode == 1 ? vec3(1.0, 0.71, 0.29) : vec3(0.55, 0.92, 1.0), pulse);
	ALPHA = (0.23 + 0.36 * pulse) * (mode == 2 ? 0.12 : 1.0);
}
