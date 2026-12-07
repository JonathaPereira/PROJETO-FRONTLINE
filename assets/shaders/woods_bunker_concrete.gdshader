shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D concrete_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D moss_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rough_tex : filter_linear_mipmap, repeat_enable;
varying vec3 world_pos;
varying vec3 world_normal;

vec3 tri_rgb(sampler2D tex, vec3 p, vec3 blend) {
	return texture(tex, p.zy).rgb * blend.x + texture(tex, p.xz).rgb * blend.y + texture(tex, p.xy).rgb * blend.z;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec3 blend = pow(abs(n), vec3(6.0));
	blend /= max(dot(blend, vec3(1.0)), 0.001);
	vec3 concrete = tri_rgb(concrete_tex, world_pos * 0.41, blend);
	vec3 moss = tri_rgb(moss_tex, world_pos * 0.48, blend);
	float mottling = sin(world_pos.x * 1.47 + sin(world_pos.y * 1.9) + cos(world_pos.z * 1.38)) * 0.13;
	mottling += sin(world_pos.z * 0.86 + world_pos.y * 2.3 - world_pos.x) * 0.13;
	float seepage = smoothstep(7.8, 10.8, world_pos.y) * 0.26;
	float moisture = smoothstep(0.17, 0.65, max(n.y, 0.0) * 0.60 + mottling + seepage + (0.35 - concrete.r) * 0.70);
	ALBEDO = mix(concrete * vec3(0.77, 0.78, 0.69), moss * vec3(0.72, 0.88, 0.54), moisture);
	ROUGHNESS = mix(tri_rgb(rough_tex, world_pos * 0.41, blend).r, 0.90, moisture);
}
