shader_type spatial;
render_mode blend_mix, cull_disabled, specular_schlick_ggx;

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;

uniform vec3 shallow_color : source_color = vec3(0.04, 0.44, 0.50);
uniform vec3 deep_color : source_color = vec3(0.01, 0.11, 0.21);
uniform vec3 sky_reflect_color : source_color = vec3(0.28, 0.52, 0.66);
uniform vec3 foam_color : source_color = vec3(0.86, 0.95, 0.98);

uniform float wave_amp : hint_range(0.0, 0.25) = 0.055;
uniform float wave_speed : hint_range(0.1, 3.0) = 1.10;
uniform float beers_law : hint_range(0.2, 4.0) = 1.05;
uniform float refraction_strength : hint_range(0.0, 0.08) = 0.028;
uniform float foam_distance : hint_range(0.1, 2.0) = 0.68;
uniform float surface_roughness : hint_range(0.01, 0.5) = 0.09;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.52;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.06 + vec2(13.7, 8.3);
		a *= 0.48;
	}
	return v;
}

float wave_height(vec2 xz, float t) {
	float w1 = sin(xz.x * 0.68 + xz.y * 0.42 + t * 1.45) * 0.44;
	float w2 = cos(xz.x * 0.37 - xz.y * 0.84 + t * 1.18) * 0.36;
	float w3 = sin((xz.x - xz.y) * 1.28 - t * 1.95) * 0.20;
	return (w1 + w2 + w3) * wave_amp;
}

float detail_wave(vec2 wp, float t) {
	float a = fbm(wp * 0.55 + vec2(t * 0.16, -t * 0.11));
	float b = fbm(wp * 1.45 - vec2(t * 0.22, t * 0.18));
	float c = sin(wp.x * 2.4 + wp.y * 1.8 + t * 2.4) * 0.12;
	return a * 0.58 + b * 0.34 + c;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += wave_height(wp.xz, TIME * wave_speed);
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME * wave_speed;
	vec2 wp = v_world_pos.xz;

	// Normais analíticas nítidas de ondas cruzadas (marolas orgânicas realistas)
	float eps = 0.09;
	float h0 = detail_wave(wp, t);
	float hx = detail_wave(wp + vec2(eps, 0.0), t);
	float hz = detail_wave(wp + vec2(0.0, eps), t);

	vec3 n_world = normalize(vec3((h0 - hx) * 3.4, 1.0, (h0 - hz) * 3.4));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);

	// Profundidade real da água entre superfície e leito/rampas/rochas (Godot 4 Reversed-Z compatível)
	float raw_depth = texture(depth_texture, SCREEN_UV).x;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth);
	vec4 view_pos = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view_pos.xyz /= max(abs(view_pos.w), 0.0001);
	float water_depth = max(0.05, VERTEX.z - view_pos.z);

	// Refração nítida da cena submersa (rampas, leito arenoso, rochas e inimigos)
	vec2 refr_uv = clamp(SCREEN_UV + n_world.xz * refraction_strength * clamp(water_depth * 0.55, 0.12, 1.0), vec2(0.002), vec2(0.998));
	vec3 under_col = texture(screen_texture, refr_uv).rgb;

	// Absorção Beer-Lambert: turquesa cristalino nas bordas -> azul oceânico profundo
	float depth_blend = 1.0 - exp(-water_depth * beers_law);
	float depth_pow = clamp(pow(depth_blend, 1.15), 0.0, 1.0);
	vec3 water_tint = mix(shallow_color, deep_color, depth_pow);

	// Caustics sutis no fundo raso
	float caustic = pow(clamp(fbm(wp * 1.9 + vec2(t * 0.30, -t * 0.22)), 0.0, 1.0), 3.2);
	vec3 refracted = under_col * mix(vec3(0.92, 0.98, 1.0), shallow_color * 1.55, clamp(depth_blend * 0.78, 0.0, 1.0));
	refracted += vec3(0.18, 0.68, 0.76) * caustic * (1.0 - depth_pow) * 0.36;

	vec3 body_col = mix(refracted, water_tint, clamp(0.24 + depth_pow * 0.68, 0.0, 0.92));

	// Reflexo Fresnel calibrado (não estoura em branco)
	float ndotv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 3.6);
	vec3 col = mix(body_col, sky_reflect_color, clamp(fresnel * 0.44, 0.0, 0.46));

	// Espuma orgânica animada de contato com ilha, rampas, paredes e rochas costeiras
	float foam_noise = fbm(wp * 2.2 + vec2(t * 0.18, -t * 0.14));
	float shore_factor = 1.0 - smoothstep(0.03, foam_distance, water_depth);
	float foam_mask = smoothstep(0.30, 0.68, shore_factor + (foam_noise - 0.40) * 0.58) * shore_factor;
	float crest_foam = smoothstep(0.68, 0.88, h0) * 0.24;
	float total_foam = clamp(foam_mask * 0.90 + crest_foam, 0.0, 0.94);

	col = mix(col, foam_color, total_foam);

	ALBEDO = col;
	ROUGHNESS = mix(surface_roughness, 0.58, total_foam);
	METALLIC = 0.02;
	SPECULAR = 0.75;
	ALPHA = clamp(0.55 + depth_pow * 0.38 + total_foam * 0.28, 0.48, 0.97);
}
