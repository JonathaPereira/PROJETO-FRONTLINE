shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 base_metal : source_color = vec3(0.24, 0.28, 0.34);
uniform vec3 hazard_yellow : source_color = vec3(0.92, 0.66, 0.12);
uniform float stripe_height = 0.32;

varying vec3 world_pos;
varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 col = base_metal;
	float metal = 0.55;
	float rough = 0.44;

	// Faixa industrial de alerta na base da peca
	if (world_pos.y < stripe_height) {
		float stripe = step(0.5, fract((world_pos.x + world_pos.z) * 1.3));
		col = mix(vec3(0.08, 0.09, 0.11), hazard_yellow, stripe);
		metal = 0.25;
		rough = 0.5;
	} else {
		// Borda clara sutil no topo
		float top_highlight = smoothstep(0.6, 1.2, world_pos.y) * 0.08;
		col += vec3(top_highlight);
	}

	ALBEDO = col;
	METALLIC = metal;
	ROUGHNESS = rough;
}
