shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D leaves_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D leaves_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D leaves_rough : filter_linear_mipmap, repeat_enable;

uniform sampler2D mud_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D mud_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D mud_rough : filter_linear_mipmap, repeat_enable;

uniform sampler2D moss_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D moss_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D moss_rough : filter_linear_mipmap, repeat_enable;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 41.3);
	return fract(p.x * p.y);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv_l = v_world_pos.xz * 0.16;
	vec2 uv_m = v_world_pos.xz * 0.22;
	float macro_n = noise2d(v_world_pos.xz * 0.07);
	float detail_n = noise2d(v_world_pos.xz * 0.34);

	// Trilhas sinuosas de terra batida cruzando a mata ate a clareira central
	float trail_warp_x = sin(v_world_pos.z * 0.14) * 2.4;
	float trail_warp_z = cos(v_world_pos.x * 0.14) * 2.4;
	float tr_x = 1.0 - smoothstep(2.4, 5.2, abs(v_world_pos.x + trail_warp_x));
	float tr_z = 1.0 - smoothstep(2.4, 5.2, abs(v_world_pos.z + trail_warp_z));
	float trail_mask = smoothstep(0.12, 0.94, max(tr_x, tr_z) + (detail_n - 0.5) * 0.25);

	// Clareira rochosa musgosa central + manchas organicas de musgo na mata
	float center_mask = 1.0 - smoothstep(8.5, 14.5, length(v_world_pos.xz));
	float moss_mask = clamp(max(center_mask * 0.85, smoothstep(0.56, 0.82, macro_n) * (1.0 - trail_mask * 0.7)), 0.0, 1.0);

	vec3 c_leaves = texture(leaves_albedo, uv_l).rgb * vec3(0.68, 0.76, 0.57);
	vec3 n_leaves = texture(leaves_normal, uv_l).rgb;
	float r_leaves = texture(leaves_rough, uv_l).r;

	vec3 c_mud = texture(mud_albedo, uv_m).rgb * vec3(0.84, 0.74, 0.62);
	vec3 n_mud = texture(mud_normal, uv_m).rgb;
	float r_mud = texture(mud_rough, uv_m).r;

	vec3 c_moss = texture(moss_albedo, uv_l).rgb * vec3(0.61, 0.71, 0.58);
	vec3 n_moss = texture(moss_normal, uv_l).rgb;
	float r_moss = texture(moss_rough, uv_l).r;

	vec3 col = mix(c_leaves, c_mud, trail_mask);
	vec3 nor = mix(n_leaves, n_mud, trail_mask);
	float rough = mix(r_leaves, r_mud, trail_mask);

	col = mix(col, c_moss, moss_mask);
	nor = mix(nor, n_moss, moss_mask);
	rough = mix(rough, r_moss, moss_mask);

	float near_detail = 1.0 - smoothstep(5.0, 17.0, distance(v_world_pos, CAMERA_POSITION_WORLD));
	if (near_detail > 0.0) {
		vec2 fine_uv = v_world_pos.xz * 1.05;
		vec3 fine_nor = mix(texture(leaves_normal, fine_uv).rgb, texture(mud_normal, fine_uv).rgb, trail_mask);
		fine_nor = mix(fine_nor, texture(moss_normal, fine_uv).rgb, moss_mask);
		nor = mix(nor, fine_nor, near_detail * 0.41);
	}
	float cavities = (1.0 - trail_mask) * (0.07 + moss_mask * 0.10) * (1.0 - detail_n);
	col *= 0.83 + detail_n * 0.26;

	ALBEDO = col;
	NORMAL_MAP = nor;
	NORMAL_MAP_DEPTH = mix(0.60, 0.87, near_detail);
	ROUGHNESS = clamp(rough + 0.06, 0.57, 0.98);
	AO = 1.0 - cavities;
	METALLIC = 0.02;
}
