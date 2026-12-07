class_name MainMenuBackdrop3D
extends Node3D
## Cenário 3D atmosférico da Tela Inicial (Floresta com Bunker em Concreto Musgoso).
## Usa CameraAttributesPractical com Depth of Field (dof_blur_far_enabled = true)
## para destacar o menu tático sem exibir armas nem HUD de gameplay (zero OmniLight3D).

const BROADLEAF_TREE := "res://assets/models/nature/woods_tree/woods_tree.glb"
const PINE_TREE := "res://assets/models/nature/pine_sapling_small/pine_sapling_small_1k.gltf"
const FERN_MODEL := "res://assets/models/nature/fern_02/fern_02_1k.gltf"
const SHRUB_MODEL := "res://assets/models/nature/shrub_02/shrub_02_1k.gltf"
const ROCK_MODEL := "res://assets/models/nature/rock_07/rock_07_1k.gltf"
const DEAD_TRUNK := "res://assets/models/nature/dead_tree_trunk/dead_tree_trunk_1k.gltf"
const LAMP_MODEL := "res://assets/models/environment/hanging_industrial_lamp/hanging_industrial_lamp_1k.gltf"
const PIPES_MODEL := "res://assets/models/environment/modular_industrial_pipes_01/modular_industrial_pipes_01_1k.gltf"

@onready var camera_3d: Camera3D = $MenuCamera
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var scene_root: Node3D = $SceneRoot

var _time: float = 0.0
var _base_cam_pos: Vector3 = Vector3(0.55, 2.05, 5.2)
var _base_cam_rot: Vector3 = Vector3(-0.04, 0.07, 0.0)


func _ready() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		set_process(false)
		return
	_configure_camera_and_environment()
	_build_forest_bunker_scene()


func _process(delta: float) -> void:
	_time += delta
	if camera_3d != null:
		# Respiração cinematográfica bem sutil mantendo o bunker enquadrado no centro-esquerda
		camera_3d.position = _base_cam_pos + Vector3(sin(_time * 0.22) * 0.09, sin(_time * 0.31) * 0.035, 0.0)
		camera_3d.rotation = _base_cam_rot + Vector3(sin(_time * 0.18) * 0.004, cos(_time * 0.16) * 0.008, 0.0)


func _configure_camera_and_environment() -> void:
	if camera_3d != null:
		camera_3d.current = true
		camera_3d.fov = 46.0
		camera_3d.position = _base_cam_pos
		camera_3d.rotation = _base_cam_rot
		var attrs := CameraAttributesPractical.new()
		attrs.dof_blur_far_enabled = true
		attrs.dof_blur_far_distance = 11.5
		attrs.dof_blur_far_transition = 14.0
		attrs.dof_blur_near_enabled = true
		attrs.dof_blur_near_distance = 2.6
		attrs.dof_blur_near_transition = 1.8
		attrs.dof_blur_amount = 0.085
		attrs.exposure_multiplier = 1.05
		camera_3d.attributes = attrs

	if world_env != null:
		var env := Environment.new()
		env.background_mode = Environment.BG_SKY
		var sky := Sky.new()
		var sky_mat := PanoramaSkyMaterial.new()
		if ResourceLoader.exists("res://assets/textures/hdri/aarfontein_dusk_1k.hdr"):
			sky_mat.panorama = load("res://assets/textures/hdri/aarfontein_dusk_1k.hdr") as Texture2D
		sky_mat.energy_multiplier = 0.72
		sky.sky_material = sky_mat
		env.sky = sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_color = Color(0.24, 0.30, 0.22)
		env.ambient_light_energy = 0.65
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = 1.08
		env.fog_enabled = true
		env.fog_light_color = Color(0.30, 0.33, 0.23)
		env.fog_light_energy = 0.85
		env.fog_sun_scatter = 0.65
		env.fog_density = 0.011
		env.glow_enabled = true
		env.glow_intensity = 0.45
		env.glow_bloom = 0.16
		env.ssao_enabled = true
		env.ssao_radius = 1.4
		env.ssao_intensity = 1.15
		world_env.environment = env


