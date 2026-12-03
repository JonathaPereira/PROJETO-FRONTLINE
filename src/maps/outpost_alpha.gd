class_name OutpostAlphaMap
extends Node3D
## Mapa experimental amplo (100m x 100m) com texturas PBR procedurais (FastNoiseLite),
## 12 bases físicas de torreta, contêineres industriais, coberturas militares e navmesh Jolt.

const LAYER_WORLD_STATIC: int = 1
const LAYER_COVER: int = 2

const TERRAIN_SHADER: Shader = preload("res://assets/shaders/desert_terrain.gdshader")
const FOREST_TERRAIN_SHADER: Shader = preload("res://assets/shaders/forest_terrain.gdshader")
const HAZARD_SHADER: Shader = preload("res://assets/shaders/hazard_metal.gdshader")
const WATER_SHADER: Shader = preload("res://assets/shaders/water_surface.gdshader")
const LAVA_SHADER: Shader = preload("res://assets/shaders/lava_hazard.gdshader")

var core_spawn_position: Vector3 = Vector3.ZERO
var player_spawn_points: Array[Vector3] = [
	Vector3(-5.0, 0.0, -5.0),
	Vector3(5.0, 0.0, -5.0),
	Vector3(-5.0, 0.0, 5.0),
	Vector3(5.0, 0.0, 5.0),
]
var enemy_spawn_points: Array[Vector3] = [
	Vector3(0.0, 0.0, -43.0),
	Vector3(0.0, 0.0, 43.0),
	Vector3(-43.0, 0.0, 0.0),
	Vector3(43.0, 0.0, 0.0),
]

## 12 bases físicas estratégicas para snap magnético de torretas e barreiras.
var turret_pad_positions: Array[Vector3] = [
	Vector3(-5.0, 0.0, -13.0),
	Vector3(5.0, 0.0, -13.0),
	Vector3(-5.0, 0.0, 13.0),
	Vector3(5.0, 0.0, 13.0),
	Vector3(-7.0, 0.0, -23.0),
	Vector3(7.0, 0.0, 23.0),
	Vector3(-21.0, 0.0, -9.0),
	Vector3(21.0, 0.0, 9.0),
	Vector3(7.0, 0.0, -35.0),
	Vector3(-7.0, 0.0, 35.0),
	Vector3(-35.0, 0.0, 7.0),
	Vector3(35.0, 0.0, -7.0),
]

## 6 pontos táticos nos setores externos para drops de suprimentos (+Sucata / +HP).
var supply_drop_positions: Array[Vector3] = [
	Vector3(-28.0, 0.0, -16.0),
	Vector3(28.0, 0.0, -16.0),
	Vector3(-28.0, 0.0, 16.0),
	Vector3(28.0, 0.0, 16.0),
	Vector3(0.0, 0.0, -32.0),
	Vector3(0.0, 0.0, 32.0),
]

@export var layout_variant: StringName = &"outpost_alpha"

var map_half_extent: float = 50.0
var player_speed_multiplier: float = 1.0
var player_dash_cd_multiplier: float = 1.0
var enemy_speed_multiplier: float = 1.0
var elevated_decks: Array[Dictionary] = []
var skybridges: Array[Dictionary] = []
var static_obstacle_rects: Array[Rect2] = []
var hazard_zones: Array[HazardZone] = []

@onready var navigation_region: NavigationRegion3D = $NavigationRegion3D
@onready var geometry_root: Node3D = $NavigationRegion3D/GeometryRoot
@onready var world_environment: WorldEnvironment = get_node_or_null("WorldEnvironment")
@onready var main_sun_light: DirectionalLight3D = get_node_or_null("DirectionalLight3D")
@onready var fill_light: DirectionalLight3D = get_node_or_null("FillLight3D")


func _ready() -> void:
	_build_variant_geometry()
	_apply_biome_atmosphere(layout_variant)
	_configure_and_bake_navigation()


func apply_layout_variant(variant_id: StringName) -> void:
	layout_variant = variant_id
	if geometry_root != null:
		for child: Node in geometry_root.get_children():
			geometry_root.remove_child(child)
			child.queue_free()
	hazard_zones.clear()
	_build_variant_geometry()
	_apply_biome_atmosphere(layout_variant)
	_configure_and_bake_navigation()


func _build_variant_geometry() -> void:
	match layout_variant:
		&"canyon_depot":
			_build_canyon_depot_geometry()
		&"coastal_rig":
			_build_coastal_rig_geometry()
		&"dense_forest":
			_build_dense_forest_geometry()
		&"lava_caldera":
			_build_lava_caldera_geometry()
		_:
			_build_map_geometry()


func _build_map_geometry() -> void:
	static_obstacle_rects.clear()
	elevated_decks.clear()
	skybridges.clear()
	map_half_extent = 50.0
	player_speed_multiplier = 1.0
	player_dash_cd_multiplier = 1.0
	enemy_speed_multiplier = 1.0
	enemy_spawn_points = [
		Vector3(0.0, 0.0, -43.0),
		Vector3(0.0, 0.0, 43.0),
		Vector3(-43.0, 0.0, 0.0),
		Vector3(43.0, 0.0, 0.0),
	]
	turret_pad_positions = [
		Vector3(-5.0, 0.0, -13.0),
		Vector3(5.0, 0.0, -13.0),
		Vector3(-5.0, 0.0, 13.0),
		Vector3(5.0, 0.0, 13.0),
		Vector3(-7.0, 0.0, -23.0),
		Vector3(7.0, 0.0, 23.0),
		Vector3(-21.0, 0.0, -9.0),
		Vector3(21.0, 0.0, 9.0),
		Vector3(7.0, 0.0, -35.0),
		Vector3(-7.0, 0.0, 35.0),
		Vector3(-35.0, 0.0, 7.0),
		Vector3(35.0, 0.0, -7.0),
	]
	supply_drop_positions = [
		Vector3(-28.0, 0.0, -16.0),
		Vector3(28.0, 0.0, -16.0),
		Vector3(-28.0, 0.0, 16.0),
		Vector3(28.0, 0.0, 16.0),
		Vector3(0.0, 0.0, -32.0),
		Vector3(0.0, 0.0, 32.0),
	]

	# Chão árido + plataforma industrial do CORE via shader + texturas PBR reais
	var terrain_mat := ShaderMaterial.new()
	terrain_mat.shader = TERRAIN_SHADER
	_configure_terrain_pbr(terrain_mat)
	_create_ground_body(terrain_mat)

	# Muros industriais do perímetro externo
	var wall_mat := ShaderMaterial.new()
	wall_mat.shader = HAZARD_SHADER
	_create_wall_segment("WallNorth", Vector3(0.0, 1.7, -50.5), Vector3(102.0, 3.4, 1.5), wall_mat)
	_create_wall_segment("WallSouth", Vector3(0.0, 1.7, 50.5), Vector3(102.0, 3.4, 1.5), wall_mat)
	_create_wall_segment("WallWest", Vector3(-50.5, 1.7, 0.0), Vector3(1.5, 3.4, 102.0), wall_mat)
	_create_wall_segment("WallEast", Vector3(50.5, 1.7, 0.0), Vector3(1.5, 3.4, 102.0), wall_mat)

	# Formações rochosas com textura PBR real cliff_side + modelo boulder_01
	var rock_mat_base: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/cliff_side",
		"cliff_side",
		Color(0.85, 0.72, 0.64),
		0.03,
		0.92,
		Vector3(0.22, 0.22, 0.22)
	)
	var rock_mat_cap: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/aerial_rocks_04",
		"aerial_rocks_04",
		Color(0.70, 0.60, 0.54),
		0.04,
		0.95,
		Vector3(0.28, 0.28, 0.28)
	)

	var lane_pillars: Array[Dictionary] = [
		{"name": "SectorNW_1", "pos": Vector3(-22.0, 1.6, -22.0), "size": Vector3(10.0, 3.2, 6.0)},
		{"name": "SectorNW_2", "pos": Vector3(-16.0, 1.6, -34.0), "size": Vector3(6.0, 3.2, 8.0)},
		{"name": "SectorNE_1", "pos": Vector3(22.0, 1.6, -22.0), "size": Vector3(10.0, 3.2, 6.0)},
		{"name": "SectorNE_2", "pos": Vector3(16.0, 1.6, -34.0), "size": Vector3(6.0, 3.2, 8.0)},
		{"name": "SectorSW_1", "pos": Vector3(-22.0, 1.6, 22.0), "size": Vector3(10.0, 3.2, 6.0)},
		{"name": "SectorSW_2", "pos": Vector3(-16.0, 1.6, 34.0), "size": Vector3(6.0, 3.2, 8.0)},
		{"name": "SectorSE_1", "pos": Vector3(22.0, 1.6, 22.0), "size": Vector3(10.0, 3.2, 6.0)},
		{"name": "SectorSE_2", "pos": Vector3(16.0, 1.6, 34.0), "size": Vector3(6.0, 3.2, 8.0)},
		{"name": "FlankW_N", "pos": Vector3(-33.0, 1.5, -15.0), "size": Vector3(5.0, 3.0, 5.5)},
		{"name": "FlankW_S", "pos": Vector3(-33.0, 1.5, 15.0), "size": Vector3(5.0, 3.0, 5.5)},
		{"name": "FlankE_N", "pos": Vector3(33.0, 1.5, -15.0), "size": Vector3(5.0, 3.0, 5.5)},
		{"name": "FlankE_S", "pos": Vector3(33.0, 1.5, 15.0), "size": Vector3(5.0, 3.0, 5.5)},
	]
	var basalt_models: Array[String] = [
		"res://assets/models/nature/namaqualand_boulder_03/namaqualand_boulder_03_1k.gltf",
		"res://assets/models/nature/namaqualand_boulder_04/namaqualand_boulder_04_1k.gltf",
		"res://assets/models/nature/rock_07/rock_07_1k.gltf",
		"res://assets/models/nature/rock_09/rock_09_1k.gltf",
		"res://assets/models/nature/rock_moss_set_01/rock_moss_set_01_1k.gltf",
	]
	for idx_lp: int in range(lane_pillars.size()):
		var item: Dictionary = lane_pillars[idx_lp]
		_create_rock_formation(
			item["name"],
			item["pos"],
			item["size"],
			rock_mat_base,
			rock_mat_cap,
			basalt_models[idx_lp % basalt_models.size()],
			Color(0.46, 0.48, 0.52)
		)

	# Contêineres de carga, depósitos de combustível e antenas nos setores externos
	var cargo_mat_olive: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/container_side",
		"container_side",
		Color(0.62, 0.72, 0.58),
		0.45,
		0.62,
		Vector3(0.35, 0.35, 0.35)
	)
	var cargo_mat_amber: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/container_side",
		"container_side",
		Color(0.95, 0.70, 0.42),
		0.42,
		0.58,
		Vector3(0.35, 0.35, 0.35)
	)
	var cargo_trim := StandardMaterial3D.new()
	cargo_trim.albedo_color = Color(0.16, 0.19, 0.23)
	cargo_trim.metallic = 0.72
	cargo_trim.roughness = 0.38

	var props: Array[Dictionary] = [
		{"name": "CargoNW", "pos": Vector3(-30.0, 1.3, -29.0), "size": Vector3(5.4, 2.6, 2.6), "mat": cargo_mat_olive},
		{"name": "CargoNE", "pos": Vector3(30.0, 1.3, -29.0), "size": Vector3(5.4, 2.6, 2.6), "mat": cargo_mat_amber},
		{"name": "CargoSW", "pos": Vector3(-30.0, 1.3, 29.0), "size": Vector3(5.4, 2.6, 2.6), "mat": cargo_mat_amber},
		{"name": "CargoSE", "pos": Vector3(30.0, 1.3, 29.0), "size": Vector3(5.4, 2.6, 2.6), "mat": cargo_mat_olive},
		{"name": "FuelDepotN", "pos": Vector3(-12.0, 1.0, -40.0), "size": Vector3(3.6, 2.0, 2.2), "mat": cargo_mat_amber},
		{"name": "FuelDepotS", "pos": Vector3(12.0, 1.0, 40.0), "size": Vector3(3.6, 2.0, 2.2), "mat": cargo_mat_olive},
		{"name": "RadarW", "pos": Vector3(-40.0, 1.0, 14.0), "size": Vector3(2.4, 2.0, 3.6), "mat": cargo_mat_olive},
		{"name": "RadarE", "pos": Vector3(40.0, 1.0, -14.0), "size": Vector3(2.4, 2.0, 3.6), "mat": cargo_mat_amber},
	]
	for p: Dictionary in props:
		_create_industrial_container(p["name"], p["pos"], p["size"], p["mat"], cargo_trim)

	# Barricadas táticas militares (layer 2: cover) bloqueando tiros e linha de visão
	var cover_mat := ShaderMaterial.new()
	cover_mat.shader = HAZARD_SHADER
	var cover_accent := StandardMaterial3D.new()
	cover_accent.albedo_color = Color(0.18, 0.72, 0.95, 1.0)
	cover_accent.emission_enabled = true
	cover_accent.emission = Color(0.12, 0.60, 0.85, 1.0)
	cover_accent.emission_energy_multiplier = 1.6

	var covers: Array[Dictionary] = [
		{"name": "CoverN1", "pos": Vector3(-4.0, 0.85, -18.0), "size": Vector3(4.0, 1.7, 1.4)},
		{"name": "CoverN2", "pos": Vector3(5.0, 0.85, -28.0), "size": Vector3(4.0, 1.7, 1.4)},
		{"name": "CoverS1", "pos": Vector3(4.0, 0.85, 18.0), "size": Vector3(4.0, 1.7, 1.4)},
		{"name": "CoverS2", "pos": Vector3(-5.0, 0.85, 28.0), "size": Vector3(4.0, 1.7, 1.4)},
		{"name": "CoverW1", "pos": Vector3(-18.0, 0.85, 4.0), "size": Vector3(1.4, 1.7, 4.0)},
		{"name": "CoverW2", "pos": Vector3(-26.0, 0.85, -3.0), "size": Vector3(1.4, 1.7, 4.0)},
		{"name": "CoverE1", "pos": Vector3(18.0, 0.85, -4.0), "size": Vector3(1.4, 1.7, 4.0)},
		{"name": "CoverE2", "pos": Vector3(26.0, 0.85, 3.0), "size": Vector3(1.4, 1.7, 4.0)},
		{"name": "PlazaCoverNW", "pos": Vector3(-10.0, 0.85, -10.0), "size": Vector3(3.0, 1.7, 1.4)},
		{"name": "PlazaCoverNE", "pos": Vector3(10.0, 0.85, -10.0), "size": Vector3(3.0, 1.7, 1.4)},
		{"name": "PlazaCoverSW", "pos": Vector3(-10.0, 0.85, 10.0), "size": Vector3(3.0, 1.7, 1.4)},
		{"name": "PlazaCoverSE", "pos": Vector3(10.0, 0.85, 10.0), "size": Vector3(3.0, 1.7, 1.4)},
	]
	for item: Dictionary in covers:
		_create_tactical_barricade(item["name"], item["pos"], item["size"], cover_mat, cover_accent)

	# 12 bases físicas industriais para torretas (não bloqueiam passagem até construir)
	var pad_mat_outer: StandardMaterial3D = ProceduralTextures.create_pbr_material(
		&"turret_pad_outer",
		Color(0.20, 0.23, 0.27),
		Color(0.11, 0.13, 0.16),
		505,
		0.10,
		0.62,
		0.44,
		0.65,
		Vector3(0.5, 0.5, 0.5)
	)
	var pad_mat_led := StandardMaterial3D.new()
	pad_mat_led.albedo_color = Color(0.20, 0.85, 1.0)
	pad_mat_led.emission_enabled = true
	pad_mat_led.emission = Color(0.16, 0.72, 1.0)
	pad_mat_led.emission_energy_multiplier = 1.9

	var pad_mat_hazard := ShaderMaterial.new()
	pad_mat_hazard.shader = HAZARD_SHADER

	for i: int in range(turret_pad_positions.size()):
		_create_turret_pad(i + 1, turret_pad_positions[i], pad_mat_outer, pad_mat_hazard, pad_mat_led)

	# Torres de iluminação perimetrais nos cantos externos da praça
	for corner: Vector3 in [
		Vector3(-8.4, 0.0, -8.4),
		Vector3(8.4, 0.0, -8.4),
		Vector3(-8.4, 0.0, 8.4),
		Vector3(8.4, 0.0, 8.4),
	]:
		_create_perimeter_beacon(corner)

	# Anéis luminosos vermelhos nos 4 pontos de spawn inimigos
	var spawn_ring_mat := StandardMaterial3D.new()
	spawn_ring_mat.albedo_color = Color(0.95, 0.18, 0.16, 1.0)
	spawn_ring_mat.emission_enabled = true
	spawn_ring_mat.emission = Color(0.9, 0.15, 0.12, 1.0)
	spawn_ring_mat.emission_energy_multiplier = 1.8
	for sp: Vector3 in enemy_spawn_points:
		_create_spawn_beacon(sp, spawn_ring_mat)

	_build_central_octagonal_plaza()
	_add_scifi_landmark_props(false)
	_add_outpost_architectural_details()
	_build_outer_landscape(false)


