shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 sand_light : source_color = vec3(0.32, 0.31, 0.30);
uniform vec3 sand_dark : source_color = vec3(0.17, 0.17, 0.18);
uniform vec3 rock_tint : source_color = vec3(0.14, 0.15, 0.17);
uniform vec3 metal_base : source_color = vec3(0.19, 0.21, 0.24);
uniform vec3 hazard_yellow : source_color = vec3(0.34, 0.36, 0.38);

uniform float use_pbr_textures = 0.0;
uniform bool fortress_surface = false;
uniform sampler2D sand_albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_rough_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D metal_albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D metal_normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D metal_rough_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D road_albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D road_normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D road_rough_tex : filter_linear_mipmap, repeat_enable;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float height_sample(vec2 xz) {
	float h1 = value_noise(xz * 0.10);
	float h2 = value_noise(xz * 0.42) * 0.45;
	float h3 = value_noise(xz * 2.4) * 0.18;
	float dunes = sin(xz.x * 0.20 + xz.y * 0.14 + h1 * 3.2) * 0.18;
	return h1 * 0.45 + h2 + h3 + dunes;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv_large = world_pos.xz * 0.08;
	vec2 uv_med = world_pos.xz * 0.35;
	vec2 uv_fine = world_pos.xz * 2.6;

	float n1 = value_noise(uv_large);
	float n2 = value_noise(uv_med);
	float n3 = value_noise(uv_fine);
	float dunes = sin(world_pos.x * 0.18 + world_pos.z * 0.12 + n1 * 3.0) * 0.5 + 0.5;

	float eps = 0.08;
	float hc = height_sample(world_pos.xz);
	float hx = height_sample(world_pos.xz + vec2(eps, 0.0));
	float hz = height_sample(world_pos.xz + vec2(0.0, eps));
	vec2 grad = vec2(hc - hx, hc - hz) * 3.2;

	vec3 col = mix(sand_dark, sand_light, clamp(n1 * 0.52 + dunes * 0.48, 0.0, 1.0));
	col = mix(col, rock_tint, smoothstep(0.60, 0.84, n2) * 0.58);
	float pebbles = smoothstep(0.79, 0.88, n3);
	col = mix(col, rock_tint * 0.78, pebbles * 0.45);
	col *= 0.89 + n3 * 0.20;

	float rough = 0.86 + n3 * 0.10;
	float metal = 0.0;
	vec3 nmap = vec3(clamp(grad.x * 0.5 + 0.5, 0.0, 1.0), clamp(grad.y * 0.5 + 0.5, 0.0, 1.0), 1.0);
	float ndepth = 0.55;

	if (use_pbr_textures > 0.5) {
		vec2 uv_a = world_pos.xz * 0.14;
		vec2 uv_b = world_pos.xz * 0.045 + vec2(0.37, 0.71);
		vec3 s_col_a = texture(sand_albedo_tex, uv_a).rgb;
		vec3 s_col_b = texture(sand_albedo_tex, uv_b).rgb;
		vec3 s_col = mix(s_col_a, s_col_b, smoothstep(0.25, 0.75, n1));
		vec3 s_nor = mix(texture(sand_normal_tex, uv_a).rgb, texture(sand_normal_tex, uv_b).rgb, 0.45);
		float s_rough = mix(texture(sand_rough_tex, uv_a).r, texture(sand_rough_tex, uv_b).r, 0.45);

		vec3 desert_tint = mix(sand_dark, sand_light, clamp(n1 * 0.5 + dunes * 0.5, 0.0, 1.0)) * 1.65;
		col = mix(s_col * desert_tint, rock_tint * s_col * 1.4, smoothstep(0.62, 0.86, n2) * 0.52);
		rough = clamp(s_rough + 0.11, 0.62, 0.98);
		nmap = mix(s_nor, nmap, 0.25);
		ndepth = 0.69;
	}

	// Corredores de acesso em concreto e placas de piso industrial (sem faixas amarelas de rodovia)
	float road_x = 1.0 - smoothstep(3.1, 5.2, abs(world_pos.x) + (n2 - 0.5) * 0.84);
	float road_z = 1.0 - smoothstep(3.1, 5.2, abs(world_pos.z) + (n2 - 0.5) * 0.84);
	float road_mask = max(road_x, road_z) * smoothstep(7.5, 11.0, length(world_pos.xz));
	if (!fortress_surface && use_pbr_textures > 0.5 && road_mask > 0.02) {
		vec2 r_uv = world_pos.xz * 0.26;
		vec3 r_col = texture(road_albedo_tex, r_uv).rgb * vec3(0.56, 0.58, 0.62);
		vec3 r_nor = texture(road_normal_tex, r_uv).rgb;
		float r_rough = clamp(texture(road_rough_tex, r_uv).r + 0.10, 0.54, 0.92);
		col = mix(col, r_col, road_mask * 0.88);
		nmap = mix(nmap, r_nor, road_mask * 0.82);
		rough = mix(rough, r_rough, road_mask * 0.85);
		metal = mix(metal, 0.14, road_mask);
	} else if (!fortress_surface) {
		col = mix(col, vec3(0.18, 0.19, 0.21), road_mask * 0.55);
	}
	float road_edge_x = smoothstep(2.95, 3.08, abs(world_pos.x)) * (1.0 - smoothstep(3.08, 3.25, abs(world_pos.x)));
	float road_edge_z = smoothstep(2.95, 3.08, abs(world_pos.z)) * (1.0 - smoothstep(3.08, 3.25, abs(world_pos.z)));
	float lane_trim = max(road_edge_x, road_edge_z) * smoothstep(9.5, 13.0, length(world_pos.xz));
	if (!fortress_surface) {
		col = mix(col, vec3(0.11, 0.12, 0.14), lane_trim * 0.68);
	}

	// Juntas modulares sutis de lajes de concreto industrial
	vec2 grid = abs(fract(world_pos.xz * 0.25 - 0.5) - 0.5) / 0.5;
	float grid_line = 1.0 - smoothstep(0.96, 0.995, max(grid.x, grid.y));
	if (!fortress_surface) {
		col = mix(col, col * 0.86, (1.0 - grid_line) * 0.28);
	}

	// Plataforma industrial central octogonal do CORE com concreto desgastado e friso metálico discreto
	float plat_box = max(abs(world_pos.x), abs(world_pos.z));
	float plat_diag = (abs(world_pos.x) + abs(world_pos.z)) * 0.7071;
	float plat_dist = max(plat_box, plat_diag * 0.92);
	if (!fortress_surface && plat_dist < 8.6) {
		vec2 pgrid = abs(fract(world_pos.xz * 0.5) - 0.5);
		float seam = 1.0 - smoothstep(0.012, 0.045, min(pgrid.x, pgrid.y));
		if (use_pbr_textures > 0.5) {
			vec2 m_uv = world_pos.xz * 0.25;
			vec3 m_col = texture(metal_albedo_tex, m_uv).rgb * vec3(0.55, 0.58, 0.62);
			col = mix(m_col, m_col * 0.55, seam);
			nmap = texture(metal_normal_tex, m_uv).rgb;
			rough = clamp(texture(metal_rough_tex, m_uv).r * 0.85, 0.30, 0.82);
			metal = 0.45;
			ndepth = 0.85;
		} else {
			col = mix(metal_base * (0.94 + n2 * 0.12), metal_base * 0.58, seam);
			metal = 0.42;
			rough = 0.50;
		}

		if (plat_dist > 8.65) {
			col = mix(col, vec3(0.14, 0.15, 0.17), 0.72);
			metal = 0.65;
			rough = 0.40;
		}
	}

	// Micro-detalhe mineral e normal de curta distância (1-4m em 1ª pessoa)
	float micro_grain = value_noise(world_pos.xz * 7.5);
	float near_detail = 1.0 - smoothstep(5.0, 18.0, distance(world_pos, CAMERA_POSITION_WORLD));
	float grain_visibility = near_detail * (1.0 - smoothstep(0.15, 0.65, length(fwidth(uv_fine))));
	float occlusion = 1.0 - 0.14 * pebbles * (1.0 - road_mask);
	col *= mix(1.0, 0.91 + micro_grain * 0.17, grain_visibility);
	if (use_pbr_textures > 0.5 && !fortress_surface && near_detail > 0.0) {
		vec2 uv_micro = world_pos.xz * 1.45;
		vec3 fine_normal = mix(texture(sand_normal_tex, uv_micro).rgb,
			texture(road_normal_tex, uv_micro).rgb, road_mask);
		nmap = mix(nmap, fine_normal, near_detail * 0.32);
	}

	if (fortress_surface) {
		vec2 xz = world_pos.xz;
		vec2 axes = abs(xz);
		float octagon = max(max(axes.x, axes.y), plat_diag);
		float slab = 1.0 - smoothstep(8.55, 8.75, octagon);
		float aggregate = value_noise(xz * 1.7);
		float concrete = max(slab, smoothstep(0.16, 0.83, road_mask + (aggregate - 0.5) * 0.18));

		vec2 joint_cell = abs(fract(xz / 2.8 + 0.5) - 0.5) * 2.8;
		float joint_distance = min(joint_cell.x, joint_cell.y);
		float seam = 1.0 - smoothstep(0.012, 0.035 + fwidth(joint_distance), joint_distance);
		vec3 concrete_color = vec3(0.28, 0.28, 0.27);
		vec3 concrete_normal = vec3(0.5, 0.5, 1.0);
		float concrete_roughness = 0.87;
		if (use_pbr_textures > 0.5) {
			vec2 concrete_uv = xz * 0.42;
			concrete_color = texture(road_albedo_tex, concrete_uv).rgb * vec3(0.86, 0.87, 0.89);
			concrete_normal = texture(road_normal_tex, concrete_uv).rgb;
			concrete_roughness = clamp(texture(road_rough_tex, concrete_uv).r + 0.18, 0.68, 0.96);
			vec2 sand_detail_uv = xz * 0.93;
			nmap = mix(nmap, texture(sand_normal_tex, sand_detail_uv).rgb, near_detail * 0.37);
			col *= mix(1.0, texture(sand_albedo_tex, sand_detail_uv).r + 0.58, near_detail * 0.22);
			concrete_normal = mix(concrete_normal, texture(road_normal_tex, xz * 1.25).rgb, near_detail * 0.32);
		}
		concrete_color *= (0.83 + aggregate * 0.28) * (1.0 - seam * 0.46);
		concrete_roughness = mix(concrete_roughness, 0.96, seam * 0.60);

		// Bordas de circulação nos quatro acessos, com falhas da tinta embutidas no PBR.
		float across = min(axes.x, axes.y);
		float along = max(axes.x, axes.y);
		float stripe_edge = abs(across - 2.24);
		float stripe = 1.0 - smoothstep(0.050, 0.080 + fwidth(stripe_edge), stripe_edge);
		float dash = abs(fract(along / 3.25) - 0.5);
		float paint = stripe * (1.0 - smoothstep(0.34, 0.47, dash));
		paint *= smoothstep(3.2, 4.0, along) * (1.0 - smoothstep(24.0, 28.0, along));
		paint *= mix(0.64, smoothstep(0.26, 0.69, micro_grain), grain_visibility) * concrete;
		concrete_color = mix(concrete_color, vec3(0.48, 0.32, 0.11), paint * 0.72);
		col = mix(col, concrete_color, concrete);
		nmap = mix(nmap, concrete_normal, concrete);
		rough = mix(rough, concrete_roughness, concrete);
		ndepth = mix(ndepth, 0.70, concrete);
		occlusion = mix(occlusion, 1.0 - seam * 0.20, concrete);
	}

	ALBEDO = col;
	METALLIC = metal;
	ROUGHNESS = rough;
	AO = occlusion;
	NORMAL_MAP = nmap;
	NORMAL_MAP_DEPTH = ndepth;
}
