shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 base_metal : source_color = vec3(0.24, 0.28, 0.34);
uniform vec3 hazard_yellow : source_color = vec3(0.92, 0.66, 0.12);
uniform float stripe_height = 0.32;
uniform bool use_detail = false;
uniform sampler2D detail_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_roughness : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 world_pos;
varying vec3 local_pos;
varying vec3 world_normal;

void vertex() {
	local_pos = VERTEX;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = abs(normalize(MODEL_NORMAL_MATRIX * NORMAL));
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

	if (use_detail) {
		vec2 surface_coords = world_pos.xz;
		if (world_normal.y < 0.5) {
			surface_coords = vec2(world_normal.x > world_normal.z ? world_pos.z : world_pos.x, world_pos.y);
		}
		vec2 surface_uv = surface_coords * 0.52;
		float near_detail = 1.0 - smoothstep(5.0, 16.0, distance(world_pos, CAMERA_POSITION_WORLD));
		float panel = abs(fract(surface_coords.x / 2.4 + 0.5) - 0.5) * 2.4;
		float joint = 1.0 - smoothstep(0.009, 0.025 + fwidth(panel), panel);
		float band = 1.0 - smoothstep(stripe_height - 0.035, stripe_height + 0.025, world_pos.y);
		float stripe_axis = (world_pos.x + world_pos.z) * 1.3;
		float stripe_edge = abs(fract(stripe_axis) - 0.5);
		float stripe = smoothstep(0.25 - fwidth(stripe_axis), 0.25 + fwidth(stripe_axis) + 0.005, stripe_edge);
		vec3 wear = texture(detail_albedo, surface_uv).rgb;
		float paint = band * smoothstep(0.08, 0.30, dot(wear, vec3(0.30, 0.59, 0.11)));
		col = mix(base_metal * (0.42 + wear * 1.2), mix(vec3(0.07), hazard_yellow * 0.68, stripe), paint);
		col *= 1.0 - joint * 0.32;
		rough = clamp(texture(detail_roughness, surface_uv).r + 0.13 + joint * 0.10, 0.53, 0.95);
		metal = mix(0.65, 0.14, paint);
		NORMAL_MAP = mix(texture(detail_normal, surface_uv).rgb,
			texture(detail_normal, surface_uv * 2.4).rgb, near_detail * 0.38);
		NORMAL_MAP_DEPTH = mix(0.50, 0.71, near_detail);
		AO = 1.0 - joint * 0.22;
	}

	ALBEDO = col;
	METALLIC = metal;
	ROUGHNESS = rough;
}