func _build_canyon_depot_geometry() -> void:
	static_obstacle_rects.clear()
	elevated_decks.clear()
	skybridges.clear()
	map_half_extent = 62.0
	player_speed_multiplier = 1.15
	player_dash_cd_multiplier = 0.84
	enemy_speed_multiplier = 0.90

	enemy_spawn_points = [
		Vector3(0.0, 0.0, -54.0),
		Vector3(0.0, 0.0, 54.0),
		Vector3(-54.0, 0.0, 0.0),
		Vector3(54.0, 0.0, 0.0),
	]
	turret_pad_positions = [
		# 4 Bases elevadas no 1o andar (y = 2.6m) com visao estrategica
		Vector3(-16.0, 2.6, -16.0),
		Vector3(16.0, 2.6, -16.0),
		Vector3(-16.0, 2.6, 16.0),
		Vector3(16.0, 2.6, 16.0),
		# 8 Bases no terreo protegendo a praca e avenidas (com folga das rampas Leste/Oeste)
		Vector3(-5.5, 0.0, -11.0),
		Vector3(5.5, 0.0, -11.0),
		Vector3(-5.5, 0.0, 11.0),
		Vector3(5.5, 0.0, 11.0),
		Vector3(0.0, 0.0, -30.0),
		Vector3(0.0, 0.0, 30.0),
		Vector3(-30.0, 0.0, 0.0),
		Vector3(30.0, 0.0, 0.0),
	]
	supply_drop_positions = [
		Vector3(-34.0, 0.0, -24.0),
		Vector3(34.0, 0.0, -24.0),
		Vector3(-34.0, 0.0, 24.0),
		Vector3(34.0, 0.0, 24.0),
		Vector3(0.0, 0.0, -42.0),
		Vector3(0.0, 0.0, 42.0),
	]

	var terrain_mat := ShaderMaterial.new()
	terrain_mat.shader = TERRAIN_SHADER
	_configure_terrain_pbr(terrain_mat)
	terrain_mat.set_shader_parameter("sand_light", Vector3(0.54, 0.30, 0.21))
	terrain_mat.set_shader_parameter("sand_dark", Vector3(0.32, 0.16, 0.12))
	terrain_mat.set_shader_parameter("rock_tint", Vector3(0.24, 0.14, 0.12))
	_create_ground_body(terrain_mat, Vector3(128.0, 1.0, 128.0))

	var wall_mat := ShaderMaterial.new()
	wall_mat.shader = HAZARD_SHADER
	_create_wall_segment("WallNorth", Vector3(0.0, 1.9, -62.5), Vector3(126.5, 3.8, 1.5), wall_mat)
	_create_wall_segment("WallSouth", Vector3(0.0, 1.9, 62.5), Vector3(126.5, 3.8, 1.5), wall_mat)
	_create_wall_segment("WallWest", Vector3(-62.5, 1.9, 0.0), Vector3(1.5, 3.8, 126.5), wall_mat)
	_create_wall_segment("WallEast", Vector3(62.5, 1.9, 0.0), Vector3(1.5, 3.8, 126.5), wall_mat)

	# 4 Plataformas Elevadas de 1o Andar (y = 2.6m) com rampas amplas e trilhos
	var deck_mat: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/brushed_concrete_03",
		"brushed_concrete_03",
		Color(0.62, 0.65, 0.72),
		0.40,
		0.48,
		Vector3(0.28, 0.28, 0.28)
	)
	var deck_specs: Array[Dictionary] = [
		{"name": "DeckNW", "center": Vector3(-16.0, 0.0, -16.0), "ramps": [PI * 0.5, -PI * 0.5], "open_yaws": [0.0]},
		{"name": "DeckNE", "center": Vector3(16.0, 0.0, -16.0), "ramps": [PI * 0.5, -PI * 0.5], "open_yaws": [0.0]},
		{"name": "DeckSW", "center": Vector3(-16.0, 0.0, 16.0), "ramps": [PI * 0.5, -PI * 0.5], "open_yaws": [PI]},
		{"name": "DeckSE", "center": Vector3(16.0, 0.0, 16.0), "ramps": [PI * 0.5, -PI * 0.5], "open_yaws": [PI]},
	]
	for ds: Dictionary in deck_specs:
		_create_elevated_tactical_deck(ds["name"], ds["center"], Vector2(9.6, 9.6), 2.6, ds["ramps"], deck_mat, wall_mat, ds["open_yaws"])

	# 2 Passarelas Elevadas em Arco conectando os decks Norte <-> Sul sobre as avenidas laterais (folga > 3.6m para Boss)
	_create_elevated_skybridge("SkybridgeWest", -16.0, -11.2, 11.2, 2.6, 4.0, deck_mat, wall_mat)
	_create_elevated_skybridge("SkybridgeEast", 16.0, -11.2, 11.2, 2.6, 4.0, deck_mat, wall_mat)

	var rock_mat_base: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/aerial_rocks_04",
		"aerial_rocks_04",
		Color(0.88, 0.56, 0.44),
		0.03,
		0.92,
		Vector3(0.22, 0.22, 0.22)
	)
	var rock_mat_cap: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/aerial_rocks_04",
		"aerial_rocks_04",
		Color(0.68, 0.42, 0.34),
		0.05,
		0.95,
		Vector3(0.28, 0.28, 0.28)
	)

	var canyon_pillars: Array[Dictionary] = [
		{"name": "CanyonNW_A", "pos": Vector3(-34.0, 1.8, -32.0), "size": Vector3(10.0, 3.6, 6.0)},
		{"name": "CanyonNW_B", "pos": Vector3(-44.0, 1.8, -14.0), "size": Vector3(6.0, 3.6, 8.0)},
		{"name": "CanyonNE_A", "pos": Vector3(34.0, 1.8, -32.0), "size": Vector3(10.0, 3.6, 6.0)},
		{"name": "CanyonNE_B", "pos": Vector3(44.0, 1.8, -14.0), "size": Vector3(6.0, 3.6, 8.0)},
		{"name": "CanyonSW_A", "pos": Vector3(-34.0, 1.8, 32.0), "size": Vector3(10.0, 3.6, 6.0)},
		{"name": "CanyonSW_B", "pos": Vector3(-44.0, 1.8, 14.0), "size": Vector3(6.0, 3.6, 8.0)},
		{"name": "CanyonSE_A", "pos": Vector3(34.0, 1.8, 32.0), "size": Vector3(10.0, 3.6, 6.0)},
		{"name": "CanyonSE_B", "pos": Vector3(44.0, 1.8, 14.0), "size": Vector3(6.0, 3.6, 8.0)},
		{"name": "GateN_W", "pos": Vector3(-12.0, 1.6, -42.0), "size": Vector3(6.0, 3.2, 5.0)},
		{"name": "GateN_E", "pos": Vector3(12.0, 1.6, -42.0), "size": Vector3(6.0, 3.2, 5.0)},
		{"name": "GateS_W", "pos": Vector3(-12.0, 1.6, 42.0), "size": Vector3(6.0, 3.2, 5.0)},
		{"name": "GateS_E", "pos": Vector3(12.0, 1.6, 42.0), "size": Vector3(6.0, 3.2, 5.0)},
	]
	for item: Dictionary in canyon_pillars:
		var r_model: String = "res://assets/models/nature/namaqualand_boulder_03/namaqualand_boulder_03_1k.gltf" if item["name"].contains("Gate") else "res://assets/models/nature/namaqualand_boulder_04/namaqualand_boulder_04_1k.gltf"
		_create_rock_formation(item["name"], item["pos"], item["size"], rock_mat_base, rock_mat_cap, r_model)

	var cargo_mat: StandardMaterial3D = ProceduralTextures.create_pbr_material(
		&"canyon_cargo",
		Color(0.62, 0.38, 0.14),
		Color(0.35, 0.20, 0.08),
		909,
		0.08,
		0.46,
		0.52,
		0.75,
		Vector3(0.4, 0.4, 0.4)
	)
	var cargo_trim := StandardMaterial3D.new()
	cargo_trim.albedo_color = Color(0.16, 0.19, 0.23)
	cargo_trim.metallic = 0.72
	cargo_trim.roughness = 0.38
	for c_pos: Vector3 in [
		Vector3(-42.0, 1.3, -42.0),
		Vector3(42.0, 1.3, -42.0),
		Vector3(-42.0, 1.3, 42.0),
		Vector3(42.0, 1.3, 42.0),
	]:
		_create_industrial_container("Depot_%d_%d" % [int(c_pos.x), int(c_pos.z)], c_pos, Vector3(5.4, 2.6, 2.6), cargo_mat, cargo_trim)

	var cover_mat := ShaderMaterial.new()
	cover_mat.shader = HAZARD_SHADER
	var cover_accent := StandardMaterial3D.new()
	cover_accent.albedo_color = Color(1.0, 0.62, 0.18, 1.0)
	cover_accent.emission_enabled = true
	cover_accent.emission = Color(0.95, 0.50, 0.14, 1.0)
	cover_accent.emission_energy_multiplier = 1.6

	for cov: Dictionary in [
		{"name": "CanyonCoverN", "pos": Vector3(0.0, 0.85, -20.0), "size": Vector3(4.4, 1.7, 1.4)},
		{"name": "CanyonCoverS", "pos": Vector3(0.0, 0.85, 20.0), "size": Vector3(4.4, 1.7, 1.4)},
		{"name": "CanyonCoverW", "pos": Vector3(-20.0, 0.85, 0.0), "size": Vector3(1.4, 1.7, 4.4)},
		{"name": "CanyonCoverE", "pos": Vector3(20.0, 0.85, 0.0), "size": Vector3(1.4, 1.7, 4.4)},
	]:
		_create_tactical_barricade(cov["name"], cov["pos"], cov["size"], cover_mat, cover_accent)

	var pad_mat_outer: StandardMaterial3D = ProceduralTextures.create_pbr_material(
		&"turret_pad_outer",
		Color(0.20, 0.23, 0.27),
		Color(0.11, 0.13, 0.16),
		505,
		0.10,
		0.62,
		0.44,
		0.65,
		Vector3(0.5, 0.5, 0.5)
	)
	var pad_mat_led := StandardMaterial3D.new()
	pad_mat_led.albedo_color = Color(1.0, 0.65, 0.18)
	pad_mat_led.emission_enabled = true
	pad_mat_led.emission = Color(1.0, 0.55, 0.12)
	pad_mat_led.emission_energy_multiplier = 1.9
	var pad_mat_hazard := ShaderMaterial.new()
	pad_mat_hazard.shader = HAZARD_SHADER
	for i: int in range(turret_pad_positions.size()):
		_create_turret_pad(i + 1, turret_pad_positions[i], pad_mat_outer, pad_mat_hazard, pad_mat_led)

	for corner: Vector3 in [
		Vector3(-8.4, 0.0, -8.4),
		Vector3(8.4, 0.0, -8.4),
		Vector3(-8.4, 0.0, 8.4),
		Vector3(8.4, 0.0, 8.4),
	]:
		_create_perimeter_beacon(corner)

	var spawn_ring_mat := StandardMaterial3D.new()
	spawn_ring_mat.albedo_color = Color(0.95, 0.18, 0.16, 1.0)
	spawn_ring_mat.emission_enabled = true
	spawn_ring_mat.emission = Color(0.9, 0.15, 0.12, 1.0)
	spawn_ring_mat.emission_energy_multiplier = 1.8
	for sp: Vector3 in enemy_spawn_points:
		_create_spawn_beacon(sp, spawn_ring_mat)

	_build_central_octagonal_plaza()
	_add_scifi_landmark_props(true)
	_add_outpost_architectural_details()
	_build_outer_landscape(true)


func _create_ground_body(mat: Material, box_dim: Vector3 = Vector3(104.0, 1.0, 104.0)) -> void:
	var body := StaticBody3D.new()
	body.name = "Ground"
	body.position = Vector3(0.0, -0.5, 0.0)
	body.collision_layer = 1 << (LAYER_WORLD_STATIC - 1)
	body.collision_mask = 0
	body.add_to_group(&"navigation_source")

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box_dim
	col.shape = shape
	body.add_child(col)

	var mesh_inst := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = box_dim
	mesh_inst.mesh = box_mesh
	mesh_inst.material_override = mat
	body.add_child(mesh_inst)

	geometry_root.add_child(body)