func _build_forest_bunker_scene() -> void:
	if scene_root == null:
		return

	var mat_ground := AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/forest_leaves_02",
		"forest_leaves_02",
		Color(0.58, 0.56, 0.46),
		0.0,
		0.94,
		Vector3(0.32, 0.32, 0.32)
	)
	var mat_concrete := AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/brushed_concrete_03",
		"brushed_concrete_03",
		Color(0.56, 0.57, 0.50),
		0.04,
		0.90,
		Vector3(0.38, 0.38, 0.38)
	)
	var mat_moss := AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/mossy_rock",
		"mossy_rock",
		Color(0.44, 0.54, 0.36),
		0.0,
		0.94,
		Vector3(0.35, 0.35, 0.35)
	)
	var mat_dark_concrete := AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/brushed_concrete_03",
		"brushed_concrete_03",
		Color(0.26, 0.27, 0.25),
		0.06,
		0.92,
		Vector3(0.45, 0.45, 0.45)
	)
	var mat_steel := AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/metal_plate_02",
		"metal_plate_02",
		Color(0.24, 0.25, 0.26),
		0.76,
		0.48,
		Vector3(0.7, 0.7, 0.7)
	)
	var mat_warm_bulb := StandardMaterial3D.new()
	mat_warm_bulb.albedo_color = Color(1.0, 0.88, 0.64)
	mat_warm_bulb.emission_enabled = true
	mat_warm_bulb.emission = Color(1.0, 0.72, 0.30)
	mat_warm_bulb.emission_energy_multiplier = 4.6

	# 1. Solo orgânico da floresta (sem faixa retangular dura; vegetação molda a trilha)
	_add_box(scene_root, "ForestFloor", Vector3(0.0, -0.35, -10.0), Vector3(84.0, 0.7, 84.0), mat_ground)

	# 2. Bunker de concreto envelhecido coberto de musgo semi-enterrado na encosta
	var bunker := Node3D.new()
	bunker.name = "ForestBunker"
	bunker.position = Vector3(-0.35, 0.0, -6.2)
	scene_root.add_child(bunker)

	# Fachada esquerda, direita, contrafortes chanfrados e lintel superior robusto
	_add_box(bunker, "FacadeLeft", Vector3(-4.15, 2.10, 0.0), Vector3(4.9, 4.2, 1.5), mat_concrete)
	_add_box(bunker, "FacadeRight", Vector3(4.15, 2.10, 0.0), Vector3(4.9, 4.2, 1.5), mat_concrete)
	_add_box(bunker, "FacadeLintel", Vector3(0.0, 3.78, 0.0), Vector3(3.6, 1.25, 1.65), mat_concrete)
	_add_box(bunker, "ButtressLeft", Vector3(-3.35, 1.65, 0.65), Vector3(0.65, 3.4, 0.72), mat_concrete)
	_add_box(bunker, "ButtressRight", Vector3(3.35, 1.65, 0.65), Vector3(0.65, 3.4, 0.72), mat_concrete)
	_add_box(bunker, "SillStep", Vector3(0.0, 0.04, 0.35), Vector3(3.65, 0.12, 1.25), mat_dark_concrete)

	# Moldura recuada do portal de entrada do bunker
	_add_box(bunker, "PortalFrameLeft", Vector3(-1.62, 1.68, 0.42), Vector3(0.46, 3.36, 0.85), mat_dark_concrete)
	_add_box(bunker, "PortalFrameRight", Vector3(1.62, 1.68, 0.42), Vector3(0.46, 3.36, 0.85), mat_dark_concrete)
	_add_box(bunker, "PortalFrameTop", Vector3(0.0, 3.24, 0.42), Vector3(3.7, 0.44, 0.90), mat_dark_concrete)
	_add_box(bunker, "PortalSteelTrim", Vector3(0.0, 3.04, 0.72), Vector3(3.02, 0.12, 0.18), mat_steel)

	# Laje musgosa no topo do bunker + aterro lateral
	_add_box(bunker, "BunkerRoofSlab", Vector3(0.0, 4.48, -4.8), Vector3(13.8, 0.82, 11.4), mat_moss)
	_add_box(bunker, "EarthMoundLeft", Vector3(-7.6, 2.0, -5.2), Vector3(4.8, 4.2, 11.0), mat_moss)
	_add_box(bunker, "EarthMoundRight", Vector3(7.6, 2.0, -5.2), Vector3(4.8, 4.2, 11.0), mat_moss)

	# Corredor interno profundo (12m) com piso, paredes, teto, tubulações e 2 pontos quentes (SpotLight3D)
	_add_box(bunker, "CorridorFloor", Vector3(0.0, -0.05, -6.2), Vector3(3.4, 0.16, 13.0), mat_dark_concrete)
	_add_box(bunker, "CorridorCeiling", Vector3(0.0, 3.25, -6.2), Vector3(3.6, 0.25, 13.0), mat_dark_concrete)
	_add_box(bunker, "CorridorWallL", Vector3(-1.65, 1.65, -6.2), Vector3(0.32, 3.3, 13.0), mat_dark_concrete)
	_add_box(bunker, "CorridorWallR", Vector3(1.65, 1.65, -6.2), Vector3(0.32, 3.3, 13.0), mat_dark_concrete)
	_add_box(bunker, "CorridorBack", Vector3(0.0, 1.65, -12.6), Vector3(3.5, 3.3, 0.4), mat_dark_concrete)

	# Cabos/vigas penduradas na boca do corredor igual ao mockup
	for cable_spec: Dictionary in [
		{"pos": Vector3(-0.55, 2.86, -0.35), "size": Vector3(1.45, 0.05, 0.05), "rot": Vector3(0.0, 0.12, -0.22)},
		{"pos": Vector3(0.48, 2.74, -0.55), "size": Vector3(1.55, 0.045, 0.045), "rot": Vector3(0.0, -0.08, 0.18)},
		{"pos": Vector3(-0.15, 2.66, -1.15), "size": Vector3(1.85, 0.04, 0.04), "rot": Vector3(0.0, 0.05, -0.10)},
	]:
		var cb := _add_box(bunker, "Cable", cable_spec["pos"] as Vector3, cable_spec["size"] as Vector3, mat_steel)
		cb.rotation = cable_spec["rot"] as Vector3

	# Tubulação industrial dentro do corredor
	_attach_prop(bunker, PIPES_MODEL, Vector3(1.18, 2.72, -3.2), Vector3(0.95, 0.55, 4.2), PI * 0.5)

	# 2 Luminárias pendentes quentes no corredor (apenas SpotLight3D + bulbo emissivo, ZERO OmniLight3D)
	for lamp_z: float in [-2.6, -7.4]:
		_attach_prop(bunker, LAMP_MODEL, Vector3(-0.95, 2.55, lamp_z), Vector3(0.55, 0.55, 0.55), 0.0)
		var bulb := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.09
		sph.height = 0.18
		bulb.mesh = sph
		bulb.material_override = mat_warm_bulb
		bulb.position = Vector3(-0.95, 2.38, lamp_z)
		bunker.add_child(bulb)

		var spot := SpotLight3D.new()
		spot.light_color = Color(1.0, 0.72, 0.34)
		spot.light_energy = 5.2
		spot.spot_range = 10.5
		spot.spot_angle = 68.0
		spot.spot_attenuation = 1.35
		spot.shadow_enabled = false
		spot.position = Vector3(-0.78, 2.48, lamp_z)
		spot.rotation_degrees = Vector3(-76.0, -14.0, 0.0)
		bunker.add_child(spot)

	# 3. Floresta densa realista (árvores altas visíveis logo atrás do bunker + samambaias/arbustos densos)
	var tree_specs: Array[Dictionary] = [
		{"pos": Vector3(-6.2, -0.2, -4.6), "size": Vector3(4.8, 12.5, 4.8), "yaw": 0.4, "path": BROADLEAF_TREE},
		{"pos": Vector3(-3.8, 3.6, -7.8), "size": Vector3(5.2, 13.8, 5.2), "yaw": 1.2, "path": BROADLEAF_TREE},
		{"pos": Vector3(-1.5, 3.8, -9.0), "size": Vector3(5.4, 14.2, 5.4), "yaw": 2.4, "path": BROADLEAF_TREE},
		{"pos": Vector3(1.1, 3.8, -8.4), "size": Vector3(5.2, 14.0, 5.2), "yaw": 0.6, "path": BROADLEAF_TREE},
		{"pos": Vector3(3.4, 3.6, -8.2), "size": Vector3(5.0, 13.8, 5.0), "yaw": 0.9, "path": BROADLEAF_TREE},
		{"pos": Vector3(6.2, -0.2, -5.0), "size": Vector3(5.2, 13.5, 5.2), "yaw": 3.1, "path": BROADLEAF_TREE},
		{"pos": Vector3(8.2, -0.2, -1.6), "size": Vector3(4.8, 12.2, 4.8), "yaw": 1.8, "path": BROADLEAF_TREE},
		{"pos": Vector3(-8.4, -0.2, -1.0), "size": Vector3(4.8, 12.5, 4.8), "yaw": 2.1, "path": BROADLEAF_TREE},
		{"pos": Vector3(-5.2, 0.0, -13.5), "size": Vector3(5.8, 15.5, 5.8), "yaw": 0.2, "path": PINE_TREE},
		{"pos": Vector3(4.8, 0.0, -13.2), "size": Vector3(5.6, 15.0, 5.6), "yaw": 2.7, "path": PINE_TREE},
		{"pos": Vector3(-0.2, 3.6, -13.8), "size": Vector3(6.0, 16.0, 6.0), "yaw": 1.5, "path": BROADLEAF_TREE},
		{"pos": Vector3(-2.6, 3.7, -12.2), "size": Vector3(5.4, 14.8, 5.4), "yaw": 2.9, "path": PINE_TREE},
		{"pos": Vector3(2.4, 3.7, -11.8), "size": Vector3(5.4, 14.6, 5.4), "yaw": 1.1, "path": PINE_TREE},
		{"pos": Vector3(-10.5, 0.0, -9.8), "size": Vector3(5.5, 14.0, 5.5), "yaw": 0.7, "path": PINE_TREE},
		{"pos": Vector3(10.2, 0.0, -9.5), "size": Vector3(5.5, 14.0, 5.5), "yaw": 1.9, "path": PINE_TREE},
	]
	for ts: Dictionary in tree_specs:
		_attach_prop(scene_root, str(ts["path"]), ts["pos"] as Vector3, ts["size"] as Vector3, float(ts["yaw"]))

	# Rochas e troncos caídos nas laterais do bunker + rochas musgosas quebrando a linha do teto
	for rock_spec: Dictionary in [
		{"pos": Vector3(-5.2, -0.1, -3.4), "size": Vector3(2.4, 1.5, 2.1), "yaw": 0.6, "path": ROCK_MODEL},
		{"pos": Vector3(4.8, -0.1, -3.1), "size": Vector3(2.8, 1.8, 2.3), "yaw": 2.1, "path": ROCK_MODEL},
		{"pos": Vector3(-3.6, 4.3, -6.0), "size": Vector3(2.4, 1.1, 1.8), "yaw": 1.2, "path": ROCK_MODEL},
		{"pos": Vector3(2.8, 4.25, -6.1), "size": Vector3(2.6, 1.15, 1.9), "yaw": 2.6, "path": ROCK_MODEL},
		{"pos": Vector3(3.4, -0.05, 0.8), "size": Vector3(2.6, 0.85, 1.1), "yaw": 0.55, "path": DEAD_TRUNK},
	]:
		_attach_prop(scene_root, str(rock_spec["path"]), rock_spec["pos"] as Vector3, rock_spec["size"] as Vector3, float(rock_spec["yaw"]))

	# Vegetação luxuriante cobrindo o primeiro plano, bordas da trilha e derramando sobre a borda do bunker
	var rng := RandomNumberGenerator.new()
	rng.seed = 202607
	var foliage_spots: Array[Vector3] = [
		# Primeiro plano esquerdo e direito (enquadramento orgânico na base da câmera)
		Vector3(-2.4, 0.0, 3.2), Vector3(-1.3, 0.0, 3.5), Vector3(-0.7, 0.0, 2.8),
		Vector3(1.1, 0.0, 3.3), Vector3(2.1, 0.0, 3.1), Vector3(3.1, 0.0, 2.7),
		Vector3(-3.1, 0.0, 1.9), Vector3(-1.7, 0.0, 2.1), Vector3(1.4, 0.0, 2.2), Vector3(2.7, 0.0, 1.6),
		Vector3(-3.8, 0.0, 0.4), Vector3(-2.1, 0.0, 0.6), Vector3(-1.6, 0.0, -0.8),
		Vector3(1.7, 0.0, 0.4), Vector3(2.3, 0.0, -0.9), Vector3(3.8, 0.0, 0.1),
		Vector3(-4.2, 0.0, -2.1), Vector3(-2.6, 0.0, -2.5), Vector3(-1.9, 0.0, -4.4),
		Vector3(2.1, 0.0, -2.4), Vector3(3.4, 0.0, -2.1), Vector3(1.8, 0.0, -4.5),
		Vector3(-3.2, 0.0, -4.3), Vector3(3.1, 0.0, -4.2), Vector3(-4.6, 0.0, -4.6), Vector3(4.5, 0.0, -4.5),
		# Topo musgoso do bunker com folhagem abundante quebrando o contorno reto
		Vector3(-5.2, 4.35, -5.5), Vector3(-4.1, 4.35, -5.4), Vector3(-3.0, 4.35, -5.5),
		Vector3(-2.0, 4.35, -5.4), Vector3(-1.0, 4.35, -5.5), Vector3(0.0, 4.35, -5.4),
		Vector3(1.0, 4.35, -5.5), Vector3(2.1, 4.35, -5.4), Vector3(3.2, 4.35, -5.5),
		Vector3(4.4, 4.35, -5.4), Vector3(-2.6, 4.45, -6.9), Vector3(-0.4, 4.45, -7.1), Vector3(1.9, 4.45, -7.0),
	]
	for i: int in range(foliage_spots.size()):
		var p: Vector3 = foliage_spots[i]
		var mdl: String = FERN_MODEL if (i % 3 != 0) else SHRUB_MODEL
		var h: float = rng.randf_range(0.95, 1.75)
		_attach_prop(scene_root, mdl, p, Vector3(h * 1.45, h, h * 1.45), rng.randf_range(0.0, TAU))


func _add_box(parent: Node3D, node_name: String, pos: Vector3, sz: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _attach_prop(parent: Node3D, path: String, pos: Vector3, sz: Vector3, yaw: float) -> void:
	if not ResourceLoader.exists(path):
		return
	var holder := Node3D.new()
	holder.position = pos
	parent.add_child(holder)
	AssetSwapHelper.attach_fitted_model(holder, path, sz, true, yaw, 0.0, false)
