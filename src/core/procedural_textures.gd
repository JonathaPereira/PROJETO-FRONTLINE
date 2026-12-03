class_name ProceduralTextures
extends RefCounted
## Gerador leve e determinístico de texturas PBR procedurais (Albedo, Normal e Roughness)
## usando FastNoiseLite com cache em memória. Desativado automaticamente em modo headless.

static var _cache: Dictionary = {}


static func _is_headless() -> bool:
	return DisplayServer.get_name().to_lower().contains("headless")


static func get_noise_textures(
	cache_key: StringName,
	seed_value: int,
	frequency: float,
	base_color: Color,
	dark_color: Color,
	normal_bump: float = 2.4,
	size: int = 128
) -> Dictionary:
	if _cache.has(cache_key):
		return _cache[cache_key]

	if _is_headless():
		var empty_res := {"albedo": null, "normal": null, "roughness": null}
		_cache[cache_key] = empty_res
		return empty_res

	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 4
	noise.fractal_lacunarity = 2.1

	var img_height: Image = noise.get_seamless_image(size, size, false, false, 0.15)
	var img_albedo := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var img_rough := Image.create(size, size, false, Image.FORMAT_L8)

	for y: int in range(size):
		for x: int in range(size):
			var h: float = img_height.get_pixel(x, y).r
			var c: Color = dark_color.lerp(base_color, clampf(h, 0.0, 1.0))
			img_albedo.set_pixel(x, y, c)
			var r_val: float = clampf(0.45 + (1.0 - h) * 0.50, 0.0, 1.0)
			img_rough.set_pixel(x, y, Color(r_val, r_val, r_val, 1.0))

	var img_normal: Image = img_height.duplicate()
	img_normal.bump_map_to_normal_map(normal_bump)

	img_albedo.generate_mipmaps()
	img_normal.generate_mipmaps()
	img_rough.generate_mipmaps()

	var result := {
		"albedo": ImageTexture.create_from_image(img_albedo),
		"normal": ImageTexture.create_from_image(img_normal),
		"roughness": ImageTexture.create_from_image(img_rough),
	}
	_cache[cache_key] = result
	return result


static func create_pbr_material(
	cache_key: StringName,
	base_color: Color,
	dark_color: Color,
	seed_value: int,
	frequency: float,
	metallic: float = 0.0,
	roughness: float = 0.85,
	normal_scale: float = 0.9,
	uv_scale: Vector3 = Vector3.ONE
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE if not _is_headless() else base_color
	mat.metallic = metallic
	mat.roughness = roughness
	mat.uv1_scale = uv_scale
	mat.uv1_triplanar = true

	var maps: Dictionary = get_noise_textures(
		cache_key,
		seed_value,
		frequency,
		base_color,
		dark_color
	)
	if maps.get("albedo") != null:
		mat.albedo_texture = maps["albedo"]
		mat.normal_enabled = true
		mat.normal_texture = maps["normal"]
		mat.normal_scale = normal_scale
		mat.roughness_texture = maps["roughness"]
	return mat