func _create_elevated_tactical_deck(
	deck_name: String,
	ground_center: Vector3,
	deck_size: Vector2,
	deck_height: float,
	ramp_yaws: Array,
	deck_mat: Material,
	trim_mat: Material,
	open_yaws: Array = []
) -> void:
	var deck_root := Node3D.new()
	deck_root.name = deck_name
	deck_root.position = Vector3(ground_center.x, 0.0, ground_center.z)
	geometry_root.add_child(deck_root)

	# Laje caminhavel do 1o andar (topo exato em y = deck_height)
	var slab_thickness: float = 0.50
	var slab_body := StaticBody3D.new()
	slab_body.name = "DeckSlab"
	slab_body.position = Vector3(0.0, deck_height - slab_thickness * 0.5, 0.0)
	slab_body.collision_layer = 1 << (LAYER_WORLD_STATIC - 1)
	slab_body.collision_mask = 0
	slab_body.add_to_group(&"navigation_source")
	var slab_col := CollisionShape3D.new()
	var slab_shape := BoxShape3D.new()
	slab_shape.size = Vector3(deck_size.x, slab_thickness, deck_size.y)
	slab_col.shape = slab_shape
	slab_body.add_child(slab_col)
	var slab_mesh := MeshInstance3D.new()
	var sbox := BoxMesh.new()
	sbox.size = slab_shape.size
	slab_mesh.mesh = sbox
	slab_mesh.material_override = deck_mat
	slab_body.add_child(slab_mesh)
	deck_root.add_child(slab_body)

	# Borda metalica de acabamento do deck
	var rim_mesh := MeshInstance3D.new()
	var rbox := BoxMesh.new()
	rbox.size = Vector3(deck_size.x + 0.35, 0.22, deck_size.y + 0.35)
	rim_mesh.mesh = rbox
	rim_mesh.position = Vector3(0.0, deck_height - 0.14, 0.0)
	rim_mesh.material_override = trim_mat
	deck_root.add_child(rim_mesh)

	# Pilares industriais de sustentacao nos 4 cantos (apenas visuais para manter fluxo debaixo limpo)
	var hx: float = deck_size.x * 0.5 - 0.55
	var hz: float = deck_size.y * 0.5 - 0.55
	if not DisplayServer.get_name().to_lower().contains("headless"):
		for corner: Vector3 in [Vector3(-hx, 0.0, -hz), Vector3(hx, 0.0, -hz), Vector3(-hx, 0.0, hz), Vector3(hx, 0.0, hz)]:
			var col_holder := Node3D.new()
			col_holder.position = corner
			deck_root.add_child(col_holder)
			AssetSwapHelper.attach_fitted_model(col_holder, "res://assets/models/environment/Column_1.glb", Vector3(0.95, deck_height - slab_thickness, 0.95), false, 0.0, 0.0)

	# 2 Rampas caminhaveis largas e suaves conectando terreo <-> 1o andar
	var half_w: float = deck_size.x * 0.5
	var ramp_run: float = 6.8
	var ramp_width: float = 3.8
	var slope_len: float = sqrt(ramp_run * ramp_run + deck_height * deck_height)
	var pitch_rad: float = atan2(deck_height, ramp_run)
	var ramp_y_offset: float = 0.20 * cos(pitch_rad) + 0.025

	for r_idx: int in range(ramp_yaws.size()):
		var yaw_val: float = float(ramp_yaws[r_idx])
		var ramp_pivot := Node3D.new()
		ramp_pivot.name = "RampPivot_%d" % r_idx
		ramp_pivot.rotation.y = yaw_val
		deck_root.add_child(ramp_pivot)

		var ramp_body := StaticBody3D.new()
		ramp_body.name = "RampSlope"
		ramp_body.position = Vector3(0.0, deck_height * 0.5 - ramp_y_offset, half_w + ramp_run * 0.5)
		ramp_body.rotation.x = pitch_rad
		ramp_body.collision_layer = 1 << (LAYER_WORLD_STATIC - 1)
		ramp_body.collision_mask = 0
		ramp_body.add_to_group(&"navigation_source")

		var r_col := CollisionShape3D.new()
		var r_shape := BoxShape3D.new()
		r_shape.size = Vector3(ramp_width, 0.40, slope_len + 0.04)
		r_col.shape = r_shape
		ramp_body.add_child(r_col)

		var r_mesh := MeshInstance3D.new()
		var rbox_m := BoxMesh.new()
		rbox_m.size = r_shape.size
		r_mesh.mesh = rbox_m
		r_mesh.material_override = deck_mat
		ramp_body.add_child(r_mesh)

		if not DisplayServer.get_name().to_lower().contains("headless"):
			for side_s: float in [-1.0, 1.0]:
				var strip := MeshInstance3D.new()
				var s_m := BoxMesh.new()
				s_m.size = Vector3(0.14, 0.08, slope_len + 0.1)
				strip.mesh = s_m
				strip.position = Vector3(side_s * (ramp_width * 0.5 - 0.12), 0.22, 0.0)
				strip.material_override = trim_mat
				ramp_body.add_child(strip)

		ramp_pivot.add_child(ramp_body)

	# Parapeitos nas laterais sem rampa (com abertura central de 3.8m nas bordas conectadas a passarela)
	var all_yaws: Array[float] = [0.0, PI, PI * 0.5, -PI * 0.5]
	for edge_yaw: float in all_yaws:
		var has_ramp: bool = false
		for ry: Variant in ramp_yaws:
			if absf(wrapf(float(ry) - edge_yaw, -PI, PI)) < 0.25:
				has_ramp = true
				break
		if has_ramp:
			continue
		var is_bridge_mouth: bool = false
		for oy: Variant in open_yaws:
			if absf(wrapf(float(oy) - edge_yaw, -PI, PI)) < 0.25:
				is_bridge_mouth = true
				break
		var rail_pivot := Node3D.new()
		rail_pivot.rotation.y = edge_yaw
		deck_root.add_child(rail_pivot)

		if is_bridge_mouth:
			for side_sign: float in [-1.0, 1.0]:
				var wing := StaticBody3D.new()
				wing.position = Vector3(side_sign * 3.45, deck_height + 0.52, half_w - 0.15)
				wing.collision_layer = 1 << (LAYER_COVER - 1)
				wing.collision_mask = 0
				wing.add_to_group(&"navigation_source")
				var wrc := CollisionShape3D.new()
				var wrsh := BoxShape3D.new()
				wrsh.size = Vector3(2.4, 1.05, 0.30)
				wrc.shape = wrsh
				wing.add_child(wrc)
				if not DisplayServer.get_name().to_lower().contains("headless"):
					AssetSwapHelper.attach_fitted_model(wing, "res://assets/models/environment/Rail_Long.glb", Vector3(2.3, 1.05, 0.28), false, 0.0, -0.52)
				rail_pivot.add_child(wing)
		else:
			var rail_body := StaticBody3D.new()
			rail_body.position = Vector3(0.0, deck_height + 0.52, half_w - 0.15)
			rail_body.collision_layer = 1 << (LAYER_COVER - 1)
			rail_body.collision_mask = 0
			rail_body.add_to_group(&"navigation_source")
			var rc := CollisionShape3D.new()
			var rsh := BoxShape3D.new()
			rsh.size = Vector3(deck_size.x - 0.4, 1.05, 0.30)
			rc.shape = rsh
			rail_body.add_child(rc)
			if not DisplayServer.get_name().to_lower().contains("headless"):
				AssetSwapHelper.attach_fitted_model(rail_body, "res://assets/models/environment/Rail_Long.glb", Vector3(deck_size.x - 0.5, 1.05, 0.28), false, 0.0, -0.52)
			rail_pivot.add_child(rail_body)

	elevated_decks.append({
		"center": Vector3(ground_center.x, deck_height, ground_center.z),
		"size": deck_size,
		"height": deck_height,
	})


func _create_elevated_skybridge(
	bridge_name: String,
	x_pos: float,
	z_start: float,
	z_end: float,
	deck_h: float,
	apex_h: float,
	deck_mat: Material,
	trim_mat: Material
) -> void:
	var bridge_root := Node3D.new()
	bridge_root.name = bridge_name
	var total_len: float = absf(z_end - z_start)
	var mid_z: float = (z_start + z_end) * 0.5
	bridge_root.position = Vector3(x_pos, 0.0, mid_z)
	geometry_root.add_child(bridge_root)

	var width: float = 3.4
	var slab_thick: float = 0.26
	var flat_len: float = total_len * 0.50
	var ramp_run: float = (total_len - flat_len) * 0.5
	var rise: float = maxf(0.2, apex_h - deck_h)
	var slope_len: float = sqrt(ramp_run * ramp_run + rise * rise)
	var pitch_rad: float = atan2(rise, ramp_run)
	var normal_off: float = slab_thick * 0.5 * cos(pitch_rad) + 0.02

	# 1. Vao central elevado (face inferior em apex_h - 0.26 = 3.74m > 3.6m do Boss)
	var span := StaticBody3D.new()
	span.name = "ApexSpan"
	span.position = Vector3(0.0, apex_h - slab_thick * 0.5, 0.0)
	span.collision_layer = 1 << (LAYER_WORLD_STATIC - 1)
	span.collision_mask = 0
	span.add_to_group(&"navigation_source")
	var span_col := CollisionShape3D.new()
	var span_sh := BoxShape3D.new()
	span_sh.size = Vector3(width, slab_thick, flat_len)
	span_col.shape = span_sh
	span.add_child(span_col)
	var span_mesh := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = span_sh.size
	span_mesh.mesh = sm
	span_mesh.material_override = deck_mat
	span.add_child(span_mesh)
	bridge_root.add_child(span)

	# 2. Rampa Norte (sobe de deck_h em -total_len/2 ate apex_h em -flat_len/2) e Sul (desce simetricamente)
	for dir_sign: float in [-1.0, 1.0]:
		var slope := StaticBody3D.new()
		slope.name = "Slope_%s" % ("N" if dir_sign < 0.0 else "S")
		var z_c: float = dir_sign * (flat_len * 0.5 + ramp_run * 0.5)
		slope.position = Vector3(0.0, (deck_h + apex_h) * 0.5 - normal_off, z_c)
		slope.rotation.x = -pitch_rad if dir_sign < 0.0 else pitch_rad
		slope.collision_layer = 1 << (LAYER_WORLD_STATIC - 1)
		slope.collision_mask = 0
		slope.add_to_group(&"navigation_source")
		var sc := CollisionShape3D.new()
		var ssh := BoxShape3D.new()
		ssh.size = Vector3(width, slab_thick, slope_len + 0.04)
		sc.shape = ssh
		slope.add_child(sc)
		var smesh := MeshInstance3D.new()
		var sbox := BoxMesh.new()
		sbox.size = ssh.size
		smesh.mesh = sbox
		smesh.material_override = deck_mat
		slope.add_child(smesh)
		bridge_root.add_child(slope)

		if not DisplayServer.get_name().to_lower().contains("headless"):
			for sx: float in [-1.0, 1.0]:
				var rstrip := MeshInstance3D.new()
				var rsm := BoxMesh.new()
				rsm.size = Vector3(0.14, 0.08, slope_len + 0.1)
				rstrip.mesh = rsm
				rstrip.position = Vector3(sx * (width * 0.5 - 0.10), slab_thick * 0.5 + 0.04, 0.0)
				rstrip.material_override = trim_mat
				slope.add_child(rstrip)

	# 3. Parapeitos e faixas de alerta nas bordas Leste/Oeste do vao central
	for side_x: float in [-1.0, 1.0]:
		var rail := StaticBody3D.new()
		rail.position = Vector3(side_x * (width * 0.5 - 0.11), apex_h + 0.45, 0.0)
		rail.collision_layer = 1 << (LAYER_COVER - 1)
		rail.collision_mask = 0
		rail.add_to_group(&"navigation_source")
		var rc := CollisionShape3D.new()
		var rsh := BoxShape3D.new()
		rsh.size = Vector3(0.22, 0.90, flat_len)
		rc.shape = rsh
		rail.add_child(rc)
		if not DisplayServer.get_name().to_lower().contains("headless"):
			AssetSwapHelper.attach_fitted_model(rail, "res://assets/models/environment/Rail_Long.glb", Vector3(0.22, 0.92, flat_len * 0.96), false, PI * 0.5, -0.45)
			var trim_strip := MeshInstance3D.new()
			var tsm := BoxMesh.new()
			tsm.size = Vector3(0.14, 0.14, flat_len)
			trim_strip.mesh = tsm
			trim_strip.position = Vector3(0.0, -0.52, 0.0)
			trim_strip.material_override = trim_mat
			rail.add_child(trim_strip)
		bridge_root.add_child(rail)

	skybridges.append({
		"name": bridge_name,
		"x": x_pos,
		"z_start": z_start,
		"z_end": z_end,
		"width": width,
		"deck_height": deck_h,
		"apex_height": apex_h,
		"clearance_y": apex_h - slab_thick,
	})


func _add_outpost_architectural_details() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	var detail_root := Node3D.new()
	detail_root.name = "OutpostArchitecturalDetails"
	geometry_root.add_child(detail_root)

	# Módulos geradores e caixas táticas nos cantos externos (sem postes pirulitos suburbanos)
	var edge_off: float = map_half_extent - 1.2
	for pipe_d: Dictionary in [
		{"pos": Vector3(-16.0, 0.0, -edge_off), "yaw": 0.0},
		{"pos": Vector3(16.0, 0.0, edge_off), "yaw": PI},
		{"pos": Vector3(-edge_off, 0.0, 16.0), "yaw": PI * 0.5},
		{"pos": Vector3(edge_off, 0.0, -16.0), "yaw": -PI * 0.5},
	]:
		var ph := Node3D.new()
		ph.position = pipe_d["pos"]
		detail_root.add_child(ph)
		AssetSwapHelper.attach_fitted_model(ph, "res://assets/models/environment/Pipes.glb", Vector3(6.8, 1.8, 1.6), false, float(pipe_d["yaw"]), 0.0)

	var ext_c: float = map_half_extent - 5.5
	for g_d: Dictionary in [
		{"pos": Vector3(-ext_c, 0.0, -ext_c), "yaw": 0.78},
		{"pos": Vector3(ext_c, 0.0, ext_c), "yaw": -2.35},
	]:
		var gh := Node3D.new()
		gh.position = g_d["pos"]
		detail_root.add_child(gh)
		AssetSwapHelper.attach_fitted_model(gh, "res://assets/models/environment/machine_generatorLarge.glb", Vector3(3.2, 2.4, 3.2), true, float(g_d["yaw"]), 0.0)


func _create_wall_segment(node_name: String, pos: Vector3, box_size: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.collision_layer = 1 << (LAYER_WORLD_STATIC - 1)
	body.collision_mask = 0
	body.add_to_group(&"navigation_source")

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box_size
	col.shape = shape
	body.add_child(col)

	var concrete_wall_mat: Material = mat
	if not DisplayServer.get_name().to_lower().contains("headless"):
		concrete_wall_mat = AssetSwapHelper.create_pbr_texture_material(
			"res://assets/textures/pbr/brushed_concrete_03",
			"brushed_concrete_03",
			Color(0.32, 0.35, 0.40),
			0.28,
			0.62,
			Vector3(0.22, 0.22, 0.22)
		)

	var mesh_inst := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	var parapet_h: float = minf(box_size.y, 1.05)
	box_mesh.size = Vector3(box_size.x, parapet_h, box_size.z)
	mesh_inst.mesh = box_mesh
	mesh_inst.position = Vector3(0.0, -box_size.y * 0.5 + parapet_h * 0.5, 0.0)
	mesh_inst.material_override = concrete_wall_mat
	body.add_child(mesh_inst)

	if not DisplayServer.get_name().to_lower().contains("headless"):
		var cap_mesh := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(box_size.x + 0.16, 0.18, box_size.z + 0.16)
		cap_mesh.mesh = cm
		cap_mesh.position = Vector3(0.0, -box_size.y * 0.5 + parapet_h + 0.06, 0.0)
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color(0.14, 0.17, 0.21)
		cmat.metallic = 0.78
		cmat.roughness = 0.34
		cap_mesh.material_override = cmat
		body.add_child(cap_mesh)

		# Guarda-corpo metálico duplo sobre o parapeito permitindo ver o abismo e a lava lá embaixo
		var along_x: bool = (box_size.x >= box_size.z)
		var span_m: float = box_size.x if along_x else box_size.z
		var base_y: float = -box_size.y * 0.5 + parapet_h + 0.14
		var bar_m := BoxMesh.new()
		bar_m.size = Vector3(span_m, 0.08, 0.08) if along_x else Vector3(0.08, 0.08, span_m)
		for ry: float in [0.42, 0.82]:
			var rail := MeshInstance3D.new()
			rail.mesh = bar_m
			rail.position = Vector3(0.0, base_y + ry, 0.0)
			rail.material_override = cmat
			body.add_child(rail)

		var post_m := BoxMesh.new()
		post_m.size = Vector3(0.16, 0.88, 0.16)
		var post_cnt: int = maxi(4, int(span_m / 6.0))
		for p_i: int in range(post_cnt + 1):
			var off_d: float = lerpf(-span_m * 0.48, span_m * 0.48, float(p_i) / float(post_cnt))
			var pm := MeshInstance3D.new()
			pm.mesh = post_m
			pm.position = Vector3(off_d if along_x else 0.0, base_y + 0.44, 0.0 if along_x else off_d)
			pm.material_override = cmat
			body.add_child(pm)

	geometry_root.add_child(body)


func _create_rock_formation(
	node_name: String,
	pos: Vector3,
	box_size: Vector3,
	mat_base: Material,
	mat_cap: Material,
	model_path: String = "res://assets/models/environment/boulder_01/boulder_01_1k.gltf",
	model_tint: Color = Color.WHITE
) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.collision_layer = 1 << (LAYER_WORLD_STATIC - 1)
	body.collision_mask = 0
	body.add_to_group(&"navigation_source")

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box_size
	col.shape = shape
	body.add_child(col)

	# Camada inferior larga
	var base_mesh := MeshInstance3D.new()
	var b1 := BoxMesh.new()
	b1.size = Vector3(box_size.x * 0.98, box_size.y * 0.58, box_size.z * 0.98)
	base_mesh.mesh = b1
	base_mesh.position = Vector3(0.0, -box_size.y * 0.21, 0.0)
	base_mesh.material_override = mat_base
	body.add_child(base_mesh)

	# Camada média inclinada
	var mid_mesh := MeshInstance3D.new()
	var b2 := BoxMesh.new()
	b2.size = Vector3(box_size.x * 0.78, box_size.y * 0.55, box_size.z * 0.78)
	mid_mesh.mesh = b2
	mid_mesh.position = Vector3(box_size.x * 0.04, box_size.y * 0.16, -box_size.z * 0.04)
	mid_mesh.rotation = Vector3(0.03, 0.12, -0.04)
	mid_mesh.material_override = mat_cap
	body.add_child(mid_mesh)

	# Pico rochoso assimétrico
	var top_mesh := MeshInstance3D.new()
	var b3 := BoxMesh.new()
	b3.size = Vector3(box_size.x * 0.45, box_size.y * 0.42, box_size.z * 0.45)
	top_mesh.mesh = b3
	top_mesh.position = Vector3(-box_size.x * 0.08, box_size.y * 0.42, box_size.z * 0.06)
	top_mesh.rotation = Vector3(-0.06, -0.18, 0.05)
	top_mesh.material_override = mat_base
	body.add_child(top_mesh)

	# Contrafuerte rochoso lateral
	var spur_mesh := MeshInstance3D.new()
	var b4 := BoxMesh.new()
	b4.size = Vector3(box_size.x * 0.34, box_size.y * 0.32, box_size.z * 0.52)
	spur_mesh.mesh = b4
	spur_mesh.position = Vector3(box_size.x * 0.30, -box_size.y * 0.30, box_size.z * 0.24)
	spur_mesh.rotation = Vector3(0.05, 0.34, -0.08)
	spur_mesh.material_override = mat_cap
	body.add_child(spur_mesh)

	if not DisplayServer.get_name().to_lower().contains("headless"):
		var rng_r := RandomNumberGenerator.new()
		rng_r.seed = int(absf(pos.x * 29.0 + pos.z * 53.0)) + 11
		var closed_rocks: Array[String] = [
			model_path,
			"res://assets/models/nature/rock_07/rock_07_1k.gltf",
			"res://assets/models/nature/rock_09/rock_09_1k.gltf",
			"res://assets/models/nature/namaqualand_boulder_03/namaqualand_boulder_03_1k.gltf",
		]
		var main_dim: float = maxf(box_size.x, box_size.z) * 0.92
		var model_main := AssetSwapHelper.attach_fitted_model(
			body,
			model_path,
			Vector3(main_dim, box_size.y * 1.15, main_dim),
			true,
			rng_r.randf_range(0.0, TAU),
			-box_size.y * 0.5
		)
		var any_attached: bool = (model_main != null)
		if model_main != null and model_tint != Color.WHITE:
			AssetSwapHelper.apply_rim_or_tint_to_meshes(model_main, model_tint, 0.0)

		# 2 Rochas satélite 360° com escala uniforme para quebrar silhuetas quadradas
		for s_idx: int in range(2):
			var sub_h := Node3D.new()
			var sx: float = box_size.x * rng_r.randf_range(0.22, 0.34) * (1.0 if s_idx == 0 else -1.0)
			var sz: float = box_size.z * rng_r.randf_range(0.18, 0.30) * (-1.0 if s_idx == 0 else 1.0)
			sub_h.position = Vector3(sx, -box_size.y * 0.5, sz)
			body.add_child(sub_h)
			var sub_dim: float = minf(box_size.x, box_size.z) * rng_r.randf_range(0.55, 0.78)
			var m_sub: Node3D = AssetSwapHelper.attach_fitted_model(
				sub_h,
				closed_rocks[(s_idx + 1) % closed_rocks.size()],
				Vector3(sub_dim, box_size.y * rng_r.randf_range(0.65, 0.95), sub_dim),
				true,
				rng_r.randf_range(0.0, TAU),
				0.0
			)
			if m_sub != null and model_tint != Color.WHITE:
				AssetSwapHelper.apply_rim_or_tint_to_meshes(m_sub, model_tint, 0.0)

		if any_attached:
			base_mesh.visible = false
			mid_mesh.visible = false
			top_mesh.visible = false
			spur_mesh.visible = false

	geometry_root.add_child(body)
	static_obstacle_rects.append(Rect2(pos.x - box_size.x * 0.5, pos.z - box_size.z * 0.5, box_size.x, box_size.z))


func _configure_terrain_pbr(terrain_mat: ShaderMaterial) -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	var s_diff := load("res://assets/textures/pbr/aerial_sand/aerial_sand_diff_1k.jpg") as Texture2D
	var s_nor := load("res://assets/textures/pbr/aerial_sand/aerial_sand_nor_gl_1k.jpg") as Texture2D
	var s_rough := load("res://assets/textures/pbr/aerial_sand/aerial_sand_rough_1k.jpg") as Texture2D
	var m_diff := load("res://assets/textures/pbr/blue_metal_plate/blue_metal_plate_diff_1k.jpg") as Texture2D
	var m_nor := load("res://assets/textures/pbr/blue_metal_plate/blue_metal_plate_nor_gl_1k.jpg") as Texture2D
	var m_rough := load("res://assets/textures/pbr/blue_metal_plate/blue_metal_plate_rough_1k.jpg") as Texture2D
	var r_diff := load("res://assets/textures/pbr/asphalt_track/asphalt_track_diff_1k.jpg") as Texture2D
	var r_nor := load("res://assets/textures/pbr/asphalt_track/asphalt_track_nor_gl_1k.jpg") as Texture2D
	var r_rough := load("res://assets/textures/pbr/asphalt_track/asphalt_track_rough_1k.jpg") as Texture2D
	if s_diff != null and s_nor != null and s_rough != null:
		terrain_mat.set_shader_parameter("sand_albedo_tex", s_diff)
		terrain_mat.set_shader_parameter("sand_normal_tex", s_nor)
		terrain_mat.set_shader_parameter("sand_rough_tex", s_rough)
	if m_diff != null and m_nor != null and m_rough != null:
		terrain_mat.set_shader_parameter("metal_albedo_tex", m_diff)
		terrain_mat.set_shader_parameter("metal_normal_tex", m_nor)
		terrain_mat.set_shader_parameter("metal_rough_tex", m_rough)
	if r_diff != null and r_nor != null and r_rough != null:
		terrain_mat.set_shader_parameter("road_albedo_tex", r_diff)
		terrain_mat.set_shader_parameter("road_normal_tex", r_nor)
		terrain_mat.set_shader_parameter("road_rough_tex", r_rough)
	terrain_mat.set_shader_parameter("use_pbr_textures", 1.0)


func _build_central_octagonal_plaza() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	var plaza_root := Node3D.new()
	plaza_root.name = "FortressPlateauVisual"
	geometry_root.add_child(plaza_root)

	var plaza_mat: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/brushed_concrete_03",
		"brushed_concrete_03",
		Color(0.34, 0.36, 0.39),
		0.14,
		0.72,
		Vector3(0.28, 0.28, 0.28)
	)
	var steel_frame_mat: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/blue_metal_plate",
		"blue_metal_plate",
		Color(0.22, 0.25, 0.29),
		0.72,
		0.38,
		Vector3(1.8, 1.8, 1.8)
	)
	var deck_grate_mat: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/asphalt_track",
		"asphalt_track",
		Color(0.32, 0.35, 0.39),
		0.45,
		0.46,
		Vector3(0.45, 0.45, 0.45)
	)
	var rail_mat := StandardMaterial3D.new()
	rail_mat.albedo_color = Color(0.17, 0.19, 0.22)
	rail_mat.metallic = 0.82
	rail_mat.roughness = 0.32

	# 1. Plataforma octogonal central de concreto armado + moldura metálica chanfrada
	var oct_base := MeshInstance3D.new()
	var oct_mesh := CylinderMesh.new()
	oct_mesh.top_radius = 9.3
	oct_mesh.bottom_radius = 9.8
	oct_mesh.height = 0.16
	oct_mesh.radial_segments = 8
	oct_base.mesh = oct_mesh
	oct_base.position = Vector3(0.0, 0.08, 0.0)
	oct_base.rotation.y = PI * 0.125
	oct_base.material_override = plaza_mat
	plaza_root.add_child(oct_base)

	var curb_beam := BoxMesh.new()
	curb_beam.size = Vector3(7.4, 0.18, 0.38)
	for side_idx: int in range(8):
		var ang: float = TAU * float(side_idx) / 8.0
		var dir := Vector3(sin(ang), 0.0, cos(ang))
		var curb := MeshInstance3D.new()
		curb.mesh = curb_beam
		curb.position = dir * 9.05 + Vector3(0.0, 0.12, 0.0)
		curb.rotation.y = ang
		curb.material_override = steel_frame_mat
		plaza_root.add_child(curb)

	# 2. Quatro passarelas/pontes gradeadas saindo nos eixos N/S/L/O (fiel ao deck do mockup)
	var deck_mesh := BoxMesh.new()
	deck_mesh.size = Vector3(5.2, 0.06, 9.4)
	var kerb_mesh := BoxMesh.new()
	kerb_mesh.size = Vector3(0.24, 0.14, 9.4)
	for br_idx: int in range(4):
		var ang: float = TAU * float(br_idx) / 4.0
		var br_holder := Node3D.new()
		br_holder.position = Vector3(sin(ang) * 13.8, 0.0, cos(ang) * 13.8)
		br_holder.rotation.y = ang
		plaza_root.add_child(br_holder)

		var dm := MeshInstance3D.new()
		dm.mesh = deck_mesh
		dm.position = Vector3(0.0, 0.03, 0.0)
		dm.material_override = deck_grate_mat
		br_holder.add_child(dm)

		for sx: float in [-2.68, 2.68]:
			var km := MeshInstance3D.new()
			km.mesh = kerb_mesh
			km.position = Vector3(sx, 0.08, 0.0)
			km.material_override = rail_mat
			br_holder.add_child(km)

	# 3. Guarda-corpos industriais duplos apenas nas 4 quinas diagonais (NW, NE, SW, SE — nunca bloqueiam as entradas!)
	var rail_post := CylinderMesh.new()
	rail_post.top_radius = 0.055
	rail_post.bottom_radius = 0.065
	rail_post.height = 0.86
	rail_post.radial_segments = 8
	var rail_bar := BoxMesh.new()
	rail_bar.size = Vector3(6.8, 0.075, 0.075)
	for diag_idx: int in range(4):
		var d_ang: float = (TAU * float(diag_idx) / 4.0) + PI * 0.25
		var g_holder := Node3D.new()
		g_holder.position = Vector3(sin(d_ang) * 9.05, 0.16, cos(d_ang) * 9.05)
		g_holder.rotation.y = d_ang
		plaza_root.add_child(g_holder)

		for px: float in [-3.3, -1.1, 1.1, 3.3]:
			var pm := MeshInstance3D.new()
			pm.mesh = rail_post
			pm.position = Vector3(px, 0.43, 0.0)
			pm.material_override = rail_mat
			g_holder.add_child(pm)
		for ry: float in [0.46, 0.84]:
			var bm := MeshInstance3D.new()
			bm.mesh = rail_bar
			bm.position = Vector3(0.0, ry, 0.0)
			bm.material_override = rail_mat
			g_holder.add_child(bm)

		# Afloramento de rocha 360° com musgo abraçando a base externa da fortaleza (idêntico ao mockup)
		var moss_holder := Node3D.new()
		moss_holder.position = Vector3(sin(d_ang) * 10.75, -0.05, cos(d_ang) * 10.75)
		plaza_root.add_child(moss_holder)
		var moss_path: String = (
			"res://assets/models/nature/rock_moss_set_01/rock_moss_set_01_1k.gltf"
			if diag_idx % 2 == 0
			else "res://assets/models/nature/namaqualand_boulder_03/namaqualand_boulder_03_1k.gltf"
		)
		var moss_m := AssetSwapHelper.attach_fitted_model(
			moss_holder,
			moss_path,
			Vector3(3.1, 2.2, 3.1),
			true,
			d_ang + 0.4,
			0.0
		)
		if moss_m != null:
			AssetSwapHelper.apply_rim_or_tint_to_meshes(moss_m, Color(0.52, 0.56, 0.50), 0.0)

	# 4. Colar ciano discreto e rente à base do reator CORE
	var cyan_rim := StandardMaterial3D.new()
	cyan_rim.albedo_color = Color(0.18, 0.88, 1.0)
	cyan_rim.emission_enabled = true
	cyan_rim.emission = Color(0.14, 0.80, 1.0)
	cyan_rim.emission_energy_multiplier = 1.8

	var inner_ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 2.62
	torus.outer_radius = 2.76
	torus.rings = 16
	torus.ring_segments = 24
	inner_ring.mesh = torus
	inner_ring.position = Vector3(0.0, 0.17, 0.0)
	inner_ring.material_override = cyan_rim
	plaza_root.add_child(inner_ring)


func _add_scifi_landmark_props(is_canyon: bool) -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	# Nave cargueiro pouso tático nos setores externos sem bloquear rotas
	var ship_off: float = 51.0 if is_canyon else 41.0
	var ship_positions: Array[Dictionary] = [
		{"pos": Vector3(-ship_off, 0.0, -ship_off + 1.0), "yaw": 0.65},
		{"pos": Vector3(ship_off, 0.0, ship_off - 1.0), "yaw": -2.45},
	]
	for sp: Dictionary in ship_positions:
		var holder := Node3D.new()
		holder.position = sp["pos"]
		geometry_root.add_child(holder)
		AssetSwapHelper.attach_fitted_model(
			holder,
			"res://assets/models/environment/dropship_challenger.glb",
			Vector3(8.2, 2.8, 8.2),
			true,
			float(sp["yaw"]),
			0.0
		)

	# 4 Torres de refletores industriais nos cantos da praça (sem sobrecarregar orçamento de luz Forward+)
	var flood_spots: Array[Dictionary] = [
		{"pos": Vector3(-12.5, 0.0, -12.5), "look": Vector3(0.0, 0.0, 0.0)},
		{"pos": Vector3(12.5, 0.0, -12.5), "look": Vector3(0.0, 0.0, 0.0)},
		{"pos": Vector3(-12.5, 0.0, 12.5), "look": Vector3(0.0, 0.0, 0.0)},
		{"pos": Vector3(12.5, 0.0, 12.5), "look": Vector3(0.0, 0.0, 0.0)},
	]
	for fs: Dictionary in flood_spots:
		var f_pos: Vector3 = fs["pos"]
		var f_look: Vector3 = fs["look"]
		var f_holder := Node3D.new()
		f_holder.position = f_pos
		var to_target: Vector3 = f_look - f_pos
		var yaw: float = atan2(to_target.x, to_target.z)
		geometry_root.add_child(f_holder)
		AssetSwapHelper.attach_fitted_model(
			f_holder,
			"res://assets/models/environment/flood_lights/flood_lights_1k.gltf",
			Vector3(2.2, 4.4, 1.4),
			true,
			yaw,
			0.0
		)
		var spot := SpotLight3D.new()
		spot.position = Vector3(0.0, 4.1, 0.0)
		spot.light_color = Color(1.0, 0.72, 0.36)
		spot.light_energy = 2.8
		spot.spot_range = 20.0
		spot.spot_angle = 44.0
		spot.shadow_enabled = false
		f_holder.add_child(spot)
		spot.look_at(f_look + Vector3(0.0, 0.2, 0.0), Vector3.UP)

	# Crateras de impacto planas no terreno
	var crater_points: Array[Vector3] = []
	if is_canyon:
		crater_points = [
			Vector3(-14.0, 0.05, 24.0),
			Vector3(14.0, 0.05, -24.0),
		]
	else:
		crater_points = [
			Vector3(-13.5, 0.05, -24.0),
			Vector3(13.5, 0.05, 24.0),
		]
	for cp: Vector3 in crater_points:
		var c_holder := Node3D.new()
		c_holder.position = cp
		geometry_root.add_child(c_holder)
		var cr_m := AssetSwapHelper.attach_fitted_model(
			c_holder,
			"res://assets/models/environment/craterLarge.glb",
			Vector3(4.8, 0.45, 4.8),
			true,
			randf_range(0.0, TAU),
			0.0
		)
		if cr_m != null:
			AssetSwapHelper.apply_rim_or_tint_to_meshes(cr_m, Color(0.28, 0.28, 0.30), 0.0)

	# Conjuntos decorativos de barris industriais PBR + pods nos cantos externos
	for b_pos: Vector3 in [Vector3(-37.0, 0.0, -34.0), Vector3(37.0, 0.0, 34.0), Vector3(-37.0, 0.0, 34.0), Vector3(37.0, 0.0, -34.0)]:
		var b_holder := Node3D.new()
		b_holder.position = b_pos
		geometry_root.add_child(b_holder)
		AssetSwapHelper.attach_fitted_model(
			b_holder,
			"res://assets/models/environment/barrel_01/Barrel_01_1k.gltf",
			Vector3(1.1, 1.35, 1.1),
			true,
			0.4,
			0.0
		)


func _build_outer_landscape(is_canyon: bool) -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	var outer := Node3D.new()
	outer.name = "OuterLandscapeVisual"
	geometry_root.add_child(outer)

	# 1. Abismo profundo abaixo da fortaleza (y = -14.0m) para profundidade 3D fiel ao mockup
	var horizon_mat: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/cliff_side",
		"cliff_side",
		Color(0.32, 0.22, 0.18) if is_canyon else Color(0.20, 0.21, 0.24),
		0.04,
		0.95,
		Vector3(0.05, 0.05, 0.05)
	)
	var horizon_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(540.0, 540.0)
	horizon_mesh.mesh = plane
	horizon_mesh.position = Vector3(0.0, -14.0, 0.0)
	horizon_mesh.material_override = horizon_mat
	outer.add_child(horizon_mesh)

	# 2. Muralhas de contenção descendo da borda da arena até o abismo + contrafortes de aço/concreto
	var retaining_mat: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/brushed_concrete_03",
		"brushed_concrete_03",
		Color(0.28, 0.30, 0.34),
		0.22,
		0.76,
		Vector3(0.16, 0.16, 0.16)
	)
	var buttress_mat: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/blue_metal_plate",
		"blue_metal_plate",
		Color(0.20, 0.23, 0.27),
		0.72,
		0.40,
		Vector3(1.2, 1.2, 1.2)
	)
	var cliff_off: float = map_half_extent + 0.6
	var span_len: float = map_half_extent * 2.0 + 3.0
	var skirt_box := BoxMesh.new()
	skirt_box.size = Vector3(span_len, 14.5, 2.2)
	var buttress_box := BoxMesh.new()
	buttress_box.size = Vector3(1.6, 15.0, 3.6)
	for wall_i: int in range(4):
		var w_ang: float = TAU * float(wall_i) / 4.0
		var wh := Node3D.new()
		wh.position = Vector3(sin(w_ang) * cliff_off, -7.25, cos(w_ang) * cliff_off)
		wh.rotation.y = w_ang
		outer.add_child(wh)

		var wm := MeshInstance3D.new()
		wm.mesh = skirt_box
		wm.material_override = retaining_mat
		wh.add_child(wm)

		var steps_n: int = 7
		for b_i: int in range(steps_n):
			var bx: float = lerpf(-span_len * 0.42, span_len * 0.42, float(b_i) / float(steps_n - 1))
			var bm := MeshInstance3D.new()
			bm.mesh = buttress_box
			bm.position = Vector3(bx, -0.3, 0.9)
			bm.rotation.x = deg_to_rad(8.0)
			bm.material_override = buttress_mat
			wh.add_child(bm)

	# 3. Rios e fissuras de lava incandescente no fosso do abismo ao redor das 4 muralhas (zero OmniLight3D)
	var lava_river_mat := ShaderMaterial.new()
	lava_river_mat.shader = LAVA_SHADER
	lava_river_mat.set_shader_parameter("edge_fade", 1.0)
	lava_river_mat.set_shader_parameter("scroll_speed", 0.08)
	var moat_dist: float = map_half_extent + 14.0
	var river_plane := PlaneMesh.new()
	river_plane.size = Vector2(52.0, 22.0)
	river_plane.subdivide_width = 16
	river_plane.subdivide_depth = 8
	var river_specs: Array[Dictionary] = [
		{"pos": Vector3(-22.0, -5.8, -moat_dist), "rot_y": 0.08},
		{"pos": Vector3(24.0, -5.8, -moat_dist), "rot_y": -0.06},
		{"pos": Vector3(-22.0, -5.8, moat_dist), "rot_y": -0.08},
		{"pos": Vector3(24.0, -5.8, moat_dist), "rot_y": 0.06},
		{"pos": Vector3(-moat_dist, -5.8, -22.0), "rot_y": PI * 0.5 + 0.08},
		{"pos": Vector3(-moat_dist, -5.8, 24.0), "rot_y": PI * 0.5 - 0.06},
		{"pos": Vector3(moat_dist, -5.8, -22.0), "rot_y": PI * 0.5 - 0.08},
		{"pos": Vector3(moat_dist, -5.8, 24.0), "rot_y": PI * 0.5 + 0.06},
	]
	for rs: Dictionary in river_specs:
		var lm := MeshInstance3D.new()
		lm.mesh = river_plane
		lm.position = rs["pos"] as Vector3
		lm.rotation.y = float(rs["rot_y"])
		lm.material_override = lava_river_mat
		outer.add_child(lm)

	# 4. Dois anéis de penhascos 360° reais respeitando a borda quadrada do platô (zero penetração nos cantos!)
	var cliff_tint := Color(0.46, 0.34, 0.28) if is_canyon else Color(0.24, 0.26, 0.30)
	var cliff_models: Array[String] = [
		"res://assets/models/nature/namaqualand_boulder_03/namaqualand_boulder_03_1k.gltf",
		"res://assets/models/nature/namaqualand_boulder_04/namaqualand_boulder_04_1k.gltf",
		"res://assets/models/nature/rock_07/rock_07_1k.gltf",
		"res://assets/models/nature/rock_09/rock_09_1k.gltf",
		"res://assets/models/environment/boulder_01/boulder_01_1k.gltf",
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4092 if is_canyon else 2048
	for ring_idx: int in range(2):
		var count: int = 20 if ring_idx == 0 else 24
		var extra_min: float = 20.0 if ring_idx == 0 else 44.0
		var extra_max: float = 34.0 if ring_idx == 0 else 82.0
		var min_h: float = 16.0 if ring_idx == 0 else 26.0
		var max_h: float = 24.0 if ring_idx == 0 else 40.0
		for i: int in range(count):
			var ang: float = (TAU * float(i) / float(count)) + rng.randf_range(-0.08, 0.08)
			var sq_factor: float = maxf(0.70, maxf(absf(cos(ang)), absf(sin(ang))))
			var sq_edge: float = (map_half_extent + 2.0) / sq_factor
			var dist: float = rng.randf_range(sq_edge + extra_min, sq_edge + extra_max)
			var h: float = rng.randf_range(min_h, max_h)
			var w: float = rng.randf_range(16.0, 26.0)
			var pos := Vector3(cos(ang) * dist, -14.2, sin(ang) * dist)
			var b_holder := Node3D.new()
			b_holder.position = pos
			outer.add_child(b_holder)
			var attached_cliff := AssetSwapHelper.attach_fitted_model(
				b_holder,
				cliff_models[(i + ring_idx) % cliff_models.size()],
				Vector3(w, h, w),
				true,
				ang + rng.randf_range(-0.6, 0.6),
				0.0,
				false,
				true
			)
			if attached_cliff != null:
				AssetSwapHelper.apply_rim_or_tint_to_meshes(attached_cliff, cliff_tint, 0.0)

	# Infraestrutura militar distante apoiada no fundo do abismo (sem naves flutuando)
	var lm_scale: float = (map_half_extent + 10.0) / 60.0
	var landmarks: Array[Dictionary] = [
		{"path": "res://assets/models/environment/hangar_largeA.glb", "pos": Vector3(-68.0 * lm_scale, -14.0, -68.0 * lm_scale), "size": Vector3(16.0, 9.0, 16.0), "yaw": 0.5},
		{"path": "res://assets/models/environment/hangar_largeA.glb", "pos": Vector3(68.0 * lm_scale, -14.0, 68.0 * lm_scale), "size": Vector3(16.0, 9.0, 16.0), "yaw": -2.4},
		{"path": "res://assets/models/environment/antenna_scifi.glb", "pos": Vector3(-60.0 * lm_scale, -14.0, 0.0), "size": Vector3(3.6, 22.0, 3.6), "yaw": 0.0},
		{"path": "res://assets/models/environment/antenna_scifi.glb", "pos": Vector3(60.0 * lm_scale, -14.0, 0.0), "size": Vector3(3.6, 22.0, 3.6), "yaw": 1.2},
	]
	for lm: Dictionary in landmarks:
		var holder := Node3D.new()
		holder.position = lm["pos"]
		outer.add_child(holder)
		AssetSwapHelper.attach_fitted_model(holder, str(lm["path"]), lm["size"], true, float(lm["yaw"]), 0.0)


func _create_industrial_container(
	node_name: String,
	pos: Vector3,
	box_size: Vector3,
	mat_body: Material,
	mat_trim: Material
) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.collision_layer = 1 << (LAYER_COVER - 1)
	body.collision_mask = 0
	body.add_to_group(&"navigation_source")

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box_size
	col.shape = shape
	body.add_child(col)

	var hull := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(box_size.x * 0.96, box_size.y * 0.92, box_size.z * 0.94)
	hull.mesh = bm
	hull.material_override = mat_body
	body.add_child(hull)

	# Nervuras estruturais reforçadas nas pontas e topo
	var ribs: Array[MeshInstance3D] = []
	for x_sign: float in [-0.46, 0.0, 0.46]:
		var rib := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(0.24, box_size.y * 1.0, box_size.z * 1.02)
		rib.mesh = rm
		rib.position = Vector3(box_size.x * x_sign, 0.0, 0.0)
		rib.material_override = mat_trim
		body.add_child(rib)
		ribs.append(rib)

	if not DisplayServer.get_name().to_lower().contains("headless"):
		var scifi_model := "res://assets/models/environment/scifi_container.glb"
		if node_name.begins_with("Fuel"):
			scifi_model = "res://assets/models/environment/scifi_pod.glb"
		elif node_name.begins_with("Radar"):
			scifi_model = "res://assets/models/environment/machine_generatorLarge.glb"
		var yaw: float = PI * 0.5 if box_size.z > box_size.x else 0.0
		var fit_size := Vector3(maxf(box_size.x, box_size.z), box_size.y, minf(box_size.x, box_size.z))
		var attached := AssetSwapHelper.attach_fitted_model(body, scifi_model, fit_size, true, yaw, -box_size.y * 0.5)
		if attached != null and not node_name.begins_with("Cargo") and not node_name.begins_with("Depot"):
			hull.visible = false
			for r: MeshInstance3D in ribs:
				r.visible = false

	geometry_root.add_child(body)
	static_obstacle_rects.append(Rect2(pos.x - box_size.x * 0.5, pos.z - box_size.z * 0.5, box_size.x, box_size.z))


func _create_tactical_barricade(
	node_name: String,
	pos: Vector3,
	box_size: Vector3,
	mat_body: Material,
	mat_accent: Material
) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.collision_layer = 1 << (LAYER_COVER - 1)
	body.collision_mask = 0
	body.add_to_group(&"navigation_source")

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box_size
	col.shape = shape
	body.add_child(col)

	# Placa principal blindada
	var main_mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(box_size.x * 0.96, box_size.y * 0.90, box_size.z * 0.85)
	main_mesh.mesh = bm
	main_mesh.position = Vector3(0.0, -box_size.y * 0.04, 0.0)
	main_mesh.material_override = mat_body
	body.add_child(main_mesh)

	# Contrafuertes de base
	var base_mesh := MeshInstance3D.new()
	var bsm := BoxMesh.new()
	bsm.size = Vector3(box_size.x * 1.04, box_size.y * 0.24, box_size.z * 1.04)
	base_mesh.mesh = bsm
	base_mesh.position = Vector3(0.0, -box_size.y * 0.38, 0.0)
	base_mesh.material_override = mat_body
	body.add_child(base_mesh)

	# Trilho superior tático com detalhe luminoso discreto
	var cap_mesh := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(box_size.x * 0.82, 0.14, box_size.z * 0.65)
	cap_mesh.mesh = cm
	cap_mesh.position = Vector3(0.0, box_size.y * 0.46, 0.0)
	cap_mesh.material_override = mat_accent
	body.add_child(cap_mesh)

	if not DisplayServer.get_name().to_lower().contains("headless"):
		var yaw: float = PI * 0.5 if box_size.z > box_size.x else 0.0
		var fit_size := Vector3(maxf(box_size.x, box_size.z), box_size.y, minf(box_size.x, box_size.z))
		var bar_path: String = "res://assets/models/environment/concrete_road_barrier_02/concrete_road_barrier_02_1k.gltf"
		var model := AssetSwapHelper.attach_fitted_model(body, bar_path, fit_size, false, yaw, -box_size.y * 0.5)
		if model != null:
			AssetSwapHelper.apply_rim_or_tint_to_meshes(model, Color(0.50, 0.52, 0.55), 0.0)
			main_mesh.visible = false
			base_mesh.visible = false
			cap_mesh.visible = false

	geometry_root.add_child(body)
	static_obstacle_rects.append(Rect2(pos.x - box_size.x * 0.5, pos.z - box_size.z * 0.5, box_size.x, box_size.z))


func _create_turret_pad(
	pad_index: int,
	pos: Vector3,
	mat_outer: Material,
	_mat_hazard: Material,
	mat_led: Material
) -> void:
	var pad_root := Node3D.new()
	pad_root.name = "TurretPad_%02d" % pad_index
	pad_root.position = pos
	pad_root.add_to_group(&"turret_pads")

	var pad_concrete: Material = mat_outer
	var pad_steel: Material = mat_outer
	if not DisplayServer.get_name().to_lower().contains("headless"):
		pad_concrete = AssetSwapHelper.create_pbr_texture_material(
			"res://assets/textures/pbr/brushed_concrete_03",
			"brushed_concrete_03",
			Color(0.35, 0.37, 0.40),
			0.18,
			0.70,
			Vector3(0.55, 0.55, 0.55)
		)
		pad_steel = AssetSwapHelper.create_pbr_texture_material(
			"res://assets/textures/pbr/blue_metal_plate",
			"blue_metal_plate",
			Color(0.22, 0.25, 0.30),
			0.72,
			0.38,
			Vector3(1.6, 1.6, 1.6)
		)

	# Plinto fortificado escalonado de concreto + moldura de aço escuro
	var base := MeshInstance3D.new()
	var oct := CylinderMesh.new()
	oct.top_radius = 1.38
	oct.bottom_radius = 1.56
	oct.height = 0.16
	oct.radial_segments = 8
	base.mesh = oct
	base.position = Vector3(0.0, 0.08, 0.0)
	base.material_override = pad_concrete
	pad_root.add_child(base)

	var collar_rim := MeshInstance3D.new()
	var rim_mesh := CylinderMesh.new()
	rim_mesh.top_radius = 1.10
	rim_mesh.bottom_radius = 1.18
	rim_mesh.height = 0.18
	rim_mesh.radial_segments = 8
	collar_rim.mesh = rim_mesh
	collar_rim.position = Vector3(0.0, 0.10, 0.0)
	collar_rim.material_override = pad_steel
	pad_root.add_child(collar_rim)

	var socket := MeshInstance3D.new()
	var sock_mesh := CylinderMesh.new()
	sock_mesh.top_radius = 0.80
	sock_mesh.bottom_radius = 0.80
	sock_mesh.height = 0.20
	sock_mesh.radial_segments = 16
	socket.mesh = sock_mesh
	socket.position = Vector3(0.0, 0.12, 0.0)
	socket.material_override = pad_steel
	pad_root.add_child(socket)

	var clamp_box := BoxMesh.new()
	clamp_box.size = Vector3(0.32, 0.18, 0.32)
	var led_box := BoxMesh.new()
	led_box.size = Vector3(0.14, 0.05, 0.14)
	for corner: Vector3 in [
		Vector3(-0.96, 0.11, -0.96),
		Vector3(0.96, 0.11, -0.96),
		Vector3(-0.96, 0.11, 0.96),
		Vector3(0.96, 0.11, 0.96),
	]:
		var blk := MeshInstance3D.new()
		blk.mesh = clamp_box
		blk.position = corner
		blk.material_override = pad_steel
		pad_root.add_child(blk)

		var led := MeshInstance3D.new()
		led.mesh = led_box
		led.position = Vector3(corner.x, 0.21, corner.z)
		led.material_override = mat_led
		pad_root.add_child(led)

	if not DisplayServer.get_name().to_lower().contains("headless"):
		var label := Label3D.new()
		label.text = "BASE %02d" % pad_index
		label.position = Vector3(0.0, 0.22, 1.44)
		label.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		label.pixel_size = 0.008
		label.font_size = 20
		label.modulate = Color(0.55, 0.88, 1.0, 0.72)
		pad_root.add_child(label)

	geometry_root.add_child(pad_root)


func _create_perimeter_beacon(pos: Vector3) -> void:
	var post := Node3D.new()
	post.position = pos

	var mat_steel := StandardMaterial3D.new()
	mat_steel.albedo_color = Color(0.18, 0.20, 0.24, 1.0)
	mat_steel.metallic = 0.80
	mat_steel.roughness = 0.34

	var mat_cap := StandardMaterial3D.new()
	mat_cap.albedo_color = Color(0.11, 0.13, 0.16, 1.0)
	mat_cap.metallic = 0.88
	mat_cap.roughness = 0.28

	var mat_lamp := StandardMaterial3D.new()
	mat_lamp.albedo_color = Color(1.0, 0.76, 0.34, 1.0)
	mat_lamp.emission_enabled = true
	mat_lamp.emission = Color(1.0, 0.68, 0.24, 1.0)
	mat_lamp.emission_energy_multiplier = 2.0

	# Balizador blindado baixo de fortaleza (fim do poste-pirulito)
	var base := MeshInstance3D.new()
	var base_cyl := CylinderMesh.new()
	base_cyl.top_radius = 0.30
	base_cyl.bottom_radius = 0.38
	base_cyl.height = 0.24
	base_cyl.radial_segments = 8
	base.mesh = base_cyl
	base.position = Vector3(0.0, 0.12, 0.0)
	base.material_override = mat_steel
	post.add_child(base)

	var body := MeshInstance3D.new()
	var body_cyl := CylinderMesh.new()
	body_cyl.top_radius = 0.18
	body_cyl.bottom_radius = 0.24
	body_cyl.height = 0.48
	body_cyl.radial_segments = 8
	body.mesh = body_cyl
	body.position = Vector3(0.0, 0.46, 0.0)
	body.material_override = mat_steel
	post.add_child(body)

	var visor := MeshInstance3D.new()
	var visor_cyl := CylinderMesh.new()
	visor_cyl.top_radius = 0.17
	visor_cyl.bottom_radius = 0.17
	visor_cyl.height = 0.14
	visor_cyl.radial_segments = 8
	visor.mesh = visor_cyl
	visor.position = Vector3(0.0, 0.72, 0.0)
	visor.material_override = mat_lamp
	post.add_child(visor)

	var cap := MeshInstance3D.new()
	var cap_cyl := CylinderMesh.new()
	cap_cyl.top_radius = 0.22
	cap_cyl.bottom_radius = 0.24
	cap_cyl.height = 0.10
	cap_cyl.radial_segments = 8
	cap.mesh = cap_cyl
	cap.position = Vector3(0.0, 0.83, 0.0)
	cap.material_override = mat_cap
	post.add_child(cap)

	geometry_root.add_child(post)


func _create_spawn_beacon(pos: Vector3, ring_mat: Material) -> void:
	var holder := Node3D.new()
	holder.position = Vector3(pos.x, 0.0, pos.z)

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 2.2
	torus.outer_radius = 2.65
	ring.mesh = torus
	ring.position = Vector3(0.0, 0.12, 0.0)
	ring.material_override = ring_mat
	holder.add_child(ring)

	geometry_root.add_child(holder)


func _spawn_hazard_zone(hz_type: int, center: Vector3, zone_size: Vector2) -> HazardZone:
	var hz := HazardZone.new()
	hz.setup(hz_type, center, zone_size)
	geometry_root.add_child(hz)
	hazard_zones.append(hz)
	return hz


func _spawn_common_pads_and_beacons(led_color: Color) -> void:
	var pad_mat_outer: StandardMaterial3D = ProceduralTextures.create_pbr_material(
		&"turret_pad_outer",
		Color(0.20, 0.23, 0.27),
		Color(0.11, 0.13, 0.16),
		505,
		0.10,
		0.62,
		0.44,
		0.65,
		Vector3(0.5, 0.5, 0.5)
	)
	var pad_mat_led := StandardMaterial3D.new()
	pad_mat_led.albedo_color = led_color
	pad_mat_led.emission_enabled = true
	pad_mat_led.emission = led_color
	pad_mat_led.emission_energy_multiplier = 1.9
	var pad_mat_hazard := ShaderMaterial.new()
	pad_mat_hazard.shader = HAZARD_SHADER
	for i: int in range(turret_pad_positions.size()):
		_create_turret_pad(i + 1, turret_pad_positions[i], pad_mat_outer, pad_mat_hazard, pad_mat_led)

	for corner: Vector3 in [
		Vector3(-8.4, 0.0, -8.4),
		Vector3(8.4, 0.0, -8.4),
		Vector3(-8.4, 0.0, 8.4),
		Vector3(8.4, 0.0, 8.4),
	]:
		_create_perimeter_beacon(corner)

	var spawn_ring_mat := StandardMaterial3D.new()
	spawn_ring_mat.albedo_color = Color(0.95, 0.18, 0.16, 1.0)
	spawn_ring_mat.emission_enabled = true
	spawn_ring_mat.emission = Color(0.9, 0.15, 0.12, 1.0)
	spawn_ring_mat.emission_energy_multiplier = 1.8
	for sp: Vector3 in enemy_spawn_points:
		_create_spawn_beacon(sp, spawn_ring_mat)


func _create_biome_outer_horizon(
	horizon_mat: Material,
	prop_model_path: String,
	prop_count: int,
	min_r: float,
	max_r: float,
	size_range: Vector2,
	seed_val: int,
	prop_tint: Color = Color.WHITE
) -> Node3D:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return null
	var outer := Node3D.new()
	outer.name = "OuterLandscapeVisual"
	geometry_root.add_child(outer)

	var h_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(540.0, 540.0)
	h_mesh.mesh = plane
	h_mesh.position = Vector3(0.0, -0.35, 0.0)
	h_mesh.material_override = horizon_mat
	outer.add_child(h_mesh)

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	for i: int in range(prop_count):
		var ang: float = (TAU * float(i) / float(prop_count)) + rng.randf_range(-0.14, 0.14)
		var dist: float = rng.randf_range(min_r, max_r)
		var sc: float = rng.randf_range(size_range.x, size_range.y)
		var holder := Node3D.new()
		holder.position = Vector3(cos(ang) * dist, -0.25, sin(ang) * dist)
		outer.add_child(holder)
		var attached := AssetSwapHelper.attach_fitted_model(
			holder,
			prop_model_path,
			Vector3(sc, sc * 0.95, sc),
			true,
			ang + rng.randf_range(-0.6, 0.6),
			0.0
		)
		if attached != null and prop_tint != Color.WHITE:
			AssetSwapHelper.apply_rim_or_tint_to_meshes(attached, prop_tint, 0.0)
	return outer


func _apply_biome_atmosphere(variant_id: StringName) -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	var env: Environment = world_environment.environment if world_environment != null else null
	if env != null:
		env.fog_enabled = true
		match variant_id:
			&"coastal_rig":
				env.ambient_light_color = Color(0.56, 0.78, 0.92)
				env.ambient_light_energy = 0.62
				env.fog_light_color = Color(0.14, 0.34, 0.48)
				env.fog_density = 0.0030
				env.tonemap_exposure = 1.12
			&"dense_forest":
				env.ambient_light_color = Color(0.45, 0.66, 0.50)
				env.ambient_light_energy = 0.56
				env.fog_light_color = Color(0.08, 0.18, 0.12)
				env.fog_density = 0.0046
				env.tonemap_exposure = 1.02
			&"canyon_depot":
				env.ambient_light_color = Color(0.76, 0.58, 0.44)
				env.ambient_light_energy = 0.55
				env.fog_light_color = Color(0.22, 0.15, 0.12)
				env.fog_density = 0.0034
				env.tonemap_exposure = 1.08
			&"lava_caldera":
				env.ambient_light_color = Color(0.72, 0.32, 0.20)
				env.ambient_light_energy = 0.48
				env.fog_light_color = Color(0.24, 0.08, 0.05)
				env.fog_density = 0.0048
				env.tonemap_exposure = 1.06
			_:
				env.ambient_light_color = Color(0.40, 0.49, 0.64)
				env.ambient_light_energy = 0.42
				env.fog_light_color = Color(0.13, 0.15, 0.20)
				env.fog_density = 0.0052
				env.tonemap_exposure = 1.06

	if main_sun_light != null:
		match variant_id:
			&"coastal_rig":
				main_sun_light.light_color = Color(0.95, 0.98, 1.0)
				main_sun_light.light_energy = 1.80
			&"dense_forest":
				main_sun_light.light_color = Color(0.84, 0.96, 0.78)
				main_sun_light.light_energy = 1.48
			&"lava_caldera":
				main_sun_light.light_color = Color(1.0, 0.64, 0.36)
				main_sun_light.light_energy = 1.55
			_:
				main_sun_light.light_color = Color(1.0, 0.76, 0.50)
				main_sun_light.light_energy = 1.95

	if fill_light != null:
		match variant_id:
			&"coastal_rig":
				fill_light.light_color = Color(0.24, 0.68, 0.88)
				fill_light.light_energy = 0.52
			&"dense_forest":
				fill_light.light_color = Color(0.24, 0.54, 0.36)
				fill_light.light_energy = 0.48
			&"lava_caldera":
				fill_light.light_color = Color(0.95, 0.32, 0.12)
				fill_light.light_energy = 0.56
			_:
				fill_light.light_color = Color(0.32, 0.48, 0.72)
				fill_light.light_energy = 0.42


func _build_coastal_rig_geometry() -> void:
	static_obstacle_rects.clear()
	elevated_decks.clear()
	skybridges.clear()
	map_half_extent = 52.0
	player_speed_multiplier = 1.04
	player_dash_cd_multiplier = 0.95
	enemy_speed_multiplier = 1.0

	enemy_spawn_points = [
		Vector3(0.0, 0.0, -44.0),
		Vector3(0.0, 0.0, 44.0),
		Vector3(-44.0, 0.0, 0.0),
		Vector3(44.0, 0.0, 0.0),
	]
	turret_pad_positions = [
		Vector3(-5.0, 0.0, -13.0),
		Vector3(5.0, 0.0, -13.0),
		Vector3(-5.0, 0.0, 13.0),
		Vector3(5.0, 0.0, 13.0),
		Vector3(-7.0, 0.0, -23.0),
		Vector3(7.0, 0.0, 23.0),
		Vector3(-21.0, 0.0, -9.0),
		Vector3(21.0, 0.0, 9.0),
		Vector3(7.0, 0.0, -35.0),
		Vector3(-7.0, 0.0, 35.0),
		Vector3(-35.0, 0.0, 7.0),
		Vector3(35.0, 0.0, -7.0),
	]
	supply_drop_positions = [
		Vector3(-28.0, 0.0, -12.0),
		Vector3(28.0, 0.0, -12.0),
		Vector3(-28.0, 0.0, 12.0),
		Vector3(28.0, 0.0, 12.0),
		Vector3(0.0, 0.0, -32.0),
		Vector3(0.0, 0.0, 32.0),
	]

	var rig_ground: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/blue_metal_plate",
		"blue_metal_plate",
		Color(0.48, 0.62, 0.72),
		0.45,
		0.52,
		Vector3(0.18, 0.18, 0.18)
	)
	_create_ground_body(rig_ground, Vector3(108.0, 1.0, 108.0))

	var wall_mat := ShaderMaterial.new()
	wall_mat.shader = HAZARD_SHADER
	_create_wall_segment("WallNorth", Vector3(0.0, 1.6, -52.5), Vector3(106.0, 3.2, 1.5), wall_mat)
	_create_wall_segment("WallSouth", Vector3(0.0, 1.6, 52.5), Vector3(106.0, 3.2, 1.5), wall_mat)
	_create_wall_segment("WallWest", Vector3(-52.5, 1.6, 0.0), Vector3(1.5, 3.2, 106.0), wall_mat)
	_create_wall_segment("WallEast", Vector3(52.5, 1.6, 0.0), Vector3(1.5, 3.2, 106.0), wall_mat)

	# 4 Diques / Canais de água rasa nos quadrantes diagonais (aplicam -18% velocidade)
	for wp: Vector3 in [
		Vector3(-20.0, 0.0, -20.0),
		Vector3(20.0, 0.0, -20.0),
		Vector3(-20.0, 0.0, 20.0),
		Vector3(20.0, 0.0, 20.0),
	]:
		_spawn_hazard_zone(HazardZone.HazardType.SHALLOW_WATER, wp, Vector2(10.0, 10.0))

	# Rochas costeiras & afloramentos marítimos
	var rock_mat_coast: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/rock_06",
		"rock_06",
		Color(0.58, 0.64, 0.68),
		0.08,
		0.72,
		Vector3(0.24, 0.24, 0.24)
	)
	for rc: Dictionary in [
		{"name": "CoastRockNW", "pos": Vector3(-32.0, 1.6, -26.0), "size": Vector3(8.0, 3.2, 6.0)},
		{"name": "CoastRockNE", "pos": Vector3(32.0, 1.6, -26.0), "size": Vector3(8.0, 3.2, 6.0)},
		{"name": "CoastRockSW", "pos": Vector3(-32.0, 1.6, 26.0), "size": Vector3(8.0, 3.2, 6.0)},
		{"name": "CoastRockSE", "pos": Vector3(32.0, 1.6, 26.0), "size": Vector3(8.0, 3.2, 6.0)},
		{"name": "PierBlockN_W", "pos": Vector3(-16.0, 1.5, -35.0), "size": Vector3(6.0, 3.0, 6.0)},
		{"name": "PierBlockN_E", "pos": Vector3(16.0, 1.5, -35.0), "size": Vector3(6.0, 3.0, 6.0)},
		{"name": "PierBlockS_W", "pos": Vector3(-16.0, 1.5, 35.0), "size": Vector3(6.0, 3.0, 6.0)},
		{"name": "PierBlockS_E", "pos": Vector3(16.0, 1.5, 35.0), "size": Vector3(6.0, 3.0, 6.0)},
	]:
		_create_rock_formation(
			rc["name"],
			rc["pos"],
			rc["size"],
			rock_mat_coast,
			rock_mat_coast,
			"res://assets/models/nature/coast_rocks_01/coast_rocks_01_1k.gltf"
		)

	var naval_mat: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/container_side",
		"container_side",
		Color(0.26, 0.56, 0.78),
		0.45,
		0.55,
		Vector3(0.35, 0.35, 0.35)
	)
	var naval_trim := StandardMaterial3D.new()
	naval_trim.albedo_color = Color(0.14, 0.20, 0.26)
	naval_trim.metallic = 0.72
	naval_trim.roughness = 0.36
	for nc: Dictionary in [
		{"name": "CargoNavalW", "pos": Vector3(-33.0, 1.3, -11.0), "size": Vector3(5.4, 2.6, 2.6)},
		{"name": "CargoNavalE", "pos": Vector3(33.0, 1.3, 11.0), "size": Vector3(5.4, 2.6, 2.6)},
		{"name": "FuelRigNW", "pos": Vector3(-36.0, 1.0, -34.0), "size": Vector3(3.6, 2.0, 2.4)},
		{"name": "FuelRigSE", "pos": Vector3(36.0, 1.0, 34.0), "size": Vector3(3.6, 2.0, 2.4)},
	]:
		_create_industrial_container(nc["name"], nc["pos"], nc["size"], naval_mat, naval_trim)

	var cov_accent := StandardMaterial3D.new()
	cov_accent.albedo_color = Color(0.18, 0.88, 1.0)
	cov_accent.emission_enabled = true
	cov_accent.emission = Color(0.16, 0.78, 0.96)
	cov_accent.emission_energy_multiplier = 1.6
	for cov: Dictionary in [
		{"name": "DockCovN", "pos": Vector3(0.0, 0.85, -18.0), "size": Vector3(4.0, 1.7, 1.4)},
		{"name": "DockCovS", "pos": Vector3(0.0, 0.85, 18.0), "size": Vector3(4.0, 1.7, 1.4)},
		{"name": "DockCovW", "pos": Vector3(-18.0, 0.85, 0.0), "size": Vector3(1.4, 1.7, 4.0)},
		{"name": "DockCovE", "pos": Vector3(18.0, 0.85, 0.0), "size": Vector3(1.4, 1.7, 4.0)},
	]:
		_create_tactical_barricade(cov["name"], cov["pos"], cov["size"], wall_mat, cov_accent)

	_spawn_common_pads_and_beacons(Color(0.20, 0.92, 1.0))
	_build_central_octagonal_plaza()
	_add_scifi_landmark_props(false)
	_add_outpost_architectural_details()

	var ocean_mat := ShaderMaterial.new()
	ocean_mat.shader = WATER_SHADER
	ocean_mat.set_shader_parameter("edge_fade", 0.0)
	_create_biome_outer_horizon(
		ocean_mat,
		"res://assets/models/nature/rock_09/rock_09_1k.gltf",
		28,
		66.0,
		118.0,
		Vector2(14.0, 22.0),
		3104
	)


func _build_dense_forest_geometry() -> void:
	static_obstacle_rects.clear()
	elevated_decks.clear()
	skybridges.clear()
	map_half_extent = 54.0
	player_speed_multiplier = 1.0
	player_dash_cd_multiplier = 1.0
	enemy_speed_multiplier = 0.96

	enemy_spawn_points = [
		Vector3(0.0, 0.0, -45.0),
		Vector3(0.0, 0.0, 45.0),
		Vector3(-45.0, 0.0, 0.0),
		Vector3(45.0, 0.0, 0.0),
	]
	turret_pad_positions = [
		Vector3(-5.0, 0.0, -13.0),
		Vector3(5.0, 0.0, -13.0),
		Vector3(-5.0, 0.0, 13.0),
		Vector3(5.0, 0.0, 13.0),
		Vector3(-7.0, 0.0, -23.0),
		Vector3(7.0, 0.0, 23.0),
		Vector3(-21.0, 0.0, -9.0),
		Vector3(21.0, 0.0, 9.0),
		Vector3(7.0, 0.0, -35.0),
		Vector3(-7.0, 0.0, 35.0),
		Vector3(-35.0, 0.0, 7.0),
		Vector3(35.0, 0.0, -7.0),
	]
	supply_drop_positions = [
		Vector3(-28.0, 0.0, -16.0),
		Vector3(28.0, 0.0, -16.0),
		Vector3(-28.0, 0.0, 16.0),
		Vector3(28.0, 0.0, 16.0),
		Vector3(0.0, 0.0, -32.0),
		Vector3(0.0, 0.0, 32.0),
	]

	var forest_ground := ShaderMaterial.new()
	forest_ground.shader = FOREST_TERRAIN_SHADER
	if not DisplayServer.get_name().to_lower().contains("headless"):
		for tex_cfg: Array in [
			["leaves", "res://assets/textures/pbr/forest_leaves_02/forest_leaves_02"],
			["mud", "res://assets/textures/pbr/mud_forest/mud_forest"],
			["moss", "res://assets/textures/pbr/mossy_rock/mossy_rock"],
		]:
			var prefix_u: String = str(tex_cfg[0])
			var base_p: String = str(tex_cfg[1])
			var d_t := load(base_p + "_diff_1k.jpg") as Texture2D
			var n_t := load(base_p + "_nor_gl_1k.jpg") as Texture2D
			var r_t := load(base_p + "_rough_1k.jpg") as Texture2D
			if d_t != null:
				forest_ground.set_shader_parameter(prefix_u + "_albedo", d_t)
			if n_t != null:
				forest_ground.set_shader_parameter(prefix_u + "_normal", n_t)
			if r_t != null:
				forest_ground.set_shader_parameter(prefix_u + "_rough", r_t)
	_create_ground_body(forest_ground, Vector3(112.0, 1.0, 112.0))

	var wall_mat := ShaderMaterial.new()
	wall_mat.shader = HAZARD_SHADER
	_create_wall_segment("WallNorth", Vector3(0.0, 1.6, -54.5), Vector3(110.0, 3.2, 1.5), wall_mat)
	_create_wall_segment("WallSouth", Vector3(0.0, 1.6, 54.5), Vector3(110.0, 3.2, 1.5), wall_mat)
	_create_wall_segment("WallWest", Vector3(-54.5, 1.6, 0.0), Vector3(1.5, 3.2, 110.0), wall_mat)
	_create_wall_segment("WallEast", Vector3(54.5, 1.6, 0.0), Vector3(1.5, 3.2, 110.0), wall_mat)

	var mossy_mat: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/mossy_rock",
		"mossy_rock",
		Color(0.55, 0.68, 0.48),
		0.03,
		0.90,
		Vector3(0.24, 0.24, 0.24)
	)

	var grove_specs: Array[Dictionary] = [
		{"name": "GroveNW_1", "pos": Vector3(-22.0, 0.0, -22.0), "size": Vector2(5.6, 5.6)},
		{"name": "GroveNW_2", "pos": Vector3(-16.0, 0.0, -34.0), "size": Vector2(5.4, 5.4)},
		{"name": "GroveNE_1", "pos": Vector3(22.0, 0.0, -22.0), "size": Vector2(5.6, 5.6)},
		{"name": "GroveNE_2", "pos": Vector3(16.0, 0.0, -34.0), "size": Vector2(5.4, 5.4)},
		{"name": "GroveSW_1", "pos": Vector3(-22.0, 0.0, 22.0), "size": Vector2(5.6, 5.6)},
		{"name": "GroveSW_2", "pos": Vector3(-16.0, 0.0, 34.0), "size": Vector2(5.4, 5.4)},
		{"name": "GroveSE_1", "pos": Vector3(22.0, 0.0, 22.0), "size": Vector2(5.6, 5.6)},
		{"name": "GroveSE_2", "pos": Vector3(16.0, 0.0, 34.0), "size": Vector2(5.4, 5.4)},
		{"name": "GroveFlankW_N", "pos": Vector3(-34.0, 0.0, -14.0), "size": Vector2(5.0, 5.0)},
		{"name": "GroveFlankW_S", "pos": Vector3(-35.0, 0.0, 16.0), "size": Vector2(5.0, 5.0)},
		{"name": "GroveFlankE_N", "pos": Vector3(35.0, 0.0, -16.0), "size": Vector2(5.0, 5.0)},
		{"name": "GroveFlankE_S", "pos": Vector3(34.0, 0.0, 14.0), "size": Vector2(5.0, 5.0)},
	]
	for g_idx: int in range(grove_specs.size()):
		var g: Dictionary = grove_specs[g_idx]
		_create_forest_grove(g["name"], g["pos"], g["size"], mossy_mat, g_idx)

	# Sub-bosque decorativo (samambaias, arbustos e troncos sem bloquear pads)
	if not DisplayServer.get_name().to_lower().contains("headless"):
		for f_pos: Vector3 in [
			Vector3(-12.0, 0.0, -28.0), Vector3(12.0, 0.0, 28.0),
			Vector3(-28.0, 0.0, 10.0), Vector3(28.0, 0.0, -10.0),
			Vector3(-42.0, 0.0, -28.0), Vector3(42.0, 0.0, 28.0),
			Vector3(-42.0, 0.0, 28.0), Vector3(42.0, 0.0, -28.0),
		]:
			var f_holder := Node3D.new()
			f_holder.position = f_pos
			geometry_root.add_child(f_holder)
			AssetSwapHelper.attach_fitted_model(
				f_holder,
				"res://assets/models/nature/fern_02/fern_02_1k.gltf",
				Vector3(2.4, 1.3, 2.4),
				true,
				f_pos.x * 0.3,
				0.0
			)
		for log_pos: Vector3 in [Vector3(-31.0, 0.0, -34.0), Vector3(31.0, 0.0, 34.0)]:
			var l_holder := Node3D.new()
			l_holder.position = log_pos
			geometry_root.add_child(l_holder)
			AssetSwapHelper.attach_fitted_model(
				l_holder,
				"res://assets/models/nature/dead_tree_trunk/dead_tree_trunk_1k.gltf",
				Vector3(4.2, 1.2, 1.5),
				true,
				0.65,
				0.0
			)

	var cov_accent := StandardMaterial3D.new()
	cov_accent.albedo_color = Color(0.32, 0.92, 0.45)
	cov_accent.emission_enabled = true
	cov_accent.emission = Color(0.24, 0.80, 0.38)
	cov_accent.emission_energy_multiplier = 1.4
	for cov: Dictionary in [
		{"name": "ForestCovN", "pos": Vector3(-4.0, 0.85, -18.0), "size": Vector3(4.0, 1.7, 1.4)},
		{"name": "ForestCovS", "pos": Vector3(4.0, 0.85, 18.0), "size": Vector3(4.0, 1.7, 1.4)},
		{"name": "ForestCovW", "pos": Vector3(-18.0, 0.85, 4.0), "size": Vector3(1.4, 1.7, 4.0)},
		{"name": "ForestCovE", "pos": Vector3(18.0, 0.85, -4.0), "size": Vector3(1.4, 1.7, 4.0)},
	]:
		_create_tactical_barricade(cov["name"], cov["pos"], cov["size"], wall_mat, cov_accent)

	_spawn_common_pads_and_beacons(Color(0.32, 0.96, 0.48))
	_build_central_octagonal_plaza()
	_add_scifi_landmark_props(false)

	var outer_forest_mat: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/mud_forest",
		"mud_forest",
		Color(0.26, 0.36, 0.22),
		0.02,
		0.96,
		Vector3(0.06, 0.06, 0.06)
	)
	var outer_f := _create_biome_outer_horizon(
		outer_forest_mat,
		"res://assets/models/nature/pine_sapling_small/pine_sapling_small_1k.gltf",
		44,
		62.0,
		118.0,
		Vector2(6.5, 10.5),
		5209
	)
	if outer_f != null:
		var rng_f := RandomNumberGenerator.new()
		rng_f.seed = 8192
		for j: int in range(28):
			var ang: float = TAU * float(j) / 28.0 + 0.11
			var dist: float = rng_f.randf_range(64.0, 105.0)
			var qh := Node3D.new()
			qh.position = Vector3(cos(ang) * dist, -0.25, sin(ang) * dist)
			outer_f.add_child(qh)
			var mpath := "res://assets/models/nature/quiver_tree_01/quiver_tree_01_1k.gltf" if j % 2 == 0 else "res://assets/models/nature/shrub_01/shrub_01_1k.gltf"
			AssetSwapHelper.attach_fitted_model(qh, mpath, Vector3(7.0, 8.2, 7.0), true, ang, 0.0)


func _create_forest_grove(grove_name: String, ground_pos: Vector3, footprint: Vector2, rock_mat: Material, idx: int) -> void:
	var body := StaticBody3D.new()
	body.name = grove_name
	body.position = Vector3(ground_pos.x, 1.8, ground_pos.z)
	body.collision_layer = 1 << (LAYER_WORLD_STATIC - 1)
	body.collision_mask = 0
	body.add_to_group(&"navigation_source")

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(footprint.x, 3.6, footprint.y)
	col.shape = shape
	body.add_child(col)

	var fallback_rock := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(footprint.x * 0.72, 1.4, footprint.y * 0.72)
	fallback_rock.mesh = bmesh
	fallback_rock.position = Vector3(0.0, -1.1, 0.0)
	fallback_rock.material_override = rock_mat
	body.add_child(fallback_rock)

	if not DisplayServer.get_name().to_lower().contains("headless"):
		var tree_h: float = 6.2 + float((idx * 17) % 5) * 0.85
		var tree_model: String = "res://assets/models/nature/pine_sapling_small/pine_sapling_small_1k.gltf" if (idx % 2 == 0) else "res://assets/models/nature/quiver_tree_01/quiver_tree_01_1k.gltf"
		AssetSwapHelper.attach_fitted_model(body, tree_model, Vector3(footprint.x * 1.15, tree_h, footprint.y * 1.15), true, float(idx) * 0.9, -1.8)
		var sub_model: String = "res://assets/models/nature/rock_07/rock_07_1k.gltf" if (idx % 2 == 0) else "res://assets/models/nature/rock_09/rock_09_1k.gltf"
		var sub_holder := Node3D.new()
		sub_holder.position = Vector3(footprint.x * 0.22, -1.8, -footprint.y * 0.18)
		body.add_child(sub_holder)
		var r_sub := AssetSwapHelper.attach_fitted_model(sub_holder, sub_model, Vector3(footprint.x * 0.52, 1.7, footprint.y * 0.52), true, float(idx) * 1.3, 0.0)
		if r_sub != null:
			AssetSwapHelper.apply_rim_or_tint_to_meshes(r_sub, Color(0.55, 0.68, 0.50), 0.0)
		var stump_holder := Node3D.new()
		stump_holder.position = Vector3(-footprint.x * 0.24, -1.8, footprint.y * 0.20)
		body.add_child(stump_holder)
		AssetSwapHelper.attach_fitted_model(stump_holder, "res://assets/models/nature/shrub_01/shrub_01_1k.gltf" if idx % 2 == 0 else "res://assets/models/nature/shrub_02/shrub_02_1k.gltf", Vector3(2.4, 1.7, 2.4), true, float(idx) * 0.5, 0.0)
		fallback_rock.visible = false

	geometry_root.add_child(body)
	static_obstacle_rects.append(Rect2(ground_pos.x - footprint.x * 0.5, ground_pos.z - footprint.y * 0.5, footprint.x, footprint.y))


func _build_lava_caldera_geometry() -> void:
	static_obstacle_rects.clear()
	elevated_decks.clear()
	skybridges.clear()
	map_half_extent = 54.0
	player_speed_multiplier = 1.05
	player_dash_cd_multiplier = 0.92
	enemy_speed_multiplier = 1.02

	enemy_spawn_points = [
		Vector3(0.0, 0.0, -45.0),
		Vector3(0.0, 0.0, 45.0),
		Vector3(-45.0, 0.0, 0.0),
		Vector3(45.0, 0.0, 0.0),
	]
	turret_pad_positions = [
		Vector3(-5.0, 0.0, -12.0),
		Vector3(5.0, 0.0, -12.0),
		Vector3(-5.0, 0.0, 12.0),
		Vector3(5.0, 0.0, 12.0),
		Vector3(-6.0, 0.0, -24.0),
		Vector3(6.0, 0.0, 24.0),
		Vector3(-24.0, 0.0, -6.0),
		Vector3(24.0, 0.0, 6.0),
		Vector3(6.0, 0.0, -35.0),
		Vector3(-6.0, 0.0, 35.0),
		Vector3(-35.0, 0.0, 6.0),
		Vector3(35.0, 0.0, -6.0),
	]
	supply_drop_positions = [
		Vector3(-28.0, 0.0, 0.0),
		Vector3(28.0, 0.0, 0.0),
		Vector3(0.0, 0.0, -28.0),
		Vector3(0.0, 0.0, 28.0),
		Vector3(-12.0, 0.0, -14.0),
		Vector3(12.0, 0.0, 14.0),
	]

	var basalt_ground: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/rock_06",
		"rock_06",
		Color(0.28, 0.24, 0.25),
		0.08,
		0.84,
		Vector3(0.18, 0.18, 0.18)
	)
	_create_ground_body(basalt_ground, Vector3(112.0, 1.0, 112.0))

	var wall_mat := ShaderMaterial.new()
	wall_mat.shader = HAZARD_SHADER
	_create_wall_segment("WallNorth", Vector3(0.0, 1.6, -54.5), Vector3(110.0, 3.2, 1.5), wall_mat)
	_create_wall_segment("WallSouth", Vector3(0.0, 1.6, 54.5), Vector3(110.0, 3.2, 1.5), wall_mat)
	_create_wall_segment("WallWest", Vector3(-54.5, 1.6, 0.0), Vector3(1.5, 3.2, 110.0), wall_mat)
	_create_wall_segment("WallEast", Vector3(54.5, 1.6, 0.0), Vector3(1.5, 3.2, 110.0), wall_mat)

	# 6 Poças & Fissuras de LAVA ATIVA (causam 18 DPS ao jogador em contato)
	for lava_spec: Array in [
		[Vector3(-17.0, 0.0, -17.0), Vector2(7.0, 7.0)],
		[Vector3(17.0, 0.0, -17.0), Vector2(7.0, 7.0)],
		[Vector3(-17.0, 0.0, 17.0), Vector2(7.0, 7.0)],
		[Vector3(17.0, 0.0, 17.0), Vector2(7.0, 7.0)],
		[Vector3(-14.0, 0.0, -34.0), Vector2(6.0, 6.0)],
		[Vector3(14.0, 0.0, 34.0), Vector2(6.0, 6.0)],
	]:
		_spawn_hazard_zone(HazardZone.HazardType.LAVA, lava_spec[0] as Vector3, lava_spec[1] as Vector2)

	var obsidian_mat: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/rock_06",
		"rock_06",
		Color(0.22, 0.16, 0.15),
		0.12,
		0.76,
		Vector3(0.26, 0.26, 0.26)
	)
	for vr: Dictionary in [
		{"name": "ObsidianNW", "pos": Vector3(-29.0, 1.8, -22.0), "size": Vector3(6.0, 3.6, 5.5)},
		{"name": "ObsidianNE", "pos": Vector3(29.0, 1.8, -22.0), "size": Vector3(6.0, 3.6, 5.5)},
		{"name": "ObsidianSW", "pos": Vector3(-29.0, 1.8, 22.0), "size": Vector3(6.0, 3.6, 5.5)},
		{"name": "ObsidianSE", "pos": Vector3(29.0, 1.8, 22.0), "size": Vector3(6.0, 3.6, 5.5)},
		{"name": "VolcGateN_W", "pos": Vector3(-18.0, 1.7, -41.0), "size": Vector3(6.0, 3.4, 5.0)},
		{"name": "VolcGateN_E", "pos": Vector3(18.0, 1.7, -41.0), "size": Vector3(6.0, 3.4, 5.0)},
		{"name": "VolcGateS_W", "pos": Vector3(-18.0, 1.7, 41.0), "size": Vector3(6.0, 3.4, 5.0)},
		{"name": "VolcGateS_E", "pos": Vector3(18.0, 1.7, 41.0), "size": Vector3(6.0, 3.4, 5.0)},
		{"name": "BasaltFlankW_N", "pos": Vector3(-39.0, 1.6, -14.0), "size": Vector3(5.0, 3.2, 5.0)},
		{"name": "BasaltFlankW_S", "pos": Vector3(-39.0, 1.6, 14.0), "size": Vector3(5.0, 3.2, 5.0)},
		{"name": "BasaltFlankE_N", "pos": Vector3(39.0, 1.6, -14.0), "size": Vector3(5.0, 3.2, 5.0)},
		{"name": "BasaltFlankE_S", "pos": Vector3(39.0, 1.6, 14.0), "size": Vector3(5.0, 3.2, 5.0)},
	]:
		_create_rock_formation(
			vr["name"],
			vr["pos"],
			vr["size"],
			obsidian_mat,
			obsidian_mat,
			"res://assets/models/nature/moon_rock_01/moon_rock_01_1k.gltf",
			Color(0.32, 0.22, 0.20)
		)

	var cov_accent := StandardMaterial3D.new()
	cov_accent.albedo_color = Color(1.0, 0.42, 0.14)
	cov_accent.emission_enabled = true
	cov_accent.emission = Color(1.0, 0.34, 0.08)
	cov_accent.emission_energy_multiplier = 1.9
	for cov: Dictionary in [
		{"name": "LavaCovN", "pos": Vector3(0.0, 0.85, -18.0), "size": Vector3(4.0, 1.7, 1.4)},
		{"name": "LavaCovS", "pos": Vector3(0.0, 0.85, 18.0), "size": Vector3(4.0, 1.7, 1.4)},
		{"name": "LavaCovW", "pos": Vector3(-18.0, 0.85, 0.0), "size": Vector3(1.4, 1.7, 4.0)},
		{"name": "LavaCovE", "pos": Vector3(18.0, 0.85, 0.0), "size": Vector3(1.4, 1.7, 4.0)},
	]:
		_create_tactical_barricade(cov["name"], cov["pos"], cov["size"], wall_mat, cov_accent)

	_spawn_common_pads_and_beacons(Color(1.0, 0.45, 0.14))
	_build_central_octagonal_plaza()
	_add_scifi_landmark_props(false)
	_add_outpost_architectural_details()

	var outer_lava_mat := ShaderMaterial.new()
	outer_lava_mat.shader = LAVA_SHADER
	outer_lava_mat.set_shader_parameter("edge_fade", 0.0)
	_create_biome_outer_horizon(
		outer_lava_mat,
		"res://assets/models/nature/moon_rock_01/moon_rock_01_1k.gltf",
		34,
		65.0,
		118.0,
		Vector2(10.0, 18.0),
		6660,
		Color(0.28, 0.20, 0.18)
	)


func _configure_and_bake_navigation() -> void:
	var nav_mesh := NavigationMesh.new()
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	nav_mesh.geometry_source_group_name = &"navigation_source"
	nav_mesh.geometry_collision_mask = 1 | 2
	nav_mesh.agent_radius = 0.75
	nav_mesh.agent_height = 2.0
	nav_mesh.agent_max_climb = 0.75
	nav_mesh.agent_max_slope = 45.0
	nav_mesh.cell_size = 0.25
	nav_mesh.cell_height = 0.25
	navigation_region.navigation_mesh = nav_mesh
	navigation_region.bake_navigation_mesh(false)


func rebake_navigation_async() -> void:
	if navigation_region != null and navigation_region.navigation_mesh != null:
		if not navigation_region.is_baking():
			navigation_region.bake_navigation_mesh(true)
